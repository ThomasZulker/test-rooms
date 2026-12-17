"""Crusader decal atlas: stencils, hazard marks, leaks, rust, burns, stains,
the Crusaders' emblem and what the Order painted over it.

    python3 tools/art2/tex_decals.py [--preview DIR]
writes assets/art2/crusader/cr_decal.png (RGBA 2048 x 2048, straight alpha,
colour bled past the alpha edge) and cr_decal.json:
    {"size": [W, H], "px_per_m": 256,
     "decals": {name: {"uv": [u0, v0, u1, v1], "m": [width_m, height_m]}}}
(v down, as in images). kit.Kit.decal_named(name, centre, normal, up) reads it.

Every decal is light paint or dirt on a transparent ground, so a white stencil
can also be tinted per instance with decal_named(..., col=(r, g, b, a)).
Suffixes: _w bone white (same picture as the bare name), _r oxblood,
_y hazard yellow.

LAYOUT IS APPEND-ONLY: rooms bake decal UVs into their meshes. Never reorder,
resize, rename or remove an entry of GROUP_1; add new decals to a later group.

CLAUDE PROPOSALS in here: the emblem "the Lit Door" (a tall pointed doorway
standing open, light spreading from it; brass and bone on oxblood) and the way
the Order paints it out (white wash, roller marks, the emblem ghosting through,
then black lettering in the Order's invented script from glyphs.py).

Stencil font: Saira Stencil One (SIL OFL), not shipped with the game. Set
ART2_STENCIL_FONT or put it at /home/user/dl/fonts/sairastencilone/.
"""
import json, math, os, sys, zlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import Canvas, rgb, smooth
from glyphs import paragraph_mask, text_mask

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "art2", "crusader")
FONT = os.environ.get("ART2_STENCIL_FONT", "/home/user/dl/fonts/sairastencilone/SairaStencilOne-Regular.ttf")
SIZE, PPM, PAD = 2048, 256, 8

BONE = rgb("#d4cab2")
OX = rgb("#7a211c")
OX_D = rgb("#5a1714")
HAZ = rgb("#cfa422")       # hazard yellow (close to the brass family, never lemon)
BLACK = rgb("#131318")
BRASS = rgb("#b28a3c")
BRASS_D = rgb("#6f5424")
BRASS_L = rgb("#e0c070")
GRIME = rgb("#1a140f")
RUST_D = rgb("#35190d")
RUST = rgb("#7c401b")
RUST_L = rgb("#ad6429")
SOOT = rgb("#070606")
CHAR = rgb("#3a2415")
BARE = rgb("#9aa3ae")
WASH = rgb("#e9e9e3")      # the Order's white
INK = rgb("#0c0c0f")
DUST = rgb("#a59c8a")
PALE = rgb("#8f897b")      # dried mineral / dust left by a leak
PAINT = {"": BONE, "w": BONE, "r": OX, "y": HAZ}


# ---------------------------------------------------------------- helpers
def seed_of(name):
    return zlib.crc32(name.encode()) & 0xFFFF


def grid(h, w):
    Y, X = np.mgrid[0:h, 0:w].astype(np.float32)
    return Y + 0.5, X + 0.5


def N(h, w, beta=2.0, seed=0, stretch=(1.0, 1.0), lo=0.0):
    """Fractal noise 0..1 (periodic). beta higher = smoother; stretch > 1 along
    an axis squeezes features on that axis (so (1, 0.03) = long vertical streaks)."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((h, w)).astype(np.float32))
    fy = np.fft.fftfreq(h)[:, None] * stretch[1]
    fx = np.fft.fftfreq(w)[None, :] * stretch[0]
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    amp = 1.0 / np.power(k, beta / 2.0 + 0.5)
    amp[0, 0] = 0.0
    if lo > 0:
        amp = amp * smooth(k / lo)
    n = np.real(np.fft.ifft2(f * amp)).astype(np.float32)
    s = np.sort(n.ravel())
    a, b = s[int(0.01 * s.size)], s[int(0.99 * s.size)]
    return np.clip((n - a) / max(b - a, 1e-6), 0.0, 1.0)


def seg(X, Y, x0, y0, x1, y1):
    """(distance to segment, t along it 0..1)."""
    px, py = X - x0, Y - y0
    bx, by = x1 - x0, y1 - y0
    t = np.clip((px * bx + py * by) / max(bx * bx + by * by, 1e-6), 0.0, 1.0)
    return np.hypot(px - bx * t, py - by * t), t


def cover(d, feather=0.75):
    return np.clip(0.5 - d / (2.0 * feather), 0.0, 1.0)


def poly(w, h, pts, ss=4):
    im = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(im).polygon([(x * ss, y * ss) for x, y in pts], fill=255)
    return np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255.0


def edge_window(h, w, px=5.0):
    """1 inside, falling to 0 on the rect border: nothing may touch the edge of
    its cell or the quad's outline shows."""
    Y, X = grid(h, w)
    return np.clip(np.minimum(np.minimum(X, w - X), np.minimum(Y, h - Y)) / px, 0.0, 1.0)


def flat(col, h, w):
    c = np.empty((h, w, 3), np.float32)
    c[:] = col
    return c


def over(rgb_a, a_a, rgb_b, a_b):
    """Straight-alpha 'b over a'."""
    a = a_b + a_a * (1.0 - a_b)
    c = (rgb_b * a_b[..., None] + rgb_a * (a_a * (1.0 - a_b))[..., None]) / np.maximum(a, 1e-5)[..., None]
    return c, a


def bleed(c, a, thr=0.02):
    """Fill colour under transparent texels with the nearest painted colour."""
    empty = a < thr
    if empty.all() or not empty.any():
        return c
    idx = ndi.distance_transform_edt(empty, return_distances=False, return_indices=True)
    return c[idx[0], idx[1]]


