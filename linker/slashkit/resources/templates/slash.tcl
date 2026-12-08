# ##################################################################################################
#  The MIT License (MIT)
#  Copyright (c) 2025-2026 Advanced Micro Devices, Inc. All rights reserved.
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

delete_bd_objs [get_bd_cells ]
delete_bd_objs [get_bd_intf_nets]
delete_bd_objs [get_bd_nets]

# A static with a ctrl_clk port (common/scripts/ctrl_clock.tcl) runs the control path on that fixed
# 100 MHz clock: the control NoC port, the AXI-Lite SmartConnects and their cascade, with a crossing
# into the user clock next to each kernel (amd.com:slash:axil_cdc_pipe). Otherwise all on the user clock.
set slash_ctrl [expr {[get_bd_ports -quiet ctrl_clk] ne ""}]
update_compile_order -fileset sources_1
  {% raw %}
  set_property APERTURES {{0x40_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_00]
  set_property APERTURES {{0x40_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_01]
  set_property APERTURES {{0x40_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_02]
  set_property APERTURES {{0x40_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_03]
  set_property APERTURES {{0x40_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_04]
  set_property APERTURES {{0x40_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_05]
  set_property APERTURES {{0x40_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_06]
  set_property APERTURES {{0x40_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_07]
  set_property APERTURES {{0x41_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_08]
  set_property APERTURES {{0x41_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_09]
  set_property APERTURES {{0x41_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_10]
  set_property APERTURES {{0x41_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_11]
  set_property APERTURES {{0x41_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_12]
  set_property APERTURES {{0x41_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_13]
  set_property APERTURES {{0x41_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_14]
  set_property APERTURES {{0x41_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_15]
  set_property APERTURES {{0x42_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_16]
  set_property APERTURES {{0x42_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_17]
  set_property APERTURES {{0x42_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_18]
  set_property APERTURES {{0x42_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_19]
  set_property APERTURES {{0x42_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_20]
  set_property APERTURES {{0x42_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_21]
  set_property APERTURES {{0x42_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_22]
  set_property APERTURES {{0x42_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_23]
  set_property APERTURES {{0x43_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_24]
  set_property APERTURES {{0x43_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_25]
  set_property APERTURES {{0x43_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_26]
  set_property APERTURES {{0x43_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_27]
  set_property APERTURES {{0x43_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_28]
  set_property APERTURES {{0x43_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_29]
  set_property APERTURES {{0x43_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_30]
  set_property APERTURES {{0x43_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_31]
  set_property APERTURES {{0x44_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_32]
  set_property APERTURES {{0x44_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_33]
  set_property APERTURES {{0x44_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_34]
  set_property APERTURES {{0x44_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_35]
  set_property APERTURES {{0x44_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_36]
  set_property APERTURES {{0x44_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_37]
  set_property APERTURES {{0x44_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_38]
  set_property APERTURES {{0x44_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_39]
  set_property APERTURES {{0x45_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_40]
  set_property APERTURES {{0x45_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_41]
  set_property APERTURES {{0x45_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_42]
  set_property APERTURES {{0x45_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_43]
  set_property APERTURES {{0x45_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_44]
  set_property APERTURES {{0x45_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_45]
  set_property APERTURES {{0x45_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_46]
  set_property APERTURES {{0x45_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_47]
  set_property APERTURES {{0x46_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_48]
  set_property APERTURES {{0x46_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_49]
  set_property APERTURES {{0x46_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_50]
  set_property APERTURES {{0x46_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_51]
  set_property APERTURES {{0x46_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_52]
  set_property APERTURES {{0x46_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_53]
  set_property APERTURES {{0x46_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_54]
  set_property APERTURES {{0x46_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_55]
  set_property APERTURES {{0x47_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_56]
  set_property APERTURES {{0x47_0000_0000 1G}} [get_bd_intf_ports HBM_AXI_57]
  set_property APERTURES {{0x47_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_58]
  set_property APERTURES {{0x47_4000_0000 1G}} [get_bd_intf_ports HBM_AXI_59]
  set_property APERTURES {{0x47_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_60]
  set_property APERTURES {{0x47_8000_0000 1G}} [get_bd_intf_ports HBM_AXI_61]
  set_property APERTURES {{0x47_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_62]
  set_property APERTURES {{0x47_C000_0000 1G}} [get_bd_intf_ports HBM_AXI_63]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_00]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_01]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_02]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_03]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_04]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_05]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_06]
  set_property APERTURES {{0x0 2G} {0x40_0000_0000 1G} {0x40_4000_0000 1G} {0x40_8000_0000 1G} {0x40_C000_0000 1G} {0x41_0000_0000 1G} {0x41_4000_0000 1G} {0x41_8000_0000 1G} {0x41_C000_0000 1G} {0x42_0000_0000 1G} {0x42_4000_0000 1G} {0x42_8000_0000 1G} {0x42_C000_0000 1G} {0x43_0000_0000 1G} {0x43_4000_0000 1G} {0x43_8000_0000 1G} {0x43_C000_0000 1G} {0x44_0000_0000 1G} {0x44_4000_0000 1G} {0x44_8000_0000 1G} {0x44_C000_0000 1G} {0x45_0000_0000 1G} {0x45_4000_0000 1G} {0x45_8000_0000 1G} {0x45_C000_0000 1G} {0x46_0000_0000 1G} {0x46_4000_0000 1G} {0x46_8000_0000 1G} {0x46_C000_0000 1G} {0x47_0000_0000 1G} {0x47_4000_0000 1G} {0x47_8000_0000 1G} {0x47_C000_0000 1G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports HBM_VNOC_INI_07]
  set_property APERTURES {{0x0 2G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports M00_INI]
  set_property APERTURES {{0x0 2G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports M01_INI]
  set_property APERTURES {{0x0 2G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports M02_INI]
  set_property APERTURES {{0x0 2G} {0x500_8000_0000 2G} {0x600_0000_0000 32G}} [get_bd_intf_ports M03_INI]
  set_property APERTURES {{0x208_0000_0000 32G}} [get_bd_intf_ports QDMA_SLAVE_BRIDGE_0]
  set_property APERTURES {{0x208_0000_0000 32G}} [get_bd_intf_ports SL_VIRT_00]
  set_property APERTURES {{0x208_0000_0000 32G}} [get_bd_intf_ports SL_VIRT_01]
  set_property APERTURES {{0x208_0000_0000 32G}} [get_bd_intf_ports SL_VIRT_02]
  set_property APERTURES {{0x208_0000_0000 32G}} [get_bd_intf_ports SL_VIRT_03]
  set_property APERTURES {{0x202_0000_0000 128M}} [get_bd_intf_ports S_AXILITE_INI]
  {% endraw %}
 # Create instance: ddr_noc_0, and set properties
  set ddr_noc_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc ddr_noc_0 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $ddr_noc_0


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /ddr_noc_0/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /ddr_noc_0/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /ddr_noc_0/aclk0]

  # Create instance: ddr_noc_1, and set properties
  set ddr_noc_1 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc ddr_noc_1 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $ddr_noc_1


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /ddr_noc_1/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /ddr_noc_1/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /ddr_noc_1/aclk0]

  # Create instance: ddr_noc_2, and set properties
  set ddr_noc_2 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc ddr_noc_2 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $ddr_noc_2


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /ddr_noc_2/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /ddr_noc_2/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /ddr_noc_2/aclk0]

  # Create instance: ddr_noc_3, and set properties
  set ddr_noc_3 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc ddr_noc_3 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $ddr_noc_3


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /ddr_noc_3/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /ddr_noc_3/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /ddr_noc_3/aclk0]

  # MEM ingress NMU sites are not set here: the static shell pins them
  # (base/service/scripts/slash_base.tcl) and locks the NoC paths that cross
  # into the user region, so a PHYSICAL_LOC here could only repeat them, and a
  # stale one fails DFX DRC (HDPR-122).
  # Create instance: hbm_vnoc_00, and set properties
  set hbm_vnoc_00 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_00 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_00


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_00/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_00/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_00/aclk0]

  # Create instance: hbm_vnoc_01, and set properties
  set hbm_vnoc_01 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_01 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_01


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_01/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_01/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_01/aclk0]

  # Create instance: hbm_vnoc_02, and set properties
  set hbm_vnoc_02 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_02 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_02


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_02/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_02/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_02/aclk0]

  # Create instance: hbm_vnoc_03, and set properties
  set hbm_vnoc_03 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_03 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_03


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_03/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_03/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_03/aclk0]

  # Create instance: hbm_vnoc_04, and set properties
  set hbm_vnoc_04 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_04 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_04


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_04/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_04/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_04/aclk0]

  # Create instance: hbm_vnoc_05, and set properties
  set hbm_vnoc_05 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_05 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_05


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_05/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_05/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_05/aclk0]

  # Create instance: hbm_vnoc_06, and set properties
  set hbm_vnoc_06 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_06 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_06


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_06/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_06/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_06/aclk0]

  # Create instance: hbm_vnoc_07, and set properties
  set hbm_vnoc_07 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc hbm_vnoc_07 ]
  set_property -dict [list \
    CONFIG.NSI_NAMES {} \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $hbm_vnoc_07


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /hbm_vnoc_07/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /hbm_vnoc_07/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /hbm_vnoc_07/aclk0]

  # Create instance: dcmac_axis_noc_0, and set properties
  set dcmac_axis_noc_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_0 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_0


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_0/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS { write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_0/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_0/aclk0]

  # Create instance: dcmac_axis_noc_1, and set properties
  set dcmac_axis_noc_1 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_1 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_1


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_1/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_1/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_1/aclk0]

  # Create instance: dcmac_axis_noc_2, and set properties
  set dcmac_axis_noc_2 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_2 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_2


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_2/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_2/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_2/aclk0]

  # Create instance: dcmac_axis_noc_3, and set properties
  set dcmac_axis_noc_3 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_3 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_3


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_3/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_3/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_3/aclk0]

  # Create instance: dcmac_axis_noc_4, and set properties
  set dcmac_axis_noc_4 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_4 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_4


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_4/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_4/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_4/aclk0]

  # Create instance: dcmac_axis_noc_5, and set properties
  set dcmac_axis_noc_5 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_5 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_5


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_5/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_5/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_5/aclk0]

  # Create instance: dcmac_axis_noc_6, and set properties
  set dcmac_axis_noc_6 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_6 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_6


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_6/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_6/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_6/aclk0]

  # Create instance: dcmac_axis_noc_7, and set properties
  set dcmac_axis_noc_7 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_7 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $dcmac_axis_noc_7


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /dcmac_axis_noc_7/M00_INIS]

  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CONNECTIONS {M00_INIS {write_bw {500}}} \
   CONFIG.DEST_IDS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_7/S00_AXIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_7/aclk0]

  # Create instance: dcmac_axis_noc_s_0, and set properties
  set dcmac_axis_noc_s_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_0 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_0


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_0/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_0/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_0/aclk0]

  # Create instance: dcmac_axis_noc_s_1, and set properties
  set dcmac_axis_noc_s_1 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_1 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_1


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_1/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_1/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_1/aclk0]

  # Create instance: dcmac_axis_noc_s_2, and set properties
  set dcmac_axis_noc_s_2 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_2 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_2


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_2/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_2/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_2/aclk0]

  # Create instance: dcmac_axis_noc_s_3, and set properties
  set dcmac_axis_noc_s_3 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_3 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_3


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_3/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_3/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_3/aclk0]

  # Create instance: dcmac_axis_noc_s_4, and set properties
  set dcmac_axis_noc_s_4 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_4 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_4


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_4/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_4/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_4/aclk0]

  # Create instance: dcmac_axis_noc_s_5, and set properties
  set dcmac_axis_noc_s_5 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_5 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_5


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_5/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_5/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_5/aclk0]

  # Create instance: dcmac_axis_noc_s_6, and set properties
  set dcmac_axis_noc_s_6 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_6 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_6


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_6/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_6/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_6/aclk0]

  # Create instance: dcmac_axis_noc_s_7, and set properties
  set dcmac_axis_noc_s_7 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_noc:1.0 dcmac_axis_noc_s_7 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $dcmac_axis_noc_s_7


  set_property -dict [ list \
   CONFIG.TDATA_NUM_BYTES {64} \
   CONFIG.TDEST_WIDTH {0} \
   CONFIG.TID_WIDTH {0} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_7/M00_AXIS]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXIS { write_bw {500} write_avg_burst {4}}} \
   CONFIG.DEST_IDS {} \
 ] [get_bd_intf_pins /dcmac_axis_noc_s_7/S00_INIS]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXIS} \
 ] [get_bd_pins /dcmac_axis_noc_s_7/aclk0]

  # Create instance: xlconstant_0, and set properties
  set xlconstant_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 xlconstant_0 ]

  # Create instance: axi_noc_0, and set properties
  set axi_noc_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc axi_noc_0 ]
  set_property -dict [list \
    CONFIG.NUM_NSI {1} \
    CONFIG.NUM_SI {0} \
  ] $axi_noc_0

{% raw %}
  set_property -dict [ list \
   CONFIG.APERTURES {{0x202_0000_0000 128M}} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /axi_noc_0/M00_AXI]

  set_property -dict [ list \
   CONFIG.INI_STRATEGY {load} \
   CONFIG.CONNECTIONS {M00_AXI {read_bw {5} write_bw {5} read_avg_burst {4} write_avg_burst {4}}} \
 ] [get_bd_intf_pins /axi_noc_0/S00_INI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {M00_AXI} \
 ] [get_bd_pins /axi_noc_0/aclk0]
  {% endraw %}


  # Create instance: noc_virt_00, and set properties
  set noc_virt_00 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc noc_virt_00 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $noc_virt_00


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /noc_virt_00/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /noc_virt_00/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /noc_virt_00/aclk0]

  # Create instance: noc_virt_01, and set properties
  set noc_virt_01 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc noc_virt_01 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $noc_virt_01


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /noc_virt_01/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /noc_virt_01/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /noc_virt_01/aclk0]

  # Create instance: noc_virt_02, and set properties
  set noc_virt_02 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc noc_virt_02 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $noc_virt_02


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /noc_virt_02/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /noc_virt_02/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /noc_virt_02/aclk0]

  # Create instance: noc_virt_03, and set properties
  set noc_virt_03 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc noc_virt_03 ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
    CONFIG.NUM_NSI {0} \
  ] $noc_virt_03


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /noc_virt_03/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /noc_virt_03/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /noc_virt_03/aclk0]

  # Create instance: qdma_slave_bridge_noc, and set properties
  set qdma_slave_bridge_noc [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_noc qdma_slave_bridge_noc ]
  set_property -dict [list \
    CONFIG.NUM_MI {0} \
    CONFIG.NUM_NMI {1} \
  ] $qdma_slave_bridge_noc


  set_property -dict [ list \
   CONFIG.INI_STRATEGY {driver} \
 ] [get_bd_intf_pins /qdma_slave_bridge_noc/M00_INI]

  set_property -dict [ list \
   CONFIG.CONNECTIONS {M00_INI {read_bw {500} write_bw {500}}} \
   CONFIG.NOC_PARAMS {} \
   CONFIG.CATEGORY {pl} \
 ] [get_bd_intf_pins /qdma_slave_bridge_noc/S00_AXI]

  set_property -dict [ list \
   CONFIG.ASSOCIATED_BUSIF {S00_AXI} \
 ] [get_bd_pins /qdma_slave_bridge_noc/aclk0]


  # Create instance: rst_spine_sync, and set properties
  # arstn comes from a flop in the static region. It is resynchronised here as an
  # asynchronous reset: proc_sys_reset passes it through xpm_cdc_single, whose own
  # constraint takes the crossing out of timing, and releases the spine on a
  # user_clk edge. It used to be caught by a plain register, which put a
  # static-to-RM path into user_clk timing. The RM build cannot time that path:
  # user_clk is created on the RM's clock pin, so the launch clock's insertion
  # delay in the static region counts as skew (about -7 ns on the compute shell),
  # and the false failure capped the recorded user clock.
  set rst_spine_sync [ create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_spine_sync ]
  # arstn is active-low; the unused auxiliary reset is tied low (inactive).
  set_property CONFIG.C_AUX_RESET_HIGH {1} $rst_spine_sync
  set rst_spine_one [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 rst_spine_one ]
  set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] $rst_spine_one
  set rst_spine_zero [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 rst_spine_zero ]
  set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] $rst_spine_zero


  # Create instance: ilreduced_logic_0, and set properties
  set ilreduced_logic_0 [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilreduced_logic:1.0 ilreduced_logic_0 ]
  set_property -dict [list \
    CONFIG.C_OPERATION {or} \
    CONFIG.C_SIZE {1} \
  ] $ilreduced_logic_0


  connect_bd_net -net arstn_1  [get_bd_ports arstn] \
  [get_bd_pins rst_spine_sync/ext_reset_in]
  connect_bd_net [get_bd_pins rst_spine_one/dout] [get_bd_pins rst_spine_sync/dcm_locked]
  connect_bd_net [get_bd_pins rst_spine_zero/dout] [get_bd_pins rst_spine_sync/aux_reset_in] [get_bd_pins rst_spine_sync/mb_debug_sys_rst]

  # The region's reset spine: arstn, resynchronised here, then fanned out through
  # ilreduced_logic_0 to the interconnect and to the kernel reset replicas. It
  # used to run through a util_ds_buf BUFG_FABRIC, a single fixed site the placer
  # can neither move toward the loads nor replicate; every load paid the round
  # trip to it, which made it the region's critical path (see slash_base.tcl).
  connect_bd_net -net rst_spine_sync_peripheral_aresetn  [get_bd_pins rst_spine_sync/peripheral_aresetn] \
  [get_bd_pins ilreduced_logic_0/Op1]


  # Create interface connections
  connect_bd_intf_net -intf_net S00_INIS_0_1 [get_bd_intf_ports S_DCMAC_INIS0] [get_bd_intf_pins dcmac_axis_noc_s_0/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_1_1 [get_bd_intf_ports S_DCMAC_INIS1] [get_bd_intf_pins dcmac_axis_noc_s_1/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_2_1 [get_bd_intf_ports S_DCMAC_INIS2] [get_bd_intf_pins dcmac_axis_noc_s_2/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_3_1 [get_bd_intf_ports S_DCMAC_INIS3] [get_bd_intf_pins dcmac_axis_noc_s_3/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_4_1 [get_bd_intf_ports S_DCMAC_INIS4] [get_bd_intf_pins dcmac_axis_noc_s_4/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_5_1 [get_bd_intf_ports S_DCMAC_INIS5] [get_bd_intf_pins dcmac_axis_noc_s_5/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_6_1 [get_bd_intf_ports S_DCMAC_INIS6] [get_bd_intf_pins dcmac_axis_noc_s_6/S00_INIS]
  connect_bd_intf_net -intf_net S00_INIS_7_1 [get_bd_intf_ports S_DCMAC_INIS7] [get_bd_intf_pins dcmac_axis_noc_s_7/S00_INIS]
  connect_bd_intf_net -intf_net S_AXILITE_INI_1 [get_bd_intf_ports S_AXILITE_INI] [get_bd_intf_pins axi_noc_0/S00_INI]
  connect_bd_intf_net -intf_net axi_noc_1_M00_INI [get_bd_intf_ports QDMA_SLAVE_BRIDGE_0] [get_bd_intf_pins qdma_slave_bridge_noc/M00_INI]
  connect_bd_intf_net -intf_net dcmac_axis_noc_0_M00_INIS [get_bd_intf_ports M_DCMAC_INIS0] [get_bd_intf_pins dcmac_axis_noc_0/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_1_M00_INIS [get_bd_intf_ports M_DCMAC_INIS1] [get_bd_intf_pins dcmac_axis_noc_1/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_2_M00_INIS [get_bd_intf_ports M_DCMAC_INIS2] [get_bd_intf_pins dcmac_axis_noc_2/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_3_M00_INIS [get_bd_intf_ports M_DCMAC_INIS3] [get_bd_intf_pins dcmac_axis_noc_3/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_4_M00_INIS [get_bd_intf_ports M_DCMAC_INIS4] [get_bd_intf_pins dcmac_axis_noc_4/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_5_M00_INIS [get_bd_intf_ports M_DCMAC_INIS5] [get_bd_intf_pins dcmac_axis_noc_5/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_6_M00_INIS [get_bd_intf_ports M_DCMAC_INIS6] [get_bd_intf_pins dcmac_axis_noc_6/M00_INIS]
  connect_bd_intf_net -intf_net dcmac_axis_noc_7_M00_INIS [get_bd_intf_ports M_DCMAC_INIS7] [get_bd_intf_pins dcmac_axis_noc_7/M00_INIS]
  connect_bd_intf_net -intf_net ddr_noc_0_M00_INI [get_bd_intf_ports M00_INI] [get_bd_intf_pins ddr_noc_0/M00_INI]
  connect_bd_intf_net -intf_net ddr_noc_1_M00_INI [get_bd_intf_ports M01_INI] [get_bd_intf_pins ddr_noc_1/M00_INI]
  connect_bd_intf_net -intf_net ddr_noc_2_M00_INI [get_bd_intf_ports M02_INI] [get_bd_intf_pins ddr_noc_2/M00_INI]
  connect_bd_intf_net -intf_net ddr_noc_3_M00_INI [get_bd_intf_ports M03_INI] [get_bd_intf_pins ddr_noc_3/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_00_M00_INI [get_bd_intf_ports HBM_VNOC_INI_00] [get_bd_intf_pins hbm_vnoc_00/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_01_M00_INI [get_bd_intf_ports HBM_VNOC_INI_01] [get_bd_intf_pins hbm_vnoc_01/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_02_M00_INI [get_bd_intf_ports HBM_VNOC_INI_02] [get_bd_intf_pins hbm_vnoc_02/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_03_M00_INI [get_bd_intf_ports HBM_VNOC_INI_03] [get_bd_intf_pins hbm_vnoc_03/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_04_M00_INI [get_bd_intf_ports HBM_VNOC_INI_04] [get_bd_intf_pins hbm_vnoc_04/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_05_M00_INI [get_bd_intf_ports HBM_VNOC_INI_05] [get_bd_intf_pins hbm_vnoc_05/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_06_M00_INI [get_bd_intf_ports HBM_VNOC_INI_06] [get_bd_intf_pins hbm_vnoc_06/M00_INI]
  connect_bd_intf_net -intf_net hbm_vnoc_07_M00_INI [get_bd_intf_ports HBM_VNOC_INI_07] [get_bd_intf_pins hbm_vnoc_07/M00_INI]
  connect_bd_intf_net -intf_net noc_virt_00_M00_INI [get_bd_intf_ports SL_VIRT_00] [get_bd_intf_pins noc_virt_00/M00_INI]
  connect_bd_intf_net -intf_net noc_virt_01_M00_INI [get_bd_intf_ports SL_VIRT_01] [get_bd_intf_pins noc_virt_01/M00_INI]
  connect_bd_intf_net -intf_net noc_virt_02_M00_INI [get_bd_intf_ports SL_VIRT_02] [get_bd_intf_pins noc_virt_02/M00_INI]
  connect_bd_intf_net -intf_net noc_virt_03_M00_INI [get_bd_intf_ports SL_VIRT_03] [get_bd_intf_pins noc_virt_03/M00_INI]

  # Create port connections
  connect_bd_net -net user_clk_net  [get_bd_pins user_clk] \
  [get_bd_pins ddr_noc_0/aclk0] \
  [get_bd_pins ddr_noc_3/aclk0] \
  [get_bd_pins ddr_noc_2/aclk0] \
  [get_bd_pins ddr_noc_1/aclk0] \
  [get_bd_pins hbm_vnoc_00/aclk0] \
  [get_bd_pins hbm_vnoc_01/aclk0] \
  [get_bd_pins hbm_vnoc_02/aclk0] \
  [get_bd_pins hbm_vnoc_03/aclk0] \
  [get_bd_pins hbm_vnoc_04/aclk0] \
  [get_bd_pins hbm_vnoc_05/aclk0] \
  [get_bd_pins hbm_vnoc_06/aclk0] \
  [get_bd_pins hbm_vnoc_07/aclk0] \
  [get_bd_pins dcmac_axis_noc_0/aclk0] \
  [get_bd_pins dcmac_axis_noc_1/aclk0] \
  [get_bd_pins dcmac_axis_noc_2/aclk0] \
  [get_bd_pins dcmac_axis_noc_3/aclk0] \
  [get_bd_pins dcmac_axis_noc_4/aclk0] \
  [get_bd_pins dcmac_axis_noc_5/aclk0] \
  [get_bd_pins dcmac_axis_noc_6/aclk0] \
  [get_bd_pins dcmac_axis_noc_7/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_0/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_1/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_2/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_3/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_4/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_5/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_6/aclk0] \
  [get_bd_pins dcmac_axis_noc_s_7/aclk0] \
  [get_bd_pins noc_virt_00/aclk0] \
  [get_bd_pins noc_virt_01/aclk0] \
  [get_bd_pins noc_virt_02/aclk0] \
  [get_bd_pins noc_virt_03/aclk0] \
  [get_bd_pins qdma_slave_bridge_noc/aclk0] \
  [get_bd_pins axi_noc_0/aclk0] \
  [get_bd_pins rst_spine_sync/slowest_sync_clk]

if {$slash_ctrl} {
  set pin [get_bd_pins axi_noc_0/aclk0]
  disconnect_bd_net [get_bd_nets -of_objects $pin] $pin
  connect_bd_net [get_bd_ports ctrl_clk] $pin
  set ctrl_rst_one [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 ctrl_rst_one]
  set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] $ctrl_rst_one
  set ctrl_rst_zero [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 ctrl_rst_zero]
  set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] $ctrl_rst_zero
  set rst_ctrl_sync [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_ctrl_sync]
  set_property CONFIG.C_AUX_RESET_HIGH {1} $rst_ctrl_sync
  connect_bd_net [get_bd_ports ctrl_clk] [get_bd_pins rst_ctrl_sync/slowest_sync_clk]
  connect_bd_net [get_bd_ports arstn] [get_bd_pins rst_ctrl_sync/ext_reset_in]
  connect_bd_net [get_bd_pins ctrl_rst_one/dout] [get_bd_pins rst_ctrl_sync/dcm_locked]
  connect_bd_net [get_bd_pins ctrl_rst_zero/dout] [get_bd_pins rst_ctrl_sync/aux_reset_in] [get_bd_pins rst_ctrl_sync/mb_debug_sys_rst]
}

  # Tie-off RX tready only for unused DCMAC RX NoC slots.
  {% if dcmac_rx_tready_tie_pins|default([]) %}
  connect_bd_net -net xlconstant_0_dout  [get_bd_pins xlconstant_0/dout] \
  {% for p in dcmac_rx_tready_tie_pins %}
  [get_bd_pins {{ p }}]{{ " \\" if not loop.last else "" }}
  {% endfor %}
  {% endif %}

# === Instantiate kernel IPs ===
{% for name, inst in instances.items() %}
set {{ name }} [ create_bd_cell -type ip -vlnv {{ inst.kernel.vlnv }} {{ name }} ]
{% endfor %}

# === Per-kernel AXI-MM data width tweaks for VIRT (HBM preserves packaged width) ===
{% for p in data_width_params %}
#set_property {{ p.param }} {{ "{" ~ p.value ~ "}" }} [get_bd_cells {{ p.inst }}]
{% endfor %}


# === Connect kernel clocks to aclk1 ===
{% for c in clocks %}
connect_bd_net [get_bd_pins {{ c.src_pin }}] [get_bd_pins user_clk]
{% endfor %}

# === Connect kernel resets to ap_rst_n ===
# Kernels take reset through two registers. First a 1-deep replica of the spine:
# one per SLR that [floorplan] pins kernels to, placed in that SLR's pblock so
# its fanout stays in the SLR, and one for unpinned kernels. Then a register of
# each kernel's own (rst_leaf_<kernel>), which the placer puts next to that
# kernel: a single register driving every kernel of a full region (960 loads for
# 64 kernels) does not reach the far ones in a 200 MHz period. All kernels
# leave reset on the same cycle, four after the interconnect.
# Each of those hops (spine -> SLR replica, replica -> kernel leaf) can span an SLR or the width
# of one at whatever user clock the kernels close at, so each gets a register of its own in front
# (<replica>_pre, <leaf>_pre, unpinned): the placer puts it half way, and no reset hop is longer
# than half the distance. Every kernel still leaves reset on the same cycle.
{% for name in reset_replicas %}
set {{ name }}_pre [ create_bd_cell -type ip -vlnv xilinx.com:ip:c_shift_ram:12.0 {{ name }}_pre ]
set_property -dict [list CONFIG.Depth {1} CONFIG.Width {1}] ${{ name }}_pre
connect_bd_net [get_bd_pins {{ name }}_pre/CLK] [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ name }}_pre/D] [get_bd_pins ilreduced_logic_0/Res]
set {{ name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:c_shift_ram:12.0 {{ name }} ]
set_property -dict [list CONFIG.Depth {1} CONFIG.Width {1}] ${{ name }}
connect_bd_net [get_bd_pins {{ name }}/CLK] [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ name }}/D] [get_bd_pins {{ name }}_pre/Q]
{% endfor %}
{% for l in reset_leaves|default([]) %}
set {{ l.name }}_pre [ create_bd_cell -type ip -vlnv xilinx.com:ip:c_shift_ram:12.0 {{ l.name }}_pre ]
set_property -dict [list CONFIG.Depth {1} CONFIG.Width {1}] ${{ l.name }}_pre
connect_bd_net [get_bd_pins {{ l.name }}_pre/CLK] [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ l.name }}_pre/D] [get_bd_pins {{ l.replica }}/Q]
set {{ l.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:c_shift_ram:12.0 {{ l.name }} ]
set_property -dict [list CONFIG.Depth {1} CONFIG.Width {1}] ${{ l.name }}
connect_bd_net [get_bd_pins {{ l.name }}/CLK] [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ l.name }}/D] [get_bd_pins {{ l.name }}_pre/Q]
{% endfor %}
{% for r in resets %}
connect_bd_net [get_bd_pins {{ r.src_pin }}] [get_bd_pins {{ r.leaf }}/Q]
{% endfor %}

# === Debug hub (paired with AXIS ILA) — created BEFORE the SmartConnect MI loop ===
# The SmartConnect MI loop below wires <sc>/M##_AXI -> {{ debug_hub_name }}/S_AXI,
# so the hub cell must already exist. S_AXI addressing is handled by the AXI-Lite
# address loop (debug hub is passed as an extra AXI-Lite slave).
{% if debug_hub_enabled|default(false) %}
set {{ debug_hub_name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dbg_hub:2.0 {{ debug_hub_name }} ]
# With ctrl_clk the hub runs on it, next to the SmartConnect: its S_AXI is full AXI4, which the
# AXI-Lite clock-crossing pipes cannot drive, and the debug network links the ILAs to it across
# clocks on its own. It also stays reachable while the user clock is being reprogrammed.
if {$slash_ctrl} {
  connect_bd_net [get_bd_pins {{ debug_hub_name }}/aclk] [get_bd_ports ctrl_clk]
  connect_bd_net [get_bd_pins {{ debug_hub_name }}/aresetn] [get_bd_pins rst_ctrl_sync/interconnect_aresetn]
} else {
  connect_bd_net [get_bd_pins {{ debug_hub_name }}/aclk] [get_bd_pins user_clk]
  connect_bd_net [get_bd_pins {{ debug_hub_name }}/aresetn] [get_bd_pins ilreduced_logic_0/Res]
}
{% endif %}

# === AXI-Lite window anchor — created BEFORE the SmartConnect MI loop ===
# Occupies the last 64 KiB of the 128 MiB control aperture the static shell
# declares for this partition, so the span of assigned AXI-Lite segments is the
# full aperture in every design. The NoC NSU is sized from that span -- not from
# the CONFIG.APERTURES set on axi_noc_0/M00_AXI above, which Vivado 2025.1
# retains but does not use -- so without the anchor every RM gets a different
# NSU address size and pr_verify rejects it with NOC-Validation-16. See issue
# 228 and emit/hw/user_region/anchor_ctx.py.
#
# Like the debug hub, the cell must exist before the SmartConnect MI loop wires
# <sc>/M##_AXI -> {{ window_anchor_name }}/S_AXI, and its address segment is
# placed by the AXI-Lite address loop (it is passed as an extra slave).
{% if window_anchor_enabled|default(false) %}
set {{ window_anchor_name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 {{ window_anchor_name }} ]
set_property -dict [list \
  CONFIG.C_ALL_OUTPUTS {1} \
  CONFIG.C_GPIO_WIDTH  {1} \
  CONFIG.C_IS_DUAL     {0} \
] [get_bd_cells {{ window_anchor_name }}]
connect_bd_net [get_bd_pins {{ window_anchor_name }}/s_axi_aclk] [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ window_anchor_name }}/s_axi_aresetn] [get_bd_pins ilreduced_logic_0/Res]
{% endif %}

# === SmartConnects for AXI-Lite control ===
{% for sc in smartconnects %}
# Create {{ sc.name }}
set {{ sc.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ sc.name }} ]
set_property -dict [list \
  CONFIG.NUM_CLKS {1} \
  CONFIG.NUM_SI {1} \
  CONFIG.NUM_MI {{ '{' ~ sc.num_mi ~ '}' }} \
] ${{ sc.name }}

# Clocks/Reset
if {$slash_ctrl} {
  connect_bd_net [get_bd_pins {{ sc.name }}/aclk]    [get_bd_ports ctrl_clk]
  connect_bd_net [get_bd_pins {{ sc.name }}/aresetn] [get_bd_pins rst_ctrl_sync/interconnect_aresetn]
} else {
  connect_bd_net [get_bd_pins {{ sc.name }}/aclk]    [get_bd_pins user_clk]
  connect_bd_net [get_bd_pins {{ sc.name }}/aresetn] [get_bd_pins ilreduced_logic_0/Res]
}

# SI (slave) connection
{% if sc.si_from.type == 'bd_port' %}
connect_bd_intf_net [get_bd_intf_pins {{ sc.si_from.name }}] [get_bd_intf_pins {{ sc.name }}/S00_AXI]
{% else %}
# The link from the previous SmartConnect can cross the region: an AXI-Lite pipe splits it.
set {{ sc.name }}_cascade [ create_bd_cell -type ip -vlnv amd.com:slash:axil_pipe:1.0 {{ sc.name }}_cascade ]
set_property -dict [list CONFIG.DATA_WIDTH {32} CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH [get_bd_intf_pins {{ sc.si_from.prev }}/M{{ "%02d"|format(sc.chain_slot) }}_AXI]] CONFIG.STAGES {3}] ${{ sc.name }}_cascade
if {$slash_ctrl} {
  connect_bd_net [get_bd_pins {{ sc.name }}_cascade/aclk]    [get_bd_ports ctrl_clk]
  connect_bd_net [get_bd_pins {{ sc.name }}_cascade/aresetn] [get_bd_pins rst_ctrl_sync/interconnect_aresetn]
} else {
  connect_bd_net [get_bd_pins {{ sc.name }}_cascade/aclk]    [get_bd_pins user_clk]
  connect_bd_net [get_bd_pins {{ sc.name }}_cascade/aresetn] [get_bd_pins ilreduced_logic_0/Res]
}
connect_bd_intf_net [get_bd_intf_pins {{ sc.si_from.prev }}/M{{ "%02d"|format(sc.chain_slot) }}_AXI] [get_bd_intf_pins {{ sc.name }}_cascade/s_axi]
connect_bd_intf_net [get_bd_intf_pins {{ sc.name }}_cascade/m_axi] [get_bd_intf_pins {{ sc.name }}/S00_AXI]
{% endif %}

# MI (master) connections to kernel AXI-Lite pins, each through an AXI-Lite pipeline
# of its own (amd.com:slash:axil_pipe): one SmartConnect drives up to 16 kernels
# spread over the region, at whatever user clock the kernels close at. In the pipe
# every input lands raw on one flop (no clock-enable fanout) and its stages let the
# placer split the distance into short hops, so this path closes wherever the kernel is.
{% for m in sc.mi %}
{% if m.slice %}
if {$slash_ctrl} {
  # control clock -> user clock next to the kernel
  set {{ m.slice }} [ create_bd_cell -type ip -vlnv amd.com:slash:axil_cdc_pipe:1.0 {{ m.slice }} ]
  set_property -dict [list CONFIG.DATA_WIDTH [get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ m.dst_pin }}]] CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH [get_bd_intf_pins {{ m.dst_pin }}]] CONFIG.STAGES {3}] ${{ m.slice }}
  connect_bd_net [get_bd_pins {{ m.slice }}/s_aclk]    [get_bd_ports ctrl_clk]
  connect_bd_net [get_bd_pins {{ m.slice }}/s_aresetn] [get_bd_pins rst_ctrl_sync/interconnect_aresetn]
  connect_bd_net [get_bd_pins {{ m.slice }}/m_aclk]    [get_bd_pins user_clk]
  connect_bd_net [get_bd_pins {{ m.slice }}/m_aresetn] [get_bd_pins {{ m.slice_rst }}]
} else {
  set {{ m.slice }} [ create_bd_cell -type ip -vlnv amd.com:slash:axil_pipe:1.0 {{ m.slice }} ]
  set_property -dict [list CONFIG.DATA_WIDTH [get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ m.dst_pin }}]] CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH [get_bd_intf_pins {{ m.dst_pin }}]] CONFIG.STAGES {4}] ${{ m.slice }}
  connect_bd_net [get_bd_pins {{ m.slice }}/aclk]    [get_bd_pins user_clk]
  connect_bd_net [get_bd_pins {{ m.slice }}/aresetn] [get_bd_pins {{ m.slice_rst }}]
}
connect_bd_intf_net [get_bd_intf_pins {{ sc.name }}/M{{ "%02d"|format(m.slot) }}_AXI] [get_bd_intf_pins {{ m.slice }}/s_axi]
connect_bd_intf_net [get_bd_intf_pins {{ m.slice }}/m_axi] [get_bd_intf_pins {{ m.dst_pin }}]
{% else %}
if {$slash_ctrl && [get_property CONFIG.PROTOCOL [get_bd_intf_pins {{ m.dst_pin }}]] eq "AXI4LITE"} {
  # the window anchor stays on the user clock: cross into it the same way (the debug hub, full
  # AXI4, is on ctrl_clk and connects directly)
  set {{ sc.name }}_x{{ m.slot }} [ create_bd_cell -type ip -vlnv amd.com:slash:axil_cdc_pipe:1.0 {{ sc.name }}_x{{ m.slot }} ]
  set_property -dict [list CONFIG.DATA_WIDTH [get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ m.dst_pin }}]] CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH [get_bd_intf_pins {{ m.dst_pin }}]] CONFIG.STAGES {3}] ${{ sc.name }}_x{{ m.slot }}
  connect_bd_net [get_bd_pins {{ sc.name }}_x{{ m.slot }}/s_aclk]    [get_bd_ports ctrl_clk]
  connect_bd_net [get_bd_pins {{ sc.name }}_x{{ m.slot }}/s_aresetn] [get_bd_pins rst_ctrl_sync/interconnect_aresetn]
  connect_bd_net [get_bd_pins {{ sc.name }}_x{{ m.slot }}/m_aclk]    [get_bd_pins user_clk]
  connect_bd_net [get_bd_pins {{ sc.name }}_x{{ m.slot }}/m_aresetn] [get_bd_pins ilreduced_logic_0/Res]
  connect_bd_intf_net [get_bd_intf_pins {{ sc.name }}/M{{ "%02d"|format(m.slot) }}_AXI] [get_bd_intf_pins {{ sc.name }}_x{{ m.slot }}/s_axi]
  connect_bd_intf_net [get_bd_intf_pins {{ sc.name }}_x{{ m.slot }}/m_axi] [get_bd_intf_pins {{ m.dst_pin }}]
} else {
  connect_bd_intf_net [get_bd_intf_pins {{ sc.name }}/M{{ "%02d"|format(m.slot) }}_AXI] [get_bd_intf_pins {{ m.dst_pin }}]
}
{% endif %}
{% endfor %}

{% endfor %}

# HBM: merge CDC and width conversion for single full-width sources.
{% if hbm_root_create|default([]) %}
set hbm_reset_one [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 hbm_reset_one]
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] $hbm_reset_one
set hbm_reset_zero [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 hbm_reset_zero]
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] $hbm_reset_zero
{% for domain, clock in [('user', 'user_clk'), ('static', 'static_region_clk')] %}
set hbm_reset_{{ domain }} [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 hbm_reset_{{ domain }}]
# arstn is active-low; the unused auxiliary reset is tied low (inactive).
set_property CONFIG.C_AUX_RESET_HIGH {1} $hbm_reset_{{ domain }}
connect_bd_net [get_bd_ports {{ clock }}] [get_bd_pins hbm_reset_{{ domain }}/slowest_sync_clk]
connect_bd_net [get_bd_ports arstn] [get_bd_pins hbm_reset_{{ domain }}/ext_reset_in]
connect_bd_net [get_bd_pins hbm_reset_one/dout] [get_bd_pins hbm_reset_{{ domain }}/dcm_locked]
connect_bd_net [get_bd_pins hbm_reset_zero/dout] [get_bd_pins hbm_reset_{{ domain }}/aux_reset_in] [get_bd_pins hbm_reset_{{ domain }}/mb_debug_sys_rst]
{% endfor %}
{% endif %}

{% for n in hbm_reduce_nodes|default([]) %}
set {{ n.name }} [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ n.name }}]
set_property -dict [list CONFIG.NUM_CLKS {1} CONFIG.NUM_MI {1} CONFIG.NUM_SI {{ '{' ~ n.num_si ~ '}' }}] ${{ n.name }}
connect_bd_net [get_bd_ports user_clk] [get_bd_pins {{ n.name }}/aclk]
connect_bd_net [get_bd_pins hbm_reset_user/interconnect_aresetn] [get_bd_pins {{ n.name }}/aresetn]
{% for si in n.si %}
connect_bd_intf_net [get_bd_intf_pins {{ si.src }}] [get_bd_intf_pins {{ n.name }}/S{{ '%02d'|format(si.slot) }}_AXI]
{% endfor %}
{% endfor %}

{% for r in hbm_root_create|default([]) %}
# SmartConnect retains the source-width asynchronous payload and adapts it
# to the HBM interface. Shared/upsized paths keep an explicit wide boundary.
set {{ r.name }} [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ r.name }}]
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {1} CONFIG.NUM_CLKS {2}] ${{ r.name }}
connect_bd_net [get_bd_ports user_clk] [get_bd_pins {{ r.name }}/aclk]
connect_bd_net [get_bd_ports static_region_clk] [get_bd_pins {{ r.name }}/aclk1]
connect_bd_net [get_bd_pins hbm_reset_user/interconnect_aresetn] [get_bd_pins {{ r.name }}/aresetn]
{% if not r.merged %}
set {{ r.name }}_wide [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_register_slice:2.1 {{ r.name }}_wide]
set_property -dict [list CONFIG.DATA_WIDTH {{ '{' ~ r.width ~ '}' }} CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH [get_bd_intf_ports {{ r.dst_port }}]] CONFIG.PROTOCOL {AXI4} CONFIG.NUM_READ_OUTSTANDING {16} CONFIG.NUM_WRITE_OUTSTANDING {16} CONFIG.SUPPORTS_NARROW_BURST {1} CONFIG.REG_AR {1} CONFIG.REG_AW {1} CONFIG.REG_W {1} CONFIG.REG_R {1} CONFIG.REG_B {1}] ${{ r.name }}_wide
connect_bd_net [get_bd_ports static_region_clk] [get_bd_pins {{ r.name }}_wide/aclk]
connect_bd_net [get_bd_pins hbm_reset_static/interconnect_aresetn] [get_bd_pins {{ r.name }}_wide/aresetn]
connect_bd_intf_net [get_bd_intf_pins {{ r.name }}/M00_AXI] [get_bd_intf_pins {{ r.name }}_wide/S_AXI]
{% if r.dwidth_name %}
set {{ r.dwidth_name }} [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ r.dwidth_name }}]
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {1} CONFIG.NUM_CLKS {1}] ${{ r.dwidth_name }}
connect_bd_net [get_bd_ports static_region_clk] [get_bd_pins {{ r.dwidth_name }}/aclk]
connect_bd_net [get_bd_pins hbm_reset_static/interconnect_aresetn] [get_bd_pins {{ r.dwidth_name }}/aresetn]
connect_bd_intf_net [get_bd_intf_pins {{ r.name }}_wide/M_AXI] [get_bd_intf_pins {{ r.dwidth_name }}/S00_AXI]
{% endif %}
{% endif %}
# RM side of the HBM strip boundary: every signal of the 256-bit port starts or
# ends on a flop of its own here (see hbm_strip_bnd).
set {{ r.name }}_bnd [create_bd_cell -type ip -vlnv amd.com:slash:hbm_strip_bnd:1.0 {{ r.name }}_bnd]
set_property CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH [get_bd_intf_ports {{ r.dst_port }}]] ${{ r.name }}_bnd
connect_bd_net [get_bd_ports static_region_clk] [get_bd_pins {{ r.name }}_bnd/aclk]
connect_bd_net [get_bd_pins hbm_reset_static/interconnect_aresetn] [get_bd_pins {{ r.name }}_bnd/aresetn]
connect_bd_intf_net [get_bd_intf_pins {{ r.bnd_in }}] [get_bd_intf_pins {{ r.name }}_bnd/s_axi]
{% endfor %}
{% for w in hbm_root_in|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ w.src_pin }}] [get_bd_intf_pins {{ w.dst_pin }}]
{% endfor %}
{% for o in hbm_root_out|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ o.src_pin }}] [get_bd_intf_ports {{ o.dst_port }}]
{% endfor %}

