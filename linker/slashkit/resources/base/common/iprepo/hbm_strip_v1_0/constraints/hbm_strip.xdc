# Clock crossings of the CDC FIFOs (hbm_strip_afifo). The pointer synchronisers (xpm_cdc_gray) and
# the control/status synchronisers (xpm_cdc_array_single) carry their own constraints.
#
# RAM write clock -> any register on the read clock. An entry is loaded only after its write pointer
# has gone through the synchroniser, so the data has been stable for several read-clock cycles.
# The FIFOs with a raw read port (AW, AR, W) are loaded into the port's own NMU-facing registers,
# so the constraint covers every path that starts at a FIFO RAM; such paths only ever end on the
# read clock. Keep them short anyway, so each RAM stays next to the registers it feeds.
#
# Plain commands only: an IP-scoped XDC rejects Tcl control flow such as foreach. The cell names
# match the RAMs of the five hbm_strip_afifo instances of every port (u_awf, u_arf, u_wf, u_bf,
# u_rf) and not those of the synchronous FIFOs (u_wlq, u_aiq). The startpoints are the leaf
# RAMD32/RAMS32 cells; the RAM32M16 macros around them are not valid timing startpoints.
set_max_delay -datapath_only 2.000 \
  -from [get_cells -hier -filter {NAME =~ *u_*f/*mem*_reg* && REF_NAME =~ RAM?32}]
