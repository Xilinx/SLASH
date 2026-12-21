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

"""Tests for emit.metadata.dataflow: the dataflow graph export."""

import argparse
import json
import logging
import re
import shutil
import subprocess
import textwrap
from pathlib import Path
from unittest import mock

import pytest

from slashkit import __main__ as slashkit_main
from slashkit.core import command_config
from slashkit.core.command_config import LinkerConfiguration
from slashkit.core.port import BusType, Port
from slashkit.emit.metadata import dataflow as df
from slashkit.emit.metadata.system_map_ctx import build_system_map_context
from slashkit.parser.component_parser import parse_component_xml
from slashkit.parser.config_parser import (
    apply_config_to_instances,
    parse_connectivity_file,
)

_TEST_DIR = Path(__file__).resolve().parents[2]
_REPO = _TEST_DIR.parents[1]
_FIXTURES = _TEST_DIR / "fixtures"
_CHAIN_CFG = _REPO / "examples" / "02_chain" / "config.cfg"
_DCMAC_CFG = _REPO / "examples" / "06_dcmac" / "config.cfg"
_EXAMPLE_CFGS = sorted(
    p for p in (_REPO / "examples").rglob("config*.cfg")
    if p.parent.name not in ("hls", "hls_a", "hls_b"))


def _component(name: str) -> Path:
    return _FIXTURES / name / "hls" / "impl" / "ip" / "component.xml"


def _kernels():
    return [parse_component_xml(_component(k))
            for k in ("dma_in", "passthrough", "dma_out")]


def _write_cfg(tmp_path: Path, body: str) -> Path:
    cfg = tmp_path / "config.cfg"
    cfg.write_text(textwrap.dedent(body))
    return cfg


def _nodes(graph):
    return {n["id"]: n for n in graph["nodes"]}


def _edges(graph, kind):
    return [e for e in graph["edges"] if e["kind"] == kind]


_DOT_NODE = re.compile(r'^  "([^"]+)" \[shape=(\w+).*label=(".*")\];$')
_DOT_EDGE = re.compile(r'^  (".*?"(?::\w+:[ew])?) -> (".*?"(?::\w+:[ew])?)')


def _check_dot(text: str) -> None:
    """Every edge end names a declared node and, for records, a field of it.
    Graphviz itself only warns about unknown fields, so check them here; when
    Graphviz is installed, also check that it renders the text cleanly."""
    lines = text.splitlines()
    assert lines[0] == "digraph dataflow {" and lines[-1] == "}"
    fields = {}
    for line in lines:
        m = _DOT_NODE.match(line)
        if m:
            fields[m.group(1)] = set(re.findall(r"<(\w+)>", m.group(3)))
    n_edges = 0
    for line in lines:
        m = _DOT_EDGE.match(line)
        if not m:
            continue
        n_edges += 1
        for end in m.groups():
            node, _, rest = end[1:].partition('"')
            assert node in fields, end
            if rest:
                assert rest.split(":")[1] in fields[node], end
    assert n_edges == text.count(" -> ")
    dot = shutil.which("dot")
    if dot is not None:
        r = subprocess.run([dot, "-Tsvg", "-o", "/dev/null"], input=text,
                           text=True, check=True, capture_output=True)
        assert r.stderr == ""


