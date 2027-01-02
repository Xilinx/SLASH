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

#define _GNU_SOURCE

#include "hbm_strip.h"

#include <errno.h>
#include <stddef.h>
#include <string.h>
#include <syslog.h>
#include <time.h>
#include <unistd.h>

#include <systemd/sd-journal.h>

#include "utils.h"

/* How often the drain flags are polled, and how long a control write needs to reach every port
 * through the strip's synchronisers (a few cycles of the slowest clock, with a wide margin). */
#define HBM_STRIP_POLL_US   50u
#define HBM_STRIP_SETTLE_US 20u

static volatile uint32_t *hbm_strip_regs(const struct slash_bar_file *bar)
{
    if (bar == NULL || bar->map == NULL || bar->len < HBM_STRIP_REG_CONFIG + sizeof(uint32_t)) {
        return NULL;
    }
    return (volatile uint32_t *) bar->map;
}

static uint32_t hbm_strip_r32(volatile uint32_t *regs, uint32_t offset)
{
    return regs[offset / sizeof(uint32_t)];
}

static int hbm_strip_ctrl(volatile uint32_t *regs, uint32_t value)
{
    regs[HBM_STRIP_REG_CTRL / sizeof(uint32_t)] = value;
    if (hbm_strip_r32(regs, HBM_STRIP_REG_CTRL) != value) {
        LOG(LOG_ERR, "hbm_strip: CTRL write 0x%x did not read back", (unsigned int) value);
        errno = EIO;
        return -1;
    }
    usleep(HBM_STRIP_SETTLE_US);
    return 0;
}

static uint64_t hbm_strip_now_ms(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t) ts.tv_sec * 1000u + (uint64_t) ts.tv_nsec / 1000000u;
}

/* Wait until every bit of @p mask is set in STATUS; the last value read goes to *status_out. */
static bool hbm_strip_wait(volatile uint32_t *regs, uint32_t mask, unsigned int timeout_ms,
                           uint32_t *status_out)
{
    uint64_t end = hbm_strip_now_ms() + timeout_ms;
    uint32_t status;
    for (;;) {
        status = hbm_strip_r32(regs, HBM_STRIP_REG_STATUS);
        if (status != 0xFFFFFFFFu && (status & mask) == mask) {
            break;
        }
        if (hbm_strip_now_ms() >= end) {
            *status_out = status;
            return false;
        }
        usleep(HBM_STRIP_POLL_US);
    }
    *status_out = status;
    return true;
}

bool hbm_strip_present(const struct slash_bar_file *bar)
{
    volatile uint32_t *regs = hbm_strip_regs(bar);
    return regs != NULL && hbm_strip_r32(regs, HBM_STRIP_REG_ID) == HBM_STRIP_ID;
}

bool hbm_strip_forced(const struct slash_bar_file *bar)
{
    if (!hbm_strip_present(bar)) {
        return false;
    }
    return (hbm_strip_r32(hbm_strip_regs(bar), HBM_STRIP_REG_CTRL) & HBM_STRIP_CTRL_FORCE) != 0;
}

int hbm_strip_quiesce(const struct slash_bar_file *bar, unsigned int timeout_ms)
{
    if (!hbm_strip_present(bar)) {
        return 0;
    }
    volatile uint32_t *regs = hbm_strip_regs(bar);
    uint32_t status = 0;

    /* 1. No new AW/AR; let the user region collect the responses it is owed. A strip that is
     * already forced stays forced: BLOCK alone would hand the W beats the NMUs are still owed
     * back to the user region, which was cut off for a reason. */
    if ((hbm_strip_r32(regs, HBM_STRIP_REG_CTRL) & HBM_STRIP_CTRL_FORCE) == 0) {
        if (hbm_strip_ctrl(regs, HBM_STRIP_CTRL_BLOCK) != 0) {
            return -1;
        }
        if (!hbm_strip_wait(regs, HBM_STRIP_STATUS_BND_DRAINED, timeout_ms, &status)) {
            LOG(LOG_NOTICE,
                "hbm_strip: user region still has HBM transactions outstanding after %u ms "
                "(STATUS 0x%x); forcing", timeout_ms, (unsigned int) status);
        }
    }

    /* 2. The strip finishes what the NMUs hold, whatever the user region does; from register set
     * 1 on, so do the guards of the user region's own NoC ports. */
    if (hbm_strip_ctrl(regs, HBM_STRIP_CTRL_BLOCK | HBM_STRIP_CTRL_FORCE) != 0) {
        return -1;
    }
    uint32_t mask = HBM_STRIP_STATUS_HBM_DRAINED | HBM_STRIP_STATUS_FORCED;
    if (HBM_STRIP_CONFIG_REGSET(hbm_strip_r32(regs, HBM_STRIP_REG_CONFIG)) >= 1) {
        mask |= HBM_STRIP_STATUS_REGION_DRAINED;
    }
    bool drained = hbm_strip_wait(regs, mask, timeout_ms, &status);

    /* 3. Reset the clock crossing and the boundary side; the strip stays forced. */
    if (hbm_strip_ctrl(regs, HBM_STRIP_CTRL_BLOCK | HBM_STRIP_CTRL_FORCE |
                             HBM_STRIP_CTRL_FIFO_RST) != 0) {
        return -1;
    }
    if (!drained) {
        LOG(LOG_ERR,
            "hbm_strip: NMUs not drained after %u ms under FORCE (STATUS 0x%x%s); the strip "
            "stays forced", timeout_ms, (unsigned int) status,
            (mask & HBM_STRIP_STATUS_REGION_DRAINED) && !(status & HBM_STRIP_STATUS_REGION_DRAINED)
                ? ", the user region's own NoC ports are not empty" : "");
        errno = ETIMEDOUT;
        return -1;
    }
    return 0;
}

