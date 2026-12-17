#!/usr/bin/env python3
"""Offline bake of everything seen out of a window (art v2). All looks are CLAUDE PROPOSALS.

    python3 tools/art2/tex_space.py [planet] [clouds] [sky] [sun] [fire] [--half]

Writes assets/art2/space/:
  planet_face.png   1536x1536 RGBA  the planet's facing hemisphere, orthographic ("the face" map).
                                    RGB = albedo with relief light, cast shadow and standing mist baked in,
                                    A   = 255 - 200*night emission (rift line, citadel point); never 0.
  planet_clouds.png 1024x1024 RGB   tileable drifting cloud: R density, G its shadow (offset down-sun), B thin veil
  sky.png           2048x1024 RGB   equirect star-cloud band, dust lanes, emission knots (Godot SphereMesh UV)
  sun.png           256x256   RGB   additive glare sprite
  fire.png          512x512   RGB   tileable re-entry plasma: R streaks, G embers, B slow turbulence
and tools/art2/space_stars.txt (the star catalogue; tools/art2/space_bake.gd turns it into stars.res).

Why a "face" map and not an equirect: the room looks at the planet from 0.67 radii up, so only a cap of
53 degrees is ever in view and a 2048x1024 equirect gives 2 screen pixels per texel at the disc centre.
An orthographic map of the facing hemisphere puts every texel where the eye is (about 1.15 texels per pixel
at 1280x720, FOV 78) for the same memory, and its UV is just normal.xz * 0.5 + 0.5.

Frames. Face frame L: +X screen right, +Y screen up, +Z toward the viewer. u = 0.5 + 0.5 x, v = 0.5 - 0.5 y.
World: Godot (+Y up). Looking out of the hangar along +z, screen left is +x.
The constants below (PLANET_DIR, the eye at START, SUN_PSI, SUN_AZ) are mirrored in scripts/art/space2.gd.
"""
import os
import sys
import time
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "art2", "space")
HALF = "--half" in sys.argv          # half-size preview bake

# ---- shared geometry (mirrored in space2.gd) -------------------------------------------------------------
PLANET_DIR = np.array([0.25, -0.38, 1.0])      # lv_bay: from the room toward the planet
PLANET_DIST, PLANET_R = 1500.0, 900.0
EYE = np.array([0.0, 1.7, 31.3])               # the player's eye at START, room-local (first frame of the game)
PUPIL_AZ, PUPIL_EL = 10.0, -1.5                # where the sea sits in that first frame (deg; + = screen left / up)
SUN_PSI, SUN_AZ = 80.0, -25.0                  # sun: degrees off the viewer axis, bearing from screen-up (- = left)


def unit(v):
    v = np.asarray(v, dtype=np.float64)
    return v / np.linalg.norm(v)


def face_frame(p):
    """World axes of the face map for a planet direction p: (screen right, screen up, toward viewer)."""
    p = unit(p)
    right = unit(np.cross(p, [0.0, 1.0, 0.0]))
    up = np.cross(right, p)
    return right, up, -p


def sun_local():
    ps, az = np.radians(SUN_PSI), np.radians(SUN_AZ)
    return np.array([np.sin(ps) * np.sin(az), np.sin(ps) * np.cos(az), np.cos(ps)])


def pupil_local():
    """Face-frame unit vector of the point of the planet that sits at (PUPIL_AZ, PUPIL_EL) in the first frame."""
    p = unit(PLANET_DIR)
    xw, yw, zw = face_frame(p)
    c = p * PLANET_DIST - 0.1 * EYE                       # planet centre from the eye (it follows the camera at 90%)
    az, el = np.radians(PUPIL_AZ), np.radians(PUPIL_EL)
    w = np.array([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)])
    b = w @ c
    t = b - np.sqrt(b * b - (c @ c - PLANET_R ** 2))
    n = (w * t - c) / PLANET_R
    return np.array([n @ xw, n @ yw, n @ zw])


# ---- small helpers ----------------------------------------------------------------------------------------
def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    """Linear blend. A scalar field t blends RGB triples (last axis 3) without the caller adding an axis."""
    a, b, t = np.asarray(a, np.float32), np.asarray(b, np.float32), np.asarray(t, np.float32)
    vec = (a.ndim >= 1 and a.shape[-1] == 3) or (b.ndim >= 1 and b.shape[-1] == 3)
    if vec and t.ndim >= 1 and t.shape[-1] not in (1, 3):
        t = t[..., None]
    return a + (b - a) * t


def bump(x, c, w):
    return np.exp(-((x - c) / w) ** 2)


def save(name, arr):
    os.makedirs(OUT, exist_ok=True)
    a = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    mode = {1: "L", 3: "RGB", 4: "RGBA"}[1 if a.ndim == 2 else a.shape[2]]
    Image.fromarray(a, mode).save(os.path.join(OUT, name), optimize=True)
    print("  wrote", name, a.shape, flush=True)


def dither(shape, seed=5):
    """+-0.5 LSB noise so dark gradients do not band in 8 bits."""
    return (np.random.default_rng(seed).random(shape, dtype=np.float32) - 0.5) / 255.0


class Noise3:
    """Periodic 3D noise volume sampled trilinearly: seamless on a sphere, no pole pinch."""

    def __init__(self, n=128, seed=7):
        v = np.random.default_rng(seed).standard_normal((n, n, n)).astype(np.float32)
        v = ndi.gaussian_filter(v, 1.0, mode="wrap")
        v -= v.mean()
        v /= v.std()
        self.v, self.n = v, n

    def at(self, p, freq, seed=0):
        r = np.random.default_rng(seed + 77)
        q, _ = np.linalg.qr(r.standard_normal((3, 3)))
        c = (p @ q.T.astype(np.float32)) * np.float32(freq * 3.0) + r.uniform(0, self.n, 3).astype(np.float32)
        return ndi.map_coordinates(self.v, [c[:, 0], c[:, 1], c[:, 2]], order=1, mode="grid-wrap")

    def fbm(self, p, freq, octaves=5, gain=0.5, lac=2.03, seed=0, ridged=False):
        out = np.zeros(p.shape[0], np.float32)
        a, norm = 1.0, 0.0
        for i in range(octaves):
            s = self.at(p, freq * lac ** i, seed * 31 + i)
            if ridged:
                s = (1.0 - np.minimum(np.abs(s) / 1.3, 1.0)) ** 2
                norm += a
            else:
                norm += a * a
            out += a * s
            a *= gain
        return out / (norm if ridged else np.sqrt(norm))


