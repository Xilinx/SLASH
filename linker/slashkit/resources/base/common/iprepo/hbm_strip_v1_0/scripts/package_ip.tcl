# Package the HBM strip IP in place: vivado -mode batch -source scripts/package_ip.tcl
# Run scripts/gen_top.py first if the port count changes; then scripts/fix_bridges.py.
set ipdir [file normalize [file join [file dirname [info script]] ..]]
create_project -in_memory -part xcv80-lsva4737-2MHP-e-S
add_files [concat [glob $ipdir/hdl/*.sv] [glob $ipdir/hdl/*.v]]
add_files -fileset constrs_1 $ipdir/constraints/hbm_strip.xdc
set_property used_in_synthesis false [get_files hbm_strip.xdc]
set_property top hbm_strip [current_fileset]
update_compile_order -fileset sources_1
ipx::package_project -root_dir $ipdir -vendor amd.com -library slash -taxonomy /SLASH \
  -import_files false -set_current true -force
set c [ipx::current_core]
set_property name hbm_strip $c
set_property version 1.0 $c
set_property core_revision 9 $c
set_property display_name {HBM strip} $c
set_property description {Static strip between the SLASH user region and the HBM NMUs: 256-bit AXI4 boundary on a scalable boundary clock, LUTRAM clock crossing, 256-bit NMU side on a fixed HBM clock, quiesce and terminate.} $c
set_property supported_families {versal Production} $c
set mm [ipx::get_memory_maps s_axil -of $c]
set ab [ipx::get_address_blocks -of $mm]
set_property name Reg $ab
set_property range 65536 $ab
foreach bi [ipx::get_bus_interfaces -of $c] { puts "BUSIF [get_property name $bi] [get_property bus_type_name $bi] [get_property interface_mode $bi]" }
ipx::create_xgui_files $c
ipx::update_checksums $c
ipx::check_integrity $c
ipx::save_core $c

# Bridge the AXI slaves to their masters, then refresh the checksums of the edited file.
ipx::unload_core $ipdir/component.xml
exec python3 $ipdir/scripts/fix_bridges.py $ipdir/component.xml
ipx::open_core $ipdir/component.xml
set c [ipx::current_core]
ipx::update_checksums $c
ipx::check_integrity $c
ipx::save_core $c
