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

// Testbench for one hbm_strip_port with its synchroniser.
//
//   +U_PS=<ps>      boundary clock period (default 2500 = 400 MHz)
//   +H_PS=<ps>      HBM clock period (default 2222 = 450 MHz)
//   +TEST=<name>    data | bw_rd | bw_wr | bw_mix | force | swap | noforce | unlock | block | stall
//   +N=<n>          transactions per phase (data test)
//   +SEED=<n>
//   +NMU_BUSY=<pct> percentage of cycles the NMU model holds its readies low (data test)
module tb_hbm_strip_port;
  localparam int UAW = 40;

  int unsigned U_PS = 2500, H_PS = 2222, N = 400, SEED = 1, NMU_BUSY = 30;
  string TEST = "data";

  logic u_clk = 0, h_clk = 0, c_clk = 0;
  logic u_rstn = 0, h_rstn = 0, u_locked = 1;
  logic c_block = 0, c_force = 0, c_fifo_rst = 0;
  bit garbage = 0;   // the user side behaves like a half-loaded RM: random valids and payloads
  bit strict  = 1;   // NMU model checks AxBURST (off while garbage may have reached the NMU)
  bit w_stall = 0;   // the master stops sending W beats (an RM stuck in the middle of a burst)

  initial begin
    void'($value$plusargs("U_PS=%d", U_PS));
    void'($value$plusargs("H_PS=%d", H_PS));
    void'($value$plusargs("N=%d", N));
    void'($value$plusargs("SEED=%d", SEED));
    void'($value$plusargs("NMU_BUSY=%d", NMU_BUSY));
    void'($value$plusargs("TEST=%s", TEST));
    // the random seed comes from xsim -sv_seed
  end
  bit u_run = 1;                // the boundary clock can be stopped (MMCM retune / unlock)
  always begin #(U_PS/2); if (u_run) u_clk = !u_clk; end
  always #(H_PS/2) h_clk = !h_clk;
  always #5000 c_clk = !c_clk;

  // ------------------------------------------------------------------ DUT
  logic u_rst, u_block, u_force, h_rst, h_fifo_rst, h_force, u_drained, h_drained, h_forced;
  logic h_stalled;

  logic           s_awvalid, s_awready, s_wvalid, s_wready, s_bvalid, s_bready;
  logic           s_arvalid, s_arready, s_rvalid, s_rready, s_rlast;
  logic [UAW-1:0] s_awaddr, s_araddr;
  logic [7:0]     s_awlen, s_arlen;
  logic [2:0]     s_awsize, s_arsize;
  logic [1:0]     s_awburst, s_arburst, s_bresp, s_rresp;
  logic [255:0]   s_wdata, s_rdata;
  logic [31:0]    s_wstrb;

  logic           m_awvalid, m_awready, m_wvalid, m_wready, m_wlast, m_bvalid, m_bready;
  logic           m_arvalid, m_arready, m_rvalid, m_rready, m_rlast;
  logic [63:0]    m_awaddr, m_araddr;
  logic [7:0]     m_awlen, m_arlen;
  logic [2:0]     m_awsize, m_arsize;
  logic [1:0]     m_awburst, m_arburst, m_bresp, m_rresp;
  logic [255:0]   m_wdata, m_rdata;
  logic [31:0]    m_wstrb;

  hbm_strip_sync u_sync (
    .u_clk, .u_rstn, .h_clk, .h_rstn, .u_locked, .c_block, .c_force, .c_fifo_rst,
    .u_rst, .u_block, .u_force, .h_rst, .h_fifo_rst, .h_force);