# ---------------------------------------------------------------- sprayed stencil paint
def font_at(size):
    return ImageFont.truetype(FONT, int(round(size)))


def text_size(text, cap_px, margin):
    """Cell size (w, h) for stencil text with the given cap height in pixels."""
    f = font_at(200)
    b = f.getbbox(text)
    s = cap_px / float(f.getbbox("H")[3] - f.getbbox("H")[1])
    return int(math.ceil((b[2] - b[0]) * s + 2 * margin)), int(math.ceil(cap_px + 2 * margin))


def text_cover(text, w, h, cap_px, ss=3):
    f0 = font_at(200)
    s = cap_px / float(f0.getbbox("H")[3] - f0.getbbox("H")[1])
    f = font_at(200 * s * ss)
    b = f.getbbox(text)
    hb = f.getbbox("H")
    im = Image.new("L", (w * ss, h * ss), 0)
    x = (w * ss - (b[2] - b[0])) / 2.0 - b[0]
    y = (h * ss - (hb[3] - hb[1])) / 2.0 - hb[1]
    ImageDraw.Draw(im).text((x, y), text, font=f, fill=255)
    return np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255.0


def spray(mask, color, seed, chips=0.5, haze=0.3, density=0.95, scratches=None):
    """Clean coverage -> paint sprayed through a stencil plate: wobbly edges,
    thin patches, a haze of overspray, flakes knocked off, a few scratches."""
    h, w = mask.shape
    Y, X = grid(h, w)
    n_f = N(h, w, 0.9, seed + 1, lo=0.10)
    n_m = N(h, w, 2.0, seed + 2)
    n_b = N(h, w, 3.2, seed + 3)
    n_k = N(h, w, 1.6, seed + 4, lo=0.03)
    soft = ndi.gaussian_filter(mask, 0.9)
    a = smooth((soft - 0.5 + (n_m - 0.5) * 0.20 + (n_f - 0.5) * 0.16) / 0.30 + 0.5)
    a *= density * (0.78 + 0.22 * smooth(n_b * 1.3))
    a *= 0.88 + 0.12 * n_f                                    # grain of the spray
    flake = smooth((n_m * 0.6 + n_k * 0.55 + n_f * 0.25 - (1.12 - 0.16 * chips)) / 0.05)
    a *= 1.0 - flake
    r = np.random.default_rng(seed + 9)
    ns = scratches if scratches is not None else max(2, int(w * h / 9000))
    sc = np.zeros_like(a)
    for _ in range(ns):
        x0, y0 = r.uniform(0, w), r.uniform(0, h)
        ang = r.normal(0.0, 0.35) + (0.0 if r.random() < 0.7 else math.pi / 2)
        ln = r.uniform(12, 70)
        d, t = seg(X, Y, x0, y0, x0 + math.cos(ang) * ln, y0 + math.sin(ang) * ln)
        sc = np.maximum(sc, np.clip(1.0 - d / r.uniform(0.7, 1.4), 0, 1) * r.uniform(0.5, 1.0))
    a *= 1.0 - 0.9 * sc
    # overspray: mist that got past the plate, mostly below-right of each letter
    mist = ndi.gaussian_filter(np.roll(np.roll(mask, 2, 0), 1, 1), 4.5)
    dots = smooth((n_f - 0.52) / 0.25)
    a = np.maximum(a, np.clip(mist * 1.5, 0, 1) * (0.25 + 0.75 * dots) * haze * (1.0 - soft))
    c = flat(color, h, w) * (0.93 + 0.10 * (n_b - 0.5) + 0.08 * (n_f - 0.5))[..., None]
    return np.clip(c, 0, 1), np.clip(a * edge_window(h, w, 4.0), 0, 1)


def stencil(text, cap_px, suffix=""):
    def fn(w, h, seed):
        return spray(text_cover(text, w, h, cap_px), PAINT[suffix], seed)
    return fn


def arrow(suffix=""):
    def fn(w, h, seed):
        m = 14
        cy = h / 2.0
        hd = h - 2 * m                    # head height
        x_head = w - m - hd * 0.95
        sh = hd * 0.24                    # shaft half height
        pts = [(m, cy - sh), (x_head, cy - sh), (x_head, cy - hd / 2), (w - m, cy), (x_head, cy + hd / 2), (x_head, cy + sh), (m, cy + sh)]
        mask = poly(w, h, pts)
        Y, X = grid(h, w)
        for bx in (m + (x_head - m) * 0.36, x_head + 1.5):     # stencil bridges
            mask *= 1.0 - cover(np.abs(X - bx) - 3.0)
        return spray(mask, PAINT[suffix], seed)
    return fn


def chevrons(col_a, col_b):
    def fn(w, h, seed):
        Y, X = grid(h, w)
        m = 6.0
        t = (X - np.abs(Y - h / 2.0) * 1.0) % 64.0
        stripe = cover(np.abs(t - 16.0) - 16.0)                 # 32 px of each colour
        body = cover(np.maximum(np.abs(Y - h / 2.0) - (h / 2.0 - m), np.abs(X - w / 2.0) - (w / 2.0 - m)))
        c0, a = spray(body, col_a, seed, chips=0.5, haze=0.15, density=0.97)
        n_b = N(h, w, 3.0, seed + 7)
        cb = flat(col_b, h, w) * (0.9 + 0.2 * n_b)[..., None]
        c = c0 * stripe[..., None] + cb * (1 - stripe[..., None])
        return c, a
    return fn


def caution_corner(w, h, seed):
    Y, X = grid(h, w)
    m, t = 6.0, 30.0
    arm = np.minimum(np.maximum(np.abs(Y - (m + t / 2)) - t / 2, np.abs(X - w / 2.0) - (w / 2.0 - m)),
                     np.maximum(np.abs(X - (m + t / 2)) - t / 2, np.abs(Y - h / 2.0) - (h / 2.0 - m)))
    stripe = cover(np.abs((X + Y) % 40.0 - 10.0) - 10.0)
    c0, a = spray(cover(arm), HAZ, seed, chips=0.8, haze=0.15, density=0.97)
    cb = flat(BLACK, h, w) * (0.9 + 0.2 * N(h, w, 3.0, seed + 7))[..., None]
    return c0 * stripe[..., None] + cb * (1 - stripe[..., None]), a


