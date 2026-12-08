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

// Small synchronous FIFO in distributed RAM, first-word-fall-through, registered wready.
// Same write-always scheme as hbm_strip_afifo. Used for the per-port burst bookkeeping.
//
// push = push_a || (push_b && push_late) and rready = rd_a || (rd_b && rd_late). The _a and _b
// terms must come from registers; the _late inputs may come from far pins and reach the pointer
// and output-register enables through one LUT.
module hbm_strip_sfifo #(
  parameter int W  = 8,
  parameter int AW = 5
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         push_a,
  input  logic         push_b,
  input  logic         push_late,
  input  logic [W-1:0] din,
  output logic         wready,
  output logic         rvalid,
  output logic [W-1:0] rdata,
  input  logic         rd_a,
  input  logic         rd_b,
  input  logic         rd_late
);
  localparam int D = 1 << AW;

  (* ram_style = "distributed" *) logic [W-1:0] mem [D];
  logic [AW:0] wptr, rptr;
  logic        full;

  // avail and the three possible next fill states come from registers only; push and rready may
  // come from a far pin and only select between them. avail (wptr != rptr) is itself a register:
  // after this cycle the FIFO holds something if a word comes in, or if one goes out and at
  // least two were there (a load implies avail).
  logic avail;
  (* keep = "true" *) wire u_ge2 = ((wptr - rptr) >= (AW+1)'(2));
  (* keep = "true" *) wire ld_a   = avail && (!rvalid || rd_a);
  (* keep = "true" *) wire ld_b   = avail && rd_b;
  (* keep = "true" *) wire qf_a   = !rvalid || rd_a;
  wire        push   = push_a || (push_b && push_late);
  wire        qfree  = qf_a || (rd_b && rd_late);
  wire        load   = ld_a || (ld_b && rd_late);
  wire [AW:0] used   = wptr - rptr;
  (* keep = "true" *) wire f_inc  = (used >= (AW+1)'(D - 1));   // full after a push without a pop
  (* keep = "true" *) wire f_same = (used >= (AW+1)'(D));       // full when push and pop cancel or neither
  wire        full_n = (push && !load) ? f_inc : (push == load) ? f_same : 1'b0;

  always_ff @(posedge clk) begin
    if (!full) mem[wptr[AW-1:0]] <= din;
    if (load)  rdata <= mem[rptr[AW-1:0]];
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      wptr   <= '0;
      rptr   <= '0;
      rvalid <= 1'b0;
      avail  <= 1'b0;
      full   <= 1'b1;
      wready <= 1'b0;
    end else begin
      if (push)  wptr <= wptr + 1'b1;
      if (load)  rptr <= rptr + 1'b1;
      avail  <= push || (load ? u_ge2 : avail);
      if (qfree) rvalid <= avail;
      full   <= full_n;
      wready <= !full_n;
    end
  end

  // synthesis translate_off
  always @(posedge clk) if (!rst && push && full) $error("%m: push while full");
  always @(posedge clk) if (!rst && avail != (wptr != rptr)) $error("%m: avail out of step");
  // synthesis translate_on
endmodule
