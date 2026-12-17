"""Hunter texture set (the player's gunship; later the arm cannon and visor).
Claude proposal: graphite under-structure, layered bronze armour plates with
worn bright edges, thin gold trim, cyan energy / glass #4fe3ff. Restrained
paint: one cyan line, a few small stencilled service placards.

    python3 tools/art2/tex_hunter.py [--only trim|tiles|env] [--preview DIR]
writes assets/art2/hunter/hn_trim_{albedo,normal,mask}.png + hn_trim.json,
hn_belly_{albedo,normal,mask}.png (512 tiling heat-tile belly), hn_env.png
(sphere map) and hn_materials.json (shader parameters per material).
Density: 256 px per metre. Trim sheet U = 4 m.

hn_trim.json has two extra keys next to "bands":
  "plates": painted armour plates inside the armor / armor_s bands, as U ranges
            {name: {"band", "u0", "u1", "aspect"}} - a modelled plate maps onto
            one painted plate so painted bevel and wear sit on the real edge.
  "marks":  stencil placards inside the marks band {name: {"u0", "u1", "m": [w, h]}}.
"""
import json, math, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, TrimSheet, rgb, save, smooth

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "art2", "hunter")
os.makedirs(OUT, exist_ok=True)
FONT = "/home/user/dl/fonts/sharetechmono/ShareTechMono-Regular.ttf"   # OFL; used here only, never shipped

# ---------------------------------------------------------------- palette
GRAPH = "#2b2d33"      # graphite (painted under-structure)
GRAPH_D = "#17181c"
GRAPH_L = "#41444c"
BARE = "#8f9298"       # bare alloy under graphite paint
BRONZE = "#74573a"     # armour bronze (dark, brown - not orange)
BRONZE_D = "#4a3826"
BRONZE_L = "#c8a672"   # polished bronze where the patina is worn off
GOLD = "#d9b45c"
GOLD_D = "#7e6026"
CYAN = "#4fe3ff"
SOOT = "#0d0c0b"
RECESS = "#08090b"
BONE = "#d8cdb4"       # stencil paint
WARM = "#ffb56a"       # cabin lamp
W = 1024

PLATES = {}            # filled by the armour bands
MARKS = {}


def graphite(c, d, col=GRAPH, gloss=0.34):
    c.paint(d, col, gloss, coat=1.0, under=BARE)


def bronze(c, d, col=BRONZE, gloss=0.62):
    c.paint(d, col, gloss, coat=1.0, under=BRONZE_L)


def gold(c, d, col=GOLD, gloss=0.9):
    c.paint(d, col, gloss, coat=0.0)


def screw(c, x, y, r=3.0):
    """Flush fastener: a small sunk head with a slot."""
    d = c.circle(x, y, r)
    c.emboss(d, -0.9, 1.6, "round")
    c.paint(d, "#6a6c70", 0.7, coat=0)
    a = c.rng.uniform(0, math.pi)
    c.groove(c.seg(x - math.cos(a) * r * 0.7, y - math.sin(a) * r * 0.7, x + math.cos(a) * r * 0.7, y + math.sin(a) * r * 0.7, 0.0) - 0.4, 1.2, 0.6)
    c.leak(c.circle(x, y + r * 0.6, r * 0.6), 0.5)


def armour_plate(c, x0, y0, x1, y1, tint=1.0, h=2.8, r=8.0):
    """One bronze armour plate standing proud of the graphite."""
    col = np.clip(rgb(BRONZE) * tint, 0, 1)
    d = c.plate(x0, y0, x1, y1, h=h, r=r, bevel=4.5, color=col, gloss=0.62, coat=1, under=BRONZE_L, kind="round")
    # patina: the field is a touch darker and duller than the rim
    c.paint(c.box(x0 + 9, y0 + 9, x1 - 9, y1 - 9, 6), np.clip(col * 0.9, 0, 1), 0.55, alpha=0.7, feather=4.0)
    c.leak(c.box(x0 + 8, y1 - 3, x1 - 8, y1), 0.55)
    return d


def scuffs(c, x0, y0, x1, y1, n=8, col=BRONZE_L, a=(0.1, 0.4)):
    for _ in range(n):
        x, y = c.rng.uniform(x0, x1), c.rng.uniform(y0, y1)
        s = c.seg(x, y, x + c.rng.uniform(8, 50), y + c.rng.uniform(-3, 3), 0.7)
        c.paint(s, col, 0.75, alpha=c.rng.uniform(*a))


