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
 * @file hbm_strip.h
 * @brief Quiesce and release of the compute shell's HBM strip.
 *
 * The compute shell connects the user region to the 64 HBM NMUs through a static HBM strip with a
 * control register block at BAR4 + 0x30000. Before anything can disturb the user region's side of
 * the strip (a partial load, or retuning the user or boundary clock), vrtd quiesces it: BLOCK (no
 * new AW/AR), wait for the outstanding responses, FORCE (the strip finishes every transaction the
 * NMUs still hold), wait until no transaction is left in any NMU, then reset the strip's clock
 * crossing. Release undoes this in reverse order.
 *
 * Shells without a strip (the service shell, older compute shells) do not answer with the strip's
 * ID register, and every function here is then a no-op that reports success.
 */

#ifndef VRTD_HBM_STRIP_H
#define VRTD_HBM_STRIP_H

#include <stdbool.h>
#include <stdint.h>

#include <slash/ctldev.h>

/** @brief BAR holding the strip's control registers. */
#define HBM_STRIP_BAR_NUMBER 4
/** @brief Offset of the strip's control registers inside BAR4. */
#define HBM_STRIP_OFFSET 0x00030000u

#define HBM_STRIP_REG_CTRL   (HBM_STRIP_OFFSET + 0x00u)
#define HBM_STRIP_REG_STATUS (HBM_STRIP_OFFSET + 0x04u)
#define HBM_STRIP_REG_ID     (HBM_STRIP_OFFSET + 0x08u)
#define HBM_STRIP_REG_CONFIG (HBM_STRIP_OFFSET + 0x0Cu)
#define HBM_STRIP_REG_STALLED_LO (HBM_STRIP_OFFSET + 0x28u) /* ports 0-31 */
#define HBM_STRIP_REG_STALLED_HI (HBM_STRIP_OFFSET + 0x2Cu) /* ports 32-63 */

/* CONFIG[31:24]: the register set. 1 adds RGN_RST, REGION_DRAINED and the stall flags. */
#define HBM_STRIP_CONFIG_REGSET(cfg) (((cfg) >> 24) & 0xFFu)

#define HBM_STRIP_ID 0x48425354u /* "HBST" */

#define HBM_STRIP_CTRL_BLOCK    (1u << 0)
#define HBM_STRIP_CTRL_FORCE    (1u << 1)
#define HBM_STRIP_CTRL_FIFO_RST (1u << 2)
#define HBM_STRIP_CTRL_RGN_RST  (1u << 3) /* hold the user region in reset (register set >= 1) */

#define HBM_STRIP_STATUS_BND_DRAINED (1u << 0) /* every response delivered to the user region */
#define HBM_STRIP_STATUS_HBM_DRAINED (1u << 1) /* no transaction left in any NMU */
#define HBM_STRIP_STATUS_FORCED      (1u << 2) /* every port forced on the HBM side */
#define HBM_STRIP_STATUS_REGION_DRAINED (1u << 5) /* the user region's own NoC ports are empty */
#define HBM_STRIP_STATUS_STALLED        (1u << 6) /* some port stalled (STALLED_LO/HI) */

/** @brief How long the user region is held in reset by hbm_strip_region_reset(). */
#define HBM_STRIP_REGION_RESET_US 1000u

/** @brief Default time allowed for each of the two drain phases. */
#define HBM_STRIP_DRAIN_TIMEOUT_MS 100u

/**
 * @brief Report whether @p bar holds an HBM strip (its ID register answers).
 */
bool hbm_strip_present(const struct slash_bar_file *bar);

/**
 * @brief Report whether @p bar holds an HBM strip that is forced (CTRL.FORCE set).
 *
 * The strip keeps its control register across a vrtd restart and a PCIe remove/rescan, so a
 * forced strip found when a device is opened may hold a region a failed design write left behind.
 */
bool hbm_strip_forced(const struct slash_bar_file *bar);

/**
 * @brief Quiesce the strip: BLOCK, wait, FORCE, wait, FIFO_RST.
 *
 * A strip that is already forced skips BLOCK and its wait and goes straight to FORCE: it is never
 * unforced on the way, so the user region cannot complete write bursts the NMUs are still owed.
 *
 * When the user region does not return its outstanding responses within @p timeout_ms (kernels
 * still running, or a broken RM), the strip is forced anyway: FORCE does not depend on the user
 * region. The strip is left forced and in reset in every case, so the user region is isolated
 * from the NMUs when this returns. With register set 1 or later, FORCE also reaches the guards
 * of the user region's own NoC ports, and the NMU wait includes them (REGION_DRAINED).
 *
 * @return 0 when the NMUs are idle (or there is no strip); -1 with errno = ETIMEDOUT when the NMU
 *         side did not report drained within @p timeout_ms, EIO when the registers do not answer.
 */
int hbm_strip_quiesce(const struct slash_bar_file *bar, unsigned int timeout_ms);

/**
 * @brief The strip's registers, for a status query.
 */
struct hbm_strip_status {
    uint32_t ctrl;
    uint32_t status;
    uint32_t config;
    uint64_t stalled; /* ports whose NMU holds transactions that have not moved for ~75 ms */
};

/**
 * @brief Read the strip's registers.
 * @return 0 on success, -1 with errno = ENODEV without a strip.
 */
int hbm_strip_read_status(const struct slash_bar_file *bar, struct hbm_strip_status *out);

/**
 * @brief Reset the user region: quiesce the strip (and, with it, the region's own NoC ports),
 *        hold the region in reset for HBM_STRIP_REGION_RESET_US, then release the strip.
 *
 * The strip is released only when the NMUs drained and @p release is true; otherwise it stays
 * forced. vrtd passes release = false while the user region is untrusted (a design write that has
 * not completed successfully). A strip without RGN_RST (register set 0) cannot reset the region.
 *
 * @return 0 on success; -1 with errno = ENODEV without a strip, ENOTSUP without RGN_RST,
 *         ETIMEDOUT / EIO as hbm_strip_quiesce().
 */
int hbm_strip_region_reset(const struct slash_bar_file *bar, unsigned int timeout_ms, bool release);

/**
 * @brief Release the strip: clear FIFO_RST, then FORCE and BLOCK.
 * @return 0 on success (or no strip), -1 with errno = EIO when the registers do not answer.
 */
int hbm_strip_release(const struct slash_bar_file *bar);

/**
 * @brief Release the strip after a quiesce, unless the user region is untrusted.
 *
 * vrtd marks a device's user region untrusted from the moment a design write is submitted until
 * it completes successfully (struct device::hbm_region_untrusted). Only a successful write may
 * reconnect such a region to the NMUs; anything else that quiesces the strip (a clock change, a
 * region reset) leaves it forced.
 *
 * @return 0 when released, or left forced on purpose; -1 as hbm_strip_release().
 */
int hbm_strip_release_if_trusted(const struct slash_bar_file *bar, bool region_untrusted);

/**
 * @brief Release the strip after a clock change: reset the user region, then release the strip,
 *        unless the region is untrusted.
 *
 * BLOCK holds back AW but not W, so a running kernel may have W beats in the strip whose AW is
 * still outside, and FIFO_RST drops them. Without the reset every later write of that kernel goes
 * to the address of an earlier one. A strip without RGN_RST (register set 0) is only released.
 *
 * @return 0 when released, left forced on purpose, or without a strip; -1 as
 *         hbm_strip_region_reset().
 */
int hbm_strip_release_after_clock_change(const struct slash_bar_file *bar, unsigned int timeout_ms,
                                         bool region_untrusted);

#endif /* VRTD_HBM_STRIP_H */
