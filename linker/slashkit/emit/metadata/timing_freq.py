# ##################################################################################################
#  The MIT License (MIT)
#  Copyright (c) 2025-2026 Advanced Micro Devices, Inc. All rights reserved.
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

from __future__ import annotations

import logging
import math
import os
import sys
from pathlib import Path
import re
from typing import Optional
import xml.etree.ElementTree as ET

logger = logging.getLogger(__name__)

HW_BUILD_DIR_ENV_KEYS = ("SLASH_HW_BUILD_DIR", "slash_hw_build_dir")
_FLOAT_RE = re.compile(r"[-+]?\d+(?:\.\d+)?")
# Columns are separated by two or more spaces; the multi-word headings
# ("TNS Failing Endpoints") use single spaces internally.
_COLUMN_SPLIT_RE = re.compile(r"\s{2,}")


def _find_design_timing_summary_row(
    report_text: str,
) -> Optional[tuple[list[str], list[float]]]:
    if not report_text:
        return None

    lines = report_text.splitlines()
    design_idx = None
    for i, line in enumerate(lines):
        if "Design Timing Summary" in line:
            design_idx = i
            break
    if design_idx is None:
        return None

    header_idx = None
    for i in range(design_idx, min(design_idx + 120, len(lines))):
        if "WNS(ns)" in lines[i] and "TNS(ns)" in lines[i]:
            header_idx = i
            break
    if header_idx is None:
        return None

    header = lines[header_idx].strip()
    columns = [c for c in _COLUMN_SPLIT_RE.split(header) if c]

    for i in range(header_idx + 1, min(header_idx + 20, len(lines))):
        line = lines[i].strip()
        if not line:
            continue
        if set(line) <= {"-", " "}:
            continue
        values = [float(m.group(0)) for m in _FLOAT_RE.finditer(line)]
        if values:
            return columns, values

    return None


def _column_value(
    columns: list[str], values: list[float], name: str
) -> Optional[float]:
    # Index by heading rather than by offset. Vivado interleaves endpoint counts
    # between the slack columns -- WNS, TNS, TNS Failing Endpoints, TNS Total
    # Endpoints, WHS, THS, ... -- so WHS sits at offset 4, not the 2 that a
    # WNS/TNS/WHS/THS reading of the table would suggest. Reading offset 2
    # returned the failing-endpoint count as the hold slack, which silently
    # disabled the whs >= 0 half of design_timing_met() (a count is never
    # negative) and printed nonsense in the failure message.
    if len(columns) != len(values):
        return None
    try:
        return values[columns.index(name)]
    except ValueError:
        return None


def extract_design_timing_slacks_ns(report_text: str) -> Optional[tuple[float, float]]:
    row = _find_design_timing_summary_row(report_text)
    if row is None:
        return None
    columns, values = row
    wns_ns = _column_value(columns, values, "WNS(ns)")
    whs_ns = _column_value(columns, values, "WHS(ns)")
    if wns_ns is None or whs_ns is None:
        return None
    return wns_ns, whs_ns


def extract_design_wns_ns(report_text: str) -> Optional[float]:
    slacks = extract_design_timing_slacks_ns(report_text)
    if slacks is None:
        return None
    return slacks[0]


def design_timing_met(wns_ns: float, whs_ns: float) -> bool:
    return wns_ns >= 0 and whs_ns >= 0


def find_static_shell_timing_report(build_dir: Path, project_name: str) -> Optional[Path]:
    path = build_dir / f"report_timing_{project_name}.txt"
    if path.is_file():
        return path
    return None


