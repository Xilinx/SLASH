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
#include <vrt/port.hpp>

int main(int argc, char* argv[]) {
    try {
        if (argc < 3 || argc > 5) {
            std::cerr << "Usage: " << argv[0] << " <BDF> <vrtbin file> [2|4] [100|200]" << std::endl
                      << "  2: eth_0 and eth_2 (config.cfg, default); "
                      << "4: eth_0 to eth_3 (config_4port.cfg)" << std::endl
                      << "  100|200: switch every DCMAC to that rate first "
                      << "(config_4port_dyn.cfg, [network] dynamic_rate=1)" << std::endl;
            return 1;
        }
        std::string bdf = argv[1];
        std::string vrtbinFile = argv[2];
        int ports = argc >= 4 ? std::stoi(argv[3]) : 2;
        if (ports != 2 && ports != 4) {
            std::cerr << "Port count must be 2 or 4" << std::endl;
            return 1;
        }
        int rate = argc == 5 ? std::stoi(argv[4]) : 0;
        if (rate != 0 && rate != 100 && rate != 200) {
            std::cerr << "Rate must be 100 or 200" << std::endl;
            return 1;
        }
        vrt::utils::Logger::setLogLevel(vrt::utils::LogLevel::DEBUG);

        vrt::Device device(bdf, vrtbinFile);
        if (rate != 0) {
            // every DCMAC switches before the wait: a cable may join cages of different DCMACs
            const bool up =
                device.setSpeed(rate == 100 ? vrt::LinkSpeed::G100 : vrt::LinkSpeed::G200);
            std::cout << rate << "G: " << (up ? "links up" : "a link stayed down") << std::endl;
        }
        for (vrt::Port& port : device.getPorts()) {
            vrt::LinkStatus st = port.status();
            std::cout << "eth_" << port.index() << ": "
                      << (st.speed == vrt::LinkSpeed::G100 ? "100G" : "200G")
                      << (st.up ? " up" : " down") << std::endl;
            port.clearStats();
        }
        // traffic_producer_<i> sends on eth_0, eth_2, eth_1, eth_3 (config*.cfg).
        const uint32_t flits[] = {101, 85, 67, 43};
        for (int i = 0; i < ports; i++) {
            vrt::Kernel producer(device, "traffic_producer_" + std::to_string(i));
            producer.start(flits[i], i);
            producer.wait();
        }
        for (vrt::Port& port : device.getPorts()) {
            vrt::PortStats st = port.stats();
            std::cout << "eth_" << port.index() << ": tx " << st.txPackets << " frames "
                      << st.txGoodBytes << " bytes, rx " << st.rxPackets << " frames "
                      << st.rxBytes << " bytes, " << st.rxBadFcs << " bad FCS" << std::endl;
        }
        device.cleanup();
     } catch (std::exception const& e) {
        std::cerr << "Exception: " << e.what() << std::endl;
        return 1;
    }
}