def tile_noise(n, beta, seed, lo=1.0, hi=1e9, stretch=(1.0, 1.0)):
    """Tileable 2D spectral noise, unit variance. stretch > 1 makes features longer along that axis (y, x)."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[0]
    fx = np.fft.rfftfreq(n)[None, :] * n * stretch[1]
    f = np.sqrt(fy * fy + fx * fx)
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1e-6) ** beta, 0.0)
    spec = amp * np.exp(2j * np.pi * rng.random(amp.shape))
    v = np.fft.irfft2(spec, s=(n, n)).astype(np.float32)
    v -= v.mean()
    return v / v.std()


# ---- the planet ---------------------------------------------------------------------------------------------
# CLAUDE PROPOSAL. A dead world after a flood. One vast ringed basin faces the bay: a black sea at its centre,
# a white speck on a black mount in the middle of the sea ("a pale dot in a dark eye"), salt-white harbour
# flats round the water, tiered sandstone with pale flood lines, a rim range. Round the eye: the horn-shaped
# snow range and its glacier (upper left, sunward), the green belt under standing mist (right), the breach
# where the flood came in (left), the black rift with its red line and the ash valley (lower right, in dusk).
SEA, FLAT, TIER_END, RIM, RIM2 = 4.4, 8.2, 16.4, 18.5, 26.0     # degrees of arc from the eye's centre


def make_planet(n):
    t0 = time.time()
    n3 = Noise3(128, 11)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    fx = (xx + 0.5) / n * 2.0 - 1.0
    fy = 1.0 - (yy + 0.5) / n * 2.0
    rr = np.sqrt(fx * fx + fy * fy)
    k = np.where(rr > 0.9985, 0.9985 / np.maximum(rr, 1e-6), 1.0)      # outside the disc: smear the edge outward
    X, Y = fx * k, fy * k
    Z = np.sqrt(np.maximum(1.0 - X * X - Y * Y, 0.0))
    P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1).astype(np.float32)

    def F(freq, octv, seed, **kw):
        return n3.fbm(P, freq, octv, seed=seed, **kw).reshape(n, n)

    B = pupil_local().astype(np.float32)
    S = sun_local().astype(np.float32)
    northB = unit(np.array([0, 1, 0]) - B[1] * B).astype(np.float32)
    eastB = np.cross(northB, B).astype(np.float32)
    print("  pupil (face frame)", np.round(B, 4), " sun", np.round(S, 4), flush=True)

    def at(d_deg, phi_deg):
        d, ph = np.radians(d_deg), np.radians(phi_deg)
        return B * np.cos(d) + np.sin(d) * (northB * np.cos(ph) + eastB * np.sin(ph))

    cosd = np.clip(P @ B, -1, 1).reshape(n, n)
    d = np.degrees(np.arccos(cosd))                                     # arc from the eye's centre
    phi = np.arctan2((P @ eastB).reshape(n, n), (P @ northB).reshape(n, n))   # bearing: 0 up, + right
    phid = np.degrees(phi)

    def angd(a, b):                                                     # signed bearing difference, degrees
        return (a - b + 180.0) % 360.0 - 180.0

    w1, w2 = F(1.3, 3, 1), F(4.0, 4, 2)
    # the flats are a harbour shelf on one side only; elsewhere the tiers step straight down into the water
    harb = smooth(0.15, 0.9, np.cos(np.radians(phid - 60.0)))          # 1 on the harbour side of the sea
    FLATV = SEA + 0.9 + 2.4 * harb + 0.5 * F(2.6, 3, 42)
    dw = d * (1.0 + 0.04 * w1 * smooth(3, 12, d)) + 0.45 * w2 * smooth(2, 9, d)
    lobes = F(1.7, 3, 41)
    # the sea lies off-centre in its basin (toward the lower left): nothing here is a set of concentric circles
    SC = at(2.6, 250.0).astype(np.float32)
    dsc = np.degrees(np.arccos(np.clip(P @ SC, -1, 1))).reshape(n, n)
    dshore = dsc * (1.0 + 0.12 * np.cos(np.radians(2.0 * (phid - 30.0)))) + 1.25 * lobes * smooth(1.2, 4.5, dsc) + 0.30 * F(7.0, 4, 3) + 0.12 * w2
    # the mount stands off-centre in the sea (an island, not the centre of a target)
    MT = at(3.4, 262.0).astype(np.float32)
    dm = np.degrees(np.arccos(np.clip(P @ MT, -1, 1))).reshape(n, n)
    # iris: noise in (bearing, slow radius): radial fibres round the pupil, gullies cut by the retreating water
    Q = np.stack([np.cos(phi).ravel() * 5.0, np.sin(phi).ravel() * 5.0, d.ravel() * 0.045], 1).astype(np.float32)
    iris = n3.fbm(Q, 3.0, 4, seed=5).reshape(n, n)
    irisf = n3.fbm(Q, 9.0, 3, seed=6).reshape(n, n)
    rdg = F(10.0, 5, 7, ridged=True)                                    # mountain ridges 0..1
    rdg2 = F(4.5, 4, 8, ridged=True)
    print("  noise fields %.0fs" % (time.time() - t0), flush=True)

    # --- height (abstract km; sea level 0) ---
    cont = F(1.4, 5, 10)
    mtn = smooth(-0.2, 0.9, F(0.9, 3, 12))
    G = 1.22 + 0.36 * cont + 0.80 * (rdg2 - 0.3) * mtn + 0.10 * F(6.0, 4, 13)
    can = F(5.0, 4, 17, ridged=True)                                    # canyon networks scoured by the flood
    canyon = smooth(0.60, 0.90, can + 0.10 * w2)
    G -= 0.30 * canyon
    # tiers: uneven treads, each one an old shoreline
    LV = np.array([0.0, 0.10, 0.19, 0.33, 0.44, 0.60, 0.77, 1.0], np.float32)
    NS = len(LV) - 1
    gully = smooth(0.7, 1.9, iris + 0.4 * irisf)                                # the few deep gullies
    tt = np.clip((dw - FLATV) / (TIER_END - FLATV) + 0.040 * F(4.5, 3, 4) + 0.010 * F(15.0, 3, 35) + 0.008 * iris - 0.02 * gully, 0.0, 1.0)
    ti = np.clip(np.searchsorted(LV, tt.ravel(), side="right").reshape(n, n) - 1, 0, NS - 1)
    tf = (tt - LV[ti]) / (LV[ti + 1] - LV[ti])
    st = ti + tf
    terr = (ti + smooth(0.66, 0.97, tf)) / NS
    h = 0.12 + 2.1 * (0.80 * terr + 0.20 * tt)
    h = np.where(dw < FLATV, 0.02 + 0.10 * smooth(SEA, FLAT, dshore), h)
    plateau = mix(2.22, G, smooth(RIM, 30.0, dw))
    h = np.where(dw > TIER_END, plateau, h)
    # the breach (left): the rim is torn open, a fan of debris spills down the tiers
    BR = -104.0
    brc = bump(angd(phid, BR + 5.0 * np.sin(np.radians(dw * 14.0))), 0.0, 8.5)
    fan = bump(angd(phid, BR), 0.0, 13.0 + 0.6 * (17.0 - np.clip(dw, 9, 17))) * smooth(9.0, 11.5, dw) * smooth(18.5, 16.0, dw)
    h = mix(h, 0.12 + 2.1 * tt ** 1.3 + 0.10 * irisf, fan * 0.85)
    # the inner rim range, the moat and the outer ring
    rimA = (1.55 + 0.9 * rdg2) * (1.0 - 0.93 * brc)
    h += bump(dw, RIM, 1.5) * rimA * (0.5 + 0.8 * rdg)
    h -= 0.55 * bump(dw, 21.6, 1.7) * (1.0 - 0.5 * brc)
    h += 0.95 * bump(dw, RIM2, 1.8) * (0.45 + rdg) * (1.0 - 0.8 * brc)
    h -= 0.55 * brc * smooth(13.0, 18.0, dw) * smooth(34.0, 22.0, dw)   # the flood's channel through the rings
    # the horn: a snow range that starts as a massif on the rim and curls inward to a point
    hu = np.clip((phid - (-80.0)) / ((-10.0) - (-80.0)), 0.0, 1.0)
    horn_c = RIM + 1.3 * (1.0 - hu) - 4.6 * hu ** 1.6
    horn_w = 2.2 * (1.0 - hu) ** 0.8 + 0.40
    horn_m = bump(dw, horn_c, horn_w) * smooth(0.0, 0.10, hu) * smooth(1.0, 0.93, hu)
    horn = horn_m * (3.3 * (1.0 - hu) ** 0.7 + 1.0) * (0.42 + 0.95 * rdg)
    h += horn
    # the glacier: from the horn's inner flank down to the flats
    gl_phi = -57.0 + 5.0 * np.sin((dw - 9.0) * 0.55)
    gl_arc = angd(phid, gl_phi) * np.sin(np.radians(np.maximum(dw, 1.0)))
    gl_w = 0.30 + 0.075 * (dw - 9.0)
    glac = bump(gl_arc, 0.0, gl_w) * smooth(11.2, 12.6, dw) * smooth(17.6, 15.5, dw)
    h = mix(h, 0.3 + 0.19 * np.maximum(dw - 9.0, 0.0) ** 1.08, glac * 0.8)
    # the rift (lower right): a black gash outside the rim with a thin red line; the ash valley beyond it
    ru = np.clip((phid - 92.0) / (152.0 - 92.0), 0.0, 1.0)
    rift_c = 22.6 + 2.4 * np.sin(np.radians((phid - 92.0) * 2.4)) + 0.5 * w2
    rift_al = smooth(0.0, 0.07, ru) * smooth(1.0, 0.9, ru)
    rift_d = dw - rift_c
    rift_core = bump(rift_d, 0.0, 0.50) * rift_al
    rift_field = bump(rift_d, 0.25, 1.75) * rift_al
    h += 0.35 * rift_field * (0.6 + rdg) - 0.9 * rift_core
    ashP = at(29.5, 124.0).astype(np.float32)
    ash_d = np.degrees(np.arccos(np.clip(P @ ashP, -1, 1))).reshape(n, n)
    ash = smooth(9.5, 3.0, ash_d * (1.0 + 0.30 * F(3.0, 3, 14)) - 2.5 * rift_field)
    h = mix(h, 0.75 + 0.2 * F(6.0, 3, 15), ash * 0.6)
    # older, lesser basins elsewhere: stepped dry sea floors ringed with flood lines. The first is the Old Sea.
    # (arc from the eye, bearing, radius, strength, squash, turn)
    pan = np.zeros((n, n), np.float32)
    pan_q = np.zeros((n, n), np.float32)
    for (dd, pp, rad, dep, ell, rot) in [(46.0, -150.0, 15.0, 0.95, 1.5, 0.5), (33.5, -128.0, 4.2, 0.9, 1.3, 1.2), (37.0, 176.0, 4.6, 0.85, 1.2, 0.2),
                                         (40.0, -52.0, 5.2, 0.85, 1.6, 2.3), (33.0, 52.0, 3.6, 0.8, 1.4, 0.9), (50.0, 140.0, 7.5, 0.9, 1.3, 1.9),
                                         (54.0, -100.0, 6.0, 0.85, 1.25, 0.0), (62.0, 175.0, 8.0, 0.9, 1.4, 2.8), (62.0, 40.0, 7.0, 0.85, 1.2, 1.0),
                                         (70.0, -40.0, 9.0, 0.9, 1.3, 0.3), (48.0, 5.0, 4.0, 0.8, 1.5, 1.6)]:
        c = at(dd, pp).astype(np.float32)
        e1 = unit(np.cross([0.0, 1.0, 0.0], c)).astype(np.float32)
        e2 = np.cross(c, e1).astype(np.float32)
        bx, by = np.degrees(P @ e1).reshape(n, n), np.degrees(P @ e2).reshape(n, n)
        xr = bx * np.cos(rot) + by * np.sin(rot)
        yr = (-bx * np.sin(rot) + by * np.cos(rot)) * ell
        bd = np.where((P @ c).reshape(n, n) > 0.2, np.sqrt(xr * xr + yr * yr), 999.0)
        bd = bd * (1.0 + 0.24 * w1 + 0.16 * w2) + 0.10 * rad * F(3.0, 3, 18)
        bowl = smooth(rad, rad * 0.30, bd)
        q = bowl * 4.0 + 0.25 * F(8.0, 3, 19)
        qi = np.floor(q)
        tb = (qi + smooth(0.55, 0.95, q - qi)) / 4.0
        m_ = smooth(0.0, 0.12, bowl) * dep
        h = mix(h, 1.0 - 0.55 * np.clip(tb, 0, 1), m_) + 0.28 * bump(bd, rad * 1.04, rad * 0.08) * (0.3 + rdg)
        pan = np.maximum(pan, m_)
        pan_q = np.where(m_ > 0.01, q, pan_q)
    # the flood's road: grooves scoured across the west toward the breach
    Q2 = np.stack([np.cos(phi).ravel() * 5.0, np.sin(phi).ravel() * 5.0, d.ravel() * 0.02], 1).astype(np.float32)
    groove = n3.fbm(Q2, 2.5, 4, seed=37).reshape(n, n)
    road = bump(angd(phid, BR), 0.0, 32.0) * smooth(RIM + 1.0, RIM + 6.0, dw) * smooth(62.0, 40.0, d) * (1.0 - pan)
    h -= 0.16 * groove * road
    # the sea and the mount
    sea = smooth(SEA + 0.06, SEA - 0.06, dshore)
    h = np.where(dshore < SEA, -0.5 * smooth(SEA, SEA - 2.2, dshore), h)
    mount = np.clip(1.0 - (dm / 0.62) ** 2, 0.0, 1.0)
    h = np.maximum(h, 0.9 * mount - 0.02)
    h += 0.045 * F(22.0, 3, 16) * smooth(FLAT - 1.0, FLAT + 2.0, dw) * (1.0 - sea)      # small-scale relief
    print("  height %.0fs  range %.2f..%.2f" % (time.time() - t0, h.min(), h.max()), flush=True)

    # --- colour ---
    C = lambda r, g, b: np.array([r, g, b], np.float32)
    tone = F(2.2, 5, 20)
    col = mix(C(0.63, 0.53, 0.42), C(0.44, 0.39, 0.35), smooth(-0.8, 0.9, tone))            # bone tan / grey brown
    col = mix(col, C(0.57, 0.36, 0.27), smooth(0.1, 1.1, F(1.3, 4, 38)) * 0.55)              # iron-red province
    col = mix(col, C(0.55, 0.37, 0.28), smooth(1.45, 2.3, h) * 0.4)                          # rust highlands
    col = mix(col, C(0.20, 0.19, 0.20), smooth(0.35, 0.95, F(1.1, 4, 21)) * 0.72)            # dark basalt plains
    col = mix(col, C(0.74, 0.66, 0.53), smooth(0.4, 1.2, F(3.3, 4, 32)) * 0.45)              # pale dust sheets
    col = col * (1.0 + 0.16 * groove * road)[..., None]
    col = mix(col, C(0.70, 0.64, 0.54), smooth(0.2, 0.8, road) * 0.35)
    col = mix(col, col * C(0.62, 0.60, 0.60) + C(0.10, 0.09, 0.08) * canyon[..., None], canyon * 0.8 * smooth(RIM2, RIM2 + 6.0, dw))
    pq = pan_q - np.floor(pan_q)
    panc = mix(C(0.70, 0.62, 0.50), C(0.80, 0.77, 0.70), smooth(1.2, 3.2, pan_q))            # slopes tan, floor salt
    panc = mix(panc, C(0.56, 0.52, 0.48), smooth(3.55, 3.95, pan_q) * 0.8)                   # the last mud in the middle
    panc = panc * (1.0 + 0.08 * F(9.0, 4, 33))[..., None]
    panc = mix(panc, C(0.93, 0.90, 0.83), bump(pq, 0.5, 0.09) * 0.6 * smooth(0.3, 0.8, pan_q))    # flood lines (bathtub rings)
    col = mix(col, panc, smooth(0.15, 0.6, pan) * 0.92)
    # rim rock
    rock = smooth(TIER_END - 0.6, TIER_END + 0.9, dw) * smooth(31.0, 23.0, dw)
    rockc = mix(C(0.36, 0.31, 0.29), C(0.58, 0.50, 0.43), smooth(0.25, 0.8, rdg))
    col = mix(col, rockc, rock * 0.8)
    # tiered sandstone: one stratum colour per tier, pale flood line at the foot of each riser
    strata = np.array([[0.80, 0.74, 0.62], [0.72, 0.58, 0.41], [0.66, 0.48, 0.38], [0.76, 0.65, 0.48],
                       [0.56, 0.38, 0.30], [0.69, 0.56, 0.43], [0.48, 0.37, 0.31], [0.48, 0.37, 0.31]], np.float32)
    strata = strata * 0.5 + strata.mean(0, keepdims=True) * 0.5 * np.array([[0.92, 0.92, 0.92]], np.float32)
    sidx = np.clip(st + 0.22 * F(16.0, 3, 22), 0, NS - 0.001)
    s0 = np.floor(sidx).astype(np.int32)
    sblend = smooth(0.70, 0.98, sidx - s0)[..., None]
    tier_c = strata[s0] * (1 - sblend) + strata[np.minimum(s0 + 1, 7)] * sblend
    tier_c = tier_c * (1.0 + 0.05 * iris + 0.04 * irisf + 0.10 * tone)[..., None]
    tier_c = mix(tier_c, C(0.86, 0.82, 0.74), bump(tf, 0.58, 0.055) * 0.28 * smooth(0.02, 0.1, tt))
    tier_c = tier_c * (1.0 - 0.08 * gully)[..., None]
    tiers = smooth(FLATV - 0.25, FLATV + 0.25, dw) * smooth(TIER_END + 0.7, TIER_END - 0.5, dw)
    col = mix(col, tier_c, tiers)
    # the fan of the breach: pale scoured debris with braided streaks
    fanc = mix(C(0.70, 0.63, 0.52), C(0.49, 0.43, 0.37), smooth(-0.2, 0.9, irisf + 0.5 * iris))
    col = mix(col, fanc, np.clip(fan * 1.1, 0, 1) * 0.9)
    chan = brc * smooth(15.0, 18.5, dw) * smooth(36.0, 24.0, dw)
    col = mix(col, mix(C(0.68, 0.62, 0.52), C(0.45, 0.40, 0.35), smooth(-0.3, 0.7, F(14.0, 3, 23))), chan * 0.85)
    # harbour flats: salt, grey-blue stains, cracks, dark at the old tide line; wider toward the harbour side
    cracks = F(30.0, 2, 24, ridged=True)
    stain = smooth(-0.5, 1.0, F(9.0, 4, 25) + 0.4 * iris)
    flatc = mix(C(0.66, 0.60, 0.50), C(0.50, 0.50, 0.48), stain * 0.85)
    flatc = flatc * (1.0 - 0.18 * smooth(0.5, 0.9, cracks))[..., None] * (1.0 + 0.07 * irisf)[..., None]
    flatc = mix(flatc, C(0.40, 0.43, 0.43), bump(dshore, SEA + 0.22, 0.30) * 0.8)
    flat_edge = SEA + 0.3 + 0.5 * smooth(-0.8, 0.9, F(1.7, 3, 34)) + 2.2 * harb + 0.10 * iris
    flats = smooth(flat_edge + 0.3, flat_edge - 0.3, dw) * (1.0 - sea)
    col = mix(col, flatc, flats)
    # jetties: a few dead-straight dark lines out from the shore (the only made thing visible from orbit)
    jet = np.zeros((n, n), np.float32)
    for jp, jl in [(38.0, 1.5), (51.0, 2.1), (64.0, 1.2), (-150.0, 1.7), (-163.0, 1.1), (171.0, 0.9)]:
        arc = angd(phid, jp) * np.sin(np.radians(np.maximum(d, 0.5)))
        jet = np.maximum(jet, bump(arc, 0.0, 0.05) * smooth(SEA - 0.35, SEA - 0.1, d) * smooth(SEA + jl, SEA + jl - 0.2, d))
    col = mix(col, C(0.20, 0.20, 0.21), jet * 0.0)     # jetties dropped: the sea no longer sits on the basin's centre
    # the green belt: colossal forest on the right-hand tiers, fingers running down the gullies
    arcm = smooth(0.0, 24.0, phid) * smooth(108.0, 84.0, phid) * smooth(9.8, 12.0, dw) * smooth(17.4, 15.2, dw)
    fn = 0.55 * F(7.0, 5, 26) + 0.35 * iris + 0.25 * irisf
    forest = smooth(0.38, 0.72, arcm * (0.86 + 0.5 * fn) + 0.12 * fn)
    crown = F(70.0, 2, 36, ridged=True)                                           # colossal: single crowns show from orbit
    forc = mix(C(0.040, 0.105, 0.065), C(0.15, 0.25, 0.11), smooth(-0.6, 1.0, F(24.0, 3, 27) + 0.5 * irisf))
    forc = forc * (0.72 + 0.5 * smooth(0.2, 0.75, crown))[..., None]
    col = mix(col, forc, forest * 0.92)
    col = mix(col, C(0.30, 0.33, 0.20), smooth(0.15, 0.45, arcm * (0.9 + 0.5 * fn)) * (1.0 - forest) * 0.45)    # scrub at its edge
    # snow on the horn's crest and the highest rim peaks; the glacier
    snow = smooth(3.9, 4.7, h + 0.9 * (rdg - 0.4)) * smooth(0.10, 0.3, horn_m) + smooth(5.0, 5.8, h) * 0.8
    col = mix(col, C(0.80, 0.83, 0.88), np.clip(snow, 0, 1))
    glc = mix(C(0.80, 0.88, 0.94), C(0.56, 0.70, 0.80), smooth(-0.5, 0.8, irisf))
    col = mix(col, glc, np.clip(glac * 1.25, 0, 1) * 0.95)
    # the rift and the ash valley
    ashc = mix(C(0.40, 0.40, 0.41), C(0.29, 0.29, 0.31), smooth(-0.5, 0.8, F(11.0, 4, 28)))
    col = mix(col, ashc, ash * 0.92)
    col = mix(col, C(0.075, 0.068, 0.072), np.clip(rift_field * (0.75 + 0.5 * rdg), 0, 1) * 0.95)
    ember = bump(rift_d, 0.0, 0.085) * rift_al * smooth(-0.9, 0.5, F(14.0, 3, 29))
    col = mix(col, C(0.62, 0.10, 0.03), ember * 0.6)
    # the sea: near black, a thin teal shallows line; the mount; the citadel
    seac = mix(C(0.050, 0.150, 0.180), C(0.020, 0.062, 0.100), smooth(SEA, SEA - 3.0, dshore))
    seac = mix(seac, C(0.14, 0.32, 0.33), bump(dshore, SEA - 0.12, 0.22) * 0.8)
    seac = seac * (1.0 + 0.25 * F(18.0, 3, 30))[..., None]
    col = mix(col, seac, sea)
    col = mix(col, C(0.034, 0.033, 0.038), smooth(0.66, 0.56, dm))
    citadel = smooth(0.17, 0.10, dm)
    col = mix(col, C(0.97, 0.98, 1.0), citadel)
    # grain
    col = col * (1.0 + 0.05 * F(45.0, 2, 31) * (1.0 - sea))[..., None]
    print("  colour %.0fs" % (time.time() - t0), flush=True)

    # --- painted light: slope shading and cast shadows for the designed sun ---
    HU = 0.0038                                           # one height unit in planet radii (relief exaggerated ~10x)
    zc = np.maximum(Z, 0.06)
    hy, hx = np.gradient(h, 2.0 / n)                      # d/d(row), d/d(col); rows run down
    hy = -hy
    E, Fm, Gm = 1.0 + X * X / zc ** 2, X * Y / zc ** 2, 1.0 + Y * Y / zc ** 2
    det = E * Gm - Fm * Fm
    a = (Gm * hx - Fm * hy) / det
    b = (E * hy - Fm * hx) / det
    gx, gy, gz = a, b, -(a * X + b * Y) / zc              # surface gradient of h (tangent vector)
    nx, ny, nz = X - HU * gx, Y - HU * gy, Z - HU * gz
    nl = np.sqrt(nx * nx + ny * ny + nz * nz)
    ndl_t = (nx * S[0] + ny * S[1] + nz * S[2]) / nl
    ndl_s = X * S[0] + Y * S[1] + Z * S[2]
    ratio = np.clip(ndl_t, 0.0, None) / np.maximum(ndl_s, 0.06)
    # cast shadows: march toward the sun over the height map
    Tx, Ty, Tz = S[0] - ndl_s * X, S[1] - ndl_s * Y, S[2] - ndl_s * Z
    tl = np.maximum(np.sqrt(Tx * Tx + Ty * Ty + Tz * Tz), 1e-4)
    Tx, Ty, Tz = Tx / tl, Ty / tl, Tz / tl
    tan_e = np.maximum(ndl_s, 0.0) / np.maximum(tl, 1e-4)
    occ = np.zeros((n, n), np.float32)
    for sarc in np.geomspace(0.0025, 0.30, 44):
        cs, sn = np.cos(sarc), np.sin(sarc)
        px, py, pz = X * cs + Tx * sn, Y * cs + Ty * sn, Z * cs + Tz * sn
        u = (px + 1.0) * 0.5 * n - 0.5
        v = (1.0 - py) * 0.5 * n - 0.5
        hs = ndi.map_coordinates(h, [v, u], order=1, mode="nearest")
        ray = h + (sarc * tan_e + 0.5 * sarc * sarc) / HU
        occ = np.maximum(occ, np.where(pz > 0.02, (hs - ray) / (0.10 + 14.0 * sarc), 0.0))
    shadow = 1.0 - smooth(0.0, 1.0, occ)
    shadow = ndi.gaussian_filter(shadow, 0.7)
    light = np.clip(ratio, 0.0, 1.75) * shadow
    cav = np.clip((ndi.gaussian_filter(h, n / 250.0) - h) * 0.9, -0.25, 0.3)            # painted cavity / crest
    light = light * (1.0 - 0.45 * np.clip(cav, 0, 1)) + 0.10 * np.clip(-cav, 0, 1)
    fade = smooth(0.0, 0.10, ndl_s) * smooth(0.02, 0.10, Z)                               # no bake at night / at the map's edge
    light = mix(1.0, light, fade)
    light = np.where(sea > 0.5, mix(1.0, shadow, 0.6 * fade), light)                      # water takes shadow, not slope
    amb = np.array([0.20, 0.235, 0.29], np.float32)                                       # sky-lit shadow, slightly blue
    lit = col * (amb[None, None, :] + (1.0 - amb[None, None, :] * 0.9) * light[..., None])
    print("  light %.0fs" % (time.time() - t0), flush=True)

    # --- standing mist over the green belt and the horn (clouds that never leave; the drifting layer is separate) ---
    mreg = np.clip(smooth(-6.0, 22.0, phid) * smooth(116.0, 92.0, phid) * smooth(9.0, 11.5, dw) * smooth(19.0, 15.5, dw) * 0.85
                   + bump(dw, horn_c - 2.6, horn_w * 0.6 + 0.4) * smooth(0.05, 0.25, hu) * smooth(0.9, 0.6, hu) * 0.3, 0, 1)
    mn = F(7.0, 5, 40) * 0.75 + F(22.0, 4, 41) * 0.45
    mist = smooth(0.55, 1.45, mn + 1.2 * mreg - 0.5) * smooth(0.05, 0.5, mreg) * 0.8
    msh = ndi.shift(mist, (0.008 * n * np.cos(np.radians(SUN_AZ)), -0.008 * n * np.sin(np.radians(SUN_AZ))), order=1, mode="nearest")
    msh = ndi.gaussian_filter(msh, n / 700.0)
    lit = lit * (1.0 - 0.42 * msh * (1.0 - mist) * fade)[..., None]
    lit = mix(lit, C(0.90, 0.92, 0.94), mist * 0.9)

    # --- night emission: the rift's red line and the one cold point ---
    em = np.clip(ember * 0.75 + bump(rift_d, 0.0, 0.22) * rift_al * 0.16, 0.0, 0.8)
    em = np.maximum(em, smooth(0.20, 0.08, dm))
    lit = np.clip(lit + dither(lit.shape), 0.0, 1.0)
    rgba = np.dstack([lit, 1.0 - em * (200.0 / 255.0)])
    print("  planet done %.0fs" % (time.time() - t0), flush=True)
    return rgba, h


def make_clouds(n):
    """Thin drifting cloud, tileable. R density, G shadow (pre-offset away from the sun), B a faint high veil."""
    w = tile_noise(n, 1.7, 51, lo=2)
    wx = np.roll(w, n // 3, 0)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)

    def warp(img, amt):
        return ndi.map_coordinates(img, [(yy + amt * wx) % n, (xx + amt * w) % n], order=1, mode="grid-wrap")

    big = tile_noise(n, 1.9, 52, lo=2)                         # where weather is
    cells = tile_noise(n, 1.35, 53, lo=6)                      # puffs
    streak = tile_noise(n, 1.5, 54, lo=3, stretch=(3.2, 1.0))  # long thin bands (stretched along x after the fft)
    streak = ndi.rotate(np.tile(streak, (3, 3)), 28.0, reshape=False, order=1)[n:2 * n, n:2 * n]
    # make the rotated field tile again by cross-fading its borders
    e = int(n * 0.12)
    ramp = np.ones(n, np.float32)
    ramp[:e] = np.linspace(0, 1, e)
    ramp[-e:] = np.linspace(1, 0, e)
    win = np.minimum.outer(ramp, ramp)
    streak = streak * win + np.roll(np.roll(streak, n // 2, 0), n // 2, 1) * (1 - win)
    dens = warp(0.50 * big + 0.50 * cells, n * 0.012) + 0.60 * warp(streak, n * 0.008)
    dens = smooth(0.80, 2.5, dens) ** 0.9 * 0.9
    wisps = smooth(0.55, 2.4, warp(streak, n * 0.006) + 0.35 * tile_noise(n, 1.1, 57, lo=14)) * (0.4 + 0.6 * smooth(-1, 1, big))
    dens = np.clip(dens + 0.55 * wisps, 0, 1)
    az = np.radians(SUN_AZ)
    sh = np.roll(np.roll(dens, int(round(0.006 * n * np.cos(az))), 0), int(round(-0.006 * n * np.sin(az))), 1)
    sh = ndi.gaussian_filter(sh, n / 600.0, mode="wrap")
    veil = smooth(0.7, 2.8, warp(tile_noise(n, 2.1, 55, lo=1, stretch=(2.2, 1.0)), n * 0.02) + 0.4 * tile_noise(n, 1.2, 56, lo=10))
    return np.dstack([dens, sh, veil]).astype(np.float32)


# ---- the sky ------------------------------------------------------------------------------------------------
# CLAUDE PROPOSAL. No purple wallpaper: one old galaxy seen edge-on. A band of unresolved star cloud, cream at
# its core and cold at its ends, torn by rust-brown dust lanes, with a few rose emission knots and two cold
# reflection wisps off the band. In the first frame it climbs from behind the planet's right limb to the
# upper left of the bay mouth.
def dir_of(az_deg, el_deg):
    """World direction for a screen bearing seen from the hangar looking along +z (+az = screen left)."""
    az, el = np.radians(az_deg), np.radians(el_deg)
    return np.array([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)])


BAND_A, BAND_B = dir_of(-58.0, -7.0), dir_of(30.0, 37.0)          # two points the band passes through
BAND_N = unit(np.cross(BAND_A, BAND_B))
BAND_X = unit(BAND_A + BAND_B)                                   # longitude 0: the core, upper left of centre
BAND_Y = np.cross(BAND_N, BAND_X)


def sky_fields(D, n3):
    """Band coordinates and the dust/glow fields at unit directions D (N,3). Shared by the map and the catalogue."""
    D = D.astype(np.float32)
    lat = np.degrees(np.arcsin(np.clip(D @ BAND_N.astype(np.float32), -1, 1)))
    lon = np.degrees(np.arctan2(D @ BAND_Y.astype(np.float32), D @ BAND_X.astype(np.float32)))
    # anisotropic sample position: compress along the band so features run with it
    A = (np.outer(D @ BAND_X.astype(np.float32), BAND_X) + np.outer(D @ BAND_Y.astype(np.float32), BAND_Y)) * 0.42 + np.outer(D @ BAND_N.astype(np.float32), BAND_N) * 1.0
    A = A.astype(np.float32)
    warp = n3.fbm(D, 1.6, 3, seed=60)
    latw = lat + 4.0 * warp + 1.5 * n3.fbm(D, 5.0, 3, seed=61)
    core = np.exp(-(lon / 42.0) ** 2)
    width = 4.6 + 6.5 * core
    glow = (np.exp(-(latw / width) ** 2) + 0.12 * np.exp(-(latw / (width * 2.7)) ** 2)) * (0.17 + 0.83 * core)
    clump = n3.fbm(A, 9.0, 5, seed=62)
    glow = glow * np.clip(0.85 + 0.24 * clump, 0.4, 1.6)
    # dust: thin filaments that run with the band, and one long dark river down its middle
    lane = n3.fbm(A, 5.0, 6, gain=0.58, seed=63)
    fil = n3.fbm(A, 3.2, 5, gain=0.55, seed=64, ridged=True)
    sheet = np.exp(-((latw - 0.8) / (3.0 + 3.2 * core)) ** 2)
    tau = (2.6 * np.clip(lane - 0.10, 0.0, None) ** 1.2 + 5.0 * np.clip(fil - 0.50, 0.0, None)) * sheet
    river = latw - 1.8 * np.sin(np.radians(lon * 5.0)) - 1.6 * n3.fbm(A, 6.0, 4, seed=65)
    tau += 2.2 * np.exp(-(river / (0.9 + 0.8 * core)) ** 2) * smooth(-0.9, 0.6, n3.fbm(A, 2.2, 3, seed=67)) * (0.35 + 0.65 * smooth(-75.0, -20.0, lon) * smooth(110.0, 40.0, lon))
    return lat, lon, latw, core, glow, tau


def make_sky(w, hgt):
    t0 = time.time()
    n3 = Noise3(128, 23)
    v, u = np.mgrid[0:hgt, 0:w].astype(np.float32)
    lonm = (u + 0.5) / w * 2.0 * np.pi
    col_ = (v + 0.5) / hgt * np.pi
    D = np.stack([np.sin(lonm) * np.sin(col_), np.cos(col_), np.cos(lonm) * np.sin(col_)], -1).reshape(-1, 3).astype(np.float32)
    lat, lon, latw, core, glow, tau = sky_fields(D, n3)
    C = lambda r, g, b: np.array([r, g, b], np.float32)
    # star cloud: warm cream at the core, cold blue-white along the arms
    sc = mix(C(0.48, 0.66, 1.0), C(1.0, 0.82, 0.58), smooth(0.03, 0.80, core)[:, None])
    grain = np.clip(1.0 + 0.16 * n3.at(D, 230.0, 661) + 0.14 * n3.at(D, 90.0, 662), 0.3, 2.2)     # unresolved stars: fine mottling
    rgb = sc * (glow * grain * 0.075)[:, None]
    # emission knots (rose) on the band and reflection wisps (cold blue) off it
    def knot(lon0, lat0, size, colr, gain, seed):
        c = unit(BAND_X * np.cos(np.radians(lon0)) * np.cos(np.radians(lat0)) + BAND_Y * np.sin(np.radians(lon0)) * np.cos(np.radians(lat0)) + BAND_N * np.sin(np.radians(lat0))).astype(np.float32)
        dd = np.degrees(np.arccos(np.clip(D @ c, -1, 1)))
        m = dd < size * 3.0
        sub = D[m]
        shape = dd[m] / size * (1.0 + 0.35 * n3.fbm(sub, 4.0, 3, seed=seed + 2))            # ragged outline
        fil = n3.fbm(sub, 16.0, 5, gain=0.6, seed=seed, ridged=True)                           # filaments
        soft = n3.fbm(sub, 7.0, 4, seed=seed + 1)
        k = np.exp(-shape ** 2) * (0.10 + 0.55 * np.clip(0.5 + 0.5 * soft, 0, 1.5) + 1.5 * np.clip(fil - 0.42, 0, 1) ** 1.3)
        k += 0.9 * np.exp(-(shape * 3.5) ** 2)                                                 # a hot heart
        rgb[m] += colr[None, :] * (k * gain)[:, None]
    knot(-36.0, 2.5, 3.0, C(1.0, 0.24, 0.30), 0.060, 70)
    knot(-31.0, -1.0, 1.2, C(1.0, 0.40, 0.40), 0.085, 72)
    knot(21.0, -3.5, 2.6, C(1.0, 0.26, 0.28), 0.055, 74)
    knot(74.0, 1.5, 3.4, C(0.95, 0.22, 0.34), 0.045, 76)
    knot(-110.0, -2.0, 4.0, C(1.0, 0.30, 0.30), 0.045, 78)
    knot(150.0, 4.0, 3.0, C(1.0, 0.33, 0.40), 0.04, 80)
    knot(-12.0, 19.0, 4.0, C(0.26, 0.48, 1.0), 0.030, 82)
    knot(52.0, -17.0, 5.0, C(0.22, 0.52, 0.90), 0.024, 84)
    knot(-150.0, 28.0, 6.0, C(0.20, 0.38, 0.85), 0.022, 86)
    # dust: absorbs and reddens
    ext = np.exp(-tau[:, None] * C(1.0, 1.13, 1.32)[None, :])
    rgb = rgb * ext
    # the far stars a telescope would split: single texels, soft at this density, behind the crisp ones
    rng = np.random.default_rng(88)
    pstar = np.clip(glow * np.exp(-1.5 * tau) * 0.085 + 0.002, 0, 1) * np.sin(col_).ravel()
    sel = np.nonzero(rng.random(len(pstar)) < pstar)[0]
    tintf = blackbody(np.exp(rng.normal(np.log(5200.0), 0.28, len(sel)))).astype(np.float32)
    rgb[sel] += tintf * (0.012 + 0.07 * rng.random(len(sel)) ** 3)[:, None].astype(np.float32)
    # two far galaxies, small and tilted
    for (az, el, size, tilt, gain) in [(-22.0, 40.0, 0.9, 35.0, 0.20), (95.0, -32.0, 0.6, -50.0, 0.16)]:
        c = dir_of(az, el).astype(np.float32)
        ex = unit(np.cross(c, [0.2, 1.0, 0.1])).astype(np.float32)
        ey = np.cross(c, ex).astype(np.float32)
        qx, qy = np.degrees(D @ ex), np.degrees(D @ ey)
        m = (D @ c) > 0.99
        ct, sn = np.cos(np.radians(tilt)), np.sin(np.radians(tilt))
        a_, b_ = qx[m] * ct + qy[m] * sn, (-qx[m] * sn + qy[m] * ct) * 3.2
        r2 = (a_ * a_ + b_ * b_) / size ** 2
        rgb[m] += C(0.9, 0.85, 1.0)[None, :] * (gain * 0.22 * (np.exp(-r2 * 1.5) + 2.0 * np.exp(-r2 * 30.0)))[:, None]
    rgb = np.clip(rgb, 0.0, None)
    rgb = rgb / (1.0 + 0.8 * rgb)                                   # soft shoulder
    out = (rgb ** (1.0 / 2.2)).reshape(hgt, w, 3)                   # to display encoding
    out = np.clip(out + dither(out.shape, 9) * 1.5, 0.0, 1.0)
    print("  sky %.0fs  mean %.3f  p99 %.3f" % (time.time() - t0, out.mean(), np.percentile(out, 99)), flush=True)
    return out


def blackbody(t):
    """Rough blackbody tint (max channel 1) for 2500..25000 K."""
    t = np.asarray(t, np.float64) / 100.0
    r = np.where(t <= 66, 1.0, np.clip(1.2929 * np.maximum(t - 60, 1e-3) ** -0.1332, 0, 1))
    g = np.where(t <= 66, np.clip(0.3901 * np.log(np.maximum(t, 1.0)) - 0.6318, 0, 1), np.clip(1.1299 * np.maximum(t - 60, 1e-3) ** -0.0755, 0, 1))
    b = np.where(t >= 66, 1.0, np.where(t <= 19, 0.0, np.clip(0.5432 * np.log(np.maximum(t - 10, 1.0)) - 1.1963, 0, 1)))
    c = np.stack([r, g, b], -1)
    return c / c.max(-1, keepdims=True)


def make_stars(count=13000):
    """The star catalogue: direction, half-size in pixels (at 720p), peak intensity, tint."""
    rng = np.random.default_rng(404)
    n3 = Noise3(128, 23)

    def sphere(k):
        z = rng.uniform(-1, 1, k)
        a = rng.uniform(0, 2 * np.pi, k)
        s = np.sqrt(1 - z * z)
        return np.stack([s * np.cos(a), z, s * np.sin(a)], 1)

    # field stars everywhere + band stars by rejection against the glow and the dust
    field = sphere(int(count * 0.42))
    cand = sphere(count * 30)
    lat, lon, latw, core, glow, tau = sky_fields(cand, n3)
    pacc = np.clip(glow * np.exp(-1.3 * tau) * 1.15, 0, 1)
    band = cand[rng.random(len(cand)) < pacc][: count - len(field)]
    D = np.concatenate([field, band])
    lat, lon, latw, core, glow, tau = sky_fields(D, n3)
    # magnitudes: many faint, few bright
    m = 6.7 - rng.exponential(1.0, len(D))
    m = np.clip(m, -0.4, 6.6)
    m += np.clip(tau, 0, 3) * 0.9                                   # dimmed behind dust
    # temperatures: mostly sun-like and cooler, a tail of hot blue ones (more of them among the bright)
    T = np.exp(rng.normal(np.log(5600.0), 0.30, len(D)))
    hot = rng.random(len(D)) < np.where(m < 3.0, 0.42, 0.10)
    T = np.where(hot, rng.uniform(9000, 24000, len(D)), T)
    T = T / (1.0 + 0.25 * np.clip(tau, 0, 2))                       # reddened behind dust
    # two small clusters and a handful of placed bright stars (first-frame composition; + az = screen left)
    extra_d, extra_m, extra_t = [], [], []
    for (az, el, rad, k, t) in [(34.0, 27.0, 1.5, 46, 15000.0), (-118.0, -12.0, 2.2, 38, 5200.0)]:
        c = dir_of(az, el)
        ex = unit(np.cross(c, [0, 1, 0]))
        ey = np.cross(c, ex)
        r = np.radians(rad) * np.abs(rng.normal(0, 0.55, k))
        a = rng.uniform(0, 2 * np.pi, k)
        extra_d.append(unit(c)[None, :] + np.outer(r * np.cos(a), ex) + np.outer(r * np.sin(a), ey))
        extra_m.append(np.clip(5.9 - rng.exponential(1.5, k), 1.4, 6.2))
        extra_t.append(rng.normal(t, 1800.0, k))
    placed = [(-33.0, 30.5, -0.3, 11000.0), (22.0, 36.0, 0.5, 4300.0), (-50.5, 12.0, 0.9, 7400.0), (47.0, 14.5, 0.2, 21000.0),
              (4.0, 28.0, 1.7, 6000.0), (-9.0, 44.0, 1.3, 16000.0), (58.0, 38.0, 1.5, 3900.0), (150.0, 20.0, -0.2, 9500.0),
              (-140.0, 35.0, 0.4, 4800.0), (175.0, -30.0, 0.7, 13000.0), (-95.0, 55.0, 0.1, 6500.0), (100.0, -8.0, 0.8, 3600.0)]
    for (az, el, mm, t) in placed:
        extra_d.append(dir_of(az, el)[None, :])
        extra_m.append(np.array([mm]))
        extra_t.append(np.array([t]))
    D = np.concatenate([D] + extra_d)
    D /= np.linalg.norm(D, axis=1, keepdims=True)
    m = np.concatenate([m] + extra_m)
    T = np.clip(np.concatenate([T] + extra_t), 2600, 26000)
    flux = 2.512 ** (-m)
    size = 1.75 + 5.6 * flux ** 0.5
    peak = 0.06 + 2.9 * flux ** 0.56
    tint = blackbody(T)
    tint = np.clip(tint.mean(1, keepdims=True) + (tint - tint.mean(1, keepdims=True)) * 0.85, 0.02, 1.0) ** 0.6      # star colours are pale
    tint /= tint.max(1, keepdims=True)
    rows = np.concatenate([D, size[:, None], peak[:, None], tint], 1)
    path = os.path.join(ROOT, "tools", "art2", "space_stars.txt")
    np.savetxt(path, rows, fmt="%.5f", delimiter=",", header="x,y,z,half_size_px,peak,r,g,b", comments="")
    print("  wrote tools/art2/space_stars.txt:", len(rows), "stars;", int((m < 2).sum()), "brighter than mag 2", flush=True)


def make_sun(n=256):
    """Additive glare: a small hard disc, a tight glow, fine uneven rays; everything dies out well inside the quad."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    cx = (x + 0.5 - n / 2) / (n / 2)
    cy = (y + 0.5 - n / 2) / (n / 2)
    r = np.sqrt(cx * cx + cy * cy)
    th = np.arctan2(cy, cx)
    win = (1.0 - smooth(0.18, 0.92, r)) ** 2
    disc = smooth(0.050, 0.036, r) * 6.0
    halo = 1.3 * np.exp(-(r / 0.075) ** 2) + 0.40 * np.exp(-r / 0.075)
    rays = 0.0
    rng = np.random.default_rng(3)
    for k in range(16):                                            # fine uneven rays
        a0, wd, ln = rng.uniform(0, np.pi), rng.uniform(0.008, 0.028), rng.uniform(0.2, 1.0)
        dth = np.abs(((th - a0 + np.pi / 2) % np.pi) - np.pi / 2)
        rays = rays + np.exp(-(dth / wd) ** 2) * np.exp(-r / (0.13 * ln + 0.03)) * rng.uniform(0.12, 0.45)
    for a0, wd, ln in [(0.06, 0.007, 1.0), (np.pi / 2 + 0.06, 0.009, 0.5)]:   # one long thin streak pair, a short cross
        dth = np.abs(((th - a0 + np.pi / 2) % np.pi) - np.pi / 2)
        rays = rays + np.exp(-(dth / wd) ** 2) * np.exp(-r / (0.26 * ln)) * 0.5
    lum = (disc + halo + rays * smooth(0.025, 0.08, r)) * win
    rgb = np.dstack([lum * 1.0, lum * 0.95, lum * 0.86])
    rgb = np.clip(rgb / (1.0 + 0.25 * rgb) * 1.2, 0, 1)
    return np.clip(rgb ** (1 / 2.2) + dither(rgb.shape, 4) * (rgb > 0.00002), 0, 1)


