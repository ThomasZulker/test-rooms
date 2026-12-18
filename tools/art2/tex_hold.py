"""RELIQUARY HOLD (lv_hold): the room's own trim sheet and decal atlas. CLAUDE PROPOSAL.

    python3 tools/art2/tex_hold.py [--only sheet|decals] [--preview DIR]
writes assets/art2/crusader/cr_hold_{albedo,normal,mask}.png + cr_hold.json  (k.sheet("hold"), bands "hold:<name>")
and    assets/art2/crusader/cr_decal_hold.png + .json                        (decals "hold:<name>")

The sheet is what makes this hold THIS hold: the Order's crate. Every crate of the
Order is the same crate: limewashed white over black iron, the words WEIGHT LOGGED
stencilled in black dead level on each side, and nothing else (one crate end by the
gantry also carries a vent plate and a weight tag in the Order's script: band "tag"). Against it: what is inside the one crate that
was broken open (bales of cut-up vestments: oxblood, night blue, gold thread, cut
straight across; no figures, no symbols) and the Crusaders' own deck gear.

Bands (1024 px = 4 m along U, 256 px per metre):
  crate      2.5625 m  a crate side. U is centred on the face: the stencil sits at u = 2 m (px 512).
  crate_top  1.28 m    half the lid, outer edge at v0, the middle batten at v1 (mirror it for the other half)
  bale_side  1.0 m     a bale seen edge-on: folded layers, cut ends, twine
  bale_top   1.0 m     cut pieces laid flat: weave, gold-thread borders that stop at the cuts
  lash       0.25 m    deck lashing rail: slotted channel, D-rings, an amber marker lamp every 2 m
  strap      0.125 m   lashing webbing
  felt, wool 0.125 m   plain: the lining of the fitted space; the packing round it
  tag        0.5 m     vent-slot plate and weight tag for the one tagged crate end (px rects in TAG)
"""
import math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, rgb, smooth
from roomtex import save_sheet, save_decals
import tex_decals as TD
from glyphs import text_mask

W = 1024
WASH = "#e4e3dc"       # the Order's limewash
IRON = "#17181c"       # black iron under it
INK = "#0c0c0f"
STEEL = "#2c3644"
STEEL_D = "#1c232d"
STEEL_L = "#3d4a5a"
BARE = "#8c96a2"
OX = "#74211b"
OX_D = "#4f1512"
NIGHT = "#16264c"
NIGHT_D = "#0e1832"
GOLD = "#c9a046"
GOLD_L = "#f0d488"
HAZ = "#cfa422"
TWINE = "#9a8760"


