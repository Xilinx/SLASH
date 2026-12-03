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
# Pre-place hook of the RM implementation (STEPS.PLACE_DESIGN.TCL.PRE): decide where the control
# path crosses SLRs instead of leaving it to the placer.
#
# The host's AXI-Lite enters the user region through a NoC port (axi_noc_0's NSU) whose site the
# static's NoC solution fixes; the control SmartConnects stay in that SLR. A kernel the linker keeps
# in another SLR (the HBM kernels in SLR2, [floorplan] pins) is reached through its AXI-Lite pipe
# (axil_rs_*, amd.com:slash:axil_pipe, four nodes): counted from the SmartConnect end, node 0 stays
# in the control SLR, node 1 in a band of rows at the control SLR's edge, node 2 in the band just
# across the boundary, node 3 in the kernel's SLR. The crossing is then the hop from node 1 to
# node 2: flop to flop, fanout 1, both flops at the boundary. (Vivado's SLR-crossing register
# options are UltraScale-only; on Versal the hop has to be short.) Kernels two SLRs away, or pipes
# with fewer nodes, only get their end nodes assigned to the two SLRs.
#
# Found 2026-11-25, compute shell (control NSU NOC_NSU512_X2Y9 in SLR1, vadd_0 in SLR2): left to the
# placer the crossing fell inside a node (capture flop to LUTRAM, -0.28 ns at 400 MHz); with the
# end nodes assigned it fell on a hop, but 84 rows long (-0.36 ns). The service shell's control NSU
# is in SLR2 and needs nothing.

proc slash_slr_of_cell {c} {
    set a [get_property -quiet USER_SLR_ASSIGNMENT $c]
    if {[regexp {SLR(\d+)} $a -> n]} { return $n }
    foreach pb [get_pblocks -quiet -of_objects $c] {
        if {[regexp {pblock_slash_slr(\d+)$} [get_property NAME $pb] -> n]} { return $n }
    }
    return ""
}

