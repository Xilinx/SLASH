// Randomised test of slash_noc_guard: an AXI4 master (W may lead AW, IDs, random valid/ready) in
// front, a checking NoC slave behind (holds every rule a NoC NMU relies on). Traffic runs, then
// block, then force at random times; the NoC side must end with nothing outstanding.
//   plusargs: SEED, PV (master valid %), PR (slave ready %), T_BLOCK, T_FORCE (cycles), NOFORCE
`timescale 1ns/1ps
module tb;
  localparam int DW = 64, AW = 32, IW = 2;
  logic clk = 0, rstn = 0;
  always #2 clk = ~clk;
  logic blk = 0, frc = 0, drained;

  // kernel side
  logic [IW-1:0] awid, bid, arid, rid;
  logic [AW-1:0] awaddr, araddr;
  logic [7:0] awlen, arlen;
  logic awvalid, awready, wvalid, wready, wlast, bvalid, bready, arvalid, arready, rvalid, rready, rlast;
  logic [DW-1:0] wdata, rdata;
  logic [DW/8-1:0] wstrb;
  logic [1:0] bresp, rresp;
  // NoC side
  logic [IW-1:0] m_awid, m_bid, m_arid, m_rid;
  logic [AW-1:0] m_awaddr, m_araddr;
  logic [7:0] m_awlen, m_arlen;
  logic m_awvalid, m_awready, m_wvalid, m_wready, m_wlast, m_bvalid, m_bready;
  logic m_arvalid, m_arready, m_rvalid, m_rready, m_rlast;
  logic [DW-1:0] m_wdata, m_rdata;
  logic [DW/8-1:0] m_wstrb;
  logic [1:0] m_bresp, m_rresp;
  logic [2:0] m_awsize, m_arsize, m_awprot, m_arprot;
  logic [1:0] m_awburst, m_arburst;
  logic [3:0] m_awcache, m_arcache, m_awqos, m_arqos;
  logic m_awlock, m_arlock;

  slash_noc_guard #(.DATA_WIDTH(DW), .ADDR_WIDTH(AW), .ID_WIDTH(IW), .MAX_OUT(16)) dut (
    .aclk(clk), .aresetn(rstn), .block_in(blk), .force_in(frc), .drained(drained),
    .s_axi_awid(awid), .s_axi_awaddr(awaddr), .s_axi_awlen(awlen), .s_axi_awsize(3'd3),
    .s_axi_awburst(2'd1), .s_axi_awlock(1'b0), .s_axi_awcache(4'd0), .s_axi_awprot(3'd0),
    .s_axi_awqos(4'd0), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
    .s_axi_wdata(wdata), .s_axi_wstrb(wstrb), .s_axi_wlast(wlast), .s_axi_wvalid(wvalid),
    .s_axi_wready(wready), .s_axi_bid(bid), .s_axi_bresp(bresp), .s_axi_bvalid(bvalid),
    .s_axi_bready(bready), .s_axi_arid(arid), .s_axi_araddr(araddr), .s_axi_arlen(arlen),
    .s_axi_arsize(3'd3), .s_axi_arburst(2'd1), .s_axi_arlock(1'b0), .s_axi_arcache(4'd0),
    .s_axi_arprot(3'd0), .s_axi_arqos(4'd0), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
    .s_axi_rid(rid), .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rlast(rlast),
    .s_axi_rvalid(rvalid), .s_axi_rready(rready),
    .m_axi_awid(m_awid), .m_axi_awaddr(m_awaddr), .m_axi_awlen(m_awlen), .m_axi_awsize(m_awsize),
    .m_axi_awburst(m_awburst), .m_axi_awlock(m_awlock), .m_axi_awcache(m_awcache),
    .m_axi_awprot(m_awprot), .m_axi_awqos(m_awqos), .m_axi_awvalid(m_awvalid),
    .m_axi_awready(m_awready), .m_axi_wdata(m_wdata), .m_axi_wstrb(m_wstrb), .m_axi_wlast(m_wlast),
    .m_axi_wvalid(m_wvalid), .m_axi_wready(m_wready), .m_axi_bid(m_bid), .m_axi_bresp(m_bresp),
    .m_axi_bvalid(m_bvalid), .m_axi_bready(m_bready), .m_axi_arid(m_arid),
    .m_axi_araddr(m_araddr), .m_axi_arlen(m_arlen), .m_axi_arsize(m_arsize),
    .m_axi_arburst(m_arburst), .m_axi_arlock(m_arlock), .m_axi_arcache(m_arcache),
    .m_axi_arprot(m_arprot), .m_axi_arqos(m_arqos), .m_axi_arvalid(m_arvalid),
    .m_axi_arready(m_arready), .m_axi_rid(m_rid), .m_axi_rdata(m_rdata), .m_axi_rresp(m_rresp),
    .m_axi_rlast(m_rlast), .m_axi_rvalid(m_rvalid), .m_axi_rready(m_rready));

  int PV = 80, PR = 80, T_BLOCK = 3000, T_FORCE = 3200, NOFORCE = 0, errors = 0;
  int unsigned seed = 1;
  function automatic bit pct(int p); return ($urandom % 100) < p; endfunction
  task automatic err(string s); errors++; if (errors < 10) $display("ERR %0t %s", $time, s); endtask

  // ---------------- kernel: writes (AW and W streams independent), reads ----------------
  int aw_sent = 0, w_bursts = 0, b_got = 0, ar_sent = 0, r_got = 0;
  logic [7:0] wlen_q[$];        // lengths of the bursts the W stream will send, in AW order
  int wbeat = 0;
  logic [7:0] next_awlen, next_arlen;
  always_ff @(posedge clk) begin
    if (!rstn) begin
      awvalid <= 0; wvalid <= 0; arvalid <= 0; bready <= 0; rready <= 0;
    end else begin
      // AW: hold until ready
      if (awvalid && awready) begin aw_sent++; awvalid <= 0; end
      if ((!awvalid || awready) && pct(PV) && aw_sent + 1 < 100000) begin
        automatic logic [7:0] l = $urandom % 8;
        awvalid <= 1; awid <= $urandom; awlen <= l; awaddr <= ($urandom % 4096) * 64;
        wlen_q.push_back(l);
      end
      // W: may run ahead of AW, never ahead of the AWs it has decided on. wbeat is the next beat
      // of burst wlen_q[0] (burst number w_bursts).
      if (wvalid && wready) begin
        wvalid <= 0;
        if (wlast) begin w_bursts++; void'(wlen_q.pop_front()); wbeat = 0; end else wbeat++;
      end
      if ((!wvalid || wready) && wlen_q.size() > 0 && pct(PV)) begin
        wvalid <= 1; wdata <= {32'(w_bursts), 32'(wbeat)}; wstrb <= '1; wlast <= (wbeat == wlen_q[0]);
      end
      bready <= pct(PR);
      if (bvalid && bready) b_got++;
      // AR
      if (arvalid && arready) begin ar_sent++; arvalid <= 0; end
      if ((!arvalid || arready) && pct(PV) && ar_sent + 1 < 100000) begin
        arvalid <= 1; arid <= $urandom; arlen <= $urandom % 8; araddr <= ($urandom % 4096) * 64;
      end
      rready <= pct(PR);
      if (rvalid && rready && rlast) r_got++;
    end
  end

  // ---------------- NoC slave: checks and answers ----------------
  typedef struct { logic [IW-1:0] id; logic [7:0] len; } req_t;
  req_t awq[$], bq[$], arq[$];
  int sw_beat = 0, s_bursts = 0, out_w = 0, out_r = 0, r_beat = 0, rdelay = 0;
  logic p_awv, p_wv, p_arv; logic [AW-1:0] p_awaddr, p_araddr; logic [DW-1:0] p_wdata;
  logic [DW/8-1:0] p_wstrb; logic [7:0] p_awlen;
  always_ff @(posedge clk) begin
    if (!rstn) begin
      m_awready <= 0; m_wready <= 0; m_arready <= 0; m_bvalid <= 0; m_rvalid <= 0;
      p_awv <= 0; p_wv <= 0; p_arv <= 0;
    end else begin
      // AXI: a presented transfer keeps valid and payload until taken
      if (p_awv && (!m_awvalid || m_awaddr != p_awaddr || m_awlen != p_awlen)) err("AW dropped or changed while waiting");
      if (p_arv && (!m_arvalid || m_araddr != p_araddr)) err("AR dropped or changed while waiting");
      if (p_wv && (!m_wvalid || m_wdata != p_wdata || m_wstrb != p_wstrb)) err("W dropped or changed while waiting");
      p_awv <= m_awvalid && !m_awready; p_awaddr <= m_awaddr; p_awlen <= m_awlen;
      p_arv <= m_arvalid && !m_arready; p_araddr <= m_araddr;
      p_wv  <= m_wvalid && !m_wready;  p_wdata <= m_wdata; p_wstrb <= m_wstrb;

      m_awready <= pct(PR); m_arready <= pct(PR); m_wready <= pct(PR);
      if (m_awvalid && m_awready) begin awq.push_back('{m_awid, m_awlen}); out_w++; end
      if (m_wvalid && m_wready) begin
        if (awq.size() == 0) err("W beat with no AW");
        else begin
          if (m_wlast != (sw_beat == awq[0].len)) err($sformatf("WLAST %0d at beat %0d of %0d", m_wlast, sw_beat, awq[0].len));
          if (m_wstrb != 0 && m_wdata != {32'(s_bursts), 32'(sw_beat)}) err("W data out of order");
          if (m_wlast) begin bq.push_back(awq.pop_front()); s_bursts++; sw_beat = 0; end else sw_beat++;
        end
      end
      // B, R: held until taken
      if (m_bvalid && m_bready) begin m_bvalid <= 0; out_w--; end
      if ((!m_bvalid || m_bready) && bq.size() > 0 && pct(60)) begin
        automatic req_t r = bq.pop_front(); m_bvalid <= 1; m_bid <= r.id; m_bresp <= 0;
      end
      if (m_arvalid && m_arready) begin arq.push_back('{m_arid, m_arlen}); out_r++; end
      if (m_rvalid && m_rready) begin
        m_rvalid <= 0;
        if (m_rlast) begin void'(arq.pop_front()); out_r--; r_beat = 0; end else r_beat++;
      end
      if ((!m_rvalid || m_rready) && pct(60)) begin
        automatic int nb = (m_rvalid && m_rready) ? (m_rlast ? 0 : r_beat) : r_beat;
        automatic int qi = 0;   // the burst done this cycle is already off the queue
        if (arq.size() > qi) begin
          m_rvalid <= 1; m_rid <= arq[qi].id; m_rdata <= nb; m_rresp <= 0; m_rlast <= (nb == arq[qi].len);
        end
      end
    end
  end

  initial begin
    void'($value$plusargs("SEED=%d", seed));
    void'($value$plusargs("PV=%d", PV)); void'($value$plusargs("PR=%d", PR));
    void'($value$plusargs("T_BLOCK=%d", T_BLOCK)); void'($value$plusargs("T_FORCE=%d", T_FORCE));
    void'($value$plusargs("NOFORCE=%d", NOFORCE));
    repeat (10) @(posedge clk); rstn = 1;
    repeat (T_BLOCK) @(posedge clk); blk = 1;
    if (!NOFORCE) begin repeat (T_FORCE - T_BLOCK) @(posedge clk); frc = 1; end
    // drained must come, and then the NoC side must be empty
    fork
      begin wait (drained === 1'b1); repeat (20) @(posedge clk); end
      begin repeat (20000) @(posedge clk); err("never drained"); end
    join_any
    disable fork;
    if (drained !== 1'b1) err("drained fell");
    if (awq.size() != 0) err($sformatf("%0d AW without all their W", awq.size()));
    if (out_w != 0 || bq.size() != 0) err($sformatf("%0d writes outstanding at the NoC", out_w));
    if (out_r != 0) err($sformatf("%0d reads outstanding at the NoC", out_r));
    if (NOFORCE && b_got != s_bursts) err($sformatf("block only: %0d B to the kernel, %0d writes done", b_got, s_bursts));
    $display("RESULT %s: aw %0d w %0d b %0d ar %0d r %0d (NoC %0d bursts) errors %0d",
             errors ? "FAIL" : "PASS", aw_sent, w_bursts, b_got, ar_sent, r_got, s_bursts, errors);
    $finish;
  end
endmodule
