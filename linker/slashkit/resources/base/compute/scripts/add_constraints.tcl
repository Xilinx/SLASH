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

set src_dir        [file dirname [file normalize [info script]]]
set cwd            [pwd]

import_files -fileset constrs_1 -norecurse "$src_dir/../constraints/impl.xdc"
import_files -fileset constrs_1 -norecurse "$src_dir/../constraints/impl.pins.xdc"
import_files -fileset utils_1   -norecurse "$src_dir/../constraints/opt.post.tcl"
import_files -fileset utils_1   -norecurse "$src_dir/../constraints/place.pre.tcl"
import_files -fileset utils_1   -norecurse "$src_dir/../constraints/write_device_image.pre.tcl"
set_property -dict { used_in_synthesis false    processing_order NORMAL } [get_files *impl.xdc]
set_property -dict { used_in_synthesis false    processing_order NORMAL } [get_files *impl.pins.xdc]

# SLASH_DEFAULT_RM=lite on a shell with the HBM strip: keep the default RM's boundary slices
# (common/constraints/default_rm_lite.xdc; default_rm_lite.tcl counts them).
if {[info exists ::env(SLASH_DEFAULT_RM)] && $::env(SLASH_DEFAULT_RM) eq "lite"
    && [info exists ::slash_lite_hbm_bnd] && $::slash_lite_hbm_bnd > 0} {
  import_files -fileset constrs_1 -norecurse "$src_dir/../../common/constraints/default_rm_lite.xdc"
  set_property -dict { used_in_synthesis false    processing_order NORMAL } [get_files *default_rm_lite.xdc]
}

set_property STEPS.OPT_DESIGN.TCL.POST         [get_files *opt.post.tcl]                [get_runs impl_1]
set_property STEPS.PLACE_DESIGN.TCL.PRE        [get_files *place.pre.tcl]               [get_runs impl_1]
set_property STEPS.WRITE_DEVICE_IMAGE.TCL.PRE  [get_files *write_device_image.pre.tcl]  [get_runs impl_1]