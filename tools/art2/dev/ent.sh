#!/bin/bash
# usage: ent.sh OUTDIR ROOM[:flags] [--hit=crate|breakable] "x,y,z,yaw,pitch" ...
# The game's scripted objects wearing their models, in the real game (tools/art2/ent_shots.tscn).
OUT=$1; ROOM=$2; shift 2
P=/home/user/test-rooms
cd $P
godot --headless --path $P --import >/dev/null 2>&1
tools/art2/fix_imports.sh >/dev/null 2>&1
godot --headless --path $P --import 2>&1 | grep -iE "SCRIPT ERROR|Parse Error" | head
rm -rf $OUT; mkdir -p $OUT
DISPLAY=:99 timeout 1200 godot --path $P --rendering-driver opengl3 res://tools/art2/ent_shots.tscn -- --out=$OUT --room=$ROOM "$@" 2>&1 | grep -E "SHOT|HIT|ERROR|SCRIPT|at: " | grep -v "ALSA\|audio\|status < 0\|init_output_device\|audio_server\|set_use_vsync" | head -40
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
