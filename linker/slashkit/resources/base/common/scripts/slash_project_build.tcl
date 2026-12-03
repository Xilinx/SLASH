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

proc _slash_usage {} {
    return "Expected -tclargs: --project-name <name> --ip-repo <path> --static-shell-dcp <path> --base-bd <path> --linker-results-dir <path> --rm-work-dir <path> --artifact-out-dir <path> --util-report-file <path> --jobs <n> --pre-synth-tcl <path> ..."
}

proc _require_file {path label} {
    if {![file exists $path]} {
        error "Missing ${label}: $path"
    }
}

proc _require_dir {path label} {
    if {![file isdirectory $path]} {
        error "Missing ${label}: $path"
    }
}

array set opts {
    --project-name ""
    --ip-repo ""
    --static-shell-dcp ""
    --base-bd ""
    --linker-results-dir ""
    --rm-work-dir ""
    --artifact-out-dir ""
    --util-report-file ""
    --user-clock-xdc ""
    --user-clock-hz ""
    --floorplan-xdc ""
    --jobs 8
}

set pre_synth_tcls [list]

set idx 0
while {$idx < [llength $argv]} {
    set key [lindex $argv $idx]
    if {$key eq "--pre-synth-tcl"} {
        incr idx
        if {$idx >= [llength $argv]} {
            error "Missing value for '$key'. [_slash_usage]"
        }
        set pre_synth_tcl [lindex $argv $idx]
        if {$pre_synth_tcl eq ""} {
            error "Empty value for '$key'. [_slash_usage]"
        }
        lappend pre_synth_tcls [file normalize $pre_synth_tcl]
        incr idx
        continue
    }
    if {![info exists opts($key)]} {
        error "Unknown argument '$key'. [_slash_usage]"
    }
    incr idx
    if {$idx >= [llength $argv]} {
        error "Missing value for '$key'. [_slash_usage]"
    }
    set opts($key) [lindex $argv $idx]
    incr idx
}

foreach req {--project-name --ip-repo --static-shell-dcp --base-bd --linker-results-dir --rm-work-dir --artifact-out-dir --util-report-file} {
    if {$opts($req) eq ""} {
        error "Missing required argument '$req'. [_slash_usage]"
    }
}

set proj_name $opts(--project-name)
set ip_repo [file normalize $opts(--ip-repo)]
set static_shell_dcp [file normalize $opts(--static-shell-dcp)]
set base_bd [file normalize $opts(--base-bd)]
set linker_results_dir [file normalize $opts(--linker-results-dir)]
set rm_work_dir $opts(--rm-work-dir)
set artifact_out_dir $opts(--artifact-out-dir)
set util_report_file $opts(--util-report-file)
set user_clock_xdc $opts(--user-clock-xdc)
if {$user_clock_xdc ne ""} {
    set user_clock_xdc [file normalize $user_clock_xdc]
}
set floorplan_xdc $opts(--floorplan-xdc)
if {$floorplan_xdc ne ""} {
    set floorplan_xdc [file normalize $floorplan_xdc]
}
set user_clock_hz $opts(--user-clock-hz)
if {$user_clock_hz ne "" && ![string is integer -strict $user_clock_hz]} {
    error "Value for '--user-clock-hz' must be an integer, got '$user_clock_hz'."
}
set jobs $opts(--jobs)

file mkdir $rm_work_dir
file mkdir $artifact_out_dir
file mkdir [file dirname $util_report_file]
set rm_work_dir [file normalize $rm_work_dir]
set artifact_out_dir [file normalize $artifact_out_dir]
set util_report_file [file normalize $util_report_file]
set timing_report_file [file join $rm_work_dir "report_timing_${proj_name}.txt"]
set ltx_file [file join $artifact_out_dir "top_i_slash_slash_${proj_name}_inst_0_hw_probes.ltx"]

set generated_bd_tcl [file join $linker_results_dir "slash.tcl"]

_require_file $ip_repo "IP repository directory"
_require_file $static_shell_dcp "static shell DCP"
_require_file $base_bd "installed slash_base BD"
_require_file $generated_bd_tcl "generated slash BD Tcl"
foreach pre_synth_tcl $pre_synth_tcls {
    _require_file $pre_synth_tcl "pre-synth Tcl"
}

