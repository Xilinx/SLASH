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

create_pblock pblock_slash
add_cells_to_pblock [get_pblocks pblock_slash] [get_cells -quiet [list top_i/slash]]
resize_pblock [get_pblocks pblock_slash] -add {SLICE_X48Y236:SLICE_X363Y283 SLICE_X0Y284:SLICE_X363Y427 SLICE_X244Y428:SLICE_X363Y521 SLICE_X0Y428:SLICE_X163Y524 SLICE_X256Y522:SLICE_X363Y524 SLICE_X244Y574:SLICE_X323Y574 SLICE_X0Y525:SLICE_X27Y619 SLICE_X84Y575:SLICE_X163Y619 SLICE_X244Y575:SLICE_X351Y619 SLICE_X48Y620:SLICE_X351Y715 SLICE_X28Y716:SLICE_X351Y898}
resize_pblock [get_pblocks pblock_slash] -add {BUFG_FABRIC_X0Y72:BUFG_FABRIC_X0Y239 BUFG_FABRIC_X1Y48:BUFG_FABRIC_X2Y239 BUFG_FABRIC_X3Y48:BUFG_FABRIC_X3Y119 BUFG_FABRIC_X3Y168:BUFG_FABRIC_X3Y239 BUFG_FABRIC_X4Y48:BUFG_FABRIC_X4Y239}
resize_pblock [get_pblocks pblock_slash] -add {BUFG_PS_X2Y48:BUFG_PS_X2Y59}
resize_pblock [get_pblocks pblock_slash] -add {DPLL_X0Y10:DPLL_X0Y13 DPLL_X1Y7:DPLL_X1Y7 DPLL_X3Y8:DPLL_X3Y11 DPLL_X14Y6:DPLL_X14Y7}
resize_pblock [get_pblocks pblock_slash] -add {DSP58_CPLX_X0Y118:DSP58_CPLX_X11Y213 DSP58_CPLX_X0Y214:DSP58_CPLX_X3Y262 DSP58_CPLX_X8Y214:DSP58_CPLX_X11Y262 DSP58_CPLX_X0Y287:DSP58_CPLX_X3Y309 DSP58_CPLX_X8Y287:DSP58_CPLX_X11Y309 DSP58_CPLX_X0Y310:DSP58_CPLX_X11Y439}
resize_pblock [get_pblocks pblock_slash] -add {DSP_X0Y118:DSP_X23Y213 DSP_X0Y214:DSP_X7Y262 DSP_X16Y214:DSP_X23Y262 DSP_X0Y287:DSP_X7Y309 DSP_X16Y287:DSP_X23Y309 DSP_X0Y310:DSP_X23Y439}
resize_pblock [get_pblocks pblock_slash] -add {GTM_QUAD_X0Y9:GTM_QUAD_X0Y10 GTM_QUAD_X1Y7:GTM_QUAD_X1Y8}
resize_pblock [get_pblocks pblock_slash] -add {GTM_REFCLK_X0Y18:GTM_REFCLK_X0Y21 GTM_REFCLK_X1Y14:GTM_REFCLK_X1Y17}
resize_pblock [get_pblocks pblock_slash] -add {HSC_X0Y1:HSC_X0Y1}
resize_pblock [get_pblocks pblock_slash] -add {ILKNF_X0Y0:ILKNF_X0Y0}
resize_pblock [get_pblocks pblock_slash] -add {IRI_QUAD_X29Y972:IRI_QUAD_X244Y1163 IRI_QUAD_X0Y1164:IRI_QUAD_X244Y1355 IRI_QUAD_X29Y1356:IRI_QUAD_X86Y1739 IRI_QUAD_X65Y1740:IRI_QUAD_X86Y2115 IRI_QUAD_X0Y1740:IRI_QUAD_X48Y2127 IRI_QUAD_X67Y2116:IRI_QUAD_X86Y2127 IRI_QUAD_X65Y2324:IRI_QUAD_X80Y2327 IRI_QUAD_X0Y2128:IRI_QUAD_X3Y2507 IRI_QUAD_X33Y2328:IRI_QUAD_X48Y2507 IRI_QUAD_X65Y2328:IRI_QUAD_X83Y2507 IRI_QUAD_X29Y2508:IRI_QUAD_X229Y2891 IRI_QUAD_X18Y2892:IRI_QUAD_X229Y3547}
resize_pblock [get_pblocks pblock_slash] -add {MMCM_X11Y0:MMCM_X12Y0}
resize_pblock [get_pblocks pblock_slash] -add {MRMAC_X0Y3:MRMAC_X1Y1}
resize_pblock [get_pblocks pblock_slash] -add {NOC_NMU512_X0Y5:NOC_NMU512_X3Y8 NOC_NMU512_X0Y9:NOC_NMU512_X1Y10 NOC_NMU512_X3Y9:NOC_NMU512_X3Y10 NOC_NMU512_X0Y12:NOC_NMU512_X1Y12 NOC_NMU512_X3Y12:NOC_NMU512_X3Y12 NOC_NMU512_X0Y13:NOC_NMU512_X3Y17}
resize_pblock [get_pblocks pblock_slash] -add {NOC_NPS_VNOC_X0Y10:NOC_NPS_VNOC_X3Y17 NOC_NPS_VNOC_X0Y18:NOC_NPS_VNOC_X1Y21 NOC_NPS_VNOC_X3Y18:NOC_NPS_VNOC_X3Y21 NOC_NPS_VNOC_X0Y24:NOC_NPS_VNOC_X1Y25 NOC_NPS_VNOC_X3Y24:NOC_NPS_VNOC_X3Y25 NOC_NPS_VNOC_X0Y26:NOC_NPS_VNOC_X3Y36}
resize_pblock [get_pblocks pblock_slash] -add {NOC_NSU512_X0Y5:NOC_NSU512_X3Y8 NOC_NSU512_X0Y9:NOC_NSU512_X1Y10 NOC_NSU512_X3Y9:NOC_NSU512_X3Y10 NOC_NSU512_X0Y12:NOC_NSU512_X1Y12 NOC_NSU512_X3Y12:NOC_NSU512_X3Y12 NOC_NSU512_X0Y13:NOC_NSU512_X3Y18}
resize_pblock [get_pblocks pblock_slash] -add {RAMB18_X0Y144:RAMB18_X0Y311 RAMB18_X1Y312:RAMB18_X1Y441 RAMB18_X1Y120:RAMB18_X5Y265 RAMB18_X2Y288:RAMB18_X5Y441 RAMB18_X6Y120:RAMB18_X9Y215 RAMB18_X6Y312:RAMB18_X9Y441 RAMB18_X10Y288:RAMB18_X15Y441 RAMB18_X10Y120:RAMB18_X16Y265}
resize_pblock [get_pblocks pblock_slash] -add {RAMB36_X0Y72:RAMB36_X0Y155 RAMB36_X1Y156:RAMB36_X1Y220 RAMB36_X1Y60:RAMB36_X5Y132 RAMB36_X2Y144:RAMB36_X5Y220 RAMB36_X6Y60:RAMB36_X9Y107 RAMB36_X6Y156:RAMB36_X9Y220 RAMB36_X10Y144:RAMB36_X15Y220 RAMB36_X10Y60:RAMB36_X16Y132}
resize_pblock [get_pblocks pblock_slash] -add {URAM288_X1Y60:URAM288_X8Y71 URAM288_X0Y72:URAM288_X8Y107 URAM288_X0Y108:URAM288_X3Y132 URAM288_X6Y108:URAM288_X8Y132 URAM288_X2Y144:URAM288_X3Y155 URAM288_X6Y144:URAM288_X7Y155 URAM288_X1Y156:URAM288_X7Y179 URAM288_X0Y180:URAM288_X7Y220}
resize_pblock [get_pblocks pblock_slash] -add {URAM_CAS_DLY_X1Y2:URAM_CAS_DLY_X8Y2 URAM_CAS_DLY_X0Y3:URAM_CAS_DLY_X8Y4 URAM_CAS_DLY_X0Y5:URAM_CAS_DLY_X3Y5 URAM_CAS_DLY_X6Y5:URAM_CAS_DLY_X8Y5 URAM_CAS_DLY_X2Y6:URAM_CAS_DLY_X3Y6 URAM_CAS_DLY_X6Y6:URAM_CAS_DLY_X7Y6 URAM_CAS_DLY_X1Y7:URAM_CAS_DLY_X7Y7 URAM_CAS_DLY_X0Y8:URAM_CAS_DLY_X7Y8}
resize_pblock [get_pblocks pblock_slash] -add {CLOCKREGION_X4Y6:CLOCKREGION_X5Y7}
resize_pblock [get_pblocks pblock_slash] -add {SLICE_X164Y92:SLICE_X203Y187 SLICE_X164Y188:SLICE_X203Y283 SLICE_X204Y92:SLICE_X243Y187 SLICE_X204Y188:SLICE_X243Y283 SLICE_X244Y92:SLICE_X283Y187 SLICE_X244Y188:SLICE_X283Y283 SLICE_X284Y92:SLICE_X323Y187 SLICE_X284Y188:SLICE_X323Y283 SLICE_X324Y92:SLICE_X351Y187 SLICE_X324Y188:SLICE_X351Y283 SLICE_X124Y92:SLICE_X163Y187 SLICE_X124Y188:SLICE_X163Y283}
resize_pblock [get_pblocks pblock_slash] -add {RAMB36_X6Y24:RAMB36_X7Y47 RAMB36_X6Y48:RAMB36_X7Y71 RAMB36_X8Y24:RAMB36_X9Y47 RAMB36_X8Y48:RAMB36_X9Y71 RAMB36_X10Y24:RAMB36_X11Y47 RAMB36_X10Y48:RAMB36_X11Y71 RAMB36_X12Y24:RAMB36_X13Y47 RAMB36_X12Y48:RAMB36_X13Y71 RAMB36_X14Y24:RAMB36_X16Y47 RAMB36_X14Y48:RAMB36_X16Y71 RAMB36_X4Y24:RAMB36_X5Y47 RAMB36_X4Y48:RAMB36_X5Y71}
resize_pblock [get_pblocks pblock_slash] -add {RAMB18_X6Y48:RAMB18_X7Y95 RAMB18_X6Y96:RAMB18_X7Y143 RAMB18_X8Y48:RAMB18_X9Y95 RAMB18_X8Y96:RAMB18_X9Y143 RAMB18_X10Y48:RAMB18_X11Y95 RAMB18_X10Y96:RAMB18_X11Y143 RAMB18_X12Y48:RAMB18_X13Y95 RAMB18_X12Y96:RAMB18_X13Y143 RAMB18_X14Y48:RAMB18_X16Y95 RAMB18_X14Y96:RAMB18_X16Y143 RAMB18_X4Y48:RAMB18_X5Y95 RAMB18_X4Y96:RAMB18_X5Y143}
resize_pblock [get_pblocks pblock_slash] -add {URAM288_X4Y24:URAM288_X4Y47 URAM288_X4Y48:URAM288_X4Y71 URAM288_X5Y24:URAM288_X5Y47 URAM288_X5Y48:URAM288_X5Y71 URAM288_X6Y24:URAM288_X6Y47 URAM288_X6Y48:URAM288_X6Y71 URAM288_X7Y24:URAM288_X7Y47 URAM288_X7Y48:URAM288_X7Y71 URAM288_X3Y24:URAM288_X3Y47 URAM288_X3Y48:URAM288_X3Y71}
resize_pblock [get_pblocks pblock_slash] -add {URAM_CAS_DLY_X4Y1:URAM_CAS_DLY_X4Y1 URAM_CAS_DLY_X4Y2:URAM_CAS_DLY_X4Y2 URAM_CAS_DLY_X5Y1:URAM_CAS_DLY_X5Y1 URAM_CAS_DLY_X5Y2:URAM_CAS_DLY_X5Y2 URAM_CAS_DLY_X6Y1:URAM_CAS_DLY_X6Y1 URAM_CAS_DLY_X6Y2:URAM_CAS_DLY_X6Y2 URAM_CAS_DLY_X7Y1:URAM_CAS_DLY_X7Y1 URAM_CAS_DLY_X7Y2:URAM_CAS_DLY_X7Y2 URAM_CAS_DLY_X3Y1:URAM_CAS_DLY_X3Y1 URAM_CAS_DLY_X3Y2:URAM_CAS_DLY_X3Y2}
resize_pblock [get_pblocks pblock_slash] -add {DSP_X8Y46:DSP_X11Y93 DSP_X8Y94:DSP_X11Y141 DSP_X12Y46:DSP_X15Y93 DSP_X12Y94:DSP_X15Y141 DSP_X16Y46:DSP_X19Y93 DSP_X16Y94:DSP_X19Y141 DSP_X20Y46:DSP_X23Y93 DSP_X20Y94:DSP_X23Y141 DSP_X4Y46:DSP_X7Y93 DSP_X4Y94:DSP_X7Y141}
resize_pblock [get_pblocks pblock_slash] -add {DSP58_CPLX_X4Y46:DSP58_CPLX_X5Y93 DSP58_CPLX_X4Y94:DSP58_CPLX_X5Y141 DSP58_CPLX_X6Y46:DSP58_CPLX_X7Y93 DSP58_CPLX_X6Y94:DSP58_CPLX_X7Y141 DSP58_CPLX_X8Y46:DSP58_CPLX_X9Y93 DSP58_CPLX_X8Y94:DSP58_CPLX_X9Y141 DSP58_CPLX_X10Y46:DSP58_CPLX_X11Y93 DSP58_CPLX_X10Y94:DSP58_CPLX_X11Y141 DSP58_CPLX_X2Y46:DSP58_CPLX_X3Y93 DSP58_CPLX_X2Y94:DSP58_CPLX_X3Y141}
resize_pblock [get_pblocks pblock_slash] -add {IRI_QUAD_X107Y396:IRI_QUAD_X134Y779 IRI_QUAD_X107Y780:IRI_QUAD_X134Y1163 IRI_QUAD_X135Y396:IRI_QUAD_X162Y779 IRI_QUAD_X135Y780:IRI_QUAD_X162Y1163 IRI_QUAD_X163Y396:IRI_QUAD_X190Y779 IRI_QUAD_X163Y780:IRI_QUAD_X190Y1163 IRI_QUAD_X191Y396:IRI_QUAD_X218Y779 IRI_QUAD_X191Y780:IRI_QUAD_X218Y1163 IRI_QUAD_X219Y396:IRI_QUAD_X236Y779 IRI_QUAD_X219Y780:IRI_QUAD_X236Y1163 IRI_QUAD_X79Y396:IRI_QUAD_X106Y779 IRI_QUAD_X79Y780:IRI_QUAD_X106Y1163}
set_property CONTAIN_ROUTING 1 [get_pblocks pblock_slash]
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_slash]
set_property SNAPPING_MODE ON [get_pblocks pblock_slash]
set_property IS_SOFT FALSE [get_pblocks pblock_slash]

