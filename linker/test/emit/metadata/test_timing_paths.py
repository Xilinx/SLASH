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
import logging

from slashkit.emit.metadata import timing_paths as tp

PATHS = """\
user_clk -0.120 top_i/slash/perf_3/inst/a_reg/C top_i/slash/perf_3/inst/b_reg/D
user_clk -0.300 top_i/slash/perf_3/inst/c_reg/C top_i/slash/perf_3/inst/d_reg/D
user_clk -0.050 top_i/slash/axil_rs_perf_3_s_axi_control/inst/q_reg/C top_i/slash/perf_3/inst/ctl_reg/D
user_clk -0.200 top_i/slash/rst_repl_kernels/U0/q_reg/C top_i/slash/rst_leaf_perf_3/U0/q_reg/D
clkout1_primitive_5 -0.010 top_i/slash/hbm_sc_00_bnd/inst/x_reg/C top_i/static_region/hbm_strip/inst/y_reg/D
"""


def test_owner_tells_kernels_linker_and_static_apart():
    k = ["perf_3", "perf_30"]
    assert tp.owner("top_i/slash/perf_3/inst/a_reg/C", k) == "kernel perf_3"
    assert tp.owner("top_i/slash/perf_31/inst/a_reg/C", k) == "linker"
    assert tp.owner("top_i/slash/axil_rs_perf_3_s_axi_control/x/C", k) == "linker"
    assert tp.owner("top_i/static_region/hbm_strip/y/D", k) == "static"


def test_paths_are_grouped_per_clock_and_owner_pair(tmp_path):
    f = tmp_path / "failing.txt"
    f.write_text(PATHS)
    c = tp.classify(f, ["perf_3"])
    assert c["user_clk"][("kernel perf_3", "kernel perf_3")] == (2, -0.3)
    assert c["user_clk"][("linker", "kernel perf_3")] == (1, -0.05)
    assert c["user_clk"][("linker", "linker")] == (1, -0.2)
    assert c["clkout1_primitive_5"][("linker", "static")] == (1, -0.01)


def test_summary_is_worst_first_per_clock(tmp_path):
    f = tmp_path / "failing.txt"
    f.write_text(PATHS)
    lines = tp.summary(tp.classify(f, ["perf_3"]))
    user = [l for l in lines if l.startswith("user_clk")]
    assert user[0] == "user_clk: 2 failing path(s) in kernel perf_3, worst -0.300 ns"
    assert user[1] == "user_clk: 1 failing path(s) in linker, worst -0.200 ns"
    assert "user_clk: 1 failing path(s) in linker -> kernel perf_3, worst -0.050 ns" in user


def test_report_logs_and_explains_linker_paths(tmp_path, caplog):
    f = tmp_path / "failing.txt"
    f.write_text(PATHS)
    with caplog.at_level(logging.WARNING):
        lines = tp.report_failing_paths(f, ["perf_3"])
    assert len(lines) == 4
    assert "not in a kernel" in caplog.text


def test_no_file_no_report(tmp_path):
    assert tp.report_failing_paths(tmp_path / "none.txt", ["perf_3"]) == []


def test_met_timing_logs_nothing(tmp_path, caplog):
    f = tmp_path / "failing.txt"
    f.write_text("")
    with caplog.at_level(logging.WARNING):
        assert tp.report_failing_paths(f, ["perf_3"]) == []
    assert caplog.text == ""
