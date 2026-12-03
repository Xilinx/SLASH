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

// One HBM port of the static strip between the user region and an HBM NMU.
//
//   user region --256-bit AXI4, boundary clock--> [boundary side] --LUTRAM CDC--> [HBM side] --> NMU
//
// Boundary side (scalable boundary clock): takes the 256-bit boundary, sanitises AW/AR so that
// nothing the user region drives can reach the NMU as an illegal burst, writes the CDC FIFOs, and
// gates the boundary with BLOCK (no new AW/AR) and FORCE (ignore the user region entirely).
//
// HBM side (fixed HBM clock): owns everything that keeps the NMU safe. It records the length of
// every AW it hands to the NMU and generates WLAST itself, so the NMU only ever sees complete,
// well-formed write bursts, whatever arrives through the CDC. Under FORCE it stops issuing AW/AR,
// fills the W beats still owed with WSTRB = 0, and accepts and drops every B and R. drained_h goes
// high when no transaction is left in the NMU.
//
// Boundary: every signal to and from the user region is a register of the strip (named bnd_*, so
// the floorplan can keep them at the edge of the strip): AW, AR and W are captured raw, without
// logic in front, and pushed into the CDC FIFOs one cycle later; the readies, and B and R, are
// driven straight from registers. The readies therefore act two cycles late, which the FIFOs'
// SLACK and the outstanding-transaction limits leave room for.
//
// NMU pins: AW, AR and W leave from single output registers loaded straight from the CDC FIFO RAM
// (no skid buffer); the NMU ready reaches their enables through one LUT. B and R are captured into
// registers with no logic in front.
//
// Boundary contract: no IDs, 40-bit addresses. AxSIZE above 5 is sent as 5; a reserved AxBURST, a
// WRAP burst with an illegal length and a FIXED burst longer than 16 beats are sent as INCR. WLAST
// from the user region is ignored.
module hbm_strip_port #(
  parameter int UAW = 40,
  parameter int STALL_W = 25          // 2^25 HBM clock cycles: about 75 ms at 450 MHz
) (
  // ---- boundary side ----
  input  logic           u_clk,
  input  logic           u_rst,       // boundary-side reset, sync to u_clk
  input  logic           u_block,     // sync to u_clk
  input  logic           u_force,     // sync to u_clk
  output logic           u_drained,

  input  logic           s_awvalid,
  output logic           s_awready,
  input  logic [UAW-1:0] s_awaddr,
  input  logic [7:0]     s_awlen,
  input  logic [2:0]     s_awsize,
  input  logic [1:0]     s_awburst,
  input  logic           s_wvalid,
  output logic           s_wready,
  input  logic [255:0]   s_wdata,
  input  logic [31:0]    s_wstrb,
  output logic           s_bvalid,
  input  logic           s_bready,
  output logic [1:0]     s_bresp,
  input  logic           s_arvalid,
  output logic           s_arready,
  input  logic [UAW-1:0] s_araddr,
  input  logic [7:0]     s_arlen,
  input  logic [2:0]     s_arsize,
  input  logic [1:0]     s_arburst,
  output logic           s_rvalid,
  input  logic           s_rready,
  output logic [255:0]   s_rdata,
  output logic [1:0]     s_rresp,
  output logic           s_rlast,

  // ---- HBM side ----
  input  logic           h_clk,
  input  logic           h_rst,       // power-on reset only, sync to h_clk
  input  logic           h_fifo_rst,  // CDC FIFO reset, sync to h_clk
  input  logic           h_force,     // sync to h_clk
  output logic           h_drained,
  output logic           h_forced,
  output logic           h_stalled,   // transactions in the NMU and no progress for 2^STALL_W cycles

  output logic           m_awvalid,
  input  logic           m_awready,
  output logic [63:0]    m_awaddr,
  output logic [7:0]     m_awlen,
  output logic [2:0]     m_awsize,
  output logic [1:0]     m_awburst,
  output logic           m_wvalid,
  input  logic           m_wready,
  output logic [255:0]   m_wdata,
  output logic [31:0]    m_wstrb,
  output logic           m_wlast,
  input  logic           m_bvalid,
  output logic           m_bready,
  input  logic [1:0]     m_bresp,
  output logic           m_arvalid,
  input  logic           m_arready,
  output logic [63:0]    m_araddr,
  output logic [7:0]     m_arlen,
  output logic [2:0]     m_arsize,
  output logic [1:0]     m_arburst,
  input  logic           m_rvalid,
  output logic           m_rready,
  input  logic [255:0]   m_rdata,
  input  logic [1:0]     m_rresp,
  input  logic           m_rlast
);
  // AW/AR FIFO entry: {burst, size, len, addr}
  localparam int AXW = UAW + 8 + 3 + 2;
  // W FIFO entry: {strb, data}
  localparam int WW  = 256 + 32;
  // R FIFO entry: {last, resp, data}
  localparam int RW  = 1 + 2 + 256;
  localparam int MAXO = 255;
  // Entries kept free in the AW/AR/W FIFOs for transfers accepted before a ready drop takes effect.
  localparam int BSLACK = 6;

  function automatic logic [AXW-1:0] sanitise(input logic [UAW-1:0] a, input logic [7:0] len,
                                             input logic [2:0] size, input logic [1:0] burst);
    logic       ok;
    logic [2:0] sz;
    case (burst)
      2'b00:   ok = (len <= 8'd15);                                         // FIXED
      2'b10:   ok = (len == 8'd1) || (len == 8'd3) || (len == 8'd7) || (len == 8'd15);  // WRAP
      2'b01:   ok = 1'b1;                                                   // INCR
      default: ok = 1'b0;
    endcase
    sz = (size > 3'd5) ? 3'd5 : size;
    sanitise = {ok ? burst : 2'b01, sz, len, a};
  endfunction

  // HBM-side state, declared here because the CDC FIFOs below refer to it
  logic       h_bv_q, h_br_q, h_bready_q;
  logic [1:0] h_bresp_q;
  logic         h_rv_q, h_rr_q, h_rready_q, h_rlast_q;
  logic [1:0]   h_rresp_q;
  logic [255:0] h_rdata_q;
  logic          wlq_wready, wlq_rvalid;
  logic [7:0]    wlq_rdata;                       // AWLEN of the burst being written
  logic [UAW-1:0] awo_addr, aro_addr;
  logic [7:0] h_wcnt;
  logic h_frc;
  logic [8:0] h_aw_out, h_ar_out;
  logic       h_aw_ok, h_ar_ok;
  logic       aw_load, ar_load, aw_fire_q, ar_fire_q;
  // Every action an NMU ready can trigger is written as a || (b && ready): a and b come from
  // registers (kept as nets of their own), so the ready pin only ever reaches one LUT.
  (* keep = "true" *) logic aw_pa, aw_pb, ar_pa, ar_pb, wf_pa, wf_pb, wq_pa, wq_pb;

  // ============================== boundary side ==============================
  logic           awf_wready, wf_wready, arf_wready;
  logic           bf_rvis, rf_rvis, bf_take, rf_take;
  logic [1:0]     bf_rdata;
  logic [RW-1:0]  rf_rdata;
  logic [8:0]     u_wr_out, u_rd_out;

  wire u_blk = u_block || u_force;

  // boundary registers: inputs captured raw every cycle, readies driven from registers
  logic                 bnd_awready, bnd_arready, bnd_wready;
  logic                 bnd_aw_v, bnd_aw_r, bnd_ar_v, bnd_ar_r, bnd_w_v, bnd_w_r;
  logic [UAW+12:0]      bnd_aw_pl, bnd_ar_pl;
  logic [WW-1:0]        bnd_w_pl;

  assign s_awready = bnd_awready;
  assign s_arready = bnd_arready;
  assign s_wready  = bnd_wready;

  always_ff @(posedge u_clk) begin
    bnd_aw_pl <= {s_awburst, s_awsize, s_awlen, s_awaddr};
    bnd_ar_pl <= {s_arburst, s_arsize, s_arlen, s_araddr};
    bnd_w_pl  <= {s_wstrb, s_wdata};
    if (u_rst) begin
      bnd_aw_v <= 1'b0; bnd_aw_r <= 1'b0;
      bnd_ar_v <= 1'b0; bnd_ar_r <= 1'b0;
      bnd_w_v  <= 1'b0; bnd_w_r  <= 1'b0;
    end else begin
      bnd_aw_v <= s_awvalid; bnd_aw_r <= bnd_awready;
      bnd_ar_v <= s_arvalid; bnd_ar_r <= bnd_arready;
      bnd_w_v  <= s_wvalid;  bnd_w_r  <= bnd_wready;
    end
  end

  // a transfer in the previous cycle is pushed in this one
  wire aw_push = bnd_aw_v && bnd_aw_r;
  wire ar_push = bnd_ar_v && bnd_ar_r;
  wire w_push  = bnd_w_v  && bnd_w_r;

  // pops are counted one cycle late, from registers: the RM's ready reaches only the FIFO's
  // output stage, never the counters. Counting late only overstates what is outstanding.
  logic b_pop, r_popl;
  always_ff @(posedge u_clk) begin
    if (u_rst) begin b_pop <= 1'b0; r_popl <= 1'b0; end
    else begin b_pop <= bf_take; r_popl <= rf_take && rf_rdata[RW-1]; end
  end

  assign s_bvalid = bf_rvis;
  assign s_bresp  = bf_rdata;
  assign s_rvalid = rf_rvis;
  assign {s_rlast, s_rresp, s_rdata} = rf_rdata;

  wire [8:0] u_wr_n = u_wr_out + aw_push - b_pop;
  wire [8:0] u_rd_n = u_rd_out + ar_push - r_popl;

  // AW/AR enter their FIFOs one cycle after the transfer, sanitised in a register of their own: the
  // RAM data inputs then hang off one flop each, not off sanitise()'s LUTs. The counts above still
  // move at the transfer, so an address in this stage counts as outstanding. The extra cycle adds
  // one write the FIFO's wready learns of late; SLACK covers it (see the FIFOs below).
  logic [AXW-1:0] aw_s, ar_s;
  logic           aw_push_q, ar_push_q;
  always_ff @(posedge u_clk) begin
    aw_s <= sanitise(bnd_aw_pl[UAW-1:0], bnd_aw_pl[UAW +: 8], bnd_aw_pl[UAW+8 +: 3], bnd_aw_pl[UAW+11 +: 2]);
    ar_s <= sanitise(bnd_ar_pl[UAW-1:0], bnd_ar_pl[UAW +: 8], bnd_ar_pl[UAW+8 +: 3], bnd_ar_pl[UAW+11 +: 2]);
    if (u_rst) begin aw_push_q <= 1'b0; ar_push_q <= 1'b0; end
    else begin aw_push_q <= aw_push; ar_push_q <= ar_push; end
  end

  always_ff @(posedge u_clk) begin
    if (u_rst) begin
      u_wr_out    <= '0;
      u_rd_out    <= '0;
      bnd_awready <= 1'b0;
      bnd_arready <= 1'b0;
      bnd_wready  <= 1'b0;
      u_drained   <= 1'b0;
    end else begin
      u_wr_out    <= u_wr_n;
      u_rd_out    <= u_rd_n;
      // from the registered counts, not u_*_n: the adder stays off the ready path. u_*_n is at most
      // u_*_out + 1, so "u_*_out < MAXO - 5" implies the old "u_*_n < MAXO - 4": one slot less, never more.
      bnd_awready <= !u_blk && (u_wr_out < 9'(MAXO - 5)) && awf_wready;
      bnd_arready <= !u_blk && (u_rd_out < 9'(MAXO - 5)) && arf_wready;
      bnd_wready  <= !u_force && wf_wready;
      // drained: nothing outstanding, and no AW/AR on its way into the counts. That is exact once
      // BLOCK has closed the readies (the case VRT waits for); with the readies open it also
      // requires that no AW/AR was offered in the last cycle.
      u_drained   <= (u_wr_n == 0) && (u_rd_n == 0) &&
                     ((!bnd_awready && !bnd_arready) || (!bnd_aw_v && !bnd_ar_v));
    end
  end

  // =============================== CDC FIFOs ===============================
  logic           awf_rvalid, arf_rvalid;
  logic [AXW-1:0] awf_rdata, arf_rdata;
  logic           wf_rvalid;
  logic [WW-1:0]  wf_rdata;
  logic           bf_push, bf_wready, bf_wfull;
  logic           rf_push, rf_wready, rf_wfull;
  logic           awf_wfull_unused, arf_wfull_unused, wf_wfull_unused;
  logic           bf_rvalid_unused, rf_rvalid_unused;

  hbm_strip_afifo #(.W(AXW), .SLACK(BSLACK), .RAW(1)) u_awf (
    .wclk(u_clk), .wrst(u_rst), .push(aw_push_q), .wen(2'b01), .din(aw_s),
    .wready(awf_wready), .wfull(awf_wfull_unused),
    .rclk(h_clk), .rrst(h_fifo_rst), .rvalid(awf_rvalid), .rdata(awf_rdata), .rready(1'b0),
    .rhide(1'b0), .rvis(), .rtake(),
    .rpop_a(aw_pa), .rpop_b(aw_pb), .rlate(m_awready));

  hbm_strip_afifo #(.W(AXW), .SLACK(BSLACK), .RAW(1)) u_arf (
    .wclk(u_clk), .wrst(u_rst), .push(ar_push_q), .wen(2'b01), .din(ar_s),
    .wready(arf_wready), .wfull(arf_wfull_unused),
    .rclk(h_clk), .rrst(h_fifo_rst), .rvalid(arf_rvalid), .rdata(arf_rdata), .rready(1'b0),
    .rhide(1'b0), .rvis(), .rtake(),
    .rpop_a(ar_pa), .rpop_b(ar_pb), .rlate(m_arready));

  hbm_strip_afifo #(.W(WW), .SLACK(BSLACK), .RAW(1)) u_wf (
    .wclk(u_clk), .wrst(u_rst), .push(w_push), .wen(2'b01),
    .din(bnd_w_pl),
    .wready(wf_wready), .wfull(wf_wfull_unused),
    .rclk(h_clk), .rrst(h_fifo_rst), .rvalid(wf_rvalid), .rdata(wf_rdata), .rready(1'b0),
    .rhide(1'b0), .rvis(), .rtake(),
    .rpop_a(wf_pa), .rpop_b(wf_pb), .rlate(m_wready));

  hbm_strip_afifo #(.W(2), .SLACK(3)) u_bf (
    .wclk(h_clk), .wrst(h_fifo_rst), .push(bf_push), .din(h_bresp_q), .wen(2'b01),
    .wready(bf_wready), .wfull(bf_wfull),
    .rclk(u_clk), .rrst(u_rst), .rvalid(bf_rvalid_unused), .rdata(bf_rdata), .rready(s_bready),
    .rhide(u_force), .rvis(bf_rvis), .rtake(bf_take),
    .rpop_a(1'b0), .rpop_b(1'b0), .rlate(1'b0));

  hbm_strip_afifo #(.W(RW), .SLACK(4)) u_rf (
    .wclk(h_clk), .wrst(h_fifo_rst), .push(rf_push), .din({h_rlast_q, h_rresp_q, h_rdata_q}),
    .wen(2'b01), .wready(rf_wready), .wfull(rf_wfull),
    .rclk(u_clk), .rrst(u_rst), .rvalid(rf_rvalid_unused), .rdata(rf_rdata), .rready(s_rready),
    .rhide(u_force), .rvis(rf_rvis), .rtake(rf_take),
    .rpop_a(1'b0), .rpop_b(1'b0), .rlate(1'b0));

  // =============================== HBM side ================================
  // Any FIFO reset also stops the HBM side from touching the FIFOs.
  always_ff @(posedge h_clk) h_frc <= h_force || h_fifo_rst;
  assign h_forced = h_frc;

  // ---- AW ----
  // Output register loaded straight from the FIFO RAM. The AW is committed (counted, and its length
  // queued for the W side) when it is loaded, and stays on the pins until the NMU takes it.
  logic           aw_v;
  logic [AXW-1:0] aw_q;
  wire aw_go    = awf_rvalid && !h_frc && h_aw_ok && wlq_wready;
  wire aw_qfree = !aw_v || m_awready;
  assign aw_pa   = aw_go && !aw_v;
  assign aw_pb   = aw_go;
  assign aw_load = aw_pa || (aw_pb && m_awready);

  always_ff @(posedge h_clk) begin
    if (aw_load) aw_q <= awf_rdata;
    if (h_rst) aw_v <= 1'b0;
    else if (aw_qfree) aw_v <= aw_go;
  end
  assign m_awvalid = aw_v;
  assign {m_awburst, m_awsize, m_awlen, awo_addr} = aw_q;
  assign m_awaddr = {{(64-UAW){1'b0}}, awo_addr};

  hbm_strip_sfifo #(.W(8)) u_wlq (
    .clk(h_clk), .rst(h_rst), .push_a(aw_pa), .push_b(aw_pb), .push_late(m_awready),
    .din(awf_rdata[UAW +: 8]),
    .wready(wlq_wready), .rvalid(wlq_rvalid), .rdata(wlq_rdata),
    .rd_a(wq_pa), .rd_b(wq_pb), .rd_late(m_wready));

  // ---- W ----
  logic         w_v, w_l;
  logic [255:0] w_d;
  logic [31:0]  w_s;
  wire        w_last  = (h_wcnt == wlq_rdata);
  wire        w_go    = wlq_rvalid && (h_frc || wf_rvalid);
  wire        w_qfree = !w_v || m_wready;
  (* keep = "true", max_fanout = 40 *) wire w_load = (w_go && !w_v) || (w_go && m_wready);
  // next values from registers only, so the NMU ready reaches h_wcnt and w_s only through w_load
  (* keep = "true" *) wire [7:0]  h_wcnt_nx = w_last ? 8'd0 : h_wcnt + 8'd1;
  (* keep = "true" *) wire [31:0] w_s_nx    = h_frc ? 32'd0 : wf_rdata[287:256];

  assign wq_pa = w_go && w_last && !w_v;
  assign wq_pb = w_go && w_last;
  assign wf_pa = w_go && !h_frc && !w_v;
  assign wf_pb = w_go && !h_frc;

  always_ff @(posedge h_clk) begin
    if (w_load) begin
      w_d <= wf_rdata[255:0];
      w_s <= w_s_nx;
      w_l <= w_last;
    end
    if (h_rst) w_v <= 1'b0;
    else if (w_qfree) w_v <= w_go;
    if (h_rst) h_wcnt <= '0;
    else if (w_load) h_wcnt <= h_wcnt_nx;
  end
  assign m_wvalid = w_v;
  assign m_wdata  = w_d;
  assign m_wstrb  = w_s;
  assign m_wlast  = w_l;

  // ---- B ----  (captured straight from the pins, no logic in front of the registers)
  assign m_bready = h_bready_q;
  wire   b_beat   = h_bv_q && h_br_q;
  assign bf_push  = b_beat && !h_frc;

  always_ff @(posedge h_clk) begin
    h_bresp_q <= m_bresp;
    if (h_rst) begin
      h_bv_q     <= 1'b0;
      h_br_q     <= 1'b0;
      h_bready_q <= 1'b0;
    end else begin
      h_bv_q     <= m_bvalid;
      h_br_q     <= h_bready_q;
      h_bready_q <= h_frc || bf_wready;
    end
  end

  // ---- AR ----
  logic           ar_v;
  logic [AXW-1:0] ar_q;
  wire ar_go    = arf_rvalid && !h_frc && h_ar_ok;
  wire ar_qfree = !ar_v || m_arready;
  assign ar_pa   = ar_go && !ar_v;
  assign ar_pb   = ar_go;
  assign ar_load = ar_pa || (ar_pb && m_arready);

  always_ff @(posedge h_clk) begin
    if (ar_load) ar_q <= arf_rdata;
    if (h_rst) ar_v <= 1'b0;
    else if (ar_qfree) ar_v <= ar_go;
  end
  assign m_arvalid = ar_v;
  assign {m_arburst, m_arsize, m_arlen, aro_addr} = ar_q;
  assign m_araddr = {{(64-UAW){1'b0}}, aro_addr};

  // ---- R ----  (captured straight from the pins; every beat goes to the R FIFO)
  assign m_rready = h_rready_q;
  wire   r_beat   = h_rv_q && h_rr_q;
  assign rf_push  = r_beat && !h_frc;

  always_ff @(posedge h_clk) begin
    h_rdata_q <= m_rdata;
    h_rresp_q <= m_rresp;
    h_rlast_q <= m_rlast;
    if (h_rst) begin
      h_rv_q     <= 1'b0;
      h_rr_q     <= 1'b0;
      h_rready_q <= 1'b0;
    end else begin
      h_rv_q     <= m_rvalid;
      h_rr_q     <= h_rready_q;
      h_rready_q <= h_frc || rf_wready;
    end
  end

  // ---- outstanding transactions in the NMU ----
  // Counted from a registered copy of the loads, to keep the NMU ready pins away from the adders,
  // and the flags are computed from the registered counts. h_aw_ok / h_ar_ok therefore lag by up to
  // three loads, which MAXO leaves room for. drained also requires that no load happened in this or
  // the previous cycle, so it never reads 1 while a transaction is on its way into the counts.
  wire       b_done  = b_beat;
  wire       r_done  = r_beat && h_rlast_q;
  wire [8:0] h_aw_n  = h_aw_out + aw_fire_q - b_done;
  wire [8:0] h_ar_n  = h_ar_out + ar_fire_q - r_done;

  always_ff @(posedge h_clk) begin
    if (h_rst) begin
      aw_fire_q <= 1'b0;
      ar_fire_q <= 1'b0;
      h_aw_out  <= '0;
      h_ar_out  <= '0;
      h_aw_ok   <= 1'b0;
      h_ar_ok   <= 1'b0;
      h_drained <= 1'b0;
    end else begin
      aw_fire_q <= aw_load;
      ar_fire_q <= ar_load;
      h_aw_out  <= h_aw_n;
      h_ar_out  <= h_ar_n;
      h_aw_ok   <= (h_aw_out < 9'(MAXO - 3));
      h_ar_ok   <= (h_ar_out < 9'(MAXO - 3));
      h_drained <= (h_aw_out == 0) && (h_ar_out == 0) && !aw_fire_q && !ar_fire_q
                   && !aw_load && !ar_load;
    end
  end

  // ---- stall detection ----
  // A port is stalled when the NMU holds transactions and none of AW, AR, B or R has moved for
  // 2^STALL_W cycles: typically a user region that stopped taking its responses or stopped sending
  // the write data it owes. Only registered copies of the NMU handshakes count, so the NMU ready
  // pins get no extra load. Reported, never acted on: vrtd decides what to do with it.
  logic [STALL_W:0] h_idle;
  wire h_progress = aw_fire_q || ar_fire_q || b_beat || r_beat;
  always_ff @(posedge h_clk) begin
    if (h_rst || h_drained || h_progress) h_idle <= '0;
    else if (!h_idle[STALL_W])            h_idle <= h_idle + 1'b1;
  end
  assign h_stalled = h_idle[STALL_W];

  // synthesis translate_off
  always @(posedge h_clk) begin
    if (!h_fifo_rst && bf_push && bf_wfull) $error("%m: B FIFO overflow");
    if (!h_fifo_rst && rf_push && rf_wfull) $error("%m: R FIFO overflow");
    if (!h_rst && r_beat && h_ar_out == 0 && !ar_fire_q) $error("%m: R beat with no AR outstanding");
    if (!h_rst && b_beat && h_aw_out == 0 && !aw_fire_q) $error("%m: B with no AW outstanding");
  end
  // synthesis translate_on
endmodule
