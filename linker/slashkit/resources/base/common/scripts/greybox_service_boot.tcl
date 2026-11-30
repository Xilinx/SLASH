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

# Service static: a boot image with an empty (greybox) service layer.
#
# Why: when the boot image carries the service layer's contents, the PLM starts the DCMAC GT quads
# at boot, and in about a third of fresh boots one of them then never acknowledges the shutdown
# request of the first service-layer partial load: the PLM hangs with 0x2101003B. With the service
# layer greyboxed in the boot image the PLM only clears PCSR MASK bit1 on those quads (as on unused
# quads) and the service-layer partial sets them up; that has not hung.
# Cost: the QSFPs stay down until a design with a service-layer partial is loaded (networking
# vbins carry one; the build's own top_i_service_layer_service_layer_inst_0_partial.pdi does too).
#
# Only the boot image changes. The static and the user region are locked at routing, so the
# partial images and both abstract shells of the full design still fit it (checked with pr_verify);
# the Logic-UUID is the md5 of the synthesised checkpoint, so it does not change either.
#
#   vivado -mode batch -source greybox_service_boot.tcl -tclargs <impl_1 dir> <ip repo>...
#
# In <impl_1 dir>, after the full implementation run:
#   top_wrapper_greysl_routed.dcp   the routed greybox design
#   top_wrapper.pdi/.bif, top_wrapper_*.rcdo/.rnpi
#                                   the greybox boot image (what slashkit install and bootgen use)
#   top_wrapper_fullsl.pdi/.bif, top_wrapper_fullsl_*.rcdo/.rnpi
#                                   the full design's boot image, kept
#   greysl_pr_verify.txt, greysl_route_status.txt, greysl_timing.txt, greysl_cdo_check.txt
# Exits non-zero, and leaves the full boot image in place, if any check fails.

set impl_dir [file normalize [lindex $argv 0]]
set iprepos [lrange $argv 1 end]
set sl top_i/service_layer
set tag "GREYSL"

proc say {msg} { puts "$::tag: $msg" }
proc die {msg} {
  puts "$::tag ERROR: $msg"
  if {[info exists ::restore] && $::restore} { restore_full }
  exit 1
}

# The boot CDO check. cdoutil takes no xcv80; xcvh1582 is the same die. The PLM starts an NPI block
# (GT quad, but also NoC, XPIO, HBM, ...) with PCSR MASK/CONTROL writes of 0x8041/0x8001 at
# page+0x0/+0x4. Per configuration NPI file of the full image (<full>_*.rnpi) and the greybox one:
#   - a page the full image starts and the greybox one does not is a service-layer block; it may only
#     get unlock (+0xc), MASK 0x2, CONTROL 0, relock, as an unused quad does;
#   - a page both start is the static's; it may get fewer writes in the greybox image (clock
#     buffers that only carried clocks into the service layer), which is reported, not checked;
#   - the greybox image may start no page the full one does not.
# Returns the failures; writes what it found to <report>.
proc npi_writes {f} {
  set w {}
  foreach line [split [exec cdoutil -device xcvh1582 -annotate $f] "\n"] {
    if {[regexp {^\s*write (0x[0-9a-f]+) (0x[0-9a-f]+|0)\s*$} $line -> a v]} {
      lappend w [list [expr {$a & ~0xffff}] [expr {$a & 0xffff}] [expr {$v}]]
    }
  }
  return $w
}
proc check_boot_cdo {full grey report} {
  set log {}; set bad {}; set removed {}; set nstatic 0; set nchanged 0
  foreach f [lsort [glob -nocomplain ${full}_*.rnpi]] {
    if {[string match *_markers* $f]} continue
    set g $grey[string range $f [string length $full] end]
    if {![file exists $g]} { lappend bad "greybox image has no $g"; continue }
    foreach {img fl} [list f $f g $g] {
      set by_$img [dict create]; set st_$img [dict create]
      foreach x [npi_writes $fl] {
        lassign $x pg off v
        dict lappend by_$img $pg [list $off $v]
        if {($off == 0 && $v == 0x8041) || ($off == 4 && $v == 0x8001)} { dict set st_$img $pg 1 }
      }
    }
    foreach pg [dict keys $st_g] {
      if {![dict exists $st_f $pg]} { lappend bad "$g: page [format 0x%08x $pg] is started only in the greybox image" }
    }
    foreach pg [dict keys $st_f] {
      set wg [expr {[dict exists $by_g $pg] ? [dict get $by_g $pg] : {}}]
      if {[dict exists $st_g $pg]} {
        incr nstatic
        if {$wg ne [dict get $by_f $pg]} { incr nchanged; lappend log "$g page [format 0x%08x $pg]: started by both, different writes" }
        continue
      }
      set seq {}
      foreach x $wg {
        lassign $x off v
        lappend seq "+[format 0x%x $off]=[format 0x%x $v]"
        if {!(($off == 0xc) || ($off == 0 && $v == 2) || ($off == 4 && $v == 0))} {
          lappend bad "$g: page [format 0x%08x $pg] gets [format 0x%x $v] at +[format 0x%x $off]"
        }
      }
      lappend removed "$g:[format %08x $pg]"
      lappend log "$g page [format 0x%08x $pg]: started by the full image; greybox writes: [join $seq { }]"
    }
  }
  set fh [open $report w]
  puts $fh [join $log "\n"]
  puts $fh "static pages started by both, with the same writes: [expr {$nstatic - $nchanged}] of $nstatic"
  if {[llength $bad]} { puts $fh "FAIL:\n[join $bad "\n"]" }
  close $fh
  if {![llength $removed]} { puts "$::tag: WARNING: the full boot image starts no block that the greybox one leaves out" }
  puts "$::tag: boot CDO: blocks no longer started at boot: [join $removed { }]; $nstatic started by both ($nchanged with different writes)"
  return $bad
}

