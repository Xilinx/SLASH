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

// Full AXI4 pipeline between a kernel's memory master and the linker's interconnect behind it (HBM
// SmartConnect, NoC guard, NoC port), on the user clock. Same construction as slash_axil_pipe:
// every channel is STAGES stages, each stage captures its inputs raw on flops of their own and
// drives its ready from a flop, so a kernel can sit anywhere in the region and the path to the
// fixed interconnect next to the HBM strip or a NoC port still closes timing. One beat per cycle
// per channel; about two cycles of latency per stage. The five channels are independent, as AXI4
// allows; nothing is reordered within a channel. A width of 0 hides that signal (packaging); its
// bit is carried as zero.
module slash_axi_pipe #(
  parameter integer ID_WIDTH     = 1,
  parameter integer ADDR_WIDTH   = 64,
  parameter integer DATA_WIDTH   = 512,
  parameter integer AWUSER_WIDTH = 1,
  parameter integer ARUSER_WIDTH = 1,
  parameter integer WUSER_WIDTH  = 1,
  parameter integer RUSER_WIDTH  = 1,
  parameter integer BUSER_WIDTH  = 1,
  parameter integer STAGES       = 2
) (
  input  wire                      aclk,
  input  wire                      aresetn,

  input  wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       s_axi_awid,
  input  wire [ADDR_WIDTH-1:0]     s_axi_awaddr,
  input  wire [7:0]                s_axi_awlen,
  input  wire [2:0]                s_axi_awsize,
  input  wire [1:0]                s_axi_awburst,
  input  wire [0:0]                s_axi_awlock,
  input  wire [3:0]                s_axi_awcache,
  input  wire [2:0]                s_axi_awprot,
  input  wire [3:0]                s_axi_awqos,
  input  wire [3:0]                s_axi_awregion,
  input  wire [(AWUSER_WIDTH > 0 ? AWUSER_WIDTH : 1)-1:0]   s_axi_awuser,
  input  wire                      s_axi_awvalid,
  output wire                      s_axi_awready,
  input  wire [DATA_WIDTH-1:0]     s_axi_wdata,
  input  wire [DATA_WIDTH/8-1:0]   s_axi_wstrb,
  input  wire                      s_axi_wlast,
  input  wire [(WUSER_WIDTH > 0 ? WUSER_WIDTH : 1)-1:0]    s_axi_wuser,
  input  wire                      s_axi_wvalid,
  output wire                      s_axi_wready,
  output wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       s_axi_bid,
  output wire [1:0]                s_axi_bresp,
  output wire [(BUSER_WIDTH > 0 ? BUSER_WIDTH : 1)-1:0]    s_axi_buser,
  output wire                      s_axi_bvalid,
  input  wire                      s_axi_bready,
  input  wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       s_axi_arid,
  input  wire [ADDR_WIDTH-1:0]     s_axi_araddr,
  input  wire [7:0]                s_axi_arlen,
  input  wire [2:0]                s_axi_arsize,
  input  wire [1:0]                s_axi_arburst,
  input  wire [0:0]                s_axi_arlock,
  input  wire [3:0]                s_axi_arcache,
  input  wire [2:0]                s_axi_arprot,
  input  wire [3:0]                s_axi_arqos,
  input  wire [3:0]                s_axi_arregion,
  input  wire [(ARUSER_WIDTH > 0 ? ARUSER_WIDTH : 1)-1:0]   s_axi_aruser,
  input  wire                      s_axi_arvalid,
  output wire                      s_axi_arready,
  output wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       s_axi_rid,
  output wire [DATA_WIDTH-1:0]     s_axi_rdata,
  output wire [1:0]                s_axi_rresp,
  output wire                      s_axi_rlast,
  output wire [(RUSER_WIDTH > 0 ? RUSER_WIDTH : 1)-1:0]    s_axi_ruser,
  output wire                      s_axi_rvalid,
  input  wire                      s_axi_rready,

  output wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       m_axi_awid,
  output wire [ADDR_WIDTH-1:0]     m_axi_awaddr,
  output wire [7:0]                m_axi_awlen,
  output wire [2:0]                m_axi_awsize,
  output wire [1:0]                m_axi_awburst,
  output wire [0:0]                m_axi_awlock,
  output wire [3:0]                m_axi_awcache,
  output wire [2:0]                m_axi_awprot,
  output wire [3:0]                m_axi_awqos,
  output wire [3:0]                m_axi_awregion,
  output wire [(AWUSER_WIDTH > 0 ? AWUSER_WIDTH : 1)-1:0]   m_axi_awuser,
  output wire                      m_axi_awvalid,
  input  wire                      m_axi_awready,
  output wire [DATA_WIDTH-1:0]     m_axi_wdata,
  output wire [DATA_WIDTH/8-1:0]   m_axi_wstrb,
  output wire                      m_axi_wlast,
  output wire [(WUSER_WIDTH > 0 ? WUSER_WIDTH : 1)-1:0]    m_axi_wuser,
  output wire                      m_axi_wvalid,
  input  wire                      m_axi_wready,
  input  wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       m_axi_bid,
  input  wire [1:0]                m_axi_bresp,
  input  wire [(BUSER_WIDTH > 0 ? BUSER_WIDTH : 1)-1:0]    m_axi_buser,
  input  wire                      m_axi_bvalid,
  output wire                      m_axi_bready,
  output wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       m_axi_arid,
  output wire [ADDR_WIDTH-1:0]     m_axi_araddr,
  output wire [7:0]                m_axi_arlen,
  output wire [2:0]                m_axi_arsize,
  output wire [1:0]                m_axi_arburst,
  output wire [0:0]                m_axi_arlock,
  output wire [3:0]                m_axi_arcache,
  output wire [2:0]                m_axi_arprot,
  output wire [3:0]                m_axi_arqos,
  output wire [3:0]                m_axi_arregion,
  output wire [(ARUSER_WIDTH > 0 ? ARUSER_WIDTH : 1)-1:0]   m_axi_aruser,
  output wire                      m_axi_arvalid,
  input  wire                      m_axi_arready,
  input  wire [(ID_WIDTH > 0 ? ID_WIDTH : 1)-1:0]       m_axi_rid,
  input  wire [DATA_WIDTH-1:0]     m_axi_rdata,
  input  wire [1:0]                m_axi_rresp,
  input  wire                      m_axi_rlast,
  input  wire [(RUSER_WIDTH > 0 ? RUSER_WIDTH : 1)-1:0]    m_axi_ruser,
  input  wire                      m_axi_rvalid,
  output wire                      m_axi_rready
);
  localparam integer AXW = (ID_WIDTH > 0 ? ID_WIDTH : 1) + ADDR_WIDTH + 8 + 3 + 2 + 1 + 4 + 3 + 4 + 4;

  logic rst_in;
  always_ff @(posedge aclk) rst_in <= !aresetn;

  slash_axi_pipe_chan #(.W(AXW + (AWUSER_WIDTH > 0 ? AWUSER_WIDTH : 1)), .STAGES(STAGES)) u_aw (
    .clk(aclk), .rst(rst_in),
    .s_valid(s_axi_awvalid), .s_ready(s_axi_awready),
    .s_data({s_axi_awuser, s_axi_awregion, s_axi_awqos, s_axi_awprot, s_axi_awcache, s_axi_awlock,
             s_axi_awburst, s_axi_awsize, s_axi_awlen, s_axi_awaddr, s_axi_awid}),
    .m_valid(m_axi_awvalid), .m_ready(m_axi_awready),
    .m_data({m_axi_awuser, m_axi_awregion, m_axi_awqos, m_axi_awprot, m_axi_awcache, m_axi_awlock,
             m_axi_awburst, m_axi_awsize, m_axi_awlen, m_axi_awaddr, m_axi_awid}));

  slash_axi_pipe_chan #(.W(AXW + (ARUSER_WIDTH > 0 ? ARUSER_WIDTH : 1)), .STAGES(STAGES)) u_ar (
    .clk(aclk), .rst(rst_in),
    .s_valid(s_axi_arvalid), .s_ready(s_axi_arready),
    .s_data({s_axi_aruser, s_axi_arregion, s_axi_arqos, s_axi_arprot, s_axi_arcache, s_axi_arlock,
             s_axi_arburst, s_axi_arsize, s_axi_arlen, s_axi_araddr, s_axi_arid}),
    .m_valid(m_axi_arvalid), .m_ready(m_axi_arready),
    .m_data({m_axi_aruser, m_axi_arregion, m_axi_arqos, m_axi_arprot, m_axi_arcache, m_axi_arlock,
             m_axi_arburst, m_axi_arsize, m_axi_arlen, m_axi_araddr, m_axi_arid}));

  slash_axi_pipe_chan #(.W(DATA_WIDTH + DATA_WIDTH/8 + 1 + (WUSER_WIDTH > 0 ? WUSER_WIDTH : 1)), .STAGES(STAGES)) u_w (
    .clk(aclk), .rst(rst_in),
    .s_valid(s_axi_wvalid), .s_ready(s_axi_wready),
    .s_data({s_axi_wuser, s_axi_wlast, s_axi_wstrb, s_axi_wdata}),
    .m_valid(m_axi_wvalid), .m_ready(m_axi_wready),
    .m_data({m_axi_wuser, m_axi_wlast, m_axi_wstrb, m_axi_wdata}));

  slash_axi_pipe_chan #(.W((ID_WIDTH > 0 ? ID_WIDTH : 1) + 2 + (BUSER_WIDTH > 0 ? BUSER_WIDTH : 1)), .STAGES(STAGES)) u_b (
    .clk(aclk), .rst(rst_in),
    .s_valid(m_axi_bvalid), .s_ready(m_axi_bready), .s_data({m_axi_buser, m_axi_bresp, m_axi_bid}),
    .m_valid(s_axi_bvalid), .m_ready(s_axi_bready), .m_data({s_axi_buser, s_axi_bresp, s_axi_bid}));

  slash_axi_pipe_chan #(.W((ID_WIDTH > 0 ? ID_WIDTH : 1) + DATA_WIDTH + 2 + 1 + (RUSER_WIDTH > 0 ? RUSER_WIDTH : 1)), .STAGES(STAGES)) u_r (
    .clk(aclk), .rst(rst_in),
    .s_valid(m_axi_rvalid), .s_ready(m_axi_rready),
    .s_data({m_axi_ruser, m_axi_rlast, m_axi_rresp, m_axi_rdata, m_axi_rid}),
    .m_valid(s_axi_rvalid), .m_ready(s_axi_rready),
    .m_data({s_axi_ruser, s_axi_rlast, s_axi_rresp, s_axi_rdata, s_axi_rid}));