def make_fire(n=512):
    """Re-entry plasma, tileable. v runs along the flow. R long streaks, G embers, B slow turbulence."""
    a = tile_noise(n, 1.25, 91, lo=3, stretch=(7.0, 1.0))         # long along v (rows)
    b = tile_noise(n, 1.0, 92, lo=10, stretch=(10.0, 1.0))
    r = smooth(-0.9, 2.3, a + 0.55 * b) ** 1.25
    rng = np.random.default_rng(93)
    g = np.zeros((n, n), np.float32)
    for _ in range(90):                                            # embers: short bright dashes along v
        x, y, ln = rng.integers(0, n), rng.integers(0, n), rng.integers(5, 26)
        g[(y + np.arange(ln)) % n, x] = np.maximum(g[(y + np.arange(ln)) % n, x], np.linspace(1.0, 0.15, ln) * rng.uniform(0.5, 1.0))
    g = np.clip(ndi.gaussian_filter(g, (1.2, 0.75), mode="wrap") * 2.6, 0, 1)
    t = smooth(-1.6, 1.8, tile_noise(n, 1.9, 94, lo=1, stretch=(2.0, 1.0)))
    return np.dstack([r, g, t]).astype(np.float32)


def fix_imports():
    """Godot import settings for these textures (run after the first `godot --import`, then import again)."""
    for f in sorted(os.listdir(OUT)) if os.path.isdir(OUT) else []:
        if not f.endswith(".png.import"):
            continue
        p = os.path.join(OUT, f)
        s = open(p).read()
        s2 = s.replace("mipmaps/generate=false", "mipmaps/generate=true").replace("detect_3d/compress_to=1", "detect_3d/compress_to=0")
        s2 = s2.replace("process/fix_alpha_border=true", "process/fix_alpha_border=false")
        if s2 != s:
            open(p, "w").write(s2)
            print("  patched", f)


if __name__ == "__main__":
    what = [a for a in sys.argv[1:] if not a.startswith("--")] or ["planet", "clouds", "sky", "stars", "sun", "fire"]
    sc = 2 if HALF else 1
    if "planet" in what:
        print("planet", flush=True)
        rgba, hmap = make_planet(1536 // sc)
        save("planet_face.png", rgba)
    if "clouds" in what:
        print("clouds", flush=True)
        save("planet_clouds.png", make_clouds(1024 // sc))
    if "sky" in what:
        print("sky", flush=True)
        save("sky.png", make_sky(2048 // sc, 1024 // sc))
    if "stars" in what:
        print("stars", flush=True)
        make_stars()
    if "sun" in what:
        print("sun", flush=True)
        save("sun.png", make_sun(256))
    if "fire" in what:
        print("fire", flush=True)
        save("fire.png", make_fire(512))
    fix_imports()
