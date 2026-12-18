"""Sleepers' Nave (lv_nave): the room's own trim sheet and decal atlas. CLAUDE PROPOSAL.

    python3 tools/art2/tex_nave.py [--only sheet|decals] [--preview DIR]
writes assets/art2/crusader/cr_nave_{albedo,normal,mask}.png + cr_nave.json (k.sheet("nave"), bands
"nave:<band>") and cr_decal_nave.png + .json (decals "nave:<name>").

What only this room needs: the berth (the rail between two berths with its always-on status lens,
the padded interior whose light is painted into the emission mask, the regimental blanket, the
sleeper's head, linen), the armoured berth shutter of the alarm state, rime for the cold plant, the
aisle runner, the ward master's berth board; and as decals the frosted berth glass with its brass
bezel, berth number plates, the nave's stencils, ice, tape, small papers, the Order's lettering for
the red seal slab on the sanctuary bulkhead.

Sleepers are ALIVE: a wool blanket with the regiment's stripes drawn up to the shoulders, a head in
a quilted sleep cowl on a pillow, boots at the foot of the bunk, a steady trace on a small screen.
"""
import math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, rgb, smooth
from roomtex import save_sheet, save_decals
import tex_decals as TD
from tex_decals import N, cover, flat, over, grid, seg, edge_window
from tex_crusader import STEEL, STEEL_D, STEEL_L, BARE, IVORY, IVORY_D, OX, BRASS, BRASS_D, BRASS_L, NIGHT, RECESS, steel, brass, enamel

W = 1024
STATUS = "#5c9cff"        # berth status light (berth power: always on)
BAR = "#cfe4ff"           # berth interior light (main bus)
PAD = "#7a838f"           # quilted berth lining
WOOL = "#cfc6b0"          # regimental blanket, bone wool
SLATE = "#56657c"         # the other issue of blanket
LINEN = "#d9d5c8"
FROST = "#c5d9ea"


