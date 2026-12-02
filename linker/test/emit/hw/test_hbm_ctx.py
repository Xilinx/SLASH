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

from pathlib import Path
from types import SimpleNamespace

import jinja2

from slashkit.core.port import BusType
from slashkit.emit.hw.user_region.hbm_ctx import build_hbm_smartconnect_context

_TEMPLATES = Path(__file__).resolve(
).parents[3] / "slashkit" / "resources" / "templates"


def _inst(name, ports):
    """ports: {port_name: (width, hbm_index)}"""
    kports = {p: SimpleNamespace(ptype=BusType.AXI4FULL, width=w)
              for p, (w, _) in ports.items()}
    return SimpleNamespace(
        name=name,
        params={"mem_sp": {p: {"domain": "HBM", "index": i}
                           for p, (_, i) in ports.items()}},
        kernel=SimpleNamespace(port=lambda p: kports[p]))


class _Bd:
    def mem(self, domain, idx):
        return SimpleNamespace(width=256, rtl_name=f"HBM_AXI_{idx:02d}", name=f"HBM_AXI_{idx:02d}")


def _ctx():
    insts = {
        # merged: SmartConnect only
        "k256": _inst("k256", {"m0": (256, 0)}),
        # merged, downsized in the SmartConnect
        "k512": _inst("k512", {"m0": (512, 1)}),
        # shared at 256: explicit wide boundary
        "a": _inst("a", {"m0": (256, 2)}),
        "b": _inst("b", {"m0": (256, 2)}),
        # shared at 512: wide boundary + dwidth
        "c": _inst("c", {"m0": (512, 3)}),
        "d": _inst("d", {"m0": (128, 3)}),
    }
    return build_hbm_smartconnect_context(insts, _Bd())


def test_every_hbm_port_is_driven_by_the_boundary_ip():
    ctx = _ctx()
    out = {o["dst_port"]: o["src_pin"] for o in ctx["hbm_root_out"]}
    assert out == {
        f"HBM_AXI_{i:02d}": f"hbm_sc_{i:02d}_bnd/m_axi" for i in range(4)}
    bnd_in = {r["idx"]: r["bnd_in"] for r in ctx["hbm_root_create"]}
    assert bnd_in == {0: "hbm_sc_00/M00_AXI", 1: "hbm_sc_01/M00_AXI",
                      2: "hbm_sc_02_wide/M_AXI", 3: "hbm_sc_03_dwidth/M00_AXI"}


def test_templates_build_the_boundary_ip_and_no_hbm_register_slice():
    for t in ("slash.tcl", "slash_compute.tcl"):
        src = (_TEMPLATES / t).read_text()
        start = src.index("{% for r in hbm_root_create")
        end = src.index("{% endfor %}", src.index(
            "{{ r.name }}_bnd/s_axi")) + len("{% endfor %}")
        tcl = jinja2.Template(src[start:end]).render(**_ctx())
        for i in range(4):
            assert (f"create_bd_cell -type ip -vlnv amd.com:slash:hbm_strip_bnd:1.0 hbm_sc_{i:02d}_bnd"
                    in tcl), t
            assert f"[get_bd_pins hbm_sc_{i:02d}_bnd/aclk]" in tcl
        assert "connect_bd_intf_net [get_bd_intf_pins hbm_sc_03_dwidth/M00_AXI] [get_bd_intf_pins hbm_sc_03_bnd/s_axi]" in tcl
        assert "_out/S_AXI" not in tcl, t


def test_template_checks_refer_to_cells_that_exist():
    for t in ("slash.tcl", "slash_compute.tcl"):
        src = (_TEMPLATES / t).read_text()
        assert "{{ r.name }}_out" not in src, t
        assert "{{ r.name }}_bnd/aclk]] ne" in src, t
