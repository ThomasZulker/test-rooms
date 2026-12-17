#!/usr/bin/env python3
"""Visor / HUD skin textures for the Hunter's helmet (CLAUDE PROPOSAL).

    python3 tools/art2/tex_hud.py            -> assets/art2/hud/

Everything is drawn from signed distance fields, so every edge is antialiased
and every glowing line gets the same soft halo. Sizes below are in REFERENCE
pixels: the HUD is laid out on a 1280x720 canvas (project stretch mode
canvas_items), and the line art is stored at S texels per reference pixel so
it is still crisp at 1920x1080.

Outputs
  hud_atlas.png   grey + alpha (LA8 in VRAM), white line art: tint with modulate.
  hud_atlas.json  {"scale": S, "icons": {name: [x, y, w, h]}, "slices": {...},
                   "leds": [...], "radar": {...}}
  panel_info.png, panel_tip.png      coloured 9-slice panels (dark glass + line), S x;
                                     *_1x.png the same at 1 x for Control styleboxes
  visor_frame_top.png / _bottom.png / _side_top.png / _side_bottom.png
                                     LEFT half of the helmet rim (mirror for the right)
  visor_glass.png tiling 512: R scratches, G dust, B smudge, A static noise

Identity (see tools/art2/STYLE.md, Hunter language): the arm cannon's three
plates give a three-fold symmetry to every reticle and ring; the helix coil
gives the slanted "strand" segments of the energy gauge; rulers with engraved
ticks make it read as one measuring instrument. Nothing is traced from any
existing game HUD.
"""
import json
import math
import os

import numpy as np
from scipy import ndimage as ndi
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "art2", "hud")
S = 2            # atlas texels per reference pixel
PAD = 4          # transparent texels between atlas entries
HALO = 0.30      # alpha of the glow right at a stroke's edge
REACH = 2.6      # glow falloff (reference px)


# --------------------------------------------------------------------------
# signed distance helpers (arrays in reference px, negative inside)
# --------------------------------------------------------------------------
def A(deg):
    """Degrees clockwise from 'up' on screen -> radians for cos/sin with y down."""
    return math.radians(deg - 90.0)


def sd_circle(x, y, r, cx=0.0, cy=0.0):
    return np.hypot(x - cx, y - cy) - r


def sd_ring(x, y, R, w, cx=0.0, cy=0.0):
    return np.abs(np.hypot(x - cx, y - cy) - R) - w / 2.0


def sd_wedge(x, y, a0, half):
    """Sector centred on angle a0, half-angle < 90 degrees."""
    c, s = math.cos(a0), math.sin(a0)
    px = x * c + y * s
    py = -x * s + y * c
    return np.abs(py) * math.cos(half) - px * math.sin(half)


def sd_arc(x, y, R, w, deg, half_deg):
    return np.maximum(sd_ring(x, y, R, w), sd_wedge(x, y, A(deg), math.radians(half_deg)))


def sd_seg(x, y, ax, ay, bx, by, w):
    pax, pay = x - ax, y - ay
    bax, bay = bx - ax, by - ay
    h = np.clip((pax * bax + pay * bay) / (bax * bax + bay * bay), 0.0, 1.0)
    return np.hypot(pax - bax * h, pay - bay * h) - w / 2.0


def sd_box(x, y, cx, cy, hw, hh, r=0.0):
    dx = np.abs(x - cx) - hw + r
    dy = np.abs(y - cy) - hh + r
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r


def sd_poly(x, y, pts):
    d = np.full(x.shape, 1e12, np.float32)
    inside = np.zeros(x.shape, bool)
    n = len(pts)
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        ex, ey = bx - ax, by - ay
        wx, wy = x - ax, y - ay
        h = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0.0, 1.0)
        d = np.minimum(d, (wx - ex * h) ** 2 + (wy - ey * h) ** 2)
        cross = (ay <= y) != (by <= y)
        xi = ax + (y - ay) * ex / (ey if abs(ey) > 1e-9 else 1e-9)
        inside ^= cross & (x < xi)
    d = np.sqrt(d)
    return np.where(inside, -d, d)


def polar(R, deg):
    a = A(deg)
    return R * math.cos(a), R * math.sin(a)


def stroke(d, w):
    """Line of width w drawn just inside the boundary of shape d."""
    return np.abs(d + w / 2.0) - w / 2.0


def smin(a, b, k):
    h = np.clip(k - np.abs(a - b), 0.0, None) / k
    return np.minimum(a, b) - h * h * k * 0.25


