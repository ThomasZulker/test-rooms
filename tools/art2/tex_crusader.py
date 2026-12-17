"""Crusader ship ("Long Vigil") texture set. Claude proposal: space-gothic steel
cathedral. Vigil steel (blue-black), bone enamel cladding, oxblood heraldry,
aged brass tracery, night-blue vaults with brass stars, warm lamp glass.

    python3 tools/art2/tex_crusader.py [--only trim|tiles] [--preview]
writes assets/art2/crusader/cr_trim_{albedo,normal,mask}.png + cr_trim.json and
the tiling materials cr_<name>_{albedo,normal,mask}.png.
Density: 256 px per metre. Trim sheet U = 4 m.
"""
import json, math, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, TrimSheet, rgb, save, smooth

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "art2", "crusader")
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- palette
STEEL = "#2c3644"      # vigil steel (painted)
STEEL_D = "#1c232d"
STEEL_L = "#3d4a5a"
BARE = "#8c96a2"       # bare worn metal
IVORY = "#d4cab2"      # bone enamel
IVORY_D = "#b5a98f"
OX = "#7a211c"         # oxblood heraldic red
BRASS = "#b28a3c"
BRASS_D = "#6f5424"
BRASS_L = "#e6c877"
VERD = "#3f8072"       # verdigris
NIGHT = "#15254a"      # night-blue enamel
RECESS = "#0b0d12"
RUBBER = "#141518"
LAMP = "#ffd9a0"
W = 1024


def steel(c, d, col=STEEL, gloss=0.38):
    c.paint(d, col, gloss, coat=1.0, under=BARE)


def brass(c, d, col=BRASS, gloss=0.8):
    c.paint(d, col, gloss, coat=0.0)


def enamel(c, d, col=IVORY, gloss=0.5):
    c.paint(d, col, gloss, coat=1.0, under="#59606a")


# ---------------------------------------------------------------- trim bands
def band_plinth():
    c = Canvas(W, 128, seed=101, base=STEEL_D, gloss=0.3)
    c.P[:] = 1.0
    c.U[:] = rgb(BARE)
    # top bead
    c.emboss(c.hband(2, 14), 3.0, 6, "round")
    brass(c, c.hband(3, 13), BRASS, 0.75)
    c.hline(17, 3, 1.6)
    # kick plates, 1 m each
    for i in range(4):
        x0 = i * 256
        d = c.plate(x0 + 3, 21, x0 + 253, 104, h=2.2, r=4, bevel=3, color=STEEL, gloss=0.4, coat=1, under=BARE)
        for bx in (16, 240):
            for by in (32, 93):
                c.bolt(x0 + bx, by, 4.2, 1.6)
        # scuffs: horizontal rub marks low on the plate
        for _ in range(10):
            x, y = c.rng.uniform(x0 + 20, x0 + 236), c.rng.uniform(60, 100)
            s = c.seg(x, y, x + c.rng.uniform(10, 60), y + c.rng.uniform(-2, 2), 0.8)
            c.paint(s, BARE, 0.6, alpha=c.rng.uniform(0.15, 0.5))
    # skirt
    c.emboss(c.hband(106, 128), -1.0, 4, "flat")
    c.paint(c.hband(108, 128), "#12161c", 0.2, coat=0)
    c.L = np.maximum(c.L, 0.6 * c.cover(c.hband(104, 107)))
    return c, dict(dirt=0.8, streaks=0.5, streak_len=30, wear=0.75, dust=0.3)


