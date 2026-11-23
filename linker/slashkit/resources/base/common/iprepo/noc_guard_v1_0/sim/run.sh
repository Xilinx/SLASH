#!/bin/bash
# Randomised regression of slash_noc_guard (xsim).
source /nfs/amd/2025.1/Vivado/settings64.sh > /dev/null
cd $(dirname $0)
xvlog -sv ../hdl/slash_noc_guard.sv tb_slash_noc_guard.sv $XILINX_VIVADO/data/verilog/src/glbl.v > comp.log 2>&1 || { grep ERROR comp.log; exit 1; }
xelab -debug off -s tbs work.tb work.glbl -L xpm -timescale 1ns/1ps > elab.log 2>&1 || { grep ERROR elab.log; exit 1; }
n=0; f=0
for pv in 100 80 40; do for pr in 100 70 25; do for t in "3000 3001" "3000 3300" "5000 5000" "2000 2600" "4000 4000 1"; do
  set -- $t; n=$((n+1))
  r=$(xsim tbs -R --onfinish quit -sv_seed $n -testplusarg SEED=$n -testplusarg PV=$pv -testplusarg PR=$pr \
      -testplusarg T_BLOCK=$1 -testplusarg T_FORCE=$2 ${3:+-testplusarg NOFORCE=1} 2>&1 | grep -E "RESULT|ERR" | head -3 | tr '\n' ' ')
  case "$r" in *PASS*) ;; *) f=$((f+1)); echo "PV=$pv PR=$pr T=$t: $r";; esac
done; done; done
echo "$((n-f))/$n PASS"
