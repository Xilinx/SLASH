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

"""system_map.xml says which cages the design has and whether their DCMACs
switch rate at runtime; the register layout is the service layer's, not listed."""
import inspect
import xml.etree.ElementTree as ET

import pytest

from slashkit.core.connectivity import NetworkSpec
from slashkit.emit.emu import tcl_gen as emu_tcl_gen
from slashkit.emit.hw import tcl_gen as hw_tcl_gen
from slashkit.emit.metadata.system_map_ctx import build_system_map_context
from slashkit.emit.render import render_template
from slashkit.emit.sim import tcl_gen as sim_tcl_gen


def _ethernet(tmp_path, network):
    ctx = build_system_map_context({}, [], clock_hz=200_000_000,
                                   shell_type="service", network=network)
    out = tmp_path / "system_map.xml"
    render_template("system_map.xml", out, ctx)
    eth = ET.parse(out).getroot().find("ServiceLayer/Ethernet")
    return eth.get("enabled"), eth.get("dynamic_rate"), [int(e.get("index")) for e in eth]


def _n(*eth, dyn=False):
    return NetworkSpec(enabled_eth=set(eth), dynamic_rate=dyn)


@pytest.mark.parametrize("network, expected", [
    (None, ("false", "false", [])),
    (_n(), ("false", "false", [])),
    (_n(3, 1), ("true", "false", [1, 3])),
    (_n(0, 1, 2, 3, dyn=True), ("true", "true", [0, 1, 2, 3])),
    (_n(dyn=True), ("false", "false", [])),
])
def test_ethernet_entry(tmp_path, network, expected):
    assert _ethernet(tmp_path, network) == expected


@pytest.mark.parametrize("mod", [hw_tcl_gen, emu_tcl_gen, sim_tcl_gen])
def test_tcl_gen_passes_the_network_spec(mod):
    """The parsed [network] section is cfg.net; getattr(cfg, "network") found
    nothing, so every system map said Ethernet enabled="false"."""
    src = inspect.getsource(mod)
    assert "network=cfg.net," in src
    assert 'getattr(cfg, "network"' not in src