# ---------------------------------------------------------------- dirt
def leak(kind="grime", sources=3, strength=0.78):
    """Streaks running down from the top edge (a seam, a pipe joint, a vent)."""
    def fn(w, h, seed):
        r = np.random.default_rng(seed)
        Y, X = grid(h, w)
        x = (np.arange(w) + 0.5) / w
        env = np.zeros(w, np.float32)
        for i in range(sources):
            cx = r.uniform(0.25, 0.75) if i else r.uniform(0.4, 0.6)
            env = np.maximum(env, r.uniform(0.6, 1.0) * np.exp(-((x - cx) / r.uniform(0.05, 0.16)) ** 2))
        c1 = N(8, w, 1.3, seed + 1)[0]
        c2 = N(8, w, 3.0, seed + 2)[0]
        s = env * (0.25 + 0.75 * c1 ** 1.4)
        s = s / max(s.max(), 1e-5)
        L = (h - 8.0) * (0.18 + 0.82 * s ** 0.6) * (0.65 + 0.35 * c2)
        fall = np.clip(1.0 - Y / L[None, :], 0.0, 1.0) ** 1.25
        nv = N(h, w, 1.5, seed + 3, stretch=(1.0, 0.03))
        nf = N(h, w, 1.0, seed + 4, lo=0.06)
        cs = np.clip(s * 1.9, 0, 1) ** 0.7
        a = cs[None, :] * fall * (0.5 + 0.5 * nv) * (0.85 + 0.15 * nf)
        a = ndi.gaussian_filter1d(a, 0.9, axis=1)
        start = np.clip((Y - (2.0 + 14.0 * N(8, w, 1.6, seed + 8)[0])[None, :]) / 7.0, 0, 1)   # ragged start, no hard line at the source
        a *= start
        wide = np.exp(-((x - 0.5) / 0.42) ** 4)[None, :]        # sides fade out
        a = np.clip(a * 1.2, 0, 1) * strength * wide
        if kind == "rust":
            k = np.clip(fall * s[None, :] * 1.3, 0, 1)
            c = RUST_D + (RUST - RUST_D) * k[..., None] + (RUST_L - RUST) * (smooth((nf * k - 0.45) / 0.2))[..., None]
        elif kind == "pale":
            c = flat(rgb("#b4ad9b"), h, w) * (0.85 + 0.3 * nv)[..., None]
            a *= 0.6
        elif kind == "oil":
            c = flat(rgb("#0a0908"), h, w)
        else:
            # dark wet core, pale dried-out fringe and tails: reads on dark steel and on bone enamel
            core = smooth((cs[None, :] * fall * (0.6 + 0.4 * nv) - 0.22) / 0.4)
            c = PALE + (GRIME - PALE) * core[..., None]
            c = c * (0.85 + 0.3 * nv)[..., None]
            c = c + (RUST_D - c) * (smooth((s[None, :] * fall - 0.6) / 0.3) * 0.5)[..., None]
            if kind == "mixed":
                k = smooth((N(8, w, 1.5, seed + 7)[0] - 0.42) / 0.25)[None, :] * fall ** 2.2 * smooth(cs[None, :] * 1.5) * (0.5 + 0.5 * nv)
                c = c + (RUST - c) * (k * 0.8)[..., None]
                a = np.maximum(a, k * 0.5 * wide * start)
        return np.clip(c, 0, 1), a * edge_window(h, w, 3.0)
    return fn


def blob(h, w, seed, rough=0.8, soft=0.22, level=0.42, ax=1.0, ay=1.0, cy=0.5):
    """Irregular blotch coverage 0..1 that stays inside the cell."""
    Y, X = grid(h, w)
    u, v = (X / w - 0.5) * 2.0 / ax, (Y / h - cy) * 2.0 / ay
    rad = np.hypot(u, v)
    n = N(h, w, 2.8, seed + 1) - 0.5 + (N(h, w, 1.8, seed + 2) - 0.5) * 0.45
    val = 1.0 - rad + n * rough
    return smooth((val - level) / soft) * smooth((1.0 - rad) / 0.12 + 0.0), val, rad


def rust(drips=True):
    def fn(w, h, seed):
        a, val, rad = blob(h, w, seed, rough=0.95, soft=0.16, level=0.22 if drips else 0.46, cy=0.36 if drips else 0.5, ay=0.72 if drips else 1.0)
        nf = N(h, w, 1.0, seed + 5, lo=0.07)
        nm = N(h, w, 2.0, seed + 6)
        k = smooth((val - 0.55) / 0.5)
        c = RUST_D + (RUST - RUST_D) * (k * (0.5 + 0.8 * nm))[..., None]
        c = c + (RUST_L - RUST) * smooth((nf * (0.4 + k) - 0.62) / 0.15)[..., None]
        a = a * (0.62 + 0.3 * nm) * (0.85 + 0.15 * nf)
        if drips:
            cd, ad = leak("rust", sources=3, strength=0.6)(w, int(h * 0.62), seed + 11)
            pad = h - ad.shape[0]
            ad = np.vstack([np.zeros((pad, w), np.float32), ad])
            cd = np.vstack([np.zeros((pad, w, 3), np.float32) + RUST_D, cd])
            ad *= smooth(ndi.gaussian_filter(a, 6.0)[max(pad - 3, 0)][None, :] * 4.0)
            c, a = over(cd, ad, c, a)
        return np.clip(c, 0, 1), a * edge_window(h, w, 4.0)
    return fn


