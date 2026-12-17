"""Texture painter for the v2 art kit (numpy only, no Blender).

Textures are built the way a hand-painted GameCube-era texture was: every
element is a shape with real relief (a height field), and the final colour has
the lighting of that relief painted into it (cavity shadow, edge highlight, a
soft key light from the upper left), plus wear, dirt and leaks that follow the
relief. The same height field gives the normal map, and a mask texture carries
gloss (R), emission (G) and cavity (B) for the world shader.

Coordinates are pixels, x right, y DOWN (image rows). A Canvas can wrap in x
(trim-sheet bands tile along U) and/or y (tiling materials).
"""
import math
import numpy as np
from scipy import ndimage as ndi
from PIL import Image, ImageDraw, ImageFont


def rgb(h):
    """'#rrggbb' or (r, g, b) 0..1 -> float32 array."""
    if isinstance(h, str):
        h = h.lstrip("#")
        return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)
    return np.array(h, np.float32)


def smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def profile(t, kind):
    """Bevel profile: t = 0 at the edge .. 1 fully inside -> 0..1 height."""
    t = np.clip(t, 0.0, 1.0)
    if kind == "flat":       # chamfer
        return t
    if kind == "round":      # quarter-round (convex)
        return np.sqrt(np.clip(1.0 - (1.0 - t) ** 2, 0.0, 1.0))
    if kind == "cove":       # concave
        return 1.0 - np.sqrt(np.clip(1.0 - t * t, 0.0, 1.0))
    return smooth(t)         # "soft"


