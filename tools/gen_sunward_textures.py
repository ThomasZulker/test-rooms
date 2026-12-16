"""Textures for the Sandfall Ruins showcase room (Sunward Court). Tileable.
Albedo is kept near the material's true colour (no baked light: light comes from
the room's lightmap). Run: python3 tools/gen_sunward_textures.py
Writes assets/sunward/tex_*.png (needs numpy, scipy, pillow).
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

rng = np.random.default_rng(11)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sunward")
os.makedirs(OUT, exist_ok=True)


def noise(n, scale, aniso=(1.0, 1.0)):
    w = rng.standard_normal((n, n))
    fy = np.fft.fftfreq(n)[:, None] * aniso[0]
    fx = np.fft.fftfreq(n)[None, :] * aniso[1]
    f = np.sqrt(fx * fx + fy * fy) * n / 256.0
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * np.exp(-(f * scale) ** 2)))
    out -= out.min()
    return out / out.max()


def cells(n, count, width):
    pts = rng.random((count, 2)) * n
    y, x = np.mgrid[0:n, 0:n]
    d = []
    for px, py in pts:
        dx = np.minimum(np.abs(x - px), n - np.abs(x - px))
        dy = np.minimum(np.abs(y - py), n - np.abs(y - py))
        d.append(np.sqrt(dx * dx + dy * dy))
    d = np.sort(np.stack(d), axis=0)
    return np.clip(1 - (d[1] - d[0]) / width, 0, 1)


def normal_map(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nm = np.dstack([-gx, gy, np.ones_like(h)])
    nm /= np.linalg.norm(nm, axis=2, keepdims=True)
    return ((nm * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, alb, h, strength):
    Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "tex_%s_albedo.png" % name))
    Image.fromarray(normal_map(h, strength)).save(os.path.join(OUT, "tex_%s_normal.png" % name))


def rgb(base, col):
    return np.dstack([base * col[0], base * col[1], base * col[2]])


# Sandstone (walls, columns, tower): fine grain, soft bedding strata, pitting,
# a few hairline cracks. 512 px: it is the hero surface.
N = 512
y = np.mgrid[0:N, 0:N][0]
grain = noise(N, 1.2)
strata = np.sin(y / N * 2 * np.pi * 9 + noise(N, 30.0) * 5.0) * 0.5 + 0.5
mott = noise(N, 40.0)
pits = (noise(N, 1.5) > 0.78).astype(float)
pits = ndimage.gaussian_filter(pits, 0.8, mode="wrap")
crack = cells(N, 7, 1.6) * (noise(N, 25.0) > 0.45)
fine = noise(N, 0.6)
h = 0.45 * grain + 0.08 * strata + 0.35 * mott - 0.5 * pits - 0.5 * crack + 0.15 * fine
b = 0.80 + 0.07 * (grain - 0.5) + 0.025 * (strata - 0.5) + 0.1 * (mott - 0.5) - 0.16 * pits - 0.2 * crack + 0.05 * (fine - 0.5)
warm = noise(N, 70.0)
save("sandstone", np.dstack([b * (0.86 + 0.05 * warm), b * (0.64 + 0.03 * warm), b * (0.44 - 0.04 * warm)]), h, 2.5)

# Plaza paving (floor slabs): smoother, denser stone, worn and dusted with sand.
N = 256
g = noise(N, 1.0)
m = noise(N, 25.0)
dust = noise(N, 8.0)
h = 0.4 * g + 0.3 * m
b = 0.72 + 0.06 * (g - 0.5) + 0.1 * (m - 0.5)
alb = rgb(b, (0.80, 0.66, 0.52))
dust_mask = np.clip((noise(N, 30.0) - 0.45) * 2.0, 0, 1)[..., None]
alb = alb * (1 - dust_mask * 0.35) + np.array([0.86, 0.68, 0.46]) * dust_mask * 0.35
save("paving", alb, h, 2.0)

# Dune sand: wind ripples (anisotropic), fine sparkle grain.
rip = np.sin(np.mgrid[0:N, 0:N][0] / N * 2 * np.pi * 14 + noise(N, 18.0) * 6.0)
rip = np.clip(rip, -0.6, 1.0)
fine = noise(N, 0.7)
h = 0.6 * rip + 0.25 * fine
b = 0.84 + 0.05 * rip + 0.06 * (fine - 0.5) + 0.06 * (noise(N, 50.0) - 0.5)
save("sand", rgb(b, (0.93, 0.74, 0.50)), h, 1.6)

# Bark (roots and tree): long vertical fibres and furrows.
fib = noise(N, 3.0, aniso=(0.06, 1.0))
fur = noise(N, 9.0, aniso=(0.12, 1.0))
h = 0.5 * fib + 0.7 * fur
b = 0.2 + 0.16 * fur + 0.06 * (fib - 0.5)
save("bark", rgb(b, (0.9, 0.74, 0.58)), h, 4.0)

# Foliage (leaf clusters, succulents): mottled greens, fine veins.
vein = cells(N, 40, 1.2)
m = noise(N, 6.0)
h = 0.6 * m - 0.4 * vein
b = 0.55 + 0.25 * (m - 0.5) - 0.12 * vein
save("leaf", np.dstack([b * 0.36, b * 0.62, b * 0.24]), h, 2.0)

# Waterline grime mask (grey, used by the shader): ragged drips and silt blotches.
drip = noise(N, 4.0, aniso=(1.0, 0.05))
blot = noise(N, 14.0)
Image.fromarray((np.clip(0.55 * drip + 0.45 * blot, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "tex_grime.png"))

# Falling sand: soft streaks (scrolls down in the shader). Alpha in the red channel.
st = noise(N, 2.0, aniso=(0.03, 1.0))
st = np.clip((st - 0.35) * 2.2, 0, 1)
Image.fromarray((st * 255).astype(np.uint8)).save(os.path.join(OUT, "tex_sandfall.png"))
print("ok")
