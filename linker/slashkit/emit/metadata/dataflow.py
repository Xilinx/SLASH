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

"""Dataflow graph of a linked design, built from config.cfg alone.

The graph has one node per kernel instance, network port, host endpoint and
memory target, and one edge per stream_connect and per memory mapping. It is
written as JSON (for applications) and as Graphviz DOT (for viewing). No
Vivado or HLS run is needed; given the kernels' component.xml files the graph
also carries port widths and the default MEM mappings of unmapped AXI4FULL
ports, resolved exactly as for system_map.xml.
"""

from __future__ import annotations
from pathlib import Path
from typing import Dict, List, Optional, Tuple
import json
import logging
import re
import xml.etree.ElementTree as ET

from jinja2 import Environment, PackageLoader, StrictUndefined

from slashkit.core.connectivity import ConnectivityConfig
from slashkit.core.floorplan import installed_mem_slr
from slashkit.core.kernel import KernelInstance
from slashkit.core.port import BusType
from slashkit.emit.hw.service_region.network_ctx import (
    _parse_eth_endpoint,
    _resolve_port_name,
)
from slashkit.emit.metadata.system_map_ctx import (
    _assign_mem_indices,
    _coerce_optional_int,
    _format_target,
    resolve_system_map_clock,
)
from slashkit.parser.component_parser import parse_component_xml
from slashkit.parser.config_parser import (
    apply_config_to_instances,
    parse_connectivity_file,
)

logger = logging.getLogger(__name__)

FORMAT_NAME = "slash-dataflow"
FORMAT_VERSION = 1

_ETH_INST_RE = re.compile(r"^eth_(\d+)$", re.IGNORECASE)
_QDMA_PORT_RE = re.compile(r"^qdma_\d+$", re.IGNORECASE)

# Shell blocks of the block view: one source per kernel port type.
CLOCK_NODE = "user_clk"
RESET_NODE = "user_rst"
CONTROL_NODE = "host_ctrl"
_SHELL_SOURCES = {
    # port type: (node id, node kind, source port, edge kind)
    BusType.CLOCK: (CLOCK_NODE, "clock", "clk", "clock"),
    BusType.RESET: (RESET_NODE, "reset", "rst_n", "reset"),
    BusType.AXILITE: (CONTROL_NODE, "control", "M_AXI", "control"),
}
_DIRECTION = {"slave": "in", "master": "out"}
_SHELL_KINDS = ("clock", "reset", "control")


def _bus_name(ptype: BusType) -> str:
    return ptype.name.lower()


class _Graph:
    """Collects nodes and edges in a stable order."""

    def __init__(self) -> None:
        self.nodes: Dict[str, dict] = {}
        self.edges: List[dict] = []

    def node(self, node_id: str, **attrs) -> dict:
        n = self.nodes.get(node_id)
        if n is None:
            n = {"id": node_id, **attrs}
            self.nodes[node_id] = n
        return n

    @staticmethod
    def port(node: dict, name: str, bus: str, width: Optional[int],
             direction: Optional[str]) -> dict:
        ports = node.setdefault("ports", [])
        for p in ports:
            if p["name"] == name:
                if p["direction"] is None:
                    p["direction"] = direction
                return p
        p = {"name": name, "bus": bus, "width": width, "direction": direction}
        ports.append(p)
        return p


