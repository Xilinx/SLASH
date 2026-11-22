/**
 * The MIT License (MIT)
 * Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy of this software
 * and associated documentation files (the "Software"), to deal in the Software without restriction,
 * including without limitation the rights to use, copy, modify, merge, publish, distribute,
 * sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all copies or
 * substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
 * NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
 * NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
 * DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
 */

`timescale 1ps/1ps
module tb_bnd;
  logic clk = 0, rst = 1;
  always #1111 clk = ~clk;
  int unsigned seed;
  int N, PV, PR; // beats, valid %, ready %
  initial begin
    if (!$value$plusargs("SEED=%d", seed)) seed = 1;
    if (!$value$plusargs("N=%d", N)) N = 20000;
    if (!$value$plusargs("PV=%d", PV)) PV = 70;
    if (!$value$plusargs("PR=%d", PR)) PR = 70;

  end

  localparam int W = 37;
  logic fs_v, fs_r, fm_v, fm_r, rs_v, rs_r, rm_v, rm_r;
  logic [W-1:0] fs_d, fm_d, rs_d, rm_d;
  hbm_strip_bnd_fwd #(.W(W)) uf (.clk, .rst, .s_valid(fs_v), .s_ready(fs_r), .s_data(fs_d),
                                 .m_valid(fm_v), .m_ready(fm_r), .m_data(fm_d));
  hbm_strip_bnd_rev #(.W(W)) ur (.clk, .rst, .s_valid(rs_v), .s_ready(rs_r), .s_data(rs_d),
                                 .m_valid(rm_v), .m_ready(rm_r), .m_data(rm_d));

  // AXI checks on the outputs: once valid, hold valid and data until ready
  logic fm_v_q, fm_r_q, rm_v_q, rm_r_q; logic [W-1:0] fm_d_q, rm_d_q;
  int errs = 0;
  always @(posedge clk) begin
    fm_v_q <= fm_v; fm_r_q <= fm_r; fm_d_q <= fm_d; rm_v_q <= rm_v; rm_r_q <= rm_r; rm_d_q <= rm_d;
    if (!rst && fm_v_q && !fm_r_q && (!fm_v || fm_d !== fm_d_q)) begin errs++; $display("ERR fwd valid/data dropped"); end
    if (!rst && rm_v_q && !rm_r_q && (!rm_v || rm_d !== rm_d_q)) begin errs++; $display("ERR rev valid/data dropped"); end
  end

  // sources: AXI-compliant (hold until accepted), sinks: random ready
  int fs_n = 0, fm_n = 0, rs_n = 0, rm_n = 0, cyc = 0;
  int fs_hold = 0, rs_hold = 0;
  always @(posedge clk) begin
    if (rst) begin fs_v <= 0; rs_v <= 0; fm_r <= 0; rm_r <= 0; end
    else begin
      cyc++;
      if (fs_v && fs_r) begin fs_n++; fs_v <= 0; end
      if (rs_v && rs_r) begin rs_n++; rs_v <= 0; end
      if ((!fs_v || fs_r) && fs_n < N && $urandom_range(99) < PV) begin
        fs_v <= 1; fs_d <= W'(fs_n) ^ W'(32'hA5A5_5A5A);
      end
      if ((!rs_v || rs_r) && rs_n < N && $urandom_range(99) < PV) begin
        rs_v <= 1; rs_d <= W'(rs_n) ^ W'(32'h3C3C_C3C3);
      end
      fm_r <= $urandom_range(99) < PR;
      rm_r <= $urandom_range(99) < PR;
      if (fm_v && fm_r) begin
        if (fm_d !== (W'(fm_n) ^ W'(32'hA5A5_5A5A))) begin errs++; if (errs < 5) $display("ERR fwd beat %0d data %h", fm_n, fm_d); end
        fm_n++;
      end
      if (rm_v && rm_r) begin
        if (rm_d !== (W'(rm_n) ^ W'(32'h3C3C_C3C3))) begin errs++; if (errs < 5) $display("ERR rev beat %0d data %h", rm_n, rm_d); end
        rm_n++;
      end
    end
  end

  initial begin
    repeat (5) @(posedge clk); rst <= 0;
    wait (fm_n == N && rm_n == N);
    repeat (10) @(posedge clk);
    if (fs_n != N || rs_n != N) begin errs++; $display("ERR counts"); end
    $display("bw: fwd %0d beats rev %0d beats in %0d cycles (%.3f per cycle)", fm_n, rm_n, cyc, real'(N) / cyc);
    $display("RESULT %s errs=%0d", errs ? "FAIL" : "PASS", errs);
    $finish;
  end
  initial begin #(64'd2222 * 64'd10_000_000); $display("RESULT FAIL timeout fm=%0d rm=%0d", fm_n, rm_n); $finish; end
endmodule