endmodule

// STAGES nodes of one channel, source (s) to sink (m), with the reset passed along beside them.
//
//   s (AXI) -> [node 0] =hop=> [node 1] =hop=> ... [node STAGES-1] -> m (AXI)
//
// Each node is a small FIFO. Its first input side (node 0) and last output side (node STAGES-1)
// are plain AXI handshakes. Every hop between two nodes runs register to register, fanout 1, in
// both directions: the sender's data and valid come from output flops loaded every cycle (no
// enable), the receiver captures them raw, and the receiver's ready is a flop that the sender
// captures raw. Such a net can cross an SLR on the Laguna registers, and the placer can put the
// hops wherever the distance needs them. Over a hop ready means "room": the sender only sends while
// the last ready it saw was high, and the receiver keeps room for every beat that can still be on
// its way after its ready drops.
module slash_axi_pipe_chan #(
  parameter integer W      = 8,
  parameter integer STAGES = 3
) (
  input  wire         clk,
  input  wire         rst,
  input  wire         s_valid,
  output wire         s_ready,
  input  wire [W-1:0] s_data,
  output wire         m_valid,
  input  wire         m_ready,
  output wire [W-1:0] m_data
);
  wire         v [STAGES+1];
  wire         r [STAGES+1];
  wire [W-1:0] d [STAGES+1];
  wire         x [STAGES+1];

  assign v[0] = s_valid;
  assign s_ready = r[0];
  assign d[0] = s_data;
  assign x[0] = rst;
  assign m_valid = v[STAGES];
  assign r[STAGES] = m_ready;
  assign m_data = d[STAGES];

  genvar i;
  generate
    for (i = 0; i < STAGES; i = i + 1) begin : g_stage
      slash_axi_pipe_node #(.W(W), .IN_HOP(i > 0), .OUT_HOP(i < STAGES - 1)) u (
        .clk(clk), .rst_in(x[i]), .rst_out(x[i+1]),
        .s_valid(v[i]), .s_ready(r[i]), .s_data(d[i]),
        .m_valid(v[i+1]), .m_ready(r[i+1]), .m_data(d[i+1]));
    end
  endgenerate
