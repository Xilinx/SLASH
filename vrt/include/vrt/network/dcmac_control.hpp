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
 * @file dcmac_control.hpp
 * @brief DCMAC control behind the service layer: the fixed register layout and the link and
 *        rate sequences that vrt::Port uses.
 *
 * The service layer puts its control registers at fixed addresses in PF2 BAR2 (the device's
 * 0x203_0000_0000 window, docs/explanation/bar-address-map.rst):
 *
 *   - DCMAC d at 0x0200_0000 + 0x0100_0000 * d; its global block at +0, channel / port c's
 *     block at +0x1000 * (c + 1);
 *   - the sl_window_anchor AXI GPIO at 0x07FF_0000: bit d is the reset enable of DCMAC d,
 *     bit 2 + d its rate_100g ([network] dynamic_rate=1 only).
 *
 * system_map.xml lists only what the hardware contains (the cages and whether the DCMACs
 * switch rate); nothing here is read from it. The runtime-rate sequence is the one in the
 * Versal-DCMAC README ("Runtime rate").
 */

#ifndef VRT_NETWORK_DCMAC_CONTROL_HPP
#define VRT_NETWORK_DCMAC_CONTROL_HPP

#include <chrono>
#include <cstdint>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <vector>

#include <vrt/port.hpp>

namespace vrtd {
class BarFile;
}

namespace vrt::network {

/** @brief Byte offsets in PF2 BAR2 and register offsets of the service layer's DCMACs. */
namespace reg {
constexpr uint8_t BAR = 2;                        ///< PF2 BAR2, the service-layer window
constexpr uint64_t DCMAC_BASE[2] = {0x0200'0000, 0x0300'0000};
constexpr uint64_t ANCHOR_GPIO = 0x07FF'0000;     ///< sl_window_anchor GPIO_DATA
constexpr uint32_t RATE_BIT_BASE = 2;             ///< bit 2 + d: rate_100g of DCMAC d
constexpr uint32_t CHANNELS = 6;

/** @brief Offset of channel / port c's block inside a DCMAC. */
constexpr uint64_t block(uint32_t c) { return 0x1000ull * (c + 1); }

// global block
constexpr uint32_t GLOBAL_MODE = 0x004;
constexpr uint32_t ALL_CH_TICK_RX = 0x0F4;
constexpr uint32_t ALL_CH_TICK_TX = 0x0FC;
// channel / port block (PG369, dcmac_reg.py)
constexpr uint32_t FLUSH_RX = 0x030, FLUSH_TX = 0x038;
constexpr uint32_t TX_MODE = 0x040, RX_MODE = 0x044;
constexpr uint32_t CTL_RX = 0x0F0, CTL_TX = 0x0F8;   ///< [0] flexif, [1] serdes reset
constexpr uint32_t TICK_RX = 0x0F4, TICK_TX = 0x0FC;
constexpr uint32_t TX_MAC_RT = 0x104;                ///< [0] tx_local_fault
constexpr uint32_t TX_CHAN_STATS_READY = 0x108;
constexpr uint32_t RX_MAC_RT = 0x144;                ///< [0] remote fault, [1] local fault
constexpr uint32_t RX_CHAN_STATS_READY = 0x148;
constexpr uint32_t TX_STATS = 0x200, RX_STATS = 0x400;
constexpr uint32_t TX_PORT_STATS_READY = 0x808;
constexpr uint32_t RX_PHY_RT = 0xC04;                ///< [0] rx_status, [2] rx_aligned
constexpr uint32_t RX_PORT_STATS_READY = 0xC08;

/**
 * @brief What a DCMAC register read returns while the block cannot answer (for about a second
 *        after a switch to 200G). Bits 0 and 2 happen to be set: never a link that is up.
 */
constexpr uint32_t NO_RESPONSE = 0x0BAD'0BAD;

/** @brief (TX_MODE, RX_MODE) of a port. 200G is RS(544); 100G RS(528) or no FEC. */
std::pair<uint32_t, uint32_t> portModes(LinkSpeed speed, Fec fec);
}  // namespace reg

/** @brief (DCMAC, DCMAC port) of each cage. */
struct CagePort {
    uint32_t dcmac;
    uint32_t port;
};

/**
 * @brief DCMAC port of cage @p eth in a design that enables the cages @p eths (the linker's
 *        rule, service_layer_ctx.eth_ports): eth_0 and eth_1 are DCMAC0 ports 0 and 2, eth_3
 *        is DCMAC1 port 0, eth_2 is DCMAC1 port 0 on its own and port 2 when eth_3 is
 *        enabled too.
 * @throws std::invalid_argument for a cage the design does not enable.
 */
CagePort cagePort(uint32_t eth, const std::set<uint32_t>& eths);

/** @brief 32-bit register access at byte offsets of the service-layer BAR. */
class RegisterIo {
   public:
    virtual ~RegisterIo() = default;
    virtual uint32_t read32(uint64_t offset) = 0;
    virtual void write32(uint64_t offset, uint32_t value) = 0;
};

/** @brief RegisterIo over a vrtd BAR file; each access is one bracketed read or write. */
class BarRegisterIo : public RegisterIo {
    std::shared_ptr<vrtd::BarFile> bar;