def scorch(kind="blast"):
    def fn(w, h, seed):
        Y, X = grid(h, w)
        r = np.random.default_rng(seed)
        nb, nm, nf = N(h, w, 3.0, seed + 1), N(h, w, 2.0, seed + 2), N(h, w, 1.0, seed + 3, lo=0.06)
        if kind == "lick":                       # fire licking up a wall: black foot, tongues thinning upward
            t1 = N(8, w, 2.4, seed + 5)[0]
            t2 = N(8, w, 1.3, seed + 6)[0]
            reach = 0.86 * (0.42 + 0.45 * t1 + 0.13 * t2)                  # how far each tongue climbs
            u = (X / w - 0.5) / 0.5 + (nb - 0.5) * 0.3
            v = Y / h - 0.84                                               # heart of the fire, low in the cell
            rad = np.hypot(u, np.where(v < 0, v / reach[None, :], v / 0.14)) * 0.86
            rad = ndi.gaussian_filter(rad, (1.0, 2.0))
        else:
            u, v = (X / w - 0.5) * 2.0, (Y / h - 0.5) * 2.0
            rad = np.hypot(u, v)
            th = np.arctan2(v, u)
            spokes = N(8, 256, 1.2, seed + 4)[0]
            sp = spokes[((th / (2 * math.pi) + 0.5) * 255.0).astype(np.int32) % 256]
            rad = rad / (0.72 + 0.28 * sp) if kind == "blast" else rad / (0.82 + 0.18 * sp)
        val = 1.0 - rad + (nb - 0.5) * 0.35 + (nm - 0.5) * 0.18
        core = smooth((val - 0.42) / 0.38)
        halo = smooth((val - 0.06) / 0.55)
        a = np.maximum(core * 0.93, halo * 0.5 * (0.55 + 0.45 * nf))
        c = CHAR + (SOOT - CHAR) * core[..., None]
        if kind == "hit":                        # energy hit: a pale ash heart
            ash = smooth((0.16 - rad) / 0.1) * (0.6 + 0.4 * nf)
            c = c + (rgb("#77706a") - c) * ash[..., None]
        fleck = smooth((nf - 0.8) / 0.1) * halo * 0.5      # spatter
        a = np.maximum(a, fleck)
        return np.clip(c, 0, 1), a * edge_window(h, w, 6.0)
    return fn


def oil(tint="#0b0a09", drops=7):
    def fn(w, h, seed):
        r = np.random.default_rng(seed)
        Y, X = grid(h, w)
        body, val, rad = blob(h, w, seed, rough=0.75, soft=0.05, level=0.5, ax=0.92, ay=0.92)
        rim = smooth((val - 0.5) / 0.05) * (1.0 - smooth((val - 0.58) / 0.08))
        nm = N(h, w, 2.2, seed + 6)
        a = body * (0.68 + 0.16 * nm) + rim * 0.2
        for _ in range(drops):
            ang, rr = r.uniform(0, 2 * math.pi), r.uniform(0.55, 0.9)
            cx, cy = w / 2 + math.cos(ang) * rr * w * 0.45, h / 2 + math.sin(ang) * rr * h * 0.45
            a = np.maximum(a, cover(np.hypot(X - cx, Y - cy) - r.uniform(1.5, 5.0), 1.0) * r.uniform(0.45, 0.75))
        halo = ndi.gaussian_filter(body, 7.0) * 0.22              # soaked-in edge
        a = np.maximum(a, halo)
        c = flat(rgb(tint), h, w) * (0.8 + 0.5 * nm)[..., None]
        return np.clip(c, 0, 1), np.clip(a, 0, 0.9) * edge_window(h, w, 5.0)
    return fn


def scuff_drag(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    nh = N(h, w, 1.4, seed + 1, stretch=(0.03, 1.0))
    dark, bright = np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)
    for i in range(22):
        y0 = r.uniform(10, h - 10)
        x0 = r.uniform(8, w * 0.5)
        ln = r.uniform(w * 0.25, w * 0.85)
        x1 = min(x0 + ln, w - 8)
        y1 = y0 + r.normal(0, 2.0)
        d, t = seg(X, Y, x0, y0, x1, y1)
        th = r.uniform(0.8, 4.5) if i % 3 else r.uniform(0.6, 1.2)
        s = np.clip(1.0 - d / th, 0, 1) * np.clip(np.sin(np.clip(t, 0, 1) * math.pi), 0, 1) ** 0.6 * (0.35 + 0.65 * nh)
        if i % 3:
            dark = np.maximum(dark, s * r.uniform(0.35, 0.7))
        else:
            bright = np.maximum(bright, s * r.uniform(0.4, 0.75))
    c = flat(rgb("#0d0d10"), h, w)
    c, a = over(c, dark, flat(BARE, h, w), bright)
    return c, a * edge_window(h, w, 5.0)


def scuff_arc(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    cx, cy = -w * 0.15, h * 1.15                 # swing centre outside the cell (lower left)
    rad = np.hypot(X - cx, Y - cy)
    th = np.arctan2(cy - Y, X - cx)
    na = N(h, w, 1.5, seed + 1)
    dark, bright = np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)
    for i in range(12):
        r0 = r.uniform(w * 0.45, w * 1.25)
        tw = r.uniform(0.8, 3.8)
        t0, t1 = sorted(r.uniform(0.12, 1.35, 2))
        if t1 - t0 < 0.25:
            t1 = t0 + 0.25
        along = np.clip((th - t0) / (t1 - t0), 0, 1)
        s = np.clip(1.0 - np.abs(rad - r0) / tw, 0, 1) * np.clip(np.sin(along * math.pi), 0, 1) ** 0.7 * (0.3 + 0.7 * na)
        if i % 3:
            dark = np.maximum(dark, s * r.uniform(0.35, 0.65))
        else:
            bright = np.maximum(bright, s * r.uniform(0.4, 0.7))
    c, a = over(flat(rgb("#0d0d10"), h, w), dark, flat(BARE, h, w), bright)
    return c, a * edge_window(h, w, 8.0)


