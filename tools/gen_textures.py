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
