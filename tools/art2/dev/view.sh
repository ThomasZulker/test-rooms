#!/bin/bash
# usage: view.sh OUTDIR [viewer args...]   (imports first; runs in $PROJ, default /home/user/test-rooms)
OUT=$1; shift
P=${PROJ:-/home/user/test-rooms}
cd $P
godot --headless --path $P --import >/dev/null 2>&1
tools/art2/fix_imports.sh >/dev/null 2>&1
godot --headless --path $P --import 2>&1 | grep -iE "SCRIPT ERROR|Parse Error" | head
rm -rf $OUT; mkdir -p $OUT
DISPLAY=:99 timeout 900 godot --path $P --rendering-driver opengl3 res://tools/art2/view.tscn -- --out=$OUT --tag=v "$@" 2>&1 | grep -E "VIEW|ERROR|error|SCRIPT" | grep -v "ALSA\|audio\|status < 0" | head -30
python3 /home/user/vt/sheet.py $OUT
