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

// vrt::Port and network::DcmacControl against a fake service-layer register file and a fake
// clock: the fixed register layout, the cage map and the runtime-rate sequence of the
// Versal-DCMAC README.

#include <gtest/gtest.h>

#include <algorithm>
#include <functional>
#include <map>
#include <vector>
#include <vrt/network/dcmac_control.hpp>
#include <vrt/port.hpp>

using namespace std::chrono_literals;
using vrt::Fec;
using vrt::LinkSpeed;
using vrt::network::CagePort;
using vrt::network::DcmacControl;
namespace reg = vrt::network::reg;

namespace {

struct Access {
    bool write;
    uint64_t off;
    uint32_t value;
};

/** @brief Register file; reads of unwritten registers return 0, "ready" bits return 1. */
struct FakeIo : vrt::network::RegisterIo {
    std::map<uint64_t, uint32_t> regs;
    std::vector<Access> log;
    std::function<void(uint64_t, uint32_t)> onWrite;

    uint32_t read32(uint64_t off) override {
        const uint64_t inBlock = off & 0xFFF;
        if (inBlock == reg::TX_PORT_STATS_READY || inBlock == reg::RX_PORT_STATS_READY ||
            inBlock == reg::TX_CHAN_STATS_READY || inBlock == reg::RX_CHAN_STATS_READY) {
            return 1;
        }
        log.push_back({false, off, 0});
        auto it = regs.find(off);
        return it == regs.end() ? 0 : it->second;
    }
    void write32(uint64_t off, uint32_t value) override {
        regs[off] = value;
        log.push_back({true, off, value});
        if (onWrite) onWrite(off, value);
    }
};

uint64_t at(uint32_t dcmac, uint32_t block, uint32_t off) {
    return reg::DCMAC_BASE[dcmac] + reg::block(block) + off;
}

struct Fixture {
    FakeIo* io;  // owned by control
    std::shared_ptr<DcmacControl> control;
    std::chrono::steady_clock::time_point t{};
    std::chrono::microseconds slept{0};

    Fixture(std::set<uint32_t> eths, bool dynamicRate, uint32_t anchor = 0x3) {
        auto fake = std::make_unique<FakeIo>();
        io = fake.get();
        io->regs[reg::ANCHOR_GPIO] = anchor;
        vrt::network::Timing timing;
        timing.now = [this] { return t; };
        timing.sleep = [this](std::chrono::microseconds d) {
            t += d;
            slept += d;
        };
        control = std::make_shared<DcmacControl>(std::move(fake), std::move(eths), dynamicRate,
                                                 timing);
    }

    void link(uint32_t dcmac, uint32_t port, uint32_t rxPhy, uint32_t txMac = 0) {
        io->regs[at(dcmac, port, reg::RX_PHY_RT)] = rxPhy;
        io->regs[at(dcmac, port, reg::TX_MAC_RT)] = txMac;
    }

    std::vector<Access> writes() const {
        std::vector<Access> w;
        for (const auto& a : io->log)
            if (a.write) w.push_back(a);
        return w;
    }

    /** Index of the first write of @p value to @p off at or after @p from; -1 if none. */
    long find(uint64_t off, uint32_t value, long from = 0) const {
        auto w = writes();
        for (long i = from; i < static_cast<long>(w.size()); ++i)
            if (w[i].off == off && w[i].value == value) return i;
        return -1;
    }
};

}  // namespace

TEST(DcmacCageMap, FourCages) {
    std::set<uint32_t> all{0, 1, 2, 3};
    auto eq = [](CagePort c, uint32_t d, uint32_t p) { return c.dcmac == d && c.port == p; };
    EXPECT_TRUE(eq(vrt::network::cagePort(0, all), 0, 0));
    EXPECT_TRUE(eq(vrt::network::cagePort(1, all), 0, 2));
    EXPECT_TRUE(eq(vrt::network::cagePort(2, all), 1, 2));
    EXPECT_TRUE(eq(vrt::network::cagePort(3, all), 1, 0));
}

