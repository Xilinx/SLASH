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
from typing import Set, Dict, Any, List
from dataclasses import dataclass
from pathlib import Path
import shutil

from slashkit.emit.hw.user_region.anchor_ctx import ANCHOR_RANGE, WINDOW_BYTES

# Source checkout only: the submodule lives outside the slashkit package, so it is
# never present in an installed wheel/deb. Packaged installs carry a staged copy
# under slashkit/resources/dcmac/versal instead - see stage_versal_dcmac().
_SLASH_ROOT = Path(__file__).resolve().parents[5]
_DCMAC_VERSAL = _SLASH_ROOT / "submodules" / "Versal-DCMAC"

# Subdirectories of Versal-DCMAC the build needs; the rest (example/, images/)
# is not staged.
_VERSAL_DCMAC_DIRS = ("hdl", "tcl")

_VERSAL_DCMAC_MISSING = (
    "Versal-DCMAC sources not found (looked for a staged copy at {staged} and "
    "for the submodule at {submodule}). From a source checkout, run:\n"
    "    git submodule update --init submodules/Versal-DCMAC"
)

#! Base of the service-layer RP's AXI-Lite aperture, matching the APERTURES on
#! /service_layer/S_AXILITE_INI in resources/base/service/scripts/top.tcl.
SL_AXILITE_BASE = 0x0203_0000_0000
#! Window anchor for that RP -- same role as the slash RP's, see anchor_ctx.
SL_ANCHOR_NAME = "sl_window_anchor"
SL_ANCHOR_OFFSET = SL_AXILITE_BASE + WINDOW_BYTES - ANCHOR_RANGE
#! Outputs of the anchor's GPIO (data register at its offset):
#!   bit d      (d < 2)  reset enable of DCMAC d (the bit of a DCMAC the
#!                       design does not have is unused); 1 after reset, 0
#!                       then 1 reruns its reset sequence (and resets its
#!                       registers)
#!   bit 2 + d           [network] dynamic_rate=1 only: rate_100g of DCMAC d;
#!                       0 after reset (200G)
SL_RATE_BIT_BASE = 2


def stage_versal_dcmac(dest: Path) -> Path:
    """
    Make the Versal-DCMAC sources available at *dest*, so the generated build
    directory is self-contained and independent of where slashkit is installed.

    Two situations:
      - packaged install: export_package() has already copied the staged tree
        from slashkit/resources/dcmac/versal into *dest*, so this is a no-op;
      - source checkout: copy hdl/ and tcl/ out of submodules/Versal-DCMAC.

    Raises FileNotFoundError with the submodule init command if neither exists.
    """
    if (dest / "tcl" / "dcmac.tcl").is_file():
        return dest

    if not (_DCMAC_VERSAL / "tcl" / "dcmac.tcl").is_file():
        raise FileNotFoundError(_VERSAL_DCMAC_MISSING.format(
            staged=dest, submodule=_DCMAC_VERSAL))

    for name in _VERSAL_DCMAC_DIRS:
        shutil.copytree(_DCMAC_VERSAL / name, dest / name, dirs_exist_ok=True)
    return dest


@dataclass(frozen=True)
class NetworkSpecView:
    enabled_eth: Set[int]


#! QSFP cages of the V80 and the DCMAC port that serves each one.
#!
#!   eth_0  QSFP0  DCMAC0 (DCMAC_X1Y1, qsfp_0_n_1)  GTM_QUAD_X1Y7
#!   eth_1  QSFP1  DCMAC0                           GTM_QUAD_X1Y8
#!   eth_2  QSFP2  DCMAC1 (DCMAC_X0Y2, qsfp_2_n_3)  GTM_QUAD_X0Y10
#!   eth_3  QSFP3  DCMAC1                           GTM_QUAD_X0Y9
#!
#! A DCMAC serves its second cage (eth_1, eth_3) only in dual mode, where the
#! Versal-DCMAC hierarchy runs both 200GAUI-4 ports, 0 and 2. Dual mode is
#! selected when the odd cage is enabled; a DCMAC with only its even cage
#! enabled stays single-port, as before. The DCMAC IP assigns the ports of
#! DCMAC_X0Y2 in dual mode as port 0 -> GTM_QUAD_X0Y9 (QSFP3) and port 2 ->
#! GTM_QUAD_X0Y10 (QSFP2), so eth_2 moves from port 0 to port 2 when eth_3 is
#! enabled as well. On the NoC nothing moves: eth_N always uses stream pair 2N
#! (dcmac_axis_noc_<2N> / dummy_noc_<2N>).
ETH_PORTS = (0, 1, 2, 3)
_ETH_QUAD = {0: "GTM_QUAD_X1Y7", 1: "GTM_QUAD_X1Y8",
             2: "GTM_QUAD_X0Y10", 3: "GTM_QUAD_X0Y9"}
_DCMAC_HIER = {0: "qsfp_0_n_1", 1: "qsfp_2_n_3"}


