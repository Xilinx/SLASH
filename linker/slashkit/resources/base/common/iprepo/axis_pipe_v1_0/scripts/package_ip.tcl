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
# Package slash_axis_pipe as amd.com:slash:axis_pipe:1.0:  vivado -mode batch -source package_ip.tcl
set ipdir [file normalize [file join [file dirname [info script]] ..]]
create_project -in_memory -part xcv80-lsva4737-2MHP-e-S
add_files [glob $ipdir/hdl/*.sv]
set_property top slash_axis_pipe [current_fileset]
update_compile_order -fileset sources_1
ipx::package_project -root_dir $ipdir -vendor amd.com -library slash -taxonomy /SLASH \
  -import_files false -set_current true -force
set c [ipx::current_core]
set_property name axis_pipe $c
set_property version 1.0 $c
set_property core_revision 1 $c
set_property display_name {SLASH AXI4-Stream pipeline} $c
set_property description {AXI4-Stream pipeline for streams between kernels: STAGES stages, every input captured raw on one flop, ready from a flop. Closes timing over any distance in the user region.} $c
set_property supported_families {versal Production} $c
foreach p {TDATA_NUM_BYTES HAS_TKEEP HAS_TSTRB HAS_TLAST TUSER_WIDTH TID_WIDTH TDEST_WIDTH STAGES} {
  set_property value_resolve_type user [ipx::get_user_parameters $p -of $c]
}
set clk [ipx::get_bus_interfaces aclk -of $c]
ipx::add_bus_parameter ASSOCIATED_BUSIF $clk
set_property value s_axis:m_axis [ipx::get_bus_parameters ASSOCIATED_BUSIF -of $clk]
ipx::add_bus_parameter ASSOCIATED_RESET $clk
set_property value aresetn [ipx::get_bus_parameters ASSOCIATED_RESET -of $clk]
foreach {p cond} {tkeep {$HAS_TKEEP == 1} tstrb {$HAS_TSTRB == 1} tlast {$HAS_TLAST == 1} tuser {$TUSER_WIDTH > 0} tid {$TID_WIDTH > 0} tdest {$TDEST_WIDTH > 0}} {
  foreach side {s_axis m_axis} {
    set port [ipx::get_ports ${side}_$p -of $c]
    set_property enablement_dependency $cond $port
    if {$side eq "s_axis"} { set_property driver_value 0 $port }
  }
}
foreach bi [ipx::get_bus_interfaces -of $c] { puts "BUSIF [get_property name $bi] [get_property bus_type_name $bi] [get_property interface_mode $bi]" }
ipx::create_xgui_files $c
ipx::update_checksums $c
ipx::check_integrity $c
ipx::save_core $c

