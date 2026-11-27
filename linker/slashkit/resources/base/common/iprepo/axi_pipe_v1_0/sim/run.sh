#!/bin/bash
# Randomised regression of slash_axi_pipe (xsim): STAGES 1..3, random valids and readies, full rate.
# Usage: run.sh [work dir] (default: a new directory under /tmp).
source /nfs/amd/2025.1/Vivado/settings64.sh > /dev/null
here=$(cd $(dirname $0) && pwd)
work=${1:-$(mktemp -d /tmp/axi_pipe_sim.XXXXXX)}
mkdir -p $work && cd $work && echo "work dir: $work"
xvlog -sv $here/../hdl/slash_axi_pipe.sv $here/tb_slash_axi_pipe.sv > comp.log 2>&1 || { grep ERROR comp.log; exit 1; }
n=0; f=0
for st in 1 2 3; do
  xelab -debug off -s tb$st work.tb -generic_top STAGES=$st -timescale 1ns/1ps > elab$st.log 2>&1 || { grep ERROR elab$st.log; exit 1; }
  for t in "100 100 FULL" "70 70" "100 30" "30 100" "50 50"; do
    set -- $t
    for s in 1 2; do
      n=$((n+1))
      r=$(xsim tb$st -R --onfinish quit -sv_seed $((st*100+n)) -testplusarg PV=$1 -testplusarg PR=$2 ${3:+-testplusarg FULL} 2>&1 | grep -E "RESULT|ERR|STAGES=|overflow" | head -4 | tr '\n' ' ')
      case "$r" in *overflow*) f=$((f+1)); echo "OVERFLOW STAGES=$st PV=$1 PR=$2 $3: $r";; *"RESULT PASS"*) ;; *) f=$((f+1)); echo "STAGES=$st PV=$1 PR=$2 $3 seed $s: $r";; esac
      [ -n "$3" ] && break
    done
  done
done
echo "$((n-f))/$n PASS"
