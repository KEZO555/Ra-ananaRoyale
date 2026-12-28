#!/bin/bash
# tests/net.sh <folder> [test]: starts two copies of the game that play together on this computer. GODOT = the program
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; O=$1; T=${2:-net}; mkdir -p "$O"; rm -f "$O"/net_*_h "$O"/net_*_g; export RR_TEST=1 RR_PORT=${RR_PORT:-24750}
RR_ROLE=host RR_SEED=5 timeout ${RR_SECS:-300} ${RR_WINDOW:-} "$G" ${RR_VIEW:---headless} --path . tests/play.tscn -- "$O" $T > "$O/host.log" 2>&1 & A=$!
RR_ROLE=guest RR_SEED=9 timeout ${RR_SECS:-300} "$G" --headless --path . tests/play.tscn -- "$O" $T > "$O/guest.log" 2>&1; wait $A
for r in host guest; do echo "== $r"; grep -E "^ok|^FAIL|SCRIPT ERR" "$O/$r.log" | grep -v save_jpg; done