# HBM strip: the static band between the user region and the HBM NMU row (slice rows Y860..Y903).
# It holds the 64 CDC FIFOs (LUTRAM), the user-clock boundary logic and the HBM-clock output and
# capture registers next to every NMU. The band is taken out of pblock_slash for every site type.
resize_pblock [get_pblocks pblock_slash] -remove {SLICE_X28Y860:SLICE_X351Y898 DSP_X0Y430:DSP_X23Y439 DSP58_CPLX_X0Y430:DSP58_CPLX_X11Y439 RAMB18_X0Y432:RAMB18_X16Y441 RAMB36_X0Y216:RAMB36_X16Y220 URAM288_X0Y216:URAM288_X8Y220 IRI_QUAD_X0Y3468:IRI_QUAD_X244Y3547 NOC_NSU512_X0Y18:NOC_NSU512_X3Y18}

create_pblock pblock_hbm_strip
add_cells_to_pblock [get_pblocks pblock_hbm_strip] [get_cells top_i/static_region/hbm_strip]
resize_pblock [get_pblocks pblock_hbm_strip] -add {SLICE_X16Y860:SLICE_X379Y903}
set_property IS_SOFT FALSE [get_pblocks pblock_hbm_strip]

# The strip's boundary registers (bnd_*: every signal to and from the user region) sit in the
# bottom rows of the band, next to the user region, so each boundary path is one short hop at the
# boundary clock. Spread over the whole band they cost about 2 ns of route at 450 MHz.
create_pblock pblock_hbm_strip_bnd
add_cells_to_pblock [get_pblocks pblock_hbm_strip_bnd] [get_cells -hierarchical -filter {PRIMITIVE_LEVEL == LEAF && NAME =~ top_i/static_region/hbm_strip/inst/u_port_*bnd_*}]
resize_pblock [get_pblocks pblock_hbm_strip_bnd] -add {SLICE_X16Y860:SLICE_X379Y871}
set_property PARENT pblock_hbm_strip [get_pblocks pblock_hbm_strip_bnd]
set_property IS_SOFT FALSE [get_pblocks pblock_hbm_strip_bnd]

