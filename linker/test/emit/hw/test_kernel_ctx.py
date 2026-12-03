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

"""Tests for the user region's resets and AXI-Lite control: the spine synchroniser,
the kernel reset replicas (one per pinned SLR, one for unpinned kernels) and each
kernel's own reset register and control register slice."""

import importlib.resources as resources
from pathlib import Path

import jinja2
import pytest

from slashkit.core.kernel import Kernel, KernelInstance
from slashkit.core.port import BusType, Port
from slashkit.emit.hw.user_region.kernel_ctx import build_kernel_add_context
from slashkit.emit.hw.user_region.smartconnect_ctx import build_axilite_smartconnect_context


def _instances(slr_by_name, reset=True):
    ports = {"ap_clk": Port(name="ap_clk", ptype=BusType.CLOCK, width=1),
             "s_axi_control": Port(name="s_axi_control", ptype=BusType.AXILITE, width=32)}
    if reset:
        ports["ap_rst_n"] = Port(name="ap_rst_n", ptype=BusType.RESET, width=1)
    kernel = Kernel(name="k", component_xml_path=Path(), ports=ports)
    instances = {}
    for name, slr in slr_by_name.items():
        inst = KernelInstance(name=name, kernel=kernel)
        if slr is not None:
            inst.params["slr"] = slr
        instances[name] = inst
    return instances


def _render(template, **ctx):
    """Render a link template on top of an empty kernel context."""
    env = jinja2.Environment(loader=jinja2.FileSystemLoader(
        str(resources.files("slashkit.resources.templates"))))
    return env.get_template(template).render(
        **{**build_kernel_add_context({}), "smartconnects": [], **ctx})


def test_kernels_take_reset_from_the_replica_of_their_slr():
    ctx = build_kernel_add_context(_instances(
        {"k_0": 1, "k_1": None, "k_2": 2, "k_3": 1}))
    assert {r["src_pin"]: r["replica"] for r in ctx["resets"]} == {
        "k_0/ap_rst_n": "rst_repl_slr1", "k_1/ap_rst_n": "rst_repl_kernels",
        "k_2/ap_rst_n": "rst_repl_slr2", "k_3/ap_rst_n": "rst_repl_slr1"}
    assert ctx["reset_replicas"] == [
        "rst_repl_kernels", "rst_repl_slr1", "rst_repl_slr2"]


def test_every_kernel_has_its_own_reset_register_off_its_replica():
    ctx = build_kernel_add_context(_instances({"k_0": 1, "k_1": None}))
    assert {r["src_pin"]: r["leaf"] for r in ctx["resets"]} == {
        "k_0/ap_rst_n": "rst_leaf_k_0", "k_1/ap_rst_n": "rst_leaf_k_1"}
    assert ctx["reset_leaves"] == [
        {"name": "rst_leaf_k_0", "replica": "rst_repl_slr1"},
        {"name": "rst_leaf_k_1", "replica": "rst_repl_kernels"}]


def test_kernel_without_reset_port_has_no_reset_register():
    ctx = build_kernel_add_context(_instances({"k_0": None}, reset=False))
    assert ctx["resets"] == [] and ctx["reset_leaves"] == []