def dust_edge(w, h, seed):
    """Dense along the top edge (push that edge against the wall), fading out
    toward the room. Tiles end to end along its length."""
    Y, X = grid(h, w)
    n = N(h, w, 2.2, seed + 1)
    nf = N(h, w, 1.0, seed + 2, lo=0.08)
    a = np.clip(1.0 - Y / (h * (0.55 + 0.45 * n)), 0, 1) ** 1.5 * (0.42 + 0.1 * nf)
    a *= np.clip((h - Y) / 6.0, 0, 1)
    return flat(DUST, h, w) * (0.9 + 0.2 * n)[..., None], a


def handprint(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    s = w / 80.0
    d = np.hypot((X - 40 * s) / (17 * s), (Y - 66 * s) / (19 * s)) - 1.0          # palm
    m = cover(d * 14 * s, 1.5)
    fingers = [((24, 52), (15, 22), 4.6), ((33, 47), (30, 9), 4.9), ((43, 46), (45, 7), 5.0), ((52, 49), (58, 14), 4.6), ((57, 66), (72, 50), 5.2)]
    for (ax, ay), (bx, by), rr in fingers:
        dd, t = seg(X, Y, ax * s, ay * s, bx * s, by * s)
        m = np.maximum(m, cover(dd - rr * s, 1.2))
        m *= 1.0 - 0.75 * cover(np.abs(dd - 0) * 0 + np.abs(t - 0.52) * 60 - 2.0) * (dd < rr * s + 2)   # knuckle crease
    n1, n2 = N(h, w, 1.6, seed + 1), N(h, w, 1.0, seed + 2, lo=0.08)
    m = m * smooth((n1 * 0.9 + n2 * 0.5 - 0.42) / 0.35)          # patchy contact
    smear = ndi.gaussian_filter1d(np.roll(m, 5, 0), 5.0, axis=0) * 0.45       # dragged down as the hand slid
    a = np.maximum(m * 0.82, smear) * (0.8 + 0.2 * n2)
    return flat(SOOT, h, w) + 0.03, a * edge_window(h, w, 4.0)


def tally(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    core, shade = np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)

    def stroke(x0, y0, x1, y1):
        nonlocal core, shade
        d, t = seg(X, Y, x0, y0, x1, y1)
        wob = 0.75 + 0.5 * r.random()
        core = np.maximum(core, np.clip(1.0 - d / wob, 0, 1) * (0.7 + 0.3 * np.clip(np.sin(t * math.pi), 0, 1) ** 0.3))
        d2, _ = seg(X, Y, x0 + 1.1, y0 + 1.1, x1 + 1.1, y1 + 1.1)
        shade = np.maximum(shade, np.clip(1.0 - d2 / (wob + 0.4), 0, 1))
    x = 14.0
    top, bot = 14.0, h - 14.0
    for g in range(3):
        n = 4 if g < 2 else 3
        xs = []
        for i in range(n):
            xx = x + i * 8.5 + r.normal(0, 0.8)
            xs.append(xx)
            stroke(xx + r.normal(0, 1.2), top + r.uniform(0, 5), xx + r.normal(0, 1.2), bot - r.uniform(0, 5))
        if n == 4:
            stroke(xs[0] - 5, bot - 8 - r.uniform(0, 5), xs[-1] + 5, top + 8 + r.uniform(0, 5))
        x += n * 8.5 + 11.0
    c, a = over(flat(rgb("#07080a"), h, w), shade * 0.6, flat(rgb("#b9c1cb"), h, w), core * 0.9)
    return c, a * edge_window(h, w, 4.0)


def bullet_pits(w, h, seed):
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    c = flat(SOOT, h, w)
    a = np.zeros((h, w), np.float32)
    nf = N(h, w, 1.0, seed + 1, lo=0.08)
    for i in range(9):
        cx, cy = r.uniform(22, w - 22), r.uniform(22, h - 22)
        if i < 5:                                   # a burst walks across
            cx, cy = 26 + i * (w - 52) / 4.0 + r.normal(0, 5), h * 0.5 + r.normal(0, 14)
        rr = r.uniform(3.0, 6.5)
        d = np.hypot(X - cx, Y - cy)
        burn = np.clip(1.0 - d / (rr * 3.2), 0, 1) ** 1.6 * 0.6 * (0.6 + 0.4 * nf)
        c, a = over(c, a, flat(CHAR * 0.6, h, w), burn)
        rim = cover(np.abs(d - rr) - 1.1, 0.9) * np.clip(0.5 - ((X - cx) + (Y - cy)) / (2.5 * rr), 0, 1)   # lit lip, upper left
        c, a = over(c, a, flat(rgb("#aab3be"), h, w), rim * 0.9)
        pit = cover(d - rr + 0.8, 0.9)
        c, a = over(c, a, flat(rgb("#050506"), h, w), pit * 0.95)
        low = cover(np.abs(d - rr * 0.55) - 0.8, 0.8) * np.clip(0.5 + ((X - cx) + (Y - cy)) / (2.0 * rr), 0, 1)   # far wall of the pit catches light
        c, a = over(c, a, flat(rgb("#4a5058"), h, w), low * 0.7)
    return c, a * edge_window(h, w, 4.0)


# ---------------------------------------------------------------- the Lit Door (CLAUDE PROPOSAL)
def _emblem_art(w, h, seed):
    """Flat heraldry, no wear: returns (rgb, alpha)."""
    cv = Canvas(w, h, wrap_x=False, seed=seed)
    Y, X = cv.Y, cv.X
    cx = w / 2.0
    x = X - cx
    top, bot = 20.0, h - 34.0
    hw = w / 2.0 - 22.0
    rise = hw * 1.42
    y_spring = top + rise
    y_sh = h - 150.0
    cc = (rise * rise - hw * hw) / (2 * hw)
    R = hw + cc
    head = np.where(Y < y_spring, np.maximum(np.hypot(x - cc, Y - y_spring), np.hypot(x + cc, Y - y_spring)) - R, -1e3)
    hyp = math.hypot(hw, bot - y_sh)
    foot = (np.abs(x) * (bot - y_sh) + (Y - y_sh) * hw - hw * (bot - y_sh)) / hyp
    field = np.maximum(np.maximum(np.abs(x) - hw, head), foot)
    c = flat(OX, h, w)
    a = cover(field)

    def put(mask, col):
        nonlocal c
        c = c * (1 - mask[..., None]) + np.asarray(col, np.float32) * mask[..., None]

    inside = cover(field + 24.0)
    put(cover(field + 30.0) * (1 - cover(field + 36.0)) * 0 + cover(np.abs(field + 13.0) - 3.5), BRASS)      # border line
    put(cover(np.abs(field + 21.5) - 1.0), BRASS_D)
    # light spilling from the threshold: five bone rays fanning down
    y_thr = 410.0
    ax, ay = 0.0, 318.0
    phi = np.degrees(np.arctan2(x - ax, Y - ay))
    rays = np.zeros((h, w), np.float32)
    for k in (-30.0, -15.0, 0.0, 15.0, 30.0):
        rays = np.maximum(rays, cover((np.abs(phi - k) - 4.3) * np.hypot(x - ax, Y - ay) * math.pi / 180.0))
    put(rays * cover(y_thr + 12.0 - Y) * inside, BONE)
    # the doorway: bone light inside a brass frame, a second thin line outside
    door = cv.arch(cx, y_thr, 116.0, 150.0, 96.0)
    upper = cover(Y - (y_thr + 0.5))
    put(cover(np.abs(door - 20.0) - 1.6) * upper, BRASS)
    put(cover(np.abs(door - 5.5) - 5.5) * cover(Y - (y_thr + 6.0)), BRASS)
    put(cover(door), BONE)
    # radiance: brass rays standing off the arch head
    d_door = door
    ox, oy = cx, y_thr - 150.0
    rad = np.zeros((h, w), np.float32)
    for i, deg in enumerate((-62.0, -41.0, -20.5, 0.0, 20.5, 41.0, 62.0)):
        dx_, dy_ = math.sin(math.radians(deg)), -math.cos(math.radians(deg))
        t0 = 0.0
        for t in range(20, 400):
            xi, yi = int(ox + dx_ * t), int(oy + dy_ * t)
            if not (0 <= xi < w and 0 <= yi < h) or d_door[yi, xi] > 31.0:
                t0 = float(t)
                break
        ln = 46.0 if i % 2 else 30.0
        d, t = seg(X, Y, ox + dx_ * t0, oy + dy_ * t0, ox + dx_ * (t0 + ln), oy + dy_ * (t0 + ln))
        rad = np.maximum(rad, cover(d - (5.2 * (1.0 - t) + 0.9)))
    put(rad * inside, BRASS)
    # the leaves of the door, swung wide (brass, a bone pull on each)
    for s in (-1.0, 1.0):
        pts = [(cx + s * 72, 268), (cx + s * 72, y_thr), (cx + s * 122, y_thr + 28), (cx + s * 122, 290)]
        put(poly(w, h, pts), BRASS_D)
        inner = [(cx + s * 79, 283), (cx + s * 79, y_thr - 8), (cx + s * 115, y_thr + 12), (cx + s * 115, 301)]
        put(poly(w, h, inner), BRASS)
        put(poly(w, h, [(cx + s * 84, 296), (cx + s * 84, y_thr - 21), (cx + s * 110, y_thr - 6), (cx + s * 110, 311)]), BRASS_D)
        put(cover(np.hypot(X - (cx + s * 104), Y - 362.0) - 4.2), BONE)
    # plinth blocks under the jambs, and a keystone lozenge above
    for s in (-1.0, 1.0):
        put(cover(np.maximum(np.abs(X - (cx + s * 63.5)) - 11.0, np.abs(Y - (y_thr + 4.0)) - 7.0)), BRASS_L)
    put(cover(np.abs(x) + np.abs(Y - 72.0) * 0.62 - 11.0), BONE)
    return c, a


def emblem(w, h, seed):
    c, a = _emblem_art(w, h, seed)
    nb, nm, nf = N(h, w, 3.0, seed + 1), N(h, w, 2.0, seed + 2), N(h, w, 1.0, seed + 3, lo=0.07)
    nv = N(h, w, 1.5, seed + 4, stretch=(1.0, 0.04))
    Y, X = grid(h, w)
    c = c * (0.90 + 0.16 * (nb - 0.5) + 0.07 * (nv - 0.5) + 0.05 * (nf - 0.5))[..., None]       # brushed enamel
    grime = np.clip((Y / h - 0.45) * 0.5, 0, 0.3) * (0.4 + 0.6 * nm) + 0.25 * smooth((nv - 0.72) / 0.2) * nm
    c = c * (1 - grime[..., None]) + GRIME * grime[..., None]
    flake = smooth((nm * 0.6 + N(h, w, 1.6, seed + 5, lo=0.03) * 0.55 + nf * 0.25 - 1.07) / 0.05)
    a = a * (1.0 - flake) * 0.97
    return np.clip(c, 0, 1), a


# ---------------------------------------------------------------- the Order's white (CLAUDE PROPOSAL)
def whitewash(w, h, seed, box=None, roller=62.0, drips=6, col=WASH):
    """A slab of white rolled on in vertical passes: lap marks, dry ends,
    missed slivers, runs from the bottom edge. Returns (rgb, alpha)."""
    r = np.random.default_rng(seed)
    Y, X = grid(h, w)
    x0, y0, x1, y1 = box or (6.0, 6.0, w - 6.0, h - 44.0)
    nv = N(h, w, 1.5, seed + 1, stretch=(1.0, 0.035))
    nb = N(h, w, 3.0, seed + 2)
    nf = N(h, w, 1.0, seed + 3, lo=0.08)
    a = np.zeros((h, w), np.float32)
    lap = np.zeros((h, w), np.float32)
    x = x0
    strips = []
    while x < x1 - 4:
        rw = roller * r.uniform(0.85, 1.12)
        if x1 - (x + rw) < roller * 0.4:
            rw = x1 - x
        t = y0 + r.uniform(-1, 1) * 5 + (r.uniform(4, 16) if r.random() < 0.25 else 0.0)
        b = y1 + r.uniform(-1, 1) * 8 - (r.uniform(6, 22) if r.random() < 0.2 else 0.0)
        ex = np.clip(np.minimum(X - x + 2.0, x + rw + 2.0 - X) / 2.5, 0, 1)
        ey = np.clip(np.minimum((Y - t) / 9.0, (b - Y) / 12.0), 0, 1)
        s = ex * smooth((ey * 1.5 + (nv - 0.5) * 0.9 + (nf - 0.5) * 0.3 - 0.25) / 0.4) * np.clip(ey * 5.0, 0, 1) * r.uniform(0.9, 1.0)
        lap += s
        a = np.maximum(a, s)
        strips.append((x, x + rw, b))
        x += rw - r.uniform(0.5, 3.0) + (r.uniform(3.0, 6.0) if r.random() < 0.22 else 0.0)
    for _ in range(drips):
        sx0, sx1, b = strips[int(r.integers(len(strips)))]
        xd = r.uniform(sx0 + 5, sx1 - 5)
        ln = r.uniform(14, max(16.0, h - b - 8.0))
        xe = xd + r.normal(0, 1.0)
        d, t = seg(X, Y, xd, b - 10.0, xe, b + ln)
        run = cover(d - (1.3 + 0.5 * t), 0.8)
        bead = cover(np.hypot(X - xe, Y - (b + ln)) - 2.6, 0.8)
        a = np.maximum(a, np.maximum(run, bead) * 0.97)
    thick = 0.88 + 0.12 * nv * (0.6 + 0.4 * nb)
    thick = thick + 0.05 * np.clip(lap - 1.0, 0, 1)             # double coat where passes overlap
    a = np.clip(a * np.clip(thick, 0, 1), 0, 0.985)
    c = flat(col, h, w) * (0.93 + 0.07 * nv + 0.04 * (nb - 0.5))[..., None]
    return np.clip(c, 0, 1), a


def paintout_emblem(w, h, seed):
    ec, ea = emblem(w, h, seed_of("emblem_lit_door"))
    wc, wa = whitewash(w, h, seed, box=(5.0, 5.0, w - 5.0, h - 92.0), drips=9)
    ghost = ndi.gaussian_filter(ea, 1.2) * (0.10 + 0.09 * N(h, w, 2.5, seed + 8))
    art, _ = _emblem_art(w, h, 0)
    wc = wc * (1 - ghost[..., None]) + (art * 0.75 + 0.1) * ghost[..., None]
    return over(ec, ea, wc, wa)


def paintout(w, h, seed):
    return whitewash(w, h, seed, drips=max(3, w // 70))


def order_text(lines, chars, glyph_px, ground=True):
    def fn(w, h, seed):
        if ground:
            c, a = whitewash(w, h, seed, box=(5.0, 5.0, w - 5.0, h - 30.0), drips=3)
        else:
            c, a = flat(INK, h, w), np.zeros((h, w), np.float32)
        t = paragraph_mask(lines=lines, chars=chars, height_px=glyph_px, seed=seed % 97 + 3)
        mw, mh = w - 44, h - (66 if ground else 28)
        if t.shape[1] > mw or t.shape[0] > mh:
            k = min(mw / t.shape[1], mh / t.shape[0])
            t = np.asarray(Image.fromarray((t * 255).astype(np.uint8)).resize((int(t.shape[1] * k), int(t.shape[0] * k)), Image.LANCZOS), np.float32) / 255.0
        m = np.zeros((h, w), np.float32)
        x0 = (w - t.shape[1]) // 2
        y0 = 20 if ground else (h - t.shape[0]) // 2
        m[y0:y0 + t.shape[0], x0:x0 + t.shape[1]] = t
        n1, n2 = N(h, w, 2.0, seed + 5), N(h, w, 1.0, seed + 6, lo=0.08)
        ink = smooth((ndi.gaussian_filter(m, 0.6) - 0.5 + (n1 - 0.5) * 0.18 + (n2 - 0.5) * 0.14) / 0.3 + 0.5) * (0.86 + 0.12 * n1)
        if not ground:
            ink *= 0.96
        return over(c, a, flat(INK, h, w), ink)
    return fn


# ---------------------------------------------------------------- layout
def _stencils():
    out = []
    spec = [("stencil_palmer", "PALMER", 0.36, ("",)), ("stencil_bay_01", "BAY 01", 0.30, ("", "y")),
            ("stencil_hangar", "HANGAR", 0.30, ("",)), ("stencil_keep_clear", "KEEP CLEAR", 0.20, ("", "y")),
            ("stencil_fuel", "FUEL", 0.24, ("", "r", "y")), ("stencil_no_step", "NO STEP", 0.15, ("", "r", "y")),
            ("stencil_deck_1", "DECK 1", 0.26, ("",)), ("stencil_cargo", "CARGO", 0.24, ("",)),
            ("stencil_watch", "WATCH", 0.24, ("",))]
    for i in range(1, 13):
        spec.append(("num_%02d" % i, "%02d" % i, 0.28, ("",)))
    for name, text, cap_m, variants in spec:
        cap = cap_m * PPM
        w, h = text_size(text, cap, 14)
        for sfx in variants:
            out.append((name + ("_" + sfx if sfx else ""), w, h, None, stencil(text, cap, sfx)))
    return out


# (name, width px, height px, size in metres or None for px / 256, painter)
GROUP_1 = _stencils() + [
    ("arrow", 232, 104, None, arrow("")),
    ("arrow_r", 232, 104, None, arrow("r")),
    ("arrow_y", 232, 104, None, arrow("y")),
    ("chevrons", 512, 64, None, chevrons(HAZ, BLACK)),
    ("chevrons_r", 512, 64, None, chevrons(OX, BONE)),
    ("caution_corner", 128, 128, None, caution_corner),
    ("leak_1", 96, 256, (0.375, 1.0), leak("grime", 2)),
    ("leak_2", 128, 400, (0.5, 1.6), leak("rust", 3)),
    ("leak_3", 144, 512, (0.6, 2.5), leak("mixed", 4)),
    ("leak_4", 80, 448, (0.3, 2.0), leak("pale", 2)),
    ("rust_1", 168, 224, (0.65, 0.87), rust(True)),
    ("rust_2", 240, 136, (0.95, 0.54), rust(False)),
    ("rust_3", 136, 136, (0.5, 0.5), rust(False)),
    ("scorch_1", 272, 272, (1.4, 1.4), scorch("blast")),
    ("scorch_2", 176, 176, (0.75, 0.75), scorch("hit")),
    ("scorch_3", 208, 320, (1.0, 1.55), scorch("lick")),
    ("oil_1", 256, 200, (1.1, 0.86), oil()),
    ("oil_2", 176, 176, (0.7, 0.7), oil("#0d0b08", 5)),
    ("oil_3", 304, 152, (1.4, 0.7), oil("#08090b", 9)),
    ("scuff_1", 384, 104, (1.5, 0.4), scuff_drag),
    ("scuff_2", 200, 200, (0.85, 0.85), scuff_arc),
    ("dust_edge", 256, 64, (2.0, 0.5), dust_edge),
    ("emblem_lit_door", 384, 616, (1.5, 2.40625), emblem),
    ("paintout_emblem", 384, 616, (1.5, 2.40625), paintout_emblem),
    ("paintout_1", 512, 264, (2.0, 1.03), paintout),
    ("paintout_2", 256, 264, (1.0, 1.03), paintout),
    ("order_text_1", 336, 256, (1.3125, 1.0), order_text(6, 18, 20, True)),
    ("order_text_2", 320, 176, (1.25, 0.6875), order_text(6, 20, 18, False)),
    ("order_text_3", 176, 368, (0.6875, 1.4375), order_text(12, 9, 18, True)),
    ("handprint_soot", 80, 96, (0.2, 0.24), handprint),
    ("tally_marks", 144, 72, (0.36, 0.18), tally),
    ("bullet_pits", 176, 144, (0.69, 0.56), bullet_pits),
]
GROUPS = [GROUP_1]
# same picture under a second name
ALIASES = {n + "_w": n for n, *_ in GROUP_1 if n.startswith(("stencil_", "num_", "arrow")) and not n.endswith(("_r", "_y"))}


def pack(groups):
    """Shelf packer. Group 1 is sorted by height once; later groups keep going
    from where the previous one stopped, so nothing already placed moves."""
    rects = {}
    x, y, shelf = PAD, PAD, 0
    for g in groups:
        for name, w, h, m, fn in sorted(g, key=lambda e: (-e[2], -e[1], e[0])):
            if x + w + PAD > SIZE:
                x, y, shelf = PAD, y + shelf + PAD, 0
            assert y + h + PAD <= SIZE, "decal atlas overflow at %s" % name
            rects[name] = (x, y, w, h)
            x += w + PAD
            shelf = max(shelf, h)
    return rects, y + shelf + PAD


def build(preview=None):
    rects, used = pack(GROUPS)
    atlas = np.zeros((SIZE, SIZE, 4), np.float32)
    info = {}
    for g in GROUPS:
        for name, w, h, m, fn in g:
            c, a = fn(w, h, seed_of(name))
            assert c.shape == (h, w, 3) and a.shape == (h, w), (name, c.shape, a.shape)
            x, y, _, _ = rects[name]
            atlas[y:y + h, x:x + w, :3] = bleed(np.clip(c, 0, 1), a)
            atlas[y:y + h, x:x + w, 3] = np.clip(a, 0, 1)
            info[name] = {"uv": [x / SIZE, y / SIZE, (x + w) / SIZE, (y + h) / SIZE],
                          "m": [round(v, 4) for v in (m or (w / PPM, h / PPM))], "px": [x, y, w, h]}
    for alias, src in ALIASES.items():
        info[alias] = dict(info[src])
    atlas[..., :3] = bleed(atlas[..., :3], atlas[..., 3], 0.004)
    img = (np.clip(atlas, 0, 1) * 255 + 0.5).astype(np.uint8)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, "cr_decal.png"), optimize=True)
    json.dump({"size": [SIZE, SIZE], "px_per_m": PPM, "used_px": used, "decals": info},
              open(os.path.join(OUT, "cr_decal.json"), "w"), indent=1)
    print("cr_decal: %d decals (+%d aliases), %d of %d rows used" % (len(info) - len(ALIASES), len(ALIASES), used, SIZE))
    if preview:
        os.makedirs(preview, exist_ok=True)
        for bg, tag in ((rgb("#2c3644"), "steel"), (rgb("#b5a98f"), "ivory")):
            comp = atlas[..., :3] * atlas[..., 3:] + bg * (1 - atlas[..., 3:])
            Image.fromarray((comp * 255 + 0.5).astype(np.uint8)).save(os.path.join(preview, "atlas_%s.png" % tag))
    return info


if __name__ == "__main__":
    a = sys.argv[1:]
    build(a[a.index("--preview") + 1] if "--preview" in a else None)