# === DDR AXI-MM connections (via Versal NoC) ===

# Direct connects: single writer to a DDRx NoC slave
{% for c in ddr_direct|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ c.src_pin }}] [get_bd_intf_pins {{ c.dst_pin }}]
{% endfor %}

# SmartConnect reduction nodes (NUM_CLKS=1, aclk→aclk1, aresetn→ap_rst_n)
{% for n in ddr_smart_nodes|default([]) %}
# {{ n.name }} (NUM_SI={{ n.num_si }}, NUM_MI=1)
set {{ n.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ n.name }} ]
set_property -dict [list \
  CONFIG.NUM_CLKS {1} \
  CONFIG.NUM_MI {1} \
  CONFIG.NUM_SI {{ '{' ~ n.num_si ~ '}' }} \
] ${{ n.name }}

# Clocks/Reset
connect_bd_net [get_bd_pins {{ n.name }}/aclk]    [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ n.name }}/aresetn] [get_bd_pins ilreduced_logic_0/Res]

# SIs into this SmartConnect
{% for si in n.si %}
connect_bd_intf_net [get_bd_intf_pins {{ si.src }}] [get_bd_intf_pins {{ n.name }}/S{{ "%02d"|format(si.slot) }}_AXI]
{% endfor %}

{% endfor %}

