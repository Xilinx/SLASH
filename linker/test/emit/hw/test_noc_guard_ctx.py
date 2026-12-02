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

"""Tests for the NoC port guards: one on every kernel AXI4 master that is not on HBM, clocked and
reset with its kernel, and the user_drained output driven in every case."""

import importlib.resources as resources
from pathlib import Path

import jinja2
import pytest

from slashkit.core.kernel import Kernel, KernelInstance
from slashkit.core.port import BusType, Port
from slashkit.emit.hw.user_region.kernel_ctx import build_kernel_add_context
from slashkit.emit.hw.user_region.noc_guard_ctx import build_noc_guard_context


def _inst(name, mem_sp, reset=True):
    ports = {"ap_clk": Port(name="ap_clk", ptype=BusType.CLOCK, width=1),
             "m_axi_gmem0": Port(name="m_axi_gmem0", ptype=BusType.AXI4FULL, width=512),
             "m_axi_gmem1": Port(name="m_axi_gmem1", ptype=BusType.AXI4FULL, width=512),
             "axis_out": Port(name="axis_out", ptype=BusType.AXIS, width=512)}
    if reset:
        ports["ap_rst_n"] = Port(name="ap_rst_n", ptype=BusType.RESET, width=1)
    inst = KernelInstance(name=name, kernel=Kernel(
        name="k", component_xml_path=Path(), ports=ports))
    inst.params["mem_sp"] = mem_sp
    return inst


def test_every_non_hbm_axi4_master_gets_a_guard():
    instances = {
        "k_1": _inst("k_1", {"m_axi_gmem0": {"domain": "DDR", "index": 0},
                             "m_axi_gmem1": {"domain": "HBM", "index": 3}}),
        "k_0": _inst("k_0", {"m_axi_gmem0": {"domain": "HOST", "index": None}}, reset=False),
    }
    g = build_noc_guard_context(instances)["noc_guards"]
    assert g == [
        {"name": "guard_k_0_m_axi_gmem0", "src_pin": "k_0/m_axi_gmem0", "clk_pin": "k_0/ap_clk",
         "rst_pin": "ilreduced_logic_0/Res"},
        {"name": "guard_k_1_m_axi_gmem0", "src_pin": "k_1/m_axi_gmem0", "clk_pin": "k_1/ap_clk",
         "rst_pin": "rst_leaf_k_1/Q"},
    ]


def test_hbm_only_kernels_get_none():
    instances = {"k": _inst("k", {"m_axi_gmem0": {"domain": "HBM", "index": 0},
                                  "m_axi_gmem1": {"domain": "HBM", "index": 1}})}
    assert build_noc_guard_context(instances)["noc_guards"] == []


def _render(template, **ctx):
    env = jinja2.Environment(loader=jinja2.FileSystemLoader(
        str(resources.files("slashkit.resources.templates"))))
    return env.get_template(template).render(
        **{**build_kernel_add_context({}), "smartconnects": [], **ctx})


@pytest.fixture(params=["slash_compute.tcl", "slash.tcl"])
def template(request):
    return request.param


def test_template_inserts_each_guard_before_the_ila_and_addresses(template):
    ctx = build_noc_guard_context(
        {"k": _inst("k", {"m_axi_gmem0": {"domain": "DDR", "index": 1}})})
    text = _render(template, **ctx)
    call = "slash_add_noc_guard guard_k_m_axi_gmem0 k/m_axi_gmem0 k/ap_clk rst_leaf_k/Q"
    assert call in text
    assert text.index(call) < text.index("# === Optional AXIS ILA debug ===")
    assert text.index(call) < text.index(
        "# === Assign all other addresses ===")


def test_template_drives_user_drained_with_or_without_guards(template):
    text = _render(template, noc_guards=[])
    assert "connect_bd_net [get_bd_pins guard_drained_and/Res] [get_bd_ports user_drained]" in text
    # without guards a register drives it (a constant RM output loses its partition pin)
    # without guards: the reset spine through a 1-input AND, so the port stays a scalar
    # (a [0:0] source renames it user_drained[0] and the static's partition pin is lost)
    assert "connect_bd_net [get_bd_pins rst_spine_sync/peripheral_aresetn] [get_bd_pins guard_drained_and/Op1]" in text
    assert "CONFIG.C_SIZE {1}" in text
    assert "guard_drained_one" not in text
    assert text.index("create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_spine_sync") \
        < text.index("rst_spine_sync/peripheral_aresetn] [get_bd_pins guard_drained_and/Op1]")
    # only on a shell that has the ports
    assert 'if {[get_bd_ports -quiet user_force] ne ""} {' in text
