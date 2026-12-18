"""Creature texture set (theme `bio`, folder assets/art2/creature). CLAUDE PROPOSAL.

One trim sheet for everything alive, so an animal is one material. Nothing
here is machined: plates grow in ridges, skin cracks, wings are veined. Two
families share it: the kiln vermin of the planet (ash-grey armour over a body
that burns like a coal: plate, crust, ember, chitin) and the soft fliers and
lurkers of the test rooms (membrane, sac, hide, rings, rock, throat).

    python3 tools/art2/tex_creature.py [--preview DIR]
writes assets/art2/creature/
    bio_trim_{albedo,normal,mask}.png + bio_trim.json   1024 px = 4 m along U, 256 px per metre
    bio_env.png, bio_materials.json                     sheen map and shader values

Bands (APPEND-ONLY once shipped):
    plate     one armour plate, front edge (v0, sooted, tucked under the plate ahead) to
              rear rim (v1, a thick pale lip); growth ridges crowd toward the rim
    crust     charred skin split by glowing cracks (emission)
    ember     the coal inside: nearly all of it glows
    chitin    leg shell, a joint ring every 12.5 cm
    hide      wrinkled leather
    rings     ringed stalk or neck, a ring every 6 cm
    membrane  wing skin from the leading bone (v0) to the thin trailing edge (v1), veins slanting back
    sac       a gas sac: amber skin, dark vein net, glows from inside (emission)
    rock      a stone crust for things that hide in floors
    throat    wet ridged flesh
    bone      jaw, tooth, claw, spine
    pale      near-white skin, for models that are tinted by vertex colour
    dark      a hole
"""
import json, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, TrimSheet, rgb, save, smooth

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "art2", "creature")
os.makedirs(OUT, exist_ok=True)
W = 1024

# ---------------------------------------------------------------- palette (Claude proposal)
ASH, ASH_L, ASH_D = "#77716a", "#aaa298", "#4a4541"
SOOT, CHAR = "#1e1a18", "#151110"
EMBER, EMBER_L, EMBER_D = "#ff6a14", "#ffd070", "#7a1804"
CHITIN, CHITIN_L = "#1d1715", "#56443a"
BONE, BONE_D = "#cbbd9d", "#7d6a4c"
HIDE, HIDE_D, HIDE_L = "#62554b", "#352b26", "#84766a"
MEMB, MEMB_D, MEMB_L = "#3d4f5a", "#1c262c", "#7590a0"
SAC, SAC_L, SAC_D = "#d9791f", "#ffc45a", "#4a1c06"
ROCK, ROCK_D, ROCK_L = "#565a59", "#25282a", "#858a88"
FLESH, FLESH_D, FLESH_L = "#8c2f2a", "#3d0f10", "#c7665a"
PALE, PALE_D = "#d9d5cc", "#9c968a"


def cells(c, pitch, seed, jitter=0.85, aspect=1.0):
    """Jittered-grid Voronoi over canvas c (tileable where c wraps).
    Returns (distance to the nearest cell wall px, distance to the cell centre px, cell id, cell count)."""
    r = np.random.default_rng(seed)
    nx, ny = max(1, int(round(c.w / (pitch * aspect)))), max(1, int(round(c.h / pitch)))
    sx, sy = c.w / nx, c.h / ny
    gx, gy = np.meshgrid(np.arange(nx), np.arange(ny))
    pts = np.stack([(gx + 0.5 + jitter * (r.random(gx.shape) - 0.5)) * sx,
                    (gy + 0.5 + jitter * (r.random(gy.shape) - 0.5)) * sy], -1).reshape(-1, 2)
    n = len(pts)
    allp, ids = [], []
    for ox in ((-c.w, 0, c.w) if c.wrap_x else (0,)):
        for oy in ((-c.h, 0, c.h) if c.wrap_y else (0,)):
            allp.append(pts + (ox, oy))
            ids.append(np.arange(n))
    allp, ids = np.concatenate(allp), np.concatenate(ids)
    d, i = cKDTree(allp).query(np.stack([c.X.ravel(), c.Y.ravel()], -1), k=2)
    f1, f2 = d[:, 0].reshape(c.h, c.w), d[:, 1].reshape(c.h, c.w)
    return ((f2 - f1) * 0.5).astype(np.float32), f1.astype(np.float32), ids[i[:, 0]].reshape(c.h, c.w), n


