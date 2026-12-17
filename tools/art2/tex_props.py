"""Crusader prop sheet (supply crate): a small trim sheet of its own so a crate
is one material and one draw call.

    python3 tools/art2/tex_props.py [--preview DIR]
writes assets/art2/crusader/cr_props_{albedo,normal,mask}.png + cr_props.json
(same layout as cr_trim.json: bands tile along U, here U = 2 m, 256 px/m).

CLAUDE PROPOSAL look: a light bone-enamel case in a thin steel frame, oxblood
stencil numbers, a small Lit Door mark, brass latches. Thinner and paler than
the room's containers, so it reads as the thing you can break.

Bands: crate_side (two 1 m panels: "07" and "12"), crate_lid (two 1 m lid
panels), crate_rim (lid edge), crate_frame, crate_cast (corner castings, 12.5 cm
tile), crate_latch (12.5 cm tile), crate_strap, crate_brass, crate_grip,
crate_dark, crate_slope. APPEND-ONLY once shipped.
"""
import json, math, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, TrimSheet, rgb, save

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "art2", "crusader")
FONT = os.environ.get("ART2_STENCIL_FONT", "/home/user/dl/fonts/sairastencilone/SairaStencilOne-Regular.ttf")

STEEL, STEEL_D, STEEL_L, BARE = "#2c3644", "#1c232d", "#3d4a5a", "#8c96a2"
IVORY, IVORY_D, OX = "#d4cab2", "#b5a98f", "#7a211c"
BRASS, BRASS_D, BRASS_L = "#b28a3c", "#6f5424", "#e6c877"
RECESS, RUBBER = "#0b0d12", "#141518"
UNDER = "#59606a"
W = 512


def enamel(c, d, col=IVORY, gloss=0.5):
    c.paint(d, col, gloss, coat=1.0, under=UNDER)


def steel(c, d, col=STEEL, gloss=0.38):
    c.paint(d, col, gloss, coat=1.0, under=BARE)


def lit_door_mark(c, cx, cy, s=1.0, col=OX):
    """The Crusaders' emblem, small, as a one-colour stencil: a tall pointed
    doorway (the opening left bare), rays off its head, light fanning out below."""
    d = c.arch(cx, cy + 16 * s, 17 * s, 20 * s, 15 * s)

    def put(dd):
        c.paint(dd, col, 0.35, coat=1, under=UNDER)
    put(np.abs(d - 2.6 * s) - 1.7 * s)
    for deg in (-40, 0, 40):
        dx, dy = math.sin(math.radians(deg)), -math.cos(math.radians(deg))
        ox, oy = cx, cy - 6 * s
        r0, r1 = 20 * s, (29 if deg == 0 else 26) * s
        put(c.seg(ox + dx * r0, oy + dy * r0, ox + dx * r1, oy + dy * r1, 1.3 * s))
    put(c.box(cx - 17 * s, cy + 18.5 * s, cx + 17 * s, cy + 21.5 * s, 1.0))      # the threshold
    for k in (-2, -1, 0, 1, 2):          # light on the floor in front of the door
        put(c.seg(cx + k * 5.0 * s, cy + 25 * s, cx + k * 10.5 * s, cy + 37 * s, 1.3 * s))