# Root outputs to DDR NoC slaves
{% for r in ddr_smart_roots|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ r.sc_name }}/M00_AXI] [get_bd_intf_pins {{ r.dst_pin }}]
{% endfor %}

# === MEM AXI-MM connections (via VNOC) ===

# Direct connects: single writer to a MEMx VNOC slave
{% for c in mem_direct|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ c.src_pin }}] [get_bd_intf_pins {{ c.dst_pin }}]
{% endfor %}

# SmartConnect reduction nodes for MEMx (NUM_CLKS=1, aclk→aclk1, aresetn→ap_rst_n)
{% for n in mem_smart_nodes|default([]) %}
# {{ n.name }} (NUM_SI={{ n.num_si }}, NUM_MI=1)
set {{ n.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ n.name }} ]
set_property -dict [list \
  CONFIG.NUM_CLKS {1} \
  CONFIG.NUM_MI {1} \
  CONFIG.NUM_SI {{ '{' ~ n.num_si ~ '}' }} \
] ${{ n.name }}

# Clocks/Reset
connect_bd_net [get_bd_pins {{ n.name }}/aclk]    [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ n.name }}/aresetn] [get_bd_pins ilreduced_logic_0/Res]

# SIs into this SmartConnect
{% for si in n.si %}
connect_bd_intf_net [get_bd_intf_pins {{ si.src }}] [get_bd_intf_pins {{ n.name }}/S{{ "%02d"|format(si.slot) }}_AXI]
{% endfor %}

