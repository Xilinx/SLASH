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

// RM side of the HBM strip boundary. One instance per HBM port, on the boundary clock, between the
// user's interconnect (s_axi) and the RM's HBM_AXI port (m_axi), in place of a register slice.
//
// Every signal that crosses the boundary starts or ends on a flop of its own here, and no boundary
// input fans out to more than a handful of loads:
//   AW, AR, W (to the strip): a two-slot buffer whose output is selected by a read-pointer flop.
//     The strip's ready only moves the pointer and the counters, never a payload load enable.
//   B, R (from the strip): valid and payload are captured raw every cycle, then written into a
//     four-entry FIFO. ready is a flop that assumes a beat is in flight whenever it was high.
// Throughput is one beat per cycle on every channel.
module hbm_strip_bnd #(
  parameter int ADDR_WIDTH = 40
) (
  input  logic                  aclk,
  input  logic                  aresetn,

  input  logic [ADDR_WIDTH-1:0] s_axi_awaddr,
  input  logic [7:0]            s_axi_awlen,
  input  logic [2:0]            s_axi_awsize,
  input  logic [1:0]            s_axi_awburst,
  input  logic                  s_axi_awvalid,
  output logic                  s_axi_awready,
  input  logic [255:0]          s_axi_wdata,
  input  logic [31:0]           s_axi_wstrb,
  input  logic                  s_axi_wlast,
  input  logic                  s_axi_wvalid,
  output logic                  s_axi_wready,
  output logic [1:0]            s_axi_bresp,
  output logic                  s_axi_bvalid,
  input  logic                  s_axi_bready,
  input  logic [ADDR_WIDTH-1:0] s_axi_araddr,
  input  logic [7:0]            s_axi_arlen,
  input  logic [2:0]            s_axi_arsize,
  input  logic [1:0]            s_axi_arburst,
  input  logic                  s_axi_arvalid,
  output logic                  s_axi_arready,
  output logic [255:0]          s_axi_rdata,
  output logic [1:0]            s_axi_rresp,
  output logic                  s_axi_rlast,
  output logic                  s_axi_rvalid,
  input  logic                  s_axi_rready,

  output logic [ADDR_WIDTH-1:0] m_axi_awaddr,
  output logic [7:0]            m_axi_awlen,
  output logic [2:0]            m_axi_awsize,
  output logic [1:0]            m_axi_awburst,
  output logic                  m_axi_awvalid,
  input  logic                  m_axi_awready,
  output logic [255:0]          m_axi_wdata,
  output logic [31:0]           m_axi_wstrb,
  output logic                  m_axi_wlast,
  output logic                  m_axi_wvalid,
  input  logic                  m_axi_wready,
  input  logic [1:0]            m_axi_bresp,
  input  logic                  m_axi_bvalid,
  output logic                  m_axi_bready,
  output logic [ADDR_WIDTH-1:0] m_axi_araddr,
  output logic [7:0]            m_axi_arlen,
  output logic [2:0]            m_axi_arsize,
  output logic [1:0]            m_axi_arburst,
  output logic                  m_axi_arvalid,
  input  logic                  m_axi_arready,
  input  logic [255:0]          m_axi_rdata,
  input  logic [1:0]            m_axi_rresp,
  input  logic                  m_axi_rlast,
  input  logic                  m_axi_rvalid,
  output logic                  m_axi_rready
);
  localparam int AXW = ADDR_WIDTH + 13;

  (* max_fanout = 32 *) logic rst;
  always_ff @(posedge aclk) rst <= !aresetn;

  hbm_strip_bnd_fwd #(.W(AXW)) u_aw (
    .clk(aclk), .rst(rst),
    .s_valid(s_axi_awvalid), .s_ready(s_axi_awready),
    .s_data({s_axi_awburst, s_axi_awsize, s_axi_awlen, s_axi_awaddr}),
    .m_valid(m_axi_awvalid), .m_ready(m_axi_awready),
    .m_data({m_axi_awburst, m_axi_awsize, m_axi_awlen, m_axi_awaddr}));

  hbm_strip_bnd_fwd #(.W(AXW)) u_ar (
    .clk(aclk), .rst(rst),
    .s_valid(s_axi_arvalid), .s_ready(s_axi_arready),
    .s_data({s_axi_arburst, s_axi_arsize, s_axi_arlen, s_axi_araddr}),
    .m_valid(m_axi_arvalid), .m_ready(m_axi_arready),
    .m_data({m_axi_arburst, m_axi_arsize, m_axi_arlen, m_axi_araddr}));

  hbm_strip_bnd_fwd #(.W(289)) u_w (
    .clk(aclk), .rst(rst),
    .s_valid(s_axi_wvalid), .s_ready(s_axi_wready),
    .s_data({s_axi_wlast, s_axi_wstrb, s_axi_wdata}),
    .m_valid(m_axi_wvalid), .m_ready(m_axi_wready),
    .m_data({m_axi_wlast, m_axi_wstrb, m_axi_wdata}));

  hbm_strip_bnd_rev #(.W(2)) u_b (
    .clk(aclk), .rst(rst),
    .s_valid(m_axi_bvalid), .s_ready(m_axi_bready), .s_data(m_axi_bresp),
    .m_valid(s_axi_bvalid), .m_ready(s_axi_bready), .m_data(s_axi_bresp));

  hbm_strip_bnd_rev #(.W(259)) u_r (
    .clk(aclk), .rst(rst),
    .s_valid(m_axi_rvalid), .s_ready(m_axi_rready),
    .s_data({m_axi_rlast, m_axi_rresp, m_axi_rdata}),
    .m_valid(s_axi_rvalid), .m_ready(s_axi_rready),
    .m_data({s_axi_rlast, s_axi_rresp, s_axi_rdata}));