# ---------------------------------------------------------------- armour bands
def band_armor():
    """Big armour plates, 1 m tall: A 1.5 m, B 1.0 m, C 1.5 m. Also tiles as a row."""
    H = 256
    c = Canvas(W, H, seed=301, base=GRAPH_D, gloss=0.22)
    spans = [("armor_a", 0, 384), ("armor_b", 384, 640), ("armor_c", 640, 1024)]
    g = 3      # half gap to the next plate
    for i, (name, x0, x1) in enumerate(spans):
        PLATES[name] = {"band": "armor", "kind": "bronze", "u0": x0 / W, "u1": x1 / W, "aspect": (x1 - x0) / H}
        armour_plate(c, x0 + g, g, x1 - g, H - g, tint=(0.97, 1.06, 0.93)[i])
    # A: inset maintenance panel + round port
    d = c.box(40, 46, 250, 210, 10)
    c.seam(d, 2.4, 1.5)
    for sx in (52, 100, 148, 196, 238):
        screw(c, sx, 56)
        screw(c, sx, 200)
    p = c.circle(318, 128, 26)
    c.emboss(p, -1.6, 3, "round")
    c.seam(c.circle(318, 128, 26), 2.0, 1.0)
    c.emboss(c.circle(318, 128, 15), 1.4, 3, "round")
    graphite(c, c.circle(318, 128, 15), GRAPH_L, 0.4)
    for k in range(6):
        a = k * math.pi / 3
        screw(c, 318 + math.cos(a) * 21, 128 + math.sin(a) * 21, 2.2)
    for sx, sy in ((18, 18), (366, 18), (18, 238), (366, 238)):
        screw(c, sx, sy, 3.4)
    # B: cut line and a recessed grab slot
    c.seam(c.seg(398, 150, 626, 104, 0.0) - 0.5, 2.2, 1.3)
    s = c.box(470, 170, 560, 196, 12)
    c.emboss(s, -3.2, 5, "round")
    c.paint(s, RECESS, 0.15, coat=0)
    bar = c.box(478, 180, 552, 186, 3)
    c.emboss(bar, 3.0, 2.5, "round")
    c.paint(bar, "#7c7e84", 0.8, coat=0)
    for sx, sy in ((402, 18), (622, 18), (402, 238), (622, 238), (512, 18), (512, 238)):
        screw(c, sx, sy, 3.4)
    # C: split in two with a louvre set and a bolted doubler patch (a field repair)
    c.vline(840, 2.4, 1.5)
    for k in range(3):
        v = c.box(672, 196 + k * 13, 736, 203 + k * 13, 3)
        c.emboss(v, -2.2, 3, "soft")
        c.paint(v, RECESS, 0.12, coat=0)
        c.leak(v, 0.7)
    pd = c.box(880, 120, 990, 214, 6)
    c.emboss(pd, 1.5, 2.5, "flat")
    bronze(c, pd, np.clip(rgb(BRONZE) * 1.16, 0, 1), 0.66)
    for sx in (890, 916, 942, 968):
        screw(c, sx + 6, 130, 2.4)
        screw(c, sx + 6, 204, 2.4)
    for sy in (155, 180):
        screw(c, 890, sy, 2.4)
        screw(c, 980, sy, 2.4)
    for sx, sy in ((658, 18), (1006, 18), (658, 238), (1006, 238), (826, 18), (854, 18), (826, 238), (854, 238)):
        screw(c, sx, sy, 3.4)
    scuffs(c, 0, 20, W, 236, 26)
    return c, dict(wear=0.72, dirt=0.55, streaks=0.4, streak_len=80, scratches=70, shade=0.42, edge=0.5, grunge=0.14)


def band_armor_s():
    """Small armour plates, 0.5 m tall: D 1.0 m, E 1.5 m, F 1.5 m. Also tiles as a row."""
    H = 128
    c = Canvas(W, H, seed=302, base=GRAPH_D, gloss=0.22)
    spans = [("armor_d", 0, 256), ("armor_e", 256, 640), ("armor_f", 640, 1024)]
    g = 2.5
    for i, (name, x0, x1) in enumerate(spans):
        PLATES[name] = {"band": "armor_s", "kind": "bronze", "u0": x0 / W, "u1": x1 / W, "aspect": (x1 - x0) / H}
        armour_plate(c, x0 + g, g, x1 - g, H - g, tint=(1.04, 0.95, 1.0)[i], h=2.4, r=6)
    for k in range(8):                     # D: screw rows
        screw(c, 20 + k * 31, 16, 2.6)
        screw(c, 20 + k * 31, 112, 2.6)
    c.seam(c.box(60, 40, 196, 90, 6), 2.0, 1.2)
    for k in range(3):                     # E: three cooling slots and a cut line
        v = c.box(548 + k * 24, 44, 562 + k * 24, 86, 4)
        c.emboss(v, -2.4, 3.5, "soft")
        c.paint(v, RECESS, 0.12, coat=0)
    c.seam(c.seg(276, 96, 520, 96, 0.0) - 0.5, 2.0, 1.1)
    for sx in (270, 448, 626):
        screw(c, sx, 16, 2.8)
        screw(c, sx, 112, 2.8)
    c.seam(c.seg(660, 30, 1004, 30, 0.0) - 0.5, 2.0, 1.2)     # F: cut line + ports
    for cx in (720, 800):
        p = c.circle(cx, 78, 13)
        c.emboss(p, -1.4, 2.5, "round")
        graphite(c, c.circle(cx, 78, 8), GRAPH_L, 0.4)
        c.emboss(c.circle(cx, 78, 8), 1.2, 2.5, "round")
    for sx in (654, 832, 1010):
        screw(c, sx, 16, 2.8)
        screw(c, sx, 112, 2.8)
    scuffs(c, 0, 12, W, 116, 18)
    return c, dict(wear=0.75, dirt=0.55, streaks=0.4, streak_len=60, scratches=50, shade=0.42, edge=0.5, grunge=0.14)