def require_static_shell_timing_or_confirm(
    *,
    build_dir: Path,
    project_name: str,
    ignore_failure: bool,
    noninteractive: bool,
) -> None:
    timing_report = find_static_shell_timing_report(build_dir, project_name)
    if timing_report is None:
        raise RuntimeError(
            f"Static shell timing report not found: {build_dir / f'report_timing_{project_name}.txt'}"
        )

    report_text = timing_report.read_text(encoding="utf-8", errors="replace")
    slacks = extract_design_timing_slacks_ns(report_text)
    if slacks is None:
        raise RuntimeError(
            f"Could not parse WNS/WHS from static shell timing report: {timing_report}"
        )

    wns_ns, whs_ns = slacks
    if design_timing_met(wns_ns, whs_ns):
        logger.info(
            "Static shell timing met: WNS(ns)=%.3f, WHS(ns)=%.3f (%s)",
            wns_ns,
            whs_ns,
            timing_report,
        )
        return

    print("ERROR: Static shell timing failed.", file=sys.stderr)
    print(f"  WNS(ns)={wns_ns:.3f}", file=sys.stderr)
    print(f"  WHS(ns)={whs_ns:.3f}", file=sys.stderr)
    print(f"  Report: {timing_report}", file=sys.stderr)

    if ignore_failure:
        logger.warning(
            "Proceeding despite static shell timing failure (--ignore-timing-failure)"
        )
        return

    if noninteractive:
        raise RuntimeError(
            "Static shell timing failed and SLASH_NONINTERACTIVE is set; "
            "use --ignore-timing-failure to override"
        )

    if sys.stdin.isatty():
        answer = input(
            "Proceed with install/packaging anyway? [y/N] ").strip().lower()
        if answer in ("y", "yes"):
            logger.warning(
                "User confirmed install despite static shell timing failure")
            return
        raise SystemExit(1)

    raise RuntimeError(
        "Static shell timing failed and no interactive terminal is available; "
        "use --ignore-timing-failure to override"
    )


def compute_max_freq_hz_from_wns(wns_ns: float, base_freq_hz: int = 400_000_000) -> Optional[int]:
    if base_freq_hz <= 0:
        return None

    target_period_ns = 1e9 / float(base_freq_hz)
    achievable_period_ns = target_period_ns - float(wns_ns)
    if achievable_period_ns <= 0:
        return None

    max_freq_hz = math.floor(1e9 / achievable_period_ns)
    if max_freq_hz <= 0:
        return None
    return int(max_freq_hz)


def read_system_map_clock_hz(system_map_path: Path) -> Optional[int]:
    if not system_map_path.exists():
        return None

    try:
        root = ET.parse(system_map_path).getroot()
    except ET.ParseError:
        return None

    clock_node = root.find("ClockFrequency")
    if clock_node is None or clock_node.text is None:
        return None

    try:
        return int(clock_node.text.strip())
    except ValueError:
        return None


def write_system_map_clock_hz(system_map_path: Path, new_clock_hz: int) -> None:
    tree = ET.parse(system_map_path)
    root = tree.getroot()

    clock_node = root.find("ClockFrequency")
    if clock_node is None:
        clock_node = ET.SubElement(root, "ClockFrequency")
    clock_node.text = str(int(new_clock_hz))

    try:
        ET.indent(tree, space="  ")
    except AttributeError:
        pass
    tree.write(system_map_path, encoding="utf-8", xml_declaration=True)


def read_system_map_int(system_map_path: Path, tag: str) -> Optional[int]:
    if not system_map_path.exists():
        return None
    try:
        node = ET.parse(system_map_path).getroot().find(tag)
    except ET.ParseError:
        return None
    if node is None or node.text is None:
        return None
    try:
        return int(node.text.strip())
    except ValueError:
        return None


def write_system_map_int(system_map_path: Path, tag: str, value: int) -> None:
    tree = ET.parse(system_map_path)
    root = tree.getroot()
    node = root.find(tag)
    if node is None:
        node = ET.SubElement(root, tag)
    node.text = str(int(value))
    try:
        ET.indent(tree, space="  ")
    except AttributeError:
        pass
    tree.write(system_map_path, encoding="utf-8", xml_declaration=True)


def read_clock_slacks(path: Path) -> dict[str, tuple[float, float]]:
    """Read the RM build's per-clock slack file.

    Each line is ``<role> <clock> <period_ns> <wns_ns>``. Returns role -> (period_ns, wns_ns),
    keeping the worst slack when a role has several clocks. Missing or malformed files give {}.
    """
    out: dict[str, tuple[float, float]] = {}
    if path is None or not path.is_file():
        return out
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split()
        if len(parts) != 4:
            continue
        try:
            period_ns, wns_ns = float(parts[2]), float(parts[3])
        except ValueError:
            continue
        if period_ns <= 0:
            continue
        role = parts[0]
        if role not in out or wns_ns < out[role][1]:
            out[role] = (period_ns, wns_ns)
    return out