# ============================================================================ sheet bands
def band_berth_rail():
    """The member between two berth openings, 0.28 m: the bed-tray front of the berth above (status
    lens, vents, number-plate bed) over the head of the opening below. One tile = two berths: map it
    with us = 4 / 4.2 so that 4.2 m of rack is one tile."""
    c = Canvas(W, 72, seed=301, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    d = c.hband(0, 9)
    c.emboss(d, 3.0, 4, "round")
    steel(c, d, STEEL_L)
    d = c.hband(11, 50)
    c.emboss(d, 2.0, 3, "flat")
    enamel(c, d, IVORY)
    d = c.hband(52, 60)
    c.emboss(d, 4.0, 4, "round")
    brass(c, d)
    c.hline(10, 2, 1.2)
    c.hline(51, 2, 1.2)
    c.hline(61, 2, 1.4)
    c.paint(c.hband(62, 72), "#10141a", 0.25, coat=0)
    for i in range(W // 64):
        c.rivet(i * 64 + 32, 5, 2.4, 1.2)
    for i in range(2):
        x0 = i * 512
        cx = x0 + 256
        # joint between two berths: a steel strap, two bolts
        st = np.maximum(c.vband(x0 - 13, x0 + 13), c.hband(9, 62))
        c.emboss(st, 2.6, 3, "round")
        steel(c, st, STEEL)
        c.bolt(x0, 22, 4.0, 1.6)
        c.bolt(x0, 46, 4.0, 1.6)
        # status lens: a blue capsule in a brass bezel (emissive: berth power never goes down)
        lens = c.box(cx - 44, 22, cx + 44, 40, 9)
        ring = np.abs(lens - 3.0) - 3.0
        c.emboss(ring, 2.4, 2.5, "round")
        brass(c, ring, BRASS_D, 0.75)
        c.emboss(lens, 1.6, 9, "round")
        c.paint(lens, STATUS, 0.85, coat=0)
        c.glow(lens + 1.0, 1.0, 1.5)
        rib = np.abs(((c.dx(cx) + 5.5) % 11.0) - 5.5)
        c.H -= np.where(lens < -1, 0.5 * np.clip(1 - rib / 1.4, 0, 1), 0)
        # vents either side
        for sx in (-1, 1):
            for k in range(5):
                vx = cx + sx * (118 + k * 9)
                sl = c.box(vx - 2.2, 18, vx + 2.2, 44, 2)
                c.emboss(sl, -2.0, 1.6, "flat")
                c.paint(sl, RECESS, 0.12, coat=0)
            c.leak(c.box(cx + sx * 136 - 26, 44, cx + sx * 136 + 26, 47), 0.5)
        # bed of the number plate (the plate itself is a decal), two screws
        bed = c.box(cx - 222, 17, cx - 172 + 44, 45, 3)
        c.emboss(bed, -1.0, 2, "flat")
        c.paint(bed, IVORY_D, 0.4, coat=1, under="#59606a")
        # a pull-ring to slide the tray out
        hd = np.abs(c.box(cx + 190, 22, cx + 226, 40, 8)) - 2.6
        c.emboss(hd, 2.6, 2.2, "round")
        c.paint(hd, BARE, 0.75, coat=0)
    return c, dict(dirt=0.6, streaks=0.35, streak_len=12, wear=0.6, scratches=40)


def _heartbeat(c, x0, y0, w, h, col):
    """A small trace on a dark screen: flat line with one beat."""
    pts = [(0.0, 0.6), (0.3, 0.6), (0.38, 0.45), (0.44, 0.75), (0.5, 0.12), (0.56, 0.86), (0.62, 0.6), (1.0, 0.6)]
    for (ua, va), (ub, vb) in zip(pts[:-1], pts[1:]):
        d = c.seg(x0 + ua * w, y0 + va * h, x0 + ub * w, y0 + vb * h, 0.9)
        c.paint(d, col, 0.8, coat=0)
        c.glow(d - 0.4, 1.0, 1.0)


def band_berth_back():
    """Back wall of a berth, 1.9 x 1.0 m, two variants side by side (512 px each). Quilted lining; a
    light tube along the top whose glow on the padding is painted into the emission mask (the main
    bus); at the head end a small screen with a steady trace and a shelf with one personal thing; at
    the foot end a pair of boots."""
    c = Canvas(W, 256, seed=302, base="#39424e", gloss=0.2)
    c.P[:] = 0
    for v in range(2):
        x0 = v * 512
        # quilted pads: 8 x 2
        for i in range(8):
            for j in range(2):
                px0, py0 = x0 + 8 + i * 62, 38 + j * 106
                d = c.box(px0 + 2, py0 + 2, px0 + 60, py0 + 104, 9)
                c.emboss(d, 3.2, 13, "round")
                c.paint(d, PAD, 0.18, coat=0)
                c.rivet(px0 + 31, py0 + 53, 2.6, -1.6, "#4b545f", 0.3)       # tufting button (sunk)
        # light tube in its housing along the top
        hs = c.box(x0 + 6, 5, x0 + 506, 33, 4)
        c.emboss(hs, 2.4, 3, "round")
        c.paint(hs, STEEL_L, 0.45, coat=0)
        tube = c.box(x0 + 26, 11, x0 + 486, 26, 7)
        c.emboss(tube, 1.8, 7, "round")
        c.paint(tube, BAR, 0.9, coat=0)
        c.glow(tube + 1.0, 1.0, 1.5)
        for k in range(1, 6):
            cl = np.maximum(c.vband(x0 + 26 + k * 76.6 - 3, x0 + 26 + k * 76.6 + 3), c.hband(8, 29))
            c.emboss(cl, 2.0, 2, "round")
            c.paint(cl, STEEL, 0.5, coat=0)
            c.E *= 1.0 - c.cover(cl)
        # head end (left in variant 0, right in variant 1)
        hx = x0 + 70 if v == 0 else x0 + 442
        fx = x0 + 452 if v == 0 else x0 + 60
        scr = c.box(hx - 40, 56, hx + 40, 104, 5)
        ring = np.abs(scr - 3.0) - 3.0
        c.emboss(ring, 2.5, 2.5, "round")
        brass(c, ring, BRASS_D, 0.7)
        c.emboss(scr, -1.5, 2, "flat")
        c.paint(scr, "#081018", 0.85, coat=0)
        _heartbeat(c, hx - 34, 62, 68, 30, "#86e6c8")
        for k in range(3):
            dot = c.circle(hx - 26 + k * 10, 98, 2.2)
            c.paint(dot, ["#86e6c8", "#86e6c8", "#5c9cff"][k], 0.8, coat=0)
            c.glow(dot, 0.9, 1.0)
        # shelf with one thing on it
        sh = c.box(hx - 46, 158, hx + 46, 166, 2)
        c.emboss(sh, 4.0, 3, "round")
        c.paint(sh, BARE, 0.7, coat=0)
        if v == 0:           # a folded surcoat, oxblood, a brass clasp on it
            fo = c.box(hx - 36, 134, hx + 26, 158, 5)
            c.emboss(fo, 4.0, 6, "round")
            c.paint(fo, OX, 0.25, coat=0)
            c.hline(146, 1.6, 0.8)
            cl = c.circle(hx + 14, 146, 4)
            c.emboss(cl, 2.0, 2, "round")
            brass(c, cl)
        else:                # a book and a tin cup
            bk = c.box(hx - 34, 140, hx + 8, 158, 2)
            c.emboss(bk, 3.5, 3, "flat")
            c.paint(bk, NIGHT, 0.4, coat=0)
            c.paint(c.box(hx - 34, 152, hx + 8, 156, 1), IVORY, 0.3, coat=0)
            cup = c.box(hx + 18, 138, hx + 36, 158, 3)
            c.emboss(cup, 4.0, 6, "round")
            c.paint(cup, BARE, 0.8, coat=0)
        # boots at the foot end
        for k, bx in enumerate((fx - 22, fx + 6)):
            leg = c.box(bx, 176, bx + 20, 236, 6)
            foot = c.box(bx - (10 if v == 0 else -4), 226, bx + (24 if v == 0 else 30), 246, 7)
            bt = np.minimum(leg, foot)
            c.emboss(bt, 5.0, 7, "round")
            c.paint(bt, "#1b1917", 0.55, coat=0)
            c.paint(c.box(bx + 2, 176, bx + 18, 181, 2), "#3a3128", 0.4, coat=0)
        # a strap loop to hold on to
        lp = np.abs(c.box(x0 + 236, 60, x0 + 276, 118, 14)) - 3.5
        c.emboss(lp, 2.5, 3, "round")
        c.paint(lp, "#22262c", 0.4, coat=0)
        c.bolt(x0 + 256, 60, 4.5, 1.8)
    # the tube's light on the padding: strong under it, fading down the wall
    g = 0.74 * np.exp(-np.clip(c.Y - 26.0, 0, None) / 82.0) + 0.10
    g *= 0.82 + 0.18 * np.cos((c.X % 512.0 - 256.0) / 256.0 * math.pi / 2.0) ** 2
    c.E = np.maximum(c.E, np.where(c.Y > 30.0, g, 0.0).astype(np.float32))
    return c, dict(dirt=0.45, streaks=0.0, wear=0.0, scratches=6, shade=0.6, edge=0.25, grunge=0.1)


def band_berth_pad():
    """Lining of a berth's ceiling, floor and ends: padded channels. Emission is flat (vertex alpha
    fades it away from the light tube)."""
    c = Canvas(W, 64, seed=303, base="#39424e", gloss=0.2)
    for i in range(W // 64):
        d = c.box(i * 64 + 2, 3, i * 64 + 62, 61, 8)
        c.emboss(d, 3.0, 12, "round")
        c.paint(d, PAD, 0.18, coat=0)
    c.E[:] = 0.55
    return c, dict(dirt=0.4, streaks=0.0, wear=0.0, scratches=4, shade=0.6, edge=0.2)


def _folds(c, x0, x1, seed, amp=1.0):
    """Soft cloth relief between x0 and x1: long folds along the body, cross wrinkles at the waist and knees."""
    r = np.random.default_rng(seed)
    w = x1 - x0
    for k in range(9):
        y = r.uniform(8, c.h - 8)
        xa = x0 + r.uniform(0.02, 0.5) * w
        xb = xa + r.uniform(0.25, 0.6) * w
        d = c.seg(xa, y, min(xb, x1 - 6), y + r.normal(0, 9), 0.0)
        c.H += amp * r.uniform(1.2, 2.6) * np.exp(-(d / r.uniform(4.0, 8.0)) ** 2)
    for cxr in (0.36, 0.66):
        for k in range(4):
            xx = x0 + (cxr + r.normal(0, 0.03)) * w
            d = c.seg(xx, r.uniform(20, 50), xx + r.normal(0, 14), r.uniform(80, 120), 0.0)
            c.H += amp * r.uniform(0.8, 1.8) * np.exp(-(d / r.uniform(3.0, 5.0)) ** 2)


def band_shroud():
    """The regimental blanket over a sleeper, drawn up to the shoulders: U from the turned-back hem
    (left) to the feet, V across the body. Two issues: bone wool with oxblood stripes, slate with bone."""
    c = Canvas(W, 128, seed=304, base=WOOL, gloss=0.06)
    c.P[:] = 0
    for v, (col, stripe, hem) in enumerate(((WOOL, OX, "#e4dccb"), (SLATE, IVORY, "#6f7f97"))):
        x0 = v * 512
        body = c.vband(x0, x0 + 512)
        c.paint(body, col, 0.06, coat=0)
        _folds(c, x0, x0 + 512, 40 + v)
        # turned-back hem with a stitch line, then the stripes of the issue
        hm = c.vband(x0, x0 + 38)
        c.emboss(hm, 2.2, 5, "round")
        c.paint(hm, hem, 0.08, coat=0)
        c.vline(x0 + 40, 2.0, 1.0)
        for a, b in ((58, 74), (82, 88)):
            c.paint(c.vband(x0 + a, x0 + b), stripe, 0.08, coat=0, alpha=0.92)
        for a, b in ((452, 468), (476, 482)):
            c.paint(c.vband(x0 + a, x0 + b), stripe, 0.08, coat=0, alpha=0.92)
        # the edge of the blanket tucked under the mattress (bottom of the band)
        tk = np.maximum(c.hband(116, 128), body)
        c.emboss(tk, -1.6, 5, "cove")
    wv = c.noise(1.0, seed=7, lo=0.12)
    c.H += (wv - 0.5) * 1.1
    c.C *= (0.94 + 0.12 * c.noise(1.6, stretch=(1.0, 0.2), seed=8))[..., None]
    c.E[:] = 0.42
    return c, dict(dirt=0.2, streaks=0.0, wear=0.0, scratches=0, shade=0.75, edge=0.12, grunge=0.08, ao=0.7)


def band_head():
    """A sleeper's head, four variants of 256 px. U from the crown (px 5) over the brow (94), the
    nose (tip 151), the mouth (172) and the chin (193) to the collar (250); V round the head: the far
    side (top), the line of the nose (y 21), the near cheek and ear, the pillow side (bottom). Quilted
    sleep cowl or cropped hair, closed eyes, a calm mouth: somebody asleep, seen in profile."""
    c = Canvas(W, 64, seed=305, base="#b9b1a0", gloss=0.1)
    c.P[:] = 0
    skins = ["#c99a7a", "#8a5a3c", "#e0b896", "#6a4530"]
    tops = ["#b5ad9c", "#2a2420", "#3a2a1c", "#b5ad9c"]          # cowl, cropped dark hair, brown hair, cowl
    # angle round the head for every row: -100 (far side) .. 0 (nose line) .. +100 (pillow side)
    yy = c.Y
    TH = np.where(yy < 9, -100 + (yy / 9.0) * 50, np.where(yy < 21, -50 + (yy - 9) / 12.0 * 50, np.where(yy < 40, (yy - 21) / 19.0 * 50, 50 + (yy - 40) / 24.0 * 50)))
    A = np.abs(TH)

    def row(th):                                # y of an angle on the near (+) or far (-) side
        if th >= 0:
            return 21 + th / 50.0 * 19 if th <= 50 else 40 + (th - 50) / 50.0 * 24
        return 21 + th / 50.0 * 12 if th >= -50 else 9 + (th + 50) / 50.0 * 9
    for v in range(4):
        x0 = v * 256
        sk = rgb(skins[v])
        dk = sk * 0.5
        hair = tops[v] in ("#2a2420", "#3a2a1c")
        X = c.X - x0
        cell = c.vband(x0, x0 + 256)
        c.paint(cell, sk, 0.22, coat=0)
        ca = c.cover(cell, 0.5)
        # soft modelling: the cheeks fall away from the nose line, shadow under the jaw and on the neck
        c.C *= (1.0 - 0.22 * ca * smooth((A - 35) / 65.0))[..., None]
        jaw = smooth((X - 150 - (100 - A) * 0.55) / 22.0) * smooth((A - 28) / 30.0)
        c.C *= (1.0 - 0.38 * ca * jaw)[..., None]
        neck = ca * smooth((X - 200) / 8.0)
        c.C *= (1.0 - 0.25 * neck)[..., None]
        # cowl or hair: over the crown, sweeping back past the ear on the sides
        edge = 76 + (48 if hair else 64) * smooth(A / 100.0) ** (1.2 if hair else 0.8)
        cap = (X - edge)
        capa = c.cover(cap, 1.5) * ca
        c.paint_a(capa, tops[v], 0.1 if not hair else 0.25)
        if hair:
            c.H += (c.noise(1.0, stretch=(2.0, 1.0), seed=20 + v, lo=0.15) - 0.5) * 2.2 * capa
            c.C *= (1.0 + 0.5 * (c.noise(1.0, stretch=(3.0, 1.0), seed=40 + v, lo=0.2) - 0.5) * capa)[..., None]
            # the ear, near and far side
            for th in (62, -62):
                ey = row(th)
                ear = np.hypot((X - 132) / 9.0, (yy - ey) / (6.0 if th > 0 else 3.5)) - 1.0
                c.paint_a(c.cover(ear * 5.0, 1.2) * ca, sk * 0.84, 0.2)       # a plain lobe: relief, no ring
                c.H += 1.4 * c.cover(ear * 5.0, 2.0) * ca
        else:
            c.emboss(np.abs(cap) - 2.6, 2.2, 2.4, "round")
            c.paint_a(c.cover(np.abs(cap) - 2.6, 1.0) * ca, "#9d9584", 0.1)
            for q in range(4):                         # quilting on the cowl
                d = np.abs(X - (edge - 14 - q * 17)) - 0.6
                m = c.cover(d, 1.0) * capa * (X < edge - 6)
                c.C *= (1.0 - 0.3 * m)[..., None]
                c.H -= 0.8 * m
        # brow, closed eyes, nose, mouth: the skin's own shadow colour, nothing drawn hard
        for th in (26, -26):
            ey = row(th)
            hh = 5.0 if th > 0 else 3.2
            br = c.seg(x0 + 112, ey - hh, x0 + 114, ey + hh, 1.3)
            c.paint_a(c.cover(br, 1.0) * ca, dk * 0.75, 0.15)
            eye = c.seg(x0 + 125, ey - hh * 0.9, x0 + 127, ey + hh * 0.9, 0.8)
            c.paint_a(c.cover(eye, 0.9) * ca, dk * 0.55, 0.15)
            c.H -= 0.8 * c.cover(c.circle(x0 + 124, ey, 6.0), 3.0)
        nose = c.seg(x0 + 124, 21, x0 + 152, 21, 3.2)
        c.emboss(nose, 2.6, 4, "round")
        c.paint_a(c.cover(c.seg(x0 + 155, 18.5, x0 + 155, 23.5, 1.1), 1.0) * ca, dk, 0.15)
        mouth = c.seg(x0 + 171, 15.5, x0 + 171, 27.5, 0.8)
        c.paint_a(c.cover(mouth, 0.9) * ca, dk * 0.7 + rgb("#3a0f0c") * 0.3, 0.15)
        c.H += 0.9 * c.cover(c.seg(x0 + 176, 16, x0 + 176, 27, 2.2), 2.0)
        # collar of the under-suit at the neck
        col = c.vband(x0 + 228, x0 + 256)
        c.emboss(col, 1.6, 4, "round")
        c.paint(col, "#3b4654", 0.15, coat=0)
    c.E[:] = 0.4
    return c, dict(dirt=0.1, streaks=0.0, wear=0.0, scratches=0, shade=0.6, edge=0.1, grunge=0.04, hue_jitter=0.0)


def band_linen():
    c = Canvas(W, 32, wrap_x=True, wrap_y=True, seed=306, base=LINEN, gloss=0.06)
    c.H += (c.noise(1.0, seed=3, lo=0.15) - 0.5) * 1.0
    c.H += (c.noise(2.2, seed=4) - 0.5) * 2.0
    c.E[:] = 0.42
    return c, dict(dirt=0.15, streaks=0.0, wear=0.0, scratches=0, shade=0.6, edge=0.1)


def band_shutter():
    """One course of the armoured berth shutter (alarm), 0.58 m: lapped top edge with bolts, pressed
    ribs, a heraldic warning block on every berth. One tile = two berths (us = 4 / 4.2)."""
    c = Canvas(W, 148, seed=307, base="#1b2026", gloss=0.32)
    c.P[:] = 1
    c.U[:] = rgb("#7d8690")
    lap = c.hband(0, 28)
    c.emboss(lap, 4.0, 6, "round")
    c.paint(lap, "#2c333c", 0.42, coat=1, under="#7d8690")
    for i in range(W // 128):
        c.bolt(i * 128 + 64, 16, 5.5, 2.0)
    body = c.hband(32, 140)
    c.paint(body, "#262b33", 0.36, coat=1, under="#7d8690")
    for y in (66, 106):
        rb = c.hband(y - 5, y + 5)
        c.emboss(rb, 2.6, 5, "round")
    c.L = np.maximum(c.L, 0.9 * c.cover(c.hband(27, 32)))
    c.paint(c.hband(141, 148), "#0c0e12", 0.2, coat=0)
    for i in range(2):
        x0 = i * 512
        c.vline(x0 + 0.5, 3, 1.8)
        c.vline(x0 + 4.5, 1.5, -0.8)
        blk = c.box(x0 + 196, 76, x0 + 316, 98, 2)
        t = (c.X + c.Y) % 28.0
        c.paint(blk, IVORY, 0.4, coat=1, under="#7d8690")
        c.paint(np.maximum(blk, np.abs(t - 14.0) - 7.0), OX, 0.4, coat=1, under="#7d8690")
        for bx in (x0 + 40, x0 + 472):
            c.rivet(bx, 86, 3.4, 1.8)
    return c, dict(dirt=0.9, streaks=0.6, streak_len=34, wear=0.85, scratches=90, dust=0.2)


def _rime(c, level):
    """Paint frost over whatever is on the canvas; level = coverage field 0..1 (before noise)."""
    n1, n2, n3 = c.noise(2.6, seed=31), c.noise(1.5, seed=32, lo=0.03), c.noise(1.0, seed=33, lo=0.12)
    f = smooth((level + (n1 - 0.5) * 0.7 + (n2 - 0.5) * 0.35 - 0.5) / 0.22 + 0.5)
    fr = rgb(FROST) * (0.86 + 0.2 * n3)[..., None]
    c.C = c.C * (1 - f[..., None]) + fr * f[..., None]
    c.G = c.G * (1 - f) + 0.5 * f
    c.P *= 1 - f
    c.H += f * (1.2 + 1.8 * n2 + 0.9 * n3)
    spark = smooth((n3 - 0.86) / 0.06) * f
    c.C += spark[..., None] * 0.22
    c.G = np.clip(c.G + spark * 0.4, 0, 1)
    return f


def band_rime():
    """Coolant tank wall with rime on it, 0.5 m: bare cold steel at the top, frost thickening downward."""
    c = Canvas(W, 128, seed=308, base="#27303b", gloss=0.45)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for i in range(4):
        c.vline(i * 256 + 128, 2.5, 1.4)
        for y in (20, 108):
            c.rivet(i * 256 + 116, y, 3.0, 1.5)
            c.rivet(i * 256 + 140, y, 3.0, 1.5)
    _rime(c, 0.12 + 0.95 * c.Y / 128.0)
    return c, dict(dirt=0.3, streaks=0.0, wear=0.4, scratches=10, shade=0.55, edge=0.3)


def band_rime_pipe():
    c = Canvas(W, 64, wrap_x=True, wrap_y=True, seed=309, base="#2b3440", gloss=0.45)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for x in range(0, W, 256):
        d = c.vband(x - 12, x + 12)
        c.emboss(d, 4.0, 3, "round")
        c.paint(d, STEEL, 0.4, coat=1)
        for k in range(4):
            c.bolt(x, k * 16 + 8, 3.0, 1.4)
    _rime(c, 0.78 + 0.0 * c.Y)
    return c, dict(dirt=0.2, streaks=0.0, wear=0.3, scratches=6, shade=0.2, ao=0.7, edge=0.3)


def band_runner():
    """Half of the aisle runner, 1.30 m (mirror it about the centre line): bone ceramic slabs worn
    dark and smooth where two thousand men have walked, a brass inlay line with a diamond at every
    joint, a border course, a riveted steel kerb. V: centre line (top) to kerb (bottom)."""
    c = Canvas(W, 333, seed=310, base="#9a968a", gloss=0.42)
    c.P[:] = 1
    c.U[:] = rgb("#6a6c6e")
    slab_c = rgb("#a39f92")
    for i in range(4):
        for j, (ya, yb) in enumerate(((0, 130), (130, 261))):
            xo = i * 256 + (128 if j else 0)
            d = c.box(xo + 2, ya + 2, xo + 254, yb - 2, 3)
            c.emboss(d, 1.6, 3, "round")
            tone = float(c.rng.uniform(0.93, 1.06))
            c.paint(d, np.clip(slab_c * tone, 0, 1), 0.45, coat=1, under="#6a6c6e")
    # worn path: darker, glossier toward the centre line
    path = np.exp(-(c.Y / 120.0) ** 2) * (0.6 + 0.4 * c.noise(2.4, stretch=(0.25, 1.0), seed=5))
    c.C *= (1.0 - 0.30 * path)[..., None]
    c.G = np.clip(c.G + 0.25 * path, 0, 1)
    # brass inlay line and diamonds
    ln = c.hband(262, 271)
    c.emboss(ln, 1.2, 2, "round")
    brass(c, ln, BRASS, 0.85)
    for i in range(4):
        dm = np.abs(c.dx(i * 256 + 128)) + np.abs(c.Y - 266.5) - 15.0
        c.emboss(dm, 1.4, 2, "flat")
        brass(c, dm, BRASS_L, 0.85)
    # border course
    for i in range(8):
        d = c.box(i * 128 + 2, 273, i * 128 + 126, 299, 2)
        c.emboss(d, 1.4, 2.5, "round")
        c.paint(d, "#8e8a7e", 0.42, coat=1, under="#6a6c6e")
    # kerb
    kb = c.hband(302, 333)
    c.emboss(kb, 3.0, 4, "round")
    steel(c, kb, STEEL)
    for i in range(W // 64):
        c.rivet(i * 64 + 32, 318, 3.2, 1.6)
    c.hline(301, 2.5, 1.6)
    for i in range(2):
        c.vline(i * 512 + 256, 2.5, 1.4)
    return c, dict(dirt=0.75, streaks=0.0, wear=0.55, scratches=140, dust=0.0, grunge=0.14)


def band_board():
    """Small things, 0.5 m tall: (0..1 m) the ward master's berth board: a field of small steady
    lamps, one for every berth of the watch; (1..2 m) his desk top: blotter, papers; (2..4 m) tufted
    oxblood leather for his chair."""
    c = Canvas(W, 128, seed=311, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    # --- berth board
    fr = c.box(3, 3, 253, 125, 4)
    c.emboss(fr, 2.5, 3, "round")
    brass(c, np.abs(fr + 4.0) - 4.0, BRASS, 0.8)
    pn = c.box(11, 11, 245, 117, 2)
    c.emboss(pn, -1.5, 2, "flat")
    c.paint(pn, "#0d1219", 0.5, coat=0)
    r = np.random.default_rng(77)
    for row in range(7):
        y = 22 + row * 13.5
        c.paint(c.box(16, y - 2, 24, y + 2, 1), IVORY, 0.4, coat=0)
        for col in range(19):
            x = 34 + col * 11
            if col in (6, 13):
                continue
            lamp = c.box(x - 3.2, y - 3.2, x + 3.2, y + 3.2, 1.2)
            u = r.random()
            if u < 0.06:
                c.paint(lamp, "#1a2230", 0.6, coat=0)
                continue
            c.paint(lamp, "#ffb040" if u < 0.09 else "#7db4ff", 0.8, coat=0)
            c.glow(lamp, 1.0, 1.0)
    # --- desk top
    ds = c.box(258, 3, 510, 125, 3)
    c.emboss(ds, 1.6, 3, "round")
    steel(c, ds, STEEL)
    bl = c.box(272, 14, 420, 114, 4)
    c.emboss(bl, 1.0, 2, "flat")
    c.paint(bl, "#1f3a3a", 0.25, coat=0)
    for bx, by in ((276, 18), (416, 18), (276, 110), (416, 110)):
        cn = c.circle(bx, by, 6)
        c.emboss(cn, 1.4, 2, "round")
        brass(c, cn)
    for (px0, py0, px1, py1) in ((300, 30, 372, 100), (352, 22, 410, 88)):
        pp = c.box(px0, py0, px1, py1, 1)
        c.emboss(pp, 0.7, 1.2, "flat")
        c.paint(pp, "#d8d0bb", 0.12, coat=0)
        for k in range(7):
            c.paint(c.box(px0 + 6, py0 + 8 + k * 8, px1 - 6 - r.uniform(0, 18), py0 + 9.6 + k * 8, 0.5), "#3b3d45", 0.1, alpha=0.8)
    pen = c.seg(436, 30, 490, 96, 2.2)
    c.emboss(pen, 2.4, 2.2, "round")
    brass(c, pen, BRASS_D)
    # --- tufted oxblood leather
    lt = c.box(514, 2, 1022, 126, 5)
    c.paint(lt, OX, 0.4, coat=0)
    for i in range(8):
        for j in range(2):
            d = c.box(516 + i * 63.2 + 1, 4 + j * 60 + 1, 516 + (i + 1) * 63.2 - 1, 4 + (j + 1) * 60 - 1, 9)
            c.emboss(d, 3.4, 14, "round")
    for i in range(9):
        for j in range(3):
            bt = c.circle(516 + i * 63.2, 4 + j * 60, 3.0)
            c.emboss(bt, 1.2, 2, "round")
            brass(c, bt, BRASS_D, 0.7)
    return c, dict(dirt=0.5, streaks=0.0, wear=0.4, scratches=30, shade=0.55)


BANDS = [("berth_rail", band_berth_rail), ("berth_back", band_berth_back), ("berth_pad", band_berth_pad),
         ("shroud", band_shroud), ("head", band_head), ("linen", band_linen), ("shutter", band_shutter),
         ("rime", band_rime), ("rime_pipe", band_rime_pipe), ("runner", band_runner), ("board", band_board)]


# ============================================================================ decals
def _rrect(X, Y, w, h, m, r):
    qx = np.abs(X - w / 2.0) - (w / 2.0 - m - r)
    qy = np.abs(Y - h / 2.0) - (h / 2.0 - m - r)
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def frost_glass(clear=0.5, streak=1.0):
    """The glass front of a berth: a brass bezel with round corners (opaque), frost creeping in from
    the edges (thickest in the lower corners), a clear middle with a breath of haze and a streak of
    reflection. clear = how much of the half height stays clear."""
    def fn(w, h, seed):
        Y, X = grid(h, w)
        m, r = 8.0, 30.0
        d = _rrect(X, Y, w, h, m, r)                       # < 0: glass
        n1, n2, n3 = N(h, w, 2.8, seed + 1), N(h, w, 1.6, seed + 2, lo=0.02), N(h, w, 1.0, seed + 3, lo=0.09)
        nf = N(h, w, 1.3, seed + 4, stretch=(0.25, 1.0), lo=0.04)      # feathery, grown sideways
        depth = -d
        low = smooth((Y / h - 0.35) / 0.6)
        reach = (h * 0.5) * (1.0 - clear) * (0.45 + 1.1 * n1) * (0.8 + 0.7 * low)
        f = smooth(1.0 - depth / np.maximum(reach, 4.0))
        f = f * (0.62 + 0.38 * smooth((nf - 0.35) / 0.4)) * (0.8 + 0.2 * n3)
        fern = smooth((n2 - 0.6) / 0.12) * smooth(1.0 - depth / np.maximum(reach * 1.5, 6.0)) * 0.55     # outlying crystals
        a = np.clip(np.maximum(f ** 1.2 * 0.94, fern), 0, 0.94)
        a = np.maximum(a, 0.05 + 0.05 * n1)                # haze on the clear part
        col = flat(rgb("#cfe0ee"), h, w) * (0.84 + 0.22 * n3)[..., None]
        col += (smooth((n3 - 0.8) / 0.1) * 0.18)[..., None]
        # reflection: two slanted bars of light on the glass
        t = (X - w * 0.60) + (Y - h / 2.0) * 0.85
        st = (np.exp(-(t / 20.0) ** 2) * 0.17 + np.exp(-((t + 58.0) / 6.0) ** 2) * 0.11) * streak * (0.7 + 0.3 * n1)
        col = col * (1 - 0.0) + 0.0
        a2 = np.maximum(a, st)
        col = np.where((st > a)[..., None], np.float32(0.95), col)
        inside = cover(d)
        # bezel: rubber gasket line, then brass; outside the round corners dark steel
        gx = ndi.sobel(d, axis=1) / 8.0
        gy = ndi.sobel(d, axis=0) / 8.0
        lit = np.clip(0.9 + 0.5 * (gx * 0.55 + gy * 0.8), 0.45, 1.5)      # light from the upper left on a raised ring
        bz = flat(rgb("#b28a3c"), h, w) * lit[..., None]
        bz = np.where((d < 1.6)[..., None], rgb("#07090c"), bz)
        bz = np.where((d > m - 1.5)[..., None], rgb("#161b22"), bz)
        c = col * inside[..., None] + bz * (1 - inside[..., None])
        al = a2 * inside + (1 - inside)
        return np.clip(c, 0, 1), np.clip(al, 0, 1)
    return fn


def number_plate(text):
    def fn(w, h, seed):
        Y, X = grid(h, w)
        d = _rrect(X, Y, w, h, 3.0, 4.0)
        body = cover(d)
        c = flat(rgb("#15254a"), h, w) * (0.9 + 0.2 * N(h, w, 2.0, seed))[..., None]
        ring = cover(np.abs(d + 2.2) - 1.3)
        c = c * (1 - ring[..., None]) + rgb("#b28a3c") * ring[..., None]
        t = TD.text_cover(text, w, h, h * 0.42)
        t = t * (0.86 + 0.14 * N(h, w, 1.2, seed + 1, lo=0.1))
        c = c * (1 - t[..., None]) + rgb("#d4cab2") * t[..., None]
        return np.clip(c, 0, 1), body
    return fn


def ice_sheet(w, h, seed):
    """A sheet of ice on the deck: thick and milky in the middle, thin and clear at the ragged edge, cracks."""
    Y, X = grid(h, w)
    body, val, rad = TD.blob(h, w, seed, rough=0.55, soft=0.10, level=0.36)
    n1, n2 = N(h, w, 2.4, seed + 5), N(h, w, 1.0, seed + 6, lo=0.08)
    thick = smooth((val - 0.36) / 0.45)
    a = body * (0.30 + 0.45 * thick) * (0.85 + 0.15 * n2)
    c = flat(rgb("#b7d2e6"), h, w) * (0.8 + 0.3 * n1)[..., None]
    r = np.random.default_rng(seed)
    crack = np.zeros((h, w), np.float32)
    for _ in range(9):
        x0, y0 = r.uniform(0.25, 0.75) * w, r.uniform(0.25, 0.75) * h
        ang = r.uniform(0, 2 * math.pi)
        for k in range(3):
            ln = r.uniform(0.12, 0.3) * w
            x1, y1 = x0 + math.cos(ang) * ln, y0 + math.sin(ang) * ln
            dd, t = seg(X, Y, x0, y0, x1, y1)
            crack = np.maximum(crack, np.clip(1.0 - dd / 1.1, 0, 1) * (0.5 + 0.5 * r.random()))
            x0, y0, ang = x1, y1, ang + r.normal(0, 0.6)
    crack *= body
    c = c * (1 - crack[..., None]) + np.float32(0.96) * crack[..., None]
    a = np.maximum(a, crack * 0.7)
    rim = body * (1 - smooth((val - 0.36) / 0.08)) * (0.5 + 0.5 * n2)      # frost granules at the edge
    c = c * (1 - rim[..., None]) + np.float32(0.9) * rim[..., None]
    a = np.maximum(a, rim * 0.6)
    return np.clip(c, 0, 1), a * edge_window(h, w, 6.0)


def rime_patch(w, h, seed):
    """Frost that has crept over a surface from a cold pipe or the foot of a tank."""
    Y, X = grid(h, w)
    body, val, rad = TD.blob(h, w, seed, rough=1.0, soft=0.3, level=0.3)
    n2, n3 = N(h, w, 1.5, seed + 2, lo=0.03), N(h, w, 1.0, seed + 3, lo=0.1)
    a = body * (0.25 + 0.6 * smooth((n2 - 0.35) / 0.4)) * (0.8 + 0.2 * n3)
    c = flat(rgb(FROST), h, w) * (0.86 + 0.2 * n3)[..., None]
    return np.clip(c, 0, 1), a * edge_window(h, w, 6.0)


def icicles(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    a = np.zeros((h, w), np.float32)
    x = 10.0
    while x < w - 10:
        ln = r.uniform(0.25, 0.95) * (h - 10)
        wd = r.uniform(2.5, 6.0)
        t = np.clip(Y / ln, 0, 1)
        half = wd * (1.0 - t) ** 0.8
        ic = cover(np.abs(X - x - np.sin(Y * 0.05 + x) * 0.8) - half) * (Y < ln)
        a = np.maximum(a, ic * r.uniform(0.6, 0.9))
        x += r.uniform(5, 16)
    crust = np.clip(1.0 - Y / 9.0, 0, 1) * (0.6 + 0.4 * N(h, w, 1.5, seed + 1))
    a = np.maximum(a, crust * 0.85)
    c = flat(rgb("#d6e6f2"), h, w) * (0.82 + 0.2 * N(h, w, 1.2, seed + 2, stretch=(1.0, 0.1)))[..., None]
    return np.clip(c, 0, 1), a * edge_window(h, w, 3.0)


def tape(loose=False):
    """The ward chaplain's tape across a locker door: waxed cloth, his stamp in oxblood, a line of script."""
    def fn(w, h, seed):
        Y, X = grid(h, w)
        r = np.random.default_rng(seed)
        n1, n3 = N(h, w, 2.4, seed + 1), N(h, w, 1.0, seed + 2, lo=0.1)
        if loose:
            cx = w / 2.0 + np.sin(Y / h * 3.2) * w * 0.18 + (Y / h) ** 2 * w * 0.1
            body = cover(np.abs(X - cx) - w * 0.2) * cover(np.maximum(6 - Y, Y - (h - 8.0)))
        else:
            body = cover(np.maximum(np.abs(Y - h / 2.0 + (n1 - 0.5) * 3.0) - (h / 2.0 - 7.0), np.abs(X - w / 2.0) - (w / 2.0 - 6.0)))
        c = flat(rgb("#cdbf9c"), h, w) * (0.86 + 0.2 * n1 + 0.08 * (n3 - 0.5))[..., None]
        fib = N(h, w, 1.0, seed + 3, stretch=(0.08, 1.0), lo=0.1) if not loose else N(h, w, 1.0, seed + 3, stretch=(1.0, 0.08), lo=0.1)
        c *= (0.93 + 0.14 * fib)[..., None]
        if not loose:
            st = np.abs(X - w * 0.5) + np.abs(Y - h / 2.0) * 1.3 - (h / 2.0 - 9.0)       # lozenge stamp
            s = cover(st) * (0.7 + 0.3 * smooth((n3 - 0.3) / 0.3))
            c = c * (1 - s[..., None] * 0.85) + rgb("#7a211c") * s[..., None] * 0.85
            s2 = cover(np.maximum(np.abs(Y - h / 2.0) - 0.9, np.abs(X - w * 0.5) - 6.0))          # a bar across it (no ring inside a ring)
            c = c * (1 - s2[..., None] * 0.7) + rgb("#d8cfb4") * s2[..., None] * 0.7
            for sx in (0.2, 0.8):                             # a scrawl either side
                for k in range(2):
                    y = h / 2.0 - 4 + k * 8
                    dd, t = seg(X, Y, w * sx - 26, y + r.normal(0, 1), w * sx + 26, y + r.normal(0, 1))
                    ink = np.clip(1.0 - dd / 1.1, 0, 1) * (0.5 + 0.5 * np.sin(t * 40 + k) ** 2)
                    c = c * (1 - ink[..., None] * 0.7) + rgb("#2a2520") * ink[..., None] * 0.7
        return np.clip(c, 0, 1), body * 0.96 * edge_window(h, w, 3.0)
    return fn


def card(kind):
    """Something a soldier stuck to the inside of his glass: a picture, a note."""
    def fn(w, h, seed):
        Y, X = grid(h, w)
        r = np.random.default_rng(seed)
        body = cover(np.maximum(np.abs(X - w / 2.0) - (w / 2.0 - 5.0), np.abs(Y - h / 2.0) - (h / 2.0 - 5.0)))
        n1 = N(h, w, 2.2, seed + 1)
        c = flat(rgb("#d9d0ba"), h, w) * (0.9 + 0.15 * n1)[..., None]
        if kind == "picture":
            pic = cover(np.maximum(np.abs(X - w / 2.0) - (w / 2.0 - 10.0), np.abs(Y - h * 0.45) - (h * 0.45 - 10.0)))
            tone = 0.35 + 0.4 * N(h, w, 2.6, seed + 2)
            fig = np.exp(-(((X - w * 0.4) / (w * 0.13)) ** 2 + ((Y - h * 0.42) / (h * 0.2)) ** 2)) + \
                np.exp(-(((X - w * 0.63) / (w * 0.11)) ** 2 + ((Y - h * 0.47) / (h * 0.17)) ** 2))
            tone = np.clip(tone - 0.3 * fig, 0.05, 1)
            c = c * (1 - pic[..., None]) + (rgb("#8a6a4a")[None, None, :] * tone[..., None] * 1.6) * pic[..., None]
        else:
            for k in range(6):
                y = 12 + k * (h - 22) / 6.0
                dd, t = seg(X, Y, 10, y, w - 10 - r.uniform(0, w * 0.3), y + r.normal(0, 0.6))
                ink = np.clip(1.0 - dd / 1.0, 0, 1) * (0.4 + 0.6 * np.sin(t * 30 + k * 2) ** 2)
                c = c * (1 - ink[..., None] * 0.75) + rgb("#27303d") * ink[..., None] * 0.75
        tp = cover(np.maximum(np.abs(X - w / 2.0) - 9.0, np.abs(Y - 6.0) - 5.0))           # a bit of tape at the top
        c = c * (1 - tp[..., None] * 0.6) + rgb("#cdbf9c") * tp[..., None] * 0.6
        return np.clip(c, 0, 1), np.maximum(body, tp) * 0.97 * edge_window(h, w, 2.5)
    return fn


def cup_ring(w, h, seed):
    Y, X = grid(h, w)
    n = N(h, w, 1.8, seed)
    d = np.hypot(X - w / 2.0, Y - h / 2.0)
    a = cover(np.abs(d - w * 0.33) - 1.6, 1.2) * (0.25 + 0.6 * n) + cover(d - w * 0.33) * 0.08
    return flat(rgb("#2a1a10"), h, w), a * edge_window(h, w, 3.0)


def seal_rows(w, h, seed):
    """Rows of the Order's small black lettering (for the red seal slab): ink only."""
    return TD.order_text(10, 13, 15, False)(w, h, seed)


def _stencil_entry(name, text, cap, suffix=""):
    w, h = TD.text_size(text, cap, 14)
    return (name, w, h, None, TD.stencil(text, cap, suffix))


def decal_entries():
    r = np.random.default_rng(2000)
    nums = sorted(int(v) for v in r.choice(np.arange(1, 2001), 32, replace=False))
    e = [
        ("frost_a", 480, 256, (1.9, 1.02), frost_glass(0.50)),
        ("frost_c", 480, 256, (1.9, 1.02), frost_glass(0.72, 0.8)),       # the berth you look into
        ("ice_sheet", 256, 256, (2.0, 2.0), ice_sheet),
        ("rime_patch", 192, 128, (1.5, 1.0), rime_patch),
        ("icicles", 256, 80, (1.0, 0.31), icicles),
        ("seal_rows", 208, 256, (0.72, 0.886), seal_rows),
        ("tape", 192, 40, (0.56, 0.117), tape(False)),
        ("tape_loose", 56, 120, (0.16, 0.34), tape(True)),
        ("card_picture", 44, 56, (0.11, 0.14), card("picture")),
        ("card_note", 44, 56, (0.11, 0.14), card("note")),
        ("cup_ring", 48, 48, (0.1, 0.1), cup_ring),
        _stencil_entry("st_nave", "SLEEPERS NAVE", 40),
        _stencil_entry("st_berths", "BERTHS 0001 - 2000", 30),
        _stencil_entry("st_ward", "WARD", 34),
        _stencil_entry("st_cold", "COLD PLANT", 34),
        _stencil_entry("st_gallery", "GALLERY", 34),
        _stencil_entry("st_hold", "HOLD", 34),
        _stencil_entry("st_sanctuary", "SANCTUARY", 34),
        _stencil_entry("st_way_out", "HANGAR", 34),
        _stencil_entry("st_sealed", "SLEEPER HOLD SEALED", 24),          # the shutter status board (alarm)
        _stencil_entry("st_armed", "SEPARATION ARMED", 24),
        _stencil_entry("st_steady", "2000 STEADY", 24),
    ]
    for i, n in enumerate(nums):
        e.append(("plate_%02d" % i, 80, 32, (0.3, 0.12), number_plate("%04d" % n)))
    return e


if __name__ == "__main__":
    a = sys.argv[1:]
    only = a[a.index("--only") + 1] if "--only" in a else ""
    prev = a[a.index("--preview") + 1] if "--preview" in a else None
    if only in ("", "sheet"):
        save_sheet("nave", BANDS)
    if only in ("", "decals"):
        save_decals("nave", decal_entries(), size=1024, preview=prev)
