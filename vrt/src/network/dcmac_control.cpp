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

#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

#include <stdexcept>
#include <thread>
#include <vrt/network/dcmac_control.hpp>
#include <vrt/utils/logger.hpp>
#include <vrtd/bar_file.hpp>

namespace vrt::network {

using namespace std::chrono_literals;
using std::chrono::milliseconds;

std::pair<uint32_t, uint32_t> reg::portModes(LinkSpeed speed, Fec fec) {
    if (speed == LinkSpeed::G200) {
        if (fec != Fec::RS) {
            throw std::invalid_argument("200G always uses RS(544) FEC");
        }
        return {0x0008'0211, 0x0008'1801};
    }
    // 100G: TX[4] / RX[11] 100G mode, [20:16] FEC (RS(528) = 0b00101), TX[22]
    // ctl_tx_fec_four_lane_pmd: RS(528) framing for a four-lane PMD (100GBASE-SR4 / CR4);
    // without it a V80 links with itself but not with a standard peer (a ConnectX-5).
    const uint32_t f = fec == Fec::RS ? 0b00101u : 0u;
    const uint32_t fourLane = fec == Fec::RS ? 1u : 0u;
    return {1u << 4 | f << 16 | fourLane << 22, 1u << 11 | f << 16};
}

CagePort cagePort(uint32_t eth, const std::set<uint32_t>& eths) {
    if (eths.count(eth) == 0) {
        std::string list;
        for (uint32_t e : eths) list += (list.empty() ? "" : ", ") + std::string("eth_") +
                                        std::to_string(e);
        throw std::invalid_argument("eth_" + std::to_string(eth) +
                                    " is not in this design (cages: " +
                                    (list.empty() ? "none" : list) + ")");
    }
    switch (eth) {
        case 0: return {0, 0};
        case 1: return {0, 2};
        case 2: return {1, eths.count(3) ? 2u : 0u};
        case 3: return {1, 0};
        default: throw std::invalid_argument("the V80 has eth_0 to eth_3");
    }
}

BarRegisterIo::BarRegisterIo(std::shared_ptr<vrtd::BarFile> bar) : bar(std::move(bar)) {
    if (this->bar->getLen() < reg::ANCHOR_GPIO + 4) {
        throw std::runtime_error("service-layer BAR is smaller than the DCMAC register window");
    }
}

uint32_t BarRegisterIo::read32(uint64_t offset) {
    auto p = bar->getPtr<uint32_t>(vrtd::BarFile::Direction::Read, static_cast<size_t>(offset));
    return *p;
}

void BarRegisterIo::write32(uint64_t offset, uint32_t value) {
    auto p = bar->getPtr<uint32_t>(vrtd::BarFile::Direction::Write, static_cast<size_t>(offset));
    *p = value;
}

namespace {
/** @brief flock() on a file for the life of the object; nothing for an empty path. */
class FileLock {
    int fd = -1;

