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

"""Tests for the QSFP cage -> DCMAC port mapping of the service layer.

All four QSFP cages of the V80 can be enabled. eth_1 and eth_3 put their DCMAC
in dual mode, and DCMAC1 then serves QSFP3 on port 0 and QSFP2 on port 2, as
the DCMAC IP maps DCMAC_X0Y2; eth_N keeps NoC stream pair 2N either way.
"""

import types

import pytest

from slashkit.emit.render import render_template
from slashkit.emit.hw.service_region.service_layer_ctx import (
    build_service_axilite_ctx,
    build_service_layer_context,
    build_service_noc_axis_ctx,
    eth_ports,
)


def _net(*eth, dynamic_rate=False):
    return types.SimpleNamespace(enabled_eth=set(eth), dynamic_rate=dynamic_rate)


def _ports(*eth):
    return {p.eth: (p.hier, p.dcmac_port, p.quad, p.noc_slot) for p in eth_ports(_net(*eth))}


def test_even_cages_stay_single_port():
    """eth_0 + eth_2, the configuration before QSFP1/QSFP3 existed, is unchanged."""
    assert _ports(0, 2) == {
        0: ("qsfp_0_n_1", 0, "GTM_QUAD_X1Y7", 0),
        2: ("qsfp_2_n_3", 0, "GTM_QUAD_X0Y10", 4),
    }
    ctx = build_service_layer_context(_net(0, 2))
    assert (ctx["dual_qsfp_0"], ctx["dual_qsfp_1"]) == (0, 0)
    assert ctx["sl_qsfp_gt_ports"] == [
        {"hier": "qsfp_0_n_1", "intf": "qsfp_gt0", "port": "qsfp0_4x"},
        {"hier": "qsfp_2_n_3", "intf": "qsfp_gt0", "port": "qsfp2_4x"},
    ]


def test_all_four_cages():
    assert _ports(0, 1, 2, 3) == {
        0: ("qsfp_0_n_1", 0, "GTM_QUAD_X1Y7", 0),
        1: ("qsfp_0_n_1", 2, "GTM_QUAD_X1Y8", 2),
        2: ("qsfp_2_n_3", 2, "GTM_QUAD_X0Y10", 4),
        3: ("qsfp_2_n_3", 0, "GTM_QUAD_X0Y9", 6),
    }
    ctx = build_service_layer_context(_net(0, 1, 2, 3))
    assert (ctx["dc_enable_0"], ctx["dc_enable_1"]) == (1, 1)
    assert (ctx["dual_qsfp_0"], ctx["dual_qsfp_1"]) == (1, 1)
    assert {(g["hier"], g["intf"]): g["port"] for g in ctx["sl_qsfp_gt_ports"]} == {
        ("qsfp_0_n_1", "qsfp_gt0"): "qsfp0_4x",
        ("qsfp_0_n_1", "qsfp_gt1"): "qsfp1_4x",
        ("qsfp_2_n_3", "qsfp_gt0"): "qsfp3_4x",
        ("qsfp_2_n_3", "qsfp_gt1"): "qsfp2_4x",
    }


@pytest.mark.parametrize("eth, dcmac", [(1, 0), (3, 1)])
def test_odd_cage_alone_makes_its_dcmac_dual(eth, dcmac):
    ctx = build_service_layer_context(_net(eth))
    assert ctx[f"dc_enable_{dcmac}"] == 1 and ctx[f"dc_enable_{1 - dcmac}"] == 0
    assert ctx[f"dual_qsfp_{dcmac}"] == 1
    # The hierarchy has both GT interfaces; both go to their cages.
    assert len(ctx["sl_qsfp_gt_ports"]) == 2


