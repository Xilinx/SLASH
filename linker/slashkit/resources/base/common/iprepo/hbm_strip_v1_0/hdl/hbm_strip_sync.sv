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

// Per-port control and reset synchronisers, so every port has its own local copies and no control
// or reset net has to cross the strip at speed. The two resets are treated as asynchronous here
// (XPM synchronisers, untimed in), so the reset blocks that drive them never have to reach all 64
// ports within one cycle.
module hbm_strip_sync (
  input  logic u_clk,
  input  logic u_rstn,        // boundary-clock reset (from the boundary clock's reset block)
  input  logic h_clk,
  input  logic h_rstn,        // power-on reset (from the HBM clock's reset block)
  input  logic u_locked,      // asynchronous
  input  logic c_block,       // control clock, quasi-static
  input  logic c_force,
  input  logic c_fifo_rst,
  output logic u_rst,
  output logic u_block,
  output logic u_force,
  output logic h_rst,
  output logic h_fifo_rst,
  output logic h_force
);
  logic [3:0] us;
  logic [3:0] hs;

  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(4)) u_su (
    .src_clk(1'b0), .src_in({!u_rstn, c_fifo_rst, c_force, c_block}), .dest_clk(u_clk), .dest_out(us));
  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(4)) u_sh (
    .src_clk(1'b0), .src_in({!h_rstn, u_locked, c_fifo_rst, c_force}), .dest_clk(h_clk), .dest_out(hs));

  always_ff @(posedge u_clk) begin
    u_rst   <= us[3] || us[2];
    u_block <= us[0];
    u_force <= us[1];
  end

  always_ff @(posedge h_clk) begin
    h_rst      <= hs[3];
    h_fifo_rst <= hs[3] || hs[1] || !hs[2];
    h_force    <= hs[0] || !hs[2];
  end
endmodule