# The HBM NMUs sit at the top of SLR2, so the user logic behind every HBM port has to stay in SLR2:
# the 64 ports' wide kernel-side interfaces would exceed the SLR1/SLR2 SLL budget. Without this the
# placer's first SLR partition can put part of the default RM's HBM kernels in SLR1 (seen with a
# 512-bit boundary: 42k SLLs needed against 18,870).
set_property USER_SLR_ASSIGNMENT SLR2 [get_cells -quiet {top_i/slash/hbm_bandwidth_0 top_i/slash/hbm_bandwidth_1 top_i/slash/hbm_bandwidth_2 top_i/slash/hbm_bandwidth_3 top_i/slash/hbm_bandwidth_4 top_i/slash/hbm_bandwidth_5 top_i/slash/hbm_bandwidth_6 top_i/slash/hbm_bandwidth_7 top_i/slash/hbm_bandwidth_8 top_i/slash/hbm_bandwidth_9 top_i/slash/hbm_bandwidth_10 top_i/slash/hbm_bandwidth_11 top_i/slash/hbm_bandwidth_12 top_i/slash/hbm_bandwidth_13 top_i/slash/hbm_bandwidth_14 top_i/slash/hbm_bandwidth_15 top_i/slash/hbm_bandwidth_16 top_i/slash/hbm_bandwidth_17 top_i/slash/hbm_bandwidth_18 top_i/slash/hbm_bandwidth_19 top_i/slash/hbm_bandwidth_20 top_i/slash/hbm_bandwidth_21 top_i/slash/hbm_bandwidth_22 top_i/slash/hbm_bandwidth_23 top_i/slash/hbm_bandwidth_24 top_i/slash/hbm_bandwidth_25 top_i/slash/hbm_bandwidth_26 top_i/slash/hbm_bandwidth_27 top_i/slash/hbm_bandwidth_28 top_i/slash/hbm_bandwidth_29 top_i/slash/hbm_bandwidth_30 top_i/slash/hbm_bandwidth_31 top_i/slash/hbm_bandwidth_32 top_i/slash/hbm_bandwidth_33 top_i/slash/hbm_bandwidth_34 top_i/slash/hbm_bandwidth_35 top_i/slash/hbm_bandwidth_36 top_i/slash/hbm_bandwidth_37 top_i/slash/hbm_bandwidth_38 top_i/slash/hbm_bandwidth_39 top_i/slash/hbm_bandwidth_40 top_i/slash/hbm_bandwidth_41 top_i/slash/hbm_bandwidth_42 top_i/slash/hbm_bandwidth_43 top_i/slash/hbm_bandwidth_44 top_i/slash/hbm_bandwidth_45 top_i/slash/hbm_bandwidth_46 top_i/slash/hbm_bandwidth_47 top_i/slash/hbm_bandwidth_48 top_i/slash/hbm_bandwidth_49 top_i/slash/hbm_bandwidth_50 top_i/slash/hbm_bandwidth_51 top_i/slash/hbm_bandwidth_52 top_i/slash/hbm_bandwidth_53 top_i/slash/hbm_bandwidth_54 top_i/slash/hbm_bandwidth_55 top_i/slash/hbm_bandwidth_56 top_i/slash/hbm_bandwidth_57 top_i/slash/hbm_bandwidth_58 top_i/slash/hbm_bandwidth_59 top_i/slash/hbm_bandwidth_60 top_i/slash/hbm_bandwidth_61 top_i/slash/hbm_bandwidth_62 top_i/slash/hbm_bandwidth_63 top_i/slash/hbm_sc_* top_i/slash/hbm_rs_*}]

