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

#define HBM_STRIP_ID 0x48425354u /* "HBST" */

#define HBM_STRIP_CTRL_BLOCK    (1u << 0)
#define HBM_STRIP_CTRL_FORCE    (1u << 1)
#define HBM_STRIP_CTRL_FIFO_RST (1u << 2)

#define HBM_STRIP_STATUS_BND_DRAINED (1u << 0) /* every response delivered to the user region */
#define HBM_STRIP_STATUS_HBM_DRAINED (1u << 1) /* no transaction left in any NMU */
#define HBM_STRIP_STATUS_FORCED      (1u << 2) /* every port forced on the HBM side */

/** @brief Default time allowed for each of the two drain phases. */
#define HBM_STRIP_DRAIN_TIMEOUT_MS 100u

/**
 * @brief Report whether @p bar holds an HBM strip (its ID register answers).
 */
bool hbm_strip_present(const struct slash_bar_file *bar);

/**
 * @brief Quiesce the strip: BLOCK, wait, FORCE, wait, FIFO_RST.
 *
 * When the user region does not return its outstanding responses within @p timeout_ms (kernels
 * still running, or a broken RM), the strip is forced anyway: FORCE does not depend on the user
 * region. The strip is left forced and in reset in every case, so the user region is isolated
 * from the NMUs when this returns.
 *
 * @return 0 when the NMUs are idle (or there is no strip); -1 with errno = ETIMEDOUT when the NMU
 *         side did not report drained within @p timeout_ms, EIO when the registers do not answer.
 */
int hbm_strip_quiesce(const struct slash_bar_file *bar, unsigned int timeout_ms);

/**
 * @brief Release the strip: clear FIFO_RST, then FORCE and BLOCK.
 * @return 0 on success (or no strip), -1 with errno = EIO when the registers do not answer.
 */
int hbm_strip_release(const struct slash_bar_file *bar);

#endif /* VRTD_HBM_STRIP_H */