{% endfor %}

# Root outputs to VNOC slaves
{% for r in mem_smart_roots|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ r.sc_name }}/M00_AXI] [get_bd_intf_pins {{ r.dst_pin }}]
{% endfor %}

# === VIRT AXI-MM connections (connects to NoC) ===
{% for c in virt_direct|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ c.src_pin }}] [get_bd_intf_pins {{ c.dst_pin }}]
{% endfor %}

# VIRT SmartConnect nodes (NUM_CLKS=1; aclk=aclk1, aresetn=ap_rst_n)
{% for n in virt_smart_nodes|default([]) %}
# {{ n.name }} (NUM_SI={{ n.num_si }}, NUM_MI=1)
set {{ n.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ n.name }} ]
set_property -dict [list \
  CONFIG.NUM_CLKS {1} \
  CONFIG.NUM_MI   {1} \
  CONFIG.NUM_SI   {{ "{" ~ n.num_si ~ "}" }} \
] ${{ n.name }}

# Clock / Reset
connect_bd_net [get_bd_pins {{ n.name }}/aclk]    [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ n.name }}/aresetn] [get_bd_pins ilreduced_logic_0/Res]

# SI fan-in
{% for si in n.si %}
connect_bd_intf_net \
  [get_bd_intf_pins {{ si.src }}] \
  [get_bd_intf_pins {{ n.name }}/S{{ "%02d"|format(si.slot) }}_AXI]
{% endfor %}
{% endfor %}

