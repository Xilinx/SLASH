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

#include <gtest/gtest.h>

#include <cerrno>
#include <chrono>
#include <cstdint>
#include <cstring>
#include <vector>

extern "C" {
#include "hbm_strip.h"
}

namespace {

// A plain memory BAR: CTRL reads back what was written, STATUS and ID are whatever the test sets.
// The strip's drain flags cannot change on their own here, so each test presets the final state.
class FakeBar {
  public:
    explicit FakeBar(uint32_t id = HBM_STRIP_ID, uint32_t status = 0,
                     size_t len = HBM_STRIP_REG_STALLED_HI + sizeof(uint32_t),
                     uint32_t config = 0x00202040u)
        : storage_(len, 0) {
        set(HBM_STRIP_REG_ID, id);
        set(HBM_STRIP_REG_STATUS, status);
        set(HBM_STRIP_REG_CONFIG, config);
        bar_.map = storage_.data();
        bar_.len = storage_.size();
        bar_.fd = -1;
        bar_.transport = SLASH_TRANSPORT_IOCTL;
    }

    const struct slash_bar_file *get() const { return &bar_; }
    uint32_t ctrl() const { return reg(HBM_STRIP_REG_CTRL); }
    void set(uint32_t off, uint32_t v) {
        if (off + sizeof(v) <= storage_.size()) {
            std::memcpy(&storage_[off], &v, sizeof(v));
        }
    }
  private:
    uint32_t reg(uint32_t off) const {
        uint32_t v = 0;
        std::memcpy(&v, &storage_[off], sizeof(v));
        return v;
    }
    std::vector<uint8_t> storage_;
    struct slash_bar_file bar_{};
};

constexpr uint32_t kAllDrained = HBM_STRIP_STATUS_BND_DRAINED | HBM_STRIP_STATUS_HBM_DRAINED |
                                 HBM_STRIP_STATUS_FORCED;
constexpr uint32_t kQuiesced = HBM_STRIP_CTRL_BLOCK | HBM_STRIP_CTRL_FORCE |
                               HBM_STRIP_CTRL_FIFO_RST;
// Register set 1: RGN_RST, REGION_DRAINED and the stall flags.
constexpr uint32_t kConfigSet1 = 0x01202040u;
constexpr size_t kLen = HBM_STRIP_REG_STALLED_HI + sizeof(uint32_t);

}  // namespace

TEST(HbmStripTest, DetectsTheStripByItsId) {
    EXPECT_TRUE(hbm_strip_present(FakeBar().get()));
    EXPECT_FALSE(hbm_strip_present(FakeBar(0xFFFFFFFFu).get()));
    EXPECT_FALSE(hbm_strip_present(FakeBar(0).get()));
    EXPECT_FALSE(hbm_strip_present(FakeBar(HBM_STRIP_ID, 0, 0x100).get()));  // BAR too short
    EXPECT_FALSE(hbm_strip_present(nullptr));
}

TEST(HbmStripTest, ReportsAForcedStripForAFreshlyOpenedDevice) {
    // vrtd marks a device's region untrusted when it opens a device whose strip is forced: the
    // strip's CTRL outlives a vrtd restart or a PCIe rescan, the in-memory flag does not.
    FakeBar forced;
    forced.set(HBM_STRIP_REG_CTRL, kQuiesced);
    EXPECT_TRUE(hbm_strip_forced(forced.get()));

    FakeBar force_only;
    force_only.set(HBM_STRIP_REG_CTRL, HBM_STRIP_CTRL_FORCE);
    EXPECT_TRUE(hbm_strip_forced(force_only.get()));

    FakeBar released;
    EXPECT_FALSE(hbm_strip_forced(released.get()));

    FakeBar blocked;
    blocked.set(HBM_STRIP_REG_CTRL, HBM_STRIP_CTRL_BLOCK);
    EXPECT_FALSE(hbm_strip_forced(blocked.get()));

    FakeBar no_strip(0xFFFFFFFFu);  // no strip: a CTRL read of all ones must not count as forced
    no_strip.set(HBM_STRIP_REG_CTRL, 0xFFFFFFFFu);
    EXPECT_FALSE(hbm_strip_forced(no_strip.get()));
    EXPECT_FALSE(hbm_strip_forced(nullptr));
}

TEST(HbmStripTest, QuiesceLeavesTheStripForcedAndInReset) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained);
    EXPECT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    EXPECT_EQ(bar.ctrl(), kQuiesced);
}

TEST(HbmStripTest, ReleaseClearsEveryControlBit) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained);
    ASSERT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    EXPECT_EQ(hbm_strip_release(bar.get()), 0);
    EXPECT_EQ(bar.ctrl(), 0u);
}

