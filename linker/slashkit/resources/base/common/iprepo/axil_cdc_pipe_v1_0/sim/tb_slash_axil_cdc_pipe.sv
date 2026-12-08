// Randomised test of slash_axil_cdc_pipe: an AXI4-Lite master on the control clock (s side) and a
// slave on the user clock (m side), random valids and readies on both. Every write and read must
// arrive in order and unchanged, every response must come back in order, and every output must hold
// valid and payload until taken. Plusargs: S_PS / M_PS = half periods in ps, PV / PR = percentage of
// cycles with valid / ready, N = transactions. STAGES is a parameter.
`timescale 1ps/1ps
module tb;
  parameter integer STAGES = 3;
  localparam integer AW = 12, DW = 32;

  integer s_ps, m_ps, pv, pr, n, errors = 0;
  logic s_clk = 0, m_clk = 0, s_rstn = 0, m_rstn = 0;
  initial begin
    if (!$value$plusargs("S_PS=%d", s_ps)) s_ps = 5000;
    if (!$value$plusargs("M_PS=%d", m_ps)) m_ps = 1250;
    forever #(s_ps) s_clk = ~s_clk;
  end
  initial begin #(17); forever #(m_ps) m_clk = ~m_clk; end
  function automatic bit chance(input integer pct); chance = ($urandom % 100) < pct; endfunction

  logic [AW-1:0] s_awaddr;  logic [2:0] s_awprot; logic s_awvalid; wire s_awready;
  logic [DW-1:0] s_wdata;   logic [3:0] s_wstrb;  logic s_wvalid;  wire s_wready;
  wire  [1:0]    s_bresp;   wire s_bvalid;        logic s_bready;
  logic [AW-1:0] s_araddr;  logic [2:0] s_arprot; logic s_arvalid; wire s_arready;
  wire  [DW-1:0] s_rdata;   wire [1:0] s_rresp;   wire s_rvalid;   logic s_rready;
  wire  [AW-1:0] m_awaddr;  wire [2:0] m_awprot;  wire m_awvalid;  logic m_awready;
  wire  [DW-1:0] m_wdata;   wire [3:0] m_wstrb;   wire m_wvalid;   logic m_wready;
  logic [1:0]    m_bresp;   logic m_bvalid;       wire m_bready;
  wire  [AW-1:0] m_araddr;  wire [2:0] m_arprot;  wire m_arvalid;  logic m_arready;
  logic [DW-1:0] m_rdata;   logic [1:0] m_rresp;  logic m_rvalid;  wire m_rready;

  slash_axil_cdc_pipe #(.ADDR_WIDTH(AW), .DATA_WIDTH(DW), .STAGES(STAGES)) dut (
    .s_aclk(s_clk), .s_aresetn(s_rstn), .m_aclk(m_clk), .m_aresetn(m_rstn),
    .s_axi_awaddr(s_awaddr), .s_axi_awprot(s_awprot), .s_axi_awvalid(s_awvalid), .s_axi_awready(s_awready),
    .s_axi_wdata(s_wdata), .s_axi_wstrb(s_wstrb), .s_axi_wvalid(s_wvalid), .s_axi_wready(s_wready),
    .s_axi_bresp(s_bresp), .s_axi_bvalid(s_bvalid), .s_axi_bready(s_bready),
    .s_axi_araddr(s_araddr), .s_axi_arprot(s_arprot), .s_axi_arvalid(s_arvalid), .s_axi_arready(s_arready),
    .s_axi_rdata(s_rdata), .s_axi_rresp(s_rresp), .s_axi_rvalid(s_rvalid), .s_axi_rready(s_rready),
    .m_axi_awaddr(m_awaddr), .m_axi_awprot(m_awprot), .m_axi_awvalid(m_awvalid), .m_axi_awready(m_awready),
    .m_axi_wdata(m_wdata), .m_axi_wstrb(m_wstrb), .m_axi_wvalid(m_wvalid), .m_axi_wready(m_wready),
    .m_axi_bresp(m_bresp), .m_axi_bvalid(m_bvalid), .m_axi_bready(m_bready),
    .m_axi_araddr(m_araddr), .m_axi_arprot(m_arprot), .m_axi_arvalid(m_arvalid), .m_axi_arready(m_arready),
    .m_axi_rdata(m_rdata), .m_axi_rresp(m_rresp), .m_axi_rvalid(m_rvalid), .m_axi_rready(m_rready));

  function automatic [AW+2:0] aw_of(input integer k); aw_of = {k[2:0], k[AW-1:0] ^ 12'h5a5}; endfunction
  function automatic [DW+3:0] w_of (input integer k); w_of  = {k[3:0] ^ 4'h9, k * 32'h9e3779b1}; endfunction
  function automatic [1:0]    b_of (input integer k); b_of  = k[1:0] ^ k[3:2]; endfunction
  function automatic [AW+2:0] ar_of(input integer k); ar_of = {k[5:3], k[AW-1:0] ^ 12'h3c3}; endfunction
  function automatic [DW+1:0] r_of (input integer k); r_of  = {k[2:1], k * 32'h85ebca6b + 7}; endfunction

  integer aw_tx = 0, w_tx = 0, ar_tx = 0, aw_rx = 0, w_rx = 0, ar_rx = 0;
  integer b_tx = 0, r_tx = 0, b_rx = 0, r_rx = 0;

  // master, control clock
  always @(posedge s_clk) begin
    if (!s_rstn) begin
      s_awvalid <= 0; s_wvalid <= 0; s_arvalid <= 0; s_bready <= 0; s_rready <= 0;
    end else begin
      if (s_awvalid && s_awready) aw_tx = aw_tx + 1;
      if (!(s_awvalid && !s_awready)) begin s_awvalid <= aw_tx < n && chance(pv); {s_awprot, s_awaddr} <= aw_of(aw_tx); end
      if (s_wvalid && s_wready) w_tx = w_tx + 1;
      if (!(s_wvalid && !s_wready)) begin s_wvalid <= w_tx < n && chance(pv); {s_wstrb, s_wdata} <= w_of(w_tx); end
      if (s_arvalid && s_arready) ar_tx = ar_tx + 1;
      if (!(s_arvalid && !s_arready)) begin s_arvalid <= ar_tx < n && chance(pv); {s_arprot, s_araddr} <= ar_of(ar_tx); end
      if (s_bvalid && s_bready) begin
        if (s_bresp !== b_of(b_rx)) begin errors++; $display("ERR B %0d: %h", b_rx, s_bresp); end
        b_rx = b_rx + 1;
      end
      if (s_rvalid && s_rready) begin
        if ({s_rresp, s_rdata} !== r_of(r_rx)) begin errors++; $display("ERR R %0d: %h", r_rx, {s_rresp, s_rdata}); end
        r_rx = r_rx + 1;
      end
      s_bready <= chance(pr);
      s_rready <= chance(pr);
    end
  end

  // slave, user clock
  always @(posedge m_clk) begin
    if (!m_rstn) begin
      m_awready <= 0; m_wready <= 0; m_arready <= 0; m_bvalid <= 0; m_rvalid <= 0;
    end else begin
      if (m_awvalid && m_awready) begin
        if ({m_awprot, m_awaddr} !== aw_of(aw_rx)) begin errors++; $display("ERR AW %0d: %h", aw_rx, {m_awprot, m_awaddr}); end
        aw_rx = aw_rx + 1;
      end
      if (m_wvalid && m_wready) begin
        if ({m_wstrb, m_wdata} !== w_of(w_rx)) begin errors++; $display("ERR W %0d: %h", w_rx, {m_wstrb, m_wdata}); end
        w_rx = w_rx + 1;
      end
      if (m_arvalid && m_arready) begin
        if ({m_arprot, m_araddr} !== ar_of(ar_rx)) begin errors++; $display("ERR AR %0d: %h", ar_rx, {m_arprot, m_araddr}); end
        ar_rx = ar_rx + 1;
      end
      m_awready <= chance(pr); m_wready <= chance(pr); m_arready <= chance(pr);
      if (m_bvalid && m_bready) b_tx = b_tx + 1;
      if (!(m_bvalid && !m_bready)) begin
        m_bvalid <= (b_tx < ((aw_rx < w_rx) ? aw_rx : w_rx)) && chance(pv);
        m_bresp <= b_of(b_tx);
      end
      if (m_rvalid && m_rready) r_tx = r_tx + 1;
      if (!(m_rvalid && !m_rready)) begin
        m_rvalid <= (r_tx < ar_rx) && chance(pv);
        {m_rresp, m_rdata} <= r_of(r_tx);
      end
    end
  end

  // outputs hold valid and payload until taken (checked in their own clock domain)
  logic [AW+3:0] p_aw, p_ar; logic [DW+4:0] p_w; logic [2:0] p_b; logic [DW+2:0] p_r;
  logic q_awr, q_arr, q_wr, q_br, q_rr;
  always @(posedge m_clk) if (m_rstn) begin
    if (p_aw[AW+3] && !q_awr && {m_awvalid, m_awprot, m_awaddr} !== p_aw) begin errors++; $display("ERR AW not held"); end
    if (p_ar[AW+3] && !q_arr && {m_arvalid, m_arprot, m_araddr} !== p_ar) begin errors++; $display("ERR AR not held"); end
    if (p_w[DW+4]  && !q_wr  && {m_wvalid, m_wstrb, m_wdata} !== p_w)    begin errors++; $display("ERR W not held"); end
    p_aw <= {m_awvalid, m_awprot, m_awaddr}; p_ar <= {m_arvalid, m_arprot, m_araddr}; p_w <= {m_wvalid, m_wstrb, m_wdata};
    q_awr <= m_awready; q_arr <= m_arready; q_wr <= m_wready;
  end else begin p_aw <= 0; p_ar <= 0; p_w <= 0; end
  always @(posedge s_clk) if (s_rstn) begin
    if (p_b[2]    && !q_br && {s_bvalid, s_bresp} !== p_b)          begin errors++; $display("ERR B not held"); end
    if (p_r[DW+2] && !q_rr && {s_rvalid, s_rresp, s_rdata} !== p_r) begin errors++; $display("ERR R not held"); end
    p_b <= {s_bvalid, s_bresp}; p_r <= {s_rvalid, s_rresp, s_rdata};
    q_br <= s_bready; q_rr <= s_rready;
  end else begin p_b <= 0; p_r <= 0; end

  initial begin
    if (!$value$plusargs("PV=%d", pv)) pv = 70;
    if (!$value$plusargs("PR=%d", pr)) pr = 70;
    if (!$value$plusargs("N=%d", n)) n = 300;
    #(200000);
    s_rstn = 1; m_rstn = 1;
    fork
      begin wait (b_rx == n && r_rx == n); end
      begin #(400000000); errors++; $display("ERR timeout: aw %0d/%0d w %0d/%0d ar %0d/%0d b %0d r %0d", aw_tx, aw_rx, w_tx, w_rx, ar_tx, ar_rx, b_rx, r_rx); end
    join_any
    #(200000);
    if (s_bvalid || s_rvalid || m_awvalid || m_wvalid || m_arvalid) begin errors++; $display("ERR beats left over"); end
    $display("STAGES=%0d S_PS=%0d M_PS=%0d PV=%0d PR=%0d: %0d transactions", STAGES, s_ps, m_ps, pv, pr, n);
    $display("RESULT %s", errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