# ---------------------------------------------------------------- graphite bands
def band_panel():
    """Graphite skin panels with panel lines, fasteners and two access doors."""
    H = 160
    c = Canvas(W, H, seed=303, base=GRAPH, gloss=0.34)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    xs = [0, 210, 384, 600, 768, 1024]
    for i in range(len(xs) - 1):
        x0, x1 = xs[i], xs[i + 1]
        col = np.clip(rgb(GRAPH) * c.rng.uniform(0.9, 1.12), 0, 1)
        PLATES["panel_" + "abcde"[i]] = {"band": "panel", "kind": "graphite", "u0": x0 / W, "u1": x1 / W, "aspect": (x1 - x0) / H}
        c.plate(x0 + 2.5, 2.5, x1 - 2.5, H - 2.5, h=2.2, r=5, bevel=4.0, color=col, gloss=0.36, coat=1, under=BARE)
        n = max(2, int((x1 - x0) / 48))
        for k in range(n + 1):
            xx = x0 + 12 + k * (x1 - x0 - 24) / n
            screw(c, xx, 11, 2.4)
            screw(c, xx, H - 11, 2.4)
    d = c.box(236, 36, 356, 124, 8)
    c.seam(d, 2.4, 1.6)
    hd = c.box(280, 74, 312, 86, 5)
    c.emboss(hd, -2.4, 4, "round")
    c.paint(hd, RECESS, 0.1, coat=0)
    d2 = c.box(640, 34, 730, 84, 6)
    c.seam(d2, 2.2, 1.4)
    for k in range(4):
        v = c.box(850 + k * 34, 100, 870 + k * 34, 136, 4)
        c.emboss(v, -2.2, 3.5, "soft")
        c.paint(v, RECESS, 0.1, coat=0)
        c.leak(v, 0.6)
    return c, dict(wear=0.5, dirt=0.6, streaks=0.5, streak_len=70, scratches=40, shade=0.4, edge=0.45)


def band_greeble():
    """Open mechanical bay: pipes, manifolds, a junction box and cable runs on dark graphite."""
    H = 96
    c = Canvas(W, H, seed=304, base=RECESS, gloss=0.12)
    c.emboss(c.hband(0, 6), 2.6, 4, "round")
    graphite(c, c.hband(0, 6), GRAPH_L, 0.4)
    c.emboss(c.hband(H - 6, H), 2.6, 4, "round")
    graphite(c, c.hband(H - 6, H), GRAPH_L, 0.4)
    for y, r, col, gl in ((20, 8, "#3a3d45", 0.5), (40, 5, BRONZE_D, 0.6), (80, 8, "#2c2f36", 0.45)):
        d = np.abs(c.Y - y) - r
        c.emboss(d, r * 0.9, r, "round")
        c.paint(d, col, gl, coat=0)
        for k in range(4):
            cl = c.box(60 + k * 256 - 7, y - r - 3, 60 + k * 256 + 7, y + r + 3, 2)
            c.emboss(cl, 2.0, 2, "flat")
            c.paint(cl, "#5c5f66", 0.6, coat=0)
    for bx in (150, 662):
        b = c.box(bx, 49, bx + 96, 69, 4)
        c.emboss(b, 5.0, 3, "flat")
        graphite(c, b, GRAPH, 0.36)
        for k in range(3):
            screw(c, bx + 16 + k * 32, 59, 2.6)
    for bx in (400, 912):
        d = c.circle(bx, 59, 11)
        c.emboss(d, 5.5, 4, "round")
        gold(c, d, GOLD_D, 0.75)
        c.emboss(c.circle(bx, 59, 5), 2.5, 3, "round")
    for k in range(5):                       # cable bundle, sagging
        yy = 55 + k * 3.0 + 4 * np.sin((c.X + k * 9) / W * 2 * math.pi * 3)
        d = np.abs(c.Y - yy) - 1.3
        m = (np.abs(c.dx(280)) < 110) | (np.abs(c.dx(790)) < 110)
        c.H += np.where(m, 2.2 * np.clip(1 - np.abs(c.Y - yy) / 2.0, 0, 1), 0)
        c.paint(np.where(m, d, 9.0), ("#101114", "#3b2a1a", "#16181c", "#101114", "#1d3338")[k], 0.3)
    return c, dict(wear=0.4, dirt=0.9, streaks=0.3, scratches=10, shade=0.5, ao=1.2, edge=0.45)