def band_cornice():
    c = Canvas(W, 128, seed=102, base=STEEL_D, gloss=0.3)
    c.P[:] = 1.0
    c.U[:] = rgb(BARE)
    # soffit shadow at top, then stepped mouldings going down
    c.emboss(c.hband(18, 128), 2.0, 5, "cove")
    c.emboss(c.hband(18, 40), 2.5, 8, "round")
    steel(c, c.hband(16, 42), STEEL_L)
    # dentils
    for i in range(W // 32):
        d = c.box(i * 32 + 6, 46, i * 32 + 26, 66, 1.5)
        c.emboss(d, 3.5, 2.5, "flat")
        steel(c, d, STEEL)
    c.paint(c.hband(44, 68) * 1.0, STEEL_D, 0.25, coat=0, alpha=0.0)
    # brass bead
    c.emboss(c.hband(72, 86), 4.0, 7, "round")
    brass(c, c.hband(73, 85))
    c.hline(70, 2.5, 1.5)
    c.hline(88, 2.5, 1.5)
    # lower fascia with a row of small rivets
    d = c.hband(92, 124)
    c.emboss(d, 1.5, 3, "flat")
    steel(c, d, STEEL)
    for i in range(W // 64):
        c.rivet(i * 64 + 32, 108, 3.2, 1.6)
    for i in range(4):
        c.vline(i * 256, 2.5, 1.5)
    return c, dict(dirt=0.6, streaks=0.35, streak_len=25, wear=0.6, dust=0.5)


def band_arcade():
    """Blind arcade: a frieze of pointed arch niches in enamel, brass mouldings."""
    c = Canvas(W, 256, seed=103, base=IVORY, gloss=0.5)
    c.P[:] = 1.0
    c.U[:] = rgb("#5b626c")
    # top rail (steel) and sill
    d = c.hband(0, 22)
    c.emboss(d, 2.5, 4, "round")
    steel(c, d, STEEL)
    for i in range(W // 64):
        c.rivet(i * 64 + 32, 11, 3.0, 1.5)
    d = c.hband(232, 256)
    c.emboss(d, 4.0, 5, "round")
    steel(c, d, STEEL_L)
    c.hline(24, 2.5, 1.4)
    c.hline(230, 2.5, 1.4)
    per = 128
    for i in range(W // per):
        cx = i * per + per / 2
        a = c.arch(cx, 226, 84, 96, 76)
        # brass moulding around the opening
        ring = np.abs(a - 4.0) - 4.0
        c.emboss(ring, 3.0, 3.5, "round")
        brass(c, ring)
        # recess
        c.emboss(a, -5.0, 3, "flat")
        c.paint(a, NIGHT, 0.45, coat=1, under="#2a3348")
        # inner mullion and a small trefoil in the head
        m = c.box(cx - 2.5, 122, cx + 2.5, 226, 1)
        m = np.maximum(m, a + 2)
        c.emboss(m, 3.0, 2.5, "round")
        brass(c, m, BRASS_D, 0.7)
        t = c.foil(cx, 98, 15, 3)
        tr = np.abs(t) - 2.2
        c.emboss(tr, 2.5, 2, "round")
        brass(c, tr)
        c.leak(c.box(cx - 40, 224, cx + 40, 228), 0.7)
        # colonnette between arches
        px = i * per
        col = c.vband(px - 5, px + 5)
        col = np.maximum(col, np.maximum(40 - c.Y, c.Y - 226))
        c.emboss(col, 3.5, 5, "round")
        steel(c, col, STEEL_L)
        cap = c.box(px - 9, 30, px + 9, 44, 2)
        c.emboss(cap, 4.0, 3, "round")
        brass(c, cap)
        base = c.box(px - 9, 214, px + 9, 228, 2)
        c.emboss(base, 4.0, 3, "round")
        brass(c, base, BRASS_D)
    return c, dict(dirt=0.55, streaks=0.4, streak_len=50, wear=0.55, dust=0.2)


def _moulding(c, col_fn, roll_col=None):
    """Symmetric rib moulding across a 64 px band: fillet, cove, roll, cove, fillet."""
    y = c.Y
    c.emboss(c.hband(3, 61), 2.0, 3, "flat")
    c.emboss(c.hband(10, 54), 1.5, 6, "cove")
    c.emboss(c.hband(20, 44), 5.0, 12, "round")
    col_fn(c, c.hband(0, 64))
    if roll_col:
        brass(c, c.hband(21, 43), roll_col)
    c.hline(8, 2, 1.2)
    c.hline(56, 2, 1.2)


def band_rib_steel():
    c = Canvas(W, 64, seed=104, base=STEEL, gloss=0.4)
    _moulding(c, lambda c, d: steel(c, d, STEEL))
    for i in range(4):
        x = i * 256 + 128
        d = c.vband(x - 12, x + 12)
        c.emboss(d, 2.0, 2.5, "flat")
        steel(c, d, STEEL_L)
        c.rivet(x, 14, 3, 1.5)
        c.rivet(x, 50, 3, 1.5)
        c.vline(x - 14, 2, 1.0)
        c.vline(x + 14, 2, 1.0)
    return c, dict(dirt=0.5, streaks=0.0, wear=0.8)


def band_rib_brass():
    c = Canvas(W, 64, seed=105, base=STEEL, gloss=0.4)
    _moulding(c, lambda c, d: steel(c, d, STEEL), BRASS)
    for i in range(8):
        x = i * 128 + 64
        d = c.box(x - 7, 16, x + 7, 48, 2)
        c.emboss(d, 2.5, 2.5, "round")
        brass(c, d, BRASS_L, 0.85)
    return c, dict(dirt=0.6, streaks=0.0, wear=0.7, dirt_color="#1d2b22")


def band_rivet_strip():
    c = Canvas(W, 64, seed=106, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    d = c.hband(8, 56)
    c.emboss(d, 2.5, 3, "flat")
    steel(c, d, STEEL)
    for i in range(W // 32):
        c.rivet(i * 32 + 16, 32, 4.0, 2.0)
    for i in range(4):
        c.vline(i * 256 + 0.5, 2.5, 1.6)
    return c, dict(dirt=0.6, streaks=0.3, streak_len=14, wear=0.75)


def band_hazard():
    """Heraldic stripe: oxblood and bone diagonals between steel edge rails."""
    c = Canvas(W, 64, seed=107, base=IVORY, gloss=0.45)
    c.P[:] = 1
    c.U[:] = rgb("#5b626c")
    t = ((c.X + c.Y) % 64.0)
    stripe = np.abs(t - 32.0) - 16.0
    c.paint(stripe, OX, 0.45, coat=1)
    for y0, y1 in ((0, 9), (55, 64)):
        d = c.hband(y0, y1)
        c.emboss(d, 2.0, 2.5, "round")
        steel(c, d, STEEL)
    c.hline(10, 2, 1.0)
    c.hline(54, 2, 1.0)
    return c, dict(dirt=0.5, streaks=0.25, streak_len=20, wear=0.85, scratches=60)


def band_oxblood():
    c = Canvas(W, 32, seed=108, base=OX, gloss=0.45)
    c.P[:] = 1
    c.U[:] = rgb("#5b626c")
    c.emboss(c.hband(2, 30), 1.2, 2, "round")
    return c, dict(wear=0.7, streaks=0.2, streak_len=10)


def band_vent():
    c = Canvas(W, 128, seed=109, base=STEEL_D, gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for i in range(4):
        x0 = i * 256
        d = c.plate(x0 + 4, 4, x0 + 252, 124, h=2.5, r=5, bevel=3, color=STEEL, gloss=0.4, coat=1, under=BARE, kind="flat")
        op = c.box(x0 + 26, 20, x0 + 230, 108, 4)
        c.emboss(op, -3.0, 2.5, "flat")
        c.paint(op, RECESS, 0.15, coat=0)
        for k in range(6):
            y0 = 24 + k * 14
            sl = c.box(x0 + 28, y0, x0 + 228, y0 + 10, 1.5)
            # tilted slat: rises toward its lower edge
            ramp = np.clip((c.Y - y0) / 10.0, 0, 1)
            c.H += np.where(sl < 0, 1.0 + 3.5 * ramp, 0.0) * c.cover(sl)
            steel(c, sl, STEEL_L, 0.45)
            c.leak(c.box(x0 + 30, y0 + 9, x0 + 226, y0 + 11), 0.5)
        for bx in (14, 242):
            for by in (14, 114):
                c.bolt(x0 + bx, by, 3.8, 1.5)
    return c, dict(dirt=0.9, streaks=0.6, streak_len=18, wear=0.6)


def band_light_bar():
    """Lamp rail: warm lenses in a steel housing. Emission mask on the lenses."""
    c = Canvas(W, 64, seed=110, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    d = c.hband(4, 60)
    c.emboss(d, 2.5, 3, "round")
    steel(c, d, STEEL)
    for i in range(8):
        x0 = i * 128
        lens = c.box(x0 + 12, 16, x0 + 116, 48, 9)
        ring = np.abs(lens - 2.5) - 2.5
        c.emboss(ring, 2.0, 2.0, "round")
        brass(c, ring, BRASS_D, 0.7)
        c.emboss(lens, 1.5, 12, "round")
        c.paint(lens, LAMP, 0.8, coat=0)
        c.glow(lens + 1.0, 1.0, 1.5)
        rib = np.abs(((c.dx(x0 + 64) + 6.0) % 12.0) - 6.0)
        c.H -= np.where(lens < -1, 0.5 * np.clip(1 - rib / 1.5, 0, 1), 0)
        c.rivet(x0 + 4, 32, 2.6, 1.2)
    return c, dict(dirt=0.4, streaks=0.0, wear=0.6, shade=0.3)


def band_lancets():
    """Votive lamp rail: a row of small lancet windows that glow."""
    c = Canvas(W, 128, seed=111, base=STEEL, gloss=0.4)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    c.emboss(c.hband(4, 124), 2.0, 3, "round")
    for i in range(16):
        cx = i * 64 + 32
        a = c.arch(cx, 108, 30, 44, 32)
        ring = np.abs(a - 3.0) - 3.0
        c.emboss(ring, 2.5, 2.5, "round")
        brass(c, ring)
        c.emboss(a, -2.0, 2, "flat")
        c.paint(a, LAMP, 0.8, coat=0)
        c.glow(a + 1.0, 1.0, 1.5)
        c.rivet(i * 64, 116, 2.6, 1.3)
        c.rivet(i * 64, 14, 2.6, 1.3)
    return c, dict(dirt=0.4, streaks=0.1, wear=0.6, shade=0.3)


def _pipe(seed, col, gloss, coat, flange_every, clamp_every, stripe=None, ring_col=None):
    c = Canvas(W, 64, wrap_x=True, wrap_y=True, seed=seed, base=col, gloss=gloss)
    c.P[:] = coat
    c.U[:] = rgb(BARE)
    for x in range(0, W, flange_every):
        d = c.vband(x - 12, x + 12)
        c.emboss(d, 4.0, 3, "round")
        if ring_col:
            c.paint(d, ring_col, gloss)
        for k in range(4):
            c.bolt(x, k * 16 + 8, 3.0, 1.4)
        c.vline(x, 2, 1.2)
        c.leak(c.vband(x - 14, x + 14), 0.5)
        if stripe:
            c.paint(c.vband(x + 30, x + 54), stripe, 0.45, coat=1)
    for x in range(clamp_every // 2, W, clamp_every):
        d = c.vband(x - 5, x + 5)
        c.emboss(d, 1.8, 2, "round")
        c.paint(d, "#22272e", 0.5, coat=0)
    return c


def band_pipe_iron():
    c = _pipe(112, STEEL_L, 0.42, 1.0, 512, 256, stripe=OX, ring_col=STEEL)
    return c, dict(dirt=0.6, streaks=0.0, wear=0.7, shade=0.15, ao=0.7)


def band_pipe_ivory():
    c = _pipe(113, IVORY, 0.5, 1.0, 512, 128, stripe=None, ring_col=STEEL)
    c.U[:] = rgb("#59606a")
    return c, dict(dirt=0.7, streaks=0.0, wear=0.8, shade=0.15, ao=0.7)


def band_pipe_brass():
    c = _pipe(114, BRASS, 0.85, 0.0, 256, 128, ring_col=BRASS_L)
    # patina blotches
    n = c.noise(2.4, seed=3)
    c.paint_a(smooth((n - 0.62) / 0.2) * 0.55, VERD, 0.3)
    return c, dict(dirt=0.6, streaks=0.0, wear=0.0, shade=0.15, ao=0.7, dirt_color="#1d2b22")


def band_hose():
    c = Canvas(W, 64, wrap_x=True, wrap_y=True, seed=115, base=RUBBER, gloss=0.35)
    ridge = np.abs((c.X % 8.0) - 4.0)
    c.H += 1.6 * np.clip(1 - ridge / 3.0, 0, 1)
    for x in range(128, W, 256):
        d = c.vband(x - 10, x + 10)
        c.emboss(d, 2.5, 2.5, "round")
        c.paint(d, BARE, 0.75)
    return c, dict(dirt=0.4, streaks=0.0, wear=0.0, shade=0.2, edge=0.2, grunge=0.2)


def _plain(seed, col, gloss, coat, h=32, under=BARE, **kw):
    c = Canvas(W, h, wrap_x=True, wrap_y=True, seed=seed, base=col, gloss=gloss)
    c.P[:] = coat
    c.U[:] = rgb(under)
    f = dict(dirt=0.3, streaks=0.0, wear=0.55, shade=0.0, scratches=18)
    f.update(kw)
    return c, f


def band_tread():
    """Stair nosing / walkway edge: anti-slip ridges and a worn bright lip."""
    c = Canvas(W, 64, seed=120, base=STEEL, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    d = c.hband(0, 14)
    c.emboss(d, 3.0, 5, "round")
    c.paint(d, "#b89a3a", 0.5, coat=1)
    for k in range(5):
        y = 22 + k * 8
        c.emboss(c.hband(y, y + 4), 1.6, 2, "round")
    for i in range(8):
        c.vline(i * 128, 2, 1.0)
    return c, dict(dirt=0.9, streaks=0.0, wear=1.0, shade=0.2)


def band_quatrefoil():
    """Frieze of pierced quatrefoils in brass over a dark recess."""
    c = Canvas(W, 128, seed=121, base=BRASS_D, gloss=0.7)
    c.emboss(c.hband(6, 122), 2.5, 3, "round")
    for y0, y1 in ((0, 8), (120, 128)):
        d = c.hband(y0, y1)
        c.emboss(d, 2.0, 3, "round")
        steel(c, d, STEEL)
    for i in range(8):
        cx = i * 128 + 64
        f = c.foil(cx, 64, 44, 4)
        ring = np.abs(f - 3.0) - 3.5
        c.emboss(ring, 2.5, 3, "round")
        brass(c, ring, BRASS_L, 0.85)
        c.emboss(f, -5.0, 2.5, "flat")
        c.paint(f, RECESS, 0.15)
        # diamond between foils
        px = i * 128
        dm = (np.abs(c.dx(px)) + np.abs(c.dy(64))) - 14
        c.emboss(dm, 2.5, 4, "flat")
        brass(c, dm, BRASS, 0.8)
        c.rivet(px, 24, 2.6, 1.3)
        c.rivet(px, 104, 2.6, 1.3)
    n = c.noise(2.4, seed=5)
    c.paint_a(smooth((n - 0.66) / 0.2) * 0.45, VERD, 0.3)
    return c, dict(dirt=0.8, streaks=0.3, streak_len=20, wear=0.0, dirt_color="#182019")


def band_conduit():
    """Energy conduit: glass channel between brass rails (scrolls in the shader)."""
    c = Canvas(W, 64, seed=122, base=STEEL_D, gloss=0.4)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for y0, y1 in ((2, 16), (48, 62)):
        d = c.hband(y0, y1)
        c.emboss(d, 3.0, 4, "round")
        brass(c, d, BRASS)
    ch = c.hband(18, 46)
    c.emboss(ch, -1.5, 3, "cove")
    c.paint(ch, "#2a5a66", 0.9, coat=0)
    pulse = 0.35 + 0.65 * smooth(1.0 - np.abs(((c.X + 0.0) % 128.0) - 64.0) / 52.0)
    c.E = np.maximum(c.E, c.cover(ch + 2.0, 1.5) * pulse)
    for i in range(8):
        d = c.vband(i * 128 - 5, i * 128 + 5)
        c.emboss(d, 3.5, 2.5, "round")
        brass(c, d, BRASS_L, 0.85)
        c.E *= 1.0 - c.cover(d)
    return c, dict(dirt=0.3, streaks=0.0, wear=0.4, shade=0.3)


def band_greeble():
    """Machine face, 1 m units: junction boxes, valves, gauges, cable glands."""
    c = Canvas(W, 256, seed=123, base=STEEL_D, gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    r = c.rng
    for i in range(4):
        x0 = i * 256
        c.plate(x0 + 3, 3, x0 + 253, 253, h=2.0, r=5, bevel=3, color=STEEL, gloss=0.4, coat=1, under=BARE, kind="flat")
        for bx in (14, 242):
            for by in (14, 242):
                c.bolt(x0 + bx, by, 4.0, 1.6)
        kind = i % 4
        if kind == 0:      # junction box with conduit stubs and a label
            d = c.plate(x0 + 50, 60, x0 + 206, 190, h=5.0, r=6, bevel=4, color=IVORY_D, gloss=0.45, coat=1, under="#59606a")
            c.seam(c.box(x0 + 62, 72, x0 + 194, 178, 3), 2, 1.2)
            c.paint(c.box(x0 + 76, 84, x0 + 180, 104, 1), OX, 0.4, coat=1)
            for k in range(4):
                c.rivet(x0 + 84 + k * 30, 160, 5, 2.5, BRASS, 0.8)
            for k in range(3):
                g = c.box(x0 + 80 + k * 40, 190, x0 + 96 + k * 40, 236, 4)
                c.emboss(g, 4.0, 5, "round")
                c.paint(g, RUBBER, 0.3, coat=0)
        elif kind == 1:    # twin gauges
            for k in range(2):
                cx, cy = x0 + 84 + k * 88, 100
                d = c.circle(cx, cy, 36)
                c.emboss(d, 5.0, 4, "round")
                brass(c, np.abs(d + 5) - 5)
                face = c.circle(cx, cy, 27)
                c.emboss(face, -2.0, 2, "flat")
                c.paint(face, "#e9e2cf", 0.85, coat=0)
                for t in range(9):
                    a = math.radians(210 - t * 30)
                    c.paint(c.seg(cx + math.cos(a) * 19, cy - math.sin(a) * 19, cx + math.cos(a) * 25, cy - math.sin(a) * 25, 1.0), "#20242a", 0.5)
                a = math.radians(r.uniform(40, 170))
                c.paint(c.seg(cx, cy, cx + math.cos(a) * 21, cy - math.sin(a) * 21, 1.2), OX, 0.5)
                c.rivet(cx, cy, 3.5, 2.0, BRASS, 0.8)
            d = c.plate(x0 + 60, 170, x0 + 196, 220, h=3.0, r=4, bevel=3, color=STEEL_L, gloss=0.4, coat=1, under=BARE)
            for k in range(5):
                led = c.circle(x0 + 78 + k * 25, 195, 5)
                c.emboss(led, 2.0, 4, "round")
                colr = ["#ffb347", "#ffb347", "#7ee0c0", "#ffb347", "#e04a3a"][k]
                c.paint(led, colr, 0.9, coat=0)
                c.glow(led, 0.9 if k != 3 else 0.25)
        elif kind == 2:    # valve wheel on a pipe stub
            st = c.box(x0 + 110, 20, x0 + 146, 236, 6)
            c.emboss(st, 6.0, 16, "round")
            brass(c, st, BRASS_D, 0.75)
            for yy in (60, 196):
                fl = c.box(x0 + 100, yy - 9, x0 + 156, yy + 9, 3)
                c.emboss(fl, 4.0, 3, "round")
                brass(c, fl, BRASS, 0.8)
            wh = np.abs(c.circle(x0 + 128, 128, 44)) - 6
            c.emboss(wh, 6.0, 5, "round")
            c.paint(wh, OX, 0.5, coat=1)
            for k in range(3):
                a = math.pi * k / 3
                sp = c.seg(x0 + 128 - math.cos(a) * 42, 128 - math.sin(a) * 42, x0 + 128 + math.cos(a) * 42, 128 + math.sin(a) * 42, 4)
                c.emboss(sp, 4.5, 4, "round")
                c.paint(sp, OX, 0.5, coat=1)
            hub = c.circle(x0 + 128, 128, 11)
            c.emboss(hub, 7.0, 6, "round")
            brass(c, hub, BRASS_L, 0.85)
            c.leak(c.box(x0 + 104, 200, x0 + 152, 210), 1.0)
        else:              # louvred hatch with handle
            d = c.plate(x0 + 40, 36, x0 + 216, 220, h=3.5, r=6, bevel=3.5, color=STEEL_L, gloss=0.42, coat=1, under=BARE)
            for k in range(8):
                y0 = 56 + k * 16
                sl = c.box(x0 + 60, y0, x0 + 196, y0 + 9, 2)
                c.emboss(sl, -2.5, 2, "flat")
                c.paint(sl, RECESS, 0.15, coat=0)
                c.leak(c.box(x0 + 62, y0 + 8, x0 + 194, y0 + 10), 0.6)
            hd = c.box(x0 + 110, 192, x0 + 146, 204, 5)
            c.emboss(hd, 5.0, 4, "round")
            brass(c, hd, BRASS, 0.8)
            for hy in (46, 210):
                for hx in (50, 206):
                    c.rivet(x0 + hx, hy, 3.2, 1.6)
    return c, dict(dirt=0.8, streaks=0.6, streak_len=45, wear=0.7)


def band_console():
    """Console face, 0.5 m tall: key rows, toggle bank, small lit readouts."""
    c = Canvas(W, 128, seed=124, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    r = c.rng
    for i in range(4):
        x0 = i * 256
        c.plate(x0 + 3, 3, x0 + 253, 125, h=2.0, r=5, bevel=3, color=STEEL, gloss=0.42, coat=1, under=BARE)
        if i % 2 == 0:
            for ky in range(4):
                for kx in range(9):
                    k = c.box(x0 + 22 + kx * 24, 20 + ky * 23, x0 + 41 + kx * 24, 37 + ky * 23, 3)
                    c.emboss(k, 3.0, 3, "round")
                    lit = r.random() < 0.12
                    c.paint(k, ("#ffb347" if lit else (IVORY_D if (kx + ky) % 5 else OX)), 0.5, coat=0)
                    if lit:
                        c.glow(k + 1.5, 0.8)
        else:
            scr = c.box(x0 + 20, 16, x0 + 150, 76, 4)
            c.emboss(np.abs(scr - 3) - 3, 2.5, 2.5, "round")
            brass(c, np.abs(scr - 3) - 3, BRASS_D, 0.7)
            c.emboss(scr, -1.5, 2, "flat")
            c.paint(scr, "#0c2a2c", 0.9, coat=0)
            for ln in range(6):
                wln = r.uniform(30, 110)
                t = c.box(x0 + 28, 23 + ln * 8, x0 + 28 + wln, 26 + ln * 8, 1)
                c.paint(t, "#7ee0c0", 0.9)
                c.glow(t, 0.9, 1.0)
            for k in range(6):
                tg = c.box(x0 + 166 + (k % 3) * 26, 20 + (k // 3) * 34, x0 + 180 + (k % 3) * 26, 46 + (k // 3) * 34, 3)
                c.emboss(tg, 3.5, 3, "round")
                brass(c, tg, BRASS, 0.8)
            for k in range(8):
                led = c.circle(x0 + 30 + k * 28, 100, 5.5)
                c.emboss(led, 2.0, 4, "round")
                on = r.random() < 0.6
                c.paint(led, "#ffb347" if on else "#3a2a18", 0.9, coat=0)
                if on:
                    c.glow(led, 0.9)
    return c, dict(dirt=0.5, streaks=0.2, streak_len=12, wear=0.7)



# ---------------------------------------------------------------- bands appended for the hangar (lv_bay); APPEND-ONLY below
FONT_STENCIL = "/home/user/dl/fonts/sairastencilone/SairaStencilOne-Regular.ttf"


def band_girder():
    """Plate girder, 0.5 m deep: riveted flanges, web with lightening holes and stiffeners."""
    c = Canvas(W, 128, seed=140, base=STEEL_D, gloss=0.32)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    web = c.hband(20, 108)
    c.emboss(web, -1.6, 4, "cove")
    steel(c, web, STEEL)
    for y0, y1 in ((0, 20), (108, 128)):
        d = c.hband(y0 + 1, y1 - 1)
        c.emboss(d, 3.2, 5, "round")
        steel(c, d, STEEL_L)
        for i in range(W // 32):
            c.rivet(i * 32 + 16, (y0 + y1) / 2, 3.0, 1.6)
    for i in range(4):
        x0 = i * 256
        st = c.vband(x0 - 7, x0 + 7)
        st = np.maximum(st, web + 2)
        c.emboss(st, 3.0, 4, "round")
        steel(c, st, STEEL_L)
        for yy in (36, 64, 92):
            c.rivet(x0, yy, 2.8, 1.5)
        hole = c.box(x0 + 62, 40, x0 + 194, 88, 24)
        ring = np.abs(hole) - 5
        c.emboss(ring, 2.2, 3, "round")
        c.emboss(hole + 3, -5.0, 3, "flat")
        c.paint(hole + 3, RECESS, 0.1, coat=0)
        c.leak(c.box(x0 + 80, 88, x0 + 176, 92), 0.8)
    return c, dict(dirt=0.8, streaks=0.5, streak_len=26, wear=0.75, dust=0.3)


def band_locker():
    """Locker bank, 2 m tall, eight 0.5 m doors: louvres, brass handle, name plate,
    stencil number, a small shield badge (the Order has painted most of them out)."""
    c = Canvas(W, 512, seed=141, base=STEEL_D, gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    r = c.rng
    top = c.hband(0, 12)
    c.emboss(top, 3.0, 4, "round")
    steel(c, top, STEEL_L)
    kick = c.hband(486, 512)
    c.emboss(kick, 2.0, 3, "flat")
    c.paint(kick, "#12161c", 0.2, coat=0)
    for i in range(8):
        x0 = i * 128
        tone = float(r.uniform(0.92, 1.08))
        col = np.clip(rgb("#33475e") * tone, 0, 1)
        d = c.plate(x0 + 5, 16, x0 + 123, 482, h=2.6, r=5, bevel=3.5, color=col, gloss=0.45, coat=1, under=BARE)
        c.seam(c.box(x0 + 12, 24, x0 + 116, 474, 4), 2, 0.9)
        for y0 in (40, 408):
            for kx in range(5):
                sl = c.box(x0 + 26, y0 + kx * 11, x0 + 102, y0 + kx * 11 + 6, 2)
                c.emboss(sl, -2.2, 2, "flat")
                c.paint(sl, RECESS, 0.12, coat=0)
            c.leak(c.box(x0 + 28, y0 + 52, x0 + 100, y0 + 55), 0.7)
        plate = c.box(x0 + 30, 118, x0 + 98, 140, 2)
        c.emboss(plate, 1.2, 2, "flat")
        c.paint(plate, IVORY, 0.5, coat=1, under="#59606a")
        for ln in range(2):
            c.paint(c.box(x0 + 36, 124 + ln * 7, x0 + 36 + r.uniform(30, 54), 126 + ln * 7, 0.5), "#2a2f38", 0.4)
        # shield badge
        bx, by = x0 + 64, 196
        sh = np.maximum(c.box(bx - 17, by - 22, bx + 17, by + 10, 3), -1e9)
        tip = np.maximum(np.abs(c.dx(bx)) * 1.25 + (c.Y - (by + 6)) - 22, (by - 22) - c.Y)
        sh = np.minimum(sh, tip)
        c.emboss(sh, 1.8, 2.5, "round")
        brass(c, np.abs(sh + 2.5) - 2.5, BRASS, 0.8)
        c.paint(sh + 5, OX, 0.45, coat=1, under=BRASS_D)
        dr = np.maximum(c.box(bx - 4, by - 12, bx + 4, by + 8, 0), -1e9)
        c.paint(dr, LAMP, 0.6)
        if i not in (2, 5):            # painted out by the Order: rough white block, drips
            n = c.noise(1.6, seed=40 + i)
            blk = c.box(bx - 30 - r.uniform(0, 8), by - 34, bx + 30 + r.uniform(0, 8), by + 38 + r.uniform(0, 10), 5) + (n - 0.5) * 9
            c.paint(blk, "#e9e7df", 0.25, coat=1, under="#c9c6bb")
            c.H += 0.5 * c.cover(blk)
            for _ in range(3):
                xx = bx + r.uniform(-24, 24)
                dl = c.seg(xx, by + 36, xx, by + 36 + r.uniform(14, 60), 1.3)
                c.paint(dl, "#e9e7df", 0.25)
        # number stencil
        t = c.text("%02d" % (i + 11), FONT_STENCIL, 30, x0 + 64, 286)
        c.paint_a(t * 0.85, IVORY, 0.45)
        # handle + lock
        hd = c.box(x0 + 100, 232, x0 + 110, 300, 4)
        c.emboss(hd, 5.0, 4, "round")
        brass(c, hd, BRASS, 0.85)
        lk = c.circle(x0 + 105, 318, 6)
        c.emboss(lk, 2.5, 3, "round")
        brass(c, lk, BRASS_D, 0.7)
        for hy in (70, 256, 440):
            hg = c.box(x0 + 6, hy - 12, x0 + 14, hy + 12, 2)
            c.emboss(hg, 3.0, 2.5, "round")
            c.paint(hg, BARE, 0.7, coat=0)
        if i in (1, 6):
            c.paint(c.box(x0 + 14, 352, x0 + 114, 368, 1), OX, 0.45, coat=1)
    return c, dict(dirt=0.7, streaks=0.5, streak_len=60, wear=0.7, scratches=120)


def band_chain():
    """Lamp chain (wrap around a thin rod): alternating flat and edge-on links."""
    c = Canvas(W, 32, wrap_x=True, wrap_y=True, seed=142, base="#0d0f13", gloss=0.2)
    per = 32
    for i in range(W // per):
        cx = i * per + per / 2
        if i % 2 == 0:
            ring = np.abs(c.box(cx - 15, 5, cx + 15, 27, 10)) - 3.2
        else:
            ring = c.box(cx - 15, 12.5, cx + 15, 19.5, 3.5)
        c.emboss(ring, 3.0, 3, "round")
        c.paint(ring, "#5d5a50", 0.7, coat=0)
    return c, dict(dirt=0.5, streaks=0.0, wear=0.0, shade=0.3, edge=0.5, dirt_color="#1d2b22")


def band_strake():
    """Hull strake, 0.5 m: overlapping plate edge with heavy bolts, for the well lining and pad rim."""
    c = Canvas(W, 128, seed=143, base="#1b2028", gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb("#7d8690")
    lap = c.hband(0, 70)
    c.emboss(lap, 3.5, 5, "round")
    c.paint(lap, "#262d37", 0.38, coat=1, under="#7d8690")
    for i in range(W // 64):
        c.bolt(i * 64 + 32, 50, 5.5, 2.0)
    low = c.hband(74, 128)
    c.paint(low, "#20262f", 0.35, coat=1, under="#7d8690")
    for i in range(2):
        c.vline(i * 512 + 200, 3, 1.6)
        c.vline(i * 512 + 204, 1.5, -0.8)
    c.L = np.maximum(c.L, 0.9 * c.cover(c.hband(68, 73)))
    for i in range(W // 128):
        c.rivet(i * 128 + 64, 104, 3.0, 1.5)
    return c, dict(dirt=0.9, streaks=0.7, streak_len=40, wear=0.8, dust=0.2)


def band_lampstrip():
    """Service strip light, 0.125 m: frosted tube between steel lips (emissive, tinted by vertex colour)."""
    c = Canvas(W, 32, seed=144, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for y0, y1 in ((0, 7), (25, 32)):
        d = c.hband(y0, y1)
        c.emboss(d, 2.5, 3, "round")
        steel(c, d, STEEL_L)
    tube = c.hband(8, 24)
    c.emboss(tube, 2.0, 7, "round")
    c.paint(tube, "#f2f2f2", 0.9, coat=0)
    c.glow(tube + 1.0, 1.0, 1.5)
    for i in range(8):
        d = c.vband(i * 128 - 6, i * 128 + 6)
        c.emboss(d, 3.0, 2.5, "round")
        steel(c, d, STEEL)
        c.E *= 1.0 - c.cover(d)
    return c, dict(dirt=0.25, streaks=0.0, wear=0.5, shade=0.25)


APPENDED_BANDS = [("girder", band_girder), ("locker", band_locker), ("chain", band_chain), ("strake", band_strake),
                  ("lampstrip", band_lampstrip)]


def build_trim():
    ts = TrimSheet(W, 256, pad=8)
    order = [
        ("plinth", band_plinth), ("cornice", band_cornice), ("arcade", band_arcade),
        ("quatrefoil", band_quatrefoil), ("greeble", band_greeble), ("console", band_console),
        ("vent", band_vent), ("lancets", band_lancets), ("light_bar", band_light_bar),
        ("conduit", band_conduit), ("rib_steel", band_rib_steel), ("rib_brass", band_rib_brass),
        ("rivet_strip", band_rivet_strip), ("hazard", band_hazard), ("tread", band_tread),
        ("pipe_iron", band_pipe_iron), ("pipe_ivory", band_pipe_ivory), ("pipe_brass", band_pipe_brass),
        ("hose", band_hose),
    ]
    for name, fn in order:
        c, fin = fn()
        ts.add(name, c, wrap_v=c.wrap_y, **fin)
    for name, (c, fin) in [
        ("oxblood", band_oxblood()),
        ("steel", _plain(130, STEEL, 0.4, 1.0)),
        ("steel_dark", _plain(131, STEEL_D, 0.3, 1.0)),
        ("steel_bare", _plain(132, BARE, 0.75, 0.0, scratches=60)),
        ("brass", _plain(133, BRASS, 0.85, 0.0, dirt_color="#1d2b22")),
        ("enamel", _plain(134, IVORY, 0.5, 1.0, h=64, under="#59606a")),
        ("night", _plain(135, NIGHT, 0.5, 1.0, under="#2a3348")),
        ("recess", _plain(136, RECESS, 0.1, 0.0, scratches=0)),
        ("rubber", _plain(137, RUBBER, 0.3, 0.0, scratches=8)),
    ]:
        ts.add(name, c, wrap_v=True, **fin)
    for name, fn in APPENDED_BANDS:        # append-only: never reorder what is above
        c, fin = fn()
        ts.add(name, c, wrap_v=c.wrap_y, **fin)
    maps, meta = ts.build()
    save(os.path.join(OUT, "cr_trim"), maps)
    json.dump(meta, open(os.path.join(OUT, "cr_trim.json"), "w"), indent=1)
    print("cr_trim", maps[0].shape, "used", meta["used_px"], "bands", len(meta["bands"]))
    return maps


# ---------------------------------------------------------------- tiling materials (2 m x 2 m)
def tile_enamel():
    """Bone enamel cladding: big plates, riveted seams, one access hatch."""
    c = Canvas(512, 512, True, True, seed=201, base="#4a515c", gloss=0.3)
    c.P[:] = 0
    plates = [(0, 0, 256, 320), (256, 0, 512, 192), (256, 192, 512, 512), (0, 320, 256, 512)]
    tones = [1.0, 0.95, 1.03, 0.97]
    for (x0, y0, x1, y1), t in zip(plates, tones):
        col = np.clip(rgb(IVORY) * t, 0, 1)
        c.plate(x0 + 3, y0 + 3, x1 - 3, y1 - 3, h=2.2, r=5, bevel=3, color=col, gloss=0.5, coat=1, under="#59606a")
        c.leak(c.box(x0 + 6, y1 - 4, x1 - 6, y1 - 1), 0.8)
        n = int((x1 - x0) / 64)
        for k in range(n + 1):
            xx = x0 + 14 + k * (x1 - x0 - 28) / n
            c.rivet(xx, y0 + 14, 3.0, 1.4, "#c2b79d", 0.5)
            c.rivet(xx, y1 - 14, 3.0, 1.4, "#c2b79d", 0.5)
    # access hatch in the tall plate
    h = c.box(300, 250, 470, 450, 8)
    c.seam(h, 3, 1.6)
    c.leak(c.box(304, 448, 466, 452), 1.0)
    for hx, hy in ((316, 266), (454, 266), (316, 434), (454, 434)):
        c.bolt(hx, hy, 4.5, 1.6)
    hd = c.box(370, 340, 400, 352, 5)
    c.emboss(hd, 4.0, 4, "round")
    c.paint(hd, BRASS, 0.8, coat=0)
    # oxblood stripe on one plate
    s = c.box(20, 40, 236, 64, 2)
    c.paint(s, OX, 0.45, coat=1)
    return c, dict(dirt=0.6, streaks=0.55, streak_len=90, wear=0.6, scratches=50)


def tile_steel():
    """Vigil steel hull plating: staggered plates, rivet rows, weld beads."""
    c = Canvas(512, 512, True, True, seed=202, base=STEEL_D, gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    rows = [(0, 170, 0), (170, 342, 128), (342, 512, 40)]
    for y0, y1, off in rows:
        for k in range(2):
            x0 = off + k * 256
            col = np.clip(rgb(STEEL) * c.rng.uniform(0.9, 1.1), 0, 1)
            c.plate(x0 + 2, y0 + 2, x0 + 254, y1 - 2, h=1.8, r=3, bevel=2.5, color=col, gloss=0.4, coat=1, under=BARE)
            for i in range(8):
                c.rivet(x0 + 16 + i * 32, y0 + 12, 2.8, 1.4)
                c.rivet(x0 + 16 + i * 32, y1 - 12, 2.8, 1.4)
            c.leak(c.box(x0 + 4, y1 - 3, x0 + 252, y1), 0.7)
    # weld bead
    wy = 256 + 8 * np.sin(c.X / 512 * 2 * math.pi * 2)
    wd = np.abs(c.Y - wy) - 2.5
    c.H += np.where(wd < 0, 1.5 * (0.6 + 0.4 * c.noise(1.0, seed=7)), 0) * c.cover(wd)
    # heat tint
    n = c.noise(3.0, seed=9)
    c.C += (n - 0.5)[..., None] * np.array([0.02, 0.0, 0.04], np.float32)
    return c, dict(dirt=0.6, streaks=0.5, streak_len=70, wear=0.65, scratches=70)


def tile_deck():
    """Deck plate: 1 m plates with diamond tread, worn bright along the walk line."""
    c = Canvas(512, 512, True, True, seed=203, base=STEEL_D, gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for i in range(2):
        for j in range(2):
            x0, y0 = i * 256, j * 256
            col = np.clip(rgb("#343d4a") * c.rng.uniform(0.92, 1.08), 0, 1)
            d = c.plate(x0 + 2, y0 + 2, x0 + 254, y0 + 254, h=1.6, r=3, bevel=2.5, color=col, gloss=0.4, coat=1, under=BARE)
            for bx in (14, 242):
                for by in (14, 242):
                    c.bolt(x0 + bx, y0 + by, 4.0, 1.4)
    # diamond tread: two sets of short diagonal bars
    u = (c.X + c.Y) % 32.0
    v = (c.X - c.Y) % 32.0
    a = np.maximum(np.abs(u - 16) - 2.2, np.abs(v - 16) - 9.0)
    b = np.maximum(np.abs((c.X + c.Y + 16) % 32.0 - 16) - 9.0, np.abs((c.X - c.Y + 16) % 32.0 - 16) - 2.2)
    tread = np.minimum(a, b)
    inner = None
    for i in range(2):
        for j in range(2):
            di = c.box(i * 256 + 26, j * 256 + 26, i * 256 + 230, j * 256 + 230, 2)
            inner = di if inner is None else np.minimum(inner, di)
    tread = np.maximum(tread, inner)
    c.emboss(tread, 1.8, 1.8, "round")
    return c, dict(dirt=1.0, streaks=0.0, wear=1.0, scratches=120, shade=0.25, light=(-0.3, 0.3, 0.9), dust=0.0, grunge=0.2)


def tile_vault():
    """Vault web: night-blue enamel with small brass stars and thin brass seams."""
    c = Canvas(512, 512, True, True, seed=204, base=NIGHT, gloss=0.5)
    c.P[:] = 1
    c.U[:] = rgb("#2a3348")
    for k in range(2):
        d = np.abs(c.dx(k * 256)) - 2.0
        c.emboss(d, 1.6, 2, "round")
        brass(c, d, BRASS_D, 0.75)
    c.hline(0.5, 2, 1.0)
    c.hline(256, 2, 1.0)
    r = c.rng
    pts = []
    while len(pts) < 26:
        x, y = r.uniform(16, 496), r.uniform(16, 496)
        if abs((x % 256) - 0) < 14 or abs(x % 256 - 256) < 14 or abs((y % 256)) < 12 or abs(y % 256 - 256) < 12:
            continue
        if all((x - px) ** 2 + (y - py) ** 2 > 60 ** 2 for px, py, _ in pts):
            pts.append((x, y, r.uniform(4.5, 9.0)))
    for x, y, s in pts:
        dxx, dyy = np.abs(c.dx(x)), np.abs(c.dy(y))
        star = np.minimum(dxx * 3.2 + dyy, dxx + dyy * 3.2) - s     # four-point star
        c.emboss(star, 1.2, 2, "round")
        brass(c, star, BRASS_L, 0.9)
    return c, dict(dirt=0.3, streaks=0.3, streak_len=120, wear=0.35, scratches=10, shade=0.3)


def tile_grate():
    """Open deck grating: bars over darkness."""
    c = Canvas(256, 256, True, True, seed=205, base=RECESS, gloss=0.1)
    slot = None
    for i in range(4):
        for j in range(8):
            d = c.box(i * 64 + 6, j * 32 + 6, i * 64 + 58, j * 32 + 26, 6)
            slot = d if slot is None else np.minimum(slot, d)
    bars = -slot
    c.emboss(bars, 4.0, 3.0, "round")
    c.paint(bars, STEEL, 0.4, coat=1, under=BARE)
    return c, dict(dirt=0.8, streaks=0.0, wear=0.9, shade=0.3, light=(-0.3, 0.3, 0.9), ao=1.2)


TILES = {"enamel": tile_enamel, "steel": tile_steel, "deck": tile_deck, "vault": tile_vault, "grate": tile_grate}


# ---------------------------------------------------------------- tiles appended for the hangar (lv_bay)
def tile_hull():
    """Launch-well hull lining: heavy dark strakes, big bolts, weld seams, long grime runs."""
    c = Canvas(512, 512, True, True, seed=206, base="#11151a", gloss=0.28)
    c.P[:] = 1
    c.U[:] = rgb("#7d8690")
    rows = [(0, 256, 0), (256, 512, 256)]
    for y0, y1, off in rows:
        for k in range(1):
            x0 = off
            col = np.clip(rgb("#232a33") * c.rng.uniform(0.9, 1.1), 0, 1)
            c.plate(x0 + 3, y0 + 3, x0 + 509, y1 - 3, h=2.6, r=4, bevel=3.5, color=col, gloss=0.38, coat=1, under="#7d8690")
            for i in range(8):
                c.bolt(x0 + 32 + i * 64, y0 + 18, 5.0, 1.9)
                c.bolt(x0 + 32 + i * 64, y1 - 18, 5.0, 1.9)
            for yy in (y0 + 80, y0 + 176):
                c.bolt(x0 + 18, yy, 5.0, 1.9)
                c.bolt(x0 + 494, yy, 5.0, 1.9)
            c.leak(c.box(x0 + 6, y1 - 4, x0 + 506, y1 - 1), 0.9)
            # doubler plate with a lifting eye
            dx0 = x0 + 150 + int(c.rng.uniform(0, 120))
            dp = c.plate(dx0, y0 + 70, dx0 + 120, y0 + 190, h=2.0, r=6, bevel=3, color="#2a323d", gloss=0.4, coat=1, under="#7d8690")
            for bx, by in ((12, 12), (108, 12), (12, 108), (108, 108)):
                c.rivet(dx0 + bx, y0 + 70 + by, 3.6, 1.8)
            eye = np.abs(c.circle(dx0 + 60, y0 + 130, 16)) - 5
            c.emboss(eye, 3.0, 4, "round")
            c.paint(eye, BARE, 0.7, coat=0)
    # weld beads across each strake
    for wy in (128, 384):
        wv = wy + 5 * np.sin(c.X / 512 * 2 * math.pi * 3 + wy)
        wd = np.abs(c.Y - wv) - 3.0
        c.H += np.where(wd < 0, 1.8 * (0.6 + 0.4 * c.noise(1.0, seed=7 + wy)), 0) * c.cover(wd)
    n = c.noise(2.6, seed=9)
    c.paint_a(smooth((n - 0.66) / 0.2) * 0.35, "#3b2a1f", 0.2)
    return c, dict(dirt=0.9, streaks=0.8, streak_len=140, wear=0.7, scratches=60, dust=0.15)


def tile_cargo():
    """Container side: vertical corrugation in neutral paint (tinted per container by vertex colour)."""
    c = Canvas(512, 512, True, True, seed=207, base="#b4b8bd", gloss=0.42)
    c.P[:] = 1
    c.U[:] = rgb("#4a3a30")
    ph = (c.X % 64.0)
    tri = np.clip((np.minimum(ph, 64.0 - ph) - 8.0) / 12.0, 0.0, 1.0)      # trapezoid wave, 0.25 m pitch
    c.H += 5.5 * tri
    c.C *= (0.93 + 0.07 * tri)[..., None]
    # dents and forklift scuffs
    c.H += 2.5 * (c.noise(3.4, seed=3) - 0.5)
    r = c.rng
    for _ in range(26):
        x, y = r.uniform(0, 512), r.uniform(0, 512)
        s = c.seg(x, y, x + r.uniform(20, 110), y + r.uniform(-3, 3), r.uniform(0.6, 1.6))
        c.paint(s, "#55504a", 0.55, alpha=r.uniform(0.25, 0.7))
    for _ in range(14):
        c.leak(c.circle(r.uniform(0, 512), r.uniform(0, 512), r.uniform(2, 5)), r.uniform(0.5, 1.0))
    n = c.noise(2.4, seed=5)
    c.paint_a(smooth((n - 0.7) / 0.16) * 0.5, "#6d4a34", 0.25)
    return c, dict(dirt=0.7, streaks=0.8, streak_len=110, wear=0.85, scratches=40, shade=0.75, dirt_color="#2a1c14")


def tile_pad():
    """Landing-pad plating: 1 m plates, flush bolts, stud grip, tie-down sockets, scraped bright."""
    c = Canvas(512, 512, True, True, seed=208, base="#12161b", gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for i in range(2):
        for j in range(2):
            x0, y0 = i * 256, j * 256
            col = np.clip(rgb("#2b323c") * c.rng.uniform(0.9, 1.1), 0, 1)
            c.plate(x0 + 3, y0 + 3, x0 + 253, y0 + 253, h=2.2, r=10, bevel=4, color=col, gloss=0.42, coat=1, under=BARE, kind="flat")
            for k in range(4):
                for bx, by in ((34 + k * 62.6, 14), (34 + k * 62.6, 242), (14, 34 + k * 62.6), (242, 34 + k * 62.6)):
                    d = c.circle(x0 + bx, y0 + by, 5.0)
                    c.emboss(d, -1.2, 2, "flat")
                    c.paint(d, BARE, 0.7, coat=0)
            # tie-down socket
            so = c.circle(x0 + 128, y0 + 128, 20)
            c.emboss(np.abs(so) - 4, 1.6, 3, "round")
            c.emboss(so + 4, -4.0, 3, "flat")
            c.paint(so + 4, RECESS, 0.12, coat=0)
            bar = np.maximum(c.box(x0 + 106, y0 + 124, x0 + 150, y0 + 132, 3), so + 2)
            c.emboss(bar, 4.0, 3, "round")
            c.paint(bar, BARE, 0.75, coat=0)
    # stud grip between the bolt rows
    gx = (c.X % 16.0) - 8.0
    gy = (c.Y % 16.0) - 8.0
    stud = np.hypot(gx, gy) - 2.6
    inner = None
    for i in range(2):
        for j in range(2):
            di = c.box(i * 256 + 28, j * 256 + 28, i * 256 + 228, j * 256 + 228, 2)
            di = np.maximum(di, -(c.circle(i * 256 + 128, j * 256 + 128, 30)))
            inner = di if inner is None else np.minimum(inner, di)
    stud = np.maximum(stud, inner)
    c.emboss(stud, 1.5, 2.2, "round")
    n = c.noise(2.8, seed=4)
    c.paint_a(smooth((n - 0.6) / 0.25) * 0.4, "#0c0d0f", 0.5)        # oil and scorch
    return c, dict(dirt=1.0, streaks=0.0, wear=1.0, scratches=160, shade=0.28, light=(-0.3, 0.3, 0.9), grunge=0.22)


def tile_panel():
    """Tall bone-enamel wall panels (two per tile, 1 m x 2 m) with a blind lancet moulding in brass."""
    c = Canvas(512, 512, True, True, seed=209, base=STEEL_D, gloss=0.3)
    c.P[:] = 1
    c.U[:] = rgb("#59606a")
    for i in range(2):
        x0 = i * 256
        fr = c.box(x0 + 2, 2, x0 + 254, 510, 4)
        c.emboss(fr, 1.5, 3, "flat")
        steel(c, fr, STEEL)
        col = np.clip(rgb(IVORY) * (1.0 if i == 0 else 0.95), 0, 1)
        c.plate(x0 + 14, 14, x0 + 242, 498, h=2.4, r=6, bevel=3.5, color=col, gloss=0.5, coat=1, under="#59606a")
        for k in range(8):
            yy = 30 + k * 64.5
            c.rivet(x0 + 8, yy, 2.6, 1.3)
            c.rivet(x0 + 248, yy, 2.6, 1.3)
        a = c.arch(x0 + 128, 330, 150, 150, 132)
        ring = np.abs(a - 3.0) - 3.5
        c.emboss(ring, 2.6, 3.2, "round")
        brass(c, ring)
        c.emboss(a, -2.2, 3, "flat")
        c.paint(a, np.clip(rgb(IVORY_D) * 0.96, 0, 1), 0.45, coat=1, under="#59606a")
        mull = np.maximum(c.box(x0 + 125, 120, x0 + 131, 330, 1), a + 2)
        c.emboss(mull, 2.2, 2.5, "round")
        brass(c, mull, BRASS_D, 0.7)
        tre = c.foil(x0 + 128, 118, 26, 3)
        tre = np.maximum(tre, a + 6)
        c.emboss(np.abs(tre) - 2.2, 2.0, 2.2, "round")
        brass(c, np.abs(tre) - 2.2, BRASS_L, 0.85)
        c.emboss(tre + 2, -3.0, 2, "flat")
        c.paint(tre + 2, NIGHT, 0.45, coat=1, under="#2a3348")
        c.leak(c.box(x0 + 56, 330, x0 + 200, 334), 0.8)
        if i == 0:      # service hatch under the lancet
            h = c.box(x0 + 64, 372, x0 + 192, 470, 6)
            c.seam(h, 3, 1.5)
            for hx, hy in ((76, 384), (180, 384), (76, 458), (180, 458)):
                c.bolt(x0 + hx, hy, 4.2, 1.5)
            hd = c.box(x0 + 112, 414, x0 + 144, 426, 5)
            c.emboss(hd, 4.0, 4, "round")
            brass(c, hd, BRASS, 0.8)
            c.leak(c.box(x0 + 68, 468, x0 + 188, 472), 1.0)
        else:           # oxblood rank stripe and a row of studs
            c.paint(c.box(x0 + 40, 392, x0 + 216, 420, 2), OX, 0.45, coat=1)
            for k in range(6):
                c.rivet(x0 + 54 + k * 29.6, 450, 4.0, 2.0, BRASS, 0.8)
    return c, dict(dirt=0.65, streaks=0.55, streak_len=110, wear=0.6, scratches=50)


TILES.update({"hull": tile_hull, "cargo": tile_cargo, "pad": tile_pad, "panel": tile_panel})


def build_tiles():
    pick = sys.argv[sys.argv.index("--tiles") + 1].split(",") if "--tiles" in sys.argv else None
    for name, fn in TILES.items():
        if pick and name not in pick:
            continue
        c, fin = fn()
        maps = c.finish(**fin)
        save(os.path.join(OUT, "cr_" + name), maps)
        print("cr_" + name, maps[0].shape)


if __name__ == "__main__":
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
    if only in ("", "trim"):
        build_trim()
    if only in ("", "tiles"):
        build_tiles()
