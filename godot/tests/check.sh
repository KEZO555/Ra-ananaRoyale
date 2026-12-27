#!/bin/bash
# reads all scripts, prints what is wrong
cd "$(dirname "$0")/.."; G=${GODOT:-../tools/godot/Godot_v4.8-stable_win64_console.exe}
timeout 60 "$G" --headless --path . --import >/dev/null 2>&1; timeout 60 "$G" --headless --path . --script tests/parse.gd 2>&1 | grep -E "BAD|SCRIPT|reload|SHADER" | sort | uniq | head -30