def band_vent():
    H = 48
    c = Canvas(W, H, seed=305, base=GRAPH, gloss=0.34)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for i in range(8):
        x0 = i * 128
        f = c.box(x0 + 4, 3, x0 + 124, H - 3, 5)
        c.emboss(f, 1.6, 2.5, "flat")
        o = c.box(x0 + 12, 8, x0 + 116, H - 8, 3)
        c.emboss(o, -4.0, 2.5, "flat")
        c.paint(o, RECESS, 0.1, coat=0)
        for k in range(3):
            yy = 13.5 + k * 10.5
            sl = np.maximum(np.abs(c.dx(x0 + 64)) - 50, np.abs(c.Y - yy) - 3.2)
            c.H += np.where(sl < 0, 3.6 * np.clip((c.Y - (yy - 3.2)) / 6.4, 0, 1), 0)
            c.paint(sl, GRAPH_L, 0.4, coat=1, under=BARE)
        c.leak(o, 0.8)
    return c, dict(wear=0.6, dirt=0.8, streaks=0.5, streak_len=30, scratches=10, ao=1.1)


# ---------------------------------------------------------------- engine bands
def band_nozzle():
    """Nozzle petal skin: bronze leaves, heat-stained and sooted toward the exit (bottom of the band)."""
    H = 128
    c = Canvas(W, H, seed=306, base=GRAPH_D, gloss=0.2)
    for i in range(8):
        x0 = i * 128
        armour_plate(c, x0 + 2, 3, x0 + 126, H - 2, tint=c.rng.uniform(0.92, 1.06), h=2.4, r=5)
        screw(c, x0 + 14, 14, 2.6)
        screw(c, x0 + 114, 14, 2.6)
        c.vline(x0 + 64, 1.6, 0.8)
    c.hline(34, 2.2, 1.2)
    t = smooth((c.Y - 40) / 80.0)                      # heat: straw -> brown -> soot
    c.C = c.C * (1 - 0.55 * t[..., None]) + rgb("#2a1c14") * (0.55 * t[..., None])
    n = c.noise(2.0, stretch=(6.0, 1.0), seed=3)
    t2 = smooth((c.Y - 86 - 30 * (n - 0.5)) / 26.0)
    c.paint_a(t2 * 0.9, SOOT, 0.12)
    c.P *= (1 - t2)
    return c, dict(wear=0.7, dirt=0.7, streaks=0.2, scratches=30, shade=0.42, edge=0.5)


def band_nozzle_in():
    """Inner liner: heat-blued ribbed steel under soot (bright enough to catch a rim light inside the nozzle)."""
    H = 48
    c = Canvas(W, H, seed=307, base="#2a2422", gloss=0.34)
    rib = np.abs((c.X % 32.0) - 16.0) - 5.0
    c.emboss(rib, 2.2, 4, "round")
    c.paint(rib, "#6b5a4c", 0.55)
    c.paint(np.abs((c.X % 32.0) - 16.0) - 1.5, "#8d7c6a", 0.45)
    c.hline(10, 3, 1.6)
    c.hline(36, 3, 1.6)
    n = c.noise(1.8, stretch=(1.0, 4.0), seed=4)
    c.C *= (0.82 + 0.3 * n)[..., None]
    return c, dict(wear=0.1, dirt=0.6, streaks=0.0, scratches=0, shade=0.4, ao=1.0, edge=0.35)


def band_coil():
    """Energy coil: gold windings wound diagonally over a cyan-lit core (echo of the arm cannon coil)."""
    H = 32
    c = Canvas(W, H, seed=308, base="#0a1418", gloss=0.2)
    core = c.hband(5, H - 5)
    c.paint(core, CYAN, 0.3)
    c.glow(core, 0.9, 1.5)
    u = (c.X + c.Y * 0.9) % 16.0
    wind = np.maximum(np.abs(u - 8.0) - 3.4, np.abs(c.Y - H / 2.0) - (H / 2.0 - 3.0))
    c.emboss(wind, 3.0, 3.0, "round")
    gold(c, wind, "#5b4326", 0.75)
    c.E *= (1.0 - c.cover(wind, 1.0))
    for y0, y1 in ((0, 4), (H - 4, H)):
        c.emboss(c.hband(y0, y1), 2.4, 2.5, "round")
        graphite(c, c.hband(y0, y1), GRAPH_L, 0.4)
    return c, dict(wear=0.2, dirt=0.4, streaks=0.0, scratches=0, shade=0.5, edge=0.5)


def band_slit():
    """The cyan light line: a thin glowing strip let into a graphite channel."""
    H = 32
    c = Canvas(W, H, seed=309, base=GRAPH, gloss=0.34)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    ch = c.hband(8, H - 8)
    c.emboss(ch, -2.6, 3.0, "flat")
    c.paint(ch, RECESS, 0.2, coat=0)
    line = c.hband(12.5, H - 12.5)
    c.emboss(line, 1.2, 2.0, "round")
    c.paint(line, CYAN, 0.9, coat=0)
    c.glow(line, 1.0, 1.2)
    for k in range(8):                      # mounting clips
        cl = c.box(k * 128 + 60, 6, k * 128 + 68, H - 6, 1.5)
        c.emboss(cl, 2.2, 1.5, "flat")
        c.paint(cl, GRAPH_L, 0.4, coat=0)
        c.E *= (1.0 - c.cover(cl, 0.8))
    return c, dict(wear=0.4, dirt=0.3, streaks=0.0, scratches=5, shade=0.4)


