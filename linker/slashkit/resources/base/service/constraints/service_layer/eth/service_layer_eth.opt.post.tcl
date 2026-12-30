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

set_property -quiet -dict { PACKAGE_PIN AR51 } [get_ports -quiet {qsfp0_322mhz_clk_p}]
set_property -quiet -dict { PACKAGE_PIN AL17 } [get_ports -quiet {qsfp2_322mhz_clk_p}]

# GT quads of the QSFP cages (service_layer_ctx.ETH_PORTS):
#
#   DCMAC0 (DCMAC_X1Y1)  qsfp_0_n_1  gtwiz_versal_0  GTM_QUAD_X1Y7   QSFP0
#                                    gtwiz_versal_1  GTM_QUAD_X1Y8   QSFP1  (dual only)
#   DCMAC1 (DCMAC_X0Y2)  qsfp_2_n_3  single: gtwiz_versal_0  GTM_QUAD_X0Y10  QSFP2
#                                    dual:   gtwiz_versal_0  GTM_QUAD_X0Y9   QSFP3
#                                            gtwiz_versal_1  GTM_QUAD_X0Y10  QSFP2
#
# CONFIG.DCMAC_LOCATION_C0 only places the DCMAC hard block. Left to the
# placer, QSFP2's quad lands on GTM_QUAD_X0Y9, which is wired to the QSFP3
# cage, and QSFP2 has no link. A DCMAC is in dual mode when its hierarchy has
# the second GT wizard; a hierarchy the design does not use is not there.
proc service_layer_eth_quad {q g} {
    return [get_cells -quiet top_i/service_layer/$q/gt_wrapper/gtwiz_versal_$g/inst/intf_quad_map_inst/quad_top_inst/gt_quad_base_0_inst/inst/quad_inst]
}
set service_layer_eth_dcmacs {}
set service_layer_eth_dual 0
foreach {q dc single dual} {
    qsfp_0_n_1 0 {0 GTM_QUAD_X1Y7}  {0 GTM_QUAD_X1Y7 1 GTM_QUAD_X1Y8}
    qsfp_2_n_3 1 {0 GTM_QUAD_X0Y10} {0 GTM_QUAD_X0Y9 1 GTM_QUAD_X0Y10}
} {
    if {[llength [get_cells -quiet top_i/service_layer/$q]] == 0} continue
    set is_dual [expr {[llength [service_layer_eth_quad $q 1]] == 1}]
    lappend service_layer_eth_dcmacs $q $dc $is_dual
    if {$is_dual} { set service_layer_eth_dual 1 }
    foreach {g loc} [expr {$is_dual ? $dual : $single}] {
        set c [service_layer_eth_quad $q $g]
        if {[llength $c] != 1} {
            error "service_layer_eth.opt.post: GT quad $g of $q not found"
        }
        set_property LOC $loc $c
        puts "service_layer_eth.opt.post: LOC $loc on $c"
    }
}
if {[llength $service_layer_eth_dcmacs] == 0} {
    error "service_layer_eth.opt.post: no DCMAC hierarchy (qsfp_0_n_1, qsfp_2_n_3) in the service layer"
}

# Each DCMAC clock wizard on the MMCM at the same edge as its GT quads (pblock_service_layer has
# MMCM_X0Y0 and MMCM_X11Y0:MMCM_X12Y0). DCMAC1's quads are on the left edge; on a right-edge MMCM
# its input clock, from a BUFG_GT next to the quads, crossed the device along clock-region row 7
# through the clock tiles of pblock_slash, so a service-layer clock ran through configuration
# frames that every user-region partial rewrites.
foreach {q dc is_dual} $service_layer_eth_dcmacs {
    set loc [expr {$q eq "qsfp_2_n_3" ? "MMCM_X0Y0" : "MMCM_X11Y0"}]
    set c [get_cells -quiet top_i/service_layer/$q/bd_clock_reset_ctrl/clk_wizard_dcmac/inst/clock_primitive_inst/MMCME5_inst]
    if {[llength $c] != 1} {
        error "service_layer_eth.opt.post: DCMAC clock wizard of $q not found"
    }
    set_property LOC $loc $c
    puts "service_layer_eth.opt.post: LOC $loc on $c"
}