`ifdef E2E
  // the RM side of the boundary (hbm_strip_bnd) between the test's master and the strip
  logic           b_awvalid, b_awready, b_wvalid, b_wready, b_bvalid, b_bready;
  logic           b_arvalid, b_arready, b_rvalid, b_rready, b_rlast, b_wlast;
  logic [UAW-1:0] b_awaddr, b_araddr;
  logic [7:0]     b_awlen, b_arlen;
  logic [2:0]     b_awsize, b_arsize;
  logic [1:0]     b_awburst, b_arburst, b_bresp, b_rresp;
  logic [255:0]   b_wdata, b_rdata;
  logic [31:0]    b_wstrb;
  hbm_strip_bnd #(.ADDR_WIDTH(UAW)) u_bnd (
    .aclk(u_clk), .aresetn(!u_rst),
    .s_axi_awaddr(s_awaddr), .s_axi_awlen(s_awlen), .s_axi_awsize(s_awsize), .s_axi_awburst(s_awburst),
    .s_axi_awvalid(s_awvalid), .s_axi_awready(s_awready),
    .s_axi_wdata(s_wdata), .s_axi_wstrb(s_wstrb), .s_axi_wlast(1'b0), .s_axi_wvalid(s_wvalid), .s_axi_wready(s_wready),
    .s_axi_bresp(s_bresp), .s_axi_bvalid(s_bvalid), .s_axi_bready(s_bready),
    .s_axi_araddr(s_araddr), .s_axi_arlen(s_arlen), .s_axi_arsize(s_arsize), .s_axi_arburst(s_arburst),
    .s_axi_arvalid(s_arvalid), .s_axi_arready(s_arready),
    .s_axi_rdata(s_rdata), .s_axi_rresp(s_rresp), .s_axi_rlast(s_rlast), .s_axi_rvalid(s_rvalid), .s_axi_rready(s_rready),
    .m_axi_awaddr(b_awaddr), .m_axi_awlen(b_awlen), .m_axi_awsize(b_awsize), .m_axi_awburst(b_awburst),
    .m_axi_awvalid(b_awvalid), .m_axi_awready(b_awready),
    .m_axi_wdata(b_wdata), .m_axi_wstrb(b_wstrb), .m_axi_wlast(b_wlast), .m_axi_wvalid(b_wvalid), .m_axi_wready(b_wready),
    .m_axi_bresp(b_bresp), .m_axi_bvalid(b_bvalid), .m_axi_bready(b_bready),
    .m_axi_araddr(b_araddr), .m_axi_arlen(b_arlen), .m_axi_arsize(b_arsize), .m_axi_arburst(b_arburst),
    .m_axi_arvalid(b_arvalid), .m_axi_arready(b_arready),
    .m_axi_rdata(b_rdata), .m_axi_rresp(b_rresp), .m_axi_rlast(b_rlast), .m_axi_rvalid(b_rvalid), .m_axi_rready(b_rready));
  hbm_strip_port #(.UAW(UAW), .STALL_W(12)) dut (
    .s_awvalid(b_awvalid), .s_awready(b_awready), .s_awaddr(b_awaddr), .s_awlen(b_awlen),
    .s_awsize(b_awsize), .s_awburst(b_awburst),
    .s_wvalid(b_wvalid), .s_wready(b_wready), .s_wdata(b_wdata), .s_wstrb(b_wstrb),
    .s_bvalid(b_bvalid), .s_bready(b_bready), .s_bresp(b_bresp),
    .s_arvalid(b_arvalid), .s_arready(b_arready), .s_araddr(b_araddr), .s_arlen(b_arlen),
    .s_arsize(b_arsize), .s_arburst(b_arburst),
    .s_rvalid(b_rvalid), .s_rready(b_rready), .s_rdata(b_rdata), .s_rresp(b_rresp), .s_rlast(b_rlast),
    .*);
`else
  hbm_strip_port #(.UAW(UAW), .STALL_W(12)) dut (.*);
