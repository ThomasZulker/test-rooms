"""The Order's texture set (theme `od`, folder assets/art2/order). CLAUDE PROPOSAL.

The Order (the Iconoclasts) keep no images: white, blank, text only.
Whitewash and white glazed ceramic over black forged iron; plain solids with
knife edges; no ornament, no pictures, no symbols. Their one decoration is
rows of small black lettering in an invented script (tools/art2/glyphs.py),
and their one colour is dark red sealing-glass. Cold and clean: it should
look wrong next to Crusader brass and night blue.

    python3 tools/art2/tex_order.py [--only trim|tiles|env]
writes assets/art2/order/
    od_trim_{albedo,normal,mask}.png + od_trim.json     trim sheet, 1024 px = 4 m along U
    od_<iron|ceramic|whitewash>_{albedo,normal,mask}.png tiling materials, 512 px = 2 m
    od_env.png                                           sphere map for the sheen
    od_materials.json                                    shader parameters per material
Density: 256 px per metre.

Bands that are not plain strips:
    text / text_fine / text_big / text1 / cloth_text  lettering in four 1 m columns:
        column i covers u = i/4 .. (i+1)/4, the lettering sits in the middle 0.875 m.
    discs  three square pictures, see DISCS (px rects inside the band).
"""
import json, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, TrimSheet, rgb, save, smooth
from glyphs import text_mask, paragraph_mask

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "art2", "order")
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- palette (Claude proposal)
IRON = "#1b1c20"       # black forged iron (oxide skin)
IRON_D = "#0e0f12"
IRON_L = "#2a2c32"
BARE = "#7b8089"       # iron worn bright
WHITE = "#e2e1dc"      # whitewash (chalky)
GLAZE = "#eceeef"      # white ceramic glaze (cold)
GLAZE_D = "#cfd3d6"
INK = "#0d0d10"        # lettering
SEAL = "#7c0f0b"       # sealing-glass red
SEAL_D = "#3a0505"
SEAL_L = "#c8281a"
BRASS = "#c39a45"      # plain polished brass
BRASS_D = "#7a5c26"
CLOTH = "#dedcd3"      # bleached cloth
CORD = "#c6c1b2"
CR_STEEL = "#2c3644"   # Crusader vigil steel, what the whitewash covers
CR_OX = "#7a211c"
COLD_DIRT = "#08090c"
W = 1024

# px rects (x0, x1) of the square pictures inside the "discs" band (band is 192 px tall)
DISCS = {"seal": (0, 192), "ember": (192, 384), "boss": (384, 576), "bolt": (576, 640)}


def iron(c, d, col=IRON, gloss=0.58):
    c.paint(d, col, gloss, coat=1.0, under=BARE)


def sq_bolt(c, cx, cy, r=6.0, h=2.0, ang=0.0, washer=True):
    """Square-headed bolt (the Order's fastener; Crusaders use hex and rivets)."""
    if washer:
        c.emboss(c.circle(cx, cy, r * 1.55), h * 0.3, 1.2, "flat")
    ca, sa = math.cos(ang), math.sin(ang)
    x, y = c.dx(cx), c.dy(cy)
    d = np.maximum(np.abs(x * ca + y * sa), np.abs(-x * sa + y * ca)) - r
    c.emboss(d, h, 1.6, "flat")
    c.leak(c.circle(cx, cy + r, r), 0.6)
    return d


def forge(c, pits=0.5, hammer=0.6):
    """Forged-iron surface: soft hammer dimples, a little tone in the oxide skin,
    and a few small pits. Kept quiet: the Order's iron is clean."""
    n1 = c.noise(2.6, seed=31)
    c.H += hammer * (n1 - 0.5) * 1.2
    c.C *= (1.0 + 0.16 * hammer * (n1 - 0.5))[..., None]
    c.G *= 1.0 + 0.25 * hammer * (c.noise(2.2, seed=33) - 0.5)
    n2 = c.noise(1.1, seed=32, lo=0.06)
    pit = smooth((n2 - (0.965 - 0.04 * pits)) / 0.03)
    c.H -= pit * 0.45
    c.G *= (1.0 - 0.3 * pit)
    c.C *= (1.0 - 0.15 * pit)[..., None]


def put(c, mask, x, y):
    """Coverage array (h, w) placed with its top-left at (x, y), wrapping in x."""
    a = np.zeros((c.h, c.w), np.float32)
    h, w = mask.shape
    y0 = int(round(y))
    hh = min(h, c.h - y0)
    xs = (np.arange(w) + int(round(x))) % c.w
    a[y0:y0 + hh, xs] = mask[:hh]
    return a