def band_gold():
    H = 24
    c = Canvas(W, H, seed=310, base=GOLD_D, gloss=0.85)
    d = c.hband(2, H - 2)
    c.emboss(d, 3.0, 5.0, "round")
    gold(c, d, GOLD, 0.92)
    for k in range(16):
        c.vline(k * 64 + 32, 1.6, 0.9)
    n = c.noise(2.4, seed=5)
    c.C *= (0.86 + 0.24 * n)[..., None]
    return c, dict(wear=0.0, dirt=0.5, streaks=0.2, streak_len=10, scratches=30, shade=0.45, edge=0.55, hue_jitter=0.02)


def band_tread():
    """One ramp tread strip (0.375 m of walking length): bars across, worn bright, bronze edge rails."""
    H = 96
    c = Canvas(W, H, seed=311, base=GRAPH_D, gloss=0.25)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    c.plate(1.5, 2, W - 1.5, H - 2, h=1.6, r=2, bevel=2.2, color=GRAPH, gloss=0.34, coat=1, under=BARE)
    for k in range(5):
        yy = 16 + k * 16
        for j in range(16):
            x0 = j * 64 + (8 if k % 2 else 24)
            b = c.box(x0, yy - 3.2, x0 + 40, yy + 3.2, 3)
            c.emboss(b, 2.6, 2.4, "round")
            c.paint(b, "#383b42", 0.45, coat=1, under="#6c6f76")
    for k in range(8):
        screw(c, k * 128 + 6, 7, 2.2)
        screw(c, k * 128 + 6, H - 7, 2.2)
    return c, dict(wear=0.6, dirt=0.9, streaks=0.0, scratches=60, shade=0.35, light=(-0.3, 0.4, 0.85), grunge=0.2, edge=0.3)


def _pipe(seed, h, base, gloss):
    c = Canvas(W, h, seed=seed, base=base, gloss=gloss)
    t = (c.Y / h - 0.5) * 2.0
    c.H += (h / 3.0) * np.sqrt(np.clip(1 - t * t, 0, 1))
    return c


def band_strut():
    """Landing-gear leg sleeve (wraps around the leg): graphite with clamp collars and a data band."""
    c = _pipe(312, 48, GRAPH, 0.4)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for k in range(8):
        cl = c.vband(k * 128 + 20, k * 128 + 36)
        c.emboss(cl, 2.4, 2.5, "flat")
        c.paint(cl, (BRONZE if k % 2 else GRAPH_L), 0.6, coat=1, under=BRONZE_L)
        c.leak(cl, 0.5)
    c.hline(24, 1.4, 0.7)
    return c, dict(wear=0.8, dirt=0.7, streaks=0.3, streak_len=20, scratches=30, shade=0.4, light=(0.0, 0.55, 0.8), edge=0.5)


def band_piston():
    """Polished piston rod."""
    c = _pipe(313, 24, "#b9bcc2", 0.95)
    n = c.noise(1.2, stretch=(30.0, 1.0), seed=2)
    c.C *= (0.9 + 0.2 * n)[..., None]
    for k in range(4):
        d = c.vband(k * 256 + 4, k * 256 + 14)
        c.emboss(d, 1.6, 2, "flat")
        c.paint(d, "#3a3c42", 0.5)
    return c, dict(wear=0.0, dirt=0.25, streaks=0.2, streak_len=8, scratches=20, shade=0.6, light=(0.0, 0.6, 0.75), edge=0.5)


def band_hose():
    """Braided hydraulic hose with a ferrule every metre."""
    c = _pipe(314, 24, "#15161a", 0.3)
    u = (c.X + c.Y * 1.2) % 8.0
    v = (c.X - c.Y * 1.2) % 8.0
    br = np.minimum(np.abs(u - 4.0), np.abs(v - 4.0)) - 1.1
    c.emboss(br, 1.0, 1.2, "round")
    c.paint(br, "#2a2c33", 0.45)
    for k in range(4):
        d = c.vband(k * 256 + 100, k * 256 + 122)
        c.emboss(d, 2.2, 2, "flat")
        gold(c, d, GOLD_D, 0.8)
    return c, dict(wear=0.0, dirt=0.5, streaks=0.0, scratches=0, shade=0.55, light=(0.0, 0.6, 0.75), edge=0.4)


