"""The Order's lettering (CLAUDE PROPOSAL): an invented script, never real words.
Each glyph is a few strokes on a 3 x 4 grid; rows of it are the Order's only
decoration ("white, blank, text only"). Deterministic: the same seed gives the
same line of text everywhere (decals, seals, banners).

    from glyphs import text_mask
    a = text_mask(n_chars=24, height_px=24, seed=7)     # float32 (h, w) coverage 0..1
    a = paragraph_mask(lines=5, chars=28, height_px=18, seed=3)
"""
import numpy as np
from PIL import Image, ImageDraw

_PTS = [(x, y) for y in range(4) for x in range(3)]          # 3 wide, 4 tall


def _alphabet(n=26, seed=1717):
    r = np.random.default_rng(seed)
    out = []
    while len(out) < n:
        strokes = []
        # a spine (most glyphs have a vertical), then 2-3 short strokes
        if r.random() < 0.7:
            x = int(r.integers(0, 3))
            strokes.append(((x, 0), (x, 3)))
        for _ in range(int(r.integers(2, 4))):
            a = _PTS[int(r.integers(len(_PTS)))]
            dx, dy = [(1, 0), (0, 1), (1, 1), (1, -1), (2, 0), (0, 2)][int(r.integers(6))]
            b = (min(max(a[0] + dx, 0), 2), min(max(a[1] + dy, 0), 3))
            if a != b:
                strokes.append((a, b))
        key = tuple(sorted(tuple(sorted(s)) for s in strokes))
        if len(strokes) >= 2 and key not in [k for k, _ in out]:
            out.append((key, strokes))
    return [s for _, s in out]


ALPHABET = _alphabet()


def text_mask(n_chars=20, height_px=24, seed=0, weight=0.14, gap=0.45, word=(2, 7), ss=4):
    """One line of text. weight = stroke width as a fraction of the height."""
    r = np.random.default_rng(seed)
    h = height_px * ss
    cw = h * 0.5                       # glyph cell width
    xs, x = [], 0.0
    left = int(r.integers(*word))
    for i in range(n_chars):
        xs.append((x, int(r.integers(len(ALPHABET)))))
        x += cw * (1.0 + gap)
        left -= 1
        if left == 0:
            x += cw * 0.9
            left = int(r.integers(*word))
    W = int(x - cw * gap + h * 0.2)
    im = Image.new("L", (W, h), 0)
    d = ImageDraw.Draw(im)
    lw = max(1, int(h * weight))
    m = h * 0.1
    for x0, gi in xs:
        for (ax, ay), (bx, by) in ALPHABET[gi]:
            p = [(x0 + m + ax / 2.0 * (cw - m), m + ay / 3.0 * (h - 2 * m)), (x0 + m + bx / 2.0 * (cw - m), m + by / 3.0 * (h - 2 * m))]
            d.line(p, fill=255, width=lw)
            for q in p:
                d.ellipse([q[0] - lw / 2, q[1] - lw / 2, q[0] + lw / 2, q[1] + lw / 2], fill=255)
    im = im.resize((max(1, W // ss), height_px), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255.0


def paragraph_mask(lines=5, chars=28, height_px=18, seed=0, leading=1.6, justify=True):
    rows = [text_mask(chars if i < lines - 1 else max(4, chars * 2 // 3), height_px, seed * 131 + i) for i in range(lines)]
    W = max(r.shape[1] for r in rows)
    step = int(height_px * leading)
    out = np.zeros((step * (lines - 1) + height_px, W), np.float32)
    for i, r in enumerate(rows):
        if justify and i < lines - 1 and r.shape[1] < W:
            r = np.asarray(Image.fromarray((r * 255).astype(np.uint8)).resize((W, height_px), Image.LANCZOS), np.float32) / 255.0
        out[i * step:i * step + height_px, :r.shape[1]] = r
    return out