def test_noc_links_and_tready_ties():
    ctx = build_service_noc_axis_ctx(_net(0, 1, 2, 3))
    links = {(l["src_pin"], l["dst_pin"]) for l in ctx["sl_axis_noc_links"]}
    assert links == {
        ("dummy_noc_0/M00_AXIS", "qsfp_0_n_1/S_AXIS_0"),
        ("qsfp_0_n_1/M_AXIS_0", "dummy_noc_m_0/S00_AXIS"),
        ("dummy_noc_2/M00_AXIS", "qsfp_0_n_1/S_AXIS_1"),
        ("qsfp_0_n_1/M_AXIS_1", "dummy_noc_m_2/S00_AXIS"),
        ("dummy_noc_4/M00_AXIS", "qsfp_2_n_3/S_AXIS_1"),
        ("qsfp_2_n_3/M_AXIS_1", "dummy_noc_m_4/S00_AXIS"),
        ("dummy_noc_6/M00_AXIS", "qsfp_2_n_3/S_AXIS_0"),
        ("qsfp_2_n_3/M_AXIS_0", "dummy_noc_m_6/S00_AXIS"),
    }
    assert ctx["sl_noc_tready_tie_slots"] == [1, 3, 5, 7]
    assert build_service_noc_axis_ctx(_net(0, 2))["sl_noc_tready_tie_slots"] == [
        1, 2, 3, 5, 6, 7]


def test_one_axilite_target_per_dcmac():
    ctx = build_service_axilite_ctx(_net(1, 2, 3))
    assert ctx["sl_qsfp_blocks"] == ["qsfp_0_n_1", "qsfp_2_n_3"]
    assert ctx["sl_mi_targets"][:2] == ["qsfp_0_n_1/s_axi", "qsfp_2_n_3/s_axi"]


def test_cage_out_of_range_is_rejected():
    with pytest.raises(ValueError, match="eth_4"):
        build_service_layer_context(_net(0, 4))


def test_template_wires_all_four_cages(tmp_path):
    net = _net(0, 1, 2, 3)
    ctx = {"project_name": "p", "service_layer_bd_name": "service_layer_p",
           "dcmac_tcl": "/x/slash_wrapper.tcl", "versal_dcmac_root": "/x/versal"}
    ctx.update(build_service_layer_context(net))
    ctx.update(build_service_axilite_ctx(net))
    ctx.update(build_service_noc_axis_ctx(net))
    out = tmp_path / "service_layer.tcl"
    render_template("service_layer.tcl", out, ctx)
    tcl = out.read_text()

    assert "set ::DUAL_QSFP_DCMAC0 1" in tcl and "set ::DUAL_QSFP_DCMAC1 1" in tcl
    for port, pin in [("qsfp0_4x", "qsfp_0_n_1/qsfp_gt0"), ("qsfp1_4x", "qsfp_0_n_1/qsfp_gt1"),
                      ("qsfp3_4x", "qsfp_2_n_3/qsfp_gt0"), ("qsfp2_4x", "qsfp_2_n_3/qsfp_gt1")]:
        assert (f"[slash_get_or_create_intf_port {port} Master xilinx.com:interface:gt_rtl:1.0] \\\n"
                f"    [get_bd_intf_pins {pin}]") in tcl
    ties = tcl[tcl.index("xlconstant_0_dout"):].split("\n\n", 1)[0]
    assert [f"dummy_noc_{i}/" in ties for i in range(8)] == [
        False, True, False, True, False, True, False, True]
    assert ties.rstrip().endswith("[get_bd_pins dummy_noc_7/M00_AXIS_tready]")


def _render(tmp_path, net):
    ctx = {"project_name": "p", "service_layer_bd_name": "service_layer_p",
           "dcmac_tcl": "/x/slash_wrapper.tcl", "versal_dcmac_root": "/x/versal"}
    ctx.update(build_service_layer_context(net))
    ctx.update(build_service_axilite_ctx(net))
    ctx.update(build_service_noc_axis_ctx(net))
    out = tmp_path / "service_layer.tcl"
    render_template("service_layer.tcl", out, ctx)
    return out.read_text()