def test_chain_with_kernels_has_streams_widths_and_memories():
    cfg = parse_connectivity_file(_CHAIN_CFG)
    graph = df.build_dataflow_graph(
        cfg, apply_config_to_instances(cfg, _kernels()))

    assert graph["format"] == "slash-dataflow"
    assert graph["version"] == 1
    assert graph["shell"] == "compute"
    nodes = _nodes(graph)
    assert [n["id"] for n in graph["nodes"] if n["kind"] == "kernel"] == [
        "dma_in_0", "passthrough_0", "dma_out_0"]
    assert nodes["passthrough_0"]["kernel"] == "passthrough"
    ports = {p["name"]: p for p in nodes["dma_in_0"]["ports"]}
    assert ports["axis_out"] == {"name": "axis_out", "bus": "axis",
                                 "width": 64, "direction": "out"}
    assert ports["m_axi_gmem0"]["bus"] == "axi4full"
    assert {n: (p["bus"], p["direction"]) for n, p in ports.items()} == {
        "s_axi_control": ("axilite", "in"), "ap_clk": ("clock", "in"),
        "ap_rst_n": ("reset", "in"), "interrupt": ("interrupt", "out"),
        "axis_out": ("axis", "out"), "m_axi_gmem0": ("axi4full", "out")}

    assert _edges(graph, "stream") == [
        {"kind": "stream", "src": "dma_in_0", "src_port": "axis_out",
         "dst": "passthrough_0", "dst_port": "axis_in", "width": 64},
        {"kind": "stream", "src": "passthrough_0", "src_port": "axis_out",
         "dst": "dma_out_0", "dst_port": "axis_in", "width": 64},
    ]
    mem = {(e["src"], e["src_port"]): e for e in _edges(graph, "memory")}
    assert set(mem) == {("dma_in_0", "m_axi_gmem0"),
                        ("dma_out_0", "m_axi_gmem0")}
    assert all(e["mapping"] == "default" and e["width"] == 64
               for e in mem.values())
    for e in mem.values():
        assert nodes[e["dst"]]["kind"] == "memory"


def test_memory_targets_match_system_map():
    """Bare MEM ports get the same index system_map.xml records."""
    cfg = parse_connectivity_file(_CHAIN_CFG)
    instances = apply_config_to_instances(cfg, _kernels())
    graph = df.build_dataflow_graph(cfg, instances)
    by_name = {i.name: i for i in instances}
    axilite = [{"inst": n, "busif": "s_axi_control", "offset": 0x10000 * i,
                "range": 0x10000}
               for i, n in enumerate(("dma_in_0", "dma_out_0"))]
    smap = build_system_map_context(by_name, axilite, clock_hz=200_000_000)
    expected = {(k["name"], c["port"]): c["target"]
                for k in smap["kernels"] for c in k["connections"]}
    got = {(e["src"], e["src_port"]): e["dst"]
           for e in _edges(graph, "memory")}
    assert got == expected


def test_explicit_targets_clock_and_slr(tmp_path):
    cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
        [connectivity]
        nk=dma_in:4
        sp=dma_in_0.m_axi_gmem0:HBM2
        sp=dma_in_1.M_AXI_GMEM0:HOST
        sp=dma_in_2.m_axi_gmem0:MEM5
        [clock]
        krnl=dma_in_0
        freqhz=300000000
        [floorplan]
        slr=dma_in_1:SLR1
        """))
    instances = apply_config_to_instances(
        cfg, [parse_component_xml(_component("dma_in"))])
    graph = df.build_dataflow_graph(cfg, instances)
    nodes = _nodes(graph)

    assert nodes["dma_in_0"]["clock_hz"] == 300_000_000
    assert nodes["dma_in_1"]["clock_hz"] is None
    assert nodes["dma_in_1"]["slr"] == 1
    assert graph["clock_hz"] == 300_000_000
    mem = {e["src"]: (e["dst"], e["mapping"])
           for e in _edges(graph, "memory")}
    assert mem == {
        "dma_in_0": ("HBM2", "explicit"),
        "dma_in_1": ("HOST", "explicit"),
        "dma_in_2": ("MEM5", "explicit"),
        "dma_in_3": ("MEM0", "default"),
    }
    assert nodes["HBM2"] == {"id": "HBM2", "kind": "memory",
                             "domain": "HBM", "index": 2}
    assert nodes["HOST"]["kind"] == "host"
    # Shell blocks come first, memory nodes last, sorted by domain and index.
    assert [n["id"] for n in graph["nodes"]] == [
        "user_clk", "user_rst", "host_ctrl", "dma_in_0", "dma_in_1",
        "dma_in_2", "dma_in_3", "HBM2", "HOST", "MEM0", "MEM5"]
    dot = df.render_dataflow_dot(graph)
    assert "300 MHz" in dot and "SLR1" in dot
    _check_dot(dot)


def test_clock_override_wins(tmp_path):
    cfg = parse_connectivity_file(_CHAIN_CFG)
    graph = df.build_dataflow_graph(cfg, clock_hz=250_000_000)
    assert graph["clock_hz"] == 250_000_000


def test_config_only_graph_has_no_widths_or_default_memories():
    cfg = parse_connectivity_file(_CHAIN_CFG)
    graph = df.build_dataflow_graph(cfg)

    assert graph["clock_hz"] == 200_000_000
    assert [e["width"] for e in _edges(graph, "stream")] == [None, None]
    assert _edges(graph, "memory") == []
    ports = _nodes(graph)["passthrough_0"]["ports"]
    assert ports == [
        {"name": "axis_in", "bus": "axis", "width": None, "direction": "in"},
        {"name": "axis_out", "bus": "axis", "width": None,
         "direction": "out"}]
    # Clock, reset and control come from the kernels' ports only.
    assert not [n for n in graph["nodes"]
                if n["kind"] in ("clock", "reset", "control")]


def test_config_only_bare_mem_stays_unresolved(tmp_path):
    cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
        [connectivity]
        nk=dma_in:1
        sp=dma_in_0.m_axi_gmem0:MEM
        """))
    graph = df.build_dataflow_graph(cfg)
    assert _nodes(graph)["MEM"] == {"id": "MEM", "kind": "memory",
                                    "domain": "MEM", "index": None}


