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

#ifndef VRT_ZMQ_SERVER_HPP
#define VRT_ZMQ_SERVER_HPP

#include <json/json.h>

#include <chrono>
#include <memory>
#include <optional>
#include <string>
#include <vector>
#include <zmq.hpp>

#include <vrt/utils/child_process.hpp>
#include <vrt/utils/logger.hpp>

namespace vrt {

/**
 * @brief Class for managing ZeroMQ server communication.
 *
 * The ZmqServer class provides functionality for communication between the host application
 * and a simulation/emulation executable using the ZeroMQ messaging library. It supports sending and
 * receiving commands, buffers, and streams, as well as reading and writing scalar values.
 *
 * Every request waits for its reply in short slices. If the executable serving the socket is
 * known (setPeer()), a request fails as soon as that process is gone, with its exit status or
 * signal in the message. A request also fails when no reply arrives within the reply timeout
 * (environment variable VRT_EMU_REPLY_TIMEOUT_MS, default 60000, 0 for no limit). After such a
 * failure the connection is unusable, and every later request throws with the first error.
 */
class ZmqServer {
   private:
    zmq::context_t context;                ///< ZeroMQ context for managing socket connections.
    zmq::socket_t socket;                  ///< ZeroMQ socket for communication.
    std::string address;                   ///< Server address.
    std::optional<zmq::socket_t> monitor;  ///< Connection events, until waitForPeer() is done.
    std::shared_ptr<ChildProcess> peer;    ///< Process serving the socket, if known.
    std::chrono::milliseconds replyTimeout;  ///< Reply timeout, 0 for no limit.
    std::string failure;  ///< First transport error; the connection is unusable once set.

    std::string peerName() const;
    void checkUsable(const std::string& operation);
    [[noreturn]] void fail(const std::string& operation, const std::string& reason);
    void checkPeerAlive(const std::string& operation);
    void checkDeadline(const std::string& operation,
                       std::chrono::steady_clock::time_point start, const char* waitingFor);
    void sendPart(zmq::message_t& message, zmq::send_flags flags, const std::string& operation);
    zmq::message_t receiveReply(const std::string& operation);
    zmq::message_t request(const std::string& operation, const std::string& payload,
                           const std::vector<uint8_t>* data = nullptr);
    void stopMonitor();

   public:
    /**
     * @brief Constructor for ZmqServer.
     *
     * Initializes a new ZeroMQ server connection with the given address.
     */
    ZmqServer(std::string address);

    ZmqServer() = delete;

    /**
     * @brief Sets the process that serves the socket.
     *
     * Requests then fail as soon as this process is gone, instead of waiting for the timeout.
     *
     * @param process The process, or nullptr to stop checking.
     */
    void setPeer(std::shared_ptr<ChildProcess> process);

    /**
     * @brief Sets how long a request waits for its reply.
     *
     * @param timeout The timeout; 0 means no limit.
     */
    void setReplyTimeout(std::chrono::milliseconds timeout);

    /**
     * @brief Returns how long a request waits for its reply; 0 means no limit.
     */
    std::chrono::milliseconds getReplyTimeout() const;

    /**
     * @brief Waits until the socket is connected to the server.
     *
     * Sends nothing. Throws if the peer process ends first or if @p timeout (0 for no limit)
     * passes. Returns at once if the connection was already seen.
     *
     * @param timeout How long to wait.
     */
    void waitForPeer(std::chrono::milliseconds timeout);

    /**
     * @brief Returns true while no transport error has made the connection unusable.
     */
    bool usable() const;

    /**
     * @brief Reads a timeout in milliseconds from an environment variable.
     *
     * @param name The variable name.
     * @param fallback The value used when the variable is unset or not a non-negative integer.
     * @return The timeout; 0 means no limit.
     */
    static std::chrono::milliseconds timeoutFromEnv(const char* name,
                                                    std::chrono::milliseconds fallback);

    /**
     * @brief Sends a named buffer to the server.
     *
     * @param name The name identifier for the buffer.
     * @param buffer The data buffer to send.
     */
    void sendBuffer(const std::string& name, const std::vector<uint8_t>& buffer);