def lerp3(a, b, t):
    return rgb(a) * (1 - t[..., None]) + rgb(b) * t[..., None]


# ---------------------------------------------------------------- armour and coal
def band_plate():
    H = 128
    c = Canvas(W, H, seed=701, base=ASH, gloss=0.3)
    wav = (c.noise(3.0, stretch=(3.0, 60.0), seed=3) - 0.5) * 14.0
    t = np.clip((c.Y + wav) / H, 0.0, 1.3) ** 1.5 * 10.0
    saw = t - np.floor(t)
    c.H += 1.5 * saw                                   # growth ridges, each a little shingle
    c.C *= (0.78 + 0.28 * saw)[..., None]
    n = c.noise(1.4, stretch=(1.0, 14.0), seed=4)      # fine ribs front to back
    c.H += (n - 0.5) * 1.3
    c.C *= (1.0 + 0.18 * (n - 0.5))[..., None]
    ashm = smooth((saw - 0.5) / 0.35) * (0.3 + 0.7 * c.noise(1.6, seed=5))
    c.paint_a(ashm * 0.55, ASH_L, 0.18)                # pale ash caught on every ridge
    for _ in range(110):                               # pits
        x, y, r_ = c.rng.uniform(0, W), c.rng.uniform(12, H - 22), c.rng.uniform(1.2, 3.8)
        d = c.circle(x, y, r_)
        c.emboss(d, -1.5, 1.5, "round")
        c.paint(d, SOOT, 0.12, alpha=0.75)
    c.paint_a(np.clip(1.0 - c.Y / 30.0, 0, 1) ** 1.2, SOOT, 0.18)      # the tucked front edge
    d = c.hband(H - 15, H + 6)                         # the rear rim: thick, worn pale
    c.emboss(d, 2.8, 5, "round")
    c.paint(d, ASH_L, 0.5, feather=2.5)
    c.groove(c.Y - (H - 17.5), 3.0, 1.4)
    for _ in range(46):                                # chips in the lip
        x, r_ = c.rng.uniform(0, W), c.rng.uniform(1.5, 4.5)
        d = c.circle(x, H - c.rng.uniform(0, 9), r_)
        c.emboss(d, -1.6, 2.0, "round")
        c.paint(d, ASH_D, 0.25, alpha=0.8)
    return c, dict(dirt=0.75, dirt_color="#100b08", streaks=0.0, wear=0.0, scratches=14, grunge=0.2, edge=0.5, shade=0.6)


def band_crust():
    H = 64
    c = Canvas(W, H, True, True, seed=702, base=CHAR, gloss=0.22)
    e, f1, cid, n = cells(c, 16, 21, jitter=0.95)
    tone = np.random.default_rng(5).uniform(0.75, 1.35, n)[cid]
    c.C *= tone[..., None]
    c.H += 2.2 * smooth(e / 5.5) + (c.noise(1.3, seed=7) - 0.5) * 0.9
    c.paint_a(smooth((c.noise(1.5, seed=8) - 0.6) / 0.2) * smooth(e / 4.0) * 0.5, ASH_D, 0.15)   # ash on the scabs
    halo = np.clip(1.0 - e / 4.5, 0, 1) ** 1.6
    c.C = c.C * (1 - halo[..., None] * 0.9) + rgb(EMBER_D) * halo[..., None] * 0.9
    live = 0.45 + 0.55 * smooth((c.noise(2.4, seed=9) - 0.3) / 0.4)      # the cracks do not burn evenly
    core = np.clip(1.0 - e / 1.7, 0, 1) * live
    c.C = c.C * (1 - core[..., None]) + lerp3(EMBER, EMBER_L, np.clip(core * 1.3 - 0.4, 0, 1)) * core[..., None]
    c.E = np.maximum(c.E, np.clip(core * 1.15 + halo * 0.18, 0, 1))
    c.G *= 1.0 - 0.6 * halo
    return c, dict(dirt=0.15, streaks=0.0, wear=0.0, scratches=0, grunge=0.12, edge=0.25, shade=0.5, ao=0.5, hue_jitter=0.0)


