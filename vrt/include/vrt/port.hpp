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

/**
 * @file port.hpp
 * @brief Port class — an Ethernet port (QSFP cage) of the service layer.
 */

#ifndef VRT_PORT_HPP
#define VRT_PORT_HPP

#include <chrono>
#include <cstdint>
#include <memory>
#include <vector>

namespace vrt {

namespace network {
class DcmacControl;
}

/** @brief Line rate of a port. Both ports of a DCMAC always run at the same rate. */
enum class LinkSpeed {
    G100,  ///< 100GbE, four lanes
    G200,  ///< 200GbE, four lanes (the rate after the design is loaded)
};

/** @brief Forward error correction at 100G. 200G always uses RS(544). */
enum class Fec {
    RS,    ///< RS(528) at 100G (100GBASE-SR4 / CR4), RS(544) at 200G
    None,  ///< no FEC; 100G only
};

/** @brief Link state of a port, read from the DCMAC. */
struct LinkStatus {
    bool up = false;            ///< rxStatus and rxAligned set, no local fault, block answers
    bool rxStatus = false;      ///< PCS receive status
    bool rxAligned = false;     ///< lanes aligned
    bool localFault = false;    ///< transmitter sends local fault (no receive link)
    bool remoteFault = false;   ///< the peer reports a remote fault
    bool responding = true;     ///< false while the DCMAC block cannot answer (after a switch)
    LinkSpeed speed = LinkSpeed::G200;
    uint32_t rawRxPhy = 0;      ///< RX PHY real-time status register
    uint32_t rawTxMac = 0;      ///< TX MAC real-time status register
};

/** @brief Frame counters of a port since the previous stats() call. */
struct PortStats {
    uint64_t txPackets = 0;
    uint64_t txGoodPackets = 0;
    uint64_t txGoodBytes = 0;
    uint64_t txBadFcs = 0;
    uint64_t rxPackets = 0;
    uint64_t rxGoodPackets = 0;
    uint64_t rxBytes = 0;
    uint64_t rxGoodBytes = 0;
    uint64_t rxBadFcs = 0;
};

/**
 * @brief An Ethernet port (QSFP cage eth_N) of a design linked with [network] eth_N=1.
 *
 * Obtained from vrt::Device::getPort() / getPorts(); a cheap handle that can be copied. Only
 * on hardware: there is no DCMAC model in emulation or simulation.
 */
class Port {
    std::shared_ptr<network::DcmacControl> control;
    uint32_t eth = 0;

   public:
    Port(std::shared_ptr<network::DcmacControl> control, uint32_t eth);

    /** @brief The cage index N of eth_N, as in [network]. */
    uint32_t index() const { return eth; }

    /** @brief Current link state. */
    LinkStatus status();

    /**
     * @brief Waits until the link is up.
     * @return true if it came up within @p timeout.
     */
    bool waitUp(std::chrono::milliseconds timeout = std::chrono::seconds(3));

    /**
     * @brief Holds the port's channels in reset (false) or releases them (true). A disabled
     *        port sends nothing, so the peer sees the link go down. Does not wait; use
     *        waitUp() after enabling.
     */
    void setEnabled(bool enabled);

    /** @brief Current line rate (that of the port's DCMAC). */
    LinkSpeed speed();

    /**
     * @brief Switches the port's DCMAC to @p speed (about half a second). This also changes
     *        every port in sharesSpeedWith(). Does not wait for the link: its peer may be on
     *        another DCMAC that has not switched yet; call waitUp() once both sides have, or
     *        use vrt::Device::setSpeed() to switch every port and wait.
     *
     * @throws std::runtime_error if the design was linked without [network] dynamic_rate=1.
     * @throws std::invalid_argument for Fec::None at 200G.
     */
    void setSpeed(LinkSpeed speed, Fec fec = Fec::RS);

    /** @brief The other cages of the design on the same DCMAC, which share its rate. */
    std::vector<uint32_t> sharesSpeedWith() const;

    /** @brief Frame counters since the previous call (the first call: since load). */
    PortStats stats();

    /** @brief Restarts the counters; the next stats() counts from now. */
    void clearStats() { stats(); }
};

}  // namespace vrt

#endif  // VRT_PORT_HPP
