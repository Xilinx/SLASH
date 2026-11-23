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
"""
from __future__ import annotations

import logging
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
    out: Dict[str, Dict[Tuple[str, str], Tuple[int, float]]] = defaultdict(dict)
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
            lines.append(f"{clk}: {n} failing path(s) in {where}, worst {worst:.3f} ns")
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