# ---------------------------------------------------------------- glass, marks, paint line
def band_glass():
    """Canopy / sensor glass: deep teal, glossy, faint cyan instrument light from inside."""
    H = 64
    c = Canvas(W, H, seed=315, base="#06181d", gloss=1.0)
    n = c.noise(3.0, stretch=(3.0, 1.0), seed=6)
    c.C += (rgb("#0f4a58") * (0.35 + 0.65 * n)[..., None]) * 0.7
    t = np.clip(1.0 - c.Y / H, 0, 1)
    c.C += (rgb("#1d6e80") * (t ** 2.2)[..., None]) * 0.55            # sky-side gradient
    for k in range(32):                                                # dim instrument rows inside
        x = k * 32 + 9
        d = c.box(x, 40, x + 14, 43, 1)
        if c.rng.random() < 0.6:
            c.paint(d, CYAN, alpha=0.55)
            c.glow(d, 0.5, 1.2)
    c.E = np.maximum(c.E, 0.10 * n)
    fr = np.minimum(c.hband(0, 3), c.hband(H - 3, H))
    c.emboss(fr, 2.0, 2.5, "round")
    gold(c, fr, GOLD_D, 0.8)
    c.E *= (1.0 - c.cover(fr))
    return c, dict(wear=0.0, dirt=0.15, streaks=0.1, scratches=14, shade=0.2, edge=0.3, grunge=0.05)


def band_marks():
    """Stencil placards (graphite plaques with bone lettering) on bronze. Used as single quads by U range."""
    H = 64
    c = Canvas(W, H, seed=316, base=BRONZE, gloss=0.6)
    c.P[:] = 1
    c.U[:] = rgb(BRONZE_L)
    items = [("hull_no", 0, 224, "HX-7", 46, 0), ("no_step", 224, 416, "NO STEP", 26, 0), ("lift", 416, 576, "LIFT", 26, 1),
             ("coolant", 576, 800, "COOLANT 2", 24, 0), ("tally", 800, 1024, "", 0, 2)]
    for name, x0, x1, txt, size, extra in items:
        MARKS[name] = {"u0": x0 / W, "u1": x1 / W, "m": [(x1 - x0) / 256.0, H / 256.0]}
        d = c.box(x0 + 3, 3, x1 - 3, H - 3, 5)
        c.emboss(d, 1.5, 2.2, "flat")
        c.paint(d, GRAPH, 0.36, coat=1, under=BARE)
        rim = np.abs(c.box(x0 + 8, 8, x1 - 8, H - 8, 3)) - 0.9
        c.paint(rim, GOLD_D, 0.7, alpha=0.8)
        for sx in (x0 + 9, x1 - 9):
            pass
        tx0 = x0 + (36 if extra == 1 else 0)
        if txt:
            a = c.text(txt, FONT, size, (tx0 + x1) / 2.0, H / 2.0 + 1)
            wornn = 0.55 + 0.45 * smooth((c.noise(1.6, seed=40 + x0) - 0.25) / 0.3)
            c.paint_a(a * wornn, BONE, 0.4)
        if extra == 1:                      # lift-point triangle
            tri = np.maximum(np.maximum(-(c.Y - 20), (c.Y - 20) * 0.5 + np.abs(c.dx(x0 + 34)) - 12), c.Y - 44)
            c.paint(tri, BONE, 0.4, alpha=0.9)
        if extra == 2:                      # tally: groups of five scratched strokes
            r = c.rng
            for gi in range(4):
                gx = x0 + 26 + gi * 46
                nst = 5 if gi < 3 else 3
                for s in range(min(nst, 4)):
                    xx = gx + s * 7 + r.uniform(-0.8, 0.8)
                    d2 = c.seg(xx, 16 + r.uniform(-2, 2), xx + r.uniform(-1.5, 1.5), 48 + r.uniform(-2, 2), 0.9)
                    c.paint(d2, BONE, 0.5, alpha=0.9)
                if nst == 5:
                    d2 = c.seg(gx - 5, 42, gx + 27, 22, 0.9)
                    c.paint(d2, BONE, 0.5, alpha=0.9)
    return c, dict(wear=0.35, dirt=0.4, streaks=0.25, streak_len=20, scratches=20, shade=0.4, edge=0.4)


def band_pinline():
    """Bronze strip with the one thin painted cyan line (chipped)."""
    H = 32
    c = Canvas(W, H, seed=317, base=BRONZE, gloss=0.6)
    c.P[:] = 1
    c.U[:] = rgb(BRONZE_L)
    ln = c.hband(12, 20)
    c.paint(ln, "#3cc4dc", 0.55, coat=1, under=BRONZE_L)
    chip = smooth((c.noise(1.5, seed=8, lo=0.03) - 0.72) / 0.05)
    c.paint_a(chip * c.cover(ln), BRONZE, 0.6)
    for k in range(4):
        c.vline(k * 256 + 128, 1.6, 0.8)
    return c, dict(wear=0.5, dirt=0.4, streaks=0.2, scratches=30, shade=0.4, edge=0.4)