`endif

  // ------------------------------------------------------------------ NMU model (256-bit slave)
  byte unsigned nmu_mem [longint];
  typedef struct { longint addr; int len; int size; } burst_t;
  burst_t aw_q[$], ar_q[$];
  int nmu_w_beats = 0, nmu_r_beats = 0, nmu_b_pending[$];
  bit nmu_full_rate = 0;        // bandwidth tests: readies high, limited to 12.8 GB/s
  int nmu_lat = 40;             // HBM cycles from AR to first R beat
  int rate_acc_w = 0, rate_acc_r = 0;

  function automatic byte unsigned rd_mem(longint a);
    return nmu_mem.exists(a) ? nmu_mem[a] : byte'(a * 7 + 3);
  endfunction

  // 12.8 GB/s at 32 B per beat = 400 M beats/s. Token bucket in units of beats * H_PS.
  function automatic bit token(ref int acc);
    acc += 400 * H_PS;
    if (acc >= 1000000) begin acc -= 1000000; return 1; end
    if (acc > 2000000) acc = 2000000;
    return 0;
  endfunction

  // Protocol checks on the NMU side: valid held until ready, payload stable while waiting.
  logic [63+8+3+2:0] aw_hold, ar_hold;
  logic [288:0]      w_hold;
  bit aw_wait = 0, ar_wait = 0, w_wait = 0;
  always @(posedge h_clk) if (h_rstn) begin
    if (aw_wait && (!m_awvalid || {m_awaddr, m_awlen, m_awsize, m_awburst} != aw_hold))
      $fatal(1, "AW changed while waiting for AWREADY");
    if (ar_wait && (!m_arvalid || {m_araddr, m_arlen, m_arsize, m_arburst} != ar_hold))
      $fatal(1, "AR changed while waiting for ARREADY");
    if (w_wait && (!m_wvalid || {m_wlast, m_wstrb, m_wdata} != w_hold))
      $fatal(1, "W changed while waiting for WREADY");
    aw_wait <= m_awvalid && !m_awready; aw_hold <= {m_awaddr, m_awlen, m_awsize, m_awburst};
    ar_wait <= m_arvalid && !m_arready; ar_hold <= {m_araddr, m_arlen, m_arsize, m_arburst};
    w_wait  <= m_wvalid  && !m_wready;  w_hold  <= {m_wlast, m_wstrb, m_wdata};
  end

  // Every burst that reaches the NMU must be legal AXI4, whatever the user region drove.
  function automatic bit burst_ok(logic [1:0] burst, logic [7:0] len);
    case (burst)
      2'b00: return len <= 15;
      2'b01: return 1;
      2'b10: return len == 1 || len == 3 || len == 7 || len == 15;
      default: return 0;
    endcase
  endfunction

  // AW / AR / W acceptance
  int wb = 0;  // beat index inside the current write burst
  typedef struct { logic [255:0] data; logic [31:0] strb; logic last; } wbeat_t;
  wbeat_t wbuf_q[$];
  always @(posedge h_clk) begin
    if (!h_rstn) begin
      m_awready <= 0; m_arready <= 0; m_wready <= 0;
    end else begin
      if (m_awvalid && m_awready) begin
        if (m_awsize > 5) $fatal(1, "AWSIZE %0d", m_awsize);
        if (!burst_ok(m_awburst, m_awlen)) $fatal(1, "illegal AW burst %0d len %0d", m_awburst, m_awlen);
        if (strict && m_awburst != 2'b01) $fatal(1, "AWBURST %0d", m_awburst);
        aw_q.push_back('{m_awaddr, m_awlen, m_awsize});
      end
      if (m_arvalid && m_arready) begin
        if (m_arsize > 5) $fatal(1, "ARSIZE %0d", m_arsize);
        if (!burst_ok(m_arburst, m_arlen)) $fatal(1, "illegal AR burst %0d len %0d", m_arburst, m_arlen);
        ar_q.push_back('{m_araddr, m_arlen, m_arsize});
      end
      if (m_wvalid && m_wready) wbuf_q.push_back('{m_wdata, m_wstrb, m_wlast});
      // W may arrive before its AW (legal AXI); apply beats once the AW is known
      while (aw_q.size() > 0 && wbuf_q.size() > 0) begin
        automatic burst_t b = aw_q[0];
        automatic wbeat_t w = wbuf_q.pop_front();
        automatic longint a = b.addr + wb * (1 << b.size);
        automatic longint base;
        if (b.size == 5) a = a & ~64'd31;
        base = a & ~64'd31;
        for (int i = 0; i < 32; i++) if (w.strb[i]) nmu_mem[base + i] = w.data[8*i +: 8];
        if (w.last != (wb == b.len)) $fatal(1, "WLAST %0d at beat %0d of %0d", w.last, wb, b.len);
        nmu_w_beats++;
        if (wb == b.len) begin
          wb = 0; void'(aw_q.pop_front()); nmu_b_pending.push_back(20 + $urandom_range(0, 40));
        end else wb++;
      end
      if (nmu_full_rate) begin
        m_awready <= 1; m_arready <= 1;
        m_wready  <= token(rate_acc_w);
      end else begin
        m_awready <= ($urandom_range(0, 99) >= NMU_BUSY);
        m_arready <= ($urandom_range(0, 99) >= NMU_BUSY);
        m_wready  <= ($urandom_range(0, 99) >= NMU_BUSY);
      end
    end
  end

  // B
  always @(posedge h_clk) begin
    if (!h_rstn) begin
      m_bvalid <= 0; m_bresp <= 0;
    end else begin
      foreach (nmu_b_pending[i]) if (nmu_b_pending[i] > 0) nmu_b_pending[i]--;
      if (m_bvalid && m_bready) m_bvalid <= 0;
      if ((!m_bvalid || m_bready) && nmu_b_pending.size() > 0 && nmu_b_pending[0] == 0
          && (nmu_full_rate || $urandom_range(0, 99) >= NMU_BUSY)) begin
        void'(nmu_b_pending.pop_front());
        m_bvalid <= 1; m_bresp <= 2'b00;
      end
    end
  end

  // R: in order, after nmu_lat cycles
  int rb = 0, r_lat = 0;
  always @(posedge h_clk) begin
    if (!h_rstn) begin
      m_rvalid <= 0; m_rlast <= 0; m_rresp <= 0;
    end else begin
      if (m_rvalid && m_rready) begin m_rvalid <= 0; nmu_r_beats++; end
      if (ar_q.size() == 0) r_lat = 0; else if (r_lat < nmu_lat) r_lat++;
      if ((!m_rvalid || m_rready) && ar_q.size() > 0 && r_lat >= nmu_lat &&
          (nmu_full_rate ? token(rate_acc_r) : ($urandom_range(0, 99) >= NMU_BUSY))) begin
        automatic burst_t b;
        automatic longint a, base;
        b = ar_q[0];
        a = b.addr + rb * (1 << b.size);
        if (b.size == 5) a = a & ~64'd31;
        base = a & ~64'd31;
        for (int i = 0; i < 32; i++) m_rdata[8*i +: 8] <= rd_mem(base + i);
        m_rvalid <= 1; m_rlast <= (rb == b.len); m_rresp <= 2'b00;
        if (rb == b.len) begin rb = 0; void'(ar_q.pop_front()); end else rb++;
      end
    end
  end

  // ------------------------------------------------------------------ user-side master
  byte unsigned ref_mem [longint];
  typedef struct { longint addr; int len; int size; } ubst_t;
  ubst_t uaw_q[$], uw_q[$], uar_q[$], ur_q[$];
  int u_b_left = 0, errors = 0;
  bit master_full_rate = 0;
  longint u_r_bytes = 0, u_w_bytes = 0;

  function automatic int lane0(longint a, int size);  // first byte lane of a beat
    return int'(a & 31) & ~((1 << size) - 1);
  endfunction

  // AW channel
  always @(posedge u_clk) begin
    if (!u_rstn) begin
      s_awvalid <= 0;
    end else begin
      if (s_awvalid && s_awready) s_awvalid <= 0;
      if (garbage) begin
        s_awvalid <= $urandom(); s_awaddr <= {$urandom(), $urandom()}; s_awlen <= $urandom();
        s_awsize <= $urandom(); s_awburst <= $urandom();
      end else if ((!s_awvalid || s_awready) && uaw_q.size() > 0 &&
          (master_full_rate || $urandom_range(0, 3) != 0)) begin
        automatic ubst_t b = uaw_q.pop_front();
        s_awvalid <= 1; s_awaddr <= b.addr; s_awlen <= b.len; s_awsize <= b.size;
        s_awburst <= 2'b01;
      end
    end
  end

  // W channel: data comes from ref_mem, which the test filled before queueing the burst
  int uwb = 0;
  always @(posedge u_clk) begin
    if (!u_rstn) begin
      s_wvalid <= 0;
    end else begin
      if (s_wvalid && s_wready) s_wvalid <= 0;
      if (garbage) begin
        s_wvalid <= $urandom(); s_wdata <= {8{$urandom()}}; s_wstrb <= $urandom();
      end else if (!w_stall && (!s_wvalid || s_wready) && uw_q.size() > 0 &&
          (master_full_rate || $urandom_range(0, 3) != 0)) begin
        automatic ubst_t b = uw_q[0];
        automatic longint a = (b.size == 5) ? ((b.addr & ~64'd31) + uwb * 32) : (b.addr + uwb * (1 << b.size));
        automatic longint base = a & ~64'd31;
        automatic int l0 = (b.size == 5) ? 0 : lane0(a, b.size);
        automatic int nb = 1 << b.size;
        logic [255:0] d; logic [31:0] st;
        d = {8{$urandom()}}; st = '0;
        for (int i = 0; i < nb; i++) begin
          d[8*(l0+i) +: 8] = ref_mem[base + l0 + i];
          st[l0+i] = 1;
        end
        s_wvalid <= 1; s_wdata <= d; s_wstrb <= st;
        if (uwb == b.len) begin uwb = 0; void'(uw_q.pop_front()); end else uwb++;
        u_w_bytes += nb;
      end
    end
  end

  // B
  always @(posedge u_clk) begin
    s_bready <= !u_rstn ? 0 : (master_full_rate || $urandom_range(0, 3) != 0);
    if (u_rstn && s_bvalid && s_bready && !garbage) begin
      if (s_bresp != 0) begin errors++; $error("BRESP %0d", s_bresp); end
      u_b_left--;
    end
  end

  // AR
  always @(posedge u_clk) begin
    if (!u_rstn) begin
      s_arvalid <= 0;
    end else begin
      if (s_arvalid && s_arready) s_arvalid <= 0;
      if (garbage) begin
        s_arvalid <= $urandom(); s_araddr <= {$urandom(), $urandom()}; s_arlen <= $urandom();
        s_arsize <= $urandom(); s_arburst <= $urandom();
      end else if ((!s_arvalid || s_arready) && uar_q.size() > 0 &&
          (master_full_rate || $urandom_range(0, 3) != 0)) begin
        automatic ubst_t b = uar_q.pop_front();
        s_arvalid <= 1; s_araddr <= b.addr; s_arlen <= b.len; s_arsize <= b.size;
        s_arburst <= 2'b01;
        ur_q.push_back(b);
      end
    end
  end

  // R: check against ref_mem
  int urb = 0;
  bit r_check = 1;
  bit hold_r = 0;               // stall test: the user region stops taking R
  always @(posedge u_clk) begin
    s_rready <= !u_rstn ? 0 : (!hold_r && (master_full_rate || $urandom_range(0, 3) != 0));
    if (u_rstn && s_rvalid && s_rready && !garbage) begin
      automatic ubst_t b;
      automatic longint a, base;
      automatic int l0, nb;
      if (ur_q.size() == 0) $fatal(1, "R beat with no read outstanding");
      b = ur_q[0];
      a = (b.size == 5) ? ((b.addr & ~64'd31) + urb * 32) : (b.addr + urb * (1 << b.size));
      base = a & ~64'd31;
      l0 = (b.size == 5) ? 0 : lane0(a, b.size);
      nb = 1 << b.size;
      if (r_check) for (int i = 0; i < nb; i++) begin
        automatic byte unsigned exp = ref_mem.exists(base + l0 + i) ? ref_mem[base + l0 + i]
                                                          : byte'((base + l0 + i) * 7 + 3);
        if (s_rdata[8*(l0+i) +: 8] !== exp) begin
          errors++;
          if (errors < 10) $error("R data @%h: got %h exp %h", base + l0 + i,
                                  s_rdata[8*(l0+i) +: 8], exp);
        end
      end
      if (s_rlast != (urb == b.len)) begin errors++; $error("RLAST at beat %0d of %0d", urb, b.len); end
      u_r_bytes += nb;
      if (urb == b.len) begin urb = 0; void'(ur_q.pop_front()); end else urb++;
    end
  end

  // ------------------------------------------------------------------ helpers
  task automatic wait_u(int n); repeat (n) @(posedge u_clk); endtask

  function automatic ubst_t rand_burst(longint lo, longint span, bit allow_narrow);
    ubst_t b;
    int pick = $urandom_range(0, 9);
    if (!allow_narrow || pick < 7) begin
      b.size = 5;
      b.len  = $urandom_range(0, 127);
      b.addr = lo + (longint'($urandom_range(0, int'(span / 4096) - 1)) * 4096)
             + 32 * $urandom_range(0, 127 - b.len);
    end else begin
      b.size = (pick == 7) ? 4 : (pick == 8) ? 2 : 0;
      b.len  = $urandom_range(0, 15);
      b.addr = lo + (longint'($urandom_range(0, int'(span / 4096) - 1)) * 4096)
             + (longint'($urandom_range(0, 32)) << b.size);
    end
    return b;
  endfunction

  task automatic queue_write(ubst_t b);
    int nb = 1 << b.size;
    for (int k = 0; k <= b.len; k++) begin
      longint a = (b.size == 5) ? ((b.addr & ~64'd31) + k * 32) : (b.addr + k * nb);
      for (int i = 0; i < nb; i++) ref_mem[a + i] = $urandom();
    end
    u_b_left++;
    uaw_q.push_back(b);
    uw_q.push_back(b);
  endtask

  task automatic wait_idle(int timeout_us);
    fork : w
      begin
        while (!(u_b_left == 0 && uaw_q.size() == 0 && uw_q.size() == 0 &&
                 uar_q.size() == 0 && ur_q.size() == 0)) @(posedge u_clk);
        wait_u(20);
      end
      begin
        #(longint'(timeout_us) * 1000000);
        $display("uaw_q=%0d uw_q=%0d uar_q=%0d ur_q=%0d u_b_left=%0d aw_q=%0d ar_q=%0d b_pend=%0d nmu_w=%0d nmu_r=%0d",
                 uaw_q.size(), uw_q.size(), uar_q.size(), ur_q.size(), u_b_left, aw_q.size(),
                 ar_q.size(), nmu_b_pending.size(), nmu_w_beats, nmu_r_beats);
        $display("dut: u_wr_out=%0d h_aw_out=%0d wlq_rvalid=%0d wf_rvalid=%0d h_wcnt=%0d wlq=%h m_wvalid=%0d s_wvalid=%0d s_wready=%0d s_awvalid=%0d s_awready=%0d",
                 dut.u_wr_out, dut.h_aw_out, dut.wlq_rvalid, dut.wf_rvalid, dut.h_wcnt,
                 dut.wlq_rdata, m_wvalid, s_wvalid, s_wready, s_awvalid, s_awready);
        $fatal(1, "timeout waiting for idle");
      end
    join_any
    disable w;
  endtask

  // A port must never report a stall in a test that does not cause one.
  bit stall_expected = 0;
  bit stall_reported = 0;
  always @(posedge h_clk) begin
    if (h_stalled && !stall_expected && !stall_reported) begin
      stall_reported = 1; errors++; $error("port reported a stall");
    end
  end

  // ------------------------------------------------------------------ tests
  task automatic test_stall();
    longint base = 64'h40_0000_0000;
    $display("[%0t] stall: the user region stops taking R", $time);
    stall_expected = 1;
    hold_r = 1;
    for (int i = 0; i < N; i++) uar_q.push_back(rand_burst(base, 1 << 20, 1));
    fork : s
      begin while (!h_stalled) @(posedge h_clk); end
      begin repeat (200000) @(posedge h_clk); errors++; $error("never reported a stall"); end
    join_any
    disable s;
    $display("[%0t] stalled with %0d reads in the NMU", $time, dut.h_ar_out);
    hold_r = 0;
    repeat (100) @(posedge h_clk);
    if (h_stalled) begin errors++; $error("still stalled after R moved again"); end
    wait_idle(4000);
    stall_expected = 0;
  endtask

  task automatic test_data();
    longint base = 64'h40_0000_0000;
    $display("[%0t] data: %0d writes (full-size and narrow), then %0d reads", $time, N, N);
    for (int i = 0; i < N; i++) queue_write(rand_burst(base, 1 << 20, 1));
    wait_idle(2000);
    for (int i = 0; i < N; i++) uar_q.push_back(rand_burst(base, 1 << 20, 1));
    wait_idle(2000);
    $display("[%0t] mixed: writes to one range while reading another", $time);
    for (int i = 0; i < N; i++) begin
      queue_write(rand_burst(base + (1 << 20), 1 << 20, 1));
      uar_q.push_back(rand_burst(base, 1 << 20, 1));
    end
    wait_idle(4000);
    for (int i = 0; i < N; i++) uar_q.push_back(rand_burst(base + (1 << 20), 1 << 20, 1));
    wait_idle(2000);
  endtask

  task automatic test_bw(bit rd, bit wr);
    longint base = 64'h40_0000_0000, t0, t1, rb0, wb0;
    int nb = 400;
    real gbs_r, gbs_w, cap_u, cap;
    master_full_rate = 1; nmu_full_rate = 1; r_check = 0;
    for (int i = 0; i < nb; i++) begin
      ubst_t b; b.size = 5; b.len = 127; b.addr = base + longint'(i) * 4096;
      if (rd) uar_q.push_back(b);
      if (wr) begin u_b_left++; uaw_q.push_back(b); uw_q.push_back(b); end
    end
    wait_u(2000);                       // warm-up
    t0 = $time; rb0 = u_r_bytes; wb0 = u_w_bytes;
    wait_u(20000);
    t1 = $time;
    gbs_r = real'(u_r_bytes - rb0) / real'(t1 - t0) * 1000.0;   // bytes/ps -> GB/s
    gbs_w = real'(u_w_bytes - wb0) / real'(t1 - t0) * 1000.0;
    cap_u = 32.0 * 1000.0 / real'(U_PS);                       // GB/s at 32 B per boundary cycle
    cap   = (cap_u < 12.8) ? cap_u : 12.8;
    $display("[%0t] bw: boundary %0.1f MHz, HBM %0.1f MHz: read %0.3f GB/s, write %0.3f GB/s (cap %0.2f)",
             $time, 1e6 / U_PS, 1e6 / H_PS, gbs_r, gbs_w, cap);
    if (rd && gbs_r < 0.97 * cap) begin errors++; $error("read bandwidth below 97%% of %0.2f", cap); end
    if (wr && gbs_w < 0.97 * cap) begin errors++; $error("write bandwidth below 97%% of %0.2f", cap); end
    uar_q.delete(); uaw_q.delete(); uw_q.delete();
  endtask

  // ---- quiesce / terminate helpers ----
  function automatic bit nmu_idle();
    return aw_q.size() == 0 && ar_q.size() == 0 && nmu_b_pending.size() == 0 &&
           wbuf_q.size() == 0 && wb == 0 && rb == 0 && !m_awvalid && !m_wvalid && !m_arvalid &&
           !m_bvalid && !m_rvalid;
  endfunction

  task automatic wait_h_drained(int timeout_us);
    longint t_end = $time + longint'(timeout_us) * 1000000;
    while (!(h_drained && nmu_idle())) begin
      @(posedge h_clk);
      if ($time > t_end) begin
        $display("aw_q=%0d ar_q=%0d b_pend=%0d wbuf=%0d wb=%0d rb=%0d h_aw_out=%0d h_ar_out=%0d wlq_rvalid=%0d",
                 aw_q.size(), ar_q.size(), nmu_b_pending.size(), wbuf_q.size(), wb, rb,
                 dut.h_aw_out, dut.h_ar_out, dut.wlq_rvalid);
        $fatal(1, "NMU side did not drain");
      end
    end
  endtask

  // Forget everything the master had in flight (a new RM starts from scratch).
  task automatic master_reset();
    uaw_q.delete(); uw_q.delete(); uar_q.delete(); ur_q.delete();
    uwb = 0; urb = 0; u_b_left = 0; w_stall = 0;
  endtask

  // FORCE, wait for the NMU side to drain, reset the FIFOs, release: the sequence VRT runs
  // around a partial load.
  task automatic terminate_and_reset(bit with_garbage);
    c_force = 1;
    repeat (20) @(posedge c_clk);
    if (with_garbage) garbage = 1;
    wait_h_drained(200);
    if (!h_forced) begin errors++; $error("HBM side not forced"); end
    $display("[%0t] NMU side drained and idle under FORCE", $time);
    repeat (200) @(posedge c_clk);     // a partial load takes a while; garbage keeps toggling
    c_fifo_rst = 1;
    repeat (20) @(posedge c_clk);
    garbage = 0;
    master_reset();
    s_awvalid = 0; s_wvalid = 0; s_arvalid = 0;
    c_fifo_rst = 0;
    repeat (20) @(posedge c_clk);
    c_force = 0;
    repeat (20) @(posedge c_clk);
    if (!nmu_idle()) begin errors++; $error("NMU side not idle after the reset"); end
  endtask

  task automatic post_check(longint base);
    // Fresh traffic after the reset must work and read back correctly. Use an untouched range.
    for (int i = 0; i < N / 4; i++) queue_write(rand_burst(base, 1 << 20, 1));
    wait_idle(2000);
    for (int i = 0; i < N / 4; i++) uar_q.push_back(rand_burst(base, 1 << 20, 1));
    wait_idle(2000);
  endtask

  task automatic test_force();
    longint base = 64'h40_1000_0000;
    $display("[%0t] force: the master stops in the middle of write bursts", $time);
    for (int i = 0; i < 40; i++) begin
      ubst_t b; b.size = 5; b.len = 127; b.addr = base + longint'(i) * 4096;
      queue_write(b);
      b.addr = b.addr + (64'd8 << 20);
      uar_q.push_back(b);
    end
    repeat (300) @(posedge u_clk);
    w_stall = 1;
    while (dut.h_aw_out == 0 || dut.wlq_rvalid == 0) @(posedge h_clk);
    repeat (500) @(posedge u_clk);
    $display("[%0t] stalled: %0d writes and %0d reads in the NMU, W burst at beat %0d", $time,
             dut.h_aw_out, dut.h_ar_out, dut.h_wcnt);
    terminate_and_reset(0);
    post_check(base + (64'd16 << 20));
  endtask

  task automatic test_swap();
    longint base = 64'h40_2000_0000;
    $display("[%0t] swap: partial load in the middle of random traffic", $time);
    for (int i = 0; i < N; i++) begin
      queue_write(rand_burst(base, 1 << 20, 1));
      uar_q.push_back(rand_burst(base + (1 << 20), 1 << 20, 1));
    end
    repeat ($urandom_range(500, 5000)) @(posedge u_clk);
    strict = 0;
    terminate_and_reset(1);
    strict = 1;
    post_check(base + (64'd16 << 20));
  endtask

  task automatic test_noforce();
    longint base = 64'h40_3000_0000;
    $display("[%0t] noforce: half-loaded RM without FORCE (old host software)", $time);
    strict = 0;
    garbage = 1;
    repeat (20000) @(posedge u_clk);
    // The garbage may have left write bursts without data; FORCE completes them. The garbage
    // RM stays in place until the FIFO reset, as it would until the next partial load.
    terminate_and_reset(0);
    strict = 1;
    post_check(base);
  endtask

  task automatic test_unlock();
    longint base = 64'h40_4000_0000;
    $display("[%0t] unlock: the boundary clock stops in the middle of traffic", $time);
    for (int i = 0; i < N; i++) begin
      queue_write(rand_burst(base, 1 << 20, 1));
      uar_q.push_back(rand_burst(base + (1 << 20), 1 << 20, 1));
    end
    repeat ($urandom_range(500, 3000)) @(posedge u_clk);
    u_locked = 0;
    #($urandom_range(0, U_PS));
    u_run = 0;
    wait_h_drained(200);
    $display("[%0t] NMU side drained with the boundary clock stopped", $time);
    #(100 * U_PS);
    u_rstn = 0;
    u_run = 1;
    repeat (16) @(posedge u_clk);
    master_reset();
    s_awvalid = 0; s_wvalid = 0; s_arvalid = 0;
    u_locked = 1;
    repeat (16) @(posedge u_clk);
    u_rstn = 1;
    repeat (50) @(posedge u_clk);
    post_check(base + (64'd16 << 20));
  endtask

  task automatic test_block();
    longint base = 64'h40_5000_0000;
    int n_aw;
    $display("[%0t] block: graceful quiesce", $time);
    for (int i = 0; i < N; i++) begin
      queue_write(rand_burst(base, 1 << 20, 1));
      uar_q.push_back(rand_burst(base + (1 << 20), 1 << 20, 1));
    end
    repeat ($urandom_range(500, 3000)) @(posedge u_clk);
    c_block = 1;
    repeat (20) @(posedge c_clk);
    n_aw = uaw_q.size();
    while (!u_drained) @(posedge u_clk);
    repeat (1000) @(posedge u_clk);
    if (!u_drained || !h_drained) begin errors++; $error("not drained under BLOCK"); end
    if (uaw_q.size() < n_aw - 1) begin errors++; $error("AW accepted under BLOCK"); end
    $display("[%0t] drained under BLOCK with %0d writes and %0d reads still queued", $time,
             uaw_q.size(), uar_q.size());
    c_block = 0;
    wait_idle(4000);
  endtask

  initial begin
    s_awvalid = 0; s_wvalid = 0; s_arvalid = 0; s_bready = 0; s_rready = 0;
    #100000;
    h_rstn = 1; u_rstn = 1;
    wait_u(50);
    case (TEST)
      "data":   test_data();
      "bw_rd":  test_bw(1, 0);
      "bw_wr":  test_bw(0, 1);
      "bw_mix": test_bw(1, 1);
      "force":  test_force();
      "swap":   test_swap();
      "noforce": test_noforce();
      "unlock": test_unlock();
      "block":  test_block();
      "stall":  test_stall();
      default:  $fatal(1, "unknown TEST %s", TEST);
    endcase
    if (TEST != "bw_rd" && TEST != "bw_wr" && TEST != "bw_mix") begin
      if (!u_drained || !h_drained) begin errors++; $error("not drained at the end"); end
      if (m_awvalid || m_wvalid || m_arvalid) begin errors++; $error("NMU side not idle"); end
    end
    $display("RESULT %s errors=%0d nmu_w_beats=%0d nmu_r_beats=%0d", errors ? "FAIL" : "PASS",
             errors, nmu_w_beats, nmu_r_beats);
    $finish;
  end
endmodule