# The default RM's side of the HBM boundary (hbm_bnd_*, one hbm_strip_bnd per port) sits in the rows
# of pblock_slash right under the strip band, so every boundary signal is a short flop-to-flop hop
# into pblock_hbm_strip_bnd. Linked RMs get the same pblock from the linker (hbm_sc_*_bnd).
create_pblock pblock_hbm_bnd_rm
resize_pblock [get_pblocks pblock_hbm_bnd_rm] -add {SLICE_X28Y820:SLICE_X351Y859}
set_property PARENT pblock_slash [get_pblocks pblock_hbm_bnd_rm]
set_property IS_SOFT FALSE [get_pblocks pblock_hbm_bnd_rm]
add_cells_to_pblock [get_pblocks pblock_hbm_bnd_rm] [get_cells -quiet {top_i/slash/hbm_bnd_*}]

# The reset blocks of the two strip clocks sit next to the band. Their outputs reach the strip
# through its asynchronous reset synchronisers (untimed), so they do not have to be spread toward
# all 64 ports; left free, the placer pulls their output flops away from the rest of the block.
create_pblock pblock_rst_bnd
add_cells_to_pblock [get_pblocks pblock_rst_bnd] [get_cells -quiet {top_i/static_region/clk_rst_shell/proc_sys_reset_1 top_i/static_region/clk_rst_shell/service_rst_conv_in top_i/static_region/clk_rst_shell/service_rst_pipe_slr0}]
resize_pblock [get_pblocks pblock_rst_bnd] -add {SLICE_X352Y836:SLICE_X379Y847}
set_property IS_SOFT FALSE [get_pblocks pblock_rst_bnd]
create_pblock pblock_rst_hbm
add_cells_to_pblock [get_pblocks pblock_rst_hbm] [get_cells top_i/static_region/proc_sys_reset_1]
resize_pblock [get_pblocks pblock_rst_hbm] -add {SLICE_X352Y848:SLICE_X379Y859}
set_property IS_SOFT FALSE [get_pblocks pblock_rst_hbm]

