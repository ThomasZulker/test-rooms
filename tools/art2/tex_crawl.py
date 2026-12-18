"""Textures that only the UNDERCROFT (lv_crawl) needs. CLAUDE PROPOSAL.

    python3 tools/art2/tex_crawl.py [--preview DIR]
writes assets/art2/crusader/cr_crawl_{albedo,normal,mask}.png + cr_crawl.json (trim sheet "crawl":
bands "crawl:casing", "crawl:fins" ...) and cr_decal_crawl.png + .json (decals "crawl:fr_31" ...).

Sheet: the ballast pump's bone-enamel casing and its bolted flanges, the oxblood motor's cooling
fins, the gauge board / starter / tag board / junction covers (one band, four panels), the pressed
lining of conduit 3, its drain grating, hazard edge, work cloth, old wood.
Atlas: frame-number stencils FR 31..FR 62 that count along the conduit, the room's stencils,
chalk marks of the watch crew, mineral scale, a worn path, a puddle, and the cable locker's small
things: the painted board (a doorway of light standing in dark water), candle soot, wax.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, rgb, smooth
from roomtex import save_sheet, save_decals
import tex_decals as TD
from tex_decals import N, grid, seg, cover, flat, over, edge_window, spray, text_cover, text_size, stencil, leak, blob

W = 1024
STEEL, STEEL_D, STEEL_L, BARE = "#2c3644", "#1c232d", "#3d4a5a", "#8c96a2"
IVORY, IVORY_D, OX = "#d4cab2", "#b5a98f", "#7a211c"
BRASS, BRASS_D, BRASS_L, VERD = "#b28a3c", "#6f5424", "#e6c877", "#3f8072"
RECESS, RUBBER, LAMP = "#0b0d12", "#141518", "#ffd9a0"
FONT_STENCIL = TD.FONT
FONT_PLATE = "/home/user/dl/fonts/rajdhani/Rajdhani-SemiBold.ttf"
FONT_HAND = "/usr/share/fonts/truetype/freefont/FreeSansOblique.ttf"


def steel(c, d, col=STEEL, gloss=0.38):
    c.paint(d, col, gloss, coat=1.0, under=BARE)


def brass(c, d, col=BRASS, gloss=0.8):
    c.paint(d, col, gloss, coat=0.0)


def enamel(c, d, col=IVORY, gloss=0.5):
    c.paint(d, col, gloss, coat=1.0, under="#59606a")


# ================================================================ trim bands
def band_casing():
    """Pump casing shell, 1 m: bone-enamel cast plates. A bolted vertical joint every 4 m (the two
    halves of the casing, when the band wraps twice round the drum), bolted rims top and bottom,
    an oxblood belt, a hand-hole cover and a maker's plate. Rust from every bolt, scale low down."""
    c = Canvas(W, 256, seed=301, base=IVORY_D, gloss=0.5)
    c.P[:] = 1.0
    c.U[:] = rgb("#59606a")
    body = c.hband(20, 236)
    c.emboss(body, 1.2, 6, "round")
    enamel(c, body, IVORY, 0.52)
    # oxblood belt
    belt = c.hband(186, 214)
    c.paint(belt, OX, 0.45, coat=1, under="#59606a")
    c.hline(184, 2, 0.8)
    c.hline(216, 2, 0.8)
    # rims
    for y0, y1 in ((0, 20), (236, 256)):
        d = c.hband(y0 + 1, y1 - 1)
        c.emboss(d, 3.5, 4, "round")
        enamel(c, d, IVORY_D, 0.5)
        for i in range(W // 32):
            c.bolt(i * 32 + 16, (y0 + y1) / 2, 4.6, 1.8)
    c.L = np.maximum(c.L, 0.8 * c.cover(c.hband(20, 23)))
    # the joint of the two halves: twin flanges, a gasket line, bolts both sides
    for side in (-1, 1):
        d = c.vband(side * 13 - 10, side * 13 + 10)
        d = np.maximum(d, body + 1)
        c.emboss(d, 4.5, 4, "round")
        enamel(c, d, IVORY_D, 0.5)
        for k in range(6):
            c.bolt(side * 13, 40 + k * 35, 4.8, 1.9)
    c.vline(0, 3, 2.2)
    c.paint(c.vband(-1.5, 1.5), "#16181c", 0.2, coat=0)
    c.leak(c.vband(-24, 24), 0.5)
    # plate seams (welds) at 1 m
    for x in (256, 512, 768):
        d = c.vband(x - 3, x + 3)
        d = np.maximum(d, body + 2)
        c.emboss(d, 1.4, 3, "round")
        c.leak(d, 0.35)
    # a cast stiffening hoop
    d = c.hband(100, 108)
    c.emboss(d, 2.2, 4, "round")
    # hand-hole cover
    hx, hy = 384, 142
    cv = c.circle(hx, hy, 44)
    c.emboss(cv, 4.0, 6, "round")
    enamel(c, cv, IVORY_D, 0.5)
    c.seam(np.abs(cv + 12) - 0.5, 2, 1.0)
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.39
        c.bolt(hx + math.cos(a) * 37, hy + math.sin(a) * 37, 4.0, 1.7)
    hd = c.box(hx - 16, hy - 4, hx + 16, hy + 4, 4)
    c.emboss(hd, 4.0, 4, "round")
    brass(c, hd, BRASS, 0.8)
    c.leak(c.box(hx - 40, hy + 40, hx + 40, hy + 46), 1.0)
    # maker's plate
    px, py = 896, 60
    pl = c.box(px - 46, py - 24, px + 46, py + 24, 3)
    c.emboss(pl, 2.0, 2.5, "flat")
    brass(c, pl, BRASS, 0.8)
    for k, (tx, sz) in enumerate((("BALLAST PUMP", 13), ("No 2   PALMER", 11), ("1400 T/H", 11))):
        t = c.text(tx, FONT_PLATE, sz, px, py - 13 + k * 13)
        c.paint_a(t * 0.9, "#2a2112", 0.4)
        c.H -= t * 0.8
    for sx in (-40, 40):
        for sy in (-18, 18):
            c.rivet(px + sx, py + sy, 2.2, 1.2)
    # a patch plate with rivets (an old repair)
    rp = c.box(596, 44, 690, 92, 4)
    c.emboss(rp, 2.0, 3, "round")
    enamel(c, rp, "#c9bea4", 0.5)
    for k in range(5):
        c.rivet(606 + k * 19, 52, 2.6, 1.4)
        c.rivet(606 + k * 19, 84, 2.6, 1.4)
    c.leak(c.box(600, 90, 686, 94), 0.9)
    # mineral scale creeping up from the bottom rim, a green bloom here and there
    n1, n2 = c.noise(2.4, seed=7), c.noise(1.4, seed=8, lo=0.03)
    up = np.clip((c.Y - 120) / 110.0, 0, 1) ** 1.6
    c.paint_a(smooth((n1 * 0.7 + n2 * 0.3 + up * 0.55 - 0.86) / 0.16) * 0.6, "#a9b3a4", 0.25)
    c.paint_a(smooth((c.noise(2.6, seed=9) - 0.7) / 0.15) * 0.35 * up, VERD, 0.3)
    return c, dict(dirt=0.75, streaks=0.75, streak_len=75, wear=0.8, scratches=60, dirt_color="#2a1a10")


def band_flange():
    """Bolted flange rim, 0.125 m: a hex bolt every 12.5 cm."""
    c = Canvas(W, 32, seed=302, base=IVORY_D, gloss=0.5)
    c.P[:] = 1
    c.U[:] = rgb("#59606a")
    d = c.hband(2, 30)
    c.emboss(d, 2.2, 3, "round")
    enamel(c, d, IVORY_D, 0.5)
    for i in range(W // 32):
        c.bolt(i * 32 + 16, 16, 6.2, 2.4)
        c.paint(c.circle(i * 32 + 16, 16, 6.0), BARE, 0.7, coat=0, alpha=0.75)
    return c, dict(dirt=0.9, streaks=0.3, streak_len=8, wear=0.9, dirt_color="#2a1a10")


def band_fins():
    """Motor frame, 0.5 m: cooling fins between two end rings, oxblood paint worn to iron on the fin edges."""
    c = Canvas(W, 128, seed=303, base="#541814", gloss=0.42)
    c.P[:] = 1
    c.U[:] = rgb("#6d7078")
    per = 16.0
    t = np.abs((c.X % per) - per / 2.0)
    fin = np.clip(1.0 - t / 3.2, 0, 1)
    mid = c.cover(c.hband(18, 110), 2.0)
    c.H += 5.0 * smooth(fin) * mid
    c.paint_a(smooth(fin * 1.4) * mid, OX, 0.5, coat=1, under=BARE)
    c.paint_a((1 - smooth(fin * 1.6)) * mid, "#3a100e", 0.25, coat=1, under="#4a2a22")
    for y0, y1 in ((0, 16), (112, 128)):
        d = c.hband(y0 + 1, y1 - 1)
        c.emboss(d, 4.5, 4, "round")
        c.paint(d, OX, 0.48, coat=1, under=BARE)
        for i in range(W // 64):
            c.bolt(i * 64 + 32, (y0 + y1) / 2, 4.2, 1.7)
    c.L = np.maximum(c.L, 0.6 * c.cover(c.hband(16, 19)))
    return c, dict(dirt=0.9, streaks=0.35, streak_len=40, wear=1.0, edge=0.5, scratches=40)


def _gauge(c, cx, cy, r, needle_deg, red_from=None):
    d = c.circle(cx, cy, r)
    c.emboss(d, 5.0, 4, "round")
    brass(c, np.abs(d + r * 0.14) - r * 0.14)
    face = c.circle(cx, cy, r * 0.74)
    c.emboss(face, -2.0, 2, "flat")
    c.paint(face, "#e9e2cf", 0.85, coat=0)
    for t in range(11):
        a = math.radians(225 - t * 27)
        r0, r1 = r * (0.52 if t % 5 == 0 else 0.58), r * 0.68
        c.paint(c.seg(cx + math.cos(a) * r0, cy - math.sin(a) * r0, cx + math.cos(a) * r1, cy - math.sin(a) * r1, 0.9 if t % 5 else 1.3),
                "#20242a" if (red_from is None or t < red_from) else OX, 0.5)
    a = math.radians(needle_deg)
    c.paint(c.seg(cx - math.cos(a) * r * 0.15, cy + math.sin(a) * r * 0.15, cx + math.cos(a) * r * 0.6, cy - math.sin(a) * r * 0.6, 1.3), OX, 0.5)
    c.rivet(cx, cy, r * 0.09, 2.0, BRASS, 0.8)
    c.leak(c.box(cx - r * 0.7, cy + r - 2, cx + r * 0.7, cy + r + 2), 0.6)


def _lamp(c, cx, cy, r, col, on=1.0):
    ring = c.circle(cx, cy, r + 2.5)
    c.emboss(ring, 2.2, 2.5, "round")
    brass(c, ring, BRASS_D, 0.7)
    led = c.circle(cx, cy, r)
    c.emboss(led, 2.0, r, "round")
    c.paint(led, col, 0.9, coat=0)
    if on > 0:
        c.glow(led, on)


def band_board():
    """0.75 m band, four panels: [0 .. 1.25 m] the pump's gauge board, [1.25 .. 2 m] the starter,
    [2 .. 3 m] the valve tag board, [3 .. 4 m] two junction-box covers."""
    c = Canvas(W, 192, seed=304, base=STEEL_D, gloss=0.32)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    r = c.rng
    # ---- A: gauge board
    c.plate(3, 3, 317, 189, h=2.4, r=6, bevel=3, color="#232b36", gloss=0.4, coat=1, under=BARE, kind="flat")
    rim = np.abs(c.box(8, 8, 312, 184, 5)) - 2.0
    c.emboss(rim, 1.4, 2, "round")
    brass(c, rim, BRASS_D, 0.7)
    _gauge(c, 64, 70, 44, 150, red_from=8)
    _gauge(c, 160, 62, 50, 78, red_from=9)
    _gauge(c, 256, 70, 44, 205)
    for k, tx in enumerate(("SUCTION", "DISCHARGE", "GLAND")):
        t = c.text(tx, FONT_PLATE, 12, 64 + k * 96, 126 if k != 1 else 124)
        c.paint_a(t * 0.85, IVORY, 0.45)
    cols = ["#ffb347", "#7ee0c0", "#ffb347", "#e04a3a", "#7ee0c0", "#ffb347"]
    for k in range(6):
        _lamp(c, 40 + k * 28, 158, 6.5, cols[k], 0.95 if k != 3 else 0.2)
    for k in range(2):
        sw = c.circle(232 + k * 44, 158, 13)
        c.emboss(sw, 3.5, 4, "round")
        c.paint(sw, "#15181d", 0.5, coat=0)
        a = math.radians(60 + k * 70)
        c.paint(c.seg(232 + k * 44, 158, 232 + k * 44 + math.cos(a) * 11, 158 - math.sin(a) * 11, 1.8), IVORY, 0.6)
    for bx in (16, 304):
        for by in (16, 176):
            c.bolt(bx, by, 3.6, 1.5)
    # ---- B: starter box
    x0 = 320
    c.plate(x0 + 4, 4, x0 + 188, 188, h=3.2, r=7, bevel=4, color=IVORY_D, gloss=0.5, coat=1, under="#59606a")
    c.seam(c.box(x0 + 14, 14, x0 + 178, 178, 5), 2, 1.1)
    _gauge(c, x0 + 60, 62, 32, 120, red_from=8)
    t = c.text("AMPS", FONT_PLATE, 11, x0 + 60, 104)
    c.paint_a(t * 0.85, "#20242a", 0.4)
    slot = c.box(x0 + 122, 30, x0 + 150, 120, 6)
    c.emboss(slot, -3.0, 3, "flat")
    c.paint(slot, RECESS, 0.15, coat=0)
    lever = c.box(x0 + 129, 40, x0 + 143, 86, 5)
    c.emboss(lever, 6.0, 5, "round")
    c.paint(lever, BARE, 0.7, coat=0)
    knob = c.circle(x0 + 136, 44, 11)
    c.emboss(knob, 7.0, 8, "round")
    c.paint(knob, OX, 0.5, coat=1, under=BARE)
    for k, (colr, on) in enumerate((("#58d68a", 0.9), ("#e04a3a", 0.15))):
        b = c.box(x0 + 34 + k * 50, 132, x0 + 70 + k * 50, 162, 6)
        c.emboss(np.abs(b - 2) - 2, 2.0, 2, "round")
        c.emboss(b, 2.5, 6, "round")
        c.paint(b, colr, 0.8, coat=0)
        if on > 0.5:
            c.glow(b + 2, on)
    t = c.text("RUN   STOP", FONT_PLATE, 11, x0 + 76, 172)
    c.paint_a(t * 0.85, "#20242a", 0.4)
    c.paint(c.box(x0 + 116, 136, x0 + 172, 150, 1), OX, 0.4, coat=1)
    for bx in (16, 176):
        for by in (16, 176):
            c.bolt(x0 + bx, by, 3.6, 1.5)
    # ---- C: valve tag board: hooks, brass tags with stamped numbers, one hook empty
    x0 = 512
    c.plate(x0 + 3, 3, x0 + 253, 189, h=2.0, r=5, bevel=3, color=STEEL, gloss=0.4, coat=1, under=BARE, kind="flat")
    t = c.text("VALVES  P4 - P9", FONT_STENCIL, 19, x0 + 128, 26)
    c.paint_a(t * 0.8, IVORY, 0.45)
    c.hline(42, 2, 1.0)
    for k in range(6):
        hx, hy = x0 + 36 + k * 37, 62
        c.rivet(hx, hy, 3.6, 2.4, BARE, 0.7)
        if k == 4:
            continue
        sw = r.uniform(-3, 3)
        st = c.seg(hx, hy + 3, hx + sw, hy + 22, 0.9)
        c.paint(st, "#5d5a50", 0.6)
        tg = c.box(hx + sw - 12, hy + 22, hx + sw + 12, hy + 64, 5)
        c.emboss(tg, 2.6, 2.5, "round")
        brass(c, tg, BRASS if k % 2 else BRASS_L, 0.8)
        c.paint(c.circle(hx + sw, hy + 28, 2.2), RECESS, 0.2)
        tt = c.text("P%d" % (k + 4), FONT_PLATE, 14, hx + sw, hy + 47)
        c.paint_a(tt * 0.9, "#2a2112", 0.4)
        c.H -= tt * 0.8
    sl = c.box(x0 + 22, 138, x0 + 234, 178, 3)
    c.emboss(sl, -1.2, 2, "flat")
    c.paint(sl, "#15181c", 0.15, coat=0)
    for bx in (14, 242):
        for by in (14, 178):
            c.bolt(x0 + bx, by, 3.6, 1.5)
    # ---- D: two junction-box covers
    for j in range(2):
        x0 = 768 + j * 128
        c.plate(x0 + 4, 4, x0 + 124, 150, h=4.0, r=6, bevel=4, color=IVORY_D if j == 0 else "#aba088", gloss=0.48, coat=1, under="#59606a")
        c.seam(c.box(x0 + 13, 13, x0 + 115, 141, 4), 2, 1.1)
        c.paint(c.box(x0 + 24, 26, x0 + 104, 42, 1), OX, 0.4, coat=1)
        tt = c.text("JB %d" % (7 + j), FONT_STENCIL, 22, x0 + 64, 78)
        c.paint_a(tt * 0.8, "#20242a", 0.4)
        for k in range(2):
            c.paint(c.box(x0 + 30, 100 + k * 9, x0 + 30 + r.uniform(40, 68), 103 + k * 9, 0.5), "#2a2f38", 0.4)
        for bx in (14, 114):
            for by in (14, 140):
                c.bolt(x0 + bx, by, 3.4, 1.5)
        for k in range(3):
            g = c.box(x0 + 26 + k * 32, 150, x0 + 42 + k * 32, 192, 5)
            c.emboss(g, 4.0, 6, "round")
            c.paint(g, RUBBER, 0.3, coat=0)
            nut = c.box(x0 + 23 + k * 32, 150, x0 + 45 + k * 32, 160, 2)
            c.emboss(nut, 4.5, 3, "round")
            brass(c, nut, BRASS_D, 0.7)
        c.leak(c.box(x0 + 8, 148, x0 + 120, 152), 0.8)
    return c, dict(dirt=0.7, streaks=0.5, streak_len=40, wear=0.75, scratches=70)


def band_lining():
    """Conduit lining, 0.5 m: pressed panels, 0.5 m each, with swage ribs; grime sits low (toward v1)."""
    c = Canvas(W, 128, seed=305, base="#161b23", gloss=0.28)
    c.P[:] = 1
    c.U[:] = rgb("#7d8690")
    for i in range(8):
        x0 = i * 128
        tone = float(c.rng.uniform(0.9, 1.1))
        col = np.clip(rgb("#232a35") * tone, 0, 1)
        c.plate(x0 + 2, 2, x0 + 126, 126, h=1.6, r=3, bevel=2.5, color=col, gloss=0.36, coat=1, under="#7d8690", kind="flat")
        for yy in (34, 64, 94):
            sw = c.box(x0 + 16, yy - 5, x0 + 112, yy + 5, 5)
            c.emboss(sw, 2.4, 5, "round")
        for bx in (9, 119):
            for by in (9, 119):
                c.rivet(x0 + bx, by, 2.6, 1.4)
        c.leak(c.box(x0 + 4, 0, x0 + 124, 3), 0.5)
    g = np.clip((c.Y - 70) / 58.0, 0, 1) ** 1.5
    c.paint_a(g * 0.55 * (0.5 + 0.5 * c.noise(2.0, seed=4)), "#0b0c0e", 0.15)
    return c, dict(dirt=0.9, streaks=0.6, streak_len=50, wear=0.7, dust=0.2)


def band_drain():
    """Drain channel grating, 0.25 m: bars across a wet dark channel between two bright worn rails."""
    c = Canvas(W, 64, seed=306, base="#06080b", gloss=0.85)
    for y0, y1 in ((0, 10), (54, 64)):
        d = c.hband(y0, y1)
        c.emboss(d, 3.5, 3, "round")
        c.paint(d, STEEL_L, 0.5, coat=1, under=BARE)
        c.P = np.maximum(c.P, c.cover(d))
    c.U[:] = rgb(BARE)
    per = 32.0
    bar = np.abs(((c.X + 4.0) % per) - per / 2.0) - 5.0
    bar = np.maximum(bar, np.maximum(8 - c.Y, c.Y - 56))
    c.emboss(bar, 3.0, 2.5, "round")
    c.paint(bar, STEEL, 0.45, coat=1, under=BARE)
    c.P = np.maximum(c.P, c.cover(bar))
    # a glint of water under the bars
    n = c.noise(1.8, stretch=(0.25, 1.0), seed=3)
    wet = smooth((n - 0.62) / 0.12) * (1 - c.cover(bar)) * c.cover(c.hband(12, 52))
    c.paint_a(wet * 0.5, "#2a4750", 0.95)
    return c, dict(dirt=0.6, streaks=0.0, wear=1.0, shade=0.25, edge=0.5)


def band_cloth():
    """Work cloth, 0.25 m: heavy navy twill, a stitched seam, worn pale on the folds."""
    c = Canvas(W, 64, wrap_x=True, wrap_y=True, seed=307, base="#34425c", gloss=0.08)
    tw = np.sin((c.X + c.Y) * (2 * math.pi / 4.0)) * 0.5 + 0.5
    c.H += 0.5 * tw
    n = c.noise(2.6, seed=2)
    c.paint_a(smooth((n - 0.55) / 0.3) * 0.35, "#4a5a78", 0.08)
    c.paint_a(tw * 0.14, "#62708c", 0.08)
    for y in (20.0,):
        c.hline(y, 2, 1.0)
        dash = (np.abs(c.dy(y + 3.5)) < 0.9) & ((c.X % 7.0) < 4.5)
        c.paint_a(dash.astype(np.float32) * 0.7, "#8a8f96", 0.1)
    return c, dict(dirt=0.5, streaks=0.0, wear=0.0, shade=0.35, edge=0.25, grunge=0.25, scratches=0)


def band_wood():
    """Old board, 0.125 m: grey-brown grain."""
    c = Canvas(W, 32, wrap_x=True, wrap_y=True, seed=308, base="#5a4632", gloss=0.12)
    g = c.noise(1.6, stretch=(0.04, 1.0), seed=2)
    c.paint_a(smooth((g - 0.4) / 0.4) * 0.6, "#3a2a1c", 0.1)
    c.H += 1.2 * g
    return c, dict(dirt=0.6, streaks=0.0, wear=0.0, shade=0.3, edge=0.3, scratches=10)


def band_hazard_y():
    """Hazard edge, 0.125 m: yellow and black diagonals, scuffed."""
    c = Canvas(W, 32, seed=309, base="#c79d22", gloss=0.42)
    c.P[:] = 1
    c.U[:] = rgb("#59606a")
    t = ((c.X + c.Y) % 32.0)
    c.paint(np.abs(t - 16.0) - 8.0, "#121317", 0.4, coat=1)
    c.emboss(c.hband(1, 31), 1.2, 2, "round")
    return c, dict(dirt=0.6, streaks=0.0, wear=1.0, scratches=50)


def band_skirt():
    """Casing skirt, 0.5 m: the foot ring of the pump: holding-down bolts on bosses, drain plug, scale and rust."""
    c = Canvas(W, 128, seed=310, base=IVORY_D, gloss=0.45)
    c.P[:] = 1
    c.U[:] = rgb("#59606a")
    body = c.hband(0, 96)
    c.emboss(body, 1.2, 5, "round")
    enamel(c, body, IVORY, 0.5)
    foot = c.hband(96, 128)
    c.emboss(foot, 4.0, 5, "round")
    enamel(c, foot, IVORY_D, 0.45)
    for i in range(W // 128):
        x = i * 128 + 64
        boss = c.box(x - 20, 70, x + 20, 126, 6)
        c.emboss(boss, 4.5, 6, "round")
        enamel(c, boss, IVORY_D, 0.45)
        c.bolt(x, 108, 8.0, 3.0)
        c.paint(c.circle(x, 108, 7.5), BARE, 0.7, coat=0, alpha=0.7)
        c.leak(c.box(x - 16, 66, x + 16, 70), 0.9)
    for x in (256, 768):
        d = c.vband(x - 3, x + 3)
        c.emboss(np.maximum(d, body + 2), 1.4, 3, "round")
    pg = c.circle(448, 44, 15)
    c.emboss(pg, 5.0, 6, "round")
    brass(c, pg, BRASS_D, 0.7)
    c.leak(c.box(436, 56, 460, 62), 1.0)
    n1 = c.noise(2.2, seed=5)
    up = np.clip((c.Y - 10) / 110.0, 0, 1) ** 1.3
    c.paint_a(smooth((n1 + up * 0.7 - 0.95) / 0.2) * 0.65, "#a9b3a4", 0.22)
    c.paint_a(smooth((c.noise(2.0, seed=6) + up * 0.5 - 1.05) / 0.15) * 0.6, "#6b3a1a", 0.2)
    return c, dict(dirt=0.9, streaks=0.8, streak_len=60, wear=0.9, dirt_color="#2a1a10")


BANDS = [("casing", band_casing), ("flange", band_flange), ("fins", band_fins), ("board", band_board), ("lining", band_lining),
         ("drain", band_drain), ("cloth", band_cloth), ("wood", band_wood), ("hazard_y", band_hazard_y), ("skirt", band_skirt)]


# ================================================================ decals
BONE, HAZ = TD.BONE, TD.HAZ
CHALK = rgb("#d9dcd6")


def chalk_mask(lines, w, h, cap_px, seed, slant=0.0):
    """Hand lettering: an oblique face, warped so no two strokes are true, then rubbed thin like chalk."""
    ss = 3
    im = Image.new("L", (w * ss, h * ss), 0)
    dr = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT_HAND, int(cap_px * 1.38 * ss))
    r = np.random.default_rng(seed)
    n = len(lines)
    for i, s in enumerate(lines):
        y = h * ss * (i + 0.5) / n + r.normal(0, 1.5) * ss
        x = w * ss / 2.0 + r.normal(0, 2.0) * ss
        dr.text((x, y), s, font=f, fill=255, anchor="mm", stroke_width=max(1, int(ss * cap_px / 30)))
    m = np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255.0
    Y, X = grid(h, w)
    dx = (N(h, w, 3.0, seed + 1) - 0.5) * cap_px * 0.22 + (Y - h / 2) * slant
    dy = (N(h, w, 3.0, seed + 2) - 0.5) * cap_px * 0.22 + (X - w / 2) * (r.uniform(-0.05, 0.05))
    m = ndi.map_coordinates(m, [Y - 0.5 + dy, X - 0.5 + dx], order=1, mode="constant")
    return m


def chalk_rub(m, seed):
    h, w = m.shape
    nf = N(h, w, 0.8, seed + 3, lo=0.12)
    nm = N(h, w, 2.0, seed + 4)
    a = smooth((m - 0.35) / 0.4) * smooth((nf * 0.75 + nm * 0.5 - 0.32) / 0.3) * 0.92
    dustc = ndi.gaussian_filter(m, 2.2) * 0.16 * (0.5 + nf)
    a = np.maximum(a, dustc)
    c = flat(CHALK, h, w) * (0.9 + 0.15 * nm)[..., None]
    return np.clip(c, 0, 1), np.clip(a * edge_window(h, w, 4.0), 0, 1)


def chalk(lines, cap_px, slant=0.0):
    def fn(w, h, seed):
        return chalk_rub(chalk_mask(lines, w, h, cap_px, seed, slant), seed)
    return fn


def chalk_arrow(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    m = np.zeros((h, w), np.float32)
    pts = [((12, h * 0.55), (w - 16, h * 0.45)), ((w - 16, h * 0.45), (w - 44, h * 0.18)), ((w - 16, h * 0.45), (w - 40, h * 0.82))]
    for (a, b) in pts:
        d, t = seg(X, Y, a[0], a[1] + r.normal(0, 1), b[0], b[1] + r.normal(0, 1))
        m = np.maximum(m, np.clip(1.6 - d / 1.6, 0, 1))
    return chalk_rub(m, seed)


def chalk_ring(text):
    """A chalk ring round a weep, with a word beside it."""
    def fn(w, h, seed):
        Y, X = grid(h, w)
        cx, cy, rr = h * 0.5, h * 0.5, h * 0.36
        th = np.arctan2(Y - cy, X - cx)
        rad = np.hypot(X - cx, Y - cy) * (1.0 + 0.06 * np.sin(th * 2.0 + 1.0))
        m = np.clip(1.5 - np.abs(rad - rr) / 1.7, 0, 1) * (th > -2.9)
        tw = w - h
        tm = chalk_mask([text], tw, h, h * 0.2, seed + 20)
        m[:, h:] = np.maximum(m[:, h:], tm[:, : w - h])
        return chalk_rub(m, seed)
    return fn


def scale(w, h, seed):
    """Mineral scale left by a weep: pale grey-green crust, thick at the top, streaked down."""
    c, a = leak("pale", 3, 0.9)(w, h, seed)
    nf = N(h, w, 1.0, seed + 6, lo=0.08)
    nm = N(h, w, 2.2, seed + 7)
    c = flat(rgb("#b9c2b2"), h, w) * (0.75 + 0.4 * nm)[..., None]
    c = c + (rgb("#5f8f80") - c) * (smooth((nm - 0.6) / 0.2) * 0.5)[..., None]
    crust = smooth((a * 1.9 * (0.6 + 0.6 * nf) - 0.5) / 0.2)
    a = np.clip(a * 1.1 + crust * 0.3, 0, 0.92)
    return np.clip(c, 0, 1), a * edge_window(h, w, 3.0)


def path_wear(w, h, seed):
    """Where everybody walks: paint worn to bright metal along a line, boot-dark at the edges."""
    Y, X = grid(h, w)
    n1 = N(h, w, 2.2, seed + 1, stretch=(0.35, 1.0))
    n2 = N(h, w, 1.0, seed + 2, lo=0.08)
    n3 = N(h, w, 1.5, seed + 3, stretch=(0.05, 1.0))
    v = np.abs(Y / h - 0.5) * 2.0
    core = smooth((1.0 - v * 1.25 + (n1 - 0.5) * 0.7 - 0.25) / 0.45)
    bright = core * smooth((n2 * 0.6 + n3 * 0.6 - 0.42) / 0.3) * 0.5
    dark = smooth((1.0 - v + (n1 - 0.5) * 0.5 - 0.02) / 0.5) * 0.3 * (0.6 + 0.4 * n2)
    ends = np.clip(np.minimum(X, w - X) / (w * 0.16), 0, 1)
    c, a = over(flat(rgb("#0c0d10"), h, w), dark, flat(rgb("#9aa3ae"), h, w), bright)
    return c, a * ends * edge_window(h, w, 5.0)


def puddle(w, h, seed):
    """Standing water on a deck: a dark wet patch with a pale tide line."""
    body, val, rad = blob(h, w, seed, rough=0.7, soft=0.06, level=0.46, ax=0.94, ay=0.94)
    rim = smooth((val - 0.44) / 0.04) * (1.0 - smooth((val - 0.5) / 0.05))
    nm = N(h, w, 2.4, seed + 5)
    c = flat(rgb("#05070a"), h, w) * (0.8 + 0.5 * nm)[..., None]
    c = c + (rgb("#8f9a94") - c) * (rim * 0.55)[..., None]
    sheen = smooth((nm - 0.62) / 0.1) * body * 0.25
    c = c + (rgb("#5d8894") - c) * sheen[..., None]
    a = np.maximum(body * 0.62, rim * 0.5)
    return np.clip(c, 0, 1), np.clip(a, 0, 0.9) * edge_window(h, w, 5.0)


def soot_plume(w, h, seed):
    """Soot above a candle that is always put in the same place: a narrow black tongue up the wall."""
    Y, X = grid(h, w)
    nb, nf = N(h, w, 2.6, seed + 1), N(h, w, 1.0, seed + 2, lo=0.08)
    v = 1.0 - Y / h                                  # 0 at the bottom (the flame), 1 at the top
    wid = 0.16 + 0.5 * v ** 0.8
    u = (X / w - 0.5 + (nb - 0.5) * 0.12 * v) / wid
    core = np.clip(1.0 - u * u, 0, 1) * np.clip(1.0 - v, 0, 1) ** 0.7 * np.clip(v * 9.0, 0, 1)
    a = smooth(core * 1.25) * (0.75 + 0.25 * nf) * 0.85
    c = flat(rgb("#060505"), h, w) + (rgb("#2a1d14") - rgb("#060505")) * (1 - smooth(core * 2.0))[..., None]
    return np.clip(c, 0, 1), a * edge_window(h, w, 4.0)


def wax(w, h, seed):
    """Tallow run down and set: a few fat drips from the top edge, a pool."""
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    m = np.zeros((h, w), np.float32)
    for i in range(5):
        x = w * (0.2 + 0.6 * r.random())
        ln = h * r.uniform(0.3, 0.85)
        d, t = seg(X, Y, x, 5, x + r.normal(0, 2), ln)
        m = np.maximum(m, cover(d - r.uniform(2.0, 4.0) * (0.7 + 0.5 * t), 1.0))
    m = np.maximum(m, cover(np.hypot((X - w / 2) / (w * 0.42), (Y - 7) / 6.0) - 1.0, 0.1))
    sh = ndi.gaussian_filter(m, 1.5)
    lit = np.clip((m - np.roll(np.roll(sh, 1, 0), 1, 1)) * 2.0, -0.3, 0.3)
    c = flat(rgb("#cdbf98"), h, w) * (0.85 + lit)[..., None]
    return np.clip(c, 0, 1), np.clip(m, 0, 1) * 0.95 * edge_window(h, w, 3.0)


def kneel(w, h, seed):
    """Two worn patches side by side where somebody kneels, and the scuff of boot toes behind them."""
    Y, X = grid(h, w)
    n1, n2 = N(h, w, 2.0, seed + 1), N(h, w, 1.0, seed + 2, lo=0.08)
    a = np.zeros((h, w), np.float32)
    for cx in (0.32, 0.68):
        rad = np.hypot((X / w - cx) / 0.17, (Y / h - 0.42) / 0.3)
        a = np.maximum(a, smooth((1.0 - rad + (n1 - 0.5) * 0.6) / 0.5))
        rad2 = np.hypot((X / w - cx) / 0.09, (Y / h - 0.86) / 0.08)
        a = np.maximum(a, smooth((1.0 - rad2 + (n1 - 0.5) * 0.5) / 0.5) * 0.8)
    a *= (0.45 + 0.55 * smooth((n2 - 0.3) / 0.4)) * 0.55
    c = flat(rgb("#a7b0ba"), h, w) * (0.85 + 0.3 * n1)[..., None]
    return np.clip(c, 0, 1), a * edge_window(h, w, 5.0)


def painted_board(w, h, seed):
    """The picture in the cable locker (lore crawl_niche): a doorway of light standing in dark water.
    Thin paint on a small board, by somebody who is not a painter; a hole at the top for the nail."""
    Y, X = grid(h, w)
    u, v = X / w, Y / h
    nb, nm, nf = N(h, w, 3.0, seed + 1), N(h, w, 2.0, seed + 2), N(h, w, 1.0, seed + 3, lo=0.06)
    brush = N(h, w, 1.4, seed + 4, stretch=(0.08, 1.0))            # long horizontal strokes
    horizon = 0.60
    # night above the water: deep blue going down to a dim band at the horizon
    sky = rgb("#0b1430")[None, None, :] + (rgb("#243a63") - rgb("#0b1430"))[None, None, :] * (smooth((v - 0.15) / (horizon - 0.15)) ** 2.2)[..., None]
    water = rgb("#07111c")[None, None, :] + (rgb("#12323a") - rgb("#07111c"))[None, None, :] * (smooth((0.98 - v) / 0.4) * (0.4 + 0.6 * brush))[..., None]
    c = np.where((v < horizon)[..., None], sky, water).astype(np.float32)
    c *= (0.86 + 0.3 * (brush - 0.5) + 0.12 * (nm - 0.5))[..., None]
    # the doorway: a tall pointed opening standing on the water line
    hw, top, foot = 0.105, 0.17, horizon + 0.012
    spring = top + 0.17
    cc = (0.17 ** 2 - hw ** 2) / (2 * hw) * (h / w)       # arch geometry in u units, pointed head
    xx = (u - 0.5)
    R = hw + max(cc, 0.0)
    head = np.maximum(np.hypot(xx - max(cc, 0.0), (v - spring) * h / w) - R, np.hypot(xx + max(cc, 0.0), (v - spring) * h / w) - R)
    body = np.maximum(np.abs(xx) - hw, (v - foot) * h / w)
    door = np.where(v < spring, head, body) * w                        # px, negative inside; one plain opening, no bars
    glow_c = rgb("#fff2c2")
    inside = cover(door + 1.0, 1.4)
    warm = rgb("#f2b653")[None, None, :] + (glow_c - rgb("#f2b653"))[None, None, :] * (smooth(1.0 - np.abs(xx) / hw) * smooth((foot - v) / 0.3))[..., None]
    c = c * (1 - inside[..., None]) + warm * inside[..., None]
    # a frame the colour of old brass round it, and light spilling into the night and across the water
    frame = cover(np.abs(door - 3.0) - 2.2, 1.0)
    c = c * (1 - frame[..., None] * 0.9) + rgb("#9a7430")[None, None, :] * frame[..., None] * 0.9
    spill = np.exp(-np.clip(door, 0, None) / (w * 0.09)) * (1 - inside) * (v < horizon + 0.01)
    c = c + rgb("#c98a36")[None, None, :] * (spill * 0.36)[..., None]
    # reflection: a broken ladder of light down the water
    ry = (v - horizon) / (1.0 - horizon)
    rw = hw * (1.0 + 1.6 * ry) + 0.03 * (nb - 0.5)
    dash = smooth((np.sin(v * h * 0.55 + nb * 5.0) * 0.5 + 0.5 - 0.25 - 0.45 * ry) / 0.25)
    refl = smooth((rw - np.abs(xx + (nm - 0.5) * 0.05 * ry)) / 0.03) * dash * (v > horizon + 0.012) * np.clip(1.15 - ry, 0, 1)
    c = c * (1 - refl[..., None] * 0.85) + rgb("#f0c670")[None, None, :] * refl[..., None] * 0.85
    # ripples elsewhere on the water: thin paler strokes
    rip = smooth((N(h, w, 1.2, seed + 6, stretch=(0.05, 1.0)) - 0.7) / 0.1) * (v > horizon + 0.02) * (1 - refl)
    c = c + rgb("#3e6a70")[None, None, :] * (rip * 0.3)[..., None]
    # the board: worn edges show the wood, thin places show the ground, a nail hole
    wood = rgb("#5a4632")[None, None, :] * (0.8 + 0.4 * N(h, w, 1.6, seed + 7, stretch=(1.0, 0.05)))[..., None]
    edge = np.minimum(np.minimum(X, w - X), np.minimum(Y, h - Y))
    thin = smooth((6.0 + 8.0 * nb - edge) / 5.0)
    thin = np.maximum(thin, smooth((nf * 0.6 + nm * 0.6 - 0.93) / 0.06) * 0.8)
    c = c * (1 - thin[..., None]) + wood * thin[..., None]
    hole = cover(np.hypot(X - w / 2, Y - h * 0.045) - w * 0.018, 0.8)
    c = c * (1 - hole[..., None]) + rgb("#0a0806")[None, None, :] * hole[..., None]
    a = np.ones((h, w), np.float32)
    return np.clip(c, 0, 1), a


def nameplate(lines, sizes):
    def fn(w, h, seed):
        cv = Canvas(w, h, wrap_x=False, seed=seed, base=BRASS, gloss=0.8)
        d = cv.box(2, 2, w - 2, h - 2, 4)
        cv.emboss(d, 2.0, 2.5, "round")
        cv.seam(cv.box(7, 7, w - 7, h - 7, 2), 1.6, 0.8)
        n = len(lines)
        for i, (s, sz) in enumerate(zip(lines, sizes)):
            t = cv.text(s, FONT_PLATE, sz, w / 2, 12 + (h - 24) * (i + 0.5) / n)
            cv.paint_a(t * 0.9, "#241c0e", 0.4)
            cv.H -= t * 0.8
        for sx in (9, w - 9):
            for sy in (9, h - 9):
                cv.rivet(sx, sy, 2.4, 1.3)
        nn = cv.noise(2.4, seed=3)
        cv.paint_a(smooth((nn - 0.66) / 0.2) * 0.5, VERD, 0.3)
        alb, _, _ = cv.finish(dirt=0.7, streaks=0.0, wear=0.0, dirt_color="#1d2b22")
        a = cover(d, 0.8)
        return alb.astype(np.float32) / 255.0, a
    return fn


def placard(lines, sizes, ground="#c79d22", ink="#15161a"):
    def fn(w, h, seed):
        Y, X = grid(h, w)
        m = cover(np.maximum(np.abs(X - w / 2) - (w / 2 - 5), np.abs(Y - h / 2) - (h / 2 - 5)))
        c, a = spray(m, rgb(ground), seed, chips=0.9, haze=0.0, density=0.98)
        n = len(lines)
        t = np.zeros((h, w), np.float32)
        for i, (s, sz) in enumerate(zip(lines, sizes)):
            im = Image.new("L", (w, h), 0)
            ImageDraw.Draw(im).text((w / 2, 8 + (h - 16) * (i + 0.5) / n), s, font=ImageFont.truetype(FONT_STENCIL, sz), fill=255, anchor="mm")
            t = np.maximum(t, np.asarray(im, np.float32) / 255.0)
        bd = cover(np.abs(np.maximum(np.abs(X - w / 2) - (w / 2 - 10), np.abs(Y - h / 2) - (h / 2 - 10))) - 1.2)
        t = np.maximum(t, bd)
        c = c * (1 - t[..., None]) + rgb(ink)[None, None, :] * t[..., None]
        return c, a
    return fn


def _decal_list():
    out = []
    PPM = 256
    # frame numbers along the conduit (and a few for the rooms)
    for n in range(31, 59):
        cap = 0.078 * PPM
        w, h = text_size("FR %d" % n, cap, 6)
        out.append(("fr_%d" % n, w, h, None, stencil("FR %d" % n, cap, "")))
    for name, text, cap_m, sfx in (("conduit_3", "CONDUIT 3", 0.19, ""), ("conduit_3_s", "CONDUIT 3", 0.11, "y"), ("ballast_pump_2", "BALLAST PUMP 2", 0.13, ""),
                                   ("no_suits", "CRAWLWAY  NO SUITS", 0.085, "y"), ("mind_step", "MIND THE STEP", 0.085, "y"),
                                   ("cable_locker", "CABLE LOCKER 3C", 0.07, ""), ("sump", "SUMP 2", 0.12, "y"), ("berth_deck", "BERTH DECK", 0.12, ""),
                                   ("hold_2", "HOLD 2", 0.15, ""), ("valves", "VALVES P4-P9", 0.10, ""), ("pipe_chase", "PIPE CHASE", 0.07, ""),
                                   ("stair_3", "STAIR 3", 0.15, ""), ("sea_suction", "SEA SUCTION", 0.075, "r"),
                                   ("discharge", "DISCHARGE", 0.075, "")):
        cap = cap_m * PPM
        w, h = text_size(text, cap, 12)
        out.append((name, w, h, None, stencil(text, cap, sfx)))
    out += [
        ("chalk_step", 200, 104, (0.42, 0.22), chalk(["mind the", "step !"], 26, 0.02)),
        ("chalk_ok", 160, 104, (0.32, 0.21), chalk(["OK  14/3", "T.R."], 24, -0.02)),
        ("chalk_bolts", 224, 104, (0.46, 0.21), chalk(["rebolt after", "- Wm"], 24, 0.03)),
        ("chalk_sweats", 232, 64, (0.5, 0.14), chalk(["No 2 sweats again"], 18, 0.0)),
        ("chalk_head", 184, 64, (0.4, 0.14), chalk(["mind yr head"], 22, 0.02)),
        ("chalk_tally", 216, 96, (0.46, 0.2), chalk(["IIII IIII III", "watches"], 24, -0.03)),
        ("chalk_arrow", 152, 64, (0.36, 0.15), chalk_arrow),
        ("chalk_leak", 200, 96, (0.42, 0.2), chalk_ring("weeps")),
        ("scale_1", 88, 256, (0.4, 1.15), scale),
        ("scale_2", 120, 192, (0.6, 0.95), scale),
        ("path_wear", 256, 80, (2.4, 0.75), path_wear),
        ("puddle_1", 128, 104, (1.0, 0.8), puddle),
        ("puddle_2", 96, 96, (0.6, 0.6), puddle),
        ("soot_plume", 64, 144, (0.26, 0.6), soot_plume),
        ("wax", 64, 72, (0.11, 0.12), wax),
        ("kneel", 128, 104, (0.8, 0.63), kneel),
        ("board_lit_door", 208, 280, (0.3, 0.4), painted_board),
        ("plate_pump", 208, 104, (0.42, 0.21), nameplate(["BALLAST PUMP No 2", "T.S. PALMER   FR 44", "1400 T/H   6 BAR"], [20, 15, 15])),
        ("plate_motor", 144, 80, (0.26, 0.145), nameplate(["MOTOR  P2-M", "440 V   90 KW"], [16, 14])),
        ("placard_shaft", 176, 104, (0.36, 0.21), placard(["ROTATING", "SHAFT"], [30, 30])),
        ("placard_drain", 176, 80, (0.34, 0.155), placard(["DRAIN DAILY"], [26], ground="#d4cab2")),
    ]
    return out


def build(preview=None):
    save_sheet("crawl", BANDS)
    save_decals("crawl", _decal_list(), size=1024, preview=preview)
    if preview:
        os.makedirs(preview, exist_ok=True)
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "art2", "crusader")
        im = Image.open(os.path.join(root, "cr_crawl_albedo.png"))
        im.save(os.path.join(preview, "sheet_crawl.png"))


if __name__ == "__main__":
    a = sys.argv[1:]
    build(a[a.index("--preview") + 1] if "--preview" in a else None)