TEST(DcmacCageMap, Eth2AloneIsPort0) {
    EXPECT_EQ(vrt::network::cagePort(2, {2}).port, 0u);
    EXPECT_EQ(vrt::network::cagePort(2, {0, 2}).port, 0u);
    EXPECT_EQ(vrt::network::cagePort(2, {2, 3}).port, 2u);
}

TEST(DcmacCageMap, CageNotInDesignThrows) {
    EXPECT_THROW(vrt::network::cagePort(1, {0, 2}), std::invalid_argument);
    EXPECT_THROW(vrt::network::cagePort(4, {4}), std::invalid_argument);
}

TEST(DcmacModes, MatchTheDriver) {
    EXPECT_EQ(reg::portModes(LinkSpeed::G200, Fec::RS), std::make_pair(0x0008'0211u, 0x0008'1801u));
    EXPECT_EQ(reg::portModes(LinkSpeed::G100, Fec::RS), std::make_pair(0x0045'0010u, 0x0005'0800u));
    EXPECT_EQ(reg::portModes(LinkSpeed::G100, Fec::None), std::make_pair(0x10u, 0x800u));
    EXPECT_THROW(reg::portModes(LinkSpeed::G200, Fec::None), std::invalid_argument);
}

TEST(DcmacStatus, UpDownFaultAndNoResponse) {
    Fixture f({1, 3}, false);
    vrt::Port p(f.control, 1);
    f.link(0, 2, 0x5);
    EXPECT_TRUE(p.status().up);
    f.link(0, 2, 0x5, 1);  // tx local fault
    EXPECT_FALSE(p.status().up);
    EXPECT_TRUE(p.status().localFault);
    f.link(0, 2, 0x1);     // not aligned
    EXPECT_FALSE(p.status().up);
    // 0x0BAD0BAD has bits 0 and 2 set: still never up
    f.link(0, 2, reg::NO_RESPONSE, reg::NO_RESPONSE);
    auto s = p.status();
    EXPECT_FALSE(s.up);
    EXPECT_FALSE(s.responding);
    f.link(0, 2, 0x5);
    f.io->regs[at(0, 2, reg::RX_MAC_RT)] = reg::NO_RESPONSE;
    EXPECT_FALSE(p.status().up);
}

TEST(DcmacStatus, ReadsThePortsOwnBlock) {
    Fixture f({0, 1, 2, 3}, false);
    f.link(1, 2, 0x5);  // eth_2 with eth_3 enabled: DCMAC1 port 2
    EXPECT_TRUE(vrt::Port(f.control, 2).status().up);
    EXPECT_FALSE(vrt::Port(f.control, 3).status().up);
}

TEST(DcmacPort, ConstructionChecksTheCage) {
    Fixture f({1, 3}, true);
    EXPECT_THROW(vrt::Port(f.control, 0), std::invalid_argument);
    EXPECT_NO_THROW(vrt::Port(f.control, 3));
}

TEST(DcmacPort, SharesSpeedWithTheOtherCageOfItsDcmac) {
    Fixture all({0, 1, 2, 3}, true);
    EXPECT_EQ(vrt::Port(all.control, 0).sharesSpeedWith(), std::vector<uint32_t>{1});
    EXPECT_EQ(vrt::Port(all.control, 3).sharesSpeedWith(), std::vector<uint32_t>{2});
    Fixture two({1, 3}, true);
    EXPECT_TRUE(vrt::Port(two.control, 1).sharesSpeedWith().empty());
}

TEST(DcmacSpeed, FromTheAnchorRateBit) {
    Fixture f({0, 1, 2, 3}, true, 0x3 | 1u << 3);  // DCMAC1 at 100G
    EXPECT_EQ(vrt::Port(f.control, 0).speed(), LinkSpeed::G200);
    EXPECT_EQ(vrt::Port(f.control, 2).speed(), LinkSpeed::G100);
    Fixture fixed({0, 1, 2, 3}, false, 0xF);
    EXPECT_EQ(vrt::Port(fixed.control, 2).speed(), LinkSpeed::G200);
}