def band_ember():
    H = 32
    c = Canvas(W, H, True, True, seed=703, base=EMBER, gloss=0.1)
    e, f1, cid, n = cells(c, 9, 22, jitter=1.0)
    heat = np.clip(0.30 + 0.55 * c.noise(1.6, seed=4, lo=0.04) + 0.3 * smooth(e / 3.0), 0, 1)
    c.C = lerp3(EMBER_D, EMBER, smooth(heat * 1.4))
    c.C = c.C * (1 - smooth((heat - 0.7) / 0.3)[..., None]) + rgb(EMBER_L) * smooth((heat - 0.7) / 0.3)[..., None]
    scab = smooth((c.noise(1.1, seed=5, lo=0.06) - 0.7) / 0.08)           # dead flecks of crust
    c.paint_a(scab * 0.9, CHAR, 0.15)
    c.H += 1.2 * smooth(e / 3.0) + scab * 1.0
    c.E = np.clip((0.35 + 0.65 * heat) * (1 - scab * 0.95), 0, 1)
    return c, dict(dirt=0.0, streaks=0.0, wear=0.0, scratches=0, grunge=0.05, edge=0.1, shade=0.25, ao=0.3, hue_jitter=0.0)


def band_chitin():
    H = 32
    c = Canvas(W, H, True, True, seed=704, base=CHITIN, gloss=0.62)
    for i in range(H // 8):                            # ridges along the leg
        c.H += 0.9 * np.clip(1.0 - np.abs(c.dy(i * 8 + 4)) / 3.0, 0, 1)
    n = c.noise(1.5, stretch=(10.0, 1.0), seed=3)
    c.C *= (1.0 + 0.35 * (n - 0.5))[..., None]
    for i in range(W // 32):                           # a joint ring every 12.5 cm
        d = np.abs(c.dx(i * 32 + 16)) - 3.0
        c.emboss(d, 1.6, 2.0, "round")
        c.paint(d, CHITIN_L, 0.7, feather=1.5)
        c.groove(c.dx(i * 32 + 11.5), 2.0, 1.2)
        c.groove(c.dx(i * 32 + 20.5), 2.0, 1.2)
    for _ in range(160):                               # bristle sockets
        x, y = c.rng.uniform(0, W), c.rng.uniform(0, H)
        c.emboss(c.circle(x, y, 1.1), 0.9, 1.0, "round")
    return c, dict(dirt=0.5, dirt_color="#0a0706", streaks=0.0, wear=0.0, scratches=20, grunge=0.15, edge=0.6, shade=0.55)


# ---------------------------------------------------------------- soft things
def _wrinkles(c, amp, stretch, seed, colour=0.25):
    n = c.noise(1.3, stretch=stretch, seed=seed, lo=0.02)
    fold = np.abs(n - 0.5) * 2.0
    c.H += amp * fold
    c.C *= (1.0 - colour + colour * 1.6 * fold)[..., None]
    return fold


def band_hide():
    H = 64
    c = Canvas(W, H, True, True, seed=705, base=HIDE, gloss=0.28)
    _wrinkles(c, 2.2, (1.0, 5.0), 3)
    _wrinkles(c, 1.0, (4.0, 1.0), 4, 0.12)
    e, f1, cid, n = cells(c, 7, 23, jitter=0.9)
    c.H += 0.8 * smooth(e / 2.5)                        # pebbled grain
    c.C *= (0.9 + 0.1 * smooth(e / 2.0))[..., None]
    blot = smooth((c.noise(2.6, seed=6) - 0.55) / 0.2)
    c.paint_a(blot * 0.35, HIDE_D, 0.25)
    c.paint_a(smooth((c.noise(2.6, seed=7) - 0.6) / 0.2) * 0.25, HIDE_L, 0.3)
    return c, dict(dirt=0.6, dirt_color="#0f0a08", streaks=0.0, wear=0.0, scratches=0, grunge=0.18, edge=0.3, shade=0.6)


def band_rings():
    H = 64
    c = Canvas(W, H, True, True, seed=706, base=HIDE, gloss=0.32)
    ph = (c.X + (c.noise(3.0, stretch=(1.0, 8.0), seed=3) - 0.5) * 5.0) / 16.0
    saw = ph - np.floor(ph)
    bulge = np.sin(saw * math.pi) ** 0.6
    c.H += 3.2 * bulge                                  # a ring every 6 cm
    c.C *= (0.62 + 0.5 * bulge)[..., None]
    _wrinkles(c, 0.8, (8.0, 1.0), 4, 0.1)
    under = smooth((np.abs(c.dy(H / 2.0)) - 12.0) / 14.0)       # paler along one side (the belly line sits at v0/v1)
    c.paint_a(under * 0.4, HIDE_L, 0.3)
    return c, dict(dirt=0.8, dirt_color="#0c0807", streaks=0.0, wear=0.0, scratches=0, grunge=0.15, edge=0.35, shade=0.6)


def band_membrane():
    H = 96
    c = Canvas(W, H, seed=707, base=MEMB, gloss=0.36)
    fade = np.clip(c.Y / H, 0, 1)
    c.C = lerp3(MEMB_D, MEMB, smooth(0.25 + fade * 1.1))
    c.C = c.C * (1 - (smooth((fade - 0.72) / 0.28) * 0.55)[..., None]) + rgb(MEMB_L) * (smooth((fade - 0.72) / 0.28) * 0.55)[..., None]
    for i in range(W // 64):                            # main veins slant back from the leading bone
        x0 = i * 64 + 8
        d = c.seg(x0, 10, x0 + 40, H + 4, 0.0) - (2.6 - 1.9 * fade)
        c.emboss(d, 1.6, 2.0, "round")
        c.paint(d, MEMB_D, 0.45, feather=1.2)
        for j in range(3):                              # twigs
            t = 0.28 + j * 0.22
            xa, ya = x0 + 40 * t, 10 + (H - 6) * t
            d2 = c.seg(xa, ya, xa + 20 - j * 3, ya + 10 + j * 2, 0.0) - 1.0
            c.emboss(d2, 0.8, 1.2, "round")
            c.paint(d2, MEMB_D, 0.4, alpha=0.8)
    _wrinkles(c, 0.7, (1.0, 6.0), 5, 0.1)
    spot = smooth((c.noise(2.2, seed=6) - 0.62) / 0.12)
    c.paint_a(spot * 0.3 * fade, MEMB_L, 0.3)
    d = c.hband(-6, 12)                                 # the leading bone
    c.emboss(d, 3.0, 5, "round")
    c.paint(d, "#27323a", 0.5, feather=2.0)
    for i in range(W // 128):
        c.groove(c.dx(i * 128 + 100) + (c.Y > 14) * 99, 2.0, 1.0)
    return c, dict(dirt=0.5, dirt_color="#06090b", streaks=0.0, wear=0.0, scratches=0, grunge=0.14, edge=0.35, shade=0.55)


def band_sac():
    H = 64
    c = Canvas(W, H, True, True, seed=708, base=SAC, gloss=0.6)
    e, f1, cid, n = cells(c, 22, 24, jitter=0.9)
    deep = smooth(e / 9.0)
    c.C = lerp3(SAC_D, SAC, smooth(0.2 + deep * 0.9))
    c.C = c.C * (1 - (smooth((deep - 0.7) / 0.3) * 0.6)[..., None]) + rgb(SAC_L) * (smooth((deep - 0.7) / 0.3) * 0.6)[..., None]
    vein = np.clip(1.0 - e / 1.6, 0, 1)
    c.paint_a(vein * 0.9, SAC_D, 0.5)
    c.H += 1.4 * vein + 1.0 * deep
    e2, _, _, _ = cells(c, 8, 25, jitter=1.0)
    c.paint_a(np.clip(1.0 - e2 / 0.9, 0, 1) * 0.35, SAC_D, 0.5)          # capillaries
    c.E = np.clip(0.2 + 0.8 * deep - vein * 0.6, 0, 1) * (0.75 + 0.25 * c.noise(2.0, seed=4))
    return c, dict(dirt=0.0, streaks=0.0, wear=0.0, scratches=0, grunge=0.08, edge=0.2, shade=0.35, ao=0.4, hue_jitter=0.0)


def band_rock():
    H = 96
    c = Canvas(W, H, True, True, seed=709, base=ROCK, gloss=0.16)
    e, f1, cid, n = cells(c, 44, 26, jitter=0.9)
    tone = np.random.default_rng(6).uniform(0.82, 1.16, n)[cid]
    c.C *= tone[..., None]
    c.H += 3.0 * smooth(e / 7.0) + (c.noise(1.8, seed=3) - 0.5) * 3.0 + (c.noise(1.1, seed=4, lo=0.05) - 0.5) * 1.2
    crack = np.clip(1.0 - e / 1.8, 0, 1)
    c.paint_a(crack, ROCK_D, 0.08)
    c.paint_a(smooth((c.noise(2.0, seed=5) - 0.58) / 0.16) * 0.4, ROCK_L, 0.14)
    for _ in range(80):
        x, y, r_ = c.rng.uniform(0, W), c.rng.uniform(0, H), c.rng.uniform(1.0, 3.0)
        d = c.circle(x, y, r_)
        c.emboss(d, -1.2, 1.2, "round")
        c.paint(d, ROCK_D, 0.08, alpha=0.6)
    return c, dict(dirt=0.8, dirt_color="#0b0c0c", streaks=0.0, wear=0.0, scratches=0, grunge=0.2, edge=0.45, shade=0.65, dust=0.0)


def band_throat():
    H = 64
    c = Canvas(W, H, True, True, seed=710, base=FLESH, gloss=0.72)
    ph = (c.Y + (c.noise(3.0, stretch=(6.0, 1.0), seed=3) - 0.5) * 6.0) / 10.67
    rib = np.sin((ph - np.floor(ph)) * math.pi) ** 0.7
    c.H += 2.6 * rib                                    # ridges running round the gullet
    c.C = lerp3(FLESH_D, FLESH, smooth(rib * 1.2))
    c.paint_a(smooth((rib - 0.75) / 0.25) * 0.35, FLESH_L, 0.8)
    e, _, _, _ = cells(c, 6, 27, jitter=1.0)
    c.H += 0.6 * smooth(e / 2.0)
    c.E = 0.25 * smooth(1.0 - rib * 1.3)                # a little light from deep between the ridges
    return c, dict(dirt=0.5, dirt_color="#120304", streaks=0.0, wear=0.0, scratches=0, grunge=0.1, edge=0.4, shade=0.6, hue_jitter=0.0)


def band_bone():
    H = 32
    c = Canvas(W, H, True, True, seed=711, base=BONE, gloss=0.5)
    n = c.noise(1.3, stretch=(6.0, 1.0), seed=3, lo=0.02)
    c.H += (n - 0.5) * 1.6
    c.C *= (1.0 + 0.2 * (n - 0.5))[..., None]
    stain = smooth((c.noise(2.0, seed=4, lo=0.01) - 0.45) / 0.3)
    c.paint_a(stain * 0.45, BONE_D, 0.4)
    for _ in range(40):                                 # hairline cracks along the grain
        x, y = c.rng.uniform(0, W), c.rng.uniform(0, H)
        d = c.seg(x, y, x + c.rng.uniform(12, 60), y + c.rng.uniform(-2, 2), 0.0) - 0.5
        c.groove(d, 1.6, 0.8)
        c.paint(d, "#3d3122", 0.3, alpha=0.6)
    return c, dict(dirt=0.6, dirt_color="#1a120a", streaks=0.0, wear=0.0, scratches=10, grunge=0.12, edge=0.4, shade=0.5)


def band_pale():
    H = 32
    c = Canvas(W, H, True, True, seed=712, base=PALE, gloss=0.4)
    _wrinkles(c, 1.0, (1.0, 5.0), 3, 0.08)
    e, _, _, _ = cells(c, 7, 28, jitter=0.9)
    c.H += 0.6 * smooth(e / 2.5)
    c.paint_a(smooth((c.noise(2.4, seed=4) - 0.55) / 0.2) * 0.22, PALE_D, 0.35)
    return c, dict(dirt=0.5, dirt_color="#2a251f", streaks=0.0, wear=0.0, scratches=0, grunge=0.08, edge=0.3, shade=0.55, hue_jitter=0.0)


def band_dark():
    c = Canvas(W, 16, True, True, seed=713, base="#050404", gloss=0.05)
    return c, dict(dirt=0.0, streaks=0.0, wear=0.0, scratches=0, grunge=0.0, edge=0.0, shade=0.0, hue_jitter=0.0)


def build_trim(preview=None):
    ts = TrimSheet(W, 256, pad=8)
    for name, fn in (("plate", band_plate), ("crust", band_crust), ("ember", band_ember), ("chitin", band_chitin),
                     ("hide", band_hide), ("rings", band_rings), ("membrane", band_membrane), ("sac", band_sac),
                     ("rock", band_rock), ("throat", band_throat), ("bone", band_bone), ("pale", band_pale), ("dark", band_dark)):
        c, fin = fn()
        ts.add(name, c, wrap_v=c.wrap_y, **fin)
    maps, meta = ts.build()
    save(os.path.join(OUT, "bio_trim"), maps)
    json.dump(meta, open(os.path.join(OUT, "bio_trim.json"), "w"), indent=1)
    print("bio_trim", maps[0].shape, "used", meta["used_px"], "bands", len(meta["bands"]))
    if preview:
        os.makedirs(preview, exist_ok=True)
        Image.fromarray(maps[0][:meta["used_px"]]).save(os.path.join(preview, "bio_trim_albedo.png"))
        Image.fromarray(maps[2][:meta["used_px"]]).save(os.path.join(preview, "bio_trim_mask.png"))
    return meta


def build_env():
    """Sphere map for the sheen (view space, like a matcap): a soft pale sky
    above, a warm floor glow below, a thin rim. Living things are not polished:
    it stays dim, the textures' own gloss decides where it shows."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    u, v = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    r = np.hypot(u, v)
    img = np.zeros((n, n, 3), np.float32) + np.array([0.03, 0.032, 0.036], np.float32)
    img += (np.clip(-v, 0, 1) ** 1.3)[..., None] * np.array([0.30, 0.33, 0.38], np.float32)
    top = np.exp(-((v + 0.55) / 0.16) ** 2) * np.exp(-(u / 0.55) ** 2)
    img += top[..., None] * np.array([0.75, 0.78, 0.82], np.float32)
    img += (np.clip(v, 0, 1) ** 2.0)[..., None] * np.array([0.14, 0.09, 0.05], np.float32)
    rim = smooth((r - 0.78) / 0.2)
    img += rim[..., None] * np.array([0.38, 0.42, 0.50], np.float32)
    img *= (r <= 1.02)[..., None]
    img = ndi.gaussian_filter(img, (2.5, 2.5, 0))
    Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "bio_env.png"))
    json.dump({"bio_trim": {"metal": 0.0, "sheen": 0.7, "emit_energy": 2.6}}, open(os.path.join(OUT, "bio_materials.json"), "w"), indent=1)
    print("bio_env, bio_materials")


if __name__ == "__main__":
    a = sys.argv[1:]
    build_trim(a[a.index("--preview") + 1] if "--preview" in a else None)
    build_env()
