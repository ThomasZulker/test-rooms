"""Textures for Crusader ship interiors (Claude proposal palette: ivory enamel,
navy structure, brass trim). Writes assets/rooms/tex_*.png. Tileable, 256 px.
Run: python3 tools/gen_ship_textures.py
"""
import os
import numpy as np
from PIL import Image

rng = np.random.default_rng(21)
N = 256
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "rooms")
os.makedirs(OUT, exist_ok=True)

def noise(scale, aniso=(1.0, 1.0)):
    w = rng.standard_normal((N, N))
    fy = np.fft.fftfreq(N)[:, None] * aniso[0]
    fx = np.fft.fftfreq(N)[None, :] * aniso[1]
    f = np.sqrt(fx * fx + fy * fy)
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * np.exp(-(f * scale) ** 2)))
    out -= out.min()
    return out / out.max()

def normal_map(h, s):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)

def save(name, alb, h, s):
    Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "tex_%s_albedo.png" % name))
    Image.fromarray(normal_map(h, s)).save(os.path.join(OUT, "tex_%s_normal.png" % name))

y, x = np.mgrid[0:N, 0:N]
grime = noise(40.0)
fine = noise(1.0)
streak = noise(6.0, aniso=(0.05, 1.0))
# Ivory enamel: smooth paint, faint orange-peel, grime pooling low, a few scuffs.
scuff = (noise(3.0) > 0.8) * 0.5
b = 0.84 + 0.03 * (fine - 0.5) - 0.08 * grime * streak - 0.06 * scuff
save("panel", np.dstack([b * 0.95, b * 0.92, b * 0.85]), 0.2 * fine - 0.3 * scuff, 1.5)
# Navy structure: darker painted metal, edge wear lighter.
b = 0.24 + 0.04 * (fine - 0.5) - 0.05 * grime + 0.1 * scuff
save("navy", np.dstack([b * 0.62, b * 0.78, b * 1.15]), 0.2 * fine, 1.5)
# Brass trim: brushed.
br = noise(2.0, aniso=(1.0, 0.03))
b = 0.62 + 0.12 * (br - 0.5) - 0.1 * grime
save("brass", np.dstack([b * 1.05, b * 0.82, b * 0.45]), 0.4 * br, 1.0)
# Deck grating: diamond-tread plate with drainage slots (dark), 4 slots per tile.
slot = ((x % 64) > 6) & ((x % 64) < 58) & ((y % 16) > 5) & ((y % 16) < 11)
tread = ((((x // 8) + (y // 8)) % 2) == 0) * (((x % 8) - 4) ** 2 + ((y % 8) - 4) ** 2 < 5)
h = 0.5 - 0.9 * slot + 0.15 * tread
b = 0.36 + 0.05 * tread - 0.24 * slot + 0.05 * (fine - 0.5) - 0.06 * grime
save("grate", np.dstack([b * 0.9, b * 0.95, b * 1.05]), h, 3.0)
# Neutral painted metal (tinted by vertex colour): for props with a set colour.
b = 0.8 + 0.04 * (fine - 0.5) - 0.08 * grime
save("paint", np.dstack([b, b, b]), 0.2 * fine, 1.0)
print("ok")