def test_network_endpoints():
    cfg = parse_connectivity_file(_DCMAC_CFG)
    graph = df.build_dataflow_graph(cfg)
    nodes = _nodes(graph)

    assert graph["shell"] == "service"
    for eth in ("eth_0", "eth_2"):
        assert nodes[eth]["kind"] == "network"
        assert nodes[eth]["enabled"] is True
        assert [p["name"] for p in nodes[eth]["ports"]] == ["tx0", "rx0"]
    streams = [(e["src"], e["src_port"], e["dst"], e["dst_port"])
               for e in _edges(graph, "stream")]
    assert streams == [
        ("traffic_producer_0", "axis_out", "eth_0", "tx0"),
        ("traffic_producer_1", "axis_out", "eth_2", "tx0"),
        ("eth_0", "rx0", "traffic_consumer_0", "axis_in"),
        ("eth_2", "rx0", "traffic_consumer_1", "axis_in"),
    ]
    dot = df.render_dataflow_dot(graph)
    assert '"traffic_producer_0":o0:e -> "eth_0":i0:w;' in dot
    assert '"eth_0":o0:e -> "traffic_consumer_0":i0:w;' in dot
    _check_dot(dot)


def test_enabled_network_port_without_streams_is_a_node(tmp_path):
    cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
        [network]
        eth_0=1
        [connectivity]
        shell=service
        nk=dma_in:1
        """))
    graph = df.build_dataflow_graph(cfg)
    assert _nodes(graph)["eth_0"] == {"id": "eth_0", "kind": "network",
                                      "enabled": True, "ports": []}
    _check_dot(df.render_dataflow_dot(graph))


def test_qdma_endpoint_is_a_host_node(tmp_path):
    cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
        [connectivity]
        nk=passthrough:1
        stream_connect=cips_0.qdma_0:passthrough_0.axis_in
        stream_connect=passthrough_0.axis_out:cips_0.qdma_1
        """))
    graph = df.build_dataflow_graph(cfg)
    host = _nodes(graph)["cips_0"]
    assert host["kind"] == "host"
    assert [p["name"] for p in host["ports"]] == ["qdma_0", "qdma_1"]
    _check_dot(df.render_dataflow_dot(graph))


