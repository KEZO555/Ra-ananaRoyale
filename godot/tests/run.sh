#!/bin/bash
# tests/run.sh <seconds> <scene> [arguments]: runs a test scene in a window outside the screen
cd "$(dirname "$0")/.."; G=${GODOT:-../tools/godot/Godot_v4.8-stable_win64_console.exe}; T=$1; S=$2; shift 2
timeout $T "$G" --path . --resolution ${RR_RES:-1600x900} --position ${RR_POS:--4000,0} --disable-vsync $RR_ARGS tests/$S.tscn -- "$@" 2>&1 | grep -v "^$\|^Godot Engine\|leaked\|^   at: \(~\|cleanup\)"