int hbm_strip_release(const struct slash_bar_file *bar)
{
    if (!hbm_strip_present(bar)) {
        return 0;
    }
    volatile uint32_t *regs = hbm_strip_regs(bar);
    if (hbm_strip_ctrl(regs, HBM_STRIP_CTRL_BLOCK | HBM_STRIP_CTRL_FORCE) != 0) {
        return -1;
    }
    return hbm_strip_ctrl(regs, 0);
}

int hbm_strip_release_if_trusted(const struct slash_bar_file *bar, bool region_untrusted)
{
    if (region_untrusted) {
        return 0;  /* the strip stays as it is: forced, after the quiesce that came before */
    }
    return hbm_strip_release(bar);
}

int hbm_strip_read_status(const struct slash_bar_file *bar, struct hbm_strip_status *out)
{
    if (!hbm_strip_present(bar) || out == NULL) {
        errno = ENODEV;
        return -1;
    }
    volatile uint32_t *regs = hbm_strip_regs(bar);
    out->ctrl = hbm_strip_r32(regs, HBM_STRIP_REG_CTRL);
    out->status = hbm_strip_r32(regs, HBM_STRIP_REG_STATUS);
    out->config = hbm_strip_r32(regs, HBM_STRIP_REG_CONFIG);
    out->stalled = 0;
    if (HBM_STRIP_CONFIG_REGSET(out->config) >= 1 &&
        bar->len >= HBM_STRIP_REG_STALLED_HI + sizeof(uint32_t)) {
        out->stalled = (uint64_t) hbm_strip_r32(regs, HBM_STRIP_REG_STALLED_LO) |
                       (uint64_t) hbm_strip_r32(regs, HBM_STRIP_REG_STALLED_HI) << 32;
    }
    return 0;
}

int hbm_strip_region_reset(const struct slash_bar_file *bar, unsigned int timeout_ms, bool release)
{
    if (!hbm_strip_present(bar)) {
        errno = ENODEV;
        return -1;
    }
    volatile uint32_t *regs = hbm_strip_regs(bar);
    if (HBM_STRIP_CONFIG_REGSET(hbm_strip_r32(regs, HBM_STRIP_REG_CONFIG)) < 1) {
        LOG(LOG_NOTICE, "hbm_strip: this strip cannot reset the user region (no RGN_RST)");
        errno = ENOTSUP;
        return -1;
    }
    int quiesced = hbm_strip_quiesce(bar, timeout_ms);
    int saved_errno = errno;

    /* The region is reset either way: its kernels and NoC guards start empty. */
    const uint32_t q = HBM_STRIP_CTRL_BLOCK | HBM_STRIP_CTRL_FORCE | HBM_STRIP_CTRL_FIFO_RST;
    if (hbm_strip_ctrl(regs, q | HBM_STRIP_CTRL_RGN_RST) != 0) {
        return -1;
    }
    usleep(HBM_STRIP_REGION_RESET_US);
    if (hbm_strip_ctrl(regs, q) != 0) {
        return -1;
    }
    usleep(HBM_STRIP_REGION_RESET_US);

    if (quiesced != 0) {
        errno = saved_errno;
        return -1;
    }
    return release ? hbm_strip_release(bar) : 0;
}

int hbm_strip_release_after_clock_change(const struct slash_bar_file *bar, unsigned int timeout_ms,
                                         bool region_untrusted)
{
    if (hbm_strip_region_reset(bar, timeout_ms, !region_untrusted) == 0) {
        return 0;
    }
    if (errno == ENODEV || errno == ENOTSUP) {
        return hbm_strip_release_if_trusted(bar, region_untrusted);
    }
    return -1;
}
