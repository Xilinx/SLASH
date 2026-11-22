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
                     size_t len = HBM_STRIP_REG_ID + sizeof(uint32_t))
        : storage_(len, 0) {
        set(HBM_STRIP_REG_ID, id);
        set(HBM_STRIP_REG_STATUS, status);
        bar_.map = storage_.data();
        bar_.len = storage_.size();
        bar_.fd = -1;
        bar_.transport = SLASH_TRANSPORT_IOCTL;
    }

    const struct slash_bar_file *get() const { return &bar_; }
    uint32_t ctrl() const { return reg(HBM_STRIP_REG_CTRL); }

  private:
    void set(uint32_t off, uint32_t v) {
        if (off + sizeof(v) <= storage_.size()) {
            std::memcpy(&storage_[off], &v, sizeof(v));
        }
    }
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

}  // namespace

TEST(HbmStripTest, DetectsTheStripByItsId) {
    EXPECT_TRUE(hbm_strip_present(FakeBar().get()));
    EXPECT_FALSE(hbm_strip_present(FakeBar(0xFFFFFFFFu).get()));
    EXPECT_FALSE(hbm_strip_present(FakeBar(0).get()));
    EXPECT_FALSE(hbm_strip_present(FakeBar(HBM_STRIP_ID, 0, 0x100).get()));  // BAR too short
    EXPECT_FALSE(hbm_strip_present(nullptr));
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