def test_without_floorplan_one_replica_feeds_every_kernel():
    ctx = build_kernel_add_context(_instances({"k_0": None, "k_1": None}))
    assert ctx["reset_replicas"] == ["rst_repl_kernels"]


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_template_builds_replicas_off_the_spine_without_bufg_fabric(template):
    ctx = build_kernel_add_context(_instances({"k_0": 1, "k_1": None}))
    out = _render(template, **ctx)
    assert "util_ds_buf_0" not in out
    assert ("[get_bd_pins rst_spine_sync/peripheral_aresetn] \\\n"
            "  [get_bd_pins ilreduced_logic_0/Op1]") in out
    # every hop of the reset tree has a register of its own in front (<cell>_pre)
    for replica in ("rst_repl_kernels", "rst_repl_slr1"):
        assert f"create_bd_cell -type ip -vlnv xilinx.com:ip:c_shift_ram:12.0 {replica} ]" in out
        assert f"connect_bd_net [get_bd_pins {replica}_pre/D] [get_bd_pins ilreduced_logic_0/Res]" in out
        assert f"connect_bd_net [get_bd_pins {replica}/D] [get_bd_pins {replica}_pre/Q]" in out
    for leaf, replica in (("rst_leaf_k_0", "rst_repl_slr1"), ("rst_leaf_k_1", "rst_repl_kernels")):
        assert f"create_bd_cell -type ip -vlnv xilinx.com:ip:c_shift_ram:12.0 {leaf} ]" in out
        assert f"connect_bd_net [get_bd_pins {leaf}/CLK] [get_bd_pins user_clk]" in out
        assert f"connect_bd_net [get_bd_pins {leaf}_pre/D] [get_bd_pins {replica}/Q]" in out
        assert f"connect_bd_net [get_bd_pins {leaf}/D] [get_bd_pins {leaf}_pre/Q]" in out
    assert "connect_bd_net [get_bd_pins k_0/ap_rst_n] [get_bd_pins rst_leaf_k_0/Q]" in out
    assert "connect_bd_net [get_bd_pins k_1/ap_rst_n] [get_bd_pins rst_leaf_k_1/Q]" in out
    assert "ap_rst_n] [get_bd_pins rst_repl_" not in out


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_static_reset_enters_through_a_synchroniser(template):
    """arstn is launched in the static region: it must reach no plain register in
    the RM, only proc_sys_reset's synchroniser, clocked by user_clk."""
    out = _render(template)
    assert "c_shift_ram_0" not in out
    assert ("create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 "
            "rst_spine_sync ]") in out
    assert ("connect_bd_net -net arstn_1  [get_bd_ports arstn] \\\n"
            "  [get_bd_pins rst_spine_sync/ext_reset_in]") in out
    assert "[get_bd_pins rst_spine_sync/slowest_sync_clk]" in out.split(
        "connect_bd_net -net user_clk_net")[1].split("\n\n")[0]
    assert "[get_bd_pins rst_spine_one/dout] [get_bd_pins rst_spine_sync/dcm_locked]" in out
    assert ("[get_bd_pins rst_spine_zero/dout] [get_bd_pins rst_spine_sync/aux_reset_in] "
            "[get_bd_pins rst_spine_sync/mb_debug_sys_rst]") in out