class Field:
    """One atlas entry: w x h reference px, origin at the centre (or cx, cy)."""

    def __init__(self, w, h, cx=None, cy=None):
        self.w, self.h = w, h
        W, H = int(round(w * S)), int(round(h * S))
        ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
        self.x = (xs + 0.5) / S - (w / 2.0 if cx is None else cx)
        self.y = (ys + 0.5) / S - (h / 2.0 if cy is None else cy)
        self.core = np.zeros((H, W), np.float32)
        self.dist = np.full((H, W), 1e6, np.float32)

    def add(self, d, a=1.0, glow=True):
        self.core = np.maximum(self.core, np.clip(0.5 - d * S, 0.0, 1.0) * a)
        if glow:
            # fainter strokes throw a fainter halo
            self.dist = np.minimum(self.dist, d + (1.0 - a) * 6.0)

    def cut(self, d):
        self.core *= np.clip(0.5 + d * S, 0.0, 1.0)

    def alpha(self, halo=HALO, reach=REACH):
        glow = halo * np.exp(-np.maximum(self.dist, 0.0) / reach)
        # the halo must reach zero at the border of the entry, or the quad shows
        H, W = self.core.shape
        ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
        border = np.minimum(np.minimum(xs, W - 1 - xs), np.minimum(ys, H - 1 - ys)) / S
        glow *= np.clip(border / 3.5, 0.0, 1.0)
        return np.clip(np.maximum(self.core, glow), 0.0, 1.0)