def read_clock_names(path: Path) -> dict[str, list[str]]:
    """role -> the clock names the RM build listed for it in its per-clock slack file."""
    out: dict[str, list[str]] = {}
    if path is None or not path.is_file():
        return out
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split()
        if len(parts) == 4:
            out.setdefault(parts[0], []).append(parts[1])
    return out


# Every HBM port needs 256 bit x 400 MHz at the boundary for its 12.8 GB/s.
HBM_FULL_BANDWIDTH_BOUNDARY_HZ = 400_000_000


def apply_boundary_clock_cap(*, system_map_path: Path, clock_slack_path: Path) -> Optional[int]:
    """Record the HBM boundary clock frequency the RM achieved (a shell with the HBM strip).

    The RM is implemented against the shell's nominal boundary period, so the recorded frequency is
    that nominal frequency, lowered when the boundary clock has negative slack. VRT programs the
    boundary clock wizard with it. Returns the recorded frequency, or None when the build reported
    no boundary clock.
    """
    slacks = read_clock_slacks(clock_slack_path)
    if "boundary" not in slacks:
        logger.warning("No boundary clock slack in %s; BoundaryClockFrequency not recorded",
                       clock_slack_path)
        return None
    period_ns, wns_ns = slacks["boundary"]
    nominal_hz = int(round(1e9 / period_ns))
    computed = compute_max_freq_hz_from_wns(wns_ns, base_freq_hz=nominal_hz)
    if computed is None:
        logger.warning(
            "Invalid boundary clock slack (period %s ns, WNS %s ns)", period_ns, wns_ns)
        return None
    final_hz = min(nominal_hz, computed)
    write_system_map_int(system_map_path, "BoundaryClockFrequency", final_hz)
    logger.info("Boundary clock: nominal %d Hz, WNS %.3f ns -> BoundaryClockFrequency %d Hz",
                nominal_hz, wns_ns, final_hz)
    if final_hz < HBM_FULL_BANDWIDTH_BOUNDARY_HZ:
        print(
            "WARNING: HBM boundary clock below 400 MHz: each HBM port is limited to "
            f"{32 * final_hz / 1e9:.2f} GB/s instead of 12.8 GB/s "
            f"(boundary clock {final_hz} Hz, WNS(ns)={wns_ns:.3f}).",
            file=sys.stderr,
        )
    return final_hz


def _resolve_hw_build_dir(explicit_hw_build_dir: Optional[Path]) -> Optional[Path]:
    if explicit_hw_build_dir is not None:
        return explicit_hw_build_dir.expanduser().resolve()

    for key in HW_BUILD_DIR_ENV_KEYS:
        configured = os.getenv(key)
        if configured:
            return Path(configured).expanduser().resolve()
    return None


def _find_timing_report(project_name: str, hw_build_dir: Path) -> Optional[Path]:
    slash_rm_dir = hw_build_dir / "rm" / f"slash_{project_name}"
    candidates = [
        slash_rm_dir / f"report_timing_{project_name}.txt",
        slash_rm_dir / "report_timing.txt",
    ]
    for path in candidates:
        if path.exists() and path.is_file():
            return path
    return None


def _warn_target_not_met(
    *,
    requested_hz: int,
    final_clock_hz: int,
    wns_ns: float,
    timing_report: Path,
) -> None:
    # The recorded frequency is derated from a run that failed its own target,
    # and an over-constrained run routes worse than an achievable one. Measured
    # on 00_axilite: asking 250 MHz where the design closes at 200 MHz pushed
    # the critical path out by ~1.2-1.3 ns on both shells, so the derated result
    # (146 MHz service, 161 MHz compute) came out *below* what asking for
    # 200 MHz delivered (184 MHz and 200 MHz). Raising --clock-hz past what the
    # design can reach therefore costs frequency rather than gaining it, which
    # is unintuitive enough to be worth saying out loud rather than only
    # recording in the log.
    print(
        "WARNING: user clock target not met for the reconfigurable module.",
        file=sys.stderr,
    )
    print(f"  Requested:  {requested_hz} Hz", file=sys.stderr)
    print(f"  Recorded:   {final_clock_hz} Hz (WNS(ns)={wns_ns:.3f})",
          file=sys.stderr)
    print(f"  Report:     {timing_report}", file=sys.stderr)
    print(
        "  The recorded frequency is derated from a run that missed its target."
        " An over-constrained\n"
        "  implementation routes worse than an achievable one, so re-linking"
        " with a lower --clock-hz\n"
        "  will often deliver a HIGHER final frequency than this one.",
        file=sys.stderr,
    )