def band_cabin():
    """Alcove walls, painted as if lit by the warm cabin lamp (low emission so the recess reads in a dark hangar).
    Top 44 px: conduit run with tell-tale lights. Bottom 84 px: a row of locker doors, 0.5 m each."""
    H = 128
    WALL, WALL_L = "#2d2521", "#42352d"
    c = Canvas(W, H, seed=318, base="#221b17", gloss=0.25)
    c.P[:] = 1
    c.U[:] = rgb("#8a7a66")
    # conduit run
    c.plate(1, 1, W - 1, 42, h=1.2, r=2, bevel=2, color=WALL, gloss=0.3, coat=1, under="#8a7a66")
    for y, r, col in ((12, 5, "#5a4a3c"), (27, 7, "#2e2925")):
        d = np.abs(c.Y - y) - r
        c.emboss(d, r * 0.9, r, "round")
        c.paint(d, col, 0.5, coat=0)
        for k in range(8):
            cl = c.box(k * 128 + 40, y - r - 2, k * 128 + 50, y + r + 2, 1.5)
            c.emboss(cl, 1.8, 1.5, "flat")
            c.paint(cl, BRONZE_D, 0.6, coat=0)
    lights = []
    for k in range(8):
        for j in range(3):
            x = k * 128 + 84 + j * 11
            d = c.circle(x, 27, 2.6)
            on = c.rng.random() < 0.55
            c.paint(d, (WARM if j < 2 else CYAN) if on else "#1a1512", 0.8, coat=0)
            if on:
                lights.append(d)
    # lockers
    for i in range(8):
        x0 = i * 128
        col = np.clip(rgb(WALL_L if i % 4 != 2 else "#57412d") * c.rng.uniform(0.9, 1.08), 0, 1)
        c.plate(x0 + 3, 47, x0 + 125, H - 3, h=2.2, r=5, bevel=3.5, color=col, gloss=0.4, coat=1, under="#8a7a66")
        hd = c.box(x0 + 96, 80, x0 + 110, 96, 3)
        c.emboss(hd, -2.2, 3, "round")
        c.paint(hd, "#15110f", 0.2, coat=0)
        lab = c.box(x0 + 20, 58, x0 + 46, 64, 1.5)
        c.paint(lab, "#9c8a6c", 0.4, coat=0, alpha=0.6)
        for k in range(3):
            v = c.box(x0 + 22 + k * 12, 108, x0 + 30 + k * 12, 116, 2)
            c.emboss(v, -1.6, 2, "soft")
            c.paint(v, "#15110f", 0.2, coat=0)
        screw(c, x0 + 12, 55, 2.2)
        screw(c, x0 + 116, 120, 2.2)
    PLATES["cabin_door"] = {"band": "cabin", "kind": "cabin", "u0": 256 / W, "u1": 384 / W, "aspect": 128 / 84.0, "vf": [44 / 128.0, 1.0]}
    lit = 0.26 * (1.0 - 0.35 * c.Y / H)        # the lamp is high: walls are brighter toward the top
    c.E[:] = lit
    for d in lights:
        c.glow(d, 1.0, 1.5)
    return c, dict(wear=0.4, dirt=0.5, streaks=0.3, streak_len=30, scratches=25, shade=0.45, edge=0.45)


def _plain(seed, col, gloss, coat=1, h=32, under=BARE, emit=0.0, **kw):
    c = Canvas(W, h, wrap_x=True, wrap_y=True, seed=seed, base=col, gloss=gloss)
    c.P[:] = coat
    c.U[:] = rgb(under)
    if emit:
        c.E[:] = emit
    fin = dict(wear=0.45, dirt=0.3, streaks=0.0, scratches=18, shade=0.3, grunge=0.12)
    fin.update(kw)
    return c, fin


def build_trim():
    ts = TrimSheet(W)
    for name, fn in (("armor", band_armor), ("armor_s", band_armor_s), ("panel", band_panel), ("greeble", band_greeble),
                     ("vent", band_vent), ("nozzle", band_nozzle), ("nozzle_in", band_nozzle_in), ("coil", band_coil),
                     ("slit", band_slit), ("gold", band_gold), ("tread", band_tread), ("strut", band_strut),
                     ("piston", band_piston), ("hose", band_hose), ("glass", band_glass), ("marks", band_marks),
                     ("pinline", band_pinline), ("cabin", band_cabin)):
        c, fin = fn()
        ts.add(name, c, wrap_v=name in ("strut", "piston", "hose"), **fin)
    for name, args in (("bronze", (401, BRONZE, 0.6, 1, 32, BRONZE_L)), ("bronze_d", (402, BRONZE_D, 0.5, 1, 16, BRONZE_L)),
                       ("graphite", (403, GRAPH, 0.34, 1, 32, BARE)), ("dark", (404, RECESS, 0.1, 0, 16, BARE)),
                       ("soot", (405, SOOT, 0.08, 0, 16, BARE)), ("edge", (406, "#a4875c", 0.62, 0, 16, BARE)),
                       ("rubber", (408, "#101113", 0.15, 0, 16, BARE))):
        c, fin = _plain(*args)
        ts.add(name, c, wrap_v=True, **fin)
    c, fin = _plain(407, WARM, 0.2, 0, 16, BARE, emit=1.0, wear=0.0, scratches=0, grunge=0.04, dirt=0.0)
    ts.add("warm", c, wrap_v=True, **fin)
    maps, meta = ts.build(2048)
    meta["plates"] = PLATES
    meta["marks"] = MARKS
    save(os.path.join(OUT, "hn_trim"), maps)
    json.dump(meta, open(os.path.join(OUT, "hn_trim.json"), "w"), indent=1)
    print("hn_trim", maps[0].shape, "bands", len(meta["bands"]), "used", meta["used_px"])
    return maps