   public:
    explicit FileLock(const std::string& path) {
        if (path.empty()) return;
        const mode_t old = umask(0);
        fd = open(path.c_str(), O_RDWR | O_CREAT | O_CLOEXEC, 0666);
        umask(old);
        if (fd < 0 || flock(fd, LOCK_EX) != 0) {
            if (fd >= 0) close(fd);
            throw std::runtime_error("cannot lock " + path);
        }
    }
    ~FileLock() {
        if (fd >= 0) {
            flock(fd, LOCK_UN);
            close(fd);
        }
    }
    FileLock(const FileLock&) = delete;
    FileLock& operator=(const FileLock&) = delete;
};
}  // namespace

DcmacControl::DcmacControl(std::unique_ptr<RegisterIo> io, std::set<uint32_t> eths,
                           bool dynamicRate, Timing timing, std::string lockPath)
    : io(std::move(io)),
      eths(std::move(eths)),
      dynamicRate(dynamicRate),
      timing(std::move(timing)),
      lockPath(std::move(lockPath)) {
    if (!this->timing.now) this->timing.now = std::chrono::steady_clock::now;
    if (!this->timing.sleep) {
        this->timing.sleep = [](std::chrono::microseconds d) { std::this_thread::sleep_for(d); };
    }
    for (uint32_t e : this->eths) {
        CagePort c = cagePort(e, this->eths);
        cages[e] = c;
        portsOf[c.dcmac].push_back(c.port);
    }
}

uint32_t DcmacControl::rd(uint32_t dcmac, uint64_t off) {
    return io->read32(reg::DCMAC_BASE[dcmac] + off);
}

void DcmacControl::wr(uint32_t dcmac, uint64_t off, uint32_t value) {
    io->write32(reg::DCMAC_BASE[dcmac] + off, value);
}

uint64_t DcmacControl::rd64(uint32_t dcmac, uint64_t off) {
    return static_cast<uint64_t>(rd(dcmac, off)) | static_cast<uint64_t>(rd(dcmac, off + 4)) << 32;
}

void DcmacControl::setAnchorBit(uint32_t bit, bool value) {
    FileLock lock(lockPath);
    const uint32_t v = io->read32(reg::ANCHOR_GPIO);
    io->write32(reg::ANCHOR_GPIO, (v & ~(1u << bit)) | (static_cast<uint32_t>(value) << bit));
}

CagePort DcmacControl::cage(uint32_t eth) const { return cagePort(eth, eths); }

std::vector<uint32_t> DcmacControl::sharesSpeedWith(uint32_t eth) const {
    const uint32_t d = cage(eth).dcmac;
    std::vector<uint32_t> out;
    for (const auto& [e, c] : cages) {
        if (e != eth && c.dcmac == d) out.push_back(e);
    }
    return out;
}

LinkSpeed DcmacControl::speed(uint32_t eth) {
    const uint32_t d = cage(eth).dcmac;
    if (!dynamicRate) return LinkSpeed::G200;
    std::lock_guard<std::recursive_mutex> g(mutex);
    return (io->read32(reg::ANCHOR_GPIO) >> (reg::RATE_BIT_BASE + d) & 1) ? LinkSpeed::G100
                                                                          : LinkSpeed::G200;
}

LinkStatus DcmacControl::status(uint32_t eth) {
    const CagePort c = cage(eth);
    std::lock_guard<std::recursive_mutex> g(mutex);
    const uint64_t b = reg::block(c.port);
    LinkStatus s;
    s.rawRxPhy = rd(c.dcmac, b + reg::RX_PHY_RT);
    s.rawTxMac = rd(c.dcmac, b + reg::TX_MAC_RT);
    const uint32_t rxMac = rd(c.dcmac, b + reg::RX_MAC_RT);
    s.responding = s.rawRxPhy != reg::NO_RESPONSE && s.rawTxMac != reg::NO_RESPONSE &&
                   rxMac != reg::NO_RESPONSE;
    s.speed = speed(eth);
    if (!s.responding) return s;
    s.rxStatus = s.rawRxPhy & 1;
    s.rxAligned = s.rawRxPhy >> 2 & 1;
    s.localFault = s.rawTxMac & 1;
    s.remoteFault = rxMac & 1;
    s.up = s.rxStatus && s.rxAligned && !s.localFault;
    return s;
}

bool DcmacControl::waitUpLocked(uint32_t eth, milliseconds timeout) {
    const auto end = timing.now() + timeout;
    while (timing.now() < end) {
        if (status(eth).up) return true;
        timing.sleep(50ms);
    }
    return status(eth).up;
}

bool DcmacControl::waitUp(uint32_t eth, milliseconds timeout) {
    cage(eth);
    std::lock_guard<std::recursive_mutex> g(mutex);
    return waitUpLocked(eth, timeout);
}

void DcmacControl::setEnabled(uint32_t eth, bool enabled) {
    const CagePort c = cage(eth);
    std::lock_guard<std::recursive_mutex> g(mutex);
    for (uint32_t ch : {c.port, c.port + 1}) {
        wr(c.dcmac, reg::block(ch) + reg::CTL_RX, enabled ? 0 : 3);
        wr(c.dcmac, reg::block(ch) + reg::CTL_TX, enabled ? 0 : 3);
    }
}

void DcmacControl::writeModes(uint32_t dcmac, LinkSpeed speed, Fec fec) {
    // README "Runtime rate" steps 4-6: every DCMAC reset, port modes, release.
    std::vector<uint64_t> blocks{0};
    for (uint32_t ch = 0; ch < reg::CHANNELS; ++ch) blocks.push_back(reg::block(ch));
    for (uint64_t b : blocks) {
        wr(dcmac, b + reg::CTL_RX, 0xFFFF'FFFF);
        wr(dcmac, b + reg::CTL_TX, 0xFFFF'FFFF);
    }
    if (speed == LinkSpeed::G100) {  // down to 100G on every channel first
        const auto [tx, rx] = reg::portModes(LinkSpeed::G100, fec);
        for (size_t i = 1; i < blocks.size(); ++i) {
            wr(dcmac, blocks[i] + reg::TX_MODE, tx);
            wr(dcmac, blocks[i] + reg::RX_MODE, rx);
        }
    }
    const auto [tx, rx] = reg::portModes(speed, fec);
    for (uint32_t p : portsOf[dcmac]) {
        wr(dcmac, reg::block(p) + reg::TX_MODE, tx);
        wr(dcmac, reg::block(p) + reg::RX_MODE, rx);
    }
    for (uint64_t b : blocks) {
        wr(dcmac, b + reg::CTL_RX, 0);
        wr(dcmac, b + reg::CTL_TX, 0);
    }
}

void DcmacControl::restart(uint32_t dcmac, Fec fec) {
    // Rerun the DCMAC's reset sequence (GT and DCMAC resets) at the current rate. It resets
    // the DCMAC registers too, so the port modes are written again afterwards.
    const LinkSpeed s =
        dynamicRate && (io->read32(reg::ANCHOR_GPIO) >> (reg::RATE_BIT_BASE + dcmac) & 1)
            ? LinkSpeed::G100
            : LinkSpeed::G200;
    setAnchorBit(dcmac, false);
    timing.sleep(10ms);
    setAnchorBit(dcmac, true);
    timing.sleep(500ms);
    writeModes(dcmac, s, s == LinkSpeed::G200 ? Fec::RS : fec);
}

void DcmacControl::checkSpeed(LinkSpeed speed, Fec fec) const {
    if (!dynamicRate) {
        throw std::runtime_error(
            "setSpeed: not supported on this platform (the design was linked without "
            "[network] dynamic_rate=1)");
    }
    reg::portModes(speed, fec);  // rejects Fec::None at 200G before touching the hardware
}

void DcmacControl::switchRate(uint32_t d, LinkSpeed speed, Fec fec) {
    // Versal-DCMAC README "Runtime rate", steps 1-6.
    std::vector<uint64_t> chans;
    for (uint32_t p : portsOf[d]) {
        chans.push_back(reg::block(p));
        chans.push_back(reg::block(p + 1));
    }
    for (uint64_t b : chans) {
        wr(d, b + reg::FLUSH_RX, 1);
        wr(d, b + reg::FLUSH_TX, 1);
    }
    timing.sleep(1ms);
    for (uint64_t b : chans) {
        wr(d, b + reg::CTL_RX, 3);
        wr(d, b + reg::CTL_TX, 3);
    }
    setAnchorBit(reg::RATE_BIT_BASE + d, speed == LinkSpeed::G100);
    timing.sleep(500ms);  // GT quads: new line rate, their reset done
    writeModes(d, speed, fec);
    timing.sleep(1ms);
    for (uint64_t b : chans) {
        wr(d, b + reg::FLUSH_RX, 0);
        wr(d, b + reg::FLUSH_TX, 0);
    }
}

void DcmacControl::setSpeed(uint32_t eth, LinkSpeed speed, Fec fec) {
    const CagePort c = cage(eth);
    checkSpeed(speed, fec);
    std::lock_guard<std::recursive_mutex> g(mutex);
    switchRate(c.dcmac, speed, fec);
}

bool DcmacControl::setSpeedAll(LinkSpeed speed, Fec fec, milliseconds wait, unsigned tries) {
    checkSpeed(speed, fec);
    std::lock_guard<std::recursive_mutex> g(mutex);
    // A cable may join cages of different DCMACs (or of another card): switch every DCMAC
    // before waiting, and wait only for cages that had a link, i.e. a peer.
    std::vector<uint32_t> expected;
    for (uint32_t e : eths)
        if (status(e).up) expected.push_back(e);
    for (const auto& [d, ports] : portsOf) switchRate(d, speed, fec);

    auto down = [&](milliseconds timeout) {
        std::set<uint32_t> dcmacs;
        const auto end = timing.now() + timeout;
        while (true) {
            dcmacs.clear();
            for (uint32_t e : expected)
                if (!status(e).up) dcmacs.insert(cages[e].dcmac);
            if (dcmacs.empty() || timing.now() >= end) return dcmacs;
            timing.sleep(50ms);
        }
    };
    std::set<uint32_t> dcmacs = down(wait);
    // At 200G the reset controller recovers a port by itself; at 100G that recovery is
    // paused, so rerun the reset sequence of a DCMAC whose cage stays down.
    for (unsigned i = 0; !dcmacs.empty() && speed == LinkSpeed::G100 && i < tries; ++i) {
        for (uint32_t d : dcmacs) {
            utils::Logger::log(utils::LogLevel::INFO, __PRETTY_FUNCTION__,
                               "100G link still down: DCMAC{} reset sequence {}/{}", d, i + 1,
                               tries);
            restart(d, fec);
        }
        dcmacs = down(wait);
    }
    return dcmacs.empty();
}

void DcmacControl::tick(uint32_t dcmac, uint32_t port, bool tx) {
    // Snapshot the counters (dcmac-reg-map v1.4). The port tick covers the MAC packet
    // counters only in fixed Ethernet mode; with GLOBAL_MODE ctl_*_independent_tsmac_and_phy_mode
    // set it ticks only the PHY counters and the MAC ones need ALL_CHANNEL_MAC_TICK_REG_*.
    // Exactly one of the two is issued: each tick restarts the counts.
    const uint64_t cb = reg::block(port);
    const uint32_t indepBit = tx ? 0 : 4, allSelBit = tx ? 1 : 5;
    const uint32_t allTick = tx ? reg::ALL_CH_TICK_TX : reg::ALL_CH_TICK_RX;
    const uint32_t modeOff = tx ? reg::TX_MODE : reg::RX_MODE, modeBit = tx ? 4 : 11;
    const uint32_t tickOff = tx ? reg::TICK_TX : reg::TICK_RX;
    const uint32_t gm = rd(dcmac, reg::GLOBAL_MODE);
    uint64_t ready;
    if (gm >> indepBit & 1) {
        wr(dcmac, reg::GLOBAL_MODE, gm | 1u << allSelBit);
        for (uint32_t v : {0u, 1u, 0u}) wr(dcmac, allTick, v);
        ready = cb + (tx ? reg::TX_CHAN_STATS_READY : reg::RX_CHAN_STATS_READY);
    } else {
        wr(dcmac, cb + modeOff, rd(dcmac, cb + modeOff) | 1u << modeBit);
        for (uint32_t v : {0u, 1u, 0u}) wr(dcmac, cb + tickOff, v);
        ready = cb + (tx ? reg::TX_PORT_STATS_READY : reg::RX_PORT_STATS_READY);
    }
    const auto end = timing.now() + 100ms;
    while ((rd(dcmac, ready) & 1) == 0 && timing.now() < end) timing.sleep(100us);
    timing.sleep(1ms);
}

PortStats DcmacControl::stats(uint32_t eth) {
    const CagePort c = cage(eth);
    std::lock_guard<std::recursive_mutex> g(mutex);
    const uint64_t txb = reg::block(c.port) + reg::TX_STATS;
    const uint64_t rxb = reg::block(c.port) + reg::RX_STATS;
    PortStats s;
    tick(c.dcmac, c.port, true);
    s.txGoodBytes = rd64(c.dcmac, txb + 0x08);
    s.txPackets = rd64(c.dcmac, txb + 0x10);
    s.txGoodPackets = rd64(c.dcmac, txb + 0x18);
    s.txBadFcs = rd64(c.dcmac, txb + 0x28);
    tick(c.dcmac, c.port, false);
    s.rxBytes = rd64(c.dcmac, rxb + 0x00);
    s.rxGoodBytes = rd64(c.dcmac, rxb + 0x08);
    s.rxPackets = rd64(c.dcmac, rxb + 0x10);
    s.rxGoodPackets = rd64(c.dcmac, rxb + 0x18);
    s.rxBadFcs = rd64(c.dcmac, rxb + 0x30);
    return s;
}

}  // namespace vrt::network