# --------------------------------------------------------------------------
# line-art icons (white, tinted in the HUD)
# --------------------------------------------------------------------------
def icons():
    out = {}

    def new(name, w, h, **k):
        f = Field(w, h, **k)
        out[name] = f
        return f, f.x, f.y

    # ---- reticles: three-fold, after the cannon's three plates ----
    f, x, y = new("reticle_idle", 44, 44)
    f.add(sd_circle(x, y, 1.7))
    for k in range(3):
        f.add(sd_arc(x, y, 9.5, 1.5, k * 120, 26))

    f, x, y = new("reticle_free", 92, 92)
    f.add(sd_ring(x, y, 3.2, 1.2))
    for k in range(3):
        f.add(sd_arc(x, y, 19.0, 1.4, k * 120, 33))
        ax, ay = polar(21.0, k * 120)
        bx, by = polar(26.5, k * 120)
        f.add(sd_seg(x, y, ax, ay, bx, by, 1.5))
        ax, ay = polar(17.2, k * 120 + 60)
        bx, by = polar(20.8, k * 120 + 60)
        f.add(sd_seg(x, y, ax, ay, bx, by, 1.3), 0.75)
    for k in range(24):
        if k % 8 in (0,):
            continue
        ax, ay = polar(34.0, k * 15)
        bx, by = polar(36.4 if k % 2 else 37.6, k * 15)
        f.add(sd_seg(x, y, ax, ay, bx, by, 1.0), 0.5)

    f, x, y = new("reticle_hover", 84, 84)
    for k in range(3):
        f.add(sd_arc(x, y, 27.0, 1.6, k * 120 + 60, 20))
        ax, ay = polar(23.0, k * 120 + 60)
        bx, by = polar(25.0, k * 120 + 60)
        f.add(sd_seg(x, y, ax, ay, bx, by, 1.2), 0.8)

    f, x, y = new("reticle_lock", 112, 112)
    for k in range(3):
        f.add(sd_arc(x, y, 31.0, 6.0, k * 120, 38))
        f.add(sd_arc(x, y, 24.5, 1.2, k * 120, 30), 0.9)
        p0 = polar(21.5, k * 120 - 9)
        p1 = polar(21.5, k * 120 + 9)
        p2 = polar(15.0, k * 120)
        f.add(sd_poly(x, y, [p0, p1, p2]))
        ax, ay = polar(38.5, k * 120 + 60)
        bx, by = polar(44.0, k * 120 + 60)
        f.add(sd_seg(x, y, ax, ay, bx, by, 1.6))
        f.add(sd_arc(x, y, 38.5, 1.2, k * 120 + 60, 11), 0.8)
    # a slit down the middle of each plate, like the gold spine on the real ones
    for k in range(3):
        ax, ay = polar(28.6, k * 120)
        bx, by = polar(33.4, k * 120)
        f.cut(sd_seg(x, y, ax, ay, bx, by, 1.3))

    # scan target: a caliper jaw (the right-hand one is this one mirrored)
    f, x, y = new("scan_jaw", 30, 88)
    f.add(sd_seg(x, y, -6, -36, -6, 36, 1.8))
    f.add(sd_seg(x, y, -6, -36, 8, -36, 1.8))
    f.add(sd_seg(x, y, -6, 36, 8, 36, 1.8))
    for k in range(-3, 4):
        f.add(sd_seg(x, y, -6, k * 8, -13 if k == 0 else -10, k * 8, 1.1), 0.9 if k == 0 else 0.7)

    f, x, y = new("reticle_grapple", 84, 84)
    for k in range(3):
        f.add(sd_arc(x, y, 26.0, 1.5, k * 120, 50))
        p0 = polar(29.5, k * 120 + 60 - 7)
        p1 = polar(29.5, k * 120 + 60 + 7)
        p2 = polar(36.5, k * 120 + 60)
        f.add(sd_poly(x, y, [p0, p1, p2]))
    n = 56                                   # the coil, seen end-on
    prev = None
    for i in range(n + 1):
        t = i / n
        p = polar(4.5 + 13.0 * t, t * 1.6 * 360.0)
        if prev:
            f.add(sd_seg(x, y, prev[0], prev[1], p[0], p[1], 1.8))
        prev = p
    f.add(sd_circle(x, y, 2.0))

    # ---- scan visor markers ----
    f, x, y = new("marker_scan", 44, 44)
    f.add(sd_circle(x, y, 2.2))
    for k in range(3):
        f.add(sd_arc(x, y, 10.0, 2.4, k * 120, 40))
    f, x, y = new("marker_action", 48, 48)
    f.add(sd_circle(x, y, 4.2))
    f.add(sd_ring(x, y, 10.0, 2.2))
    for k in range(3):
        ax, ay = polar(12.6, k * 120)
        bx, by = polar(16.4, k * 120)
        f.add(sd_seg(x, y, ax, ay, bx, by, 2.2))
    f, x, y = new("marker_done", 38, 38)
    f.add(sd_ring(x, y, 8.0, 1.3), 0.9)
    f.add(sd_circle(x, y, 1.8), 0.9)

    # ---- beam indicator: the muzzle seen end-on ----
    plate = lambda x, y: np.maximum(sd_ring(x, y, 25.0, 8.0), sd_wedge(x, y, A(0), math.radians(49)))
    f, x, y = new("plate_fill", 76, 76)
    f.add(plate(x, y))
    f, x, y = new("plate_line", 76, 76)
    f.add(stroke(plate(x, y), 1.3), 0.9, glow=False)
    f, x, y = new("muzzle_core", 76, 76)
    f.add(sd_ring(x, y, 15.5, 1.2), 0.9)
    for k in range(12):
        ax, ay = polar(17.4, k * 30 + 15)
        bx, by = polar(19.3, k * 30 + 15)
        f.add(sd_seg(x, y, ax, ay, bx, by, 1.0), 0.6, glow=False)

    f, x, y = new("beam_pulse", 36, 36)
    f.add(sd_circle(x, y, 3.4))
    f.add(sd_ring(x, y, 7.6, 1.4))
    f, x, y = new("beam_arc", 36, 36)
    zz = [(-2.0, -9.5), (3.8, -2.6), (-3.8, 2.2), (2.0, 9.5)]
    for a, b in zip(zz[:-1], zz[1:]):
        f.add(sd_seg(x, y, a[0], a[1], b[0], b[1], 2.2))
    f, x, y = new("beam_frost", 36, 36)
    for k in range(3):
        ax, ay = polar(9.5, k * 60)
        f.add(sd_seg(x, y, -ax, -ay, ax, ay, 1.6))
        for sgn in (-1, 1):
            cx, cy = polar(6.2 * sgn, k * 60)
            tx, ty = polar(2.6, k * 60 + 90)
            f.add(sd_seg(x, y, cx - tx, cy - ty, cx + tx, cy + ty, 1.3))
    f, x, y = new("beam_ember", 36, 36)
    body = smin(sd_circle(x, y, 5.6, 0, 3.2), sd_poly(x, y, [(-4.4, 0.6), (4.4, 0.6), (0.9, -10.0)]), 2.5)
    f.add(body)
    f.cut(sd_circle(x, y, 2.5, 0, 4.6))

    # ---- missile: a dart with a three-part body ----
    f, x, y = new("missile", 56, 36)
    f.add(sd_box(x, y, -2.5, 0, 10.0, 3.3, 1.0))
    f.add(sd_poly(x, y, [(9.4, -3.3), (18.5, 0.0), (9.4, 3.3)]))
    f.add(sd_poly(x, y, [(-12.5, -3.3), (-6.0, -3.3), (-13.5, -9.5), (-18.0, -9.5)]))
    f.add(sd_poly(x, y, [(-12.5, 3.3), (-6.0, 3.3), (-13.5, 9.5), (-18.0, 9.5)]))
    f.add(sd_seg(x, y, -13.5, 0, -19.5, 0, 2.0))
    for sx in (-5.6, 1.0):
        f.cut(sd_box(x, y, sx, 0, 0.75, 5.0))

    # ---- energy gauge pieces: slanted like the strands of the coil ----
    f, x, y = new("seg_full", 18, 26)
    seg = [(-3.9, 7.5), (0.7, 7.5), (3.9, -7.5), (-0.7, -7.5)]
    f.add(sd_poly(x, y, seg))
    f, x, y = new("seg_empty", 18, 26)
    f.add(sd_poly(x, y, seg), 0.9, glow=False)
    f, x, y = new("tank_full", 24, 30)
    f.add(sd_seg(x, y, -2.8, 7.0, 2.8, -7.0, 5.6))
    f, x, y = new("tank_empty", 24, 30)
    f.add(stroke(sd_seg(x, y, -2.8, 7.0, 2.8, -7.0, 5.6), 1.3), 0.9, glow=False)
    f, x, y = new("caret", 24, 20)
    f.add(sd_poly(x, y, [(-4.6, -3.6), (4.6, -3.6), (0.0, 3.8)]))

    # ---- small symbols ----
    f, x, y = new("hazard", 52, 52)
    for k in range(3):
        p0 = polar(11.8, k * 120 - 17)
        p1 = polar(11.8, k * 120 + 17)
        p2 = polar(18.5, k * 120)
        f.add(sd_poly(x, y, [p0, p1, p2]))
        f.add(sd_arc(x, y, 11.6, 1.6, k * 120 + 60, 40))
    f.add(sd_seg(x, y, 0, -5.6, 0, 1.2, 2.6))
    f.add(sd_circle(x, y, 1.6, 0, 5.4))
    f, x, y = new("radio", 44, 38)
    for i, hh in enumerate((3.0, 7.5, 10.5, 5.0, 8.5, 2.5)):
        xx = -11.25 + i * 4.5
        f.add(sd_seg(x, y, xx, -hh, xx, hh, 2.3))
    f, x, y = new("log", 42, 42)
    f.add(stroke(sd_poly(x, y, [(-9, -5), (-5, -9), (7, -9), (7, 9), (-9, 9)]), 1.4))
    f.add(sd_seg(x, y, -3.5, 0.5, 3.5, 0.5, 1.7))
    f.add(sd_seg(x, y, 0, -3.0, 0, 4.0, 1.7))
    f.add(sd_seg(x, y, -1.5, -11.6, 10.0, -11.6, 1.2), 0.7)
    f.add(sd_seg(x, y, 10.0, -11.6, 10.0, 5.5, 1.2), 0.7)
    f, x, y = new("led", 26, 26)
    f.add(sd_circle(x, y, 1.8))
    f, x, y = new("corner", 38, 38)            # top-left bracket; rotate for the others
    for a, b in (((-10, 10), (-10, -5)), ((-10, -5), (-5, -10)), ((-5, -10), (10, -10))):
        f.add(sd_seg(x, y, a[0], a[1], b[0], b[1], 2.0))
    f.add(sd_seg(x, y, -5.5, 10, -5.5, -2.5, 1.0), 0.6, glow=False)
    f.add(sd_seg(x, y, -2.5, -5.5, 10, -5.5, 1.0), 0.6, glow=False)
    f, x, y = new("chevron", 24, 26)
    f.add(sd_seg(x, y, -2.8, -4.8, 2.8, 0, 1.8))
    f.add(sd_seg(x, y, 2.8, 0, -2.8, 4.8, 1.8))
    f, x, y = new("dot", 22, 22)
    f.add(sd_circle(x, y, 2.3))
    f, x, y = new("pip", 20, 24)                # beam dial detent
    f.add(sd_poly(x, y, [(-1.2, 4.0), (1.6, 4.0), (1.2, -4.0), (-1.6, -4.0)]))

    f, x, y = new("smoke", 96, 48)
    f.core = np.clip(1.0 - np.hypot(x / 46.0, y / 22.0), 0.0, 1.0) ** 1.5

    # ---- radar / minimap frame: an arched window with a protractor scale ----
    RW, RPOST, RTOP = 70.0, -52.0, -98.0       # half width, post top, arch top (origin = pivot)
    sag = RPOST - RTOP
    RR = (RW * RW + sag * sag) / (2.0 * sag)
    RCY = RTOP + RR
    span = math.degrees(math.asin(RW / RR))
    f, x, y = new("radar_line", 164, 124, cx=82, cy=114)
    f.add(np.maximum(sd_ring(x, y, RR, 1.4, 0, RCY), y - RPOST))
    for sx in (-RW, RW):
        f.add(sd_seg(x, y, sx, RPOST, sx, -4, 1.4))
    f.add(sd_seg(x, y, -RW, -4, -9, -4, 1.4))
    f.add(sd_seg(x, y, 9, -4, RW, -4, 1.4))
    f.add(sd_poly(x, y, [(-5, -4), (5, -4), (0, -11.5)]))
    k = -int(span // 6) * 6
    while k <= span:
        c, s = math.sin(math.radians(k)), -math.cos(math.radians(k))
        r1 = RR + (7.5 if k % 30 == 0 else 4.5)
        f.add(sd_seg(x, y, c * (RR + 2.2), RCY + s * (RR + 2.2), c * r1, RCY + s * r1, 1.1), 0.8 if k % 30 == 0 else 0.55,
              glow=False)
        k += 6
    inside = np.maximum(np.maximum(sd_circle(x, y, RR, 0, RCY), np.abs(x) - RW), y + 4)
    for rr in (34.0, 68.0):
        f.add(np.maximum(sd_ring(x, y, rr, 1.0, 0, -4), inside + 2.0), 0.28, glow=False)
    f.add(np.maximum(sd_seg(x, y, 0, -16, 0, -92, 1.0), inside + 2.0), 0.2, glow=False)
    f, x, y = new("radar_fill", 164, 124, cx=82, cy=114)
    f.add(np.maximum(np.maximum(sd_circle(x, y, RR, 0, RCY), np.abs(x) - RW), y + 4), 1.0, glow=False)
    radar = {"pivot": [82, 114], "half_width": RW, "post_top": RPOST, "arch_top": RTOP,
             "arch_radius": round(RR, 2), "arch_centre_y": round(RCY, 2)}

    # ---- tintable 9-slice chips (speaker name, category, key prompts) ----
    chip = [(0, 0), (37, 0), (44, 7), (44, 24), (0, 24)]
    f, x, y = new("chip_line", 52, 32, cx=4, cy=4)
    f.add(stroke(sd_poly(x, y, chip), 1.3))
    f, x, y = new("chip_solid", 52, 32, cx=4, cy=4)
    f.add(sd_poly(x, y, chip), 1.0, glow=False)
    slices = {"chip_line": [12, 12, 12, 12], "chip_solid": [12, 12, 12, 12]}
    return out, slices, radar


def pack(fields):
    """Shelf-pack into a 1024-wide LA image. Returns (L, A, rects)."""
    names = sorted(fields, key=lambda n: (-fields[n].core.shape[0], n))
    W = 1024
    x = y = PAD
    row_h = 0
    rects = {}
    for n in names:
        h, w = fields[n].core.shape
        if x + w + PAD > W:
            x = PAD
            y += row_h + PAD
            row_h = 0
        rects[n] = [x, y, w, h]
        x += w + PAD
        row_h = max(row_h, h)
    H = (y + row_h + PAD + 3) // 4 * 4
    alpha = np.zeros((H, W), np.float32)
    for n in names:
        rx, ry, w, h = rects[n]
        halo = 0.0 if n in ("seg_empty", "radar_fill", "chip_solid", "smoke") else HALO
        alpha[ry:ry + h, rx:rx + w] = fields[n].alpha(halo=halo)
    return alpha, rects


# --------------------------------------------------------------------------
# coloured 9-slice panels (dark glass with a hairline)
# --------------------------------------------------------------------------
CYAN = np.array([0.31, 0.89, 1.0], np.float32)


def panel(w, h, pts, fill_top, fill_bot, fill_a, line_a, margin=6.0, inner=True):
    W, H = int((w + 2 * margin) * S), int((h + 2 * margin) * S)
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    x = (xs + 0.5) / S - margin
    y = (ys + 0.5) / S - margin
    d = sd_poly(x, y, pts)
    t = np.clip(y / h, 0, 1)[..., None]
    fill = np.array(fill_top, np.float32) * (1 - t) + np.array(fill_bot, np.float32) * t
    # a faint sheen under the top edge, as if the plate had thickness
    sheen = np.exp(-np.maximum(-d - 1.5, 0.0) / 5.0) * np.clip(1.0 - y / 26.0, 0, 1)
    fill = fill + CYAN * 0.07 * sheen[..., None]
    a_fill = np.clip(0.5 - d * S, 0, 1) * fill_a
    line = np.clip(0.5 - stroke(d, 1.1) * S, 0, 1) * line_a
    if inner:
        line = np.maximum(line, np.clip(0.5 - (np.abs(d + 4.5) - 0.4) * S, 0, 1) * 0.22)
    glow = 0.22 * np.exp(-np.maximum(d, 0.0) / 3.0) * (d > 0)
    a_line = np.maximum(line, glow)
    a = a_fill + a_line * (1 - a_fill)
    rgb = (fill * (a_fill * (1 - a_line))[..., None] + CYAN * a_line[..., None]) / np.maximum(a, 1e-4)[..., None]
    rgb = np.where(a[..., None] > 1e-3, rgb, CYAN)
    return np.dstack([np.clip(rgb, 0, 1), a])


# --------------------------------------------------------------------------
# helmet rim (left half; painted whole, then cut into four pieces)
# --------------------------------------------------------------------------
TOP_H, BOT_H = 88, 112        # full-width strips (left half: 640 wide)
TAIL_W, TAIL_H = 64, 200      # the rim running a short way down / up the side
LEDS = [[92.0, 30.0], [110.0, 27.0]]      # x from the left edge, y UP from the bottom edge


def sstep(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def frame():
    """The inside of the helmet around the glass (Claude proposal).

    Not a closed bezel: a thin brow along the top, two bronze cheek plates in
    the bottom corners that run a little way up the sides, bare glass between.
    Graphite under-structure with an engraved tick ring on its lip, bronze
    plates with a gold edge and a gold spine (the arm cannon's plates), a
    darker outer shell behind them. It is dark and out of focus on purpose:
    a silhouette with a few glints, never a picture frame.
    """
    ss = 2
    W, H = 640, 720
    rng = np.random.default_rng(7)
    ys, xs = np.mgrid[0:H * ss, 0:W * ss].astype(np.float32)
    x = (xs + 0.5) / ss
    y = (ys + 0.5) / ss
    yb = 720.0 - y
    # rim thickness along each edge (reference px)
    tab = 5.0 * (1.0 - sstep(26.0, 44.0, 640.0 - x))              # small keystone at the top centre
    t_top = 8.0 + tab + 25.0 * (1.0 - sstep(40.0, 380.0, x)) + 12.0 * (1.0 - sstep(0.0, 110.0, x)) ** 2
    t_bot = 7.0 + 55.0 * (1.0 - sstep(36.0, 360.0, x))
    t_side = np.maximum(14.0 - 26.0 * sstep(20.0, 120.0, y) - 40.0 * sstep(100.0, 190.0, y),
                        28.0 - 40.0 * sstep(60.0, 290.0, yb) - 40.0 * sstep(230.0, 308.0, yb))
    d_top = y - t_top
    d_bot = (720.0 - t_bot) - y
    d_side = x - t_side
    d = smin(smin(d_top, d_side, 26.0), d_bot, 44.0)
    r = -d                                        # depth into the rim
    near_top = y < 360.0
    on_side = (d_side < d_top) & (d_side < d_bot)

    def band(v, a, b, soft=0.7):
        return np.clip((v - a) / soft + 0.5, 0, 1) * np.clip((b - v) / soft + 0.5, 0, 1)

    grain = ndi.gaussian_filter(rng.random(x.shape).astype(np.float32), 1.2)
    grain = (grain - grain.mean()) / grain.std()
    brushed = ndi.gaussian_filter(rng.random(x.shape).astype(np.float32), (0.6, 9.0))
    brushed = (brushed - brushed.mean()) / brushed.std()

    lit = np.exp(-np.maximum(r, 0.0) / 22.0)      # light comes in through the opening
    RIM_LIGHT = np.array([0.50, 0.70, 0.82], np.float32)
    GRAPHITE = np.array([0.040, 0.046, 0.056], np.float32)
    GOLD = np.array([0.95, 0.74, 0.36], np.float32)
    BRONZE = np.array([0.40, 0.235, 0.110], np.float32)

    col = GRAPHITE[None, None, :] * (0.45 + 0.9 * lit + 0.05 * grain)[..., None]
    # rounded lip catching a little light from the scene and the display
    col += RIM_LIGHT * (0.12 * np.exp(-((r - 1.8) / 1.3) ** 2))[..., None]
    # engraved tick ring on the lip, like the bezel of an instrument
    u = np.where(on_side, y, x)
    minor = (np.abs((u + 5.0) % 10.0 - 5.0) < 0.6) & (r > 4.6) & (r < 7.6)
    major = (np.abs((u + 25.0) % 50.0 - 25.0) < 0.9) & (r > 4.6) & (r < 9.6)
    col += (RIM_LIGHT * 0.20)[None, None, :] * (minor | major)[..., None] * (0.35 + 0.65 * lit)[..., None]
    # a thin gold line behind the ticks along the brow
    col += GOLD * (0.20 * band(r, 11.6, 12.8) * near_top * lit)[..., None]

    # bronze cheek plates where the rim is thick (bottom corners)
    P0 = 12.0
    cheek = (~near_top) & (r > P0) & (x < 344.0 - 2.4 * (r - P0))
    plate = cheek.astype(np.float32)
    plate = np.clip(ndi.gaussian_filter(plate, 1.2 * ss) * 2.0 - 0.5, 0, 1)   # round the plate's nose
    soft = ndi.gaussian_filter(plate, 1.6 * ss)
    plate_edge = np.clip(1.0 - np.abs(soft - 0.62) * 5.0, 0, 1) * plate
    col *= (1.0 - 0.8 * np.clip(ndi.gaussian_filter(plate, 3.0 * ss) * 1.3, 0, 1) * (1 - plate))[..., None]
    pr = r - P0                                   # depth into the plate
    plit = np.exp(-np.maximum(pr, 0.0) / 20.0)
    bz = BRONZE[None, None, :] * (0.04 + 0.72 * plit ** 1.5 + 0.03 * brushed * plit)[..., None]
    # a soft sheen running along the plate, as on brushed metal under a strip of light
    bz += np.array([0.95, 0.74, 0.50], np.float32) * (0.14 * np.exp(-((pr - 6.0) / 3.0) ** 2) * (0.75 + 0.2 * brushed))[..., None]
    bz += GOLD * (0.22 * plate_edge * (0.3 + 0.7 * plit))[..., None]
    # thin gold spine along the middle of each plate, like the cannon's plates
    spine = band(pr, 15.0, 16.8) * plate * (x < 286.0)
    bz = bz * (1 - spine[..., None]) + GOLD * (spine * (0.06 + 0.42 * plit))[..., None]
    col = col * (1 - plate[..., None]) + bz * plate[..., None]
    # darker outer shell laid over the plates in the far corners
    shell = np.clip((pr - 31.0) / 1.2, 0, 1) * (~near_top)
    sh_col = GRAPHITE[None, None, :] * (0.40 + 0.05 * grain)[..., None]
    col *= (1.0 - 0.6 * band(pr, 29.0, 31.0, 1.2) * (~near_top))[..., None]
    col = col * (1 - shell[..., None]) + sh_col * shell[..., None]
    col += RIM_LIGHT * (0.03 * band(pr, 31.0, 32.2) * (~near_top))[..., None]
    # fasteners near the nose of each plate
    for bx, by in ((300.0, 720.0 - 21.5), (276.0, 720.0 - 24.5)):
        dd = np.hypot(x - bx, y - by)
        col *= (1.0 - 0.75 * band(dd, 2.0, 3.2))[..., None]
        col += GOLD * (0.16 * np.exp(-(dd / 1.3) ** 2))[..., None]
    # LED sockets (the lights themselves are sprites, so the game can switch them)
    for lx, ly in LEDS:
        dd = np.hypot(x - lx, y - (720.0 - ly))
        col *= (1.0 - 0.92 * np.clip(1.0 - (dd - 2.8) / 1.2, 0, 1))[..., None]
    # centre seam where the two halves of the helmet meet
    col *= (1.0 - 0.85 * np.clip(1.0 - (640.0 - x) / 0.9, 0, 1))[..., None]

    rim_a = np.clip(0.5 - d * 0.9, 0, 1)
    sig = 1.7 * ss                                # out of focus: a few centimetres from the eye
    pm = ndi.gaussian_filter(col * rim_a[..., None], (sig, sig, 0), mode="nearest")
    ra = ndi.gaussian_filter(rim_a, sig, mode="nearest")
    pen = 0.36 * np.exp(-np.maximum(d, 0.0) / 12.0)       # soft shadow of the rim on the glass
    a = ra + pen * (1 - ra)
    rgb = pm / np.maximum(a, 1e-4)[..., None]
    img = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    img = img.reshape(H, ss, W, ss, 4).mean(axis=(1, 3))          # downsample
    return {
        "visor_frame_top": img[:TOP_H],
        "visor_frame_bottom": img[H - BOT_H:],
        "visor_frame_side_top": img[TOP_H:TOP_H + TAIL_H, :TAIL_W],
        "visor_frame_side_bottom": img[H - BOT_H - TAIL_H:H - BOT_H, :TAIL_W],
    }


# --------------------------------------------------------------------------
# glass: scratches (R), dust (G), smudge (B), static noise (A)
# --------------------------------------------------------------------------
def glass(n=512):
    rng = np.random.default_rng(11)
    ss = 2
    N = n * ss
    ys, xs = np.mgrid[0:N, 0:N].astype(np.float32)

    def wrapd(a, b):
        d = np.abs(a - b)
        return np.minimum(d, N - d)

    scr = np.zeros((N, N), np.float32)
    for i in range(46):
        cx, cy = rng.random(2) * N
        ang = rng.choice([0.5, 2.3]) + rng.normal(0, 0.35)
        ln = rng.uniform(30, 190) * ss * (0.4 if rng.random() < 0.5 else 1.0)
        amp = rng.uniform(0.25, 1.0) ** 2
        bend = rng.normal(0, 0.0012)
        px = wrapd(xs, cx) * np.sign(((xs - cx + N / 2) % N) - N / 2)
        py = wrapd(ys, cy) * np.sign(((ys - cy + N / 2) % N) - N / 2)
        al = px * math.cos(ang) + py * math.sin(ang)
        ac = -px * math.sin(ang) + py * math.cos(ang) - bend * al * al
        taper = np.clip(1.0 - (np.abs(al) / (ln / 2)) ** 2, 0, 1)
        scr = np.maximum(scr, amp * taper * np.clip(1.0 - np.abs(ac) / 0.9, 0, 1))
    dust = np.zeros((N, N), np.float32)
    for i in range(190):
        cx, cy = rng.random(2) * N
        rad = rng.uniform(0.7, 2.4) * ss * (2.2 if rng.random() < 0.06 else 1.0)
        amp = rng.uniform(0.2, 1.0)
        dd = np.hypot(wrapd(xs, cx), wrapd(ys, cy))
        dust = np.maximum(dust, amp * np.clip(1.0 - (dd / rad) ** 2, 0, 1))
    smudge = np.zeros((N, N), np.float32)
    for sig, wgt in ((90, 1.0), (36, 0.6), (14, 0.3)):
        smudge += wgt * ndi.gaussian_filter(rng.random((N, N)).astype(np.float32), sig * ss / 2, mode="wrap") / (1.0 / sig)
    wipe = ndi.gaussian_filter(rng.random((N, N)).astype(np.float32), (5, 80), mode="wrap")
    smudge = (smudge - smudge.min()) / (smudge.max() - smudge.min())
    wipe = (wipe - wipe.min()) / (wipe.max() - wipe.min())
    smudge = np.clip(0.7 * smudge + 0.3 * wipe, 0, 1)

    def down(a):
        return a.reshape(n, ss, n, ss).mean(axis=(1, 3))

    noise = rng.integers(8, 256, (n, n)).astype(np.float32) / 255.0
    return np.dstack([np.clip(down(scr) * 1.6, 0, 1), down(dust), down(smudge), noise])


# --------------------------------------------------------------------------
def save(name, arr, mode=None):
    im = Image.fromarray((np.clip(arr, 0, 1) * 255.0 + 0.5).astype(np.uint8), mode)
    im.save(os.path.join(OUT, name), optimize=True)
    print("  %-24s %4d x %-4d %s" % (name, im.size[0], im.size[1], im.mode))


def main():
    os.makedirs(OUT, exist_ok=True)
    fields, slices, radar = icons()
    alpha, rects = pack(fields)
    save("hud_atlas.png", np.dstack([np.ones_like(alpha), alpha]), "LA")

    info = [(12, 0), (64, 0), (64, 52), (52, 64), (0, 64), (0, 12)]
    tip = [(11, 0), (85, 0), (96, 20), (85, 40), (11, 40), (0, 20)]
    panels = {
        "panel_info": panel(64, 64, info, (0.024, 0.070, 0.098), (0.008, 0.030, 0.048), 0.94, 0.9),
        "panel_tip": panel(96, 40, tip, (0.018, 0.062, 0.086), (0.008, 0.034, 0.052), 0.86, 0.75, inner=False),
    }
    for name, img in panels.items():
        save(name + ".png", img)                 # S x, drawn by HudSkin.draw_panel
        h, w = img.shape[:2]
        pm = img.copy()
        pm[..., :3] *= pm[..., 3:]
        pm = pm.reshape(h // S, S, w // S, S, 4).mean(axis=(1, 3))
        pm[..., :3] /= np.maximum(pm[..., 3:], 1e-4)
        save(name + "_1x.png", pm)               # 1 x, for StyleBoxTexture on Control nodes

    for name, img in frame().items():
        save(name + ".png", img)
    save("visor_glass.png", glass())

    meta = {
        "scale": S,
        "icons": rects,
        "slices": slices,
        "panels": {
            "panel_info": {"margin": [26, 26, 26, 26], "expand": 6},
            "panel_tip": {"margin": [24, 25, 24, 25], "expand": 6},
        },
        "frame": {"top_h": TOP_H, "bottom_h": BOT_H, "tail_w": TAIL_W, "tail_h": TAIL_H, "leds": LEDS},
        "radar": radar,
    }
    with open(os.path.join(OUT, "hud_atlas.json"), "w") as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    print("  hud_atlas.json           %d icons" % len(rects))


if __name__ == "__main__":
    main()
