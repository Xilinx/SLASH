# ##################################################################################################
#  The MIT License (MIT)
#  Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
#
#  Permission is hereby granted, free of charge, to any person obtaining a copy of this software
#  and associated documentation files (the "Software"), to deal in the Software without restriction,
#  including without limitation the rights to use, copy, modify, merge, publish, distribute,
#  sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
#  furnished to do so, subject to the following conditions:
#
#  The above copyright notice and this permission notice shall be included in all copies or
#  substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
# NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
# DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
# ##################################################################################################
"""
Which part of a module its failing timing paths are in.

A module that misses its user clock gets a lower one, and the user wants to know whether to look
at their kernels or at the logic the linker put around them. The RM build lists the failing setup
paths (failing_paths_<project>.txt: clock, slack, startpoint pin, endpoint pin per line); each end
is owned by a kernel instance (the first name under top_i/slash is an instance of the
configuration), by the linker (any other cell of the module: interconnect, register slices, reset
registers, the HBM boundary), or by the static region (outside top_i/slash). A path is reported
under its pair of owners, e.g. "linker -> kernel perf_3", with the number of paths and the worst
slack, per clock.

On the user clock only the user's kernels may miss timing: the logic the linker adds there
(control interconnect, AXI-Lite pipes, resets) is meant to close at any user clock wherever the
kernels are placed, so a failing user-clock path with a linker or static end is a linker bug. It is
reported as an error, and fails the link in strict mode (SLASH_STRICT_LINKER_TIMING=1, used by the
regressions). The HBM boundary clock (a shell with the strip) is different: the logic on it is in
the module by design and a miss there is expected; the linker records a lower boundary clock and
vrtd programs it. A failing path on a clock that cannot be retuned (anything but the user and
boundary clocks) and a hold violation fail the link always: no clock the linker could record would
make that module work.
"""
from __future__ import annotations

import logging
import os
from collections import defaultdict
from pathlib import Path
from typing import Dict, Iterable, List, Tuple

logger = logging.getLogger(__name__)

MODULE = "top_i/slash/"


def owner(pin: str, kernels: Iterable[str]) -> str:
    """The owner of a path end: 'kernel <name>', 'linker' or 'static'."""
    if not pin.startswith(MODULE):
        return "static"
    first = pin[len(MODULE):].split("/", 1)[0]
    return f"kernel {first}" if first in set(kernels) else "linker"


def classify(path: Path, kernels: Iterable[str]) -> Dict[str, Dict[Tuple[str, str], Tuple[int, float]]]:
    """{clock: {(start owner, end owner): (paths, worst slack ns)}} from a failing-paths file."""
    kernels = set(kernels)
    out: Dict[str, Dict[Tuple[str, str],
                        Tuple[int, float]]] = defaultdict(dict)
    for line in path.read_text().splitlines():
        parts = line.split()
        if len(parts) != 4:
            continue
        clk, slack, start, end = parts[0], float(parts[1]), parts[2], parts[3]
        key = (owner(start, kernels), owner(end, kernels))
        n, worst = out[clk].get(key, (0, 0.0))
        out[clk][key] = (n + 1, min(worst, slack))
    return out


def summary(classes: Dict[str, Dict[Tuple[str, str], Tuple[int, float]]]) -> List[str]:
    """One line per clock and pair of owners, worst first."""
    lines = []
    for clk in sorted(classes):
        for (start, end), (n, worst) in sorted(classes[clk].items(), key=lambda kv: kv[1][1]):
            where = start if start == end else f"{start} -> {end}"
            lines.append(
                f"{clk}: {n} failing path(s) in {where}, worst {worst:.3f} ns")
    return lines


def report_failing_paths(path: Path, kernels: Iterable[str]) -> List[str]:
    """Log where the module's failing setup paths are; the lines logged."""
    if not path.is_file():
        return []
    classes = classify(path, kernels)
    lines = summary(classes)
    for line in lines:
        logger.warning("Timing: %s", line)
    if any("linker" in key for c in classes.values() for key in c):
        logger.warning("Timing: paths in 'linker' logic are in the interconnect, register slices, "
                       "resets or HBM boundary the linker added, not in a kernel")
    return lines


class ModuleTimingError(RuntimeError):
    """The module cannot be used at any clock the linker could record, or (strict mode) the
    linker's own logic missed timing."""


def is_kernel_only(key: Tuple[str, str]) -> bool:
    """A path between kernels (or inside one): the user's to fix. Anything with a linker or static
    end is the linker's."""
    return key[0].startswith("kernel ") and key[1].startswith("kernel ")


def linker_paths(classes: Dict[str, Dict[Tuple[str, str], Tuple[int, float]]]) -> List[str]:
    """Summary lines of the failing paths the linker is responsible for."""
    only = {clk: {k: v for k, v in c.items() if not is_kernel_only(k)}
            for clk, c in classes.items()}
    return summary({clk: c for clk, c in only.items() if c})


def strict_linker_timing() -> bool:
    return os.environ.get("SLASH_STRICT_LINKER_TIMING", "") not in ("", "0")


def check_module_timing(
    path: Path,
    kernels: Iterable[str],
    scalable_clocks: Iterable[str],
    whs_ns: float | None = None,
    strict: bool | None = None,
    boundary_clocks: Iterable[str] = (),
) -> List[str]:
    """Report the module's failing setup paths by owner, and refuse a module that no recorded
    clock can make work. Raises ModuleTimingError on a hold violation, on a failing path on a clock
    outside scalable_clocks, and (strict) on a failing path the linker is responsible for on any
    clock but the boundary clocks (where a miss is expected and capped). Returns the summary lines."""
    if strict is None:
        strict = strict_linker_timing()
    lines = report_failing_paths(path, kernels)
    problems = []
    if whs_ns is not None and whs_ns < 0:
        problems.append(
            f"hold violated (WHS {whs_ns:.3f} ns): no clock frequency fixes hold")
    if path.is_file():
        classes = classify(path, kernels)
        scalable = set(scalable_clocks)
        fixed = sorted(clk for clk in classes if clk not in scalable)
        for clk in fixed:
            n = sum(v[0] for v in classes[clk].values())
            worst = min(v[1] for v in classes[clk].values())
            problems.append(
                f"{n} failing path(s) on {clk}, a clock the shell fixes (worst {worst:.3f} ns)")
        bnd = set(boundary_clocks)
        mine = linker_paths(
            {clk: c for clk, c in classes.items() if clk not in bnd})
        for line in mine:
            logger.error("LINKER TIMING: %s", line)
        if mine:
            logger.error("LINKER TIMING: the logic the linker adds on the user clock must close at any user clock; "
                         "this is a linker bug, please report it with failing_paths_*.txt")
            if strict:
                problems.append(
                    f"{len(mine)} group(s) of failing paths in the linker's own logic (strict mode)")
    if problems:
        for p in problems:
            logger.error("Module timing: %s", p)
        raise ModuleTimingError("module timing: " + "; ".join(problems))
    return lines
