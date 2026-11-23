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
# A small default user region for the static build (SLASH_DEFAULT_RM=lite).
#
# The default RM is only what the shell boots with: vrtd loads a user design before anything runs
# on it. Most of the static build's time goes into its 64 HBM kernels and their SmartConnects, so
# this removes those and keeps what the static itself depends on:
#   - every NoC instance, each still driven by its kernel: the static's NoC solution is what later
#     designs are merged into, so every path and its bandwidth must stay in it (an undriven NoC
#     interface may be left out of the solve);
#   - one HBM port, hbm_bandwidth_0 -> hbm_sc_00 and on to the shell's port 0, so the region can be
#     tested on port 0, and the resets and debug hub as they are;
#   - on a shell with the HBM strip, every hbm_bnd_NN boundary slice: they sit on the partition pins
#     of the 450 MHz boundary, and keeping them keeps those pins where the full default RM puts them
#     (default_rm_lite.xdc keeps them through opt_design although only hbm_bnd_00 carries traffic).
#     On a shell without the strip the other HBM ports of the region are left undriven.
# A kernel goes when every master it has ends in an hbm_sc_* (an HBM kernel). The AXI-Lite chain is
# rebuilt for what is left, at the same addresses as before.
#
# Called at the end of create_root_design in slash_base.tcl, before its validate_bd_design, with the
# path of that script (its assign_bd_address lines are replayed).

proc slash_lite_is_hbm_kernel {cell} {
    set masters [get_bd_intf_pins -quiet -of_objects $cell -filter {MODE == Master}]
    if {[llength $masters] == 0} { return 0 }
    foreach m $masters {
        set net [get_bd_intf_nets -quiet -of_objects $m]
        if {$net eq ""} { return 0 }
        set peers [get_bd_intf_pins -quiet -of_objects $net -filter {MODE == Slave}]
        if {[llength $peers] == 0} { return 0 }
        foreach p $peers {
            if {![string match "hbm_sc_*" [get_property NAME [get_bd_cells -of_objects $p]]]} { return 0 }
        }
    }
    return 1
}