puts "PROJECT NAME:      $proj_name"
puts "IP REPO:           $ip_repo"
puts "LINKER RESULTS:    $linker_results_dir"
puts "RM WORK DIR:       $rm_work_dir"
puts "ARTIFACT OUT DIR:  $artifact_out_dir"
puts "UTIL REPORT FILE:  $util_report_file"
puts "TIMING REPORT:     $timing_report_file"
puts "HW PROBES LTX:     $ltx_file"
puts "JOBS:              $jobs"
puts "PRE-SYNTH TCLS:    $pre_synth_tcls"

set slash_proj_name "slash_${proj_name}"
set slash_rm_name "${slash_proj_name}_rm"

create_project $slash_proj_name $rm_work_dir -part xcv80-lsva4737-2MHP-e-S -force

set_property ip_repo_paths [list $ip_repo] [current_project]
update_ip_catalog
add_files $static_shell_dcp
import_files $base_bd
set_property PR_FLOW 1 [current_project]
set_property DESIGN_MODE GateLvl [current_fileset]
set_property top top_wrapper [current_fileset]

create_partition_def -name $slash_proj_name -module slash_base
create_reconfig_module -name $slash_rm_name -partition_def [get_partition_defs $slash_proj_name] -define_from slash_base

create_pr_configuration -name config_1 -partitions [list top_i/slash:$slash_rm_name]
set_property USE_BLACKBOX 0 [get_pr_configuration config_1]
set_property PR_CONFIGURATION config_1 [get_runs impl_1]

set imported_bd [file join $rm_work_dir "${slash_proj_name}.srcs" "sources_1" "bd" "slash_base" "slash_base.bd"]
open_bd_design $imported_bd
foreach p [get_bd_intf_ports] {
    set_property HDL_ATTRIBUTE.LOCKED {TRUE} $p
}

# Retarget the reconfigurable module's clock port to the requested user-clock
# frequency before the kernels are added. slash_base.bd hardcodes user_clk at
# 200 MHz, so without this every AXI IP inside the RM is configured -- and the
# out-of-context constraints the module's synthesis run is timed against are
# derived -- for 200 MHz regardless of what --clock-hz asked for. The generated
# BD Tcl ends in validate_bd_design, which propagates this to everything
# connected downstream, so the retarget has to happen first.
#
# Only user_clk moves. The AXI interfaces crossing the partition boundary run on
# static_region_clk and are locked above; they are untouched by this. In the compute shell
# static_region_clk is the scalable HBM boundary clock: the RM is timed at the shell's nominal
# boundary frequency and the linker records what it achieved (BoundaryClockFrequency).
if {$user_clock_hz ne ""} {
    set user_clk_port [get_bd_ports -quiet user_clk]
    if {$user_clk_port eq ""} {
        error "No user_clk port found in $imported_bd; cannot apply --user-clock-hz."
    }
    puts "Retargeting user_clk: [get_property CONFIG.FREQ_HZ $user_clk_port] -> $user_clock_hz Hz"
    set_property CONFIG.FREQ_HZ $user_clock_hz $user_clk_port
}

source $generated_bd_tcl

# Apply the default implementation strategy before sourcing the user pre-synth Tcl, so a
# pre-synth script can override per-step directives (STEPS.*.ARGS.DIRECTIVE) on impl_1.
set_property strategy Congestion_SSI_SpreadLogic_high [get_runs impl_1]

foreach pre_synth_tcl $pre_synth_tcls {
    puts "Sourcing pre-synth Tcl: $pre_synth_tcl"
    source $pre_synth_tcl
}

# Apply the user-region clock timing constraint (create_clock on user_clk),
# derived from the requested --clock-hz target. Scoped to the slash cell so it
# overrides, inside the reconfigurable module only, the 200 MHz clock the
# abstract shell propagates in from the clocking wizard. See
# _generate_user_clock_xdc in project_gen.py for why the override belongs at
# the RM boundary rather than at the wizard output.
if {$user_clock_xdc ne ""} {
    puts "Applying user-clock constraint: $user_clock_xdc"
    _require_file $user_clock_xdc "user-clock XDC"
    add_files -fileset constrs_1 -norecurse $user_clock_xdc
    set_property USED_IN {synthesis implementation} [get_files $user_clock_xdc]
    set_property SCOPED_TO_CELLS {top_i/slash} [get_files $user_clock_xdc]
}