def fit(mask, w):
    """Stretch a text block to exactly w px wide (lines are justified)."""
    h = mask.shape[0]
    im = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8)).resize((int(w), h), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255.0


def letter(c, a, ink=INK, depth=0.45, gloss=0.2, strength=0.93):
    """Lettering: fired-in / printed black, very slightly sunk."""
    c.paint_a(a * strength, ink, gloss, coat=0.0)
    c.H -= a * depth


# ---------------------------------------------------------------- trim bands
def band_iron_plate():
    """Black forged plate, 1 m panels, sharp bevels, square bolts."""
    c = Canvas(W, 128, seed=301, base=IRON_D, gloss=0.3)
    c.P[:] = 1.0
    c.U[:] = rgb(BARE)
    for i in range(4):
        x0 = i * 256
        col = np.clip(rgb(IRON) * c.rng.uniform(0.9, 1.12), 0, 1)
        c.plate(x0 + 3, 4, x0 + 253, 124, h=2.4, r=1.0, bevel=3.0, color=col, gloss=0.6, coat=1, under=BARE, kind="flat")
        for bx in (18, 238):
            for by in (20, 108):
                sq_bolt(c, x0 + bx, by, 5.5, 1.8, c.rng.uniform(-0.3, 0.3))
        c.leak(c.box(x0 + 6, 121, x0 + 250, 125), 0.6)
    forge(c)
    return c, dict(dirt=0.6, dirt_color=COLD_DIRT, streaks=0.3, streak_len=40, wear=0.42, scratches=40, hue_jitter=0.015, edge=0.5)


def band_iron_strap():
    """Iron strap: a flat bar with chamfered edges and square bolts every 0.5 m."""
    c = Canvas(W, 48, seed=302, base=IRON_D, gloss=0.3)
    c.P[:] = 1.0
    c.U[:] = rgb(BARE)
    d = c.hband(2, 46)
    c.emboss(d, 2.6, 4.0, "flat")
    iron(c, d, IRON_L, 0.62)
    for i in range(8):
        x = i * 128 + 64
        sq_bolt(c, x, 24, 7.0, 2.2, c.rng.uniform(-0.25, 0.25))
    for x in (0, 512):
        c.vline(x, 2.5, 1.6)
    forge(c, pits=0.4, hammer=0.4)
    return c, dict(dirt=0.6, dirt_color=COLD_DIRT, streaks=0.0, wear=0.5, scratches=30, hue_jitter=0.01, edge=0.5)


def _tiles(c, th, tw, bond=True, pillow=1.4, tone=0.035, y0=0):
    """Glazed white tiles with hairline joints. Returns the joint distance field."""
    joint = None
    rows = (c.h - y0) // th
    for r in range(rows):
        off = (tw // 2) if (bond and r % 2) else 0
        for i in range(c.w // tw):
            x0 = i * tw + off
            d = c.box(x0 + 0.55, y0 + r * th + 0.55, x0 + tw - 0.55, y0 + (r + 1) * th - 0.55, 1.6)
            c.emboss(d, pillow, 3.5, "round")
            col = np.clip(rgb(GLAZE) * (1.0 + c.rng.uniform(-tone, tone)), 0, 1)
            c.paint(d, col, 0.78, coat=0.0)
            joint = d if joint is None else np.minimum(joint, d)
    return joint


def _chips(c, n, edge_pts, rmin=4.0, rmax=10.0):
    """Knocks out of the glaze at tile edges and corners: clean shell-shaped
    chips with black iron showing beneath and a pale rim of unglazed biscuit."""
    nz = c.noise(1.6, seed=41, lo=0.03)
    for _ in range(n):
        x, y = edge_pts[int(c.rng.integers(len(edge_pts)))]
        x += c.rng.uniform(-2, 2)
        y += c.rng.uniform(-2, 2)
        r = c.rng.uniform(rmin, rmax)
        d = c.circle(x, y, r)
        a0 = c.rng.uniform(0, 2 * math.pi)
        for k in range(3):                                   # facets: a chip is angular, not a blob
            an = a0 + k * 2.1 + c.rng.uniform(-0.4, 0.4)
            d = np.maximum(d, c.dx(x) * math.cos(an) + c.dy(y) * math.sin(an) - r * c.rng.uniform(0.35, 0.8))
        d = d + (nz - 0.5) * 1.6
        a = c.cover(d, 0.6)
        rim = c.cover(d - 1.6, 0.7) * (1 - a)
        c.paint_a(rim * 0.8, "#b4b1a6", 0.15)
        c.paint_a(a, IRON_D, 0.22, coat=0.0)
        c.H -= a * 1.5 + rim * 0.5


def band_ceramic():
    """White ceramic: two courses of 0.5 x 0.25 m tiles in running bond."""
    c = Canvas(W, 128, seed=303, base="#63666b", gloss=0.2)
    c.P[:] = 0.0
    c.U[:] = rgb(IRON_D)
    _tiles(c, 64, 128)
    pts = [(i * 128 + o, y) for i in range(8) for o, y in ((0, 3), (0, 61), (64, 67), (64, 125), (30, 64), (100, 1), (100, 127))]
    _chips(c, 9, pts)
    # crazing on a few tiles: faint hairlines
    cr = c.noise(1.0, seed=44, lo=0.08)
    craze = smooth((0.035 - np.abs(cr - 0.5)) / 0.02) * smooth((c.noise(3.0, seed=45) - 0.55) / 0.1)
    c.paint_a(craze * 0.22, "#6f7378", 0.4)
    return c, dict(dirt=0.4, dirt_color="#2c2e33", streaks=0.12, streak_len=30, wear=0.0, scratches=10, edge=0.22,
                   shade=0.45, grunge=0.04, hue_jitter=0.008)


def _crusader_under(c, plate_w=256, rivet_y=None):
    """The Crusader plating that the whitewash covers (relief only + its colour)."""
    c.C[:] = rgb(CR_STEEL)
    for i in range(c.w // plate_w):
        x0 = i * plate_w
        c.plate(x0 + 2, -8, x0 + plate_w - 2, c.h + 8, h=1.6, r=3, bevel=2.5)
        if rivet_y is not None:
            for ry in rivet_y:
                for k in range(plate_w // 32):
                    c.rivet(x0 + 16 + k * 32, ry, 2.8, 1.4)


def _whitewash(c, top, bottom_fn=None, seed=0, ghost=True):
    """Roller-applied whitewash from row `top` down to bottom_fn(c) (ragged, with
    drips). Lanes with lap lines; thin over rivets and plate edges; the old
    oxblood stripe ghosts through as a pink-grey stain."""
    r = c.rng
    thick = np.ones((c.h, c.w), np.float32)
    x = 0.0
    while x < c.w - 30:                                       # roller lanes ~0.23 m wide
        wl = r.uniform(50, 68)
        lane = c.cover(c.vband(x + 2, x + wl - 2), 2.5)
        thick -= lane * r.uniform(0.0, 0.10)
        lap = np.abs(c.dx(x)) - 1.0                           # ridge of paint where two passes overlap
        c.H += 0.45 * c.cover(lap, 1.2) * (0.5 + 0.5 * c.noise(1.6, stretch=(1.0, 12.0), seed=51 + int(x)))
        x += wl
    thick -= 0.10 * (c.noise(1.3, stretch=(0.2, 8.0), seed=52, lo=0.02) - 0.5)       # nap streaks, vertical
    dry = smooth((c.noise(2.2, stretch=(0.6, 2.0), seed=53) - 0.72) / 0.2)            # dry roller: thin patches
    thick -= 0.22 * dry
    b = c.blur(c.H, 2.0)
    thick -= np.clip((c.H - b) * 0.55, 0, 0.5)                # thin over raised rivets and edges
    region = np.ones((c.h, c.w), np.float32)
    if bottom_fn is not None:
        region = c.cover(c.Y - bottom_fn(c), 1.0)
    region *= c.cover(top - c.Y, 1.0)
    a = np.clip(0.80 + 0.2 * (thick - 0.75) / 0.25, 0.35, 1.0) * region
    under = c.C.copy()
    white = np.tile(rgb(WHITE)[None, None], (c.h, c.w, 1))
    if ghost:
        gy0 = c.h * 0.30
        edge_n = (c.noise(1.6, seed=54) - 0.5) * 5.0
        g = c.cover(c.hband(gy0, gy0 + 26) + edge_n, 2.5)
        under = under * (1 - g[..., None]) + rgb(CR_OX) * g[..., None]
        stain = g * (0.10 + 0.10 * c.noise(2.0, stretch=(0.5, 3.0), seed=55))
        white = white * (1 - stain[..., None]) + rgb("#a8473d") * stain[..., None]
        a = a * (1.0 - 0.10 * g)
    c.U = under.copy()
    c.C = c.C * (1 - a[..., None]) + white * a[..., None]
    c.G = c.G * (1 - a) + 0.10 * a
    c.P = np.maximum(c.P * (1 - region), region)
    c.H += region * 0.6                  # the coat has thickness: its edge and drips catch light
    return a * region


def band_whitewash():
    """Whitewash rolled over Crusader steel: lanes, laps, ghosts of the old colour."""
    c = Canvas(W, 128, seed=304, base=CR_STEEL, gloss=0.38)
    _crusader_under(c, rivet_y=(14,))
    _whitewash(c, -4)
    return c, dict(dirt=0.4, dirt_color="#2a2620", streaks=0.22, streak_len=50, wear=0.25, scratches=10, edge=0.18,
                   shade=0.4, grunge=0.05, hue_jitter=0.01)


def band_whitewash_edge():
    """Where the roller stopped: a ragged wet edge and runs over bare Crusader steel."""
    c = Canvas(W, 96, seed=305, base=CR_STEEL, gloss=0.38)
    _crusader_under(c, rivet_y=(80,))
    c.P[:] = 1.0
    c.U[:] = rgb("#8c96a2")

    def edge(cv):
        n = cv.noise(1.8, seed=61)[0]
        e = 40 + 14 * (n - 0.5) * 2
        r = np.random.default_rng(77)
        y = np.tile(e[None, :], (cv.h, 1)).astype(np.float32)
        for _ in range(26):                                   # drips
            x = r.uniform(0, cv.w)
            ln = r.uniform(8, 46)
            wd = r.uniform(1.6, 3.2)
            dxx = np.abs(cv.dx(x))[0]
            y = np.maximum(y, (e + ln * np.clip(1 - (dxx / wd) ** 2, 0, 1))[None, :] * np.ones((cv.h, 1), np.float32))
        return y

    cu, pu = c.U.copy(), c.P.copy()
    a = _whitewash(c, -4, edge, ghost=False)
    # below the edge the steel keeps its own chipping colour
    c.U = np.where((a > 0.2)[..., None], c.U, cu)
    c.P = np.maximum(pu, c.P)
    return c, dict(dirt=0.5, dirt_color="#1a1612", streaks=0.3, streak_len=30, wear=0.5, scratches=20, edge=0.3,
                   shade=0.45, grunge=0.07)


def _glaze_base(h, seed):
    c = Canvas(W, h, seed=seed, base=GLAZE, gloss=0.78)
    c.P[:] = 0.0
    # glaze pools slightly: very soft relief and tone
    n = c.noise(3.0, seed=71)
    c.H += (n - 0.5) * 0.5
    c.C *= (1.0 + 0.025 * (c.noise(2.6, seed=72) - 0.5))[..., None]
    return c


def _columns(c, lines, glyph, pitch, y0, seed, chars=None, depth=0.45, ink=INK, strength=0.93):
    """Four 1 m columns of lettering; the block is 224 px wide in each."""
    for i in range(4):
        n = chars or int(224 / (glyph * 0.84))
        if lines == 1:
            m = text_mask(n, glyph, seed * 17 + i)
            if m.shape[1] > 224:
                m = fit(m, 224)
            x = i * 256 + 16 + (224 - m.shape[1]) // 2
        else:
            m = fit(paragraph_mask(lines, n, glyph, seed * 17 + i, leading=pitch / glyph), 224)
            x = i * 256 + 16
        letter(c, put(c, m, x, y0), ink, depth, strength=strength)


def band_text():
    """Four lines of small lettering on white glaze."""
    c = _glaze_base(96, 306)
    _columns(c, 4, 14, 22, 8, seed=1)
    return c, dict(dirt=0.3, dirt_color="#15161a", streaks=0.0, wear=0.0, scratches=6, edge=0.15, shade=0.4, grunge=0.03,
                   hue_jitter=0.006)


def band_text_fine():
    """Seven lines of fine print."""
    c = _glaze_base(96, 307)
    _columns(c, 7, 9, 13, 4, seed=2, depth=0.3)
    return c, dict(dirt=0.3, dirt_color="#15161a", streaks=0.0, wear=0.0, scratches=6, edge=0.12, shade=0.35, grunge=0.03,
                   hue_jitter=0.006)


def band_text_big():
    """One line of large lettering (a heading; 14 cm letters)."""
    c = _glaze_base(64, 308)
    _columns(c, 1, 36, 0, 14, seed=3, chars=7, depth=0.7)
    return c, dict(dirt=0.3, dirt_color="#15161a", streaks=0.0, wear=0.0, scratches=6, edge=0.2, shade=0.45, grunge=0.03,
                   hue_jitter=0.006)


def band_text1():
    """A single line (label strip)."""
    c = _glaze_base(32, 309)
    _columns(c, 1, 16, 0, 8, seed=4, chars=15)
    return c, dict(dirt=0.3, dirt_color="#15161a", streaks=0.0, wear=0.0, scratches=4, edge=0.15, shade=0.4, grunge=0.03,
                   hue_jitter=0.006)


def _weave(c, pitch=4.0, depth=0.55):
    """Plain weave: warp and weft threads crossing over and under."""
    x, y = c.X / pitch * math.pi, c.Y / pitch * math.pi
    over = np.sign(np.sin(x) * np.sin(y))
    warp = np.abs(np.sin(x)) * (0.5 + 0.5 * over)
    weft = np.abs(np.sin(y)) * (0.5 - 0.5 * over)
    c.H += depth * (warp + weft)
    # slubs: uneven threads
    c.H += 0.25 * (c.noise(1.4, stretch=(0.08, 1.0), seed=81, lo=0.02) - 0.5)
    c.H += 0.25 * (c.noise(1.4, stretch=(1.0, 0.08), seed=82, lo=0.02) - 0.5)
    c.C *= (1.0 + 0.05 * (c.noise(1.6, stretch=(0.1, 1.0), seed=83) - 0.5) + 0.05 * (c.noise(1.6, stretch=(1.0, 0.1), seed=84) - 0.5))[..., None]


def _cloth(h, seed, wrap_y):
    c = Canvas(W, h, wrap_x=True, wrap_y=wrap_y, seed=seed, base=CLOTH, gloss=0.05)
    c.P[:] = 0.0
    _weave(c)
    return c


CLOTH_FIN = dict(dirt=0.25, dirt_color="#4a463c", streaks=0.0, wear=0.0, scratches=0, edge=0.12, shade=0.3, ao=0.5,
                 grunge=0.05, hue_jitter=0.012)


def band_cloth_text():
    """Banner cloth printed with four lines of lettering."""
    c = _cloth(96, 310, False)
    _columns(c, 4, 14, 22, 8, seed=5, depth=0.0, ink="#141416", strength=0.88)
    return c, dict(CLOTH_FIN)


def band_cloth_hem():
    """Folded hem with a line of stitching."""
    c = _cloth(32, 311, False)
    d = c.hband(3, 29)
    c.emboss(d, 1.6, 3.0, "round")
    for y in (8, 24):
        st = np.maximum(np.abs(c.Y - y) - 0.8, np.abs((c.X % 10.0) - 5.0) - 3.2)
        c.emboss(st, 0.7, 1.0, "round")
        c.paint(st, "#b9b6ab", 0.05)
        c.groove(c.Y - y, 3.0, 0.5)
    c.L[:] = 0
    return c, dict(CLOTH_FIN)


def band_rope():
    """Twisted cord (wraps once around a pipe; U along its length)."""
    c = Canvas(W, 32, wrap_x=True, wrap_y=True, seed=312, base=CORD, gloss=0.06)
    p = 16.0
    t = ((c.X + c.Y * (p / 32.0) * 2.0) % p) / p
    strand = np.sin(t * math.pi)
    c.H += 3.0 * strand
    c.H += 0.4 * (c.noise(1.2, stretch=(0.2, 1.0), seed=91, lo=0.03) - 0.5)
    c.C *= (0.9 + 0.1 * strand)[..., None]
    return c, dict(dirt=0.6, dirt_color="#3a352b", streaks=0.0, wear=0.0, scratches=0, edge=0.15, shade=0.35, grunge=0.06)


def _seal_glass(c, seed):
    """Poured sealing-glass: deep red, flow lines, trapped bubbles. Sets colour, gloss and a low glow."""
    c.C[:] = rgb(SEAL)
    c.G[:] = 0.92
    c.P[:] = 0.0
    flow = c.noise(2.6, stretch=(1.0, 0.35), seed=seed)
    fine = c.noise(1.6, seed=seed + 1, lo=0.02)
    depth = smooth(flow * 0.8 + fine * 0.25)
    col = rgb(SEAL_D)[None, None] * (1 - depth[..., None]) + rgb(SEAL_L)[None, None] * depth[..., None]
    c.C = c.C * 0.45 + col * 0.55
    c.H += (flow - 0.5) * 1.6
    c.E = np.maximum(c.E, 0.10 + 0.22 * depth ** 2)
    return depth


def _bubbles(c, n, x0, y0, x1, y1, inside=None):
    for _ in range(n):
        x, y, r = c.rng.uniform(x0, x1), c.rng.uniform(y0, y1), c.rng.uniform(1.2, 3.6)
        if inside is not None and not inside(x, y):
            continue
        d = c.circle(x, y, r)
        c.paint(d, SEAL_D, 0.95, alpha=0.75)
        hl = c.circle(x - r * 0.35, y - r * 0.35, r * 0.3)       # a glint
        c.paint(hl, "#ff9a7a", 1.0, alpha=0.9)
        rim = np.abs(d) - 0.5
        c.paint(rim, SEAL_L, 0.95, alpha=0.6)
        c.H += 0.8 * c.cover(d)


def band_seal_glass():
    c = Canvas(W, 64, wrap_x=True, wrap_y=True, seed=313, base=SEAL, gloss=0.92)
    _seal_glass(c, 5)
    _bubbles(c, 70, 0, 4, W, 60)
    return c, dict(dirt=0.15, dirt_color="#150303", streaks=0.0, wear=0.0, scratches=10, edge=0.5, shade=0.5, grunge=0.1,
                   hue_jitter=0.0)


def band_discs():
    """Square pictures used with explicit UVs (see DISCS):
    seal  - face of an Order seal: poured red glass with the bed the iron bar was pressed into,
            a ring stamped around it (the bar strikes the ring through), pooled rim.
    ember - engine throat: an iron grille of slots over dull red heat.
    boss  - forged round boss with a square nut (hub of the iron-bound seal, lug pins).
    bolt  - one big square bolt head."""
    c = Canvas(W, 192, wrap_x=False, wrap_y=False, seed=314, base=IRON_D, gloss=0.3)
    c.P[:] = 0.0
    forge(c, pits=0.3, hammer=0.3)
    # ---- seal face
    x0, x1 = DISCS["seal"]
    cx, cy, R = (x0 + x1) / 2.0, 96.0, 96.0
    disc = c.circle(cx, cy, R - 1.0)
    sav = (c.C.copy(), c.G.copy(), c.H.copy(), c.E.copy())
    _seal_glass(c, 9)
    m = c.cover(disc, 1.0)
    for arr, old in zip(("C", "G", "H", "E"), sav):
        new = getattr(c, arr)
        mm = m[..., None] if new.ndim == 3 else m
        setattr(c, arr, old * (1 - mm) + new * mm)
    rad = np.hypot(c.X - cx, c.Y - cy)
    # poured dome: thick in the middle, a rolled rim where it met the collar
    c.H += m * 3.0 * np.sqrt(np.clip(1 - (rad / R) ** 2, 0, 1))
    c.emboss(np.abs(rad - (R - 9)) - 5.0, 1.8, 5.0, "round")
    # stamped ring (relief), radius 0.22 m
    ring = np.abs(rad - 56.0) - 4.5
    c.emboss(ring, 2.6, 3.0, "round")
    c.paint(ring, SEAL_L, 0.95, alpha=0.35)
    # the bed of the bar: pressed in while the glass was soft, squeezed up at both sides.
    # The bar lies at +0.5 rad (counter-clockwise seen from the front).
    ang = 0.5
    ux, uy = math.cos(ang), -math.sin(ang)
    across = np.abs((c.X - cx) * (-uy) + (c.Y - cy) * ux)
    bed = np.maximum(across - 16.0, disc)
    lip = np.maximum(np.abs(across - 19.5) - 3.5, disc)
    c.emboss(lip, 2.2, 3.5, "round")
    c.emboss(bed, -3.2, 3.0, "flat")
    c.paint(bed, SEAL_D, 0.9, alpha=0.6)
    c.E *= 1.0 - 0.7 * c.cover(bed)
    c.E = np.where(m > 0.5, np.maximum(c.E, 0.3 * c.cover(ring) + 0.16 * np.clip(1 - rad / R, 0, 1)), c.E)
    _bubbles(c, 34, x0 + 8, 8, x1 - 8, 184, inside=lambda x, y: math.hypot(x - cx, y - cy) < R - 14)
    # ---- ember: slots over heat
    x0, x1 = DISCS["ember"]
    cx = (x0 + x1) / 2.0
    rad = np.hypot(c.X - cx, c.Y - cy)
    disc = c.circle(cx, cy, R - 1.0)
    heat = c.noise(1.8, seed=95)
    slots = None
    for j in range(7):
        y = 24 + j * 24
        half = math.sqrt(max((R - 14) ** 2 - (y - cy) ** 2, 0.0))
        if half < 10:
            continue
        d = c.box(cx - half, y - 6.5, cx + half, y + 6.5, 6.0)
        slots = d if slots is None else np.minimum(slots, d)
    web = np.abs(c.X - cx) - 5.0                                  # a central web bar
    slots = np.maximum(slots, -web)
    bars = np.maximum(-slots, disc)
    c.emboss(bars, 4.0, 3.0, "flat")
    iron(c, bars, IRON, 0.4)
    c.P = np.where(bars < 0, 1.0, c.P)
    glow = np.maximum(slots, disc)
    g = c.cover(glow, 1.0)
    hot = np.clip(0.35 + 0.9 * heat * np.clip(1.15 - rad / R, 0, 1), 0, 1)
    emb = rgb("#3a0a04")[None, None] * (1 - hot[..., None]) + rgb("#ff5a1e")[None, None] * hot[..., None]
    c.C = c.C * (1 - g[..., None]) + emb * g[..., None]
    c.G = c.G * (1 - g) + 0.2 * g
    c.E = np.maximum(c.E, g * (0.25 + 0.75 * hot))
    # ---- boss
    x0, x1 = DISCS["boss"]
    cx = (x0 + x1) / 2.0
    rad = np.hypot(c.X - cx, c.Y - cy)
    d = c.circle(cx, cy, R - 4.0)
    c.emboss(d, 5.0, 14.0, "round")
    iron(c, d, IRON_L, 0.46)
    c.groove(np.abs(rad - 62.0), 3.0, 1.4)
    sq_bolt(c, cx, cy, 34.0, 5.0, 0.2, washer=True)
    c.P = np.where(d < 0, 1.0, c.P)
    c.U[:] = rgb(BARE)
    # ---- bolt
    x0, x1 = DISCS["bolt"]
    bx, by = (x0 + x1) / 2.0, 32.0
    d = c.box(x0 + 3, 3, x1 - 3, 61, 2.0)
    c.emboss(d, 5.0, 5.0, "flat")
    iron(c, d, IRON_L, 0.48)
    c.groove(c.circle(bx, by, 13.0), 2.5, 1.0)
    c.L[:] = 0
    return c, dict(dirt=0.4, dirt_color=COLD_DIRT, streaks=0.0, wear=0.7, scratches=24, edge=0.45, shade=0.5, grunge=0.08,
                   hue_jitter=0.0)


def _plain(seed, col, gloss, coat, h=32, under=BARE, forged=0.0, **kw):
    c = Canvas(W, h, wrap_x=True, wrap_y=True, seed=seed, base=col, gloss=gloss)
    c.P[:] = coat
    c.U[:] = rgb(under)
    if forged:
        forge(c, pits=forged, hammer=forged)
    f = dict(dirt=0.3, dirt_color=COLD_DIRT, streaks=0.0, wear=0.5, shade=0.0, scratches=18, hue_jitter=0.01)
    f.update(kw)
    return c, f


def band_brass():
    """Plain polished brass: faint turning lines, nothing engraved."""
    c = Canvas(W, 32, wrap_x=True, wrap_y=True, seed=320, base=BRASS, gloss=0.93)
    c.P[:] = 0.0
    c.H += 0.25 * (c.noise(1.0, stretch=(0.02, 1.0), seed=96, lo=0.02) - 0.5)
    c.C *= (1.0 + 0.06 * (c.noise(1.2, stretch=(0.02, 1.0), seed=97) - 0.5))[..., None]
    n = c.noise(2.8, seed=98)
    c.paint_a(smooth((n - 0.7) / 0.2) * 0.25, BRASS_D, 0.6)
    return c, dict(dirt=0.2, dirt_color="#2a2010", streaks=0.0, wear=0.0, shade=0.0, scratches=26, edge=0.2, grunge=0.06)


def build_trim():
    ts = TrimSheet(W, 256, pad=8)
    order = [
        ("iron_plate", band_iron_plate), ("iron_strap", band_iron_strap), ("ceramic", band_ceramic),
        ("whitewash", band_whitewash), ("whitewash_edge", band_whitewash_edge),
        ("text", band_text), ("text_fine", band_text_fine), ("text_big", band_text_big), ("text1", band_text1),
        ("cloth_text", band_cloth_text), ("cloth_hem", band_cloth_hem), ("discs", band_discs),
        ("seal_glass", band_seal_glass), ("rope", band_rope), ("brass", band_brass),
    ]
    for name, fn in order:
        c, fin = fn()
        ts.add(name, c, wrap_v=c.wrap_y, **fin)
    for name, (c, fin) in [
        ("iron", _plain(330, IRON, 0.58, 1.0, forged=0.5, wear=0.3)),
        ("iron_dark", _plain(331, IRON_D, 0.3, 1.0, forged=0.4, wear=0.1, scratches=6)),
        ("iron_edge", _plain(332, "#484c54", 0.8, 0.0, forged=0.3, scratches=70, grunge=0.2)),
        ("white", _plain(333, WHITE, 0.10, 1.0, under=CR_STEEL, wear=0.05, scratches=6, grunge=0.05, dirt_color="#2a2620")),
        ("glaze", _plain(334, GLAZE, 0.78, 0.0, scratches=6, grunge=0.03, hue_jitter=0.006)),
        ("cloth", (_cloth(64, 335, True), dict(CLOTH_FIN))),
        ("recess", _plain(336, "#060608", 0.05, 0.0, scratches=0)),
    ]:
        ts.add(name, c, wrap_v=True, **fin)
    maps, meta = ts.build()
    meta["discs"] = {k: [v[0] / W, v[1] / W] for k, v in DISCS.items()}
    meta["text_columns"] = 4
    save(os.path.join(OUT, "od_trim"), maps)
    json.dump(meta, open(os.path.join(OUT, "od_trim.json"), "w"), indent=1)
    print("od_trim", maps[0].shape, "used", meta["used_px"], "bands", len(meta["bands"]))
    return maps


# ---------------------------------------------------------------- tiling materials (2 m x 2 m)
def tile_iron():
    """Black iron hull plating: lapped forged plates, riveted along every lap."""
    c = Canvas(512, 512, True, True, seed=401, base=IRON_D, gloss=0.3)
    c.P[:] = 1.0
    c.U[:] = rgb(BARE)
    rows = [(0, 192, 0), (192, 352, 150), (352, 512, 60)]
    for y0, y1, off in rows:
        for k in range(2):
            x0 = off + k * 256
            col = np.clip(rgb(IRON) * c.rng.uniform(0.88, 1.14), 0, 1)
            c.plate(x0 + 2, y0 + 2, x0 + 254, y1 - 2, h=2.2, r=1.5, bevel=3.0, color=col, gloss=0.6, coat=1, under=BARE, kind="flat")
            for i in range(8):
                c.rivet(x0 + 16 + i * 32, y1 - 13, 3.3, 1.7)
            for yy in np.arange(y0 + 24, y1 - 30, 36):
                c.rivet(x0 + 13, yy, 3.3, 1.7)
            c.leak(c.box(x0 + 4, y1 - 3, x0 + 252, y1), 0.6)
    forge(c, pits=0.6, hammer=0.8)
    # heat blueing: a faint cold tint drifting across the plates
    n = c.noise(3.0, seed=9)
    c.C += (n - 0.5)[..., None] * np.array([-0.006, 0.0, 0.016], np.float32)
    return c, dict(dirt=0.6, dirt_color=COLD_DIRT, streaks=0.3, streak_len=70, wear=0.42, scratches=60, hue_jitter=0.012, edge=0.5)


def tile_ceramic():
    """White ceramic wall: 0.25 m square tiles, stack bond, hairline joints, chips to black."""
    c = Canvas(512, 512, True, True, seed=402, base="#63666b", gloss=0.2)
    c.P[:] = 0.0
    c.U[:] = rgb(IRON_D)
    _tiles(c, 64, 64, bond=False)
    pts = [(i * 64 + o, j * 64 + p) for i in range(8) for j in range(8) for o, p in ((0, 3), (3, 0), (61, 63), (0, 30))]
    _chips(c, 11, pts)
    cr = c.noise(1.0, seed=44, lo=0.08)
    craze = smooth((0.03 - np.abs(cr - 0.5)) / 0.02) * smooth((c.noise(3.0, seed=45) - 0.6) / 0.1)
    c.paint_a(craze * 0.2, "#6f7378", 0.4)
    return c, dict(dirt=0.4, dirt_color="#2c2e33", streaks=0.1, streak_len=40, wear=0.0, scratches=14, edge=0.22,
                   shade=0.45, grunge=0.04, hue_jitter=0.008)


def tile_whitewash():
    """Whitewash over Crusader plating (same recipe as the band, 2 m square)."""
    c = Canvas(512, 512, True, True, seed=403, base=CR_STEEL, gloss=0.38)
    for y0, y1, off in [(0, 170, 0), (170, 342, 128), (342, 512, 40)]:
        for k in range(2):
            x0 = off + k * 256
            c.plate(x0 + 2, y0 + 2, x0 + 254, y1 - 2, h=1.8, r=3, bevel=2.5)
            for i in range(8):
                c.rivet(x0 + 16 + i * 32, y0 + 12, 2.8, 1.4)
                c.rivet(x0 + 16 + i * 32, y1 - 12, 2.8, 1.4)
    c.C[:] = rgb(CR_STEEL)
    _whitewash(c, -8)
    return c, dict(dirt=0.4, dirt_color="#2a2620", streaks=0.25, streak_len=90, wear=0.25, scratches=14, edge=0.18,
                   shade=0.4, grunge=0.05, hue_jitter=0.01)


TILES = {"iron": tile_iron, "ceramic": tile_ceramic, "whitewash": tile_whitewash}


def build_tiles():
    for name, fn in TILES.items():
        c, fin = fn()
        maps = c.finish(**fin)
        save(os.path.join(OUT, "od_" + name), maps)
        print("od_" + name, maps[0].shape)


# ---------------------------------------------------------------- sphere map + parameters
def build_env():
    """Sphere map for the sheen. It is sampled in VIEW space, so it works like a
    matcap: the centre is what a surface facing the camera shows, the rim what a
    grazing surface shows. Black iron has to keep its form in a dark hangar, so:
    a near-black centre, one hard white strip above it (the Order's light is
    harsh, white and overhead), a dimmer second strip, two tall white slabs left
    and right, and a cold rim all round so every edge that turns away glints."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    u, v = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1        # v: -1 top (up), +1 bottom
    r = np.hypot(u, v)
    img = np.zeros((n, n, 3), np.float32)
    img += np.array([0.022, 0.027, 0.036], np.float32)
    up = np.clip(-v, 0, 1)
    img += (up ** 1.5)[..., None] * np.array([0.13, 0.15, 0.19], np.float32)    # pale ceiling
    strip = np.exp(-((v + 0.52) / 0.06) ** 2) * np.clip(1 - (np.abs(u) / 0.5) ** 4, 0, 1)
    img += strip[..., None] * np.array([1.2, 1.22, 1.25], np.float32)           # the hard white strip
    strip2 = np.exp(-((v + 0.27) / 0.03) ** 2) * np.clip(1 - (np.abs(u) / 0.7) ** 6, 0, 1)
    img += strip2[..., None] * np.array([0.26, 0.29, 0.34], np.float32)         # a second, dimmer one
    rim = smooth((r - 0.74) / 0.2)
    rim_w = 0.30 + 0.70 * np.clip(0.55 - v * 0.8, 0, 1)                         # stronger from above
    img += (rim * rim_w)[..., None] * np.array([0.62, 0.72, 0.90], np.float32)  # grazing rim, cold
    side = np.exp(-((np.abs(u) - 0.60) / 0.045) ** 2) * np.exp(-((v + 0.05) / 0.32) ** 2)
    img += side[..., None] * np.array([0.34, 0.37, 0.42], np.float32)           # tall white slabs left and right
    low = np.exp(-((v - 0.5) / 0.10) ** 2) * np.exp(-(u / 0.45) ** 2)
    img += low[..., None] * np.array([0.10, 0.11, 0.13], np.float32)            # a little bounce from the floor
    img *= (r <= 1.02)[..., None]
    img = ndi.gaussian_filter(img, (1.6, 1.6, 0))
    Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "od_env.png"))
    json.dump({
        "od_trim": {"metal": 0.55, "sheen": 1.25},
        "od_iron": {"metal": 0.7, "sheen": 1.9},
        "od_ceramic": {"metal": 0.0, "sheen": 0.7},
        "od_whitewash": {"metal": 0.0, "sheen": 0.3},
    }, open(os.path.join(OUT, "od_materials.json"), "w"), indent=1)
    print("od_env, od_materials")


if __name__ == "__main__":
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
    if only in ("", "trim"):
        build_trim()
    if only in ("", "tiles"):
        build_tiles()
    if only in ("", "env"):
        build_env()
