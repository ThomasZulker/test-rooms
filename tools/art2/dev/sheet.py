import sys, glob, os
from PIL import Image
out = sys.argv[1]
files = sorted(glob.glob(out + "/v_*.png"), key=lambda f: int(os.path.basename(f)[2:-4]))
for s0 in range(0, len(files), 4):
    fs = files[s0:s0 + 4]
    s = Image.new('RGB', (1280, 720))
    for i, f in enumerate(fs):
        s.paste(Image.open(f).convert('RGB').resize((640, 360), Image.LANCZOS), ((i % 2) * 640, (i // 2) * 360))
    s.save("%s/sheet_%d.png" % (out, s0 // 4))