# HBM clock: DPLL in SLR2 at the left end of the HBM row.
set_property LOC DPLL_X0Y18 [get_cells -hierarchical -filter {NAME =~ top_i/static_region/clk_wizard_0/* && REF_NAME == DPLL}]

# pblock_clk_rst on the compute shell holds the clock wizards only (trial12, 2026-11-26). trial11 left
# them free: 1946 of the user wizard's 4076 fabric cells shared configuration frames with pblock_slash,
# and on hardware roughly 1 boot into compute in 16 came up with the user wizard unlocked (service,
# whose wizards are pinned, 0 in 15+). trial10 pinned clk_rst_shell's SmartConnect as well and failed
# clk_pl_0 by 1.63 ns (it also drives the HBM strip's control port at SLICE_X352Y863), so here the
# SmartConnect and build-ID GPIO stay free and top.tcl puts AXI-Lite register slices
# (rs_clk_wizard_*_0..3; the filter below does not match them) between the SmartConnect and each wizard. Row Y1 (SLICE rows 0-91), just above
# the MMCMs (row Y0), is a row no partition reaches. Only fabric primitives are listed: the MMCMs and
# BUFGCEs place themselves.
create_pblock pblock_clk_rst
resize_pblock [get_pblocks pblock_clk_rst] -add {SLICE_X164Y0:SLICE_X379Y91}
add_cells_to_pblock [get_pblocks pblock_clk_rst] [get_cells -quiet -hierarchical -filter {NAME =~ top_i/static_region/clk_rst_shell/clk_wizard_*/* && IS_PRIMITIVE && (REF_NAME =~ LUT* || REF_NAME =~ FD* || REF_NAME =~ CARRY* || REF_NAME =~ RAM* || REF_NAME =~ SRL* || REF_NAME =~ MUXF* || REF_NAME =~ LOOKAHEAD*)}]