# VIRT SmartConnect roots → NoC pin
{% for r in virt_smart_roots|default([]) %}
connect_bd_intf_net \
  [get_bd_intf_pins {{ r.sc_name }}/M00_AXI] \
  [get_bd_intf_pins {{ r.dst_pin }}]
{% endfor %}


# === AXIS stream connections from config ===
{% for e in axis_streams|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ e.src_pin }}] [get_bd_intf_pins {{ e.dst_pin }}]
{% endfor %}

# === AXIS network: instance -> fabric TX ===
{% for e in axis_to_fabric|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ e.src_pin }}] [get_bd_intf_pins {{ e.dst_pin }}]
{% endfor %}

# === AXIS network: fabric RX -> instance ===
{% for e in axis_from_fabric|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ e.src_pin }}] [get_bd_intf_pins {{ e.dst_pin }}]
{% endfor %}

# === AXI Register Slice terminators for UNUSED memory endpoints ===
# A terminator only has to present an idle master to its unused NoC port, so
# it is held in reset for good: VALIDs stay low and no transaction is ever
# issued. Wiring it to the reset spine instead bought nothing but fanout to
# cells scattered next to their NoC ports, and the timing paths to reach them.
{% if axi_terminators|default([]) %}
set term_rst_asserted [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 term_rst_asserted]
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] $term_rst_asserted
{% endif %}
{% for t in axi_terminators|default([]) %}
# {{ t.name }} -> {{ t.dst }}
set {{ t.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_register_slice:2.1 {{ t.name }} ]

connect_bd_net [get_bd_pins {{ t.name }}/aclk]    [get_bd_pins {{ t.clk|default('user_clk') }}]
connect_bd_net [get_bd_pins {{ t.name }}/aresetn] [get_bd_pins term_rst_asserted/dout]

# Leave S_AXI unconnected on purpose

# Connect M_AXI to the free destination pin
connect_bd_intf_net [get_bd_intf_pins {{ t.name }}/M_AXI] [get_bd_intf_pins {{ t.dst }}]

{% endfor %}


# === HOST aggregation: SmartConnect tree -> QDMA_SLAVE_BRIDGE ===
{% for c in host_direct|default([]) %}
connect_bd_intf_net [get_bd_intf_pins {{ c.src_pin }}] [get_bd_intf_pins {{ c.dst_pin }}]
{% endfor %}

# HOST SmartConnect nodes (if any)
{% for n in host_smart_nodes|default([]) %}
# {{ n.name }} (NUM_SI={{ n.num_si }}, NUM_MI=1)
set {{ n.name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 {{ n.name }} ]
set_property -dict [list \
  CONFIG.NUM_CLKS {1} \
  CONFIG.NUM_MI   {1} \
  CONFIG.NUM_SI   {{ "{" ~ n.num_si ~ "}" }} \
] ${{ n.name }}
connect_bd_net [get_bd_pins {{ n.name }}/aclk]    [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ n.name }}/aresetn] [get_bd_pins ilreduced_logic_0/Res]
{% for si in n.si %}
connect_bd_intf_net \
  [get_bd_intf_pins {{ si.src }}] \
  [get_bd_intf_pins {{ n.name }}/S{{ "%02d"|format(si.slot) }}_AXI]
{% endfor %}
{% endfor %}