TEST(DcmacSpeed, WithoutDynamicRateNotSupported) {
    Fixture f({1, 3}, false);
    vrt::Port p(f.control, 1);
    for (auto call : std::vector<std::function<void()>>{
             [&] { p.setSpeed(LinkSpeed::G100); },
             [&] { f.control->setSpeedAll(LinkSpeed::G100, Fec::RS, 1s, 1); }}) {
        try {
            call();
            FAIL() << "setSpeed did not throw";
        } catch (const std::runtime_error& e) {
            EXPECT_NE(std::string(e.what()).find("not supported on this platform"),
                      std::string::npos);
        }
    }
    EXPECT_TRUE(f.writes().empty());
}

TEST(DcmacSpeed, NoFecAt200GRejectedBeforeTouchingHardware) {
    Fixture f({1, 3}, true);
    EXPECT_THROW(vrt::Port(f.control, 1).setSpeed(LinkSpeed::G200, Fec::None),
                 std::invalid_argument);
    EXPECT_TRUE(f.writes().empty());
}

TEST(DcmacSpeed, SwitchTo100GRunsTheReadmeSequence) {
    Fixture f({1, 3}, true, 0x3);
    vrt::Port p(f.control, 1);
    p.setSpeed(LinkSpeed::G100);  // switches, does not wait for the link

    // anchor: rate_100g of DCMAC0 (bit 2) set, the reset enables kept
    EXPECT_EQ(f.io->regs[reg::ANCHOR_GPIO], 0x7u);
    // only DCMAC0 is touched
    for (const auto& w : f.writes())
        EXPECT_TRUE(w.off < reg::DCMAC_BASE[1] || w.off == reg::ANCHOR_GPIO) << std::hex << w.off;

    // flush -> channel reset -> rate bit -> every DCMAC reset -> modes -> release -> unflush,
    // on the channels of DCMAC0 port 2 (blocks 2 and 3)
    const long flush = f.find(at(0, 2, reg::FLUSH_RX), 1);
    const long flush3 = f.find(at(0, 3, reg::FLUSH_TX), 1);
    const long ctl = f.find(at(0, 2, reg::CTL_RX), 3, flush);
    const long rate = f.find(reg::ANCHOR_GPIO, 0x7, ctl);
    const long global = f.find(reg::DCMAC_BASE[0] + reg::CTL_TX, 0xFFFF'FFFF, rate);
    const long allModes = f.find(at(0, 5, reg::TX_MODE), 0x0045'0010, global);
    const long mode = f.find(at(0, 2, reg::TX_MODE), 0x0045'0010, allModes);
    const long rxMode = f.find(at(0, 2, reg::RX_MODE), 0x0005'0800, allModes);
    const long release = f.find(at(0, 2, reg::CTL_RX), 0, mode);
    const long unflush = f.find(at(0, 2, reg::FLUSH_RX), 0, release);
    for (long i : {flush, flush3, ctl, rate, global, allModes, mode, rxMode, release, unflush})
        EXPECT_GE(i, 0);
    EXPECT_LT(flush, ctl);
    EXPECT_LT(unflush, static_cast<long>(f.writes().size()));
    // the GT quads get 0.5 s to change rate
    EXPECT_GE(f.slept, 500ms);
}

TEST(DcmacSpeed, BackTo200GWritesOnlyTheActivePorts) {
    Fixture f({0, 1, 2, 3}, true, 0x3 | 1u << 3);
    vrt::Port(f.control, 3).setSpeed(LinkSpeed::G200);
    EXPECT_EQ(f.io->regs[reg::ANCHOR_GPIO], 0x3u);
    EXPECT_GE(f.find(at(1, 0, reg::TX_MODE), 0x0008'0211), 0);
    EXPECT_GE(f.find(at(1, 2, reg::TX_MODE), 0x0008'0211), 0);
    EXPECT_EQ(f.find(at(1, 5, reg::TX_MODE), 0x0008'0211), -1);
    EXPECT_EQ(f.find(at(1, 5, reg::TX_MODE), 0x0045'0010), -1);
}

long resets(const Fixture& f, uint32_t bit) {
    long n = 0;
    for (const auto& w : f.writes())
        if (w.off == reg::ANCHOR_GPIO && !(w.value >> bit & 1)) ++n;
    return n;
}

TEST(DcmacSpeedAll, SwitchesEveryDcmacBeforeWaiting) {
    // QSFP1 <-> QSFP3: eth_1 (DCMAC0) and eth_3 (DCMAC1) are each other's peer, so neither
    // link can come up until both DCMACs run the new rate.
    Fixture f({1, 3}, true, 0x3);
    f.link(0, 2, 0x5);
    f.link(1, 0, 0x5);
    f.io->onWrite = [&](uint64_t off, uint32_t v) {
        if (off != reg::ANCHOR_GPIO) return;
        const bool r0 = v >> 2 & 1, r1 = v >> 3 & 1;
        const uint32_t s = r0 == r1 ? 0x107 : 0x200;
        f.link(0, 2, s);
        f.link(1, 0, s);
    };
    EXPECT_TRUE(f.control->setSpeedAll(LinkSpeed::G100, Fec::RS, 3s, 3));
    EXPECT_EQ(f.io->regs[reg::ANCHOR_GPIO], 0xFu);
    EXPECT_EQ(resets(f, 0) + resets(f, 1), 0);  // no reset sequence was needed
    EXPECT_LT(f.slept, 2s);
}

TEST(DcmacSpeedAll, WaitsOnlyForPortsThatWereUp) {
    Fixture f({0, 1, 2, 3}, true, 0x3);  // only eth_1 and eth_3 have a cable
    f.link(0, 2, 0x5);
    f.link(1, 0, 0x5);
    EXPECT_TRUE(f.control->setSpeedAll(LinkSpeed::G200, Fec::RS, 3s, 3));
    EXPECT_EQ(resets(f, 0) + resets(f, 1), 0);
}

TEST(DcmacSpeedAll, PortStillDownAt100GGetsTheResetSequence) {
    Fixture f({1, 3}, true, 0x3);
    f.link(0, 2, 0x5);
    // DCMAC0's link stays down after the switch until its reset enable (bit 0) is released
    // again after being cleared
    bool wentLow = false;
    f.io->onWrite = [&](uint64_t off, uint32_t v) {
        if (off != reg::ANCHOR_GPIO) return;
        if (v == 0x7 && !wentLow) f.link(0, 2, 0x200);
        if (!(v & 1)) wentLow = true;
        if (wentLow && (v & 1)) f.link(0, 2, 0x107);
    };
    ASSERT_TRUE(f.control->setSpeedAll(LinkSpeed::G100, Fec::RS, 3s, 3));
    EXPECT_TRUE(wentLow);
    EXPECT_EQ(resets(f, 0), 1);
    EXPECT_EQ(resets(f, 1), 0);  // DCMAC1 (eth_3 had no link before) is not reset
    // the reset clears the DCMAC registers: the 100G modes are written again after it
    const long low = f.find(reg::ANCHOR_GPIO, 0xE);
    ASSERT_GE(low, 0);
    EXPECT_GE(f.find(at(0, 2, reg::TX_MODE), 0x0045'0010, low), 0);
    EXPECT_EQ(f.io->regs[reg::ANCHOR_GPIO], 0xFu);  // rate bits kept through the reset
}

TEST(DcmacSpeedAll, GivesUpAfterTriesAt100G) {
    Fixture f({1, 3}, true, 0x3);
    f.link(0, 2, 0x5);
    f.io->onWrite = [&](uint64_t off, uint32_t) {
        if (off == reg::ANCHOR_GPIO) f.link(0, 2, 0x200);
    };
    EXPECT_FALSE(f.control->setSpeedAll(LinkSpeed::G100, Fec::RS, 1s, 2));
    EXPECT_EQ(resets(f, 0), 2);
}

TEST(DcmacSpeedAll, NoResetSequenceAt200G) {
    // at 200G the reset controller recovers a port by itself
    Fixture f({1, 3}, true, 0x3 | 0xC);
    f.link(0, 2, 0x107);
    f.io->onWrite = [&](uint64_t off, uint32_t) {
        if (off == reg::ANCHOR_GPIO) f.link(0, 2, 0x0);
    };
    EXPECT_FALSE(f.control->setSpeedAll(LinkSpeed::G200, Fec::RS, 1s, 3));
    EXPECT_EQ(resets(f, 0) + resets(f, 1), 0);
}

TEST(DcmacEnable, HoldsBothChannelsOfThePortInReset) {
    Fixture f({0, 1, 2, 3}, true);
    vrt::Port p(f.control, 2);  // DCMAC1 port 2: blocks 2 and 3
    p.setEnabled(false);
    for (uint32_t b : {2u, 3u}) {
        EXPECT_EQ(f.io->regs[at(1, b, reg::CTL_RX)], 3u);
        EXPECT_EQ(f.io->regs[at(1, b, reg::CTL_TX)], 3u);
    }
    EXPECT_EQ(f.io->regs.count(at(1, 0, reg::CTL_RX)), 0u);  // eth_3 untouched
    p.setEnabled(true);
    for (uint32_t b : {2u, 3u}) {
        EXPECT_EQ(f.io->regs[at(1, b, reg::CTL_RX)], 0u);
        EXPECT_EQ(f.io->regs[at(1, b, reg::CTL_TX)], 0u);
    }
}

TEST(DcmacWaitUp, TimesOut) {
    Fixture f({1, 3}, false);
    vrt::Port p(f.control, 3);
    EXPECT_FALSE(p.waitUp(200ms));
    EXPECT_GE(f.slept, 200ms);
    f.link(1, 0, 0x5);
    EXPECT_TRUE(p.waitUp(200ms));
}

TEST(DcmacStats, TicksThePortAndReadsTheCounters) {
    Fixture f({1, 3}, false);
    const uint64_t tx = reg::DCMAC_BASE[0] + reg::block(2) + reg::TX_STATS;
    const uint64_t rx = reg::DCMAC_BASE[0] + reg::block(2) + reg::RX_STATS;
    f.io->regs[tx + 0x08] = 4292;
    f.io->regs[tx + 0x10] = 1;
    f.io->regs[tx + 0x18] = 1;
    f.io->regs[rx + 0x00] = 2756;
    f.io->regs[rx + 0x10] = 1;
    f.io->regs[rx + 0x30] = 7;
    f.io->regs[rx + 0x34] = 1;  // high word
    auto s = vrt::Port(f.control, 1).stats();
    EXPECT_EQ(s.txGoodBytes, 4292u);
    EXPECT_EQ(s.txPackets, 1u);
    EXPECT_EQ(s.txGoodPackets, 1u);
    EXPECT_EQ(s.rxBytes, 2756u);
    EXPECT_EQ(s.rxPackets, 1u);
    EXPECT_EQ(s.rxBadFcs, (1ull << 32) + 7);
    // GLOBAL_MODE 0 (fixed Ethernet): tick-register mode on, then the port's own ticks
    EXPECT_EQ(f.io->regs[at(0, 2, reg::TX_MODE)] & 1u << 4, 1u << 4);
    EXPECT_EQ(f.io->regs[at(0, 2, reg::RX_MODE)] & 1u << 11, 1u << 11);
    EXPECT_GE(f.find(at(0, 2, reg::TICK_TX), 1), 0);
    EXPECT_GE(f.find(at(0, 2, reg::TICK_RX), 1), 0);
    EXPECT_EQ(f.find(reg::DCMAC_BASE[0] + reg::ALL_CH_TICK_TX, 1), -1);
}

TEST(DcmacStats, IndependentModeUsesTheAllChannelTick) {
    Fixture f({1, 3}, false);
    f.io->regs[reg::DCMAC_BASE[0] + reg::GLOBAL_MODE] = 1u << 0 | 1u << 4;
    vrt::Port(f.control, 1).stats();
    EXPECT_GE(f.find(reg::DCMAC_BASE[0] + reg::ALL_CH_TICK_TX, 1), 0);
    EXPECT_GE(f.find(reg::DCMAC_BASE[0] + reg::ALL_CH_TICK_RX, 1), 0);
    EXPECT_EQ(f.find(at(0, 2, reg::TICK_TX), 1), -1);
}