# ---------------------------------------------------------------- bands
def band_crate():
    H = 656
    c = Canvas(W, H, seed=301, base=WASH, gloss=0.2)
    c.P[:] = 1.0
    c.U[:] = rgb("#2a2c31")
    # limewash laid on in broad vertical passes: faint laps, never a flat white
    nv = c.noise(1.5, stretch=(1.0, 0.03), seed=3)
    nb = c.noise(3.0, seed=4)
    c.C *= (0.955 + 0.05 * nv + 0.02 * (nb - 0.5))[..., None]
    c.H += 0.35 * (nv - 0.5)
    for i in range(8):                      # where two passes overlap the coat is a hair thicker
        x = i * 128 + 37
        d = c.vband(x - 1.5, x + 1.5)
        c.H += 0.5 * c.cover(d, 2.0) * (0.4 + 0.6 * nb)
        c.C *= (1.0 + 0.022 * c.cover(d, 3.0))[..., None]
    # black iron edge angles, top and bottom: knife edges, flush fixings
    for y0, y1 in ((0, 17), (H - 17, H)):
        d = c.hband(y0, y1)
        c.emboss(d, 2.6, 2.0, "flat")
        c.paint(d, IRON, 0.55, coat=0)
        for i in range(W // 64):
            cx = i * 64 + 32
            f = c.circle(cx, (y0 + y1) / 2.0, 3.2)
            c.emboss(f, -0.8, 1.5, "flat")
            c.paint(f, "#2c2e34", 0.7, coat=0)
    c.hline(19.5, 2.5, 1.0)
    c.hline(H - 19.5, 2.5, 1.0)
    # the stencil: black, dead level, dead centre
    m = TD.text_cover("WEIGHT LOGGED", W, 120, 46.0)
    _, a = TD.spray(m, rgb(INK), 3011, chips=0.18, haze=0.16, density=0.985, scratches=3)
    full = np.zeros((H, W), np.float32)
    full[250:370] = a
    c.paint_a(full, INK, 0.3, coat=1.0)
    # handling: grey rub low down, a few dark knocks where forks and chains touched it
    rub = np.clip((c.Y - (H - 150.0)) / 130.0, 0, 1) ** 1.6 * (0.35 + 0.65 * c.noise(2.2, seed=6))
    c.paint_a(rub * 0.2, "#8d8a80", 0.15)
    r = c.rng
    for _ in range(9):
        x, y = r.uniform(0, W), r.uniform(H - 200, H - 40)
        s = c.seg(x, y, x + r.uniform(8, 46), y + r.uniform(-2, 2), r.uniform(0.5, 1.2))
        c.paint(s, "#55565a", 0.4, alpha=r.uniform(0.25, 0.6))
    return c, dict(dirt=0.3, streaks=0.16, streak_len=46, wear=0.3, scratches=10, grunge=0.035, hue_jitter=0.008, edge=0.22, shade=0.45)


def band_tag():
    """0.5 m: the two things one crate end carries besides the stencil (used with explicit UVs, see TAG):
    a plate of vent slots, and the weight tag (iron card frame, a card in the Order's script)."""
    H = 128
    c = Canvas(W, H, seed=307, base=WASH, gloss=0.2)
    c.P[:] = 1.0
    c.U[:] = rgb("#2a2c31")
    nb = c.noise(3.0, seed=4)
    c.C *= (0.96 + 0.04 * nb)[..., None]
    x0, y0, x1, y1 = TAG["vent"]
    plate = c.box(x0 + 1, y0 + 1, x1 - 1, y1 - 1, 2)
    c.emboss(plate, 1.1, 1.5, "flat")
    c.seam(plate, 1.5, 0.5)
    cx = (x0 + x1) / 2.0
    for i in range(16):
        x = cx - 150 + i * 20
        sl = c.box(x - 4.5, y0 + 13, x + 4.5, y1 - 13, 4.0)
        c.emboss(sl, -4.0, 2.5, "flat")
        c.paint(sl, "#060709", 0.08, coat=0)
        c.leak(c.box(x - 3, y1 - 14, x + 3, y1 - 11), 0.35)
    for sx in (-1, 1):
        for yy in (y0 + 9, y1 - 9):
            f = c.circle(cx + sx * 168, yy, 2.6)
            c.emboss(f, -0.7, 1.2, "flat")
            c.paint(f, "#3a3c42", 0.6, coat=0)
    tx0, ty0, tx1, ty1 = TAG["tag"]
    fr = c.box(tx0 + 1, ty0 + 1, tx1 - 1, ty1 - 1, 1.5)
    c.emboss(fr, 1.8, 1.5, "flat")
    c.paint(fr, IRON, 0.55, coat=0)
    card = c.box(tx0 + 7, ty0 + 7, tx1 - 7, ty1 - 7, 0.5)
    c.emboss(card, -0.9, 1.0, "flat")
    c.paint(card, "#d9d5c6", 0.3, coat=0)
    tm = np.zeros((H, W), np.float32)
    for li in range(4):
        t = text_mask(n_chars=9 if li < 3 else 5, height_px=7, seed=40 + li, weight=0.2)
        tw = min(t.shape[1], tx1 - tx0 - 20)
        yy = ty0 + 11 + li * 10
        tm[yy:yy + 7, tx0 + 10:tx0 + 10 + tw] = t[:, :tw]
    c.paint_a(tm * 0.92, INK, 0.3)
    return c, dict(dirt=0.25, streaks=0.0, wear=0.25, scratches=6, grunge=0.03, hue_jitter=0.008, edge=0.22, shade=0.45)


# px rects (x0, y0, x1, y1) inside the "tag" band
TAG = {"vent": (8, 24, 366, 104), "tag": (400, 34, 494, 94)}


def band_crate_top():
    H = 328
    c = Canvas(W, H, seed=302, base=WASH, gloss=0.2)
    c.P[:] = 1.0
    c.U[:] = rgb("#2a2c31")
    nv = c.noise(1.5, stretch=(0.03, 1.0), seed=3)
    nb = c.noise(3.0, seed=4)
    c.C *= (0.95 + 0.05 * nv + 0.03 * (nb - 0.5))[..., None]
    d = c.hband(0, 17)                      # outer edge angle
    c.emboss(d, 2.6, 2.0, "flat")
    c.paint(d, IRON, 0.55, coat=0)
    for i in range(W // 64):
        f = c.circle(i * 64 + 32, 8.5, 3.2)
        c.emboss(f, -0.8, 1.5, "flat")
        c.paint(f, "#2c2e34", 0.7, coat=0)
    c.hline(19.5, 2.5, 1.0)
    d = c.hband(H - 20, H + 4)              # the middle batten (half of it)
    c.emboss(d, 2.2, 2.5, "flat")
    c.paint(d, IRON, 0.5, coat=0)
    c.hline(H - 22.5, 2.5, 1.0)
    for i in range(4):                      # sheet seams every metre, flush lifting sockets every 2 m
        c.vline(i * 256 + 128, 2.0, 0.8)
    for i in range(2):
        cx = i * 512 + 256
        sock = c.box(cx - 26, 44, cx + 26, 84, 5)
        c.emboss(np.abs(sock) - 4.0, 1.4, 2.0, "flat")
        c.paint(np.abs(sock) - 4.0, IRON, 0.5, coat=0)
        c.emboss(sock + 4.0, -4.5, 3.0, "flat")
        c.paint(sock + 4.0, "#07080a", 0.1, coat=0)
        bar = c.box(cx - 22, 61, cx + 22, 67, 3)
        c.emboss(bar, 3.0, 2.5, "round")
        c.paint(bar, "#6a6e76", 0.7, coat=0)
    # dust that has settled on a lid nobody has touched, a few boot scuffs
    c.paint_a(0.16 * c.noise(2.6, seed=8), "#8f897b", 0.12)
    r = c.rng
    for _ in range(12):
        x, y = r.uniform(0, W), r.uniform(40, H - 40)
        a = r.uniform(0, math.pi)
        s = c.seg(x, y, x + math.cos(a) * r.uniform(10, 40), y + math.sin(a) * r.uniform(4, 16), r.uniform(0.8, 2.0))
        c.paint(s, "#6c6a64", 0.3, alpha=r.uniform(0.15, 0.4))
    return c, dict(dirt=0.4, streaks=0.0, wear=0.35, scratches=30, grunge=0.05, hue_jitter=0.008, edge=0.22, shade=0.45)


def band_bale_side():
    """A bale of folded vestments seen edge-on: every layer is a cut edge."""
    H = 256
    c = Canvas(W, H, seed=303, base=OX_D, gloss=0.1)
    r = c.rng
    X, Y = c.X, c.Y
    grain = c.noise(1.0, stretch=(0.03, 1.0), seed=5, lo=0.04)      # cut thread ends: fine vertical stipple
    fine = c.noise(1.0, seed=6, lo=0.1)
    y = -4.0
    k = 0
    cols = [OX, OX_D, NIGHT, OX, OX_D, "#3a100e", NIGHT, NIGHT_D, OX_D, "#5f1c17", NIGHT_D, "#241012"]
    run = None
    while y < H + 4:
        th = float(r.uniform(2.6, 7.5))     # a folded piece is one to three centimetres thick
        if run is None or r.random() < 0.45:
            run = rgb(cols[int(r.integers(len(cols)))])          # the same garment runs for a few folds
        col = run * float(r.uniform(0.62, 0.98))
        ph, cyc, amp = r.uniform(0, 6.28), int(r.integers(1, 4)), r.uniform(0.3, 1.1)
        wav = amp * np.sin(X * (2 * math.pi * cyc / W) + ph) + 0.5 * np.sin(X * (2 * math.pi * 9 / W) + ph * 2.0)
        d = np.maximum((y + wav) - Y, Y - (y + th + wav))
        c.emboss(d, 1.6, max(th * 0.45, 1.6), "round")
        c.paint(d, np.clip(col, 0, 1), 0.1)
        roll = r.random()
        if roll < 0.16:                     # a gold-thread border caught in the fold: a broken bright line
            yy = y + wav + th * r.uniform(0.25, 0.75)
            ln = np.abs(Y - yy) - r.uniform(0.7, 1.4)
            dash = smooth((np.sin(X * (2 * math.pi * 128 / W)) + 0.55) / 0.3) * (0.55 + 0.45 * fine)
            c.paint_a(c.cover(ln) * dash, GOLD if roll < 0.12 else GOLD_L, 0.85)
            c.H += 0.6 * c.cover(ln) * dash
        elif roll < 0.22:                   # undyed lining
            ln = np.abs(Y - (y + wav + th * 0.5)) - th * 0.16
            c.paint(ln, "#b9ad93", 0.1, alpha=0.8)
        y += th * 0.94
        k += 1
    c.C *= (0.86 + 0.26 * grain)[..., None]
    c.H += 0.5 * (grain - 0.5)
    # baling twine every metre, biting into the cloth
    for i in range(4):
        x = i * 256 + 96
        pinch = np.exp(-(c.dx(x) / 26.0) ** 2)
        c.H -= 3.0 * pinch
        tw = c.vband(x - 3.0, x + 3.0)
        c.emboss(tw, 4.0, 3.0, "round")
        c.paint(tw, TWINE, 0.2)
        twist = 0.75 + 0.25 * np.sin((Y + c.dx(x) * 1.6) * 1.3)
        c.C = np.where(c.cover(tw)[..., None] > 0.5, c.C * twist[..., None], c.C)
        tw2 = c.vband(x + 8.0, x + 13.0)
        c.emboss(tw2, 3.2, 2.5, "round")
        c.paint(tw2, "#8a7852", 0.2)
    return c, dict(dirt=0.55, streaks=0.0, wear=0.0, scratches=0, grunge=0.1, hue_jitter=0.02, edge=0.28, shade=0.7, ao=1.0, dirt_color="#120a08")


def band_bale_top():
    """Cut pieces laid flat on top of a bale: weave, gold-thread borders that stop dead at the cuts."""
    H = 256
    c = Canvas(W, H, seed=304, base=OX, gloss=0.1)
    X, Y = c.X, c.Y
    r = c.rng
    weave_h = c.noise(1.0, stretch=(1.0, 0.05), seed=5, lo=0.05)
    weave_v = c.noise(1.0, stretch=(0.05, 1.0), seed=6, lo=0.05)
    fine = c.noise(1.0, seed=7, lo=0.12)
    cuts = [(0.0, 0.10), (236.0, -0.16), (486.0, 0.06), (706.0, 0.22), (890.0, -0.08)]       # (x at mid height, slant)
    pieces = [(OX, "h", True), (NIGHT, "v", True), (OX_D, "h", False), (NIGHT_D, "h", True), ("#7c261e", "v", False)]
    dist = [c.dx(x0) - sl * (Y - H / 2.0) for x0, sl in cuts]
    for i, (col, way, gold) in enumerate(pieces):
        a = c.cover(-dist[i]) * c.cover(dist[(i + 1) % len(cuts)])
        if i == len(cuts) - 1:
            a = c.cover(-dist[i]) * c.cover(dist[0])
        wv = weave_h if way == "h" else weave_v
        tone = (0.84 + 0.2 * wv + 0.1 * (fine - 0.5))
        c.C = c.C * (1 - a[..., None]) + (rgb(col)[None, None, :] * tone[..., None]) * a[..., None]
        fold = np.sin((Y if way == "h" else X) * (2 * math.pi / 128.0) * (3 if way == "h" else 4) + i * 1.7)
        c.H += a * (1.6 * fold + 0.5 * (wv - 0.5))
        if gold:                            # a woven border: parallel lines, a row of small squares between them
            if way == "h":
                u, v = X, Y
                base = 34.0 + 22.0 * i
            else:
                u, v = Y, dist[i]           # runs along the cut it was sewn beside
                base = 30.0
            for off, wd, cg in ((0.0, 2.2, GOLD), (7.0, 1.0, GOLD_L), (25.0, 1.0, GOLD_L), (32.0, 2.2, GOLD)):
                ln = np.abs(v - (base + off)) - wd
                st = 0.72 + 0.28 * np.sin(u * 2.4)
                c.paint_a(c.cover(ln) * a * st, cg, 0.85)
                c.H += 0.9 * c.cover(ln) * a
            sq = np.maximum(np.abs(v - (base + 16.0)) - 3.6, np.abs((u % 16.0) - 8.0) - 3.6)
            c.paint_a(c.cover(sq) * a, GOLD, 0.85)
            c.H += 0.9 * c.cover(sq) * a
    for d in dist:                          # the cuts: a dark gap, a pale frayed lip
        c.groove(d, 3.0, 2.2)
        fray = c.cover(np.abs(d - 2.4) - 0.9) * (0.4 + 0.6 * fine)
        c.paint_a(fray * 0.5, "#b9a58c", 0.1)
        c.paint(np.abs(d) - 0.9, "#0a0606", 0.05)
    c.L[:] = 0.0
    return c, dict(dirt=0.45, streaks=0.0, wear=0.0, scratches=0, grunge=0.1, hue_jitter=0.02, edge=0.25, shade=0.7, dirt_color="#120a08")


def band_lash():
    """Deck lashing rail, 0.25 m: slotted channel between two lips, D-rings, an amber marker lamp every 2 m."""
    H = 64
    c = Canvas(W, H, seed=305, base="#0c0f14", gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for y0, y1 in ((0, 12), (52, 64)):
        d = c.hband(y0, y1)
        c.emboss(d, 3.2, 3.0, "round")
        c.paint(d, STEEL_L, 0.42, coat=1, under=BARE)
    web = c.hband(14, 50)
    c.paint(web, STEEL_D, 0.3, coat=1, under=BARE)
    for i in range(W // 64):
        x = i * 64 + 32
        if i % 8 == 4:                      # the marker lamp
            ring = c.circle(x, 32, 13.0)
            c.emboss(ring, 2.4, 3.0, "round")
            c.paint(ring, "#59606a", 0.6, coat=0)
            lens = c.circle(x, 32, 8.5)
            c.emboss(lens, 1.6, 5.0, "round")
            c.paint(lens, "#ffb45a", 0.9, coat=0)
            c.glow(lens + 1.0, 1.0, 1.5)
        elif i % 8 == 0:                    # a D-ring on its lug
            lug = c.box(x - 15, 20, x + 15, 44, 3)
            c.emboss(lug, 2.4, 2.5, "flat")
            c.paint(lug, STEEL, 0.4, coat=1, under=BARE)
            dr = np.abs(c.box(x - 9, 14, x + 9, 50, 9)) - 2.6
            c.emboss(dr, 3.0, 2.6, "round")
            c.paint(dr, BARE, 0.75, coat=0)
        else:                               # keyhole slot
            key = np.minimum(c.circle(x - 9, 32, 7.5), c.box(x - 9, 28.5, x + 17, 35.5, 3))
            c.emboss(key, -4.0, 2.5, "flat")
            c.paint(key, "#050608", 0.08, coat=0)
            c.paint(np.abs(key) - 1.3, BARE, 0.7, alpha=0.55)
    for i in range(4):
        c.vline(i * 256, 2.0, 1.2)
    return c, dict(dirt=0.85, streaks=0.0, wear=0.95, scratches=50, shade=0.5, dust=0.2)


def band_strap():
    """Lashing webbing, 0.125 m."""
    c = Canvas(W, 32, seed=306, base="#8d7c55", gloss=0.12)
    w1 = c.noise(1.0, stretch=(1.0, 0.08), seed=5, lo=0.06)
    c.C *= (0.82 + 0.3 * w1)[..., None]
    c.emboss(c.hband(1, 31), 1.6, 3.0, "round")
    for yy in (5.5, 26.5):
        st = c.cover(np.abs(c.Y - yy) - 0.8) * smooth((np.sin(c.X * 1.1) + 0.3) / 0.4)
        c.paint_a(st * 0.8, "#3d3424", 0.1)
    c.paint(np.abs(c.Y - 16.0) - 2.2, "#6f211b", 0.12, alpha=0.85)
    for i in range(4):                      # a stitched lap every metre
        d = c.vband(i * 256 + 60, i * 256 + 84)
        c.emboss(d, 1.0, 2.0, "flat")
        c.paint(np.abs(c.dx(i * 256 + 72)) - 9.0, "#7a6a47", 0.12, alpha=0.5)
    return c, dict(dirt=0.7, streaks=0.0, wear=0.0, scratches=0, shade=0.45, grunge=0.14)


def _cloth(seed, col, h=32, gloss=0.08, jitter=0.24):
    c = Canvas(W, h, wrap_x=True, wrap_y=True, seed=seed, base=col, gloss=gloss)
    f1 = c.noise(1.0, seed=5, lo=0.1)
    f2 = c.noise(2.2, seed=6)
    c.C *= (1.0 - jitter / 2 + jitter * f1 * (0.6 + 0.4 * f2))[..., None]
    c.H += 0.8 * (f1 - 0.5)
    return c, dict(dirt=0.2, streaks=0.0, wear=0.0, scratches=0, shade=0.4, grunge=0.1, hue_jitter=0.015)


BANDS = [("crate", band_crate), ("crate_top", band_crate_top), ("bale_side", band_bale_side), ("bale_top", band_bale_top),
         ("lash", band_lash), ("strap", band_strap),
         ("felt", lambda: _cloth(310, "#1c2748")), ("wool", lambda: _cloth(311, "#b3a68b", jitter=0.3)), ("tag", band_tag)]


# ---------------------------------------------------------------- decals
def stencil_col(text, cap_px, col, chips=0.5):
    def fn(w, h, seed):
        return TD.spray(TD.text_cover(text, w, h, cap_px), rgb(col) if isinstance(col, str) else col, seed, chips=chips)
    return fn


def handprint_burn(w, h, seed):
    """A hand laid flat on white paint, and the paint burned through to blued iron under it."""
    c0, a0 = TD.handprint(w, h, seed)
    Y, X = TD.grid(h, w)
    n1, n2 = TD.N(h, w, 2.0, seed + 3), TD.N(h, w, 1.0, seed + 4, lo=0.08)
    core = np.clip(a0 * 1.5, 0, 1)
    solid = smooth((ndi.gaussian_filter(core, 1.4) - 0.22) / 0.3)
    halo = smooth((ndi.gaussian_filter(core, 7.0) - 0.05) / 0.4)
    col = TD.flat(rgb("#0a0706"), h, w)
    blue = smooth((ndi.gaussian_filter(core, 2.5) - 0.55) / 0.3) * (0.4 + 0.6 * n1)
    col = col + (rgb("#2a3350") - col) * (blue * 0.7)[..., None]            # heat-blued metal in the heart of it
    brown = rgb("#5a3418")
    a = np.maximum(solid * 0.96, halo * 0.62 * (0.5 + 0.5 * n2))
    edge = np.clip(halo - solid, 0, 1)
    col = col * (1 - edge[..., None]) + brown * edge[..., None]            # scorched paint round it
    blister = smooth((n2 - 0.78) / 0.08) * halo * (1 - solid)
    a = np.maximum(a, blister * 0.7)
    return np.clip(col, 0, 1), np.clip(a, 0, 1) * TD.edge_window(h, w, 5.0)


def ash_gilt(spread=1.0, gilt=1.0):
    """Fine grey ash that has sifted out of something, with flakes of gilding in it."""
    def fn(w, h, seed):
        r = np.random.default_rng(seed)
        Y, X = TD.grid(h, w)
        body, val, rad = TD.blob(h, w, seed, rough=0.9, soft=0.5, level=0.2, ax=0.95 * spread, ay=0.95 * spread)
        n1, n2 = TD.N(h, w, 2.0, seed + 5), TD.N(h, w, 1.0, seed + 6, lo=0.1)
        a = body * (0.3 + 0.5 * n1) * (0.75 + 0.25 * n2)
        heap = smooth((val - 0.62) / 0.3)
        a = np.maximum(a, heap * 0.9)
        c = TD.flat(rgb("#77726b"), h, w) * (0.78 + 0.4 * n2)[..., None]
        c = c + (rgb("#b9b4aa") - c) * (heap * 0.6 * n1)[..., None]
        c = c + (rgb("#1d1a18") - c) * (smooth((n2 - 0.72) / 0.1) * 0.7)[..., None]       # cinders
        g = np.zeros((h, w), np.float32)
        for _ in range(int(46 * gilt * w * h / 40000.0)):
            ang, rr = r.uniform(0, 2 * math.pi), abs(r.normal(0, 0.42))
            cx, cy = w / 2 + math.cos(ang) * rr * w * 0.45, h / 2 + math.sin(ang) * rr * h * 0.45
            th = r.uniform(0, math.pi)
            u = (X - cx) * math.cos(th) + (Y - cy) * math.sin(th)
            v = -(X - cx) * math.sin(th) + (Y - cy) * math.cos(th)
            g = np.maximum(g, TD.cover(np.maximum(np.abs(u) - r.uniform(0.8, 3.2), np.abs(v) - r.uniform(0.5, 1.8)), 0.6) * r.uniform(0.7, 1.0))
        gc = rgb("#e2b84e") * (0.8 + 0.5 * n2)[..., None]
        c, a = TD.over(c, a, np.clip(gc, 0, 1), g)
        return np.clip(c, 0, 1), np.clip(a, 0, 1) * TD.edge_window(h, w, 6.0)
    return fn


def spatter_white(w, h, seed):
    """Whitewash that ran off a roller and hit the deck."""
    r = np.random.default_rng(seed)
    Y, X = TD.grid(h, w)
    a = np.zeros((h, w), np.float32)
    for i in range(70):
        ang, rr = r.uniform(0, 2 * math.pi), abs(r.normal(0, 0.36))
        cx, cy = w / 2 + math.cos(ang) * rr * w * 0.46, h / 2 + math.sin(ang) * rr * h * 0.46
        rad = r.uniform(1.2, 3.5) if i > 8 else r.uniform(6, 15)
        a = np.maximum(a, TD.cover(np.hypot(X - cx, (Y - cy) * r.uniform(0.8, 1.3)) - rad, 0.8) * r.uniform(0.75, 0.98))
        if i <= 8:                           # a big drop throws a few small ones outward
            for _ in range(4):
                a2, d2 = ang + r.normal(0, 0.5), rad + r.uniform(3, 14)
                a = np.maximum(a, TD.cover(np.hypot(X - cx - math.cos(a2) * d2, Y - cy - math.sin(a2) * d2) - r.uniform(0.8, 2.2), 0.7) * 0.9)
    n = TD.N(h, w, 2.0, seed + 2)
    c = TD.flat(TD.WASH, h, w) * (0.9 + 0.1 * n)[..., None]
    return c, a * TD.edge_window(h, w, 5.0)


def chalk(lines):
    """A handler's chalk note on steel: a few rows of quick strokes and a tick."""
    def fn(w, h, seed):
        r = np.random.default_rng(seed)
        Y, X = TD.grid(h, w)
        core = np.zeros((h, w), np.float32)
        y = 16.0
        for li in range(lines):
            x = 14.0 + r.uniform(0, 6)
            while x < w - 30:
                n = int(r.integers(2, 5))
                for _ in range(n):
                    x1, y1 = x + r.uniform(3, 9), y + r.uniform(-7, 7)
                    d, t = TD.seg(X, Y, x, y + r.uniform(-6, 6), x1, y1)
                    core = np.maximum(core, np.clip(1.0 - d / r.uniform(0.8, 1.3), 0, 1))
                    x = x1
                x += r.uniform(5, 12)
            y += 22.0
        d, t = TD.seg(X, Y, w - 40, h - 26, w - 32, h - 14)
        core = np.maximum(core, np.clip(1.0 - d / 1.4, 0, 1))
        d, t = TD.seg(X, Y, w - 32, h - 14, w - 14, h - 40)
        core = np.maximum(core, np.clip(1.0 - d / 1.4, 0, 1))
        nf = TD.N(h, w, 1.0, seed + 1, lo=0.12)
        a = core * (0.45 + 0.5 * nf)
        return TD.flat(rgb("#d9d6cc"), h, w), a * TD.edge_window(h, w, 4.0)
    return fn


def _sized(name, text, cap_m, col, chips=0.5):
    cap = cap_m * 256
    w, h = TD.text_size(text, cap, 14)
    return (name, w, h, None, stencil_col(text, cap, col, chips))


DECALS = [
    _sized("weight_logged", "WEIGHT LOGGED", 0.075, INK, 0.2),          # for the small crates and loose sheets
    _sized("sentry_standby", "SENTRY: STANDBY", 0.13, TD.HAZ),
    _sized("hold_02", "HOLD 02", 0.30, TD.BONE),
    _sized("swl", "SWL 30 T", 0.15, TD.HAZ),
    _sized("stores", "STORES", 0.20, TD.BONE),
    _sized("rations", "RATIONS", 0.20, TD.BONE),
    _sized("lamp_oil", "LAMP OIL", 0.20, TD.BONE),
    _sized("undercroft", "UNDERCROFT", 0.17, TD.BONE),
    _sized("mind_drop", "MIND THE DROP", 0.11, TD.HAZ),
    _sized("stow", "STOW 14", 0.12, TD.BONE),
    _sized("nave", "NAVE", 0.26, INK, 0.25),
    ("handprint_burn", 136, 160, (0.34, 0.40), handprint_burn),
    ("ash_gilt_1", 256, 200, (1.0, 0.78), ash_gilt()),
    ("ash_gilt_2", 176, 144, (0.55, 0.45), ash_gilt(0.9, 1.6)),
    ("gilt_flakes", 128, 128, (0.4, 0.4), ash_gilt(0.6, 2.4)),
    ("spatter_white", 216, 216, (1.1, 1.1), spatter_white),
    ("chalk_1", 176, 96, (0.5, 0.27), chalk(3)),
    ("chalk_2", 144, 72, (0.42, 0.21), chalk(2)),
]


if __name__ == "__main__":
    a = sys.argv[1:]
    only = a[a.index("--only") + 1] if "--only" in a else ""
    prev = a[a.index("--preview") + 1] if "--preview" in a else None
    if only in ("", "sheet"):
        save_sheet("hold", BANDS)
        if prev:
            os.makedirs(prev, exist_ok=True)
            im = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "art2", "crusader", "cr_hold_albedo.png"))
            im.save(os.path.join(prev, "hold_sheet.png"))
    if only in ("", "decals"):
        save_decals("hold", DECALS, size=1024, preview=prev)