def test_axilite_endpoints_get_a_slice_reset_by_their_kernel():
    insts = _instances({"k_0": None, "k_1": None})
    insts.update(_instances({"k_2": None}, reset=False))
    ctx = build_axilite_smartconnect_context(
        insts, extra_slaves=["dbg_hub/S_AXI"])
    mi = {m["dst_pin"]: m for sc in ctx["smartconnects"] for m in sc["mi"]}
    assert mi["k_0/s_axi_control"]["slice"] == "axil_rs_k_0_s_axi_control"
    assert mi["k_0/s_axi_control"]["slice_rst"] == "rst_leaf_k_0/Q"
    assert mi["k_2/s_axi_control"]["slice_rst"] == "ilreduced_logic_0/Res"
    assert mi["dbg_hub/S_AXI"]["slice"] is None


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_template_reaches_kernel_control_through_its_slice(template):
    insts = _instances({"k_0": None})
    out = _render(template, **build_kernel_add_context(insts),
                  **build_axilite_smartconnect_context(insts, extra_slaves=["dbg_hub/S_AXI"]))
    s = "axil_rs_k_0_s_axi_control"
    # The SLASH AXI-Lite pipe, not a register slice: its inputs land raw on flops and its stages
    # split the distance, so the control path closes timing wherever the kernel is placed.
    assert f"create_bd_cell -type ip -vlnv amd.com:slash:axil_pipe:1.0 {s} ]" in out
    assert "axi_register_slice:2.1 axil_rs_" not in out
    assert "CONFIG.STAGES {4}] $axil_rs_k_0_s_axi_control" in out
    assert f"connect_bd_net [get_bd_pins {s}/aresetn] [get_bd_pins rst_leaf_k_0/Q]" in out
    assert (f"connect_bd_intf_net [get_bd_intf_pins smartconnect_0/M00_AXI] "
            f"[get_bd_intf_pins {s}/s_axi]") in out
    assert (f"connect_bd_intf_net [get_bd_intf_pins {s}/m_axi] "
            "[get_bd_intf_pins k_0/s_axi_control]") in out
    assert ("connect_bd_intf_net [get_bd_intf_pins smartconnect_0/M01_AXI] "
            "[get_bd_intf_pins dbg_hub/S_AXI]") in out


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_terminators_are_held_in_reset_off_the_spine(template):
    terms = [{"name": "axi_register_slice_memterm_0", "dst": "/hbm_vnoc_04/S00_AXI"},
             {"name": "axi_register_slice_hostterm_0", "dst": "/qdma_slave_bridge_noc/S00_AXI",
              "clk": "user_clk"}]
    out = _render(template, axi_terminators=terms)
    assert "CONFIG.CONST_VAL {0}] $term_rst_asserted" in out
    for t in terms:
        assert (f"connect_bd_net [get_bd_pins {t['name']}/aresetn] "
                "[get_bd_pins term_rst_asserted/dout]") in out
    assert "/aresetn] [get_bd_pins ilreduced_logic_0/Res]" not in out.split(
        "=== AXI Register Slice terminators")[1].split("=== HOST aggregation")[0]


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_no_terminators_no_constant_cell(template):
    assert "term_rst_asserted" not in _render(template, axi_terminators=[])


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_template_pipes_every_kernel_data_path(template):
    """Every kernel AXI4 master and stream goes through the linker's own pipeline, so only
    kernels can miss timing; the SmartConnect cascade gets an AXI-Lite pipe."""
    insts = _instances({"k_0": None, "k_1": None})
    out = _render(template, **build_kernel_add_context(insts),
                  **build_axilite_smartconnect_context(insts, extra_slaves=["dbg_hub/S_AXI"]))
    assert "proc slash_pipe_kernel_masters {kernels}" in out
    assert "slash_pipe_kernel_masters [list k_0 k_1 ]" in out
    assert "create_bd_cell -type ip -vlnv amd.com:slash:axi_pipe:1.0 $name" in out
    assert "create_bd_cell -type ip -vlnv amd.com:slash:axis_pipe:1.0 $name" in out
    # before addresses are assigned (deleting a net after that would drop its segments)
    assert out.index("slash_pipe_kernel_masters [list") < out.index(
        "\nassign_bd_address\n")


@pytest.mark.parametrize("template", ["slash.tcl", "slash_compute.tcl"])
def test_control_path_moves_to_ctrl_clk_when_the_static_has_it(template):
    """On a static with a ctrl_clk port the control NoC port, SmartConnects and cascade run on it,
    and every kernel (and extra slave) is reached through an axil_cdc_pipe into the user clock;
    on an older static everything stays on the user clock."""
    insts = _instances({"k_0": None})
    out = _render(template, **build_kernel_add_context(insts),
                  **build_axilite_smartconnect_context(insts, extra_slaves=["dbg_hub/S_AXI"]))
    assert 'set slash_ctrl [expr {[get_bd_ports -quiet ctrl_clk] ne ""}]' in out
    # axi_noc_0/aclk0
    assert "connect_bd_net [get_bd_ports ctrl_clk] $pin" in out
    assert "create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_ctrl_sync" in out
    assert "connect_bd_net [get_bd_pins smartconnect_0/aclk]    [get_bd_ports ctrl_clk]" in out
    s = "axil_rs_k_0_s_axi_control"
    assert f"create_bd_cell -type ip -vlnv amd.com:slash:axil_cdc_pipe:1.0 {s} ]" in out
    assert f"connect_bd_net [get_bd_pins {s}/m_aclk]    [get_bd_pins user_clk]" in out
    assert f"connect_bd_net [get_bd_pins {s}/m_aresetn] [get_bd_pins rst_leaf_k_0/Q]" in out
    assert "create_bd_cell -type ip -vlnv amd.com:slash:axil_cdc_pipe:1.0 smartconnect_0_x1 ]" in out
    # the old path is still there for statics without ctrl_clk
    assert f"create_bd_cell -type ip -vlnv amd.com:slash:axil_pipe:1.0 {s} ]" in out
