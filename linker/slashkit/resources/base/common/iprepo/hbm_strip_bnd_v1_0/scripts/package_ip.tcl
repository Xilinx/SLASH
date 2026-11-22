# Package the HBM strip IP in place: vivado -mode batch -source scripts/package_ip.tcl
# Package the RM-side HBM boundary IP in place: vivado -mode batch -source scripts/package_ip.tcl
set ipdir [file normalize [file join [file dirname [info script]] ..]]
create_project -in_memory -part xcv80-lsva4737-2MHP-e-S
add_files [glob $ipdir/hdl/*.sv]
set_property top hbm_strip_bnd [current_fileset]
update_compile_order -fileset sources_1
ipx::package_project -root_dir $ipdir -vendor amd.com -library slash -taxonomy /SLASH \
  -import_files false -set_current true -force
set c [ipx::current_core]
set_property name hbm_strip_bnd $c
set_property version 1.0 $c
set_property core_revision 1 $c
set_property display_name {HBM strip boundary (RM side)} $c
set_property description {RM side of the HBM strip boundary, in place of a register slice: every boundary signal starts or ends on its own flop and no boundary input fans out to more than a few loads. One beat per cycle on every channel.} $c
set_property supported_families {versal Production} $c
set clk [ipx::get_bus_interfaces aclk -of $c]
ipx::add_bus_parameter ASSOCIATED_BUSIF $clk
set_property value s_axi:m_axi [ipx::get_bus_parameters ASSOCIATED_BUSIF -of $clk]
ipx::add_bus_parameter ASSOCIATED_RESET $clk
set_property value aresetn [ipx::get_bus_parameters ASSOCIATED_RESET -of $clk]
foreach bi [ipx::get_bus_interfaces -of $c] { puts "BUSIF [get_property name $bi] [get_property bus_type_name $bi] [get_property interface_mode $bi]" }
ipx::create_xgui_files $c
ipx::update_checksums $c
ipx::check_integrity $c
ipx::save_core $c

# Make s_axi a transparent bridge to m_axi (no memory map of its own), then refresh the checksums.
ipx::unload_core $ipdir/component.xml
exec python3 $ipdir/scripts/fix_bridge.py $ipdir/component.xml
ipx::open_core $ipdir/component.xml
set c [ipx::current_core]
ipx::update_checksums $c
ipx::check_integrity $c
ipx::save_core $c