# Only the boot CDO check, on two images in <dir>:  -cdo_check <dir> <full prefix> <greybox prefix>
if {[lindex $argv 0] eq "-cdo_check"} {
  lassign $argv - d full grey
  cd $d
  set bad [check_boot_cdo $full $grey greysl_cdo_check.txt]
  if {[llength $bad]} { puts "$tag ERROR: [llength $bad] failures:\n  [join [lrange $bad 0 19] "\n  "]"; exit 1 }
  puts "$tag: boot CDO check passed"
  exit 0
}

if {![file isdirectory $impl_dir]} { die "no such directory: $impl_dir" }
cd $impl_dir

# The PDIs of the implementation run come from the post-route physopt checkpoint when there is one.
set orig_dcp [file join $impl_dir top_wrapper_postroute_physopt.dcp]
if {![file exists $orig_dcp]} { set orig_dcp [file join $impl_dir top_wrapper_routed.dcp] }
if {![file exists $orig_dcp]} { die "no routed checkpoint in $impl_dir" }
set grey_dcp [file join $impl_dir top_wrapper_greysl_routed.dcp]

# What the implementation run does before write_device_image, taken from its own script: the
# pre hook (Logic-UUID ROM, USR_ACCESS) and any firmware it attaches (DDRMC .elf files).
set run_tcl [file join $impl_dir top_wrapper.tcl]
if {![file exists $run_tcl]} { die "no $run_tcl" }
set fh [open $run_tcl r]; set run_txt [read $fh]; close $fh
set pre_hook ""
regexp {\n\s*source (\S+write_device_image\.pre\.tcl)} $run_txt -> pre_hook
set elf_cmds {}
foreach line [split $run_txt "\n"] {
  set line [string trim $line]
  if {[regexp {^(add_files|set_property SCOPED_TO_REF|set_property SCOPED_TO_CELLS) .*\.elf\]?$} $line]} {
    lappend elf_cmds $line
  }
}

set_param general.maxThreads 8

