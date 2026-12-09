# (c) Copyright 2024, Advanced Micro Devices, Inc.
#
# Permission is hereby granted, free of charge, to any person obtaining a
# copy of this software and associated documentation files (the "Software"),
# to deal in the Software without restriction, including without limitation
# the rights to use, copy, modify, merge, publish, distribute, sublicense,
# and/or sell copies of the Software, and to permit persons to whom the
# Software is furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
# THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
# FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
# DEALINGS IN THE SOFTWARE.
############################################################

create_pblock pblock_slash
add_cells_to_pblock [get_pblocks pblock_slash] [get_cells -quiet [list top_i/slash]]
resize_pblock [get_pblocks pblock_slash] -add {SLICE_X28Y716:SLICE_X351Y879 SLICE_X48Y620:SLICE_X351Y715 SLICE_X244Y575:SLICE_X351Y619 SLICE_X84Y575:SLICE_X163Y619 SLICE_X244Y574:SLICE_X323Y574 SLICE_X28Y716:SLICE_X351Y898}
resize_pblock [get_pblocks pblock_slash] -add {BUFG_FABRIC_X4Y144:BUFG_FABRIC_X4Y239 BUFG_FABRIC_X3Y168:BUFG_FABRIC_X3Y239 BUFG_FABRIC_X0Y144:BUFG_FABRIC_X2Y239}
resize_pblock [get_pblocks pblock_slash] -add {BUFG_PS_X2Y48:BUFG_PS_X2Y59}
resize_pblock [get_pblocks pblock_slash] -add {DSP58_CPLX_X0Y310:DSP58_CPLX_X11Y439 DSP58_CPLX_X8Y287:DSP58_CPLX_X11Y309 DSP58_CPLX_X0Y287:DSP58_CPLX_X3Y309}
resize_pblock [get_pblocks pblock_slash] -add {DSP_X0Y310:DSP_X23Y439 DSP_X16Y287:DSP_X23Y309 DSP_X0Y287:DSP_X7Y309}
resize_pblock [get_pblocks pblock_slash] -add {IRI_QUAD_X18Y2892:IRI_QUAD_X229Y3547 IRI_QUAD_X29Y2508:IRI_QUAD_X229Y2891 IRI_QUAD_X65Y2328:IRI_QUAD_X83Y2507 IRI_QUAD_X33Y2328:IRI_QUAD_X48Y2507 IRI_QUAD_X65Y2324:IRI_QUAD_X80Y2327}
resize_pblock [get_pblocks pblock_slash] -add {NOC_NMU512_X0Y13:NOC_NMU512_X3Y17 NOC_NMU512_X3Y12:NOC_NMU512_X3Y12 NOC_NMU512_X0Y12:NOC_NMU512_X1Y12}
resize_pblock [get_pblocks pblock_slash] -add {NOC_NPS_VNOC_X0Y26:NOC_NPS_VNOC_X3Y36 NOC_NPS_VNOC_X3Y24:NOC_NPS_VNOC_X3Y25 NOC_NPS_VNOC_X0Y24:NOC_NPS_VNOC_X1Y25}
resize_pblock [get_pblocks pblock_slash] -add {NOC_NSU512_X0Y13:NOC_NSU512_X3Y18 NOC_NSU512_X3Y12:NOC_NSU512_X3Y12 NOC_NSU512_X0Y12:NOC_NSU512_X1Y12}
resize_pblock [get_pblocks pblock_slash] -add {RAMB18_X1Y312:RAMB18_X15Y441 RAMB18_X10Y288:RAMB18_X15Y311 RAMB18_X2Y288:RAMB18_X5Y311}
resize_pblock [get_pblocks pblock_slash] -add {RAMB36_X1Y156:RAMB36_X15Y220 RAMB36_X10Y144:RAMB36_X15Y155 RAMB36_X2Y144:RAMB36_X5Y155}
resize_pblock [get_pblocks pblock_slash] -add {URAM288_X0Y180:URAM288_X7Y220 URAM288_X1Y156:URAM288_X7Y179 URAM288_X6Y144:URAM288_X7Y155 URAM288_X2Y144:URAM288_X3Y155}
resize_pblock [get_pblocks pblock_slash] -add {URAM_CAS_DLY_X0Y8:URAM_CAS_DLY_X7Y8 URAM_CAS_DLY_X1Y7:URAM_CAS_DLY_X7Y7 URAM_CAS_DLY_X6Y6:URAM_CAS_DLY_X7Y6 URAM_CAS_DLY_X2Y6:URAM_CAS_DLY_X3Y6}
resize_pblock [get_pblocks pblock_slash] -add {CLOCKREGION_X4Y7:CLOCKREGION_X5Y7}
set_property SNAPPING_MODE ON [get_pblocks pblock_slash]
set_property IS_SOFT FALSE [get_pblocks pblock_slash]
create_pblock pblock_service_layer
add_cells_to_pblock [get_pblocks pblock_service_layer] [get_cells -quiet [list top_i/service_layer]]
resize_pblock [get_pblocks pblock_service_layer] -add {SLICE_X0Y524:SLICE_X27Y619 SLICE_X256Y522:SLICE_X363Y523 SLICE_X0Y428:SLICE_X163Y523 SLICE_X244Y428:SLICE_X363Y521 SLICE_X0Y284:SLICE_X363Y427 SLICE_X48Y236:SLICE_X363Y283}
resize_pblock [get_pblocks pblock_service_layer] -add {BUFGCE_X0Y0:BUFGCE_X0Y23 BUFGCE_X11Y0:BUFGCE_X12Y23}
resize_pblock [get_pblocks pblock_service_layer] -add {BUFG_FABRIC_X4Y48:BUFG_FABRIC_X4Y143 BUFG_FABRIC_X3Y48:BUFG_FABRIC_X3Y119 BUFG_FABRIC_X1Y48:BUFG_FABRIC_X2Y143 BUFG_FABRIC_X0Y72:BUFG_FABRIC_X0Y143}
resize_pblock [get_pblocks pblock_service_layer] -add {BUFG_GT_X0Y167:BUFG_GT_X1Y48}
resize_pblock [get_pblocks pblock_service_layer] -add {BUFG_GT_SYNC_X0Y286:BUFG_GT_SYNC_X1Y82}
resize_pblock [get_pblocks pblock_service_layer] -add {BUFG_PS_X1Y24:BUFG_PS_X1Y47}
resize_pblock [get_pblocks pblock_service_layer] -add {DCMAC_X0Y2:DCMAC_X1Y0}
resize_pblock [get_pblocks pblock_service_layer] -add {DPLL_X14Y6:DPLL_X14Y7 DPLL_X3Y8:DPLL_X3Y11 DPLL_X1Y7:DPLL_X1Y7 DPLL_X0Y10:DPLL_X0Y13}
resize_pblock [get_pblocks pblock_service_layer] -add {DSP58_CPLX_X8Y118:DSP58_CPLX_X11Y261 DSP58_CPLX_X4Y118:DSP58_CPLX_X7Y213 DSP58_CPLX_X0Y118:DSP58_CPLX_X3Y261}
resize_pblock [get_pblocks pblock_service_layer] -add {DSP_X16Y118:DSP_X23Y261 DSP_X8Y118:DSP_X15Y213 DSP_X0Y118:DSP_X7Y261}
resize_pblock [get_pblocks pblock_service_layer] -add {GTM_QUAD_X1Y7:GTM_QUAD_X1Y8 GTM_QUAD_X0Y9:GTM_QUAD_X0Y10}
resize_pblock [get_pblocks pblock_service_layer] -add {GTM_REFCLK_X1Y14:GTM_REFCLK_X1Y17 GTM_REFCLK_X0Y18:GTM_REFCLK_X0Y21}
resize_pblock [get_pblocks pblock_service_layer] -add {HSC_X0Y1:HSC_X0Y1}
resize_pblock [get_pblocks pblock_service_layer] -add {ILKNF_X0Y0:ILKNF_X0Y0}
resize_pblock [get_pblocks pblock_service_layer] -add {IRI_QUAD_X0Y2124:IRI_QUAD_X3Y2507 IRI_QUAD_X67Y2116:IRI_QUAD_X86Y2123 IRI_QUAD_X0Y1740:IRI_QUAD_X48Y2123 IRI_QUAD_X65Y1740:IRI_QUAD_X86Y2115 IRI_QUAD_X29Y1356:IRI_QUAD_X86Y1739 IRI_QUAD_X0Y1164:IRI_QUAD_X244Y1355 IRI_QUAD_X29Y972:IRI_QUAD_X244Y1163}
resize_pblock [get_pblocks pblock_service_layer] -add {MMCM_X0Y0:MMCM_X0Y0 MMCM_X11Y0:MMCM_X12Y0}
resize_pblock [get_pblocks pblock_service_layer] -add {MRMAC_X0Y3:MRMAC_X1Y1}
resize_pblock [get_pblocks pblock_service_layer] -add {NOC_NMU512_X3Y5:NOC_NMU512_X3Y10 NOC_NMU512_X2Y5:NOC_NMU512_X2Y8 NOC_NMU512_X0Y5:NOC_NMU512_X1Y10}
resize_pblock [get_pblocks pblock_service_layer] -add {NOC_NPS_VNOC_X3Y10:NOC_NPS_VNOC_X3Y21 NOC_NPS_VNOC_X2Y10:NOC_NPS_VNOC_X2Y17 NOC_NPS_VNOC_X0Y10:NOC_NPS_VNOC_X1Y21}
resize_pblock [get_pblocks pblock_service_layer] -add {NOC_NSU512_X3Y5:NOC_NSU512_X3Y10 NOC_NSU512_X2Y5:NOC_NSU512_X2Y8 NOC_NSU512_X0Y5:NOC_NSU512_X1Y10}
resize_pblock [get_pblocks pblock_service_layer] -add {RAMB18_X10Y120:RAMB18_X16Y263 RAMB18_X6Y120:RAMB18_X9Y215 RAMB18_X1Y120:RAMB18_X5Y263 RAMB18_X0Y144:RAMB18_X0Y311}
resize_pblock [get_pblocks pblock_service_layer] -add {RAMB36_X10Y60:RAMB36_X16Y131 RAMB36_X6Y60:RAMB36_X9Y107 RAMB36_X1Y60:RAMB36_X5Y131 RAMB36_X0Y72:RAMB36_X0Y155}
resize_pblock [get_pblocks pblock_service_layer] -add {URAM288_X6Y60:URAM288_X8Y131 URAM288_X4Y60:URAM288_X5Y107 URAM288_X1Y60:URAM288_X3Y131 URAM288_X0Y72:URAM288_X0Y132}
resize_pblock [get_pblocks pblock_service_layer] -add {URAM_CAS_DLY_X6Y2:URAM_CAS_DLY_X8Y5 URAM_CAS_DLY_X4Y2:URAM_CAS_DLY_X5Y4 URAM_CAS_DLY_X1Y2:URAM_CAS_DLY_X3Y5 URAM_CAS_DLY_X0Y3:URAM_CAS_DLY_X0Y5}
set_property SNAPPING_MODE ON [get_pblocks pblock_service_layer]
set_property IS_SOFT FALSE [get_pblocks pblock_service_layer]
set_property NOC_HIGH_ID_MAX 63 [get_pblocks pblock_service_layer]
set_property NOC_HIGH_ID_MIN 49 [get_pblocks pblock_service_layer]
set_property NOC_HIGH_ID_MAX 48 [get_pblocks pblock_slash]
set_property NOC_HIGH_ID_MIN 31 [get_pblocks pblock_slash]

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
add_cells_to_pblock [get_pblocks pblock_rst_bnd] [get_cells -quiet {top_i/static_region/clk_rst_shell/proc_sys_reset_bnd}]
resize_pblock [get_pblocks pblock_rst_bnd] -add {SLICE_X352Y836:SLICE_X379Y847}
set_property IS_SOFT FALSE [get_pblocks pblock_rst_bnd]
create_pblock pblock_rst_hbm
add_cells_to_pblock [get_pblocks pblock_rst_hbm] [get_cells top_i/static_region/proc_sys_reset_1]
resize_pblock [get_pblocks pblock_rst_hbm] -add {SLICE_X352Y848:SLICE_X379Y859}
set_property IS_SOFT FALSE [get_pblocks pblock_rst_hbm]

