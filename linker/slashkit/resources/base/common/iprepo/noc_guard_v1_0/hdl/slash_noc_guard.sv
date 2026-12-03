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

// Guard in front of a NoC port of the user region (DDR, host): the same contract as the HBM
// strip's HBM side, so that whatever a kernel does, the NoC NMU behind it can be emptied before the
// region is reconfigured or its clock retuned.
//
//   kernel AXI4 master --s_axi--> [slash_noc_guard] --m_axi--> NoC NMU
//
// Normal operation: every channel passes through; the only changes are that a W beat goes out only
// for an AW already handed to the NoC (the NMU never holds write data it has no address for), and
// WLAST is generated from the AW lengths (the kernel's WLAST is ignored).
//
// block_in (from the static region, asynchronous): no new AW or AR is handed to the NoC; one already
// presented stays presented until the NoC takes it. W, B and R still flow.
// force_in (asynchronous): as block, and the kernel is ignored: the W beats still owed to the NoC go
// out with WSTRB = 0, and every B and R is accepted and dropped.
// drained (registered, user clock): nothing is left in the NoC port: no write or read outstanding,
// no W beat owed, no AW or AR being presented.
module slash_noc_guard #(
  parameter integer DATA_WIDTH = 512,
  parameter integer ADDR_WIDTH = 64,
  parameter integer ID_WIDTH   = 1,
  parameter integer MAX_OUT    = 64     // writes and reads in flight, each
) (
  input  logic                    aclk,
  input  logic                    aresetn,
  input  logic                    block_in,   // asynchronous
  input  logic                    force_in,   // asynchronous
  output logic                    drained,

  input  logic [ID_WIDTH-1:0]     s_axi_awid,
  input  logic [ADDR_WIDTH-1:0]   s_axi_awaddr,
  input  logic [7:0]              s_axi_awlen,
  input  logic [2:0]              s_axi_awsize,
  input  logic [1:0]              s_axi_awburst,
  input  logic                    s_axi_awlock,
  input  logic [3:0]              s_axi_awcache,
  input  logic [2:0]              s_axi_awprot,
  input  logic [3:0]              s_axi_awqos,
  input  logic                    s_axi_awvalid,
  output logic                    s_axi_awready,
  input  logic [DATA_WIDTH-1:0]   s_axi_wdata,
  input  logic [DATA_WIDTH/8-1:0] s_axi_wstrb,
  input  logic                    s_axi_wlast,
  input  logic                    s_axi_wvalid,
  output logic                    s_axi_wready,
  output logic [ID_WIDTH-1:0]     s_axi_bid,
  output logic [1:0]              s_axi_bresp,
  output logic                    s_axi_bvalid,
  input  logic                    s_axi_bready,
  input  logic [ID_WIDTH-1:0]     s_axi_arid,
  input  logic [ADDR_WIDTH-1:0]   s_axi_araddr,
  input  logic [7:0]              s_axi_arlen,
  input  logic [2:0]              s_axi_arsize,
  input  logic [1:0]              s_axi_arburst,
  input  logic                    s_axi_arlock,
  input  logic [3:0]              s_axi_arcache,
  input  logic [2:0]              s_axi_arprot,
  input  logic [3:0]              s_axi_arqos,
  input  logic                    s_axi_arvalid,
  output logic                    s_axi_arready,
  output logic [ID_WIDTH-1:0]     s_axi_rid,
  output logic [DATA_WIDTH-1:0]   s_axi_rdata,
  output logic [1:0]              s_axi_rresp,
  output logic                    s_axi_rlast,
  output logic                    s_axi_rvalid,
  input  logic                    s_axi_rready,

  output logic [ID_WIDTH-1:0]     m_axi_awid,
  output logic [ADDR_WIDTH-1:0]   m_axi_awaddr,
  output logic [7:0]              m_axi_awlen,
  output logic [2:0]              m_axi_awsize,
  output logic [1:0]              m_axi_awburst,
  output logic                    m_axi_awlock,
  output logic [3:0]              m_axi_awcache,
  output logic [2:0]              m_axi_awprot,
  output logic [3:0]              m_axi_awqos,
  output logic                    m_axi_awvalid,
  input  logic                    m_axi_awready,
  output logic [DATA_WIDTH-1:0]   m_axi_wdata,
  output logic [DATA_WIDTH/8-1:0] m_axi_wstrb,
  output logic                    m_axi_wlast,
  output logic                    m_axi_wvalid,
  input  logic                    m_axi_wready,
  input  logic [ID_WIDTH-1:0]     m_axi_bid,
  input  logic [1:0]              m_axi_bresp,
  input  logic                    m_axi_bvalid,
  output logic                    m_axi_bready,
  output logic [ID_WIDTH-1:0]     m_axi_arid,
  output logic [ADDR_WIDTH-1:0]   m_axi_araddr,
  output logic [7:0]              m_axi_arlen,
  output logic [2:0]              m_axi_arsize,
  output logic [1:0]              m_axi_arburst,
  output logic                    m_axi_arlock,
  output logic [3:0]              m_axi_arcache,
  output logic [2:0]              m_axi_arprot,
  output logic [3:0]              m_axi_arqos,
  output logic                    m_axi_arvalid,
  input  logic                    m_axi_arready,
  input  logic [ID_WIDTH-1:0]     m_axi_rid,
  input  logic [DATA_WIDTH-1:0]   m_axi_rdata,
  input  logic [1:0]              m_axi_rresp,
  input  logic                    m_axi_rlast,
  input  logic                    m_axi_rvalid,
  output logic                    m_axi_rready
);
  localparam integer CW = $clog2(MAX_OUT + 1);
  localparam integer LW = $clog2(MAX_OUT);

  // ---- controls, synchronised to aclk ----
  logic blk_s, frc_s;
  xpm_cdc_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0)) u_sblk (
    .src_clk(1'b0), .src_in(block_in), .dest_clk(aclk), .dest_out(blk_s));
  xpm_cdc_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0)) u_sfrc (
    .src_clk(1'b0), .src_in(force_in), .dest_clk(aclk), .dest_out(frc_s));
  wire stop = blk_s || frc_s;

  logic [CW-1:0] wr_out, rd_out;          // AW handed to the NoC and not answered by B; AR by RLAST
  logic          aw_hold, ar_hold, w_hold; // a transfer presented to the NoC and not yet taken
  logic          w_src_q;                  // the W beat held came from the kernel

  // ---- AW: a new address goes out only when not stopped and there is room to track it ----
  logic          lf_full, lf_empty;
  wire  aw_open  = aw_hold || (!stop && !lf_full && wr_out != CW'(MAX_OUT));
  assign m_axi_awvalid = s_axi_awvalid && aw_open;
  assign s_axi_awready = m_axi_awready && aw_open;
  wire  aw_fire  = m_axi_awvalid && m_axi_awready;
  assign m_axi_awid    = s_axi_awid;
  assign m_axi_awaddr  = s_axi_awaddr;
  assign m_axi_awlen   = s_axi_awlen;
  assign m_axi_awsize  = s_axi_awsize;
  assign m_axi_awburst = s_axi_awburst;
  assign m_axi_awlock  = s_axi_awlock;
  assign m_axi_awcache = s_axi_awcache;
  assign m_axi_awprot  = s_axi_awprot;
  assign m_axi_awqos   = s_axi_awqos;

  // ---- AR ----
  wire  ar_open  = ar_hold || (!stop && rd_out != CW'(MAX_OUT));
  assign m_axi_arvalid = s_axi_arvalid && ar_open;
  assign s_axi_arready = m_axi_arready && ar_open;
  wire  ar_fire  = m_axi_arvalid && m_axi_arready;
  assign m_axi_arid    = s_axi_arid;
  assign m_axi_araddr  = s_axi_araddr;
  assign m_axi_arlen   = s_axi_arlen;
  assign m_axi_arsize  = s_axi_arsize;
  assign m_axi_arburst = s_axi_arburst;
  assign m_axi_arlock  = s_axi_arlock;
  assign m_axi_arcache = s_axi_arcache;
  assign m_axi_arprot  = s_axi_arprot;
  assign m_axi_arqos   = s_axi_arqos;

  // ---- lengths of the AWs handed out and not yet written, oldest first ----
  logic [7:0]    lf_mem [MAX_OUT];
  logic [LW-1:0] lf_wp, lf_rp;
  logic [CW-1:0] lf_n;
  assign lf_full  = (lf_n == CW'(MAX_OUT));
  assign lf_empty = (lf_n == '0);
  wire  [7:0]    cur_len = lf_mem[lf_rp];
  logic [7:0]    wbeat;                    // beats of the current burst already sent

  // ---- W: one beat per AW beat handed out; under force the owed beats go with WSTRB = 0 ----
  // A beat already presented keeps its source, and so its payload, until taken: a kernel beat
  // stays the kernel's even if force arrives meanwhile, and a filler beat stays a filler.
  wire  w_kern   = w_hold ? w_src_q : !frc_s;
  assign m_axi_wvalid = !lf_empty && (w_kern ? s_axi_wvalid : 1'b1);
  assign s_axi_wready = !lf_empty && w_kern && m_axi_wready;
  assign m_axi_wdata  = w_kern ? s_axi_wdata : '0;
  assign m_axi_wstrb  = w_kern ? s_axi_wstrb : '0;
  assign m_axi_wlast  = (wbeat == cur_len);
  wire  w_fire   = m_axi_wvalid && m_axi_wready;
  wire  w_done   = w_fire && m_axi_wlast;

  // ---- B and R: to the kernel, or accepted and dropped under force ----
  assign s_axi_bid    = m_axi_bid;
  assign s_axi_bresp  = m_axi_bresp;
  assign s_axi_bvalid = m_axi_bvalid && !frc_s;
  assign m_axi_bready = s_axi_bready || frc_s;
  wire  b_done   = m_axi_bvalid && m_axi_bready;
  assign s_axi_rid    = m_axi_rid;
  assign s_axi_rdata  = m_axi_rdata;
  assign s_axi_rresp  = m_axi_rresp;
  assign s_axi_rlast  = m_axi_rlast;
  assign s_axi_rvalid = m_axi_rvalid && !frc_s;
  assign m_axi_rready = s_axi_rready || frc_s;
  wire  r_done   = m_axi_rvalid && m_axi_rready && m_axi_rlast;

  always_ff @(posedge aclk) begin
    if (aw_fire) lf_mem[lf_wp] <= s_axi_awlen;
  end

  always_ff @(posedge aclk) begin
    if (!aresetn) begin
      wr_out  <= '0;
      rd_out  <= '0;
      aw_hold <= 1'b0;
      ar_hold <= 1'b0;
      w_hold  <= 1'b0;
      w_src_q <= 1'b1;
      lf_wp   <= '0;
      lf_rp   <= '0;
      lf_n    <= '0;
      wbeat   <= '0;
      drained <= 1'b0;
    end else begin
      wr_out  <= wr_out + CW'(aw_fire) - CW'(b_done);
      rd_out  <= rd_out + CW'(ar_fire) - CW'(r_done);
      aw_hold <= m_axi_awvalid && !m_axi_awready;
      ar_hold <= m_axi_arvalid && !m_axi_arready;
      w_hold  <= m_axi_wvalid && !m_axi_wready;
      w_src_q <= w_kern;
      if (aw_fire) lf_wp <= lf_wp + 1'b1;
      if (w_done)  lf_rp <= lf_rp + 1'b1;
      lf_n    <= lf_n + CW'(aw_fire) - CW'(w_done);
      if (w_done)      wbeat <= '0;
      else if (w_fire) wbeat <= wbeat + 1'b1;
      drained <= (wr_out == '0) && (rd_out == '0) && lf_empty && !aw_fire && !ar_fire
                 && !m_axi_awvalid && !m_axi_arvalid;
    end
  end
endmodule