# A rerun reuses the greybox checkpoint once pr_verify has passed on it.
set have_grey 0
if {[file exists $grey_dcp] && [file exists greysl_pr_verify.txt]
    && [file mtime $grey_dcp] > [file mtime $orig_dcp] && [file mtime greysl_pr_verify.txt] > [file mtime $grey_dcp]} {
  set fh [open greysl_pr_verify.txt r]; set prv [read $fh]; close $fh
  set have_grey [expr {[regexp {PR_VERIFY: check points .* are compatible} $prv] && ![regexp {incompatible} $prv]}]
}
if {$have_grey} {
  say "reusing $grey_dcp (pr_verify passed on it)"
} else {

# ---- 1. the greybox design ----------------------------------------------------------------------
say "opening $orig_dcp"
open_checkpoint $orig_dcp
set wns0 [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set whs0 [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -hold]]
say "full design: WNS $wns0 WHS $whs0"

# A service-layer output used outside the service layer would be a constant in the greybox.
set used {}
foreach p [get_pins -filter {DIRECTION == OUT} $sl/*] {
  set n [get_nets -quiet -of $p]
  if {$n eq ""} continue
  set ext [filter -quiet [get_pins -quiet -leaf -of $n -filter {DIRECTION == IN}] "NAME !~ $sl/*"]
  if {[llength $ext]} { lappend used "[get_property REF_PIN_NAME $p] ([llength $ext] loads, e.g. [lindex $ext 0])" }
}
if {[llength $used]} {
  die "service-layer outputs with loads outside the service layer, which a greybox would tie off:\n  [join $used "\n  "]"
}
say "no service-layer output has a load outside the service layer"

update_design -cell $sl -black_box
lock_design -level routing
update_design -cell $sl -buffer_ports
place_design
route_design

report_route_status -file greysl_route_status.txt
set rs [report_route_status -return_string]
if {![regexp {# of nets with routing errors\.*\s*:\s*0\s} $rs]} {
  die "routing errors in the greybox design (greysl_route_status.txt)"
}
report_timing_summary -delay_type min_max -max_paths 10 -file greysl_timing.txt
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set whs [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -hold]]
say "greybox design: WNS $wns WHS $whs"
# Everything but the buffers on the service layer's ports is locked, so timing can only be what the
# full design had (a user region may fail at its boundary; that is reduced at run time).
if {$wns < 0 && $wns < $wns0 - 0.001} { die "greybox setup slack $wns is worse than the full design's $wns0" }
if {$whs < 0 && $whs < $whs0 - 0.001} { die "greybox hold slack $whs is worse than the full design's $whs0" }
write_checkpoint -force $grey_dcp
close_design

# ---- 2. the partial images and abstract shells still fit ----------------------------------------
pr_verify -full_check -initial $orig_dcp -additional $grey_dcp -file greysl_pr_verify.txt
set fh [open greysl_pr_verify.txt r]; set prv [read $fh]; close $fh
if {![regexp {PR_VERIFY: check points .* are compatible} $prv] || [regexp {incompatible} $prv]} {
  die "pr_verify: the greybox design is not compatible with $orig_dcp (greysl_pr_verify.txt)"
}
say "pr_verify: compatible"
}

# ---- 3. the boot image ----------------------------------------------------------------------------
set full_files [concat top_wrapper.pdi top_wrapper.bif \
  [lsort [glob -nocomplain top_wrapper_*.rcdo top_wrapper_*.rnpi]]]
set full_files [lsearch -all -inline -not -glob $full_files top_wrapper_fullsl*]
proc fullsl_name {f} { regsub {^top_wrapper} $f top_wrapper_fullsl }
if {[file exists top_wrapper_fullsl.pdi]} {
  # A rerun: the files kept the first time are the full design's.
  say "keeping the existing top_wrapper_fullsl.* (from an earlier run)"
} else {
  foreach f $full_files {
    if {![file exists $f]} { die "no $f in $impl_dir: run the implementation through write_device_image first" }
  }
  foreach f $full_files { file copy -force $f [fullsl_name $f] }
  # The kept BIF names the kept files.
  set fh [open top_wrapper_fullsl.bif r]; set bif [read $fh]; close $fh
  regsub -all {file = top_wrapper_} $bif {file = top_wrapper_fullsl_} bif
  set fh [open top_wrapper_fullsl.bif w]; puts -nonewline $fh $bif; close $fh
  say "full boot image kept as top_wrapper_fullsl.*"
}
proc restore_full {} {
  foreach f [glob -nocomplain top_wrapper_*.rcdo top_wrapper_*.rnpi] {
    if {![string match top_wrapper_fullsl* $f]} { file delete $f }
  }
  foreach k [glob -nocomplain top_wrapper_fullsl*] {
    if {$k eq "top_wrapper_fullsl.bif"} continue
    regsub {^top_wrapper_fullsl} $k top_wrapper f
    file copy -force $k $f
  }
  set fh [open top_wrapper_fullsl.bif r]; set bif [read $fh]; close $fh
  regsub -all {file = top_wrapper_fullsl_} $bif {file = top_wrapper_} bif
  set fh [open top_wrapper.bif w]; puts -nonewline $fh $bif; close $fh
  puts "$::tag: full boot image restored"
}
set restore 1

open_checkpoint $grey_dcp
if {[llength $iprepos]} {
  set_property ip_repo_paths $iprepos [current_project]
  update_ip_catalog
}
if {$pre_hook ne ""} {
  if {![file exists $pre_hook]} { die "pre hook $pre_hook not found" }
  say "source $pre_hook"
  source $pre_hook
}
set_property BITSTREAM.CONFIG.USR_ACCESS TIMESTAMP [current_design]
set_property segmented_configuration 0 [current_design]
foreach c $elf_cmds { say $c; eval $c }
foreach f [glob -nocomplain top_wrapper_*.rcdo top_wrapper_*.rnpi] {
  if {![string match top_wrapper_fullsl* $f]} { file delete $f }
}
write_device_image -force -no_partial_pdifile top_wrapper.pdi
close_design

# ---- 4. the boot CDO: no service-layer GT quad is started ----------------------------------------
set bad [check_boot_cdo top_wrapper_fullsl top_wrapper greysl_cdo_check.txt]
if {[llength $bad]} { die "boot CDO check failed (greysl_cdo_check.txt):\n  [join [lrange $bad 0 19] "\n  "]" }

set restore 0
say "done: top_wrapper.pdi/.bif in $impl_dir are the greybox boot image"
exit 0