def band_side():
    """Side panels: pressed bone enamel, three ribs, an oxblood number."""
    H = 176
    c = Canvas(W, H, seed=301, base="#3a424e", gloss=0.3)
    for i, num in enumerate(("07", "12")):
        x0 = i * 256
        d = c.plate(x0 + 4, 4, x0 + 252, H - 4, h=2.0, r=7, bevel=4, color=IVORY if i == 0 else "#cfc4ab", gloss=0.5, coat=1, under=UNDER)
        c.seam(c.box(x0 + 13, 13, x0 + 243, H - 13, 5), 2.0, 1.0)
        for j in range(3):                                   # pressed ribs low on the panel
            c.emboss(c.box(x0 + 26, 104 + j * 20, x0 + 230, 115 + j * 20, 5), 1.7, 4, "round")
        c.paint(c.box(x0 + 22, 90, x0 + 234, 93.5), OX, 0.4, coat=1, under=UNDER)       # heraldic line
        tx = x0 + (72 if i == 0 else 178)
        t = c.text(num, FONT, 78, tx, 50, anchor="mm")
        c.paint_a(t * 0.97, OX, 0.35, 1.0, UNDER)
        lit_door_mark(c, x0 + (196 if i == 0 else 58), 40, 1.0)
        if i == 1:                                           # a brass data plate
            p = c.plate(x0 + 96, 24, x0 + 136, 46, h=1.4, r=2, bevel=1.5, color=BRASS, gloss=0.8, coat=0)
            for yy in (31, 36, 41):
                c.hline(0, 0, 0) if False else c.paint(c.box(x0 + 101, yy - 0.7, x0 + 131, yy + 0.7), BRASS_D, 0.5)
            for bx in (99, 133):
                c.rivet(x0 + bx, 27, 1.4, 0.8)
        for bx, by in ((20, 20), (236, 20), (20, H - 20), (236, H - 20)):
            c.rivet(x0 + bx, by, 3.2, 1.5, color=BARE, gloss=0.7)
        for _ in range(14):                                  # handling scuffs
            x, y = c.rng.uniform(x0 + 20, x0 + 236), c.rng.uniform(96, H - 14)
            s = c.seg(x, y, x + c.rng.uniform(8, 50), y + c.rng.uniform(-3, 3), 0.8)
            c.paint(s, "#6b6557", 0.3, alpha=c.rng.uniform(0.2, 0.55))
    return c, dict(dirt=0.6, streaks=0.5, streak_len=34, wear=0.72, scratches=70, grunge=0.14)


def band_lid():
    """Lid top: pressed field, an oxblood band down the middle, two hinge straps."""
    H = 224
    c = Canvas(W, H, seed=302, base="#3a424e", gloss=0.3)
    for i in range(2):
        x0 = i * 256
        c.plate(x0 + 4, 4, x0 + 252, H - 4, h=2.0, r=8, bevel=4, color=IVORY, gloss=0.5, coat=1, under=UNDER)
        c.seam(c.box(x0 + 14, 14, x0 + 242, H - 14, 6), 2.0, 1.0)
        band = c.box(x0 + 4, 96, x0 + 252, 128, 1)
        c.emboss(band, 1.2, 3, "round")
        c.paint(band, OX, 0.42, coat=1, under=UNDER)
        c.paint(np.abs(c.box(x0 + 4, 92, x0 + 252, 132, 1)) - 1.2, BRASS, 0.8, coat=0)
        for (ya, yb) in ((30, 78), (146, 194)):              # pressed ribs either side
            for j in range(4):
                c.emboss(c.box(x0 + 34 + j * 50, ya, x0 + 62 + j * 50, yb, 6), 1.6, 4, "round")
        t = c.text("07" if i == 0 else "12", FONT, 30, x0 + 128, 113, anchor="mm")
        c.paint_a(t * 0.95, IVORY, 0.4, 1.0, UNDER)
        for bx, by in ((22, 22), (234, 22), (22, H - 22), (234, H - 22)):
            c.bolt(x0 + bx, by, 4.0, 1.5)
    return c, dict(dirt=0.6, streaks=0.0, wear=0.8, scratches=90, dust=0.0, grunge=0.14)