def test_fixed_rate_anchor_is_unchanged(tmp_path):
    """Without dynamic_rate the anchor GPIO is the reset enables only, as before."""
    for eth, width in [((0, 1, 2, 3), 2), ((2,), 2)]:
        ctx = build_service_axilite_ctx(_net(*eth))
        assert (ctx["sl_anchor_width"], ctx["sl_anchor_default"], ctx["sl_rate_bits"]) == (
            width, "0x00000003", [])
        tcl = _render(tmp_path, _net(*eth))
        assert "set ::DCMAC_DYNAMIC_RATE 0" in tcl
        assert "_rate_bit" not in tcl


def test_dynamic_rate_bit_per_dcmac():
    """Bit 2 + d of the anchor GPIO is rate_100g of DCMAC d, 0 (200G) after reset."""
    ctx = build_service_axilite_ctx(_net(0, 1, 2, 3, dynamic_rate=True))
    assert ctx["sl_anchor_width"] == 4
    assert ctx["sl_anchor_default"] == "0x00000003"
    assert ctx["sl_rate_bits"] == [{"hier": "qsfp_0_n_1", "bit": 2},
                                   {"hier": "qsfp_2_n_3", "bit": 3}]
    # DCMAC1 alone: its reset enable stays bit 1, its rate bit stays 3
    ctx = build_service_axilite_ctx(_net(2, 3, dynamic_rate=True))
    assert ctx["sl_rate_bits"] == [{"hier": "qsfp_2_n_3", "bit": 3}]
    ctx = build_service_layer_context(_net(2, 3, dynamic_rate=True))
    assert ctx["dynamic_rate"] == 1


def _reset_slice(tcl, hier):
    cell = f"create_bd_cell -type ip -vlnv xilinx.com:ip:xlslice:1.0 {hier}_rst_bit"
    blk = tcl[tcl.index(cell):]
    blk = blk[:blk.index(f"[get_bd_cells {hier}_rst_bit]")]
    return blk[blk.index("DIN_FROM"):].split()[1], blk[blk.index("DIN_TO"):].split()[1]


def test_reset_bit_is_the_dcmac_index(tmp_path):
    """Bit d of the anchor GPIO resets DCMAC d whichever DCMACs the design has."""
    for eth, bits in [((0, 1, 2, 3), {"qsfp_0_n_1": 0, "qsfp_2_n_3": 1}),
                      ((0,), {"qsfp_0_n_1": 0}),
                      ((2,), {"qsfp_2_n_3": 1}),
                      ((2, 3), {"qsfp_2_n_3": 1})]:
        assert build_service_axilite_ctx(_net(*eth))["sl_reset_bit"] == bits
        tcl = _render(tmp_path, _net(*eth))
        for hier, bit in bits.items():
            assert _reset_slice(tcl, hier) == (f"{{{bit}}}", f"{{{bit}}}")
            assert f"window-anchor GPIO bit {bit}\n" in tcl


def test_dynamic_rate_without_cages_is_off():
    net = _net(dynamic_rate=True)
    assert build_service_layer_context(net)["dynamic_rate"] == 0
    assert build_service_axilite_ctx(net)["sl_rate_bits"] == []


def test_template_wires_rate_100g(tmp_path):
    tcl = _render(tmp_path, _net(0, 1, 2, 3, dynamic_rate=True))
    assert "set ::DCMAC_DYNAMIC_RATE 1" in tcl
    assert "CONFIG.C_GPIO_WIDTH   {4}" in tcl
    assert "CONFIG.C_DOUT_DEFAULT {0x00000003}" in tcl
    for hier, bit in [("qsfp_0_n_1", 2), ("qsfp_2_n_3", 3)]:
        assert f"CONFIG.DIN_FROM  {{{bit}}}" in tcl
        assert (f"connect_bd_net [get_bd_pins {hier}_rate_bit/Dout] "
                f"[get_bd_pins {hier}/rate_100g]") in tcl
    # the reset slices follow the wider GPIO
    assert tcl.count("CONFIG.DIN_WIDTH {4}") == 4
