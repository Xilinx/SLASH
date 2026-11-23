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
NoC port guards (amd.com:slash:noc_guard) in front of the kernels' own NoC ports.

Every kernel AXI4 master that does not go to HBM reaches a NoC NMU of the user region (DDR, host,
virtual ports), possibly through a SmartConnect. A guard on the kernel's port follows the HBM
strip's BLOCK and FORCE (the region's user_block and user_force ports): under FORCE it finishes
the write data the NoC is owed and drops every response, so the NMU can be emptied whatever the
kernel does, before the region is reconfigured or reset. HBM ports need none: the static strip
does the same for them. The region's user_drained output is the AND of every guard's drained.
"""
from __future__ import annotations

from typing import Dict, List

from slashkit.core.floorplan import reset_leaf_name
from slashkit.core.kernel import KernelInstance
from slashkit.core.port import BusType


def guard_name(inst: str, port: str) -> str:
    return f"guard_{inst}_{port}"


def build_noc_guard_context(instances: Dict[str, KernelInstance]) -> dict:
    """{"noc_guards": [{"name", "src_pin", "clk_pin", "rst_pin"}, ...]} in instance order."""
    guards: List[dict] = []
    for inst in sorted(instances.values(), key=lambda i: i.name):
        clocks = [inst.kernel.bus_physical_port(p.name) or p.name
                  for p in inst.kernel.ports_of_type(BusType.CLOCK)]
        if not clocks:
            continue
        has_rst = any(True for _ in inst.kernel.ports_of_type(BusType.RESET))
        rst_pin = (f"{reset_leaf_name(inst.name)}/Q" if has_rst
                   else "ilreduced_logic_0/Res")
        for k_port, tgt in sorted((inst.params.get("mem_sp", {}) or {}).items()):
            if str(tgt.get("domain", "")).upper() == "HBM":
                continue
            port = inst.kernel.port(k_port)
            if port is None or port.ptype != BusType.AXI4FULL:
                continue
            guards.append({
                "name": guard_name(inst.name, k_port),
                "src_pin": f"{inst.name}/{k_port}",
                "clk_pin": f"{inst.name}/{clocks[0]}",
                "rst_pin": rst_pin,
            })
    return {"noc_guards": guards}
