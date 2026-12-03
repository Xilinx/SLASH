// Randomised test of slash_axi_pipe: each of the five channels carries its own stream of
// full-width pseudo-random payloads (every bit of every field), with random valids on the source
// side and random readies on the sink side. Every beat must arrive in order and unchanged, every
// output must hold valid and payload until taken, and with no backpressure each channel must move
// one beat per cycle. The pipe's channels are independent, so they are tested as five streams.
`timescale 1ns/1ps
module tb;
  parameter integer STAGES = 2;
  localparam integer IDW = 2, AW = 40, DW = 512, UW = 3;
  localparam integer AXW = IDW + AW + 8 + 3 + 2 + 1 + 4 + 3 + 4 + 4 + UW;
  localparam integer WW = DW + DW/8 + 1 + UW, BW = IDW + 2 + UW, RW = IDW + DW + 2 + 1 + UW;

  logic clk = 0, aresetn = 0;
  always #1.25 clk = ~clk;

  integer pv, pr, n, errors = 0;
  bit full_rate = 0;
  function automatic bit chance(input integer pct); chance = full_rate || (($urandom % 100) < pct); endfunction

  // payload k of stream c: every bit pseudo-random, a pure function of (c, k)
  function automatic [1023:0] pl(input integer c, input integer k);
    logic [31:0] h;
    for (int i = 0; i < 32; i++) begin
      h = (k * 32'h9e3779b1) ^ (c * 32'h85ebca6b) ^ (i * 32'hc2b2ae35);
      h = h ^ (h >> 15); h = h * 32'h2c1b3c6d; h = h ^ (h >> 12); h = h * 32'h297a2d39; h = h ^ (h >> 15);
      pl[i*32 +: 32] = h;
    end
  endfunction

  // source side of each stream (AW, AR, W into s_*; B, R into m_*)
  logic [AXW-1:0] aw_d, ar_d, aw_q, ar_q; logic aw_v, ar_v; wire aw_r, ar_r; wire aw_ov, ar_ov; logic aw_or, ar_or;
  logic [WW-1:0]  w_d, w_q;  logic w_v; wire w_r; wire w_ov; logic w_or;
  logic [BW-1:0]  b_d, b_q;  logic b_v; wire b_r; wire b_ov; logic b_or;
  logic [RW-1:0]  r_d, r_q;  logic r_v; wire r_r; wire r_ov; logic r_or;

  slash_axi_pipe #(.ID_WIDTH(IDW), .ADDR_WIDTH(AW), .DATA_WIDTH(DW), .AWUSER_WIDTH(UW), .ARUSER_WIDTH(UW),
                   .WUSER_WIDTH(UW), .RUSER_WIDTH(UW), .BUSER_WIDTH(UW), .STAGES(STAGES)) dut (
    .aclk(clk), .aresetn(aresetn),
    .s_axi_awid(aw_d[0 +: IDW]), .s_axi_awaddr(aw_d[IDW +: AW]), .s_axi_awlen(aw_d[IDW+AW +: 8]),
    .s_axi_awsize(aw_d[IDW+AW+8 +: 3]), .s_axi_awburst(aw_d[IDW+AW+11 +: 2]), .s_axi_awlock(aw_d[IDW+AW+13 +: 1]),
    .s_axi_awcache(aw_d[IDW+AW+14 +: 4]), .s_axi_awprot(aw_d[IDW+AW+18 +: 3]), .s_axi_awqos(aw_d[IDW+AW+21 +: 4]),
    .s_axi_awregion(aw_d[IDW+AW+25 +: 4]), .s_axi_awuser(aw_d[IDW+AW+29 +: UW]), .s_axi_awvalid(aw_v), .s_axi_awready(aw_r),
    .s_axi_wdata(w_d[0 +: DW]), .s_axi_wstrb(w_d[DW +: DW/8]), .s_axi_wlast(w_d[DW+DW/8]), .s_axi_wuser(w_d[DW+DW/8+1 +: UW]),
    .s_axi_wvalid(w_v), .s_axi_wready(w_r),
    .s_axi_bid(b_q[0 +: IDW]), .s_axi_bresp(b_q[IDW +: 2]), .s_axi_buser(b_q[IDW+2 +: UW]), .s_axi_bvalid(b_ov), .s_axi_bready(b_or),
    .s_axi_arid(ar_d[0 +: IDW]), .s_axi_araddr(ar_d[IDW +: AW]), .s_axi_arlen(ar_d[IDW+AW +: 8]),
    .s_axi_arsize(ar_d[IDW+AW+8 +: 3]), .s_axi_arburst(ar_d[IDW+AW+11 +: 2]), .s_axi_arlock(ar_d[IDW+AW+13 +: 1]),
    .s_axi_arcache(ar_d[IDW+AW+14 +: 4]), .s_axi_arprot(ar_d[IDW+AW+18 +: 3]), .s_axi_arqos(ar_d[IDW+AW+21 +: 4]),
    .s_axi_arregion(ar_d[IDW+AW+25 +: 4]), .s_axi_aruser(ar_d[IDW+AW+29 +: UW]), .s_axi_arvalid(ar_v), .s_axi_arready(ar_r),
    .s_axi_rid(r_q[0 +: IDW]), .s_axi_rdata(r_q[IDW +: DW]), .s_axi_rresp(r_q[IDW+DW +: 2]), .s_axi_rlast(r_q[IDW+DW+2]),
    .s_axi_ruser(r_q[IDW+DW+3 +: UW]), .s_axi_rvalid(r_ov), .s_axi_rready(r_or),
    .m_axi_awid(aw_q[0 +: IDW]), .m_axi_awaddr(aw_q[IDW +: AW]), .m_axi_awlen(aw_q[IDW+AW +: 8]),
    .m_axi_awsize(aw_q[IDW+AW+8 +: 3]), .m_axi_awburst(aw_q[IDW+AW+11 +: 2]), .m_axi_awlock(aw_q[IDW+AW+13 +: 1]),
    .m_axi_awcache(aw_q[IDW+AW+14 +: 4]), .m_axi_awprot(aw_q[IDW+AW+18 +: 3]), .m_axi_awqos(aw_q[IDW+AW+21 +: 4]),
    .m_axi_awregion(aw_q[IDW+AW+25 +: 4]), .m_axi_awuser(aw_q[IDW+AW+29 +: UW]), .m_axi_awvalid(aw_ov), .m_axi_awready(aw_or),
    .m_axi_wdata(w_q[0 +: DW]), .m_axi_wstrb(w_q[DW +: DW/8]), .m_axi_wlast(w_q[DW+DW/8]), .m_axi_wuser(w_q[DW+DW/8+1 +: UW]),
    .m_axi_wvalid(w_ov), .m_axi_wready(w_or),
    .m_axi_bid(b_d[0 +: IDW]), .m_axi_bresp(b_d[IDW +: 2]), .m_axi_buser(b_d[IDW+2 +: UW]), .m_axi_bvalid(b_v), .m_axi_bready(b_r),
    .m_axi_arid(ar_q[0 +: IDW]), .m_axi_araddr(ar_q[IDW +: AW]), .m_axi_arlen(ar_q[IDW+AW +: 8]),
    .m_axi_arsize(ar_q[IDW+AW+8 +: 3]), .m_axi_arburst(ar_q[IDW+AW+11 +: 2]), .m_axi_arlock(ar_q[IDW+AW+13 +: 1]),
    .m_axi_arcache(ar_q[IDW+AW+14 +: 4]), .m_axi_arprot(ar_q[IDW+AW+18 +: 3]), .m_axi_arqos(ar_q[IDW+AW+21 +: 4]),
    .m_axi_arregion(ar_q[IDW+AW+25 +: 4]), .m_axi_aruser(ar_q[IDW+AW+29 +: UW]), .m_axi_arvalid(ar_ov), .m_axi_arready(ar_or),
    .m_axi_rid(r_d[0 +: IDW]), .m_axi_rdata(r_d[IDW +: DW]), .m_axi_rresp(r_d[IDW+DW +: 2]), .m_axi_rlast(r_d[IDW+DW+2]),
    .m_axi_ruser(r_d[IDW+DW+3 +: UW]), .m_axi_rvalid(r_v), .m_axi_rready(r_r));

  // one generic source/sink checker per stream
  integer tx [5], rx [5], first [5], last [5];
  integer cyc = 0;
  logic [1023:0] held [5]; logic held_v [5]; logic rdy_q [5];

  always @(posedge clk) begin
    if (!aresetn) begin
      aw_v <= 0; ar_v <= 0; w_v <= 0; b_v <= 0; r_v <= 0;
      aw_or <= 0; ar_or <= 0; w_or <= 0; b_or <= 0; r_or <= 0;
      for (int c = 0; c < 5; c++) begin tx[c] = 0; rx[c] = 0; first[c] = -1; last[c] = -1; held_v[c] = 0; end
    end else begin
      cyc <= cyc + 1;
      // sources: hold valid and payload until accepted
      if (aw_v && aw_r) tx[0] = tx[0] + 1;
      if (!(aw_v && !aw_r)) begin aw_v <= tx[0] < n && chance(pv); aw_d <= pl(0, tx[0]); end
      if (ar_v && ar_r) tx[1] = tx[1] + 1;
      if (!(ar_v && !ar_r)) begin ar_v <= tx[1] < n && chance(pv); ar_d <= pl(1, tx[1]); end
      if (w_v && w_r) tx[2] = tx[2] + 1;
      if (!(w_v && !w_r)) begin w_v <= tx[2] < n && chance(pv); w_d <= pl(2, tx[2]); end
      if (b_v && b_r) tx[3] = tx[3] + 1;
      if (!(b_v && !b_r)) begin b_v <= tx[3] < n && chance(pv); b_d <= pl(3, tx[3]); end
      if (r_v && r_r) tx[4] = tx[4] + 1;
      if (!(r_v && !r_r)) begin r_v <= tx[4] < n && chance(pv); r_d <= pl(4, tx[4]); end
      // sinks: check each accepted beat
      if (aw_ov && aw_or) begin chk(0, aw_q, AXW); end
      if (ar_ov && ar_or) begin chk(1, ar_q, AXW); end
      if (w_ov && w_or)   begin chk(2, w_q, WW); end
      if (b_ov && b_or)   begin chk(3, b_q, BW); end
      if (r_ov && r_or)   begin chk(4, r_q, RW); end
      aw_or <= chance(pr); ar_or <= chance(pr); w_or <= chance(pr); b_or <= chance(pr); r_or <= chance(pr);
      // outputs hold valid and payload until taken
      hold(0, aw_ov, aw_q, aw_or); hold(1, ar_ov, ar_q, ar_or); hold(2, w_ov, w_q, w_or);
      hold(3, b_ov, b_q, b_or); hold(4, r_ov, r_q, r_or);
    end
  end

  task automatic chk(input integer c, input logic [1023:0] got, input integer w);
    logic [1023:0] exp = pl(c, rx[c]);
    logic [1023:0] mask = (w >= 1024) ? '1 : ((1024'b1 << w) - 1);
    if ((got & mask) !== (exp & mask)) begin
      errors++;
      if (errors < 10) $display("ERR stream %0d beat %0d: got %h", c, rx[c], got & mask);
    end
    if (first[c] < 0) first[c] = cyc;
    last[c] = cyc;
    rx[c] = rx[c] + 1;
  endtask

  task automatic hold(input integer c, input logic v, input logic [1023:0] d, input logic rdy);
    if (held_v[c] && !rdy_q[c] && (!v || d !== held[c])) begin
      errors++; if (errors < 10) $display("ERR stream %0d: output not held", c);
    end
    held_v[c] = v; held[c] = d; rdy_q[c] = rdy;
  endtask

  initial begin
    if (!$value$plusargs("PV=%d", pv)) pv = 70;
    if (!$value$plusargs("PR=%d", pr)) pr = 70;
    if (!$value$plusargs("N=%d", n)) n = 300;
    if ($test$plusargs("FULL")) full_rate = 1;
    repeat (8) @(posedge clk);
    aresetn <= 1;
    fork
      begin wait (rx[0] == n && rx[1] == n && rx[2] == n && rx[3] == n && rx[4] == n); end
      begin repeat (100000) @(posedge clk); errors++; $display("ERR timeout: rx %0d %0d %0d %0d %0d", rx[0], rx[1], rx[2], rx[3], rx[4]); end
    join_any
    repeat (20) @(posedge clk);
    if (aw_ov || ar_ov || w_ov || b_ov || r_ov) begin errors++; $display("ERR beats left over"); end
    if (full_rate)
      for (int c = 0; c < 5; c++)
        if (last[c] - first[c] + 1 > n + 2) begin errors++; $display("ERR full rate stream %0d: %0d beats over %0d cycles", c, n, last[c] - first[c] + 1); end
    $display("STAGES=%0d PV=%0d PR=%0d FULL=%0d: %0d beats per stream, W over %0d cycles", STAGES, pv, pr, full_rate, n, last[2] - first[2] + 1);
    $display("RESULT %s", errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