def build_dataflow_graph(
    cfg: ConnectivityConfig,
    instances: Optional[List[KernelInstance]] = None,
    *,
    clock_hz: Optional[int] = None,
    base_addrs: Optional[Dict[str, int]] = None,
    num_mem_ports: int = 8,
) -> dict:
    """
    Build the dataflow graph of a design.

    cfg is the parsed config.cfg. instances, when given, are the kernel
    instances from apply_config_to_instances(); they add port types and widths
    and the default MEM mappings. Without them the graph holds only what
    config.cfg names. base_addrs maps instance names to the AXI-Lite base
    addresses of system_map.xml, when they are known. Problems in the
    configuration are logged, not raised: the link flows report them, and the
    graph should still show the design.
    """
    by_name = {inst.name: inst for inst in (instances or [])}
    have_kernels = instances is not None
    g = _Graph()

    # Kernel instances, in nk= order.
    clocks = {c.inst: c.freq_hz for c in cfg.clocks}
    slrs = {s.inst: s.slr for s in cfg.floorplan}
    for nk in cfg.nk:
        for name in nk.instance_names:
            node = g.node(name, kind="kernel", kernel=nk.kernel_type,
                          clock_hz=clocks.get(name), slr=slrs.get(name),
                          ports=[])
            inst = by_name.get(name)
            if inst is None:
                continue
            for p in inst.kernel.ports.values():
                g.port(node, p.name, _bus_name(p.ptype), p.width,
                       _DIRECTION.get(p.mode))

    enabled_eth = set(getattr(cfg.net, "enabled_eth", None) or ())
    for idx in sorted(enabled_eth):
        g.node(f"eth_{idx}", kind="network", enabled=True, ports=[])

    def endpoint(inst_name: str, port_name: str, role: str) -> Tuple[str, str, Optional[int]]:
        """Resolve one end of a stream to (node id, port name, width)."""
        where = f"stream_connect {role} '{inst_name}.{port_name}'"
        direction = "out" if role == "source" else "in"
        axis = _bus_name(BusType.AXIS)
        if _ETH_INST_RE.match(inst_name):
            try:
                eth_idx, lane = _parse_eth_endpoint(f"{inst_name}.{port_name}")
            except ValueError:
                eth_idx = int(_ETH_INST_RE.match(inst_name).group(1))
                lane = port_name
                logger.warning(
                    "%s: not a network lane (tx0, tx1, rx0, rx1).", where)
            node_id = f"eth_{eth_idx}"
            if eth_idx not in enabled_eth:
                logger.warning(
                    "%s: eth_%d is not enabled in [network].", where, eth_idx)
            node = g.node(node_id, kind="network",
                          enabled=eth_idx in enabled_eth, ports=[])
            g.port(node, lane, axis, None, direction)
            return node_id, lane, None

        if inst_name.lower().startswith("cips") and _QDMA_PORT_RE.match(port_name):
            node = g.node(inst_name, kind="host", ports=[])
            g.port(node, port_name, axis, None, direction)
            return inst_name, port_name, None

        node = g.nodes.get(inst_name)
        if node is None or node["kind"] != "kernel":
            logger.warning("%s: unknown instance '%s'.", where, inst_name)
            node = g.node(inst_name, kind="unknown", ports=[])
            g.port(node, port_name, axis, None, direction)
            return inst_name, port_name, None

        inst = by_name.get(inst_name)
        if inst is None:
            g.port(node, port_name, axis, None, direction)
            return inst_name, port_name, None
        try:
            canon = _resolve_port_name(inst.kernel, port_name)
        except KeyError:
            logger.warning("%s: kernel '%s' has no such port.",
                           where, inst.kernel.name)
            g.port(node, port_name, axis, None, direction)
            return inst_name, port_name, None
        p = inst.kernel.port(canon)
        if p.ptype != BusType.AXIS:
            logger.warning("%s: port is %s, not AXIS.", where, p.ptype.name)
        return inst_name, canon, p.width

    for s in cfg.streams:
        src, src_port, src_w = endpoint(s.src_inst, s.src_port, "source")
        dst, dst_port, dst_w = endpoint(s.dst_inst, s.dst_port, "sink")
        edge = {"kind": "stream", "src": src, "src_port": src_port,
                "dst": dst, "dst_port": dst_port,
                "width": src_w if src_w is not None else dst_w}
        if src_w is not None and dst_w is not None and src_w != dst_w:
            logger.warning(
                "stream_connect '%s.%s:%s.%s' joins a %d-bit port to a %d-bit port.",
                src, src_port, dst, dst_port, src_w, dst_w)
            edge["dst_width"] = dst_w
        g.edges.append(edge)

    # Memory mappings. With kernels, follow the instances' resolved mem_sp
    # (explicit sp= first, then the default MEM for every other AXI4FULL
    # port) and give bare MEM ports the round-robin index system_map.xml
    # records. Without kernels, only the sp= lines are known, and a bare MEM
    # stays unresolved.
    mem_edges: List[tuple] = []
    if have_kernels:
        mem_indices = _assign_mem_indices(
            {n: by_name[n] for n in g.nodes if n in by_name},
            num_mem_ports=num_mem_ports)
        explicit = {(sp.inst, sp.port.lower()) for sp in cfg.sps}
        for node_id, node in g.nodes.items():
            inst = by_name.get(node_id)
            if inst is None:
                continue
            mem_sp = inst.params.get("mem_sp", {}) or {}
            for p in inst.kernel.ports_of_type(BusType.AXI4FULL):
                tgt = mem_sp.get(p.name)
                if not tgt:
                    continue
                domain = str(tgt.get("domain", "")).upper()
                idx = _coerce_optional_int(tgt.get("index"))
                if domain == "MEM" and idx is None:
                    idx = mem_indices.get((node_id, p.name))
                mapping = ("explicit" if (node_id, p.name.lower()) in explicit
                           else "default")
                mem_edges.append(
                    (node_id, p.name, domain, idx, mapping, p.width))
    else:
        for sp in cfg.sps:
            if sp.inst not in g.nodes:
                logger.warning("sp '%s.%s': unknown instance '%s'.",
                               sp.inst, sp.port, sp.inst)
                g.node(sp.inst, kind="unknown", ports=[])
            g.port(g.nodes[sp.inst], sp.port,
                   _bus_name(BusType.AXI4FULL), None, "out")
            mem_edges.append(
                (sp.inst, sp.port, sp.target.domain,
                 _coerce_optional_int(sp.target.index), "explicit", None))

    memory_nodes: Dict[str, dict] = {}
    for inst_name, port, domain, idx, mapping, width in mem_edges:
        target = _format_target(domain, idx)
        if target not in memory_nodes:
            memory_nodes[target] = {
                "id": target,
                "kind": "host" if domain == "HOST" else "memory",
                "domain": domain,
                "index": idx,
            }
        g.edges.append({"kind": "memory", "src": inst_name, "src_port": port,
                        "dst": target, "width": width, "mapping": mapping})

    def _mem_key(n: dict) -> tuple:
        return (n["domain"], -1 if n["index"] is None else n["index"])

    if clock_hz is None:
        clock_hz = resolve_system_map_clock(None, by_name) if have_kernels \
            else (min(clocks.values()) if clocks
                  else resolve_system_map_clock(None, {}))

    # The shell side of every kernel: the user clock, the user reset and the
    # host's AXI-Lite control path. Only known from the kernels' ports.
    shell = _Graph()
    for node_id, node in g.nodes.items():
        inst = by_name.get(node_id)
        if inst is None:
            continue
        lite = [p for p in inst.kernel.ports.values()
                if p.ptype == BusType.AXILITE]
        for p in inst.kernel.ports.values():
            src = _SHELL_SOURCES.get(p.ptype)
            if src is None or p.mode == "master":
                continue
            src_id, kind, src_port, edge_kind = src
            src_node = shell.node(src_id, kind=kind, ports=[])
            if kind == "clock":
                src_node["clock_hz"] = int(clock_hz)
            shell.port(src_node, src_port, _bus_name(p.ptype),
                       p.width if kind == "control" else 1, "out")
            edge = {"kind": edge_kind, "src": src_id, "src_port": src_port,
                    "dst": node_id, "dst_port": p.name}
            if kind == "control":
                addr = (base_addrs or {}).get(node_id)
                edge["base_addr"] = (hex(addr) if addr is not None
                                     and len(lite) == 1 else None)
            shell.edges.append(edge)
    order = {"clock": 0, "reset": 1, "control": 2}
    shell_nodes = sorted(shell.nodes.values(), key=lambda n: order[n["kind"]])
    g.edges.extend(shell.edges)

    nodes = shell_nodes + list(g.nodes.values()) + \
        sorted(memory_nodes.values(), key=_mem_key)

    return {
        "format": FORMAT_NAME,
        "version": FORMAT_VERSION,
        "shell": cfg.shell,
        "clock_hz": int(clock_hz),
        "nodes": nodes,
        "edges": g.edges,
    }