# HOST SmartConnect root to NoC sink
{% for r in host_smart_roots|default([]) %}
connect_bd_intf_net \
  [get_bd_intf_pins {{ r.sc_name }}/M00_AXI] \
  [get_bd_intf_pins {{ r.dst_pin }}]
{% endfor %}


# === NoC port guards ===
# Every kernel AXI4 master that reaches a NoC port of the region on its own (DDR, host, virtual
# ports) goes through a guard (amd.com:slash:noc_guard) that follows the HBM strip's BLOCK and
# FORCE: under FORCE it finishes the write data the NoC is owed and drops every response, so the
# NMU can be emptied whatever the kernel does before the region is reconfigured or reset. HBM
# ports need none (the static strip does it). user_drained is the AND of the guards' drained.
# A shell without the user_force port (one built before the guards) gets none.
proc slash_add_noc_guard {name src clk rst} {
    set mp  [get_bd_intf_pins $src]
    set net [get_bd_intf_nets -quiet -of_objects $mp]
    if {$net eq ""} { return "" }
    set dst [get_bd_intf_pins -of_objects $net -filter {MODE == Slave}]
    set idw [get_property CONFIG.ID_WIDTH $mp]
    if {$idw eq "" || $idw < 1} { set idw 1 }
    delete_bd_objs $net
    set g [create_bd_cell -type ip -vlnv amd.com:slash:noc_guard:1.0 $name]
    set_property -dict [list CONFIG.DATA_WIDTH [get_property CONFIG.DATA_WIDTH $mp] CONFIG.ADDR_WIDTH [get_property CONFIG.ADDR_WIDTH $mp] CONFIG.ID_WIDTH $idw] $g
    connect_bd_intf_net $mp [get_bd_intf_pins $name/s_axi]
    connect_bd_intf_net [get_bd_intf_pins $name/m_axi] $dst
    connect_bd_net [get_bd_pins $name/aclk] [get_bd_pins $clk]
    connect_bd_net [get_bd_pins $name/aresetn] [get_bd_pins $rst]
    connect_bd_net [get_bd_ports user_block] [get_bd_pins $name/block_in]
    connect_bd_net [get_bd_ports user_force] [get_bd_pins $name/force_in]
    return [get_bd_pins $name/drained]
}
if {[get_bd_ports -quiet user_force] ne ""} {
    set slash_guard_drained {}
{% for g in noc_guards|default([]) %}
    set d [slash_add_noc_guard {{ g.name }} {{ g.src_pin }} {{ g.clk_pin }} {{ g.rst_pin }}]
    if {$d ne ""} { lappend slash_guard_drained $d }
{% endfor %}
    if {[llength $slash_guard_drained]} {
        create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconcat:1.0 guard_drained_cat
        set_property CONFIG.NUM_PORTS [llength $slash_guard_drained] [get_bd_cells guard_drained_cat]
        create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilreduced_logic:1.0 guard_drained_and
        set_property -dict [list CONFIG.C_OPERATION {and} CONFIG.C_SIZE [llength $slash_guard_drained]] [get_bd_cells guard_drained_and]
        set i 0
        foreach d $slash_guard_drained {
            connect_bd_net $d [get_bd_pins guard_drained_cat/In$i]
            incr i
        }
        connect_bd_net [get_bd_pins guard_drained_cat/dout] [get_bd_pins guard_drained_and/Op1]
        connect_bd_net [get_bd_pins guard_drained_and/Res] [get_bd_ports user_drained]
    } else {
        # No guard: drained whenever the region is out of reset, as an idle guard is. The port
        # must stay a scalar, as in the static: a [0:0] source (ilconstant, proc_sys_reset)
        # turns it into user_drained[0], which no longer matches the static's partition pin
        # (Netlist 29-5, then Place 30-8423). ilreduced_logic's Res is a scalar.
        create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilreduced_logic:1.0 guard_drained_and
        set_property -dict [list CONFIG.C_OPERATION {and} CONFIG.C_SIZE {1}] [get_bd_cells guard_drained_and]
        connect_bd_net [get_bd_pins rst_spine_sync/peripheral_aresetn] [get_bd_pins guard_drained_and/Op1]
        connect_bd_net [get_bd_pins guard_drained_and/Res] [get_bd_ports user_drained]
    }
}

