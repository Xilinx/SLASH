#!/bin/bash
# Randomised regression of slash_axil_cdc_pipe (xsim): STAGES 1..3, control/user clock ratios from a
# user clock 4x faster to one slower than the control clock, random valids and readies.
# Usage: run.sh [work dir] (default: a new directory under /tmp).
source /nfs/amd/2025.1/Vivado/settings64.sh > /dev/null
here=$(cd $(dirname $0) && pwd)
work=${1:-$(mktemp -d /tmp/axil_cdc_sim.XXXXXX)}
mkdir -p $work && cd $work && echo "work dir: $work"
X=$XILINX_VIVADO/data/ip/xpm
xvlog -sv $X/xpm_cdc/hdl/xpm_cdc.sv $X/xpm_memory/hdl/xpm_memory.sv $X/xpm_fifo/hdl/xpm_fifo.sv \
  $here/../hdl/slash_axil_cdc_pipe.sv $here/tb_slash_axil_cdc_pipe.sv > comp.log 2>&1 || { grep ERROR comp.log; exit 1; }
xvlog $XILINX_VIVADO/data/verilog/src/glbl.v >> comp.log 2>&1
n=0; f=0
for st in 1 2 3; do
  xelab -debug off -s tb$st work.tb work.glbl -generic_top STAGES=$st -timescale 1ps/1ps > elab$st.log 2>&1 || { grep ERROR elab$st.log; exit 1; }
  for clk in "5000 1250" "5000 2500" "5000 6000" "5000 1666" "3000 5000"; do
    for t in "100 100" "70 70" "30 100" "100 30"; do
      set -- $clk $t; n=$((n+1))
      r=$(xsim tb$st -R --onfinish quit -sv_seed $((st*1000+n)) -testplusarg S_PS=$1 -testplusarg M_PS=$2 -testplusarg PV=$3 -testplusarg PR=$4 2>&1 | grep -E "RESULT|ERR|overflow|STAGES=" | head -4 | tr '\n' ' ')
      case "$r" in *overflow*) f=$((f+1)); echo "OVERFLOW $st $clk $t: $r";; *"RESULT PASS"*) ;; *) f=$((f+1)); echo "STAGES=$st S/M=$1/$2 PV/PR=$3/$4: $r";; esac
    done
  done
done
echo "$((n-f))/$n PASS"
