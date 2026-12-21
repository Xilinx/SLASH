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

#include <iostream>
#include <cstring>

#include <vrt/device.hpp>
#include <vrt/buffer.hpp>
#include <vrt/kernel.hpp>

int main(int argc, char* argv[]) {
    try {
        if (argc < 3 || argc > 4) {
            std::cerr << "Usage: " << argv[0] << " <BDF> <vrtbin file> [2|4]" << std::endl
                      << "  2: eth_0 and eth_2 (config.cfg, default); "
                      << "4: eth_0 to eth_3 (config_4port.cfg)" << std::endl;
            return 1;
        }
        std::string bdf = argv[1];
        std::string vrtbinFile = argv[2];
        int ports = argc == 4 ? std::stoi(argv[3]) : 2;
        if (ports != 2 && ports != 4) {
            std::cerr << "Port count must be 2 or 4" << std::endl;
            return 1;
        }
        vrt::utils::Logger::setLogLevel(vrt::utils::LogLevel::DEBUG);

        vrt::Device device(bdf, vrtbinFile);
        // traffic_producer_<i> sends on eth_0, eth_2, eth_1, eth_3 (config*.cfg).
        const uint32_t flits[] = {101, 85, 67, 43};
        for (int i = 0; i < ports; i++) {
            vrt::Kernel producer(device, "traffic_producer_" + std::to_string(i));
            producer.start(flits[i], i);
            producer.wait();
        }
        device.cleanup();
     } catch (std::exception const& e) {
        std::cerr << "Exception: " << e.what() << std::endl;
        return 1;
    }
}