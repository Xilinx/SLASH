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

// Control and status registers of the HBM strip (AXI4-Lite, 32-bit, control clock).
//
//   0x00 CTRL        rw  [0] BLOCK     no new AW/AR from the user region; W, B and R still flow
//                        [1] FORCE     ignore the user region; the HBM side finishes what the NMUs
//                                      hold (W filled with WSTRB = 0, B and R dropped)
//                        [2] FIFO_RST  reset the CDC FIFOs and the boundary side; set only with FORCE
//                        [3] RGN_RST   hold the user region in reset
//                        BLOCK and FORCE also go to the user region's own NoC ports (user_block,
//                        user_force), whose terminators work the same way
//   0x04 STATUS      ro  [0] every port drained on the boundary side (all responses delivered)
//                        [1] every port drained on the HBM side (no transaction in any NMU)
//                        [2] every port forced on the HBM side
//                        [3] HBM clock locked        [4] boundary clock locked
//                        [5] the user region's NoC ports drained (region_drained)
//                        [6] some port stalled (0x28/0x2C)
//   0x08 ID          ro  0x48425354
//   0x0C CONFIG      ro  [7:0] ports, [15:8] boundary bytes per beat, [23:16] NMU bytes per beat,
//                        [31:24] register set: 1 = RGN_RST, region_drained and stall detection
//   0x10/0x14        ro  boundary-side drained, ports 0-31 / 32-63
//   0x18/0x1C        ro  HBM-side drained, ports 0-31 / 32-63
//   0x20/0x24        ro  HBM-side forced, ports 0-31 / 32-63
//   0x28/0x2C        ro  HBM-side stalled, ports 0-31 / 32-63
module hbm_strip_ctrl #(
  parameter int N = 64
) (
  input  logic          c_clk,
  input  logic          c_rstn,
  input  logic [15:0]   s_axil_awaddr,
  input  logic          s_axil_awvalid,
  output logic          s_axil_awready,
  input  logic [31:0]   s_axil_wdata,
  input  logic [3:0]    s_axil_wstrb,
  input  logic          s_axil_wvalid,
  output logic          s_axil_wready,
  output logic [1:0]    s_axil_bresp,
  output logic          s_axil_bvalid,
  input  logic          s_axil_bready,
  input  logic [15:0]   s_axil_araddr,
  input  logic          s_axil_arvalid,
  output logic          s_axil_arready,
  output logic [31:0]   s_axil_rdata,
  output logic [1:0]    s_axil_rresp,
  output logic          s_axil_rvalid,
  input  logic          s_axil_rready,

  output logic          ctrl_block,
  output logic          ctrl_force,
  output logic          ctrl_fifo_rst,
  output logic          ctrl_region_rst,
  input  logic          region_drained, // asynchronous, from the user region
  input  logic [N-1:0]  st_u_drained,   // user clock
  input  logic [N-1:0]  st_h_drained,   // HBM clock
  input  logic [N-1:0]  st_h_forced,    // HBM clock
  input  logic [N-1:0]  st_h_stalled,   // HBM clock
  input  logic          h_locked,       // asynchronous
  input  logic          u_locked        // asynchronous
);
  localparam logic [31:0] ID = 32'h4842_5354;

  logic [63:0] ud, hd, hf, hs;
  logic [1:0]  lk;
  logic        rd;

  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(N)) u_sud (
    .src_clk(1'b0), .src_in(st_u_drained), .dest_clk(c_clk), .dest_out(ud[N-1:0]));
  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(N)) u_shd (
    .src_clk(1'b0), .src_in(st_h_drained), .dest_clk(c_clk), .dest_out(hd[N-1:0]));
  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(N)) u_shf (
    .src_clk(1'b0), .src_in(st_h_forced), .dest_clk(c_clk), .dest_out(hf[N-1:0]));
  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(N)) u_shs (
    .src_clk(1'b0), .src_in(st_h_stalled), .dest_clk(c_clk), .dest_out(hs[N-1:0]));
  xpm_cdc_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0)) u_srd (
    .src_clk(1'b0), .src_in(region_drained), .dest_clk(c_clk), .dest_out(rd));
  xpm_cdc_array_single #(.DEST_SYNC_FF(3), .SRC_INPUT_REG(0), .WIDTH(2)) u_slk (
    .src_clk(1'b0), .src_in({u_locked, h_locked}), .dest_clk(c_clk), .dest_out(lk));

  generate if (N < 64) begin : g_pad
    assign ud[63:N] = '1;
    assign hd[63:N] = '1;
    assign hf[63:N] = '1;
    assign hs[63:N] = '0;
  end endgenerate

  // ---- write channel: accept AW and W together ----
  wire wr = s_axil_awvalid && s_axil_wvalid && !s_axil_bvalid;
  assign s_axil_awready = wr;
  assign s_axil_wready  = wr;
  assign s_axil_bresp   = 2'b00;

  always_ff @(posedge c_clk) begin
    if (!c_rstn) begin
      s_axil_bvalid <= 1'b0;
      ctrl_block    <= 1'b0;
      ctrl_force    <= 1'b0;
      ctrl_fifo_rst <= 1'b0;
      ctrl_region_rst <= 1'b0;
    end else begin
      if (wr) begin
        s_axil_bvalid <= 1'b1;
        if (s_axil_awaddr[15:2] == 14'h0 && s_axil_wstrb[0]) begin
          ctrl_block    <= s_axil_wdata[0];
          ctrl_force    <= s_axil_wdata[1];
          ctrl_fifo_rst <= s_axil_wdata[2];
          ctrl_region_rst <= s_axil_wdata[3];
        end
      end else if (s_axil_bready) begin
        s_axil_bvalid <= 1'b0;
      end
    end
  end

  // ---- read channel ----
  assign s_axil_arready = !s_axil_rvalid;
  assign s_axil_rresp   = 2'b00;

  always_ff @(posedge c_clk) begin
    if (!c_rstn) begin
      s_axil_rvalid <= 1'b0;
      s_axil_rdata  <= '0;
    end else if (s_axil_arvalid && s_axil_arready) begin
      s_axil_rvalid <= 1'b1;
      case (s_axil_araddr[7:2])
        6'h00: s_axil_rdata <= {28'd0, ctrl_region_rst, ctrl_fifo_rst, ctrl_force, ctrl_block};
        6'h01: s_axil_rdata <= {25'd0, |hs, rd, lk[1], lk[0], &hf, &hd, &ud};
        6'h02: s_axil_rdata <= ID;
        6'h03: s_axil_rdata <= {8'd1, 8'd32, 8'd32, 8'(N)};
        6'h04: s_axil_rdata <= ud[31:0];
        6'h05: s_axil_rdata <= ud[63:32];
        6'h06: s_axil_rdata <= hd[31:0];
        6'h07: s_axil_rdata <= hd[63:32];
        6'h08: s_axil_rdata <= hf[31:0];
        6'h09: s_axil_rdata <= hf[63:32];
        6'h0A: s_axil_rdata <= hs[31:0];
        6'h0B: s_axil_rdata <= hs[63:32];
        default: s_axil_rdata <= '0;
      endcase
    end else if (s_axil_rready) begin
      s_axil_rvalid <= 1'b0;
    end
  end
endmodule