    /**
     * @brief Sends a JSON command to the server.
     *
     * @param command The JSON object representing the command to send.
     */
    void sendCommand(const Json::Value& command);

    /**
     * @brief Fetches a scalar value from the server.
     *
     * @param function The function name associated with the scalar value.
     * @param argIdx The argument index or identifier.
     * @return The requested scalar value.
     */
    uint32_t fetchScalar(const std::string& function, const std::string& argIdx);

    /**
     * @brief Fetches a scalar value from the server with an optional register offset hint.
     *
     * The offset is used by EMU runtimes that support manifest route disambiguation for split
     * registers (e.g., low/high words of 64-bit AXI-Lite values).
     *
     * @param function The function name associated with the scalar value.
     * @param argIdx The argument index or identifier.
     * @param offset The kernel register offset being read.
     * @return The requested scalar value.
     */
    uint32_t fetchScalar(const std::string& function, const std::string& argIdx, uint32_t offset);

    /**
     * @brief Reads an emulated kernel register by function instance and register offset.
     *
     * @param function The kernel instance name.
     * @param offset The AXI-Lite register offset.
     * @return The 32-bit register value.
     */
    uint32_t readRegister(const std::string& function, uint32_t offset);

    /**
     * @brief Fetches a named buffer from the server.
     *
     * @param name The name identifier of the buffer to fetch.
     * @return The requested buffer data.
     */
    std::vector<uint8_t> fetchBuffer(const std::string& name);

    /**
     * @brief Sends a stream to the server.
     *
     * @param name The name identifier for the stream.
     * @param buffer The data buffer to stream.
     */
    void sendStream(const std::string& name, const std::vector<uint8_t>& buffer);

    /**
     * @brief Fetches a stream from the server.
     *
     * @param name The name identifier of the stream to fetch.
     * @param size The size of the data to fetch.
     * @return The requested stream data.
     */
    std::vector<uint8_t> fetchStream(const std::string& name, size_t size);

    /**
     * @brief Fetches a scalar value from a simulation at a specific address.
     *
     * @param addr The memory address to read from.
     * @return The scalar value read from the specified address.
     */
    uint32_t fetchScalarSim(uint64_t addr);

    /**
     * @brief Fetches buffer data from a simulation at a specific address.
     *
     * @param addr The starting memory address to read from.
     * @param size The size of the buffer to read.
     * @param buffer Reference to the buffer where data will be stored.
     */
    void fetchBufferSim(uint64_t addr, uint64_t size, std::vector<uint8_t>& buffer);

    /**
     * @brief Sends buffer data to a simulation at a specific address.
     *
     * @param addr The starting memory address to write to.
     * @param buffer The buffer containing data to write.
     */
    void sendBufferSim(uint64_t addr, const std::vector<uint8_t>& buffer);

    /**
     * @brief Sends a scalar value to a specific memory address.
     *
     * @param addr The memory address to write to.
     * @param value The value to write.
     */
    void sendScalar(uint64_t addr, uint32_t value);

    /**
     * @brief Deleted copy constructor.
     *
     * ZmqServer objects cannot be copied to prevent multiple ownership of socket resources.
     */
    ZmqServer(const ZmqServer&) = delete;

    /**
     * @brief Deleted copy assignment operator.
     *
     * ZmqServer objects cannot be copy-assigned to prevent multiple ownership of socket resources.
     *
     * @return Reference to this ZmqServer.
     */
    ZmqServer& operator=(const ZmqServer&) = delete;

    /**
     * @brief Default move constructor.
     *
     * Enables moving ZmqServer objects, transferring ownership of resources.
     */
    ZmqServer(ZmqServer&&) = default;

    /**
     * @brief Default move assignment operator.
     *
     * Enables move-assigning ZmqServer objects, transferring ownership of resources.
     *
     * @return Reference to this ZmqServer.
     */
    ZmqServer& operator=(ZmqServer&&) = default;
};

}  // namespace vrt

#endif  // VRT_ZMQ_SERVER_HPP
