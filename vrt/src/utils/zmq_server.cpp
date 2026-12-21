/**
 * The MIT License (MIT)
 * Copyright (c) 2025-2026 Advanced Micro Devices, Inc. All rights reserved.
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy of this software
 * and associated documentation files (the "Software"), to deal in the Software without restriction,
 * including without limitation the rights to use, copy, modify, merge, publish, distribute,
 * sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all copies or
 * substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
 * NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
 * NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
 * DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
 */

#include <vrt/utils/zmq_server.hpp>

#include <atomic>
#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <stdexcept>

namespace vrt {

namespace {

constexpr std::chrono::milliseconds DefaultReplyTimeout(60000);
// How often a waiting request checks the peer process and the deadline.
constexpr std::chrono::milliseconds WaitSlice(100);
// After the peer is found dead, how long to look for a reply it sent just before ending.
constexpr std::chrono::milliseconds LastReplyGrace(100);

std::atomic<unsigned> monitorCounter{0};

bool pollSocket(zmq::socket_t& socket, short events, std::chrono::milliseconds timeout) {
    zmq::pollitem_t item{socket.handle(), 0, events, 0};
    zmq::poll(&item, 1, timeout);
    return (item.revents & events) != 0;
}

std::string commandName(const Json::Value& command) {
    if (command.isObject() && command.isMember("command")) {
        return command["command"].asString();
    }
    return "?";
}

}  // namespace

ZmqServer::ZmqServer(std::string address)
    : context(1),
      socket(context, ZMQ_REQ),
      address(address),
      replyTimeout(timeoutFromEnv("VRT_EMU_REPLY_TIMEOUT_MS", DefaultReplyTimeout)) {
    socket.set(zmq::sockopt::linger, 0);

    // Watch connection events before connecting, so that waitForPeer() cannot miss them.
    const std::string monitorEndpoint =
        "inproc://vrt-zmq-monitor-" + std::to_string(monitorCounter.fetch_add(1));
    if (zmq_socket_monitor(socket.handle(), monitorEndpoint.c_str(), ZMQ_EVENT_CONNECTED) == 0) {
        monitor.emplace(context, ZMQ_PAIR);
        monitor->connect(monitorEndpoint);
    }
    socket.connect(address);
}

std::chrono::milliseconds ZmqServer::timeoutFromEnv(const char* name,
                                                    std::chrono::milliseconds fallback) {
    const char* value = std::getenv(name);
    if (value == nullptr || *value == '\0') {
        return fallback;
    }
    errno = 0;
    char* end = nullptr;
    long long parsed = std::strtoll(value, &end, 10);
    if (errno != 0 || end == value || *end != '\0' || parsed < 0) {
        utils::Logger::log(utils::LogLevel::WARN, __PRETTY_FUNCTION__,
                           "Ignoring {}={}: not a non-negative number of milliseconds", name,
                           value);
        return fallback;
    }
    return std::chrono::milliseconds(parsed);
}

void ZmqServer::setPeer(std::shared_ptr<ChildProcess> process) { peer = std::move(process); }

void ZmqServer::setReplyTimeout(std::chrono::milliseconds timeout) { replyTimeout = timeout; }

std::chrono::milliseconds ZmqServer::getReplyTimeout() const { return replyTimeout; }

bool ZmqServer::usable() const { return failure.empty(); }

std::string ZmqServer::peerName() const {
    if (peer) {
        return peer->describe();
    }
    return "the server at " + address;
}

void ZmqServer::checkUsable(const std::string& operation) {
    if (failure.empty()) {
        return;
    }
    std::string message = "ZMQ " + operation + " not sent: the connection to " + peerName() +
                           " is unusable after an earlier error (" + failure + ")";
    if (peer) {
        // Add how the process ended, unless the earlier error already says so.
        auto status = peer->exitStatus();
        if (status && failure.find(*status) == std::string::npos) {
            message += "; " + peer->describe() + " " + *status;
        }
    }
    throw std::runtime_error(message);
}

void ZmqServer::fail(const std::string& operation, const std::string& reason) {
    std::string message = "ZMQ " + operation + " " + reason;
    if (failure.empty()) {
        failure = message;
    }
    throw std::runtime_error(message);
}

void ZmqServer::checkPeerAlive(const std::string& operation) {
    if (!peer) {
        return;
    }
    if (auto status = peer->exitStatus()) {
        fail(operation, "failed: " + peer->describe() + " " + *status);
    }
}

void ZmqServer::checkDeadline(const std::string& operation,
                              std::chrono::steady_clock::time_point start,
                              const char* waitingFor) {
    if (replyTimeout.count() == 0) {
        return;
    }
    if (std::chrono::steady_clock::now() - start >= replyTimeout) {
        fail(operation, "timed out after " + std::to_string(replyTimeout.count()) + " ms " +
                            waitingFor + " " + peerName());
    }
}

void ZmqServer::sendPart(zmq::message_t& message, zmq::send_flags flags,
                         const std::string& operation) {
    const auto start = std::chrono::steady_clock::now();
    while (true) {
        try {
            if (socket.send(message, flags | zmq::send_flags::dontwait)) {
                return;
            }
        } catch (const zmq::error_t& e) {
            fail(operation, std::string("failed to send: ") + e.what());
        }
        checkPeerAlive(operation);
        checkDeadline(operation, start, "waiting to send to");
        pollSocket(socket, ZMQ_POLLOUT, WaitSlice);
    }
}

zmq::message_t ZmqServer::receiveReply(const std::string& operation) {
    const auto start = std::chrono::steady_clock::now();
    while (true) {
        zmq::message_t reply;
        try {
            if (socket.recv(reply, zmq::recv_flags::dontwait)) {
                return reply;
            }
            if (peer && !peer->running()) {
                // The process may have replied just before it ended (for example to "exit").
                if (pollSocket(socket, ZMQ_POLLIN, LastReplyGrace) &&
                    socket.recv(reply, zmq::recv_flags::dontwait)) {
                    return reply;
                }
                checkPeerAlive(operation);
            }
        } catch (const zmq::error_t& e) {
            fail(operation, std::string("failed to receive: ") + e.what());
        }
        checkDeadline(operation, start, "waiting for a reply from");
        pollSocket(socket, ZMQ_POLLIN, WaitSlice);
    }
}

zmq::message_t ZmqServer::request(const std::string& operation, const std::string& payload,
                                  const std::vector<uint8_t>* data) {
    checkUsable(operation);
    zmq::message_t head(payload.data(), payload.size());
    sendPart(head, data ? zmq::send_flags::sndmore : zmq::send_flags::none, operation);
    if (data) {
        zmq::message_t body(data->data(), data->size());
        sendPart(body, zmq::send_flags::none, operation);
    }
    return receiveReply(operation);
}

void ZmqServer::stopMonitor() {
    if (monitor) {
        zmq_socket_monitor(socket.handle(), nullptr, 0);
        monitor.reset();
    }
}

void ZmqServer::waitForPeer(std::chrono::milliseconds timeout) {
    const std::string operation = "connect";
    checkUsable(operation);
    if (!monitor) {
        return;
    }
    const auto start = std::chrono::steady_clock::now();
    while (true) {
        if (pollSocket(*monitor, ZMQ_POLLIN, WaitSlice)) {
            // A monitor event is two frames: event id and value, then the endpoint.
            zmq::message_t event;
            bool connected = false;
            if (monitor->recv(event, zmq::recv_flags::dontwait)) {
                uint16_t id = 0;
                if (event.size() >= sizeof(id)) {
                    std::memcpy(&id, event.data(), sizeof(id));
                }
                connected = (id == ZMQ_EVENT_CONNECTED);
                while (monitor->get(zmq::sockopt::rcvmore)) {
                    zmq::message_t part;
                    (void)monitor->recv(part, zmq::recv_flags::dontwait);
                }
            }
            if (connected) {
                stopMonitor();
                return;
            }
        }
        checkPeerAlive(operation);
        if (timeout.count() > 0 && std::chrono::steady_clock::now() - start >= timeout) {
            stopMonitor();
            fail(operation, "timed out after " + std::to_string(timeout.count()) + " ms: " +
                                peerName() + " did not open " + address);
        }
    }
}

void ZmqServer::sendBuffer(const std::string& name, const std::vector<uint8_t>& buffer) {
    Json::Value command;
    command["command"] = "populate";
    command["name"] = name;
    command["size"] = static_cast<Json::UInt64>(buffer.size());

    request("sendBuffer(" + name + ")", command.toStyledString(), &buffer);
}

void ZmqServer::sendCommand(const Json::Value& command) {
    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("sendCommand(" + commandName(command) + ")", commandStr);
    std::string replyStr(static_cast<char*>(reply.data()), reply.size());
    if (replyStr != "OK") {
        throw std::runtime_error("ZMQ command failed: " + replyStr);
    }
}

uint32_t ZmqServer::fetchScalar(const std::string& function, const std::string& argIdx) {
    return fetchScalar(function, argIdx, std::numeric_limits<uint32_t>::max());
}

uint32_t ZmqServer::fetchScalar(const std::string& function, const std::string& argIdx, uint32_t offset) {
    Json::Value command;
    command["command"] = "fetch";
    command["type"] = "scalar";
    command["function"] = function;
    command["arg"] = argIdx;
    if (offset != std::numeric_limits<uint32_t>::max()) {
        command["offset"] = offset;
    }

    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("fetchScalar(" + function + ")", commandStr);
    std::string replyStr(static_cast<char*>(reply.data()), reply.size());

    Json::Value response;
    Json::Reader reader;
    if (!reader.parse(replyStr, response)) {
        throw std::runtime_error("Invalid scalar fetch reply (not JSON): " + replyStr);
    }
    if (response.isObject() && response.isMember("error")) {
        throw std::runtime_error("Scalar fetch failed: " + response["error"].asString());
    }
    if (!response.isUInt() && !response.isInt()) {
        throw std::runtime_error("Invalid scalar fetch reply type");
    }
    return response.asUInt();
}

uint32_t ZmqServer::readRegister(const std::string& function, uint32_t offset) {
    Json::Value command;
    command["command"] = "read_register";
    command["function"] = function;
    command["offset"] = offset;

    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("readRegister(" + function + ")", commandStr);
    std::string replyStr(static_cast<char*>(reply.data()), reply.size());

    Json::Value response;
    Json::Reader reader;
    if (!reader.parse(replyStr, response)) {
        throw std::runtime_error("Invalid read_register reply (not JSON): " + replyStr);
    }
    if (response.isObject() && response.isMember("error")) {
        std::string err = response["error"].asString();
        if (response.isMember("function")) {
            err += " function=" + response["function"].asString();
        }
        if (response.isMember("offset")) {
            err += " offset=" + std::to_string(response["offset"].asUInt());
        }
        throw std::runtime_error("read_register failed: " + err);
    }
    if (!response.isUInt() && !response.isInt()) {
        throw std::runtime_error("Invalid read_register reply type");
    }
    return response.asUInt();
}

std::vector<uint8_t> ZmqServer::fetchBuffer(const std::string& name) {
    Json::Value command;
    command["command"] = "fetch";
    command["type"] = "buffer";
    command["name"] = name;

    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("fetchBuffer(" + name + ")", commandStr);
    std::string replyStr(static_cast<char*>(reply.data()), reply.size());

    Json::Value response;
    Json::Reader reader;
    reader.parse(replyStr, response);

    std::vector<uint8_t> byteArray;
    for (const auto& byte : response) {
        byteArray.push_back(static_cast<uint8_t>(byte.asUInt()));
    }

    return byteArray;
}

void ZmqServer::sendStream(const std::string& name, const std::vector<uint8_t>& buffer) {
    Json::Value command;
    command["command"] = "stream_in";
    command["name"] = name;

    request("sendStream(" + name + ")", command.toStyledString(), &buffer);
}

std::vector<uint8_t> ZmqServer::fetchStream(const std::string& name, size_t size) {
    Json::Value command;
    command["command"] = "stream_out";
    command["name"] = name;
    command["size"] = static_cast<Json::UInt64>(size);

    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("fetchStream(" + name + ")", commandStr);
    std::vector<uint8_t> buffer(reply.size());
    memcpy(buffer.data(), reply.data(), reply.size());
    return buffer;
}

// hw simulation

void ZmqServer::fetchBufferSim(uint64_t addr, uint64_t size, std::vector<uint8_t>& buffer) {
    Json::Value command;
    command["command"] = "fetch";
    command["type"] = "buffer";
    command["addr"] = Json::UInt64(addr);
    command["size"] = Json::UInt64(size);

    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("fetchBufferSim", commandStr);
    std::string replyStr(static_cast<char*>(reply.data()), reply.size());

    Json::Value response;
    Json::Reader reader;
    reader.parse(replyStr, response);

    for (const auto& byte : response) {
        buffer.push_back(static_cast<uint8_t>(byte.asUInt()));
    }
}

uint32_t ZmqServer::fetchScalarSim(uint64_t addr) {
    Json::Value command;
    command["command"] = "fetch";
    command["type"] = "scalar";
    command["addr"] = Json::UInt64(addr);

    Json::StreamWriterBuilder writer;
    std::string commandStr = Json::writeString(writer, command);

    zmq::message_t reply = request("fetchScalarSim", commandStr);
    std::string replyStr(static_cast<char*>(reply.data()), reply.size());

    Json::Value response;
    Json::Reader reader;
    reader.parse(replyStr, response);

    return response.asUInt();
}

void ZmqServer::sendBufferSim(uint64_t addr, const std::vector<uint8_t>& buffer) {
    Json::Value command;
    command["command"] = "populate";
    command["addr"] = Json::UInt64(addr);
    command["size"] = Json::UInt64(buffer.size());
    std::string commandStr = Json::writeString(Json::StreamWriterBuilder(), command);

    request("sendBufferSim", commandStr, &buffer);
}

void ZmqServer::sendScalar(uint64_t addr, uint32_t value) {
    Json::Value command;
    command["command"] = "reg";
    command["addr"] = Json::UInt64(addr);
    command["val"] = Json::UInt64(value);

    sendCommand(command);
}

}  // namespace vrt