def render_dataflow_json(graph: dict) -> str:
    return json.dumps(graph, indent=2) + "\n"


# -----------------------------
# Graphviz DOT
# -----------------------------

_DOT_RECORD_SPECIAL = re.compile(r'([{}|<>"\\])')


def _dot_id(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def _record_text(s: str) -> str:
    return _DOT_RECORD_SPECIAL.sub(r"\\\1", s)


def _width_label(width: Optional[int]) -> str:
    return f"{width} b" if width is not None else ""


def render_dataflow_dot(graph: dict) -> str:
    """
    Render the graph for Graphviz, left to right. Kernels, network ports and
    host endpoints are records with their connected inputs on the left and
    outputs on the right; memories are cylinders. Stream edges are solid,
    memory edges dashed; edge labels give the data width when it is known.
    The clock, reset and control fan-out is left to the block view.
    """
    nodes = {n["id"]: n for n in graph["nodes"]
             if n["kind"] not in _SHELL_KINDS}
    graph = {**graph, "edges": [e for e in graph["edges"]
                                if e["kind"] in ("stream", "memory")]}

    # Which ports each record shows, on which side, and their field ids.
    sides: Dict[str, Tuple[List[str], List[str]]] = {
        n: ([], []) for n in nodes}
    for e in graph["edges"]:
        outs = sides[e["src"]][1]
        if e["src_port"] not in outs:
            outs.append(e["src_port"])
        if e["kind"] == "stream":
            ins = sides[e["dst"]][0]
            if e["dst_port"] not in ins:
                ins.append(e["dst_port"])

    def field(node_id: str, port: str, side: int) -> str:
        return f"{'io'[side]}{sides[node_id][side].index(port)}"

    lines = [
        "digraph dataflow {",
        "  rankdir=LR;",
        '  node [fontname="Helvetica", fontsize=10];',
        '  edge [fontname="Helvetica", fontsize=9];',
    ]
    for node_id, n in nodes.items():
        kind = n["kind"]
        if kind == "memory" or (kind == "host" and "domain" in n):
            shape = "cylinder" if kind == "memory" else "house"
            lines.append(f"  {_dot_id(node_id)} [shape={shape}, "
                         f"label={_dot_id(node_id)}];")
            continue
        title = _record_text(node_id)
        if kind == "kernel":
            extra = [n["kernel"]]
            if n.get("slr") is not None:
                extra.append(f"SLR{n['slr']}")
            if n.get("clock_hz") is not None:
                extra.append(f"{n['clock_hz'] / 1e6:g} MHz")
            title += "\\n" + _record_text(", ".join(extra))
        elif kind == "network" and not n.get("enabled", True):
            title += "\\n" + _record_text("(not enabled)")
        elif kind == "unknown":
            title += "\\n" + _record_text("(unknown)")
        groups = []
        ins, outs = sides[node_id]
        if ins:
            groups.append("{" + "|".join(
                f"<i{i}> {_record_text(p)}" for i, p in enumerate(ins)) + "}")
        groups.append(title)
        if outs:
            groups.append("{" + "|".join(
                f"<o{i}> {_record_text(p)}" for i, p in enumerate(outs)) + "}")
        style = {"network": ", style=rounded", "host": ", style=bold",
                 "unknown": ", style=dashed"}.get(kind, "")
        lines.append(f"  {_dot_id(node_id)} [shape=record{style}, "
                     f"label=\"{{{'|'.join(groups)}}}\"];")

    for e in graph["edges"]:
        src = f"{_dot_id(e['src'])}:{field(e['src'], e['src_port'], 1)}:e"
        attrs = []
        label = _width_label(e.get("width"))
        if e["kind"] == "stream":
            dst = f"{_dot_id(e['dst'])}:{field(e['dst'], e['dst_port'], 0)}:w"
        else:
            dst = _dot_id(e["dst"])
            attrs.append("style=dashed")
        if label:
            attrs.append(f"label={_dot_id(label)}")
        suffix = f" [{', '.join(attrs)}]" if attrs else ""
        lines.append(f"  {src} -> {dst}{suffix};")
    lines.append("}")
    return "\n".join(lines) + "\n"


# -----------------------------
# Block view (HTML, laid out by ELK)
# -----------------------------

# elkjs (Eclipse Layout Kernel) is loaded by the browser from a CDN when the
# page is opened; nothing of it is shipped with slashkit. The hash pins the
# exact file (subresource integrity).
ELKJS_URL = "https://cdn.jsdelivr.net/npm/elkjs@0.12.2/lib/elk.bundled.js"
ELKJS_SRI = ("sha384-G7RH8ez7kpffN3O+tRxwnt/61VCdW5K2Ul6vdYDqeTaTn4qE2hfnIQhqVg"
             "jN6eXJ")

# Block geometry, in SVG pixels for an 11 px sans-serif font.
_CHAR_W = 6.8
_TITLE_CHAR_W = 7.6
_ROW_H = 18
_HEAD_H = 38
_PAD = 10
_MIN_W = 120

# Port order on a block side, as in a Vivado block design: interfaces first,
# then clocks, resets and interrupts.
_PORT_RANK = {"axilite": 0, "axis": 1, "axi4full": 2, "clock": 3, "reset": 4,
              "interrupt": 5}

_MEMORY_PORT = "S_AXI"


def _block_labels(node: dict, clock_hz: int) -> Tuple[str, str]:
    kind = node["kind"]
    if kind == "kernel":
        extra = [node["kernel"]]
        if node.get("slr") is not None:
            extra.append(f"SLR{node['slr']}")
        if node.get("clock_hz") is not None:
            extra.append(f"{node['clock_hz'] / 1e6:g} MHz")
        return node["id"], ", ".join(extra)
    if kind == "clock":
        return "User clock", f"{node.get('clock_hz', clock_hz) / 1e6:g} MHz"
    if kind == "reset":
        return "User reset", "active low"
    if kind == "control":
        return "Host control", "AXI-Lite"
    if kind == "network":
        sub = "network" if node.get("enabled", True) else "not enabled"
        return node["id"], sub
    if kind == "memory":
        return node["id"], "memory"
    if kind == "host":
        return node["id"], "host memory" if "domain" in node else "host (QDMA)"
    return node["id"], "unknown instance"


def _edge_tooltip(e: dict) -> str:
    dst = f"{e['dst']}.{e['dst_port']}" if "dst_port" in e else e["dst"]
    text = f"{e['src']}.{e['src_port']} -> {dst}"
    if e.get("width") is not None:
        text += f", {e['width']} bits"
    if e.get("dst_width") is not None:
        text += f" into {e['dst_width']} bits"
    if e.get("mapping"):
        text += f" ({e['mapping']} mapping)"
    if e.get("base_addr"):
        text += f", base address {e['base_addr']}"
    return text


def build_block_view(graph: dict) -> dict:
    """
    Turn the graph into an ELK graph with fixed port positions, plus what the
    page needs to draw it. Each node is a block with its title on top, its
    input ports on the left and its output ports on the right; ELK places
    the blocks in columns and routes the wires orthogonally.
    """
    edges = graph["edges"]
    sources = {(e["src"], e["src_port"]) for e in edges}
    memory_like = {n["id"] for n in graph["nodes"]
                   if n["kind"] == "memory"
                   or (n["kind"] == "host" and "domain" in n)}

    children: List[dict] = []
    view_nodes: Dict[str, dict] = {}
    for n in graph["nodes"]:
        ports = list(n.get("ports", []))
        if n["id"] in memory_like:
            ports = [{"name": _MEMORY_PORT, "bus": "axi4full", "width": None,
                      "direction": "in"}]
        left: List[dict] = []
        right: List[dict] = []
        for p in ports:
            direction = p.get("direction")
            if direction is None:
                direction = "out" if (n["id"], p["name"]) in sources else "in"
            (right if direction == "out" else left).append(p)
        for side in (left, right):
            side.sort(key=lambda p: _PORT_RANK.get(p["bus"], 9))

        title, sub = _block_labels(n, graph["clock_hz"])
        lw = max((len(p["name"]) for p in left), default=0) * _CHAR_W
        rw = max((len(p["name"]) for p in right), default=0) * _CHAR_W
        width = max(_MIN_W, len(title) * _TITLE_CHAR_W + 2 * _PAD,
                    len(sub) * _CHAR_W + 2 * _PAD, lw + rw + 4 * _PAD)
        rows = max(len(left), len(right), 1)
        height = _HEAD_H + rows * _ROW_H + _PAD // 2

        elk_ports = []
        view_ports = []
        for side, x, elk_side in ((left, 0, "WEST"), (right, width, "EAST")):
            for i, p in enumerate(side):
                pid = f"{n['id']}/{p['name']}"
                y = _HEAD_H + i * _ROW_H + _ROW_H // 2
                elk_ports.append({"id": pid, "x": x, "y": y, "width": 0,
                                  "height": 0,
                                  "layoutOptions": {"elk.port.side": elk_side}})
                view_ports.append({"id": pid, "name": p["name"],
                                   "side": "left" if x == 0 else "right",
                                   "y": y, "bus": p["bus"],
                                   "width": p.get("width")})
        children.append({"id": n["id"], "width": width, "height": height,
                         "ports": elk_ports,
                         "layoutOptions": {"elk.portConstraints": "FIXED_POS"}})
        view_nodes[n["id"]] = {"kind": n["kind"], "title": title, "sub": sub,
                               "ports": view_ports}

    elk_edges: List[dict] = []
    view_edges: Dict[str, dict] = {}
    for i, e in enumerate(edges):
        dst_port = _MEMORY_PORT if e["dst"] in memory_like else e["dst_port"]
        eid = f"e{i}"
        elk_edges.append({"id": eid,
                          "sources": [f"{e['src']}/{e['src_port']}"],
                          "targets": [f"{e['dst']}/{dst_port}"]})
        view_edges[eid] = {"kind": e["kind"], "tooltip": _edge_tooltip(e)}

    elk = {
        "id": "root",
        "layoutOptions": {
            "elk.algorithm": "layered",
            "elk.direction": "RIGHT",
            "elk.edgeRouting": "ORTHOGONAL",
            "elk.layered.nodePlacement.strategy": "NETWORK_SIMPLEX",
            "elk.layered.considerModelOrder.strategy": "NODES_AND_EDGES",
            "elk.layered.spacing.nodeNodeBetweenLayers": "80",
            "elk.layered.spacing.edgeNodeBetweenLayers": "20",
            "elk.spacing.nodeNode": "40",
            "elk.spacing.edgeEdge": "10",
            "elk.padding": "[top=20,left=20,bottom=20,right=20]",
        },
        "children": children,
        "edges": elk_edges,
    }
    return {"elk": elk, "view": {"nodes": view_nodes, "edges": view_edges}}


def _script_json(obj) -> str:
    """JSON that is safe inside a <script> element."""
    return json.dumps(obj).replace("</", "<\\/")


def render_dataflow_html(graph: dict) -> str:
    """A self-contained page that draws the block view of the graph."""
    env = Environment(loader=PackageLoader("slashkit.resources"),
                      undefined=StrictUndefined, autoescape=False)
    view = build_block_view(graph)
    n_kernels = sum(1 for n in graph["nodes"] if n["kind"] == "kernel")
    return env.get_template("dataflow.html").render(
        title=f"Dataflow graph: {n_kernels} kernels, {graph['shell']} shell",
        elkjs_url=ELKJS_URL,
        elkjs_sri=ELKJS_SRI,
        graph_json=_script_json(graph),
        view_json=_script_json(view),
    )


def read_base_addrs(system_map: Path) -> Dict[str, int]:
    """Kernel AXI-Lite base addresses from a rendered system_map.xml."""
    root = ET.parse(system_map).getroot()
    addrs: Dict[str, int] = {}
    for k in root.findall("Kernel"):
        name = (k.findtext("Name") or "").strip()
        base = (k.findtext("BaseAddress") or "").strip()
        if name and base:
            addrs[name] = int(base, 0)
    return addrs


def write_dataflow_graph(
    cfg: ConnectivityConfig,
    instances: Optional[List[KernelInstance]],
    out_dir: Path,
    *,
    clock_hz: Optional[int] = None,
    system_map: Optional[Path] = None,
) -> Tuple[Path, Path, Path]:
    """
    Write dataflow.json, dataflow.dot and dataflow.html into out_dir. Kernel
    base addresses are taken from system_map, when it is given and exists.
    """
    base_addrs = None
    if system_map is not None and Path(system_map).is_file():
        base_addrs = read_base_addrs(Path(system_map))
    graph = build_dataflow_graph(cfg, instances, clock_hz=clock_hz,
                                 base_addrs=base_addrs)
    out_dir = Path(out_dir)
    paths = (out_dir / "dataflow.json", out_dir / "dataflow.dot",
             out_dir / "dataflow.html")
    for path, render in zip(paths, (render_dataflow_json, render_dataflow_dot,
                                    render_dataflow_html)):
        path.write_text(render(graph), encoding="utf-8")
    logger.info("Wrote the dataflow graph to %s (.json, .dot, .html)",
                out_dir / "dataflow")
    return paths


def export_dataflow_graph(
    config_file: Path,
    out: Path,
    *,
    kernel_files: Optional[List[Path]] = None,
    fmt: Optional[str] = None,
    clock_hz: Optional[int] = None,
) -> Path:
    """
    The 'slashkit graph' command: read config.cfg (and, if given, the
    kernels' component.xml files) and write the graph to out, as JSON, DOT
    or HTML (the block view) by fmt or by out's suffix. Creates no build
    directory and runs no tools.
    """
    out = Path(out)
    fmt = (fmt or out.suffix.lstrip(".")).lower()
    renderers = {"json": render_dataflow_json, "dot": render_dataflow_dot,
                 "html": render_dataflow_html}
    if fmt not in renderers:
        raise ValueError(
            f"Cannot tell the graph format from '{out}': name it .json, .dot "
            "or .html, or pass --format.")
    config_file = Path(config_file).expanduser().resolve()
    if not config_file.is_file():
        raise FileNotFoundError(config_file)
    cfg = parse_connectivity_file(config_file)

    instances = None
    if kernel_files:
        kernels = []
        for k in kernel_files:
            k = Path(k).expanduser().resolve()
            if not k.is_file():
                raise FileNotFoundError(k)
            kernels.append(parse_component_xml(k))
        mem_slr = installed_mem_slr(cfg.shell) if cfg.floorplan else None
        instances = apply_config_to_instances(cfg, kernels, mem_slr=mem_slr)

    graph = build_dataflow_graph(cfg, instances, clock_hz=clock_hz)
    out.write_text(renderers[fmt](graph), encoding="utf-8")
    return out