@dataclass(frozen=True)
class EthPort:
    """Where one enabled eth_<idx> lives in the service layer."""
    eth: int          # eth_<eth> = QSFP<eth>
    dcmac: int        # 0 or 1
    hier: str         # Versal-DCMAC hierarchy in the service layer
    dual: bool        # its DCMAC runs both ports
    # 0: port 0 (S/M_AXIS_0, qsfp_gt0); 1: port 2 (S/M_AXIS_1, qsfp_gt1)
    side: int
    quad: str         # GT quad site of the cage
    noc_slot: int     # NoC stream pair (dummy_noc_<n>, dummy_noc_m_<n>)

    @property
    def dcmac_port(self) -> int:
        return 2 * self.side

    @property
    def gt_intf(self) -> str:
        return f"qsfp_gt{self.side}"

    @property
    def gtwiz(self) -> str:
        return f"gtwiz_versal_{self.side}"


def _enabled_eth(net) -> Set[int]:
    enabled = set(getattr(net, "enabled_eth", set()) or ())
    bad = sorted(i for i in enabled if i not in ETH_PORTS)
    if bad:
        raise ValueError(
            f"[network] eth_{bad[0]}: the V80 has QSFP cages eth_0 to eth_3 only")
    return enabled


def _dynamic_rate(net) -> bool:
    return bool(getattr(net, "dynamic_rate", False))


def eth_ports(net) -> List[EthPort]:
    """The enabled QSFP cages and the DCMAC port behind each, by eth index."""
    enabled = _enabled_eth(net)
    ports: List[EthPort] = []
    for eth in sorted(enabled):
        dcmac = eth // 2
        dual = (2 * dcmac + 1) in enabled
        if dcmac == 0:
            side = eth  # eth_0 port 0, eth_1 port 2
        elif dual:
            side = 0 if eth == 3 else 1
        else:
            side = 0
        ports.append(EthPort(eth=eth, dcmac=dcmac, hier=_DCMAC_HIER[dcmac],
                             dual=dual, side=side, quad=_ETH_QUAD[eth],
                             noc_slot=2 * eth))
    return ports


def build_service_layer_context(net) -> dict:
    """
    DCMAC enables and modes, and the QSFP boundary ports of each DCMAC:
      DCMAC0 (qsfp_0_n_1) <- eth_0 / eth_1, dual when eth_1 is enabled
      DCMAC1 (qsfp_2_n_3) <- eth_2 / eth_3, dual when eth_3 is enabled
    """
    ports = eth_ports(net)
    dc = {d: [p for p in ports if p.dcmac == d] for d in (0, 1)}
    dual = {d: int(any(p.dual for p in dc[d])) for d in (0, 1)}

    # Boundary GT ports per enabled DCMAC: every port of the DCMAC hierarchy,
    # including the idle even port of a dual DCMAC whose even cage is not
    # enabled (the hierarchy has the GT interface either way).
    gt_ports: List[dict] = []
    for d in (0, 1):
        if not dc[d]:
            continue
        sides = (0, 1) if dual[d] else (0,)
        for side in sides:
            if d == 0:
                eth = side
            else:
                eth = (3 if side == 0 else 2) if dual[d] else 2
            gt_ports.append({"hier": _DCMAC_HIER[d], "intf": f"qsfp_gt{side}",
                             "port": f"qsfp{eth}_4x"})

    return {
        "needs_dcmac": bool(ports),
        "dynamic_rate": int(bool(ports) and _dynamic_rate(net)),
        "dc_enable_0": int(bool(dc[0])),
        "dc_enable_1": int(bool(dc[1])),
        "dual_qsfp_0": dual[0],
        "dual_qsfp_1": dual[1],
        "sl_qsfp_gt_ports": gt_ports,
    }


def dcmac_paths(dcmac_dir: Path) -> Dict[str, Any]:
    """
    Resolve the service-layer DCMAC asset paths, all of them inside the build
    directory *dcmac_dir* so the emitted Tcl never points back at the checkout.
    """
    return {
        "dcmac_tcl":          str(dcmac_dir / "tcl" / "slash_wrapper.tcl"),
        "versal_dcmac_root":  str(dcmac_dir / "versal"),
    }