class Canvas:
    def __init__(self, w, h, wrap_x=True, wrap_y=False, seed=1, base="#808080", gloss=0.3):
        self.w, self.h = int(w), int(h)
        self.wrap_x, self.wrap_y = wrap_x, wrap_y
        self.Y, self.X = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        self.X += 0.5
        self.Y += 0.5
        self.H = np.zeros((self.h, self.w), np.float32)        # relief, in pixels
        self.C = np.empty((self.h, self.w, 3), np.float32)     # base colour (sRGB 0..1)
        self.C[:] = rgb(base)
        self.G = np.full((self.h, self.w), gloss, np.float32)  # gloss / reflectivity
        self.E = np.zeros((self.h, self.w), np.float32)        # emission mask
        self.P = np.zeros((self.h, self.w), np.float32)        # paint coat (can chip to bare metal)
        self.U = np.empty((self.h, self.w, 3), np.float32)     # what shows where paint chips
        self.U[:] = rgb("#6d7078")
        self.L = np.zeros((self.h, self.w), np.float32)        # leak sources (streak downwards)
        self.rng = np.random.default_rng(seed)
        self.seed = seed

    # ------------------------------------------------------------ distances
    def dx(self, cx):
        d = self.X - cx
        if self.wrap_x:
            d = (d + self.w / 2.0) % self.w - self.w / 2.0
        return d

    def dy(self, cy):
        d = self.Y - cy
        if self.wrap_y:
            d = (d + self.h / 2.0) % self.h - self.h / 2.0
        return d

    def box(self, x0, y0, x1, y1, r=0.0):
        """Signed distance to a (rounded) rectangle, negative inside."""
        cx, cy, hw, hh = (x0 + x1) / 2.0, (y0 + y1) / 2.0, (x1 - x0) / 2.0, (y1 - y0) / 2.0
        qx = np.abs(self.dx(cx)) - (hw - r)
        qy = np.abs(self.dy(cy)) - (hh - r)
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

    def circle(self, cx, cy, r):
        return np.hypot(self.dx(cx), self.dy(cy)) - r

    def seg(self, x0, y0, x1, y1, r=0.0):
        """Capsule around a segment (no wrap across the seam for the segment itself)."""
        px, py = self.dx(x0), self.dy(y0)
        bx, by = x1 - x0, y1 - y0
        t = np.clip((px * bx + py * by) / max(bx * bx + by * by, 1e-6), 0.0, 1.0)
        return np.hypot(px - bx * t, py - by * t) - r

    def hband(self, y0, y1):
        """Horizontal band y0..y1 across the full width."""
        return np.maximum(y0 - self.Y, self.Y - y1)

    def vband(self, x0, x1):
        return np.abs(self.dx((x0 + x1) / 2.0)) - (x1 - x0) / 2.0

    def arch(self, cx, y_base, width, straight, rise):
        """Pointed (gothic) arch opening: jambs of height `straight` standing on
        y_base, closed by a two-centred arch of the given rise (rise >= width/2).
        """
        hw = width / 2.0
        c = max((rise * rise - hw * hw) / width, 0.0)
        R = hw + c
        y_spring = y_base - straight
        x = self.dx(cx)
        y = self.Y
        d_l = np.hypot(x - c, y - y_spring) - R     # circle centred right of centre -> left flank
        d_r = np.hypot(x + c, y - y_spring) - R
        head = np.maximum(np.maximum(d_l, d_r), y - y_spring)
        body = self.box(cx - hw, y_spring, cx + hw, y_base) if False else np.maximum(np.abs(x) - hw, np.maximum(y_spring - y, y - y_base))
        return np.minimum(head, body)

    def foil(self, cx, cy, r, n=4, lobe=0.62):
        """Quatrefoil / trefoil: union of n circles around a centre."""
        d = None
        for i in range(n):
            a = 2 * math.pi * i / n + (math.pi / 2 if n % 2 else 0)
            di = self.circle(cx + math.cos(a) * r * (1 - lobe), cy - math.sin(a) * r * (1 - lobe), r * lobe)
            d = di if d is None else np.minimum(d, di)
        return d

    def text(self, s, font, size, cx, cy, anchor="mm", spacing=0):
        """Anti-aliased text coverage 0..1 (not a distance)."""
        im = Image.new("L", (self.w, self.h), 0)
        f = ImageFont.truetype(font, size)
        dr = ImageDraw.Draw(im)
        if spacing:
            x = cx - (sum(dr.textlength(ch, font=f) for ch in s) + spacing * (len(s) - 1)) / 2.0
            for ch in s:
                dr.text((x, cy), ch, font=f, fill=255, anchor="lm")
                x += dr.textlength(ch, font=f) + spacing
        else:
            dr.text((cx, cy), s, font=f, fill=255, anchor=anchor)
        return np.asarray(im, np.float32) / 255.0

    # ------------------------------------------------------------ noise
    def noise(self, beta=2.0, stretch=(1.0, 1.0), seed=None, lo=0.0):
        """Tileable fractal noise 0..1. beta = roughness falloff (higher = smoother),
        stretch = (sx, sy) > 1 stretches features along that axis. lo cuts the
        lowest frequencies (fraction of the spectrum) to keep it fine-grained."""
        r = np.random.default_rng(self.seed * 7919 + (seed if seed is not None else int(self.rng.integers(1 << 30))))
        f = np.fft.fft2(r.standard_normal((self.h, self.w)).astype(np.float32))
        fy = np.fft.fftfreq(self.h)[:, None] * stretch[1]
        fx = np.fft.fftfreq(self.w)[None, :] * stretch[0]
        k = np.sqrt(fx * fx + fy * fy)
        k[0, 0] = 1.0
        amp = 1.0 / np.power(k, beta / 2.0 + 0.5)
        amp[0, 0] = 0.0
        if lo > 0:
            amp *= smooth(k / lo)
        n = np.real(np.fft.ifft2(f * amp)).astype(np.float32)
        s = np.sort(n.ravel())
        a, b = s[int(0.01 * s.size)], s[int(0.99 * s.size)]
        return np.clip((n - a) / max(b - a, 1e-6), 0.0, 1.0)

    def blur(self, a, sigma):
        mode = ("wrap" if self.wrap_y else "nearest", "wrap" if self.wrap_x else "nearest")
        if a.ndim == 3:
            return np.stack([ndi.gaussian_filter(a[..., i], sigma, mode=mode) for i in range(a.shape[2])], -1)
        return ndi.gaussian_filter(a, sigma, mode=mode)

    # ------------------------------------------------------------ building relief and colour
    @staticmethod
    def cover(d, feather=0.75):
        """Distance -> anti-aliased coverage."""
        return np.clip(0.5 - d / (2.0 * feather), 0.0, 1.0)

    def emboss(self, d, height, bevel=2.0, kind="round"):
        """Raise (or sink, with negative height) the inside of shape d."""
        self.H += height * profile(-d / max(bevel, 1e-3), kind)

    def groove(self, d, width, depth, kind="soft"):
        """Cut a groove along the outline of d (|d| < width/2)."""
        self.H -= depth * profile(1.0 - np.abs(d) / (width / 2.0), kind)
        self.L = np.maximum(self.L, 0.5 * (np.abs(d) < width / 2.0))

    def paint(self, d, color, gloss=None, coat=None, under=None, alpha=1.0, feather=0.75):
        """Colour the inside of shape d. coat = 1 marks it as chip-able paint,
        0 as bare material; under = colour revealed by chips."""
        a = (self.cover(d, feather) if not isinstance(d, float) else d) * alpha
        self.paint_a(a, color, gloss, coat, under)

    def paint_a(self, a, color, gloss=None, coat=None, under=None):
        a3 = a[..., None]
        self.C = self.C * (1 - a3) + rgb(color) * a3
        if gloss is not None:
            self.G = self.G * (1 - a) + gloss * a
        if coat is not None:
            self.P = self.P * (1 - a) + coat * a
        if under is not None:
            self.U = self.U * (1 - a3) + rgb(under) * a3

    def glow(self, d, amount=1.0, feather=0.75):
        a = self.cover(d, feather) * amount
        self.E = np.maximum(self.E, a)

    def leak(self, d, amount=1.0):
        """Mark a leak source (rivet, seam, vent): grime streaks run down from it."""
        self.L = np.maximum(self.L, self.cover(d) * amount)

    # convenience elements ---------------------------------------------------
    def rivet(self, cx, cy, r=3.0, h=1.6, color=None, gloss=None):
        d = self.circle(cx, cy, r)
        self.emboss(d, h, r, "round")
        if color is not None:
            self.paint(d, color, gloss)
        self.leak(self.circle(cx, cy + r * 0.6, r * 0.7), 0.8)

    def bolt(self, cx, cy, r=5.0, h=1.8):
        """Hex bolt head on a washer."""
        self.emboss(self.circle(cx, cy, r * 1.35), h * 0.35, 1.2, "flat")
        d = None
        for i in range(3):
            a = math.pi * i / 3
            di = np.abs(self.dx(cx) * math.cos(a) + self.dy(cy) * math.sin(a)) - r * 0.86
            d = di if d is None else np.maximum(d, di)
        self.emboss(d, h, 1.5, "flat")
        self.leak(self.circle(cx, cy + r, r), 0.9)

    def plate(self, x0, y0, x1, y1, h=1.5, r=3.0, bevel=2.5, color=None, gloss=None, coat=None, under=None, kind="round"):
        d = self.box(x0, y0, x1, y1, r)
        self.emboss(d, h, bevel, kind)
        if color is not None:
            self.paint(d, color, gloss, coat, under)
        return d

    def seam(self, d, width=2.0, depth=1.2):
        self.groove(d, width, depth)

    def hline(self, y, width=2.0, depth=1.2):
        self.groove(self.Y - y, width, depth)

    def vline(self, x, width=2.0, depth=1.2):
        self.groove(self.dx(x), width, depth)

    # ------------------------------------------------------------ finishing
    def normals(self, strength=1.0):
        mx = "wrap" if self.wrap_x else "nearest"
        my = "wrap" if self.wrap_y else "nearest"
        Hs = ndi.gaussian_filter(self.H, 0.6, mode=(my, mx))
        gx = ndi.sobel(Hs, axis=1, mode=mx) / 8.0
        gy = ndi.sobel(Hs, axis=0, mode=my) / 8.0
        n = np.stack([-gx * strength, gy * strength, np.ones_like(gx)], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True)

    def finish(self, relief=1.0, light=(-0.45, 0.65, 0.62), shade=0.5, ao=0.9, edge=0.35,
               wear=0.5, dirt=0.5, dirt_color="#1a140f", streaks=0.5, streak_len=60.0,
               grunge=0.12, scratches=30, dust=0.0, hue_jitter=0.03, normal_strength=1.0, floor=False):
        """Paint the relief's lighting, wear and dirt into the colour.
        Returns (albedo uint8 RGB, normal uint8 RGB, mask uint8 RGB)."""
        H = self.H * relief
        n = self.normals(relief * normal_strength)
        L = np.array(light, np.float32)
        L /= np.linalg.norm(L)
        # Cavity / convexity at two scales.
        b1, b2 = self.blur(H, 1.6), self.blur(H, 6.0)
        cav = np.clip(b1 - H, 0, None) * 1.2 + np.clip(b2 - H, 0, None) * 0.5
        vex = np.clip(H - b1, 0, None) * 1.3 + np.clip(H - b2, 0, None) * 0.15
        occl = np.exp(-ao * cav * 0.55)
        C, G = self.C.copy(), self.G.copy()
        n_fine, n_mid, n_big = self.noise(1.2, seed=11, lo=0.05), self.noise(2.2, seed=12), self.noise(3.2, seed=13)
        # Subtle large-scale tone variation so flat areas are never one flat colour.
        C *= (1.0 + grunge * (n_big - 0.5) * 2.0 + grunge * 0.5 * (n_mid - 0.5))[..., None]
        if hue_jitter:
            C += hue_jitter * (self.noise(3.0, seed=14) - 0.5)[..., None] * np.array([1.0, 0.0, -1.0], np.float32)
        # Paint chipping on convex edges (and a few random flakes) -> bare material.
        if wear > 0:
            e = np.clip((H - b1) * 1.6, 0, 1)                     # crisp convex edges only
            chip = smooth((e * 1.25 + n_mid * 0.8 + n_fine * 0.3 - (1.8 - 0.62 * wear)) / 0.1) * self.P
            n_mid2 = self.noise(1.9, seed=15, lo=0.02)
            flake = smooth((n_mid * 0.7 + n_mid2 * 0.6 + n_fine * 0.15 - (1.33 - 0.16 * wear)) / 0.04) * self.P
            chip = np.maximum(chip, flake)
            C = C * (1 - chip[..., None]) + self.U * chip[..., None]
            G = G * (1 - chip) + np.maximum(G, 0.6) * chip
            H = H - chip * 0.35
        # Scratches: thin bright nicks.
        if scratches:
            sc = np.zeros_like(H)
            r = np.random.default_rng(self.seed + 5)
            for _ in range(int(scratches)):
                x0, y0 = r.uniform(0, self.w), r.uniform(0, self.h)
                a = r.normal(0.0, 0.5) + (0 if r.random() < 0.6 else math.pi / 2)
                ln = r.uniform(6, 40)
                d = self.seg(x0, y0, x0 + math.cos(a) * ln, y0 + math.sin(a) * ln, 0.0)
                sc = np.maximum(sc, np.clip(1.0 - d / 0.9, 0, 1) * r.uniform(0.3, 1.0))
            C = C + sc[..., None] * 0.10
            G = np.clip(G + sc * 0.2, 0, 1)
        # Painted light: key from the upper left, soft.
        ndl = (n @ L) / L[2]
        lit = 1.0 + shade * (ndl - 1.0)
        C = C * np.clip(lit, 0.35, 1.9)[..., None]
        C = C * occl[..., None]
        # Edge highlight: worn bright edges.
        C = C + (edge * np.clip(vex, 0, 1.2) * (0.6 + 0.8 * n_fine))[..., None] * (0.55 + 0.45 * C)
        # Dirt settles in cavities.
        dc = rgb(dirt_color)
        dm = np.clip(cav * 0.5 * dirt * (0.5 + n_mid), 0, 0.85)
        C = C * (1 - dm[..., None]) + dc * dm[..., None]
        G = G * (1 - 0.7 * dm)
        # Leak streaks run down from seams, rivets and vents.
        if streaks > 0:
            src = self.L * (0.35 + 0.65 * self.noise(1.6, stretch=(1.0, 0.02), seed=21))
            st = np.zeros_like(src)
            decay = math.exp(-1.0 / max(streak_len, 1.0))
            acc = np.zeros(self.w, np.float32)
            rows = range(self.h) if not self.wrap_y else list(range(self.h)) * 2
            for y in rows:
                acc = np.maximum(src[y], acc * decay)
                st[y] = acc
            st = self.blur(st, (0.0, 0.8)) if False else ndi.gaussian_filter1d(st, 0.9, axis=1, mode="wrap" if self.wrap_x else "nearest")
            st *= (0.4 + 0.6 * self.noise(1.4, stretch=(1.0, 0.05), seed=22)) * streaks
            st = np.clip(st, 0, 0.75)
            C = C * (1 - st[..., None] * 0.75) + dc * st[..., None] * 0.35
            G = G * (1 - 0.5 * st)
        # Dust on faces that look up the texture (ledges).
        if dust > 0:
            up = np.clip(n[..., 1] * 2.5, 0, 1) * dust
            C = C * (1 - up[..., None] * 0.5) + np.array([0.62, 0.58, 0.52], np.float32) * up[..., None] * 0.5
        C = np.clip(C, 0, 1)
        self.H_final = H
        n2 = self._normal_from(H, normal_strength)
        albedo = (C * 255 + 0.5).astype(np.uint8)
        normal = ((n2 * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)
        mask = np.stack([np.clip(G, 0, 1), np.clip(self.E, 0, 1), np.clip(occl, 0, 1)], -1)
        return albedo, normal, (mask * 255 + 0.5).astype(np.uint8)

    def _normal_from(self, H, strength):
        mx = "wrap" if self.wrap_x else "nearest"
        my = "wrap" if self.wrap_y else "nearest"
        gx = ndi.sobel(H, axis=1, mode=mx) / 8.0
        gy = ndi.sobel(H, axis=0, mode=my) / 8.0
        n = np.stack([-gx * strength, gy * strength, np.ones_like(gx)], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True)


# ------------------------------------------------------------------ atlas of trim bands
class TrimSheet:
    """Stacks bands (each tiles along U) into one atlas, with padding rows so
    mipmaps do not bleed between bands, and records each band's V range."""

    def __init__(self, width=1024, px_per_m=256, pad=8):
        self.width, self.ppm, self.pad = width, px_per_m, pad
        self.bands = []   # (name, albedo, normal, mask, wrap_v)

    def add(self, name, canvas_or_maps, wrap_v=False, **finish):
        maps = canvas_or_maps.finish(**finish) if isinstance(canvas_or_maps, Canvas) else canvas_or_maps
        self.bands.append((name, maps, wrap_v))

    def build(self, height=None):
        total = sum(m[0].shape[0] + 2 * self.pad for _, m, _ in self.bands)
        H = height or 1 << int(math.ceil(math.log2(total)))
        assert total <= H, "trim sheet overflow: %d > %d" % (total, H)
        out = [np.zeros((H, self.width, 3), np.uint8) for _ in range(3)]
        out[1][:] = (128, 128, 255)
        info = {}
        y = 0
        for name, maps, wrap_v in self.bands:
            h = maps[0].shape[0]
            for k in range(3):
                m = maps[k]
                top = m[-self.pad:] if wrap_v else np.repeat(m[:1], self.pad, 0)
                bot = m[:self.pad] if wrap_v else np.repeat(m[-1:], self.pad, 0)
                out[k][y:y + self.pad] = top
                out[k][y + self.pad:y + self.pad + h] = m
                out[k][y + self.pad + h:y + 2 * self.pad + h] = bot
            info[name] = {"v0": (y + self.pad) / H, "v1": (y + self.pad + h) / H, "px": h,
                          "m": h / self.ppm, "wrap_v": wrap_v}
            y += h + 2 * self.pad
        meta = {"width_px": self.width, "height_px": H, "px_per_m": self.ppm,
                "u_metres": self.width / self.ppm, "bands": info, "used_px": y}
        return out, meta


def save(path_base, maps):
    for arr, suffix in zip(maps, ("albedo", "normal", "mask")):
        Image.fromarray(arr).save("%s_%s.png" % (path_base, suffix))