TEST(HbmStripTest, ForcesEvenWhenTheUserRegionNeverDrains) {
    // Kernels still running: the boundary side never reports drained, but FORCE does not need it.
    FakeBar bar(HBM_STRIP_ID, HBM_STRIP_STATUS_HBM_DRAINED | HBM_STRIP_STATUS_FORCED);
    EXPECT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    EXPECT_EQ(bar.ctrl(), kQuiesced);
}

TEST(HbmStripTest, ReportsNmusThatDoNotDrainAndStaysForced) {
    FakeBar bar(HBM_STRIP_ID, HBM_STRIP_STATUS_BND_DRAINED);
    errno = 0;
    EXPECT_EQ(hbm_strip_quiesce(bar.get(), 5), -1);
    EXPECT_EQ(errno, ETIMEDOUT);
    EXPECT_EQ(bar.ctrl(), kQuiesced);
}

TEST(HbmStripTest, IsANoOpWithoutAStrip) {
    FakeBar bar(0x12345678u, 0);
    EXPECT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    EXPECT_EQ(bar.ctrl(), 0u);
    EXPECT_EQ(hbm_strip_release(bar.get()), 0);
    EXPECT_EQ(hbm_strip_quiesce(nullptr, 5), 0);
}

TEST(HbmStripTest, RegisterSet1QuiesceWaitsForTheRegionsOwnNocPorts) {
    FakeBar busy(HBM_STRIP_ID, kAllDrained, kLen, kConfigSet1);
    errno = 0;
    EXPECT_EQ(hbm_strip_quiesce(busy.get(), 5), -1);
    EXPECT_EQ(errno, ETIMEDOUT);
    EXPECT_EQ(busy.ctrl(), kQuiesced);

    FakeBar idle(HBM_STRIP_ID, kAllDrained | HBM_STRIP_STATUS_REGION_DRAINED, kLen, kConfigSet1);
    EXPECT_EQ(hbm_strip_quiesce(idle.get(), 5), 0);
}

TEST(HbmStripTest, RegisterSet0IgnoresTheRegionDrainedBit) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained);
    EXPECT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
}

TEST(HbmStripTest, RegionResetNeedsRegisterSet1) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained);
    errno = 0;
    EXPECT_EQ(hbm_strip_region_reset(bar.get(), 5, true), -1);
    EXPECT_EQ(errno, ENOTSUP);
    EXPECT_EQ(bar.ctrl(), 0u);  // nothing touched
}

TEST(HbmStripTest, RegionResetEndsWithTheStripReleased) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained | HBM_STRIP_STATUS_REGION_DRAINED, kLen, kConfigSet1);
    EXPECT_EQ(hbm_strip_region_reset(bar.get(), 5, true), 0);
    EXPECT_EQ(bar.ctrl(), 0u);
}

TEST(HbmStripTest, RegionResetLeavesTheStripForcedWhenTheNmusDoNotDrain) {
    FakeBar bar(HBM_STRIP_ID, HBM_STRIP_STATUS_BND_DRAINED, kLen, kConfigSet1);
    errno = 0;
    EXPECT_EQ(hbm_strip_region_reset(bar.get(), 5, true), -1);
    EXPECT_EQ(errno, ETIMEDOUT);
    EXPECT_EQ(bar.ctrl(), kQuiesced);  // reset released, strip still forced
}

TEST(HbmStripTest, QuiesceOfAForcedStripNeverUnforcesIt) {
    // A strip left forced (a failed load, or NMUs that did not drain). BLOCK alone would clear
    // FORCE and let the user region complete the write bursts the NMUs are still owed; the quiesce
    // must go straight to FORCE. The boundary side never drains here, so a BLOCK-only step would
    // wait out its whole timeout: the quiesce returning well before it shows the step was skipped.
    FakeBar bar(HBM_STRIP_ID, HBM_STRIP_STATUS_HBM_DRAINED | HBM_STRIP_STATUS_FORCED);
    bar.set(HBM_STRIP_REG_CTRL, kQuiesced);
    const unsigned int timeout_ms = 500;
    auto t0 = std::chrono::steady_clock::now();
    EXPECT_EQ(hbm_strip_quiesce(bar.get(), timeout_ms), 0);
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();
    EXPECT_LT(ms, timeout_ms / 2);
    EXPECT_EQ(bar.ctrl(), kQuiesced);
}

TEST(HbmStripTest, AfterAFailedDesignWriteAClockChangeLeavesTheStripForced) {
    // vrtd: the design write quiesces the strip and marks the region untrusted; the write fails;
    // a clock change then quiesces again (the NMUs drain) and must not release.
    FakeBar bar(HBM_STRIP_ID, kAllDrained);
    ASSERT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);  // design write
    const bool untrusted = true;                     // write submitted, then failed
    ASSERT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);  // clock change
    EXPECT_EQ(hbm_strip_release_if_trusted(bar.get(), untrusted), 0);
    EXPECT_EQ(bar.ctrl(), 0x7u);
    EXPECT_EQ(bar.ctrl(), kQuiesced);
}

