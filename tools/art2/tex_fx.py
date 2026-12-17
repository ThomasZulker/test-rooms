"""Effect textures for Fx2 (scripts/art/fx2.gd). All small, all generated here.
    python3 tools/art2/tex_fx.py        -> assets/art2/fx/*.png

  fx_atlas.png   256x256 L8, 2x2 cells of 128 px, stored as sqrt(intensity):
                   (0,0) glow   soft lamp halo: hot core + wide skirt
                   (1,0) puff   cloudy soft blob (steam, smoke)
                   (0,1) ring   thin soft ring (drip splash)
                   (1,1) spark  tight hot dot (sparks, drops, motes, embers)
  fx_noise.png   128x128 RGB, tileable: R broad fbm, G fine fbm, B vertical streaks
  fx_hex.png     128x128 L8, tileable hex cell edges; one tile = sqrt(3) x 3 hex sides
  fx_fan.png     128x128 RGBA, six swept blades + hub
  fx_glyphs.png  128x128 L8, 4x4 invented data glyphs (Claude proposal: not any real script)
"""
import math, os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "art2", "fx")


def save(name, a, mode=None):
    a = np.clip(a, 0.0, 1.0)
    img = Image.fromarray((a * 255.0 + 0.5).astype(np.uint8), mode)
    img.save(os.path.join(OUT, name), optimize=True)
    print(name, img.size, img.mode)


def smooth(t):
    return t * t * (3.0 - 2.0 * t)


def value_noise(n, freq, rng, fy=None):
    """Tileable value noise, n x n pixels, freq cells across (fy cells down)."""
    fy = fy or freq
    g = rng.random((fy, freq))
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    gx, gy = x * freq / n, y * fy / n
    x0, y0 = np.floor(gx).astype(int), np.floor(gy).astype(int)
    tx, ty = smooth(gx - x0), smooth(gy - y0)
    x1, y1 = (x0 + 1) % freq, (y0 + 1) % fy
    x0, y0 = x0 % freq, y0 % fy
    return (g[y0, x0] * (1 - tx) + g[y0, x1] * tx) * (1 - ty) + (g[y1, x0] * (1 - tx) + g[y1, x1] * tx) * ty


def fbm(n, freq, octaves, rng, gain=0.5, fy=None):
    a, amp, tot = np.zeros((n, n)), 1.0, 0.0
    f, f2 = freq, fy or freq
    for _ in range(octaves):
        a += amp * value_noise(n, f, rng, f2)
        tot += amp
        amp *= gain
        f *= 2
        f2 *= 2
    a /= tot
    return (a - a.min()) / (a.max() - a.min())