# === Pipelines on every kernel data path ===
# A kernel can be placed anywhere in the region, but what its data ports connect to is fixed or
# shared: the HBM SmartConnects next to the strip, the NoC guards and SmartConnects in front of the
# NoC ports, other kernels. Each kernel AXI4 master and each stream gets a pipeline of the linker's
# own in between (amd.com:slash:axi_pipe / axis_pipe: inputs captured raw on flops, readies from
# flops, one beat per cycle), so that the path closes timing at any user clock wherever the kernel
# is: what fails timing can then only be inside a kernel. Paths into the HBM SmartConnects get
# none: kernel and SmartConnect are both held in SLR2, and 64 wide pipes there crowd out the HBM
# SmartConnects themselves (perf, 2026-11-25: boundary WNS -1.56 ns with them, met without).
proc slash_pipe_rst {inst} {
    if {[get_bd_cells -quiet rst_leaf_$inst] ne ""} { return [get_bd_pins rst_leaf_$inst/Q] }
    return [get_bd_pins ilreduced_logic_0/Res]
}
proc slash_cfg {pin key {dflt 0}} {
    set v [get_property CONFIG.$key $pin]
    if {$v eq ""} { return $dflt }
    return $v
}
proc slash_pipe_kernel_masters {kernels} {
    set n 0
    foreach inst $kernels {
        set cell [get_bd_cells -quiet $inst]
        if {$cell eq ""} { continue }
        foreach mp [get_bd_intf_pins -quiet -of_objects $cell -filter {MODE == Master && VLNV =~ "xilinx.com:interface:aximm_rtl:*"}] {
            set net [get_bd_intf_nets -quiet -of_objects $mp]
            if {$net eq ""} { continue }
            set dst [get_bd_intf_pins -quiet -of_objects $net -filter {MODE == Slave}]
            if {$dst eq ""} { set dst [get_bd_intf_ports -quiet -of_objects $net] }
            if {$dst eq ""} { continue }
            set peer [get_property NAME [get_bd_cells -quiet -of_objects $dst]]
            if {[string match "hbm_*" $peer]} { continue }
            set stages 2
            set name "dpipe_${inst}_[get_property NAME $mp]"
            set cfg [list CONFIG.DATA_WIDTH [slash_cfg $mp DATA_WIDTH 32] CONFIG.ADDR_WIDTH [slash_cfg $mp ADDR_WIDTH 64] \
                CONFIG.ID_WIDTH [slash_cfg $mp ID_WIDTH] CONFIG.AWUSER_WIDTH [slash_cfg $mp AWUSER_WIDTH] \
                CONFIG.ARUSER_WIDTH [slash_cfg $mp ARUSER_WIDTH] CONFIG.WUSER_WIDTH [slash_cfg $mp WUSER_WIDTH] \
                CONFIG.RUSER_WIDTH [slash_cfg $mp RUSER_WIDTH] CONFIG.BUSER_WIDTH [slash_cfg $mp BUSER_WIDTH] \
                CONFIG.STAGES $stages]
            delete_bd_objs $net
            set p [create_bd_cell -type ip -vlnv amd.com:slash:axi_pipe:1.0 $name]
            set_property -dict $cfg $p
            connect_bd_net [get_bd_pins user_clk] [get_bd_pins $name/aclk]
            connect_bd_net [slash_pipe_rst $inst] [get_bd_pins $name/aresetn]
            connect_bd_intf_net $mp [get_bd_intf_pins $name/s_axi]
            connect_bd_intf_net [get_bd_intf_pins $name/m_axi] $dst
            incr n
        }
        # Streams: every stream a kernel drives, and every stream into a kernel from outside the
        # kernels (a network port); a kernel-to-kernel stream gets one pipe, at its source.
        foreach sp [get_bd_intf_pins -quiet -of_objects $cell -filter {VLNV =~ "xilinx.com:interface:axis_rtl:*"}] {
            set net [get_bd_intf_nets -quiet -of_objects $sp]
            if {$net eq ""} { continue }
            set mode [get_property MODE $sp]
            if {$mode eq "Master"} {
                set src $sp
                set dst [get_bd_intf_pins -quiet -of_objects $net -filter {MODE == Slave}]
                if {$dst eq ""} { set dst [get_bd_intf_ports -quiet -of_objects $net] }
            } else {
                set src [get_bd_intf_pins -quiet -of_objects $net -filter {MODE == Master}]
                if {$src ne "" && [lsearch -exact $kernels [get_property NAME [get_bd_cells -quiet -of_objects $src]]] >= 0} { continue }
                if {$src eq ""} { set src [get_bd_intf_ports -quiet -of_objects $net] }
                set dst $sp
            }
            if {$src eq "" || $dst eq ""} { continue }
            set name "spipe_${inst}_[get_property NAME $sp]"
            set cfg [list CONFIG.TDATA_NUM_BYTES [slash_cfg $src TDATA_NUM_BYTES 1] CONFIG.HAS_TKEEP [slash_cfg $src HAS_TKEEP] \
                CONFIG.HAS_TSTRB [slash_cfg $src HAS_TSTRB] CONFIG.HAS_TLAST [slash_cfg $src HAS_TLAST] \
                CONFIG.TUSER_WIDTH [slash_cfg $src TUSER_WIDTH] CONFIG.TID_WIDTH [slash_cfg $src TID_WIDTH] \
                CONFIG.TDEST_WIDTH [slash_cfg $src TDEST_WIDTH] CONFIG.STAGES 2]
            delete_bd_objs $net
            set p [create_bd_cell -type ip -vlnv amd.com:slash:axis_pipe:1.0 $name]
            set_property -dict $cfg $p
            connect_bd_net [get_bd_pins user_clk] [get_bd_pins $name/aclk]
            connect_bd_net [slash_pipe_rst $inst] [get_bd_pins $name/aresetn]
            connect_bd_intf_net $src [get_bd_intf_pins $name/s_axis]
            connect_bd_intf_net [get_bd_intf_pins $name/m_axis] $dst
            incr n
        }
    }
    puts "INFO: slash data-path pipelines: $n"
}
slash_pipe_kernel_masters [list {% for inst in instances|default({}) %}{{ inst }} {% endfor %}]