# Before placement the RM's NoC cells have no site yet: the SLR comes from the static
# (ctrl_noc_slr.txt beside its checkpoint, read by slash_project_build.tcl into slash_ctrl_slr_hint,
# which it writes at the top of the copy of this script it registers). A placed NSU wins.
set nsu [lindex [get_cells -quiet -hierarchical -filter {NAME =~ top_i/slash/axi_noc_0/* && REF_NAME =~ NOC_NSU*}] 0]
set loc [expr {$nsu eq "" ? "" : [get_property -quiet LOC $nsu]}]
set slr [expr {$loc eq "" ? "" : [get_slrs -quiet -of_objects [get_sites -quiet $loc]]}]
if {[regexp {SLR(\d+)} $slr -> ctrl]} {
    puts "INFO: ctrl_slr: control NoC port $loc is in SLR$ctrl"
} elseif {[info exists slash_ctrl_slr_hint] && [string is integer -strict $slash_ctrl_slr_hint]} {
    set ctrl $slash_ctrl_slr_hint
    puts "INFO: ctrl_slr: control NoC port not placed yet; SLR$ctrl from the static (ctrl_noc_slr.txt)"
} else {
    puts "INFO: ctrl_slr: control NoC port not placed yet (NSU '$nsu') and no SLR from the static; leaving the control path to the placer"
    return
}

set scs [get_cells -quiet {top_i/slash/smartconnect_*}]
if {[llength $scs]} { set_property USER_SLR_ASSIGNMENT SLR$ctrl $scs }

# SLICE rows of each SLR (xcv80), and a band of rows on each side of an SLR boundary, clipped to
# pblock_slash's SLICE ranges.
set slash_slr_rows {{0 331} {332 619} {620 903}}
set slash_band 16
proc slash_band_pblock {slr edge} {
    global slash_slr_rows slash_band
    set name "pblock_slash_xing_slr${slr}_$edge"
    if {[get_pblocks -quiet $name] ne ""} { return [get_pblocks $name] }
    lassign [lindex $slash_slr_rows $slr] lo hi
    if {$edge eq "top"} { set y0 [expr {$hi - $slash_band + 1}]; set y1 $hi } else { set y0 $lo; set y1 [expr {$lo + $slash_band - 1}] }
    set ranges {}
    foreach r [get_property GRID_RANGES [get_pblocks pblock_slash]] {
        if {![regexp {^SLICE_X(\d+)Y(\d+):SLICE_X(\d+)Y(\d+)$} $r -> xa ya xb yb]} { continue }
        set a [expr {max(min($ya,$yb), $y0)}]; set b [expr {min(max($ya,$yb), $y1)}]
        if {$a <= $b} { lappend ranges "SLICE_X[expr {min($xa,$xb)}]Y${a}:SLICE_X[expr {max($xa,$xb)}]Y${b}" }
    }
    if {![llength $ranges]} { return "" }
    set pb [create_pblock $name]
    resize_pblock $pb -add $ranges
    set_property PARENT pblock_slash $pb
    set_property IS_SOFT FALSE $pb
    puts "INFO: ctrl_slr: $name = $ranges"
    return $pb
}

set n_cross 0
foreach pipe [get_cells -quiet {top_i/slash/axil_rs_*}] {
    # the kernel behind the pipe: the instance its m_axi_awvalid drives
    set kern ""
    foreach p [get_pins -quiet -of_objects [get_nets -quiet -of_objects [get_pins -quiet $pipe/m_axi_awvalid]] -filter {DIRECTION == IN}] {
        set rel [string range [get_property NAME $p] [string length "top_i/slash/"] end]
        set kern "top_i/slash/[lindex [split $rel /] 0]"
        break
    }
    if {$kern eq "" || [get_cells -quiet $kern] eq ""} { continue }
    set k [slash_slr_of_cell [get_cells $kern]]
    if {$k eq "" || $k == $ctrl} { continue }
    set leaves [get_cells -quiet -hierarchical -filter "NAME =~ [get_property NAME $pipe]/* && IS_PRIMITIVE"]
    set nmax 0
    foreach c $leaves {
        if {[regexp {/u_(aw|w|ar|b|r)/g_stage\[(\d+)\]} [get_property NAME $c] -> ch st]} {
            if {$st > $nmax} { set nmax $st }
        }
    }
    if {$nmax < 1} { continue }
    # node position counted from the SmartConnect end: requests run SmartConnect -> kernel (node 0
    # at the SmartConnect), responses the other way
    set by_pos [dict create]
    foreach c $leaves {
        if {![regexp {/u_(aw|w|ar|b|r)/g_stage\[(\d+)\]} [get_property NAME $c] -> ch st]} { continue }
        dict lappend by_pos [expr {$ch in {aw w ar} ? $st : $nmax - $st}] $c
    }
    set banded 0
    if {$nmax >= 3 && abs($k - $ctrl) == 1} {
        set pb_c [slash_band_pblock $ctrl [expr {$k > $ctrl ? "top" : "bottom"}]]
        set pb_k [slash_band_pblock $k [expr {$k > $ctrl ? "bottom" : "top"}]]
        if {$pb_c ne "" && $pb_k ne ""} {
            add_cells_to_pblock $pb_c [dict get $by_pos 1]
            add_cells_to_pblock $pb_k [dict get $by_pos 2]
            set banded 1
        }
    }
    set at_c {}; set at_k {}
    dict for {pos cells} $by_pos {
        if {$pos == 0} { lappend at_c {*}$cells } elseif {$pos == $nmax} { lappend at_k {*}$cells }
    }
    if {[llength $at_k]} { set_property USER_SLR_ASSIGNMENT SLR$k $at_k }
    if {[llength $at_c]} { set_property USER_SLR_ASSIGNMENT SLR$ctrl $at_c }
    puts "INFO: ctrl_slr: [get_property NAME $pipe]: SmartConnect end in SLR$ctrl, kernel end in SLR$k, [expr {$banded ? "crossing on the hop between the two boundary bands" : "crossing left to the placer between the ends"}]"
    incr n_cross
}
puts "INFO: ctrl_slr: $n_cross AXI-Lite pipe(s) cross from SLR$ctrl"