endmodule

// One node: inputs captured raw on flops, an eight-entry FIFO (LUTRAM) written from the capture
// flops one cycle later, and one of two output sides.
//   IN_HOP = 0: plain AXI. s_ready is a flop that counts the beat in the capture flop as in flight
//               whenever it was high, so it never needs s_valid.
//   IN_HOP = 1: from a node's hop. Every beat that arrives with valid is taken; s_ready ("room") is a
//               flop, high while at most ROOM entries are in use, which leaves space for the beats
//               that can still arrive after it drops (in the capture flop, in the sender's output
//               flop, and those the sender sends before it sees the drop).
//   OUT_HOP = 0: plain AXI. m_valid is a flop, m_data is the FIFO read at the read pointer, and the
//               ready from the sink reaches only the pointers and counters, through one LUT.
//   OUT_HOP = 1: to a node. The next node's ready is captured raw (rdy_q); while it and an entry are
//               there, the entry is sent: m_valid and m_data are flops loaded every cycle.
module slash_axi_pipe_node #(
  parameter integer W       = 8,
  parameter bit     IN_HOP  = 1'b0,
  parameter bit     OUT_HOP = 1'b0
) (
  input  wire         clk,
  input  wire         rst_in,
  output logic        rst_out,
  input  wire         s_valid,
  output logic        s_ready,
  input  wire [W-1:0] s_data,
  output logic        m_valid,
  input  wire         m_ready,
  output wire [W-1:0] m_data
);
  localparam int DEPTH = 8;
  localparam int ROOM  = 2;

  (* max_fanout = 16 *) logic rst;
  always_ff @(posedge clk) rst <= rst_in;
  assign rst_out = rst;

  logic         cap_v;
  logic [W-1:0] cap_d;
  (* ram_style = "distributed" *) logic [W-1:0] mem [DEPTH];
  logic [2:0]   wp, rp;
  logic [3:0]   cnt;

  always_ff @(posedge clk) begin
    cap_d <= s_data;
    if (rst) cap_v <= 1'b0;
    else     cap_v <= s_valid && (IN_HOP ? 1'b1 : s_ready);
  end

  always_ff @(posedge clk) if (cap_v) mem[wp] <= cap_d;

  logic pop;
  wire [3:0] cnt_n = cnt + {3'b000, cap_v} - {3'b000, pop};

  always_ff @(posedge clk) begin
    if (rst) begin
      wp <= '0; rp <= '0; cnt <= '0; s_ready <= 1'b0;
    end else begin
      wp  <= wp + {2'b00, cap_v};
      rp  <= rp + {2'b00, pop};
      cnt <= cnt_n;
      if (IN_HOP) s_ready <= cnt_n <= 4'(ROOM);
      // room for the beat that may be in the capture flop next cycle, plus one more
      else        s_ready <= (cnt_n + {3'b000, s_ready} + 4'd1) <= 4'(DEPTH);
    end
  end

  if (OUT_HOP) begin : g_hop
    logic         rdy_q;
    logic [W-1:0] out_d;
    always_ff @(posedge clk) begin
      out_d <= mem[rp];
      if (rst) begin rdy_q <= 1'b0; m_valid <= 1'b0; end
      else begin rdy_q <= m_ready; m_valid <= pop; end
    end
    assign pop    = (cnt != 4'd0) && rdy_q;
    assign m_data = out_d;
  end else begin : g_axi
    always_ff @(posedge clk) begin
      if (rst) m_valid <= 1'b0;
      else     m_valid <= cnt_n != 4'd0;
    end
    assign pop    = m_valid && m_ready;
    assign m_data = mem[rp];
  end

  // synthesis translate_off
  always @(posedge clk) if (!rst && cap_v && cnt == 4'(DEPTH) && !pop)
    $error("%m: FIFO overflow");
  // synthesis translate_on
endmodule
