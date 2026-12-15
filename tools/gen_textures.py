"""Generates the door textures (tileable, 256x256): albedo + normal map per material.
Run: python3 tools/gen_textures.py  (needs numpy, scipy, pillow). Writes textures/*.png.
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

N = 256
rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(__file__), "..", "textures")
os.makedirs(OUT, exist_ok=True)


def noise(scale, aniso=(1.0, 1.0)):
    """Tileable fractal-ish noise: white noise low-passed in the frequency domain."""
    w = rng.standard_normal((N, N))
    fy = np.fft.fftfreq(N)[:, None] * aniso[0]
    fx = np.fft.fftfreq(N)[None, :] * aniso[1]
    f = np.sqrt(fx * fx + fy * fy)
    filt = np.exp(-(f * scale) ** 2)
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * filt))
    out -= out.min()
    return out / out.max()


def grooves(period, width=2.0, axis_x=True, axis_y=True, offset=0):
    """1 in the panel seams, 0 elsewhere (soft edges), tileable when period divides N."""
    y, x = np.mgrid[0:N, 0:N]
    g = np.zeros((N, N))
    if axis_x:
        d = np.abs(((x + offset) % period) - period / 2.0)
        g = np.maximum(g, np.clip((width - np.abs(d - period / 2.0)) / width, 0, 1))
    if axis_y:
        d = np.abs(((y + offset) % period) - period / 2.0)
        g = np.maximum(g, np.clip((width - np.abs(d - period / 2.0)) / width, 0, 1))
    return g


def rivets(period, r=3.0, inset=10):
    y, x = np.mgrid[0:N, 0:N]
    h = np.zeros((N, N))
    for cy in range(0, N, period):
        for cx in range(0, N, period):
            for oy in (inset, period - inset):
                for ox in (inset, period - inset):
                    px, py = (cx + ox) % N, (cy + oy) % N
                    dx = np.minimum(np.abs(x - px), N - np.abs(x - px))
                    dy = np.minimum(np.abs(y - py), N - np.abs(y - py))
                    d = np.sqrt(dx * dx + dy * dy)
                    h = np.maximum(h, np.clip(1 - (d / r) ** 2, 0, 1))
    return np.sqrt(h)


def normal_map(height, strength):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(height)])   # OpenGL-style (Godot), +Y up
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, albedo, height, strength):
    Image.fromarray((np.clip(albedo, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_albedo.png"))
    Image.fromarray(normal_map(height, strength)).save(os.path.join(OUT, name + "_normal.png"))


def wear(seams, amount):
    """Lighter, scuffed edges next to seams; grime in the seams."""
    near = ndimage.uniform_filter(seams, 7, mode="wrap")
    return np.clip(near * 2.0 - seams, 0, 1) * amount


# --- Metal plating (collar and frame): brushed grey plates, seams, rivets, grime.
brushed = noise(2.0, aniso=(1.0, 0.04))
blotch = noise(40.0)
seams = grooves(128, 2.5)
riv = rivets(128, 3.5, 12)
base = 0.42 + 0.10 * brushed + 0.10 * (blotch - 0.5)
base += wear(seams, 0.18)
base -= seams * 0.25
base -= (1 - blotch) ** 3 * 0.12                      # grime patches
base += riv * 0.15
alb = np.dstack([base * 0.95, base * 0.98, base * 1.05])
height = -seams * 1.0 + riv * 1.2 + brushed * 0.08
save("metal_plate", alb, height, 2.5)

# --- Petal armor: near-white painted plate (tinted by the door colour in the
# material), raised border, chevron emboss, paint chips showing bare metal.
y, x = np.mgrid[0:N, 0:N]
border = grooves(256, 6.0, offset=0)
chev = (((x + np.abs(y - N / 2)) // 22) % 2 == 0) & (np.abs(x - N / 2) < 60)
chev = ndimage.gaussian_filter(chev.astype(float), 1.0, mode="wrap")
chips = (noise(12.0) > 0.78).astype(float)
chips = ndimage.gaussian_filter(chips, 0.7, mode="wrap") * (0.4 + wear(border, 3.0))
paint = 0.86 + 0.06 * noise(30.0) - border * 0.3 + chev * 0.08
metal = 0.55 + 0.1 * brushed
v = paint * (1 - np.clip(chips, 0, 1)) + metal * np.clip(chips, 0, 1)
alb = np.dstack([v, v, v])
height = -border * 1.0 + chev * 0.6 - chips * 0.3
save("petal_paint", alb, height, 3.0)

# --- Dark frame slab: heavy vertical ribs, coarse plates, rust-ish grime.
ribs = (np.sin(x / N * 2 * np.pi * 8) * 0.5 + 0.5) ** 4
plates = grooves(256, 3.0)
base = 0.30 + 0.06 * noise(4.0) + 0.07 * ribs - plates * 0.15 - (1 - noise(50.0)) ** 4 * 0.1
alb = np.dstack([base * 1.0, base * 0.97, base * 0.95])
height = ribs * 0.9 - plates
save("frame_plate", alb, height, 2.0)
print("wrote", sorted(os.listdir(OUT)))


# --- Collar ring, made for polar UVs: u runs around the ring (one 45 deg
# segment per tile), v runs outward. Smooth brushed gunmetal, sweeping
# tangential streaks, two engraved concentric grooves, a raised inner lip,
# a darker centre band and one clean segment joint. No plates, no rivets.
def collar():
    w, h = 256, 128
    yy, xx = np.mgrid[0:h, 0:w]
    v = yy / (h - 1)
    streak = noise(1.5, aniso=(1.0, 0.02))[:h, :w]
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    def groove(c, wdt):
        return np.clip(1 - np.abs(v - c) / wdt, 0, 1) ** 2
    g = groove(0.16, 0.035) + groove(0.84, 0.035)
    band = ((v > 0.34) & (v < 0.66)).astype(float)
    band = ndimage.gaussian_filter(band, 1.2)
    lip = np.clip(1 - v / 0.08, 0, 1)
    joint = np.clip(1 - np.minimum(xx, w - xx) / 2.5, 0, 1)
    base = 0.56 + 0.12 * streak - 0.16 * band - 0.3 * g - 0.25 * joint + 0.12 * lip
    alb = np.dstack([base * 0.92, base * 0.96, base * 1.04])
    height = -g * 1.0 + band * 0.35 + lip * 0.6 - joint * 0.8 + streak * 0.05
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2.5
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2.5
    n = np.dstack([-gx, gy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "collar_albedo.png"))
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(OUT, "collar_normal.png"))
collar()


# --- Rock (walls, ceilings, boulders): layered strata, cracks, lichen-ish
# colour variation. Tileable, used with triplanar mapping.
def cracks(cells, width):
    """Worley-style cell edges (tileable): 1 on the cracks."""
    pts = rng.random((cells, 2)) * N
    y, x = np.mgrid[0:N, 0:N]
    d = []
    for px, py in pts:
        dx = np.minimum(np.abs(x - px), N - np.abs(x - px))
        dy = np.minimum(np.abs(y - py), N - np.abs(y - py))
        d.append(np.sqrt(dx * dx + dy * dy))
    d = np.sort(np.stack(d), axis=0)
    edge = d[1] - d[0]
    return np.clip(1 - edge / width, 0, 1)
cr = cracks(18, 3.0)
strata = np.sin((y / N) * 2 * np.pi * 6 + noise(20.0) * 4.0) * 0.5 + 0.5
rough = noise(3.0)
big = noise(45.0)
h_r = 0.5 * rough + 0.3 * strata + 0.4 * big - 0.8 * cr
base = 0.36 + 0.14 * rough + 0.08 * strata + 0.1 * (big - 0.5) - 0.18 * cr
tint = noise(60.0)
alb = np.dstack([base * (1.02 + 0.06 * tint), base * (0.97 + 0.03 * tint), base * (0.9 - 0.05 * tint)])
save("rock", alb, h_r, 3.5)

# --- Floor: dark plating with a staggered rectangular plate pattern, worn
# walkway, small grip dimples.
y2, x2 = np.mgrid[0:N, 0:N]
rowp = 64
seam_h = np.clip(1 - np.abs(((y2 + 1) % rowp) - 0.5) / 1.5, 0, 1)
stag = ((y2 // rowp) % 2) * 64
seam_v = np.clip(1 - np.abs(((x2 + stag) % 128) - 0.5) / 1.5, 0, 1)
fseam = np.maximum(seam_h, seam_v)
dimple = ((x2 % 16 < 3) & (y2 % 16 < 3)).astype(float)
dimple = ndimage.gaussian_filter(dimple, 0.8, mode="wrap")
base = 0.34 + 0.06 * noise(4.0) - 0.2 * fseam - 0.05 * dimple + wear(fseam, 0.08) - (1 - noise(40.0)) ** 3 * 0.08
alb = np.dstack([base, base * 1.01, base * 1.05])
save("floor", alb, -fseam - dimple * 0.4 + noise(4.0) * 0.1, 2.5)
print("wrote", sorted(os.listdir(OUT)))


# --- Armor (arm cannon + morph ball): smooth enamel with a faint brushed
# grain, a few engraved hairlines and chevrons, light edge wear. Tinted by the
# material colour, so the albedo stays near neutral.
def armor():
    s = 256
    yy, xx = np.mgrid[0:s, 0:s]
    u, v = xx / s, yy / s
    grain = noise(2.0, aniso=(1.0, 0.03))
    grain = (grain - grain.min()) / (grain.max() - grain.min())
    def line(d, w=1.2):
        return np.clip(1 - np.abs(d) * s / w, 0, 1)
    eng = line(v - 0.5) + line(v - 0.06) * 0.7
    chev = line(np.abs(u - 0.5) * 0.6 - (v - 0.22)) * ((v > 0.22) & (v < 0.42))
    chev += line(np.abs(u - 0.5) * 0.6 - (v - 0.70)) * ((v > 0.70) & (v < 0.90))
    eng = np.clip(eng + chev, 0, 1)
    spots = np.clip(noise(6.0) * 3.0 - 1.6, 0, 1) * 0.25
    base = 0.78 + 0.08 * grain - 0.35 * eng - spots * 0.4
    alb = np.dstack([base, base * 0.98, base * 0.95])
    save("armor", alb, -eng * 1.0 + grain * 0.08, 2.0)
armor()


# --- Icon panels (tomb shrines): ORIGINAL allegorical images, no real-world
# iconography. Gold-leaf ground, deep border, aged varnish and craquelure.
# icon_a: a radiant light above the flood waters, a small vessel carried safe.
# icon_b: a tree of light growing from a split stone, with a broken chain.
# Placeholders until Tom directs the art.
def icon_base(w, h):
    yy, xx = np.mgrid[0:h, 0:w]
    x, y = (xx - w / 2) / w, yy / h
    img = np.ones((h, w, 3)) * np.array([0.86, 0.66, 0.28]) * (0.9 + 0.15 * noise(3.0)[:h, :w, None])
    border = (xx < 7) | (xx > w - 8) | (yy < 7) | (yy > h - 8)
    return img, x, y, border

def icon_finish(name, img, border):
    img[border] = [0.35, 0.1, 0.12]
    img *= (0.88 + 0.12 * noise(6.0)[:img.shape[0], :img.shape[1], None])
    crack = cracks(10, 1.0)[:img.shape[0], :img.shape[1]]
    img *= (1 - 0.25 * crack)[..., None]
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))

def icon_a():
    w, h = 128, 192
    img, x, y, border = icon_base(w, h)
    r = np.hypot(x * w, (y - 0.3) * h)
    ang = np.arctan2((y - 0.3) * h, x * w)
    rays = (np.cos(ang * 12) > 0.6) & (r < 58) & (r > 20)
    img[rays] = img[rays] * 1.18
    img[r < 20] = [1.0, 0.93, 0.7]
    img[(r < 23) & (r >= 20)] = [0.75, 0.5, 0.18]
    water_top = 0.68 + 0.025 * np.sin(x * 40)
    water = y > water_top
    img[water] = [0.12, 0.22, 0.38]
    wave = water & (np.sin(x * 40 + y * 90) > 0.85)
    img[wave] = [0.3, 0.45, 0.6]
    hull = (np.abs(x) < 0.2 - (y - 0.62) * 1.2) & (y > 0.62) & (y < 0.7)
    img[hull] = [0.4, 0.22, 0.12]
    house = (np.abs(x) < 0.09) & (y > 0.56) & (y < 0.62)
    img[house] = [0.55, 0.32, 0.16]
    beam = (np.abs(x) < 0.03 + (y - 0.3) * 0.08) & (y > 0.3) & (y < 0.6)
    img[beam] = img[beam] * 0.6 + np.array([1.0, 0.95, 0.75]) * 0.4
    icon_finish("icon_a", img, border)

def icon_b():
    w, h = 128, 192
    img, x, y, border = icon_base(w, h)
    stone = (y > 0.8) & (np.abs(x) < 0.38)
    img[stone] = [0.42, 0.36, 0.3]
    split = stone & (np.abs(x - 0.03 * np.sin(y * 60)) < 0.015)
    img[split] = [1.0, 0.9, 0.6]
    trunk = (np.abs(x) < 0.03 + (y - 0.45) * 0.05) & (y > 0.45) & (y < 0.82)
    img[trunk] = [0.35, 0.2, 0.1]
    crown = np.hypot(x * w / 46.0, (y - 0.34) * h / 44.0) < 1
    nz = ndimage.gaussian_filter(rng.random((h, w)), 3.0)
    leaf = crown & (nz > np.median(nz[crown]))
    img[crown] = [0.18, 0.32, 0.18]
    img[leaf] = [0.95, 0.85, 0.5]
    for cx in (-0.32, 0.32):
        link = (np.hypot((x - cx) * w / 6.0, (y - 0.86) * h / 4.0) < 1.2) & (np.hypot((x - cx) * w / 6.0, (y - 0.86) * h / 4.0) > 0.7)
        img[link] = [0.25, 0.25, 0.27]
    icon_finish("icon_b", img, border)

icon_a()
icon_b()


# --- Iconoclast banner: coarse dark-red cloth, a crude white ring struck
# through (the broken image). Their mark is deliberately rough and ugly.
def banner():
    w, h = 64, 128
    yy, xx = np.mgrid[0:h, 0:w]
    weave = 0.85 + 0.1 * ((xx % 2) ^ (yy % 2)) + 0.1 * rng.random((h, w))
    img = np.dstack([0.42 * weave, 0.07 * weave, 0.06 * weave])
    r = np.hypot(xx - w / 2, yy - h * 0.38)
    ring = (np.abs(r - 18) < 3.5 + rng.random((h, w)) * 1.5)
    slash = np.abs((xx - w / 2) + (yy - h * 0.38) * 0.9) < 3.0 + rng.random((h, w))
    slash &= r < 27
    mark = ring | slash
    img[mark] = np.array([0.85, 0.8, 0.72])[None, :] * (0.8 + 0.2 * rng.random((mark.sum(), 1)))
    fray = (yy > h - 10) & (rng.random((h, w)) < (yy - (h - 10)) / 10.0)
    img[fray] = 0
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "banner.png"))
banner()
