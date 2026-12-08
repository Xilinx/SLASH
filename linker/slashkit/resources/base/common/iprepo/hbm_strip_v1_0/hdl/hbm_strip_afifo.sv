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

// 32-entry asynchronous FIFO in distributed RAM (RAM32M16 on Versal).
//
// Write side: the RAM is written at the write pointer on every cycle the FIFO is not full, whether
// or not there is a push. din therefore goes straight to the RAM data inputs, the write enable
// comes from a register, and only the pointer increment depends on push. That slot is never
// visible to the reader until the pointer moves past it. push is legal only while wready is high;
// wready drops when SLACK or fewer entries are free, for writers that react to it late.
//
// With WL > 0 the entry is stored as two banks, din[WL-1:0] and din[W-1:WL], and wen[0] / wen[1]
// gate their writes. A writer can then fill an entry over several cycles (one bank per cycle) and
// push on the last one. With WL = 0, wen[0] gates the whole entry and wen[1] is ignored.
//
// Read side, RAW = 0: first-word-fall-through with an output register (bnd_q). rready reaches the
// output register enable and the read pointer increment through one LUT, so it may come from a far
// pin. rvis is a registered copy of rvalid that reads 0 while rhide was high at the last clock edge;
// while it does, entries are popped without waiting for rready. rtake reports a pop. The output
// registers are named bnd_* so that the floorplan can put them at the strip's edge.
//
// Read side, RAW = 1: no output register. rdata is the RAM read at the read pointer and rvalid is a
// register. The entry is popped when rpop_a || (rpop_b && rlate) (legal only while rvalid is high);
// rready is unused. rpop_a and rpop_b must come from registers through logic of any depth; rlate
// may come from a far pin and only reaches the pointer enable and the rvalid register through one
// LUT. The reader loads rdata into its own register. rvalid may lag the write side by one extra
// cycle; it never runs ahead of it.
//
// The path from the RAM write clock to whatever register loads the data on the read clock is a
// clock crossing. The data has been stable for at least SYNC read-clock cycles when it is loaded;
// the IP XDC puts a datapath-only max delay on every path that starts at the RAM. Pointers cross
// through xpm_cdc_gray.
module hbm_strip_afifo #(
  parameter int W     = 32,
  parameter int WL    = 0,
  parameter int SLACK = 0,
  parameter int SYNC  = 3,
  parameter bit RAW   = 1'b0
) (
  input  logic         wclk,
  input  logic         wrst,
  input  logic         push,
  input  logic [W-1:0] din,
  input  logic [1:0]   wen,
  output logic         wready,
  output logic         wfull,
  input  logic         rclk,
  input  logic         rrst,
  output logic         rvalid,
  output logic [W-1:0] rdata,
  input  logic         rready,
  input  logic         rhide,
  output logic         rvis,
  output logic         rtake,
  input  logic         rpop_a,
  input  logic         rpop_b,
  input  logic         rlate
);
  localparam int AW = 5;
  localparam int D  = 1 << AW;

  logic [AW:0] wptr = '0, rptr = '0;
  logic [AW:0] rptr_w, wptr_r;
  logic [W-1:0] rmem;

  // ---------------- RAM ----------------
  if (WL > 0) begin : g_split
    (* ram_style = "distributed" *) logic [WL-1:0]   mem_lo [D];
    (* ram_style = "distributed" *) logic [W-WL-1:0] mem_hi [D];
    always_ff @(posedge wclk) begin
      if (!wfull && wen[0]) mem_lo[wptr[AW-1:0]] <= din[WL-1:0];
      if (!wfull && wen[1]) mem_hi[wptr[AW-1:0]] <= din[W-1:WL];
    end
    assign rmem = {mem_hi[rptr[AW-1:0]], mem_lo[rptr[AW-1:0]]};
  end else begin : g_one
    (* ram_style = "distributed" *) logic [W-1:0] mem [D];
    always_ff @(posedge wclk) begin
      if (!wfull && wen[0]) mem[wptr[AW-1:0]] <= din;
    end
    assign rmem = mem[rptr[AW-1:0]];
  end

  // ---------------- write side ----------------
  wire [AW:0] wptr_n = wptr + {{AW{1'b0}}, push};
  wire [AW:0] used_n = wptr_n - rptr_w;

  always_ff @(posedge wclk) begin
    if (wrst) begin
      wptr   <= '0;
      wfull  <= 1'b1;
      wready <= 1'b0;
    end else begin
      wptr   <= wptr_n;
      wfull  <= (used_n >= (AW+1)'(D));
      wready <= (used_n <  (AW+1)'(D - SLACK));
    end
  end

  xpm_cdc_gray #(
    .DEST_SYNC_FF(SYNC), .INIT_SYNC_FF(1), .REG_OUTPUT(1),
    .SIM_ASSERT_CHK(0), .SIM_LOSSLESS_GRAY_CHK(0), .WIDTH(AW+1)
  ) u_w2r (
    .src_clk(wclk), .src_in_bin(wptr), .dest_clk(rclk), .dest_out_bin(wptr_r)
  );

  // ---------------- read side ----------------
  if (RAW) begin : g_raw
    // Next rvalid: the pointer after this cycle's pop compared with the synchronised write pointer
    // of this cycle (one cycle late on new entries, exact on pops). Both outcomes are computed from
    // registers, so rready, which may come from a far pin, only selects between them.
    wire [AW:0] rptr_p1 = rptr + 1'b1;
    (* keep = "true" *) wire av_keep = (wptr_r != rptr);
    (* keep = "true" *) wire av_pop  = (wptr_r != rptr_p1);
    wire pop = rpop_a || (rpop_b && rlate);
    always_ff @(posedge rclk) begin
      if (rrst) begin
        rptr   <= '0;
        rvalid <= 1'b0;
      end else begin
        if (pop) rptr <= rptr_p1;
        rvalid <= pop ? av_pop : av_keep;
      end
    end
    assign rdata = rmem;
    assign rvis  = 1'b0;
    assign rtake = 1'b0;
  end else begin : g_reg
    logic         bnd_hide;
    logic         bnd_vis;
    logic [W-1:0] bnd_q;
    wire avail = (wptr_r != rptr);
    wire take  = bnd_hide || rready;
    wire qfree = !rvalid || take;
    (* max_fanout = 40 *) wire load = avail && qfree;
    wire nvalid = qfree ? avail : rvalid;
    always_ff @(posedge rclk) begin
      if (load) bnd_q <= rmem;
    end
    always_ff @(posedge rclk) begin
      if (rrst) begin
        rptr     <= '0;
        rvalid   <= 1'b0;
        bnd_vis  <= 1'b0;
        bnd_hide <= 1'b1;
      end else begin
        rvalid   <= nvalid;
        bnd_vis  <= nvalid && !rhide;
        bnd_hide <= rhide;
        if (load) rptr <= rptr + 1'b1;
      end
    end
    assign rdata = bnd_q;
    assign rvis  = bnd_vis;
    assign rtake = rvalid && take;
  end

  xpm_cdc_gray #(
    .DEST_SYNC_FF(SYNC), .INIT_SYNC_FF(1), .REG_OUTPUT(1),
    .SIM_ASSERT_CHK(0), .SIM_LOSSLESS_GRAY_CHK(0), .WIDTH(AW+1)
  ) u_r2w (
    .src_clk(rclk), .src_in_bin(rptr), .dest_clk(wclk), .dest_out_bin(rptr_w)
  );

  // synthesis translate_off
  always @(posedge wclk) if (!wrst && push && wfull)
    $error("%m: push while full");
  if (RAW) begin : g_chk
    always @(posedge rclk) if (!rrst && (rpop_a || (rpop_b && rlate)) && !rvalid)
      $error("%m: pop while empty");
  end
  // synthesis translate_on
endmodule
