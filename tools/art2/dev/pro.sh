#!/bin/bash
# usage: pro.sh OUTDIR ROOM[:flag,flag] "x,y,z,yaw,pitch" ...
# Shots in the REAL GAME (new engine, prologue rooms). The art folders of $PROJ (default
# /home/user/test-rooms) are copied into the game checkout $GAME (default /home/user/pro2) first.
# COLL=1 draws the game's collision shapes over the picture (art must match them).
# GREY=1 shows the greybox instead of the art (what the layout thread built).
OUT=$1; ROOM=$2; shift 2
S=${PROJ:-/home/user/test-rooms}; P=${GAME:-$S}
# (the art repo now holds the whole game: main was merged in. GAME is only for a separate game checkout.)
if [ "$S" != "$P" ]; then for d in assets/art2 scripts/art tools/art2; do mkdir -p $P/$d; cp -a $S/$d/. $P/$d/; done; fi
cd $P
godot --headless --path $P --import >/dev/null 2>&1
tools/art2/fix_imports.sh >/dev/null 2>&1
godot --headless --path $P --import 2>&1 | grep -iE "SCRIPT ERROR|Parse Error" | head
rm -rf $OUT; mkdir -p $OUT
ART=--art; [ -n "$GREY" ] && ART=
DBG=; [ -n "$COLL" ] && DBG=--debug-collisions
DISPLAY=:99 timeout 1200 godot $DBG --path $P --rendering-driver opengl3 res://tools/pro_shots.tscn -- --out=$OUT --room=$ROOM $ART "$@" 2>&1 | grep -E "SHOT|ERROR|SCRIPT|at: " | grep -v "ALSA\|audio\|status < 0\|init_output_device\|audio_server\|set_use_vsync" | head -40
python3 - $OUT <<'PY'
import sys, glob, os
from PIL import Image
out = sys.argv[1]
files = sorted(glob.glob(out + "/shot_*.png"), key=lambda f: int(os.path.basename(f)[5:-4]))
for s0 in range(0, len(files), 4):
    s = Image.new('RGB', (1280, 720))
    for i, f in enumerate(files[s0:s0 + 4]):
        s.paste(Image.open(f).convert('RGB').resize((640, 360), Image.LANCZOS), ((i % 2) * 640, (i // 2) * 360))
    s.save("%s/sheet_%d.png" % (out, s0 // 4))
PY