proc slash_default_rm_lite {base_script} {
    puts "INFO: SLASH_DEFAULT_RM=lite: trimming the default user region"
    set keep_kernel hbm_bandwidth_0

    # 1. Kernels to remove, and the HBM SmartConnect, reset leaf and AXI-Lite slice of each.
    set gone {}
    foreach c [get_bd_cells -quiet -filter {VLNV =~ "xilinx.com:hls:*"}] {
        set n [get_property NAME $c]
        if {$n ne $keep_kernel && [slash_lite_is_hbm_kernel $c]} { lappend gone $n }
    }
    set doomed {}
    foreach n $gone {
        lappend doomed [get_bd_cells $n]
        foreach m [get_bd_intf_pins -quiet -of_objects [get_bd_cells $n] -filter {MODE == Master}] {
            foreach p [get_bd_intf_pins -quiet -of_objects [get_bd_intf_nets -quiet -of_objects $m] -filter {MODE == Slave}] {
                lappend doomed [get_bd_cells -of_objects $p]
            }
        }
        foreach extra [list rst_leaf_$n axil_rs_$n] {
            set c [get_bd_cells -quiet $extra]
            if {$c ne ""} { lappend doomed $c }
        }
    }

    # 2. The AXI-Lite chain: record its root, clock, reset and the endpoints that stay.
    set root  [get_bd_intf_pins -of_objects [get_bd_intf_nets -of_objects [get_bd_intf_pins smartconnect_0/S00_AXI]] -filter {MODE == Master}]
    # With the control path on ctrl_clk (ctrl_clock.tcl) smartconnect_0 has two clocks: aclk (ctrl)
    # on its slave side, aclk1 (user) on its master side. The first new SmartConnect keeps that
    # split; the ones it cascades into run on the user clock, reset like the other user-clock ones.
    set two   [expr {[get_property CONFIG.NUM_CLKS [get_bd_cells smartconnect_0]] == 2}]
    set cclk  [get_bd_nets -of_objects [get_bd_pins smartconnect_0/aclk]]
    set crst  [get_bd_nets -of_objects [get_bd_pins smartconnect_0/aresetn]]
    set clk   [expr {$two ? [get_bd_nets -of_objects [get_bd_pins smartconnect_0/aclk1]] : $cclk}]
    set rstn  $crst
    if {$two} {
        foreach other [get_bd_cells -quiet smartconnect_*] {
            if {[get_property NAME $other] eq "smartconnect_0"} continue
            set n [get_bd_nets -quiet -of_objects [get_bd_pins -quiet $other/aresetn]]
            if {$n ne ""} { set rstn $n; break }
        }
    }
    set ends {}
    foreach c [get_bd_cells -quiet -filter {VLNV =~ "xilinx.com:hls:*"}] {
        set n [get_property NAME $c]
        if {$n in $gone} { continue }
        if {[get_bd_cells -quiet axil_rs_$n] ne ""} {
            lappend ends [get_bd_intf_pins axil_rs_$n/S_AXI]
        } else {
            lappend ends [get_bd_intf_pins $n/s_axi_control]
        }
    }
    lappend ends [get_bd_intf_pins axi_dbg_hub_0/S_AXI]
    foreach c [get_bd_cells -quiet smartconnect_*] { lappend doomed $c }

    puts "INFO: removing [llength $gone] kernels, [llength $doomed] cells in all"
    delete_bd_objs [lsort -unique $doomed]

    # Something still on the old SmartConnects' clock and reset nets, to join the new ones to.
    set clk_at  [lindex [concat [get_bd_pins -quiet -of_objects $clk]  [get_bd_ports -quiet -of_objects $clk]]  0]
    set rstn_at [lindex [concat [get_bd_pins -quiet -of_objects $rstn] [get_bd_ports -quiet -of_objects $rstn]] 0]
    # the control clock and its reset by name: the reset net held only smartconnect_0 and may be gone
    set cclk_at [get_bd_ports -quiet ctrl_clk]
    set crst_at [get_bd_pins -quiet rst_ctrl_sync/interconnect_aresetn]

    # 3. A new AXI-Lite tree from the same root: 16 masters per SmartConnect, cascaded on the last.
    set src $root
    set i 0
    set left $ends
    while {[llength $left] > 0} {
        set sc [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 lite_sc_$i]
        set here [expr {[llength $left] > 16 ? 15 : [llength $left]}]
        set nmi  [expr {[llength $left] > 16 ? 16 : $here}]
        if {$two && $i == 0} {
            set_property -dict [list CONFIG.NUM_CLKS {2} CONFIG.NUM_SI {1} CONFIG.NUM_MI $nmi] $sc
            connect_bd_net $cclk_at [get_bd_pins lite_sc_$i/aclk]
            connect_bd_net $clk_at  [get_bd_pins lite_sc_$i/aclk1]
            connect_bd_net $crst_at [get_bd_pins lite_sc_$i/aresetn]
        } else {
            set_property -dict [list CONFIG.NUM_CLKS {1} CONFIG.NUM_SI {1} CONFIG.NUM_MI $nmi] $sc
            connect_bd_net $clk_at  [get_bd_pins lite_sc_$i/aclk]
            connect_bd_net $rstn_at [get_bd_pins lite_sc_$i/aresetn]
        }
        connect_bd_intf_net $src [get_bd_intf_pins lite_sc_$i/S00_AXI]
        for {set k 0} {$k < $here} {incr k} {
            connect_bd_intf_net [get_bd_intf_pins lite_sc_$i/[format M%02d_AXI $k]] [lindex $left $k]
        }
        set left [lrange $left $here end]
        if {[llength $left] > 0} { set src [get_bd_intf_pins lite_sc_$i/M15_AXI] }
        incr i
    }

    # 4. The same AXI-Lite addresses as the full default RM, for every segment still there.
    set fh [open $base_script r]; set text [read $fh]; close $fh
    set n_addr 0
    foreach line [split $text "\n"] {
        if {[regexp {assign_bd_address -offset (\S+) -range (\S+) -target_address_space \[get_bd_addr_spaces S_AXILITE_INI\] \[get_bd_addr_segs (\S+)\] -force} $line -> off rng seg]} {
            if {[get_bd_addr_segs -quiet $seg] ne ""} {
                assign_bd_address -offset $off -range $rng -target_address_space [get_bd_addr_spaces S_AXILITE_INI] [get_bd_addr_segs $seg] -force
                incr n_addr
            }
        }
    }
    puts "INFO: [llength $ends] AXI-Lite endpoints on $i SmartConnects, $n_addr addresses restored"

    # 5. top.tcl then maps every default-RM segment into the static's masters (PCIe, LPD) at fixed
    #    offsets, the removed kernels' segments too. Skip those: an assignment at a given offset
    #    with an empty argument (its get_bd_addr_segs found nothing).
    if {[info commands ::slash_lite_orig_assign_bd_address] eq ""} {
        rename ::assign_bd_address ::slash_lite_orig_assign_bd_address
        proc ::assign_bd_address {args} {
            if {[lsearch -exact $args -offset] >= 0 && [lsearch -exact $args ""] >= 0} {
                incr ::slash_lite_skipped_addr
                return
            }
            return [uplevel 1 [list ::slash_lite_orig_assign_bd_address {*}$args]]
        }
        set ::slash_lite_skipped_addr 0
    }
    # add_constraints.tcl adds default_rm_lite.xdc only when there are boundary slices to keep
    set ::slash_lite_hbm_bnd [llength [get_bd_cells -quiet hbm_bnd_*]]
    puts "INFO: default user region now has [llength [get_bd_cells]] cells"
}