# === Optional AXIS ILA debug ===
{% if debug_axis_ila_enabled|default(false) %}
set {{ debug_axis_ila_name }} [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_ila:1.3 {{ debug_axis_ila_name }} ]
set_property -dict [list \
  CONFIG.C_MON_TYPE {Interface_Monitor} \
  CONFIG.C_NUM_MONITOR_SLOTS {{ "{" ~ debug_axis_ila_num_slots ~ "}" }} \
] [get_bd_cells {{ debug_axis_ila_name }}]
{% for s in debug_axis_ila_slots %}
set_property CONFIG.C_SLOT_{{ s.idx }}_INTF_TYPE {{ "{" ~ s.intf_type ~ "}" }} [get_bd_cells {{ debug_axis_ila_name }}]
{% endfor %}
connect_bd_net [get_bd_pins {{ debug_axis_ila_name }}/clk] [get_bd_pins user_clk]
connect_bd_net [get_bd_pins {{ debug_axis_ila_name }}/resetn] [get_bd_pins ilreduced_logic_0/Res]
{% for s in debug_axis_ila_slots %}
connect_bd_intf_net [get_bd_intf_pins {{ debug_axis_ila_name }}/{{ s.slot_pin }}] [get_bd_intf_pins {{ s.src_pin }}]
{% endfor %}
{% endif %}

# === AXI-Lite address map ===
{% for a in axilite_addr %}
assign_bd_address -offset {{ "0x%012X"|format(a.offset) }} -range {{ "0x%08X"|format(a.range)  }} -target_address_space [get_bd_addr_spaces {{ a.addr_space }}] [get_bd_addr_segs {{ a.inst }}/{{ a.busif }}/{{ a.segment }}] -force
{% endfor %}

# === Assign all other addresses ===
assign_bd_address
validate_bd_design
save_bd_design
# Run after BD propagation: report actual interface properties, not assumptions
# about clock frequency inferred from the HBM memory's physical clock.
{% if hbm_root_create|default([]) %}
foreach domain {user static} {
    if {[get_property CONFIG.C_EXT_RESET_HIGH [get_bd_cells hbm_reset_$domain]] != 0 ||
        [get_property CONFIG.C_AUX_RESET_HIGH [get_bd_cells hbm_reset_$domain]] != 1} {
        error "HBM reset requires active-low arstn and active-high auxiliary reset tied low"
    }
}
# Inspect the expanded SmartConnect sub-design, not just its external pins.
# Both integer and fractional clock ratios must use the asynchronous FIFO.
# Fail closed on a tool-version change instead of silently accepting a narrow
# FIFO or a synchronous crossing that becomes unsafe after runtime downclocking.
proc slash_check_hbm_cdc {cell width target_width} {
    set parent [current_bd_design]
    set component [get_property CONFIG.Component_Name [get_bd_cells $cell]]
    set nested [get_files -all -quiet */${component}/bd_0/*.bd]
    if {[llength $nested] != 1} {
        error "HBM: cannot find expanded SmartConnect for $cell"
    }
    set design [file rootname [file tail [lindex $nested 0]]]
    try {
        current_bd_design [get_bd_designs $design]
        # A READ_ONLY or WRITE_ONLY master makes SmartConnect omit the unused
        # direction's nodes entirely, so inspect the channels that exist rather
        # than assuming all five. HLS declares a single direction whenever a
        # pointer argument is only read or only written, which is the common
        # case, not an edge case.
        set present {}
        foreach channel {ar aw w r b} {
            if {[llength [get_bd_cells -quiet s00_nodes/s00_${channel}_node]]} {
                lappend present $channel
            }
        }
        # Fail loudly rather than degrade into verifying nothing.
        if {![llength $present]} {
            error "HBM $cell: no AXI channel nodes found; cannot verify the CDC"
        }
        if {[lsearch -exact $present r] < 0 && [lsearch -exact $present w] < 0} {
            error "HBM $cell: no read or write data channel; cannot verify the payload width"
        }
        foreach channel $present {
            set node [get_bd_cells s00_nodes/s00_${channel}_node]
            if {[get_property CONFIG.ACLK_RELATIONSHIP $node] != 0 ||
                [get_property CONFIG.SYNCHRONIZATION_STAGES $node] < 3} {
                error "HBM $cell/$channel: expected asynchronous CDC with >=3 synchronization stages"
            }
        }
        set converter [get_bd_cells -quiet s00_entry_pipeline/s00_si_converter]
        foreach {direction channel} {R r W w} {
            if {![llength $converter] || [lsearch -exact $present $channel] < 0} {
                continue
            }
            if {[get_property CONFIG.${direction}DATA_WIDTH $converter] != $width ||
                [get_property CONFIG.MSC000_${direction}DATA_WIDTH $converter] != $target_width} {
                error "HBM $cell: unexpected $direction converter widths"
            }
        }
        # USER_WIDTH describes AXI sideband storage, not the data payload.
        foreach channel {r w} {
            if {[lsearch -exact $present $channel] < 0} {
                continue
            }
            if {8 * [get_property CONFIG.MAX_PAYLD_BYTES [get_bd_cells s00_nodes/s00_${channel}_node]] != $width} {
                error "HBM $cell/$channel: asynchronous payload width changed"
            }
        }
        puts "HBM_CDC $cell: verified asynchronous CDC on AXI channels \[$present\]; read/write payload width $width"
    } finally {
        current_bd_design $parent
    }
}
{% endif %}
{% for r in hbm_root_create|default([]) %}
slash_check_hbm_cdc {{ r.name }} {{ r.width }} {{ 256 if r.merged else r.width }}
foreach endpoint { {{ r.name }}_bnd/s_axi {{ r.name }}_bnd/m_axi } {
    if {[get_property CONFIG.DATA_WIDTH [get_bd_intf_pins $endpoint]] != 256 ||
        [get_property CONFIG.FREQ_HZ [get_bd_intf_pins $endpoint]] != [get_property CONFIG.FREQ_HZ [get_bd_ports static_region_clk]]} {
        error "HBM{{ r.idx }}: boundary IP must be 256-bit in the static clock domain"
    }
}
if {[get_bd_nets -of_objects [get_bd_pins {{ r.name }}_bnd/aclk]] ne [get_bd_nets -of_objects [get_bd_ports static_region_clk]] ||
    [get_bd_nets -of_objects [get_bd_pins {{ r.name }}_bnd/aresetn]] ne [get_bd_nets -of_objects [get_bd_pins hbm_reset_static/interconnect_aresetn]]} {
    error "HBM{{ r.idx }}: boundary IP clock/reset wiring changed"
}
{% if r.merged %}
if {[get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ r.name }}/S00_AXI]] != {{ r.width }} ||
    [get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ r.name }}/M00_AXI]] != 256 ||
    [get_property CONFIG.FREQ_HZ [get_bd_intf_pins {{ r.name }}/S00_AXI]] != [get_property CONFIG.FREQ_HZ [get_bd_ports user_clk]] ||
    [get_property CONFIG.FREQ_HZ [get_bd_intf_pins {{ r.name }}/M00_AXI]] != [get_property CONFIG.FREQ_HZ [get_bd_ports static_region_clk]]} {
    error "HBM{{ r.idx }}: merged SmartConnect interface contract changed"
}
{% else %}
foreach endpoint { {{ r.name }}/M00_AXI {{ r.name }}_wide/S_AXI {{ r.name }}_wide/M_AXI } {
    if {[get_property CONFIG.DATA_WIDTH [get_bd_intf_pins $endpoint]] != {{ r.width }}} {
        error "HBM{{ r.idx }}: wide CDC boundary changed at $endpoint"
    }
}
{% if r.dwidth_name %}
if {[get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ r.dwidth_name }}/S00_AXI]] != {{ r.width }} ||
    [get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ r.dwidth_name }}/M00_AXI]] != 256 ||
    [get_property CONFIG.FREQ_HZ [get_bd_intf_pins {{ r.dwidth_name }}/S00_AXI]] != [get_property CONFIG.FREQ_HZ [get_bd_ports static_region_clk]] ||
    [get_property CONFIG.FREQ_HZ [get_bd_intf_pins {{ r.dwidth_name }}/M00_AXI]] != [get_property CONFIG.FREQ_HZ [get_bd_ports static_region_clk]]} {
    error "HBM{{ r.idx }}: width conversion must run entirely at the static clock"
}
{% endif %}
{% endif %}
if {[get_property CONFIG.DATA_WIDTH [get_bd_intf_ports {{ r.dst_port }}]] != 256} {
    error "HBM{{ r.idx }}: incompatible static shell data width"
}
set hbm_static_hz [get_property CONFIG.FREQ_HZ [get_bd_ports static_region_clk]]
{% for s in r.sources %}
set hbm_source_hz [get_property CONFIG.FREQ_HZ [get_bd_intf_pins {{ s.src }}]]
if {[get_property CONFIG.DATA_WIDTH [get_bd_intf_pins {{ s.src }}]] != {{ s.width }}} {
    error "{{ s.src }}: interface width differs from component.xml"
}
set hbm_limit_gbs [expr {min({{ s.width }} * double($hbm_source_hz), 256 * double($hbm_static_hz)) / 8e9}]
puts "HBM_PATH {{ s.src }}: {{ s.width }} bit @ $hbm_source_hz Hz -> {{ r.width }}-bit async CDC -> {{ "merged SmartConnect + 256-bit output register slice" if r.merged else "static-domain conversion" }} -> {{ r.dst_port }}: 256 bit @ $hbm_static_hz Hz; single-source ceiling $hbm_limit_gbs GB/s (BD frequencies; shared channel, protocol and memory efficiency excluded)"
{% endfor %}
{% endfor %}

# current_bd_design [get_bd_designs top]
# validate_bd_design
# save_bd_design
