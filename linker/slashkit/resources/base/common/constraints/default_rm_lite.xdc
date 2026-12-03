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
# Used only with SLASH_DEFAULT_RM=lite on a shell with the HBM strip (common/scripts/default_rm_lite.tcl,
# add_constraints.tcl). The lite default RM
# drives just hbm_bnd_00; the other boundary slices have no traffic source, and opt_design would
# remove them. Keeping them keeps the 64 x 256-bit boundary as the full default RM builds it: the
# same cells in pblock_hbm_bnd_rm and the same partition pin placement for the linked designs.
set_property DONT_TOUCH true [get_cells -hierarchical -filter {PRIMITIVE_LEVEL == LEAF && NAME =~ top_i/slash/hbm_bnd_*}]
