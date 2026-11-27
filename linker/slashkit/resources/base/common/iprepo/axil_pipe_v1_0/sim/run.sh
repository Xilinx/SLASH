#!/bin/bash
# Randomised regression of slash_axil_pipe (xsim): STAGES 1..4, random valids and readies, and a
# full-rate run per STAGES.
# Usage: run.sh [work dir] (default: a new directory under /tmp); nothing is written next to the sources.
source /nfs/amd/2025.1/Vivado/settings64.sh > /dev/null
here=$(cd $(dirname $0) && pwd)
work=${1:-$(mktemp -d /tmp/axil_pipe_sim.XXXXXX)}
mkdir -p $work && cd $work && echo "work dir: $work"
xvlog -sv $here/../hdl/slash_axil_pipe.sv $here/tb_slash_axil_pipe.sv > comp.log 2>&1 || { grep ERROR comp.log; exit 1; }
n=0; f=0
for st in 1 2 3 4; do
  xelab -debug off -s tb$st work.tb -generic_top STAGES=$st -timescale 1ns/1ps > elab$st.log 2>&1 || { grep ERROR elab$st.log; exit 1; }
  for t in "100 100 FULL" "70 70" "100 30" "30 100" "50 50" "90 10" "10 90"; do
    set -- $t
    for s in 1 2 3; do
      n=$((n+1))
      r=$(xsim tb$st -R --onfinish quit -sv_seed $((st*100+n)) -testplusarg SEED=$((st*100+n)) -testplusarg PV=$1 -testplusarg PR=$2 ${3:+-testplusarg FULL} 2>&1 | grep -E "RESULT|ERR|STAGES=|overflow" | head -4 | tr '\n' ' ')
      case "$r" in *overflow*) f=$((f+1)); echo "OVERFLOW STAGES=$st PV=$1 PR=$2 $3: $r";; *"RESULT PASS"*) ;; *) f=$((f+1)); echo "STAGES=$st PV=$1 PR=$2 $3 seed $s: $r";; esac
      [ -n "$3" ] && break
    done
  done
done
echo "$((n-f))/$n PASS"
