#!/bin/bash
# usage: gallery.sh OUTDIR kind [kind...]   rest + tell pictures of enemy kinds from the game's gallery, one sheet per kind
OUT=$1; shift
P=/home/user/test-rooms; cd $P
godot --headless --path $P --import >/dev/null 2>&1; tools/art2/fix_imports.sh >/dev/null 2>&1
godot --headless --path $P --import 2>&1 | grep -iE "SCRIPT ERROR|Parse Error" | head
mkdir -p $OUT
for mode in rest tell; do
  DISPLAY=:99 timeout 300 godot --path $P --rendering-driver opengl3 res://tools/enemy_gallery.tscn -- $mode $OUT 2>&1 | grep -E "SCRIPT|ERROR: [^C]" | grep -v "status < 0" | head -5
done
python3 - $OUT "$@" <<'PY'
import sys
from PIL import Image
out=sys.argv[1]
for kind in sys.argv[2:]:
    s=Image.new('RGB',(1280,720))
    for i,f in enumerate(['rest_%s_a','rest_%s_b','tell_%s_a','tell_%s_b']):
        s.paste(Image.open('%s/%s.png'%(out,f%kind)).convert('RGB').resize((640,360)),((i%2)*640,(i//2)*360))
    s.save('%s/%s_sheet.png'%(out,kind))
PY