def test_problems_are_warnings_not_errors(tmp_path, caplog):
    cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
        [connectivity]
        nk=passthrough:1
        stream_connect=passthrough_0.axis_out:eth_1.tx0
        stream_connect=ghost_0.out:passthrough_0.axis_in
        stream_connect=passthrough_0.nope:passthrough_0.AXIS_IN
        """))
    instances = apply_config_to_instances(
        cfg, [parse_component_xml(_component("passthrough"))])
    with caplog.at_level(logging.WARNING, logger=df.__name__):
        graph = df.build_dataflow_graph(cfg, instances)
    nodes = _nodes(graph)

    assert nodes["eth_1"]["enabled"] is False
    assert nodes["ghost_0"]["kind"] == "unknown"
    text = caplog.text
    assert "eth_1 is not enabled" in text
    assert "unknown instance 'ghost_0'" in text
    assert "has no such port" in text
    # Port names resolve case-insensitively, as in the link flows.
    assert _edges(graph, "stream")[2]["dst_port"] == "axis_in"
    dot = df.render_dataflow_dot(graph)
    assert "(not enabled)" in dot and "(unknown)" in dot
    _check_dot(dot)


def test_width_mismatch_is_recorded(tmp_path, caplog):
    cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
        [connectivity]
        nk=dma_in:1
        nk=passthrough:1
        stream_connect=dma_in_0.axis_out:passthrough_0.axis_in
        """))
    ks = [parse_component_xml(_component(k))
          for k in ("dma_in", "passthrough")]
    instances = apply_config_to_instances(cfg, ks)
    passthrough = next(i for i in instances if i.name == "passthrough_0")
    narrow = {"axis_in": Port("axis_in", BusType.AXIS, 32)}
    with mock.patch.dict(passthrough.kernel.ports, narrow):
        with caplog.at_level(logging.WARNING, logger=df.__name__):
            graph = df.build_dataflow_graph(cfg, instances)
    edge = _edges(graph, "stream")[0]
    assert edge["width"] == 64 and edge["dst_width"] == 32
    assert "64-bit port to a 32-bit port" in caplog.text


def test_record_text_is_escaped():
    assert df._record_text('a{b}|<c>"d\\') == 'a\\{b\\}\\|\\<c\\>\\"d\\\\'
    assert df._dot_id('x"y') == '"x\\"y"'


@pytest.mark.parametrize("cfg_path", _EXAMPLE_CFGS,
                         ids=lambda p: str(p.relative_to(_REPO / "examples")))
def test_every_example_config_exports(cfg_path):
    graph = df.build_dataflow_graph(parse_connectivity_file(cfg_path))
    assert json.loads(df.render_dataflow_json(graph)) == graph
    _check_dot(df.render_dataflow_dot(graph))


def test_export_command_picks_format_and_makes_no_build_dir(tmp_path):
    kernels = [_component(k) for k in ("dma_in", "passthrough", "dma_out")]
    out = df.export_dataflow_graph(_CHAIN_CFG, tmp_path / "g.json",
                                   kernel_files=kernels)
    graph = json.loads(out.read_text())
    assert _edges(graph, "stream")[0]["width"] == 64
    df.export_dataflow_graph(_CHAIN_CFG, tmp_path / "g.dot")
    df.export_dataflow_graph(_CHAIN_CFG, tmp_path / "g.html")
    df.export_dataflow_graph(_CHAIN_CFG, tmp_path / "g.txt", fmt="dot")
    assert (tmp_path / "g.txt").read_text().startswith("digraph")
    assert (tmp_path / "g.html").read_text().startswith("<!DOCTYPE html>")
    assert sorted(p.name for p in tmp_path.iterdir()) == [
        "g.dot", "g.html", "g.json", "g.txt"]
    with pytest.raises(ValueError, match="name it .json, .dot or .html"):
        df.export_dataflow_graph(_CHAIN_CFG, tmp_path / "g.txt")
    with pytest.raises(FileNotFoundError):
        df.export_dataflow_graph(_CHAIN_CFG, tmp_path / "x.json",
                                 kernel_files=[tmp_path / "missing.xml"])