# Apply the [floorplan] pblocks: child pblocks of pblock_slash, which the static
# checkpoint brings in, holding the kernels pinned to each SLR; in the compute
# shell also the USER_SLR_ASSIGNMENT that keeps the HBM-facing logic in SLR2. Implementation
# only, and unscoped because it names pblock_slash and full top_i/slash/... paths.
# LATE, because the checkpoint's own constraints create pblock_slash and then add
# all of top_i/slash to it, which would pull pinned kernels back to the parent.
if {$floorplan_xdc ne ""} {
    puts "Applying floorplan constraints: $floorplan_xdc"
    _require_file $floorplan_xdc "floorplan XDC"
    add_files -fileset constrs_1 -norecurse $floorplan_xdc
    set_property USED_IN {implementation} [get_files $floorplan_xdc]
    set_property PROCESSING_ORDER LATE [get_files $floorplan_xdc]
}

# Where the control path crosses SLRs is decided before placement, not left to the placer: see
# ctrl_slr_pre_place.tcl (the AXI-Lite pipes cross on a flop-to-flop hop).
# The control NoC port's SLR comes from the static (ctrl_noc_slr.txt beside its checkpoint): the
# RM's NoC cells are only placed during place_design. A copy of the hook with that SLR at its top
# is what the run sources.
set ctrl_slr_src [file join [file dirname [file normalize [info script]]] ctrl_slr_pre_place.tcl]
if {[file exists $ctrl_slr_src]} {
    set ctrl_slr_hint ""
    set ctrl_slr_file [file join [file dirname [file normalize $static_shell_dcp]] ctrl_noc_slr.txt]
    if {[file exists $ctrl_slr_file]} {
        set fh [open $ctrl_slr_file r]; set ctrl_slr_hint [string trim [read $fh]]; close $fh
    }
    set ctrl_slr_tcl [file join $rm_work_dir ctrl_slr_pre_place.tcl]
    set fh [open $ctrl_slr_src r]; set body [read $fh]; close $fh
    set fh [open $ctrl_slr_tcl w]; puts $fh "set slash_ctrl_slr_hint {$ctrl_slr_hint}"; puts $fh $body; close $fh
    puts "Control-path SLR hook: $ctrl_slr_tcl (static control NoC SLR: '$ctrl_slr_hint')"
    set_property STEPS.PLACE_DESIGN.TCL.PRE $ctrl_slr_tcl [get_runs impl_1]
}

launch_runs "${slash_rm_name}_synth_1" -jobs $jobs
wait_on_run "${slash_rm_name}_synth_1"

set rm_synth_dcp [file join $rm_work_dir "${slash_proj_name}.runs" "${slash_rm_name}_synth_1" "slash_base.dcp"]
add_files $rm_synth_dcp
set_property SCOPED_TO_CELLS {top_i/slash} [get_files $rm_synth_dcp]

launch_runs impl_1 -jobs $jobs
wait_on_run impl_1
open_run impl_1