def apply_timing_frequency_cap(
    *,
    project_name: str,
    system_map_path: Path,
    base_freq_hz: Optional[int] = None,
    timing_report: Optional[Path] = None,
    hw_build_dir: Optional[Path] = None,
    clock_slack_path: Optional[Path] = None,
) -> Optional[int]:
    user_clock_hz = read_system_map_clock_hz(system_map_path)
    if user_clock_hz is None:
        logger.warning(
            "ClockFrequency missing or invalid in system_map.xml: %s", system_map_path)
        return None

    # The user region is implemented against the target period, so the WNS in
    # the timing report is measured relative to the target frequency. Default the
    # analysis base to the target so the computed achievable frequency is correct.
    if base_freq_hz is None:
        base_freq_hz = user_clock_hz

    if timing_report is None:
        resolved_hw_build_dir = _resolve_hw_build_dir(hw_build_dir)
        if resolved_hw_build_dir is None:
            logger.warning(
                "HW build directory env var is unset; keeping user clock_hz=%d", user_clock_hz)
            return user_clock_hz

        timing_report = _find_timing_report(
            project_name, resolved_hw_build_dir)
        if timing_report is None:
            logger.warning(
                "Timing report not found under %s for project %s; keeping user clock_hz=%d",
                resolved_hw_build_dir,
                project_name,
                user_clock_hz,
            )
            return user_clock_hz
    elif not timing_report.is_file():
        logger.warning(
            "Timing report %s not found for project %s; keeping user clock_hz=%d",
            timing_report,
            project_name,
            user_clock_hz,
        )
        return user_clock_hz

    logger.info("Timing report for frequency cap: %s", timing_report)
    # The user clock is capped by its own slack when the build wrote per-clock slacks: a design
    # WNS would let a miss on another clock (the HBM boundary clock) lower the user clock.
    user_slack = read_clock_slacks(clock_slack_path).get(
        "user") if clock_slack_path else None
    if user_slack is not None:
        wns_ns = user_slack[1]
    else:
        report_text = timing_report.read_text(
            encoding="utf-8", errors="replace")
        wns_ns = extract_design_wns_ns(report_text)
    if wns_ns is None:
        logger.warning(
            "Could not parse WNS(ns) from timing report %s; keeping user clock_hz=%d", timing_report, user_clock_hz)
        return user_clock_hz

    computed_max_hz = compute_max_freq_hz_from_wns(
        wns_ns, base_freq_hz=base_freq_hz)
    if computed_max_hz is None:
        logger.warning(
            "Computed max frequency is invalid (WNS=%s ns, base=%d Hz); keeping user clock_hz=%d",
            wns_ns,
            base_freq_hz,
            user_clock_hz,
        )
        return user_clock_hz

    final_clock_hz = min(user_clock_hz, computed_max_hz)
    logger.info(
        "Timing frequency cap: WNS(ns)=%.3f, base_freq_hz=%d, computed_max_hz=%d, user_clock_hz=%d, final_clock_hz=%d",
        wns_ns,
        base_freq_hz,
        computed_max_hz,
        user_clock_hz,
        final_clock_hz,
    )

    if final_clock_hz != user_clock_hz:
        _warn_target_not_met(
            requested_hz=user_clock_hz,
            final_clock_hz=final_clock_hz,
            wns_ns=wns_ns,
            timing_report=timing_report,
        )
        write_system_map_clock_hz(system_map_path, final_clock_hz)
        logger.info("Updated system_map ClockFrequency to %d: %s",
                    final_clock_hz, system_map_path)
    else:
        logger.info("Keeping user ClockFrequency=%d in system_map: %s",
                    user_clock_hz, system_map_path)

    return final_clock_hz