# DCMAC1 AXIS clock (clk_out2, 390.625 MHz) rooted in the service layer. Its loads reach clock-region
# row 7, and with the root the placer picked (X3Y6) the row-7 distribution ran through the clock
# tiles of pblock_slash in X2Y7/X3Y7. Rooted at X1Y6 the vertical spine stays in columns X0/X1.
# The placer may still drop USER_CLOCK_ROOT for a pblock conflict, so check the routed clock tiles.
foreach {q root} {qsfp_2_n_3 X1Y6} {
    set n [get_nets -quiet top_i/service_layer/$q/bd_clock_reset_ctrl/clk_wizard_dcmac/inst/clock_primitive_inst/clk_out2]
    if {[llength $n] == 1} {
        set_property USER_CLOCK_ROOT $root $n
        puts "service_layer_eth.opt.post: USER_CLOCK_ROOT $root on $n"
    }
}

# The static shell defines no clock on the QSFP reference clock inputs. Without
# one, the DCMAC clock wizard outputs (DCMAC core clock and the 391 MHz AXIS
# clock), the GT clocks and the ~22,500 registers of each port they clock
# (seg_to_axis, axis_to_seg, the RX/TX datapaths, the write side of the CDC
# FIFOs) have no clock in timing analysis: check_timing reports them as
# no_clock and "all user specified timing constraints are met" says nothing
# about them. 322.265625 MHz (Versal-DCMAC board_config.tcl).
foreach port {qsfp0_322mhz_clk_p qsfp2_322mhz_clk_p} {
    set p [get_ports -quiet $port]
    if {[llength $p] == 0} {
        puts "service_layer_eth.opt.post: WARNING: no port $port"
    } elseif {[llength [get_clocks -quiet -of_objects $p]] == 0} {
        create_clock -period 3.103 -name ${port}_refclk $p
        puts "service_layer_eth.opt.post: create_clock 322.265625 MHz on $port"
    }
}