endmodule

// Towards the strip. Two payload slots written from the RM side; the output is slot[rp].
// m_ready reaches rp, cnt, m_valid and s_ready only.
module hbm_strip_bnd_fwd #(
  parameter int W = 8
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         s_valid,
  output logic         s_ready,
  input  logic [W-1:0] s_data,
  output logic         m_valid,
  input  logic         m_ready,
  output logic [W-1:0] m_data
);
  logic [W-1:0] d0, d1;
  logic         wp;
  (* max_fanout = 32 *) logic rp;
  logic [1:0]   cnt;

  wire push = s_valid && s_ready;
  wire pop  = m_valid && m_ready;
  wire [1:0] cnt_n = cnt + 2'(push) - 2'(pop);

  // a slot is written only when it is free: s_ready is high only while cnt < 2 after this cycle
  always_ff @(posedge clk) begin
    if (push && !wp) d0 <= s_data;
    if (push &&  wp) d1 <= s_data;
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      wp <= 1'b0; rp <= 1'b0; cnt <= '0;
      m_valid <= 1'b0; s_ready <= 1'b0;
    end else begin
      wp      <= wp ^ push;
      rp      <= rp ^ pop;
      cnt     <= cnt_n;
      m_valid <= cnt_n != 0;
      s_ready <= cnt_n < 2;
    end
  end

  assign m_data = rp ? d1 : d0;
endmodule

// From the strip. Valid and payload land on capture flops every cycle; the captured beat is
// written into a four-entry FIFO one cycle later. s_ready counts that beat as in flight whenever
// s_ready was high, so it never needs s_valid.
module hbm_strip_bnd_rev #(
  parameter int W = 8
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         s_valid,
  output logic         s_ready,
  input  logic [W-1:0] s_data,
  output logic         m_valid,
  input  logic         m_ready,
  output logic [W-1:0] m_data
);
  logic         cap_v;
  logic [W-1:0] cap_d;
  (* ram_style = "distributed" *) logic [W-1:0] mem [4];
  logic [1:0]   wp, rp;
  logic [2:0]   cnt;

  always_ff @(posedge clk) begin
    cap_d <= s_data;
    if (rst) cap_v <= 1'b0;
    else     cap_v <= s_valid && s_ready;
  end

  wire pop = m_valid && m_ready;
  wire [2:0] cnt_n = cnt + 3'(cap_v) - 3'(pop);

  always_ff @(posedge clk) if (cap_v) mem[wp] <= cap_d;

  always_ff @(posedge clk) begin
    if (rst) begin
      wp <= '0; rp <= '0; cnt <= '0;
      m_valid <= 1'b0; s_ready <= 1'b0;
    end else begin
      wp      <= wp + 2'(cap_v);
      rp      <= rp + 2'(pop);
      cnt     <= cnt_n;
      m_valid <= cnt_n != 0;
      // room for the beat that may be in the capture flop next cycle, plus one more
      s_ready <= (cnt_n + 3'(s_ready) + 3'd1) <= 3'd4;
    end
  end

  assign m_data = mem[rp];
endmodule