TEST(HbmStripTest, AfterASuccessfulDesignWriteAClockChangeReleasesTheStrip) {
    // A write that completed clears the flag; the clock set libvrt does after a load releases,
    // also when the write's own quiesce had timed out and left the strip forced.
    FakeBar bar(HBM_STRIP_ID, kAllDrained);
    bar.set(HBM_STRIP_REG_CTRL, kQuiesced);
    ASSERT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    EXPECT_EQ(hbm_strip_release_if_trusted(bar.get(), false), 0);
    EXPECT_EQ(bar.ctrl(), 0u);
}

TEST(HbmStripTest, RegionResetOfAnUntrustedRegionLeavesTheStripForced) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained | HBM_STRIP_STATUS_REGION_DRAINED, kLen, kConfigSet1);
    bar.set(HBM_STRIP_REG_CTRL, kQuiesced);  // left forced by a failed design write
    EXPECT_EQ(hbm_strip_region_reset(bar.get(), 5, false), 0);
    EXPECT_EQ(bar.ctrl(), kQuiesced);  // region reset done, strip still forced
}

TEST(HbmStripTest, AClockChangeResetsTheRegionBeforeTheRelease) {
    // FIFO_RST may have dropped W beats of a running kernel, so the kernels must start over. CTRL
    // ends at 0 with and without the reset; the two waits of RGN_RST show that it was done.
    FakeBar bar(HBM_STRIP_ID, kAllDrained | HBM_STRIP_STATUS_REGION_DRAINED, kLen, kConfigSet1);
    ASSERT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    auto t0 = std::chrono::steady_clock::now();
    EXPECT_EQ(hbm_strip_release_after_clock_change(bar.get(), 5, false), 0);
    auto us = std::chrono::duration_cast<std::chrono::microseconds>(
        std::chrono::steady_clock::now() - t0).count();
    EXPECT_GE(us, 2 * static_cast<long long>(HBM_STRIP_REGION_RESET_US));
    EXPECT_EQ(bar.ctrl(), 0u);
}

TEST(HbmStripTest, AClockChangeReleasesAStripThatCannotResetTheRegion) {
    FakeBar bar(HBM_STRIP_ID, kAllDrained);  // register set 0
    ASSERT_EQ(hbm_strip_quiesce(bar.get(), 5), 0);
    EXPECT_EQ(hbm_strip_release_after_clock_change(bar.get(), 5, false), 0);
    EXPECT_EQ(bar.ctrl(), 0u);

    FakeBar none(0x12345678u, 0);
    EXPECT_EQ(hbm_strip_release_after_clock_change(none.get(), 5, false), 0);
    EXPECT_EQ(none.ctrl(), 0u);
}

TEST(HbmStripTest, AClockChangeLeavesAnUntrustedRegionForced) {
    FakeBar set1(HBM_STRIP_ID, kAllDrained | HBM_STRIP_STATUS_REGION_DRAINED, kLen, kConfigSet1);
    ASSERT_EQ(hbm_strip_quiesce(set1.get(), 5), 0);
    EXPECT_EQ(hbm_strip_release_after_clock_change(set1.get(), 5, true), 0);
    EXPECT_EQ(set1.ctrl(), kQuiesced);

    FakeBar set0(HBM_STRIP_ID, kAllDrained);
    ASSERT_EQ(hbm_strip_quiesce(set0.get(), 5), 0);
    EXPECT_EQ(hbm_strip_release_after_clock_change(set0.get(), 5, true), 0);
    EXPECT_EQ(set0.ctrl(), kQuiesced);
}

TEST(HbmStripTest, StatusReportsStalledPortsFromRegisterSet1) {
    FakeBar bar(HBM_STRIP_ID, HBM_STRIP_STATUS_STALLED, kLen, kConfigSet1);
    bar.set(HBM_STRIP_REG_STALLED_LO, 0x00000005u);
    bar.set(HBM_STRIP_REG_STALLED_HI, 0x80000000u);
    struct hbm_strip_status st{};
    ASSERT_EQ(hbm_strip_read_status(bar.get(), &st), 0);
    EXPECT_EQ(st.stalled, 0x8000000000000005ull);
    EXPECT_EQ(st.config, kConfigSet1);
    EXPECT_EQ(st.status, HBM_STRIP_STATUS_STALLED);

    FakeBar old(HBM_STRIP_ID, 0);
    old.set(HBM_STRIP_REG_STALLED_LO, 0xFFFFFFFFu);
    ASSERT_EQ(hbm_strip_read_status(old.get(), &st), 0);
    EXPECT_EQ(st.stalled, 0u);  // register set 0 has no stall flags

    FakeBar none(0, 0);
    errno = 0;
    EXPECT_EQ(hbm_strip_read_status(none.get(), &st), -1);
    EXPECT_EQ(errno, ENODEV);
}