# RX_CORE_RESET and TX_CORE_RESET of the DCMAC are asynchronous. The DCMAC IP's
# own XDC declares them false paths, but with the cell filter
# *<ip>_core_*_top*, which matches nothing here (the hard block sits under
# i_<ip>_top), so the exception is dropped. Vivado then times a recovery check
# of about 1.27 ns at the 782 MHz core clock from dcmac_reset_ctrl's reset
# synchroniser: with the clocks constrained (above) DCMAC0 misses it by up to
# 0.058 ns, and no placement of the synchroniser meets it. Apply the IP's
# exception to the pins it means.
set rst_pins [get_pins -quiet -of_objects [get_cells -quiet -hierarchical -filter {REF_NAME == DCMAC && NAME =~ top_i/service_layer/*}] \
    -filter {REF_PIN_NAME == RX_CORE_RESET || REF_PIN_NAME == TX_CORE_RESET}]
set n_dcmac [expr {[llength $service_layer_eth_dcmacs] / 3}]
if {[llength $rst_pins] != 2 * $n_dcmac} {
    error "service_layer_eth.opt.post: expected the RX/TX_CORE_RESET pins of $n_dcmac DCMACs, found [llength $rst_pins]"
}
set_false_path -to $rst_pins
puts "service_layer_eth.opt.post: set_false_path to [llength $rst_pins] DCMAC core reset pins"

# [network] dynamic_rate (DCMAC in Dynamic Configuration): the DCMAC IP brings
# config_switch into each serdes clock through its own synchroniser and uses the
# last stage as the select of the TX/RX lane mux (640 GT data bits at 664 MHz).
# Both the crossing and the select are static outside a rate change, which
# happens with the ports held in reset. As AMD's dynamic example design
# (dcmac_dyn_example_top.xdc); without it a four-port V80 build failed timing at
# -9.0 ns (sys clock -> s_out_d2_cdc_to) and -1.4 ns (s_out_d4 replicated 84 times).
set cs_ff [get_cells -quiet -hierarchical -filter \
    {NAME =~ top_i/service_layer/*/dcmac_wrapper/dcmac_*/inst/*config_switch_*_cdc_sync/s_out_d* && IS_SEQUENTIAL}]
if {[llength $cs_ff]} {
    set_false_path -to [get_pins -of_objects [filter $cs_ff {NAME =~ *_cdc_to*}] -filter {REF_PIN_NAME == D}]
    set_false_path -from [get_pins -of_objects $cs_ff -filter {REF_PIN_NAME == C}]
    puts "service_layer_eth.opt.post: false paths into and from [llength $cs_ff] config_switch synchroniser flops"
}

# Both DCMACs are in SLR1, their clock wizards (the only MMCMs of the service
# pblock) in SLR0. Left alone, the placer can pull a DCMAC's AXIS fabric into
# SLR0 next to the MMCMs: the 1024-bit RX path then crosses SLR0/SLR1 through
# a few SLLs, SLL assignment fails (Route 35-3424) and the auto-pipeline
# registers it inserts have no pblock (HDPR-1). Keep each DCMAC's fabric in
# the SLR1 part of the service pblock next to its hard block. The pblocks are
# hard: create_pblock is soft in this flow, and the placer drops a soft pblock
# that overflows without a message.
proc service_layer_eth_sites_in_pblock {crs parent} {
    set ranges {}
    foreach r [get_property GRID_RANGES $parent] {
        if {[regexp {^(\w+)_X(\d+)Y(\d+):\w+_X(\d+)Y(\d+)$} $r -> t x0 y0 x1 y1]} {
            lappend ranges [list $t $x0 $y0 $x1 $y1]
        }
    }
    set out {}
    foreach s [get_sites -of_objects [get_clock_regions -quiet $crs] \
            -filter {SITE_TYPE =~ SLICE* || SITE_TYPE =~ RAMB* || SITE_TYPE =~ URAM*}] {
        if {![regexp {^(\w+)_X(\d+)Y(\d+)$} $s -> t x y]} continue
        foreach r $ranges {
            lassign $r rt x0 y0 x1 y1
            if {$rt eq $t && $x >= $x0 && $x <= $x1 && $y >= $y0 && $y <= $y1} {
                lappend out $s
                break
            }
        }
    }
    return $out
}

# service_clk reset of the AXI register slices: util_ds_buf_0 puts it on a
# BUFG_FABRIC, whose 68 loads span slice columns ~100 to ~260 (register slices
# 4/5 sit at the service layer's 512-bit NoC ports, which the static shell's
# NoC solution places at X3Y10, far east). Left to itself the placer put the
# buffer in clock region X1Y4, west of every load, and the eastern reset
# replicas missed 250 MHz by 72 ps. Keep it in the middle of its loads.
set b [get_cells -quiet {top_i/service_layer/util_ds_buf_0/U0/USE_BUFG_FABRIC.GEN_BUFG_FABRIC[0].BUFG_FABRIC_U}]
set s [lindex [get_sites -quiet -of_objects [get_pblocks pblock_service_layer] \
    -filter {SITE_TYPE =~ BUFG_FABRIC* && CLOCK_REGION == X5Y4}] 0]
if {[llength $b] != 1 || $s eq ""} {
    error "service_layer_eth.opt.post: reset BUFG_FABRIC ($b) or a site for it in X5Y4 ($s) not found"
}
set_property LOC $s $b
puts "service_layer_eth.opt.post: LOC $s on $b"

# Both ports of a dual DCMAC: eight clocks to a half column, as route_design
# asked for when both ports of DCMAC1 were placed (Route 35-4647).
if {$service_layer_eth_dual} {
    set_param place.adv.maxNumClocksInHalfColumn 8
    set_param place.adv.enforceMaxNumClocksInHalfColumn 1
}

array set service_layer_eth_crs {
    0 {X6Y5 X6Y6 X7Y5 X7Y6 X8Y5 X8Y6 X9Y5 X9Y6 X10Y5 X10Y6 X11Y5 X11Y6}
    1 {X0Y6 X0Y7 X1Y5 X1Y6 X2Y5 X2Y6 X3Y5 X3Y6 X4Y5 X5Y5}
}
foreach {q dc is_dual} $service_layer_eth_dcmacs {
    set h top_i/service_layer/$q
    set names [list $h/dcmac_wrapper/seg_to_axis_0 $h/dcmac_wrapper/axis_to_seg_0 \
        $h/datapath_rx_$dc $h/datapath_tx_$dc]
    if {$is_dual} {
        lappend names $h/dcmac_wrapper/seg_to_axis_1 $h/dcmac_wrapper/axis_to_seg_1 \
            $h/datapath_rx_${dc}_1 $h/datapath_tx_${dc}_1
    }
    set cells [get_cells -quiet $names]
    if {[llength $cells] != [llength $names]} {
        error "service_layer_eth.opt.post: $q: expected [llength $names] DCMAC fabric cells, found: $cells"
    }
    # dynamic_rate: the RX segment masks between the DCMAC and seg_to_axis
    set masks [get_cells -quiet $h/dcmac_wrapper/rx_seg_mask_*]
    set parent [get_pblocks pblock_service_layer]
    set p [create_pblock pblock_eth_dcmac$dc]
    set_property PARENT $parent $p
    set_property IS_SOFT FALSE $p
    resize_pblock $p -add [service_layer_eth_sites_in_pblock $service_layer_eth_crs($dc) $parent]
    add_cells_to_pblock $p $cells
    if {[llength $masks]} {
        add_cells_to_pblock $p $masks
    }
    puts "service_layer_eth.opt.post: pblock_eth_dcmac$dc [get_property GRID_RANGES $p]"
}