def band_rim():
    """Lid edge: steel lip above, bone enamel skirt, oxblood line, rivets."""
    c = Canvas(W, 64, seed=303, base=IVORY, gloss=0.5)
    c.P[:] = 1
    c.U[:] = rgb(UNDER)
    d = c.hband(0, 16)
    c.emboss(d, 2.2, 3, "round")
    steel(c, d, STEEL_L)
    c.hline(18, 2.0, 1.2)
    c.paint(c.hband(40, 44), OX, 0.4, coat=1, under=UNDER)
    d = c.hband(54, 64)
    c.emboss(d, 1.8, 2.5, "round")
    steel(c, d, STEEL)
    for i in range(W // 32):
        c.rivet(i * 32 + 16, 8, 2.8, 1.4)
    for i in range(W // 128):
        c.vline(i * 128 + 0.5, 2.0, 1.2)
    return c, dict(dirt=0.5, streaks=0.45, streak_len=16, wear=0.75, scratches=40)


def band_frame():
    c = Canvas(W, 32, seed=304, base=STEEL_D, gloss=0.35)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    d = c.hband(2, 30)
    c.emboss(d, 2.4, 4, "round")
    steel(c, d, STEEL)
    for i in range(W // 32):
        c.rivet(i * 32 + 16, 16, 3.0, 1.5)
    for i in range(W // 256):
        c.vline(i * 256 + 0.5, 2.0, 1.4)
    return c, dict(dirt=0.6, streaks=0.2, streak_len=10, wear=0.95, scratches=40, edge=0.5)


def band_cast():
    """Corner casting: a raised pad and a bolt, one every 12.5 cm."""
    c = Canvas(W, 32, seed=305, base="#262d38", gloss=0.45)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    for i in range(W // 32):
        x0 = i * 32
        d = c.plate(x0 + 1.5, 1.5, x0 + 30.5, 30.5, h=3.0, r=5, bevel=4, color="#39424f", gloss=0.5, coat=1, under=BARE)
        c.bolt(x0 + 16, 16, 5.0, 2.0)
    return c, dict(dirt=0.7, streaks=0.0, wear=1.0, scratches=30, edge=0.55)


def band_latch():
    """Brass draw latch, one every 12.5 cm: plate, slot, pin."""
    c = Canvas(W, 48, seed=306, base=STEEL_D, gloss=0.3)
    for i in range(W // 32):
        x0 = i * 32
        c.plate(x0 + 3, 2, x0 + 29, 46, h=2.6, r=3, bevel=2.5, color=BRASS, gloss=0.85, coat=0)
        slot = c.box(x0 + 11, 9, x0 + 21, 24, 3)
        c.emboss(slot, -2.2, 2, "flat")
        c.paint(slot, "#16130d", 0.2)
        c.emboss(c.box(x0 + 9, 20, x0 + 23, 27, 2), 2.2, 2, "round")
        c.paint(c.box(x0 + 9, 20, x0 + 23, 27, 2), BRASS_L, 0.9)
        c.rivet(x0 + 16, 37, 3.6, 1.8, color=BRASS_L, gloss=0.9)
    return c, dict(dirt=0.6, dirt_color="#1d2b22", streaks=0.0, wear=0.0, scratches=30)


def band_strap():
    c = Canvas(W, 24, seed=307, base=STEEL_D, gloss=0.4)
    c.P[:] = 1
    c.U[:] = rgb(BARE)
    d = c.hband(1.5, 22.5)
    c.emboss(d, 2.0, 3, "round")
    steel(c, d, STEEL_L)
    for i in range(W // 16):
        c.rivet(i * 16 + 8, 12, 2.2, 1.2)
    return c, dict(dirt=0.5, streaks=0.0, wear=1.0, scratches=30, edge=0.5)


def plain(seed, col, gloss, coat, h=16, under=BARE, ridges=0, **fin):
    c = Canvas(W, h, True, True, seed=seed, base=col, gloss=gloss)
    c.P[:] = coat
    c.U[:] = rgb(under)
    if ridges:
        for i in range(W // ridges):
            c.vline(i * ridges + ridges / 2.0, 2.4, 1.4)
    f = dict(dirt=0.0, streaks=0.0, wear=0.6, scratches=10, shade=0.3)
    f.update(fin)
    return c, f


def build(preview=None):
    ts = TrimSheet(W, 256, pad=8)
    for name, fn in (("crate_side", band_side), ("crate_lid", band_lid), ("crate_rim", band_rim), ("crate_frame", band_frame),
                     ("crate_cast", band_cast), ("crate_latch", band_latch), ("crate_strap", band_strap)):
        c, fin = fn()
        ts.add(name, c, wrap_v=False, **fin)
    for name, (c, fin) in (("crate_brass", plain(320, BRASS, 0.85, 0.0, dirt_color="#1d2b22")),
                           ("crate_grip", plain(321, RUBBER, 0.3, 0.0, ridges=8, scratches=0)),
                           ("crate_dark", plain(322, RECESS, 0.1, 0.0, scratches=0)),
                           ("crate_slope", plain(323, STEEL_D, 0.3, 1.0, wear=0.25))):
        ts.add(name, c, wrap_v=True, **fin)
    maps, meta = ts.build()
    save(os.path.join(OUT, "cr_props"), maps)
    json.dump(meta, open(os.path.join(OUT, "cr_props.json"), "w"), indent=1)
    print("cr_props", maps[0].shape, "used", meta["used_px"], "bands", len(meta["bands"]))
    if preview:
        os.makedirs(preview, exist_ok=True)
        Image.fromarray(maps[0][:meta["used_px"]]).save(os.path.join(preview, "cr_props_albedo.png"))
    return meta


if __name__ == "__main__":
    a = sys.argv[1:]
    build(a[a.index("--preview") + 1] if "--preview" in a else None)
