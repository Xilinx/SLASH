#!/bin/bash
source /nfs/amd/2025.1/Vivado/settings64.sh
cd $(dirname $0)
xvlog -sv ../hdl/hbm_strip_bnd.sv tb_hbm_strip_bnd.sv > comp.log 2>&1 || { grep ERROR comp.log; exit 1; }
xelab -debug off -s tb tb_bnd -timescale 1ps/1ps > elab.log 2>&1 || { grep ERROR elab.log; exit 1; }
for a in "PV=100 PR=100 SEED=1" "PV=70 PR=70 SEED=2" "PV=100 PR=30 SEED=3" "PV=30 PR=100 SEED=4" "PV=90 PR=90 SEED=5" "PV=50 PR=50 SEED=6"; do
  s=$(echo $a | grep -o "SEED=[0-9]*" | cut -d= -f2)
  echo "== $a: $(xsim tb -R --onfinish quit -sv_seed $s $(for x in $a; do echo -n "-testplusarg $x "; done) 2>&1 | grep -E "RESULT|bw:|ERR" | tr '\n' ' ')"
done
