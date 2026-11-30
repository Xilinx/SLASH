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

proc build_project {{proj_name "user"} {jobs 14}} {
  puts "INFO: Using proj_name='$proj_name' and jobs='$jobs'"

  # Ensure top BD is generated
  generate_target all [get_files "top.bd"]

  # Static/base configuration
  create_pr_configuration -name config_1 \
    -partitions [list \
      top_i/slash:slash_base_inst_0 \
      top_i/service_layer:service_layer_inst_0 \
    ]

  # Parent impl run remains 'impl_1'
  set_property PR_CONFIGURATION config_1 [get_runs impl_1]
  set_property strategy Performance_NetDelay_high [get_runs impl_1]
  # Margin: post-route physical optimisation only commits improvements, so a static that closes
  # with a few picoseconds to spare gets what it can; it adds no constraint a module build inherits.
  set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.IS_ENABLED true [get_runs impl_1]
  set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.ARGS.DIRECTIVE AggressiveExplore [get_runs impl_1]
  set_property STEPS.OPT_DESIGN.TCL.POST         [get_files *opt.post.tcl]                [get_runs impl_1]
  set_property STEPS.PLACE_DESIGN.TCL.PRE        [get_files *place.pre.tcl]               [get_runs impl_1]
  set_property STEPS.WRITE_DEVICE_IMAGE.TCL.PRE  [get_files *write_device_image.pre.tcl]  [get_runs impl_1]

  # Launch and wait
  launch_runs impl_1 -to_step write_bitstream -jobs $jobs
  wait_on_run impl_1
  open_run impl_1

  set timing_report_file [file join [file normalize [pwd]] "report_timing_${proj_name}.txt"]
  report_timing_summary -delay_type min_max -check_timing_verbose -max_paths 1 -input_pins -routable_nets -file $timing_report_file
  puts "TIMING REPORT: $timing_report_file"

  # The NoC solution of the implemented design. The solve while the block design is generated can
  # run into the solver's time limit and report a relaxed solution (Ipconfig 75-4216) even when the
  # one that is implemented meets every requested bandwidth; this checks the one that ships.
  set noc_qos_file [file join [file normalize [pwd]] "report_noc_qos_${proj_name}.txt"]
  report_noc_qos -file $noc_qos_file
  set noc_fh [open $noc_qos_file r]
  set noc_txt [read $noc_fh]
  close $noc_fh
  if {[regexp {Status: OPTIMAL} $noc_txt]} {
    puts "INFO: NoC QoS of the implemented design: OPTIMAL ($noc_qos_file)"
  } else {
    puts "CRITICAL WARNING: NoC QoS of the implemented design is not OPTIMAL; see $noc_qos_file"
  }
  
  set impl_output_dir [get_property DIRECTORY [current_run]]
  write_abstract_shell -cell top_i/slash -force [file join $impl_output_dir "static_shell_slash.dcp"]
  write_abstract_shell -cell top_i/service_layer -force [file join $impl_output_dir "static_shell_service_layer.dcp"]

  # Boot image with an empty (greybox) service layer, so the PLM starts no DCMAC GT quad at boot
  # (see common/scripts/greybox_service_boot.tcl). SLASH_SERVICE_BOOT_GREYBOX=1/0 turns it on/off;
  # by default it is on for SLASH_DEFAULT_RM=lite builds. Runs in its own Vivado on the run's
  # checkpoints, so the design open here is closed first.
  set greysl [expr {[info exists ::env(SLASH_DEFAULT_RM)] && $::env(SLASH_DEFAULT_RM) eq "lite"}]
  if {[info exists ::env(SLASH_SERVICE_BOOT_GREYBOX)]} {
    set greysl [expr {$::env(SLASH_SERVICE_BOOT_GREYBOX) ne "" && $::env(SLASH_SERVICE_BOOT_GREYBOX) ne "0"}]
  }
  if {$greysl} {
    set greysl_tcl [file normalize [file join [file dirname [info script]] ".." ".." "common" "scripts" "greybox_service_boot.tcl"]]
    set greysl_log [file join $impl_output_dir "greysl.log"]
    close_design
    puts "INFO: Greybox service-layer boot image: $greysl_log"
    if {[catch {exec [file join $::env(XILINX_VIVADO) bin vivado] -mode batch -nojournal -nolog \
          -source $greysl_tcl -tclargs $impl_output_dir {*}[get_property ip_repo_paths [current_project]] \
          >& $greysl_log} err]} {
      catch {exec grep "GREYSL" $greysl_log} msgs
      error "ERROR: greybox service-layer boot image failed (full boot image left in place); see $greysl_log\n$msgs"
    }
    catch {exec grep "GREYSL" $greysl_log} msgs
    puts $msgs
  }

  puts "INFO: Implementation complete for run 'impl_1'."
}