# HBM clock: DPLL in SLR2 at the left end of the HBM row.
set_property LOC DPLL_X0Y18 [get_cells -hierarchical -filter {NAME =~ top_i/static_region/clk_wizard_0/* && REF_NAME == DPLL}]

 #set_false_path -reset_path -from [get_pins {top_i/static_region/clk_rst_shell/proc_sys_reset_0/U0/ACTIVE_LOW_PR_OUT_DFF[0].FDRE_PER_N/C}]
 #set_false_path -reset_path -from [get_pins {top_i/static_region/clk_rst_shell/proc_sys_reset_1/U0/ACTIVE_LOW_PR_OUT_DFF[0].FDRE_PER_N/C}]
# The clock wizards that clock the partitions (and the SmartConnect and build-ID GPIO on the same
# AXI-Lite path) stay in SLR0 clock-region row Y1 (SLICE rows 0-91), just above their MMCMs (row Y0),
# a row no partition reaches in either shell. Left free, the placer may put their fabric logic in gaps
# of a partition's clock regions: in svc2 (2026-11-24, SLASH_DEFAULT_RM=lite) ~4000 cells of the user
# and boundary wizards went to X6Y7 and X9Y4-Y8, and every partial load afterwards left those wizards
# reading 0 and unlocked until a full reload. Only fabric primitives are listed: the MMCMs and BUFGCEs
# place themselves, and the reset cells pinned elsewhere (pblock_rst_bnd) keep their pblock.
create_pblock pblock_clk_rst
resize_pblock [get_pblocks pblock_clk_rst] -add {SLICE_X164Y0:SLICE_X379Y91}
add_cells_to_pblock [get_pblocks pblock_clk_rst] [get_cells -quiet -hierarchical -filter {(NAME =~ top_i/static_region/clk_rst_shell/clk_wizard_*/* || NAME =~ top_i/static_region/clk_rst_shell/smartconnect_0/* || NAME =~ top_i/static_region/clk_rst_shell/build_id_gpio/*) && IS_PRIMITIVE && (REF_NAME =~ LUT* || REF_NAME =~ FD* || REF_NAME =~ CARRY* || REF_NAME =~ RAM* || REF_NAME =~ SRL* || REF_NAME =~ MUXF* || REF_NAME =~ LOOKAHEAD*)}]
# The HBM strip's control registers (u_ctrl) sit next to the SmartConnect that drives them, not in
# the strip's band at the top of SLR2. Their AXI4-Lite read data otherwise crosses two SLRs within
# one 100 MHz cycle: q14 (2026-12-09) missed by 1.085 ns with 9.5 ns of route, svc6 met by 21 ps.
# Every other u_ctrl signal goes to or comes from the strip through xpm_cdc synchronisers, so the
# distance to the band is untimed.
add_cells_to_pblock [get_pblocks pblock_clk_rst] [get_cells -quiet top_i/static_region/hbm_strip/inst/u_ctrl]