# ---------------------------------------------------------------- tiling material
def tile_belly():
    """Belly heat tiles: staggered dark ceramic bricks, some replaced, scorched along the flow."""
    c = Canvas(512, 512, True, True, seed=320, base=RECESS, gloss=0.1)
    c.P[:] = 0
    r = c.rng
    th, tw = 64, 128
    for j in range(8):
        off = (j % 2) * 64
        for i in range(4):
            x0, y0 = i * tw + off, j * th
            v = r.uniform(0.82, 1.12)
            col = np.clip(rgb("#24262b") * v, 0, 1)
            if r.random() < 0.12:
                col = rgb("#3a3d45")             # a newer replacement tile
            if r.random() < 0.06:
                col = rgb("#3b2c20")             # a bronze-primed one
            d = c.box(x0 + 2, y0 + 2, x0 + tw - 2, y0 + th - 2, 4)
            c.emboss(d, 2.0, 3.0, "round")
            c.paint(d, col, 0.22 + 0.1 * r.random(), coat=1, under="#55585f")
            c.P = np.maximum(c.P, c.cover(d))
    n = c.noise(2.2, stretch=(1.0, 8.0), seed=9)       # scorch streaks along V (the ship's length)
    s = smooth((n - 0.45) / 0.35)
    c.C = c.C * (1 - 0.6 * s[..., None]) + rgb(SOOT) * (0.6 * s[..., None])
    c.G *= (1 - 0.6 * s)
    return c, dict(wear=0.5, dirt=0.9, streaks=0.0, scratches=40, shade=0.4, ao=1.1, edge=0.3, grunge=0.18)


def build_tiles():
    c, fin = tile_belly()
    maps = c.finish(**fin)
    save(os.path.join(OUT, "hn_belly"), maps)
    print("hn_belly", maps[0].shape)


# ---------------------------------------------------------------- environment sphere map + params
def build_env():
    """Sphere map for the sheen: a dark hangar - cold strip lights overhead, a low warm glow, a floor bounce."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    u, v = (x + 0.5) / n * 2 - 1, 1 - (y + 0.5) / n * 2
    img = np.zeros((n, n, 3), np.float32) + rgb("#04060a")
    img += rgb("#0b1826") * np.clip(v * 0.5 + 0.5, 0, 1)[..., None] ** 1.5 * 0.8
    for cx in (-0.42, 0.0, 0.42):                                  # overhead strip lights
        g = np.exp(-(((u - cx) / 0.045) ** 2)) * np.exp(-(((v - 0.52) / 0.2) ** 2))
        img += rgb("#bfe6ff") * g[..., None] * 1.15
    g = np.exp(-(((u + 0.62) / 0.22) ** 2 + ((v + 0.18) / 0.12) ** 2))   # warm work lamp, low left
    img += rgb("#ffb46a") * g[..., None] * 0.8
    g = np.exp(-(((u - 0.66) / 0.1) ** 2 + ((v - 0.05) / 0.3) ** 2))     # cool doorway, right
    img += rgb("#4fa8c8") * g[..., None] * 0.45
    img += rgb("#1a1510") * np.clip(-v, 0, 1)[..., None] * 0.6            # floor bounce
    r = np.sqrt(u * u + v * v)
    img *= np.clip(1.15 - 0.35 * r, 0, 1)[..., None]
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "hn_env.png"))
    json.dump({"hn_trim": {"metal": 0.62, "sheen": 0.9},
               "hn_belly": {"metal": 0.2, "sheen": 0.3}},
              open(os.path.join(OUT, "hn_materials.json"), "w"), indent=1)
    print("hn_env, hn_materials.json")


if __name__ == "__main__":
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
    maps = None
    if only in ("", "trim"):
        maps = build_trim()
    if only in ("", "tiles"):
        build_tiles()
    if only in ("", "env"):
        build_env()
    if "--preview" in sys.argv:
        pd = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(pd, exist_ok=True)
        a = Image.open(os.path.join(OUT, "hn_trim_albedo.png"))
        a.crop((0, 0, 1024, 1024)).save(os.path.join(pd, "trim_top.png"))
        a.crop((0, 1024, 1024, 2048)).save(os.path.join(pd, "trim_bottom.png"))
        Image.open(os.path.join(OUT, "hn_belly_albedo.png")).save(os.path.join(pd, "belly.png"))