def build_service_axilite_ctx(net) -> Dict[str, Any]:
    """
    Build SmartConnect context for service_layer:
      - NUM_CLKS: 2 (aclk0, aclk1)
      - NUM_SI:   1 (drives from top 'S_AXILITE')
      - NUM_MI:   # of enabled DCMAC hier blocks (qsfp_0_n_1, qsfp_2_n_3)
      - MI targets: <qsfp_x>/s_axi

    eth_0 / eth_1 -> qsfp_0_n_1, eth_2 / eth_3 -> qsfp_2_n_3 (one block per DCMAC).
    """
    qsfp_blocks: list[str] = []
    mi_targets: list[str] = []

    for hier in sorted({p.hier for p in eth_ports(net)}):
        qsfp_blocks.append(hier)
        mi_targets.append(f"{hier}/s_axi")

    # The service-layer RP has the same NoC aperture problem as the slash RP
    # (issue 228): the static shell declares a constant 128 MiB at
    # 0x203_0000_0000 for /service_layer/S_AXILITE_INI (top.tcl), while the
    # DCMAC control segments assigned in dcmac/tcl/slash_wrapper.tcl top out at
    # 0x203_0304_0000 -- so the NSU is sized to 64 MiB, not 128 MiB, and it
    # moves with the [network] configuration. Anchor the span the same way.
    #
    # Only when there is an xbar at all: with no DCMAC the fan-out does not
    # exist, axi_noc_0/M00_AXI is unconnected, and the service-layer RM is not
    # rebuilt either (__main__.py gates it on networking being enabled).
    have_xbar = len(mi_targets) > 0
    if have_xbar:
        mi_targets.append(f"{SL_ANCHOR_NAME}/S_AXI")

    num_mi = len(mi_targets)

    # Anchor GPIO outputs (SL_RATE_BIT_BASE): bit d is the reset enable of
    # DCMAC d whichever DCMACs the design has, so the host side has one fixed
    # layout (2 bits also keeps xlslice valid, it takes DIN_WIDTH 2 and up);
    # with dynamic_rate also each DCMAC's rate_100g.
    reset_bits = SL_RATE_BIT_BASE
    reset_bit = {h: d for d, h in _DCMAC_HIER.items() if h in qsfp_blocks}
    rate_bits: list[dict] = []
    if have_xbar and _dynamic_rate(net):
        for hier in qsfp_blocks:
            dcmac = next(d for d, h in _DCMAC_HIER.items() if h == hier)
            rate_bits.append({"hier": hier, "bit": SL_RATE_BIT_BASE + dcmac})
    anchor_width = SL_RATE_BIT_BASE + 2 if rate_bits else reset_bits

    return {
        # smartconnect presence
        "sl_have_xbar": have_xbar,

        # window anchor (see above); consumed by service_layer.tcl
        "sl_window_anchor_enabled": have_xbar,
        "sl_window_anchor_name": SL_ANCHOR_NAME,
        "sl_window_anchor_offset": f"0x{SL_ANCHOR_OFFSET:012X}",
        "sl_window_anchor_range": f"0x{ANCHOR_RANGE:08X}",
        "sl_anchor_width": anchor_width,
        # reset enables 1, rate bits 0 (200G)
        "sl_anchor_default": f"0x{(1 << reset_bits) - 1:08X}",
        "sl_reset_bit": reset_bit,
        "sl_rate_bits": rate_bits,

        # properties
        # aclk: service_clk; aclk1: freerunning_clk, the DCMAC AXI4-Lite clock
        "sl_num_clks": 2 if qsfp_blocks else 1,
        "sl_num_si": 1,
        "sl_num_mi": num_mi,

        # wiring
        # top-level service_layer AXI-Lite interface
        "sl_si_src_if": "axi_noc_0/M00_AXI",
        "sl_clk0": "service_clk",            # service_layer clock pins
        "sl_rstn": "ilreduced_logic_0/Res",

        # MI endpoints and qsfp blocks for clk/rst tie-off
        # e.g. ["qsfp_0_n_1/s_axi", "qsfp_2_n_3/s_axi"]
        "sl_mi_targets": mi_targets,
        "sl_qsfp_blocks": qsfp_blocks,     # e.g. ["qsfp_0_n_1", "qsfp_2_n_3"]

        # preferred instance names
        "sl_smartconnect_path": "smartconnect_0",
        "sl_smartconnect_name": "sl_xbar",
    }


# emit/service_layer_ctx.py


def build_service_noc_axis_ctx(net) -> Dict[str, Any]:
    """
    Build AXIS links between qsfp_* and dummy NoC endpoints inside 'service_layer'.

    eth_N uses NoC stream pair X = 2N, whatever DCMAC port serves it (eth_ports):
      Fabric -> MAC:  dummy_noc_X/M00_AXIS  -> <hier>/S_AXIS_<side>
      MAC -> Fabric:  <hier>/M_AXIS_<side>  -> dummy_noc_m_X/S00_AXIS

    dummy_noc_1..3 and 5..7 have their M00_AXIS tready tied to 1 unless a
    link uses them (sl_noc_tready_tie_slots), as the service layer always did.
    """
    links: List[dict] = []
    used: Set[int] = set()

    for p in eth_ports(net):
        links.append({  # fabric -> MAC
            "src_pin": f"dummy_noc_{p.noc_slot}/M00_AXIS",
            "dst_pin": f"{p.hier}/S_AXIS_{p.side}",
        })
        links.append({  # MAC -> fabric
            "src_pin": f"{p.hier}/M_AXIS_{p.side}",
            "dst_pin": f"dummy_noc_m_{p.noc_slot}/S00_AXIS",
        })
        used.add(p.noc_slot)

    tie = [i for i in (1, 2, 3, 5, 6, 7) if i not in used]
    return {"sl_axis_noc_links": links, "sl_noc_tready_tie_slots": tie}
