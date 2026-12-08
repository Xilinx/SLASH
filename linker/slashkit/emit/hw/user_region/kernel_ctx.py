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
from collections import OrderedDict
from typing import Dict
from slashkit.core.floorplan import reset_leaf_name, reset_replica_name
from slashkit.core.kernel import KernelInstance
from slashkit.core.port import BusType


def build_kernel_add_context(instances: Dict[str, KernelInstance]) -> dict:
    """
    Context for your Jinja template:
      - instances:      OrderedDict[name -> KernelInstance]
      - clocks:         [{"src_pin": "<inst>/<pin>"} ...]
      - resets:         [{"src_pin": "<inst>/<pin>", "replica": "<cell>",
                          "leaf": "<cell>"} ...]
      - reset_replicas: names of the reset replica registers to create
      - reset_leaves:   [{"name": "<cell>", "replica": "<cell>"} ...], one
                        register per kernel with a reset port
    """
    ordered = OrderedDict((name, instances[name])
                          for name in sorted(instances.keys()))

    clocks = []
    resets = []
    for name, inst in ordered.items():
        for p in inst.kernel.ports_of_type(BusType.CLOCK):
            phys = inst.kernel.bus_physical_port(p.name) or p.name
            clocks.append({"src_pin": f"{inst.name}/{phys}"})

        # Kernel resets come through two registers: a replica of the reset spine,
        # one per SLR that [floorplan] pins kernels to (placed in that SLR's
        # pblock) and one for the rest, then a register of the kernel's own. A
        # single register cannot reach every kernel of a full region in a clock
        # period; the replica's fanout is one pin per kernel and each leaf's stays
        # inside its kernel, so the placer can put every leaf next to its loads.
        slr = inst.params.get("slr")
        replica = reset_replica_name(slr)
        leaf = reset_leaf_name(inst.name)
        for p in inst.kernel.ports_of_type(BusType.RESET):
            phys = inst.kernel.bus_physical_port(p.name) or p.name
            resets.append({"src_pin": f"{inst.name}/{phys}",
                           "replica": replica, "leaf": leaf})

    reset_replicas = sorted({r["replica"] for r in resets})
    reset_leaves = list(OrderedDict(
        (r["leaf"], {"name": r["leaf"], "replica": r["replica"]})
        for r in resets).values())
    return {"instances": ordered, "clocks": clocks, "resets": resets,
            "reset_replicas": reset_replicas, "reset_leaves": reset_leaves}