# The SLR the control-path hook assumed must be where the NoC put the control port.
if {[info exists ctrl_slr_hint] && $ctrl_slr_hint ne ""} {
    set nsu [lindex [get_cells -quiet -hierarchical -filter {NAME =~ top_i/slash/axi_noc_0/* && REF_NAME =~ NOC_NSU*}] 0]
    set nsu_slr [expr {$nsu eq "" ? "" : [get_slrs -quiet -of_objects [get_sites -quiet [get_property -quiet LOC $nsu]]]}]
    if {$nsu_slr ne "SLR$ctrl_slr_hint"} {
        puts "CRITICAL WARNING: control NoC port placed in '$nsu_slr', the static's ctrl_noc_slr.txt says SLR$ctrl_slr_hint: the control-path SLR crossing was planned for the wrong SLR"
    } else {
        puts "Control NoC port in $nsu_slr, as planned"
    }
}

# A module that misses timing by a little gets one more try before the linker settles for a lower
# clock: post-route physical optimisation, which often recovers the last few hundred picoseconds,
# and a hold fix. Only the module's own cells change (the static region is locked); the routed
# checkpoint is rewritten so that pr_verify and the probes see the improved design. Further than
# timing_retry_limit_ns away, a retry would not close the gap and only costs time.
set timing_retry_limit_ns -0.5
set routed_dcp_run [file join $rm_work_dir "${slash_proj_name}.runs" "impl_1" "top_wrapper_routed.dcp"]
proc _slash_worst {kind} {
    set path [get_timing_paths -quiet -$kind -max_paths 1 -nworst 1]
    if {$path eq ""} { return 0.0 }
    return [get_property SLACK $path]
}
set wns [_slash_worst setup]
set whs [_slash_worst hold]
if {($wns < 0 && $wns >= $timing_retry_limit_ns) || $whs < 0} {
    puts "TIMING_RETRY: WNS $wns ns, WHS $whs ns: post-route phys_opt_design"
    phys_opt_design -directive AggressiveExplore
    if {[_slash_worst hold] < 0} {
        route_design -directive Explore
    }
    puts "TIMING_RETRY: now WNS [_slash_worst setup] ns, WHS [_slash_worst hold] ns"
    write_checkpoint -force $routed_dcp_run
} elseif {$wns < 0} {
    puts "TIMING_RETRY: WNS $wns ns is beyond $timing_retry_limit_ns ns, no retry"
}

# The failing setup paths, for the linker to tell the user which of them are in their kernels and
# which in the logic the linker added: "<clock> <slack_ns> <startpoint pin> <endpoint pin>" per
# line, at most 1000.
set failing_paths_file [file join $rm_work_dir "failing_paths_${proj_name}.txt"]
set failing_fh [open $failing_paths_file w]
foreach path [get_timing_paths -quiet -setup -max_paths 1000 -nworst 1 -slack_lesser_than 0] {
    set clk [get_property ENDPOINT_CLOCK $path]
    puts $failing_fh "$clk [get_property SLACK $path] [get_property STARTPOINT_PIN $path] [get_property ENDPOINT_PIN $path]"
}
close $failing_fh

report_timing_summary -delay_type min_max -check_timing_verbose -max_paths 1 -input_pins -routable_nets -file $timing_report_file

# Worst setup slack of each clock that enters the RM, for the linker's per-clock frequency cap:
# "<role> <clock> <period_ns> <wns_ns>" per line. user is the user clock (the user_clk override);
# boundary is static_region_clk, which in the compute shell is the scalable HBM boundary clock and
# stays constrained at the shell's nominal period. A clock with no timed paths is left out.
set clock_slack_file [file join $rm_work_dir "clock_slack_${proj_name}.txt"]
set clock_slack_fh [open $clock_slack_file w]
foreach {role pin} {user top_i/slash/user_clk boundary top_i/slash/static_region_clk} {
    if {$role eq "user" && [get_clocks -quiet user_clk] ne ""} {
        set clks [get_clocks user_clk]
    } else {
        set clks [get_clocks -quiet -of_objects [get_nets -quiet -of_objects [get_pins -quiet $pin]]]
    }
    foreach clk $clks {
        set path [get_timing_paths -quiet -setup -max_paths 1 -nworst 1 -group $clk]
        if {$path eq ""} { continue }
        puts $clock_slack_fh "$role $clk [get_property PERIOD $clk] [get_property SLACK $path]"
    }
}
close $clock_slack_fh

set partial_pdi [file join $artifact_out_dir "top_i_slash_slash_${proj_name}_inst_0_partial.pdi"]
write_device_image -cell top_i/slash -force $partial_pdi

report_utilization -hierarchical -hierarchical_percentages -file $util_report_file

# Exporting the probes from the impl_1 project run segfaults Vivado: a PR/GateLvl project
# has no IPI block design, so the LTX exporter dereferences a null hardware definition
# ([Pfi 67-20] immediately precedes the crash). Re-open the routed checkpoint standalone
# and export from there instead.
close_design
close_project
set routed_dcp [file join $rm_work_dir "${slash_proj_name}.runs" "impl_1" "top_wrapper_routed.dcp"]
_require_file $routed_dcp "routed top checkpoint"

# DFX compatibility check. pr_verify wants no design open, so it runs here,
# after the project is closed and before the probes are exported. See
# slash_prverify.tcl for what it fails on and why that is narrower than
# "pr_verify said no".
source [file join [file dirname [info script]] slash_prverify.tcl]
slash_pr_verify $static_shell_dcp $routed_dcp \
    [file join $rm_work_dir "pr_verify_${proj_name}.rpt"] \
    $partial_pdi "slash RM"

open_checkpoint $routed_dcp
write_debug_probes -cell top_i/slash -file $ltx_file
