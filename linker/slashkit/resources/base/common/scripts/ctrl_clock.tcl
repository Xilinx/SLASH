# ##################################################################################################
#  The MIT License (MIT)
#  Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
#
#  Permission is hereby granted, free of charge, to any person obtaining a copy of this software
#  and associated documentation files (the "Software"), to deal in the Software without restriction,
#  including without limitation the rights to use, copy, modify, merge, publish, distribute,
#  sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
#  furnished to do so, subject to the following conditions:
#
#  The above copyright notice and this permission notice shall be included in all copies or
#  substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
# NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
# DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
# ##################################################################################################
#
# The user region's control path on a fixed clock of its own (ctrl_clk, the static's pl0_ref_clk,
# 100 MHz). The host reaches the kernels' control registers through axi_noc_0's NoC port and the
# AXI-Lite SmartConnects behind it; that path crosses the region (and SLRs) to wherever a kernel is.
# On the user clock it limits the user clock itself: a single-cycle SLR crossing does not close
# above ~365 MHz on this device. On ctrl_clk it closes with room to spare at any user clock; the
# crossing into the user clock happens next to each kernel (the linker's axil_cdc_pipe, or here
# smartconnect_0's own clock converter).
#
# Called from create_root_design in slash_base.tcl, before the lite trim and validate_bd_design:
#   - a ctrl_clk port (100 MHz) and rst_ctrl_sync, a proc_sys_reset on it from arstn;
#   - axi_noc_0 (the control NoC port) on ctrl_clk;
#   - smartconnect_0 with two clocks: aclk = ctrl_clk (its slave side, from axi_noc_0), aclk1 = the
#     user clock (its master side, to the kernels and the next SmartConnect), reset from ctrl_clk.

proc slash_ctrl_clock {} {
    if {[get_bd_ports -quiet ctrl_clk] ne ""} { return }
    puts "INFO: control path on ctrl_clk (100 MHz from the static); smartconnect_0 converts to the user clock"
    set ctrl [create_bd_port -dir I -type clk -freq_hz 100000000 ctrl_clk]

    set one [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 ctrl_rst_one]
    set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] $one
    set zero [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 ctrl_rst_zero]
    set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] $zero
    set r [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_ctrl_sync]
    # arstn is active-low; the unused auxiliary reset is tied low (inactive).
    set_property CONFIG.C_AUX_RESET_HIGH {1} $r
    connect_bd_net $ctrl [get_bd_pins rst_ctrl_sync/slowest_sync_clk]
    connect_bd_net [get_bd_ports arstn] [get_bd_pins rst_ctrl_sync/ext_reset_in]
    connect_bd_net [get_bd_pins ctrl_rst_one/dout] [get_bd_pins rst_ctrl_sync/dcm_locked]
    connect_bd_net [get_bd_pins ctrl_rst_zero/dout] [get_bd_pins rst_ctrl_sync/aux_reset_in] [get_bd_pins rst_ctrl_sync/mb_debug_sys_rst]

    # the control NoC port
    set pin [get_bd_pins axi_noc_0/aclk0]
    disconnect_bd_net [get_bd_nets -of_objects $pin] $pin
    connect_bd_net $ctrl $pin

    # smartconnect_0: slave side on ctrl_clk, master side on the user clock
    set sc [get_bd_cells smartconnect_0]
    set aclk [get_bd_pins smartconnect_0/aclk]
    disconnect_bd_net [get_bd_nets -of_objects $aclk] $aclk
    set_property CONFIG.NUM_CLKS {2} $sc
    connect_bd_net $ctrl [get_bd_pins smartconnect_0/aclk]
    connect_bd_net [get_bd_ports user_clk] [get_bd_pins smartconnect_0/aclk1]
    set rst [get_bd_pins smartconnect_0/aresetn]
    disconnect_bd_net [get_bd_nets -of_objects $rst] $rst
    connect_bd_net [get_bd_pins rst_ctrl_sync/interconnect_aresetn] $rst
}