   public:
    explicit BarRegisterIo(std::shared_ptr<vrtd::BarFile> bar);
    uint32_t read32(uint64_t offset) override;
    void write32(uint64_t offset, uint32_t value) override;
};

/** @brief Clock and sleep, replaceable in tests. */
struct Timing {
    std::function<std::chrono::steady_clock::time_point()> now = std::chrono::steady_clock::now;
    std::function<void(std::chrono::microseconds)> sleep;  ///< default: std::this_thread
};

/**
 * @brief The service layer's DCMACs for one device: link status, enable, rate and counters
 *        of each cage the design has. Thread-safe; the anchor GPIO is changed by
 *        read-modify-write, which is serialised in the process and, with a lock file, across
 *        processes.
 */
class DcmacControl {
    std::unique_ptr<RegisterIo> io;
    std::set<uint32_t> eths;
    bool dynamicRate;
    std::map<uint32_t, CagePort> cages;
    std::map<uint32_t, std::vector<uint32_t>> portsOf;  ///< DCMAC -> its DCMAC ports
    Timing timing;
    std::string lockPath;
    std::recursive_mutex mutex;

    uint32_t rd(uint32_t dcmac, uint64_t off);
    void wr(uint32_t dcmac, uint64_t off, uint32_t value);
    void setAnchorBit(uint32_t bit, bool value);
    void writeModes(uint32_t dcmac, LinkSpeed speed, Fec fec);
    void restart(uint32_t dcmac, Fec fec);
    void switchRate(uint32_t dcmac, LinkSpeed speed, Fec fec);
    void checkSpeed(LinkSpeed speed, Fec fec) const;
    void tick(uint32_t dcmac, uint32_t port, bool tx);
    uint64_t rd64(uint32_t dcmac, uint64_t off);
    bool waitUpLocked(uint32_t eth, std::chrono::milliseconds timeout);

   public:
    /**
     * @param io       access to the service-layer BAR
     * @param eths     the cages the design enables (system_map.xml)
     * @param dynamicRate whether the design was linked with [network] dynamic_rate=1
     * @param timing   clock and sleep (tests)
     * @param lockPath file locked around anchor changes; empty: in-process lock only
     */
    DcmacControl(std::unique_ptr<RegisterIo> io, std::set<uint32_t> eths, bool dynamicRate,
                 Timing timing = {}, std::string lockPath = "");

    const std::set<uint32_t>& cagesInDesign() const { return eths; }
    bool hasDynamicRate() const { return dynamicRate; }
    CagePort cage(uint32_t eth) const;
    std::vector<uint32_t> sharesSpeedWith(uint32_t eth) const;

    LinkStatus status(uint32_t eth);
    bool waitUp(uint32_t eth, std::chrono::milliseconds timeout);
    void setEnabled(uint32_t eth, bool enabled);
    LinkSpeed speed(uint32_t eth);
    /** @brief Switches the DCMAC of @p eth (both its cages); does not wait for the link. */
    void setSpeed(uint32_t eth, LinkSpeed speed, Fec fec);
    /**
     * @brief Switches every DCMAC of the design, then waits up to @p wait for the cages whose
     *        link was up before; at 100G a DCMAC with such a cage still down gets its reset
     *        sequence rerun, up to @p tries times.
     * @return true if every cage that was up before is up again.
     */
    bool setSpeedAll(LinkSpeed speed, Fec fec, std::chrono::milliseconds wait, unsigned tries);
    PortStats stats(uint32_t eth);
};

}  // namespace vrt::network

#endif  // VRT_NETWORK_DCMAC_CONTROL_HPP