def test_graph_subcommand(tmp_path, monkeypatch, capsys):
    out = tmp_path / "g.dot"
    monkeypatch.setattr("sys.argv", [
        "slashkit", "graph", "-c", str(_DCMAC_CFG), "-o", str(out)])
    slashkit_main.main()
    assert capsys.readouterr().out.strip() == str(out.resolve())
    assert '"eth_2"' in out.read_text()


def test_link_writes_the_graph_into_the_build_dir(tmp_path):
    """The emulation Tcl and system map are generated for real; only the
    project build and packaging are stubbed."""
    vivado = tmp_path / "vivado"
    vivado.write_text("#!/bin/sh\n")
    vivado.chmod(0o755)
    args = argparse.Namespace(
        vivado=vivado, jobs=1, config=_CHAIN_CFG,
        kernels=[_component(k) for k in ("dma_in", "passthrough", "dma_out")],
        out=tmp_path / "out.vbin", platform="emu", pre_synth_tcls=[],
        clock_hz=None)
    with mock.patch.object(command_config, "_find_vitis_include",
                           return_value=tmp_path):
        config = LinkerConfiguration(args)
    with mock.patch.object(slashkit_main, "build_emu_project"), \
            mock.patch.object(slashkit_main, "package_emu_artifacts"):
        slashkit_main.link(config)

    system_map = config.build_dir / "system_map.xml"
    base_addrs = df.read_base_addrs(system_map)
    assert set(base_addrs) == {"dma_in_0", "dma_out_0"}
    graph = json.loads((config.build_dir / "dataflow.json").read_text())
    assert graph == df.build_dataflow_graph(
        config.configuration, config.kernel_instances, base_addrs=base_addrs)
    control = {e["dst"]: e["base_addr"] for e in _edges(graph, "control")}
    assert control == {k: hex(v) for k, v in base_addrs.items()}
    assert (config.build_dir / "dataflow.dot").read_text() == \
        df.render_dataflow_dot(graph)
    assert (config.build_dir / "dataflow.html").read_text() == \
        df.render_dataflow_html(graph)


def _chain_graph(**kw):
    cfg = parse_connectivity_file(_CHAIN_CFG)
    return df.build_dataflow_graph(
        cfg, apply_config_to_instances(cfg, _kernels()), **kw)


def test_shell_blocks_feed_every_kernel():
    graph = _chain_graph(base_addrs={"dma_in_0": 0x10000,
                                     "dma_out_0": 0x20000})
    nodes = _nodes(graph)
    assert nodes["user_clk"]["kind"] == "clock"
    assert nodes["user_clk"]["clock_hz"] == 200_000_000
    assert nodes["user_rst"]["kind"] == "reset"
    assert nodes["host_ctrl"]["kind"] == "control"
    pairs = {k: sorted((e["dst"], e["dst_port"]) for e in _edges(graph, k))
             for k in ("clock", "reset", "control")}
    kernels = ["dma_in_0", "dma_out_0", "passthrough_0"]
    assert pairs["clock"] == [(k, "ap_clk") for k in kernels]
    assert pairs["reset"] == [(k, "ap_rst_n") for k in kernels]
    assert pairs["control"] == [("dma_in_0", "s_axi_control"),
                                ("dma_out_0", "s_axi_control")]
    assert {e["dst"]: e["base_addr"] for e in _edges(graph, "control")} == {
        "dma_in_0": "0x10000", "dma_out_0": "0x20000"}
    # Interrupts are not wired by the linker.
    assert not [e for e in graph["edges"] if e.get("src_port") == "interrupt"]
    # The DOT view stays a dataflow view.
    dot = df.render_dataflow_dot(graph)
    assert "user_clk" not in dot and "ap_clk" not in dot
    _check_dot(dot)


def test_base_addr_is_null_without_a_system_map():
    graph = _chain_graph()
    assert {e["base_addr"] for e in _edges(graph, "control")} == {None}