def radial(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    c = (n - 1) / 2.0
    dx, dy = (x - c) / (n / 2.0), (y - c) / (n / 2.0)
    return np.sqrt(dx * dx + dy * dy), np.arctan2(dy, dx), dx, dy


def atlas():
    n = 128
    rng = np.random.default_rng(7)
    r, ang, dx, dy = radial(n)
    edge = np.clip((1.0 - r) / 0.25, 0.0, 1.0)             # everything reaches zero at the cell edge
    # glow: a small hot core, a body, and a long faint skirt
    glow = 0.40 * np.exp(-(r / 0.08) ** 2) + 0.42 * np.exp(-(r / 0.30) ** 2) + 0.18 * np.clip(1.0 - r, 0, 1) ** 2.2
    glow *= smooth(edge)
    # puff: a soft ball broken up by noise, lobed outline
    nz = fbm(n, 3, 4, rng)
    nz2 = fbm(n, 6, 3, rng)
    rr = r * (1.0 + 0.32 * (nz - 0.5) * 2.0) + 0.10 * (nz2 - 0.5)
    puff = smooth(np.clip((0.88 - rr) / 0.6, 0, 1)) * (0.62 + 0.38 * nz2)      # a broad plateau, soft rim
    puff *= smooth(np.clip((1.0 - r) / 0.3, 0, 1))
    puff = puff ** 2            # the atlas is stored as a square root; keep the plateau after it
    # ring: thin, slightly uneven
    ring = np.exp(-((r - 0.72) / 0.055) ** 2) * (0.75 + 0.25 * np.sin(ang * 5.0 + 1.3)) + 0.12 * np.exp(-((r - 0.5) / 0.12) ** 2)
    ring *= smooth(edge)
    # spark: tight core with a short soft tail
    spark = 0.85 * np.exp(-(r / 0.16) ** 2) + 0.25 * np.exp(-(r / 0.42) ** 2)
    spark *= smooth(edge)
    A = np.zeros((2 * n, 2 * n))
    A[0:n, 0:n], A[0:n, n:], A[n:, 0:n], A[n:, n:] = glow, puff, ring, spark
    save("fx_atlas.png", np.sqrt(np.clip(A, 0, 1)), "L")


def noise():
    n = 128
    rng = np.random.default_rng(21)
    r = fbm(n, 3, 5, rng, 0.55)
    g = fbm(n, 6, 4, rng, 0.6)
    b = fbm(n, 12, 3, rng, 0.5, fy=2)                      # stretched along v: streaks
    r = np.clip((r - 0.5) * 1.5 + 0.5, 0, 1)
    g = np.clip((g - 0.5) * 1.4 + 0.5, 0, 1)
    save("fx_noise.png", np.dstack([r, g, b]), "RGB")


def hexes():
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    px, py = (x + 0.5) / n * math.sqrt(3.0), (y + 0.5) / n * 3.0        # hex side = 1, pointy top
    best = np.full((n, n), 9.0)
    second = np.full((n, n), 9.0)
    for j in range(-1, 4):
        for i in range(-1, 3):
            cx = (i + 0.5 * (j % 2)) * math.sqrt(3.0)
            cy = j * 1.5
            d = np.hypot(px - cx, py - cy)
            sw = d < best
            second = np.where(sw, best, np.minimum(second, d))
            best = np.where(sw, d, best)
    e = (second - best) * 0.5                               # distance to the cell edge
    line = np.exp(-(e / 0.05) ** 2) + 0.25 * np.exp(-(e / 0.16) ** 2)
    cell = 0.10 * np.clip(1.0 - best / 0.9, 0, 1)           # faint fill, brighter at the centre
    save("fx_hex.png", np.clip(line + cell, 0, 1), "L")


def fan():
    n = 128
    ss = 3
    m = n * ss
    r, ang, dx, dy = radial(m)
    blades = 6
    a = (ang + r * 1.1) % (2 * math.pi / blades) / (2 * math.pi / blades)     # swept
    width = 0.62 - 0.18 * r
    inb = (np.abs(a - 0.5) < width * 0.5) & (r > 0.2) & (r < 0.93)
    shade = 0.55 + 0.45 * (a - (0.5 - width * 0.5)) / width                 # leading edge darker
    hub = r < 0.24
    cap = r < 0.1
    rim = (r > 0.93) & (r < 0.99)
    col = np.zeros((m, m, 4))
    steel = np.array([0.30, 0.34, 0.40])
    brass = np.array([0.70, 0.54, 0.24])
    col[inb, :3] = steel[None, :] * shade[inb][:, None]
    col[inb, 3] = 1.0
    col[rim, :3] = steel * 0.5
    col[rim, 3] = 1.0
    col[hub, :3] = steel * 0.8
    col[hub, 3] = 1.0
    col[cap, :3] = brass
    col = col.reshape(n, ss, n, ss, 4).mean((1, 3))
    save("fx_fan.png", col, "RGBA")


def glyphs():
    """Sixteen invented glyphs: strokes between nodes of a 3x4 lattice."""
    cell, grid, ss = 32, 4, 4
    rng = np.random.default_rng(1234)
    n = cell * grid
    img = Image.new("L", (n * ss, n * ss), 0)
    from PIL import ImageDraw
    dr = ImageDraw.Draw(img)
    nodes = [(cx, cy) for cy in range(4) for cx in range(3)]
    for gi in range(grid * grid):
        ox, oy = (gi % grid) * cell * ss, (gi // grid) * cell * ss
        def P(node):
            return (ox + (7 + node[0] * 9) * ss, oy + (5 + node[1] * 7.4) * ss)
        if gi == 0:
            continue                                         # glyph 0 = blank
        k = int(rng.integers(3, 6))
        cur = nodes[int(rng.integers(0, len(nodes)))]
        for _ in range(k):
            cand = [q for q in nodes if q != cur and abs(q[0] - cur[0]) <= 2 and abs(q[1] - cur[1]) <= 2 and (q[0] == cur[0] or q[1] == cur[1] or abs(q[0] - cur[0]) == abs(q[1] - cur[1]))]
            nxt = cand[int(rng.integers(0, len(cand)))]
            dr.line([P(cur), P(nxt)], fill=255, width=int(2.6 * ss))
            cur = nxt if rng.random() < 0.7 else nodes[int(rng.integers(0, len(nodes)))]
        if rng.random() < 0.5:
            d = nodes[int(rng.integers(0, len(nodes)))]
            x, y = P(d)
            dr.ellipse([x - 2.2 * ss, y - 2.2 * ss, x + 2.2 * ss, y + 2.2 * ss], fill=255)
    a = np.asarray(img, dtype=np.float64) / 255.0
    a = a.reshape(n, ss, n, ss).mean((1, 3))
    save("fx_glyphs.png", a, "L")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    atlas()
    noise()
    hexes()
    fan()
    glyphs()
