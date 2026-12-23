/**
 * The MIT License (MIT)
 * Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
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

// A stand-in for vpp_emu and vpp_sim that can fail on purpose, for the runtime process tests.
// It is started the same way as the real executables: argv[1] is the ZeroMQ address to bind.
// The environment variable VRT_FAKE_RUNTIME_MODE selects what it does:
//   serve       answer every request (the default): "0" to fetch and read_register, "OK"
//               to anything else, and exit with status 0 after answering "exit";
//   exit:<n>    exit with status n before opening the socket;
//   hang        never open the socket and ignore SIGTERM;
//   crash:<n>   answer n requests, then abort() on the next one;
//   stall:<n>   answer n requests, then stop answering and ignore SIGTERM.

#include <json/json.h>
#include <signal.h>
#include <unistd.h>

#include <cstdlib>
#include <iostream>
#include <string>
#include <zmq.hpp>

namespace {

void sleepForever() {
    while (true) {
        ::pause();
    }
}

}  // namespace

int main(int argc, char** argv) {
    if (argc != 2) {
        std::cerr << "usage: " << argv[0] << " <zmq address>" << std::endl;
        return 2;
    }
    const char* env = std::getenv("VRT_FAKE_RUNTIME_MODE");
    std::string mode = env ? env : "serve";
    long limit = -1;
    const auto colon = mode.find(':');
    if (colon != std::string::npos) {
        limit = std::stol(mode.substr(colon + 1));
        mode = mode.substr(0, colon);
    }

    if (mode == "exit") {
        return static_cast<int>(limit);
    }
    if (mode == "hang") {
        ::signal(SIGTERM, SIG_IGN);
        sleepForever();
    }

    zmq::context_t context(1);
    zmq::socket_t socket(context, ZMQ_REP);
    socket.bind(argv[1]);

    long served = 0;
    while (true) {
        zmq::message_t request;
        if (!socket.recv(request, zmq::recv_flags::none)) {
            continue;
        }
        while (socket.get(zmq::sockopt::rcvmore)) {
            zmq::message_t part;
            (void)socket.recv(part, zmq::recv_flags::none);
        }

        if (limit >= 0 && served >= limit) {
            if (mode == "crash") {
                std::abort();
            }
            if (mode == "stall") {
                ::signal(SIGTERM, SIG_IGN);
                sleepForever();
            }
        }
        ++served;

        Json::Value root;
        Json::Reader reader;
        reader.parse(std::string(static_cast<char*>(request.data()), request.size()), root);
        const std::string command = root.isObject() ? root["command"].asString() : "";
        const std::string reply = (command == "fetch" || command == "read_register") ? "0" : "OK";
        socket.send(zmq::buffer(reply), zmq::send_flags::none);
        if (command == "exit") {
            return 0;
        }
    }
}