def test_read_base_addrs(tmp_path):
    smap = tmp_path / "system_map.xml"
    smap.write_text(textwrap.dedent("""\
        <SystemMap>
          <Platform>Hardware</Platform>
          <Kernel><Name>a_0</Name><BaseAddress>0</BaseAddress></Kernel>
          <Kernel><Name>b_0</Name><BaseAddress>0x20000</BaseAddress></Kernel>
        </SystemMap>
        """))
    assert df.read_base_addrs(smap) == {"a_0": 0, "b_0": 0x20000}


def _port_ids(elk):
    return {p["id"]: (c["id"], p) for c in elk["children"]
            for p in c["ports"]}


@pytest.mark.parametrize("which", ["chain", "dcmac", "explicit"])
def test_block_view_is_a_consistent_elk_graph(which, tmp_path):
    if which == "chain":
        graph = _chain_graph()
    elif which == "dcmac":
        graph = df.build_dataflow_graph(parse_connectivity_file(_DCMAC_CFG))
    else:
        cfg = parse_connectivity_file(_write_cfg(tmp_path, """\
            [connectivity]
            nk=dma_in:2
            sp=dma_in_0.m_axi_gmem0:HOST
            sp=dma_in_1.m_axi_gmem0:HOST
            """))
        graph = df.build_dataflow_graph(cfg, apply_config_to_instances(
            cfg, [parse_component_xml(_component("dma_in"))]))
    view = df.build_block_view(graph)
    elk = view["elk"]
    assert [c["id"] for c in elk["children"]] == [
        n["id"] for n in graph["nodes"]]
    ports = _port_ids(elk)
    # Every wire starts and ends on a port of some block.
    assert len(elk["edges"]) == len(graph["edges"])
    for e in elk["edges"]:
        assert e["sources"][0] in ports and e["targets"][0] in ports
        assert set(view["view"]["edges"][e["id"]]) == {"kind", "tooltip"}
    for c in elk["children"]:
        assert c["width"] > 0 and c["height"] > 0
        assert c["layoutOptions"] == {"elk.portConstraints": "FIXED_POS"}
        for p in c["ports"]:
            side = p["layoutOptions"]["elk.port.side"]
            assert p["x"] == (0 if side == "WEST" else c["width"])
            assert 0 < p["y"] < c["height"]
        assert set(view["view"]["nodes"][c["id"]]) == {
            "kind", "title", "sub", "ports"}
    # Sources sit on the right of their block, sinks on the left.
    for e in elk["edges"]:
        assert ports[e["sources"][0]][1]["layoutOptions"][
            "elk.port.side"] == "EAST"
        assert ports[e["targets"][0]][1]["layoutOptions"][
            "elk.port.side"] == "WEST"


def test_block_view_port_order_follows_vivado():
    view = df.build_block_view(_chain_graph())
    ports = [p for p in view["view"]["nodes"]["dma_in_0"]["ports"]]
    assert [p["name"] for p in ports if p["side"] == "left"] == [
        "s_axi_control", "ap_clk", "ap_rst_n"]
    assert [p["name"] for p in ports if p["side"] == "right"] == [
        "axis_out", "m_axi_gmem0", "interrupt"]
    mem = view["view"]["nodes"]["MEM0"]
    assert [(p["name"], p["side"]) for p in mem["ports"]] == [
        ("S_AXI", "left")]


def test_html_page_embeds_the_graph_and_pins_elkjs():
    graph = _chain_graph()
    graph["nodes"][3]["kernel"] = "x</script><b>"
    page = df.render_dataflow_html(graph)
    assert page.startswith("<!DOCTYPE html>")
    assert f'src="{df.ELKJS_URL}" integrity="{df.ELKJS_SRI}"' in page
    data = re.search(
        r'<script type="application/json" id="graph-data">(.*?)</script>',
        page, re.S).group(1)
    assert json.loads(data) == graph
    view = re.search(
        r'<script type="application/json" id="view-data">(.*?)</script>',
        page, re.S).group(1)
    assert json.loads(view) == df.build_block_view(graph)
