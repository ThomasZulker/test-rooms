"""Crusader bay console (CLAUDE PROPOSAL look): a gothic lectern. An octagonal
stem with a brass knop on a moulded base, a slanted key deck, and a screen
under a gabled hood with three pinnacles, like a small shrine to the ship's
log. Also the wall-mounted version (no stem; a shelf on brackets and a conduit
dropping to the floor).

    python3 tools/art2/props/console.py [--noao]
writes assets/art2/props/console.glb/.json and console_wall.glb/.json.

Both face local +Z and stand on the floor at the origin (the wall version has
the wall plane at z = 0), matching scripts/prologue/console.gd: the screen's
centre is at y = 1.45 +- 0.03, so the scan marker sits on the screen.
Nodes: "Body" (cr_trim) and "Screen" (glow_73ccff: the screen quad, UV 0..1,
plus the status lamp, UV.x = 2.5; scripts/art/props/console.gd swaps in
assets/art2/shaders/screen.gdshader).
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit

SCREEN_MAT = "glow_73ccff"


def frame(O, rx):
    """Local frame rotated by rx about X at O -> (to_world(x, y, z), (ex, ey, ez))."""
    c, s = math.cos(rx), math.sin(rx)
    O = v3(O)
    ex, ey, ez = v3(1, 0, 0), v3(0, c, s), v3(0, -s, c)
    return (lambda x, y, z: O + ex * x + ey * y + ez * z), (ex, ey, ez)


def poly(k, pts, band, face_to, f=(0.0, 1.0), axis_u=None, u0=0.0):
    """Flat convex polygon on a plain band (planar mapping, U along axis_u)."""
    P = np.array(pts, np.float64)
    n = unit(np.cross(P[1] - P[0], P[2] - P[0]))
    au = unit(v3(axis_u)) if axis_u is not None else unit(P[1] - P[0])
    av = np.cross(n, au)
    va, vb = k.band_v(band, *f)
    s = P @ av
    t = (s - s.min()) / max(s.max() - s.min(), 1e-6)
    UV = np.stack([u0 + (P @ au - (P @ au).min()) / k.u_m, va + (vb - va) * t], -1)
    k.emit(P, UV, [(0, i, i + 1) for i in range(1, len(P) - 1)], "trim", face_to=face_to)


def shrine(k, ks, F, ax, sw, sh, bw, bh, wing_x, eave_y, apex_y, z_back, z_bez, z_scr, z_wing, z_eave, z_apex, back=True, t=0.022):
    """The screen under its gabled hood. Sizes are half-extents in the frame F
    (x right, y up, z toward the viewer). Returns the hood's outer path."""
    ex, ey, ez = ax
    o = F(0, 0, 0)
    # ---- hood: two wings and a gable, a plate t thick, raked so the gable overhangs most
    path = [(-wing_x, -bh), (-wing_x, eave_y), (0.0, apex_y), (wing_x, eave_y), (wing_x, -bh)]
    zf = [z_wing, z_eave, z_apex, z_eave, z_wing]
    P2 = np.array(path)
    seg_n = []
    for i in range(4):
        d = unit(P2[i + 1] - P2[i])
        seg_n.append(np.array([-d[1], d[0]]))           # outward = left of travel
    inner = []
    for i in range(5):
        if i == 0:
            off = seg_n[0]
        elif i == 4:
            off = seg_n[3]
        else:
            off = (seg_n[i - 1] + seg_n[i]) / (1.0 + float(np.dot(seg_n[i - 1], seg_n[i])))
        inner.append(P2[i] - off * t)
    u = 0.0
    for i in range(4):
        a, b, qa, qb = P2[i], P2[i + 1], inner[i], inner[i + 1]
        n3 = ex * seg_n[i][0] + ey * seg_n[i][1]
        L = float(np.linalg.norm(b - a))
        p = [F(a[0], a[1], z_back), F(b[0], b[1], z_back), F(b[0], b[1], zf[i + 1]), F(a[0], a[1], zf[i])]
        k.quad(p[0], p[1], p[2], p[3], {"band": "rivet_strip", "us": 2.0}, u0=u, face_to=np.mean(p, 0) + n3)
        p = [F(a[0], a[1], zf[i]), F(b[0], b[1], zf[i + 1]), F(qb[0], qb[1], zf[i + 1]), F(qa[0], qa[1], zf[i])]
        k.quad(p[0], p[1], p[2], p[3], "brass", u0=u, face_to=np.mean(p, 0) + ez)
        p = [F(qa[0], qa[1], z_bez), F(qb[0], qb[1], z_bez), F(qb[0], qb[1], zf[i + 1]), F(qa[0], qa[1], zf[i])]
        k.quad(p[0], p[1], p[2], p[3], "steel_dark", u0=u, face_to=np.mean(p, 0) - n3)
        u += L * 2.0 / k.u_m
    for i, q in ((0, inner[0]), (4, inner[4])):            # the feet of the wings
        a = P2[i]
        p = [F(a[0], a[1], z_back), F(q[0], q[1], z_back), F(q[0], q[1], zf[i]), F(a[0], a[1], zf[i])]
        k.quad(p[0], p[1], p[2], p[3], "brass", face_to=np.mean(p, 0) - ey)
    # underside of the housing between the wings
    p = [F(-wing_x + t, -bh, z_back), F(wing_x - t, -bh, z_back), F(wing_x - t, -bh, z_bez), F(-wing_x + t, -bh, z_bez)]
    k.quad(p[0], p[1], p[2], p[3], "steel_dark", face_to=np.mean(p, 0) - ey)
    # ---- face: bezel round the screen, brass reveal down to the glass, oxblood tympanum in the gable
    xi = wing_x - t
    outer = [(-xi, -bh), (xi, -bh), (xi, bh), (-xi, bh)]
    hole = [(-sw, -sh), (sw, -sh), (sw, sh), (-sw, sh)]
    for i in range(4):
        j = (i + 1) % 4
        p = [F(*outer[i], z_bez), F(*outer[j], z_bez), F(*hole[j], z_bez), F(*hole[i], z_bez)]
        k.quad(p[0], p[1], p[2], p[3], {"band": "rib_steel", "us": 2.0} if i % 2 == 0 else {"band": "rivet_strip", "us": 2.0, "v": (0.1, 0.9)},
               face_to=np.mean(p, 0) + ez)
        p = [F(*hole[i], z_bez), F(*hole[j], z_bez), F(*hole[j], z_scr), F(*hole[i], z_scr)]
        k.quad(p[0], p[1], p[2], p[3], "brass", face_to=o + ez * z_scr)
    ty = eave_y - t * 0.6
    tri = [F(-xi, bh, z_bez), F(xi, bh, z_bez), F(xi, ty, z_bez), F(0, apex_y - t * 1.3, z_bez), F(-xi, ty, z_bez)]
    poly(k, tri, "oxblood", face_to=np.mean(tri, 0) + ez, axis_u=ex)
    p = [F(-xi, bh - 0.012, z_bez + 0.006), F(xi, bh - 0.012, z_bez + 0.006), F(xi, bh + 0.014, z_bez + 0.006), F(-xi, bh + 0.014, z_bez + 0.006)]
    k.quad(p[0], p[1], p[2], p[3], "brass", face_to=np.mean(p, 0) + ez)        # bead under the tympanum
    # ---- back: a service panel (gauges) under a plain gable
    if back:
        p = [F(wing_x, -bh, z_back), F(-wing_x, -bh, z_back), F(-wing_x, eave_y, z_back), F(wing_x, eave_y, z_back)]
        k.quad(p[0], p[1], p[2], p[3], {"band": "greeble", "us": 1.0 / (2 * wing_x)}, u0=0.25, face_to=np.mean(p, 0) - ez)
        tri = [F(wing_x, eave_y, z_back), F(-wing_x, eave_y, z_back), F(0, apex_y, z_back)]
        poly(k, tri, "steel", face_to=np.mean(tri, 0) - ez, axis_u=ex)
    # ---- pinnacles on the shoulders and the apex
    for (px, py, sc) in ((-wing_x, eave_y, 1.0), (wing_x, eave_y, 1.0), (0.0, apex_y, 1.35)):
        zc = (z_back + (z_eave if sc == 1.0 else z_apex)) / 2.0
        k.lathe(F(px, py - 0.01, zc), [(0.036 * sc, 0.0), (0.036 * sc, 0.03 * sc), (0.015 * sc, 0.055 * sc), (0.027 * sc, 0.08 * sc), (0.0, 0.16 * sc)],
                [{"band": "rib_brass", "u_span": 0.0625}, {"band": "brass"}, {"band": "brass"}, {"band": "brass"}], smooth=[False, False, False], n=4, axis=ey, ref=ex + ez)
    # ---- the screen itself and the status lamp (their own node, their own shader)
    P = [F(-sw, -sh, z_scr), F(sw, -sh, z_scr), F(sw, sh, z_scr), F(-sw, sh, z_scr)]
    ks.emit(P, [(0, 1), (1, 1), (1, 0), (0, 0)], [(0, 1, 2, 3)], SCREEN_MAT, face_to=o + ez * 5.0)
    ly = (bh + apex_y - t * 1.3) / 2.0 + 0.004
    r = min(0.034, (apex_y - bh) * 0.3)
    P = [F(0, ly - r, z_bez + 0.008), F(r, ly, z_bez + 0.008), F(0, ly + r, z_bez + 0.008), F(-r, ly, z_bez + 0.008)]
    ks.emit(P, [(2.5, 0.5)] * 4, [(0, 1, 2, 3)], SCREEN_MAT, face_to=o + ez * 5.0)
    return path


def rail(k, pts, r=0.017):
    """Brass grab rail: a tube with mitred corners."""
    circ = 2 * math.pi * r
    k.sweep(np.array(pts, np.float64), Profile.circle(r, 5, {"band": "pipe_brass"}), flip=True, us=k.bands["pipe_brass"]["m"] / circ)


def deck(k, Fd, hw, hd, th, u0):
    """Slanted key deck: the cr_trim "console" band on top, brass edges."""
    top = [Fd(-hw, th, hd), Fd(hw, th, hd), Fd(hw, th, -hd), Fd(-hw, th, -hd)]
    bot = [Fd(-hw, -th, hd), Fd(hw, -th, hd), Fd(hw, -th, -hd), Fd(-hw, -th, -hd)]
    c = Fd(0, 0, 0)
    k.quad(top[0], top[1], top[2], top[3], {"band": "console", "us": 1.0}, u0=u0, face_to=c + (top[0] - bot[0]) * 50)
    k.quad(bot[0], bot[1], top[1], top[0], "brass", face_to=Fd(0, 0, 5))                    # front lip
    k.quad(bot[1], bot[2], top[2], top[1], "brass", face_to=Fd(5, 0, 0))
    k.quad(bot[3], bot[0], top[0], top[3], "brass", face_to=Fd(-5, 0, 0))
    k.quad(bot[3], bot[2], bot[1], bot[0], "steel_dark", face_to=Fd(0, -5, 0))
    k.quad(bot[2], bot[3], top[3], top[2], "steel_dark", face_to=Fd(0, 0, -5))
    # wrist rail: a brass bar standing proud along the front edge
    k.box(Fd(0, th * 0.4, hd + 0.012), (2 * hw + 0.03, 0.034, 0.034), "rib_brass", basis=np.stack([Fd(1, 0, 0) - c, Fd(0, 1, 0) - c, Fd(0, 0, 1) - c], 1))


def gusset(k, a, b, c, thick=0.012):
    """Triangular bracket plate (both sides and the sloping edge)."""
    a, b, c = v3(a), v3(b), v3(c)
    n = unit(np.cross(b - a, c - a)) * thick / 2
    for s in (1.0, -1.0):
        tri = [a + n * s, b + n * s, c + n * s]
        poly(k, tri, "brass", face_to=np.mean(tri, 0) + n * s * 50)
    k.quad(a - n, c - n, c + n, a + n, "brass", face_to=(a + c) / 2 + ((a + c) / 2 - b))


def build_stand():
    k, ks = Kit(), Kit()
    # ---- moulded base, octagonal stem with a knop, capital
    prof = [(0.36, 0.0), (0.36, 0.055), (0.315, 0.095), (0.315, 0.13), (0.20, 0.19), (0.118, 0.27),
            (0.108, 0.56), (0.155, 0.60), (0.155, 0.635), (0.105, 0.675), (0.10, 0.90), (0.19, 0.985), (0.235, 1.015), (0.235, 1.05)]
    segs = [{"band": "steel", "u_span": 0.5}, {"band": "steel_bare"}, {"band": "brass", "u_span": 0.5}, {"band": "rivet_strip", "u_span": 0.5, "v": (0.1, 0.9)},
            {"band": "steel_dark"}, {"band": "lancets", "u_span": 0.25, "col": (1, 1, 1, 0.4)}, {"band": "brass"}, {"band": "rib_brass", "u_span": 0.25}, {"band": "brass"},
            {"band": "rib_steel", "u_span": 0.25}, {"band": "brass"}, {"band": "rib_brass", "u_span": 0.25}, {"band": "steel_dark"}]
    k.lathe((0, 0, 0), prof, segs, smooth=[False] * 12, n=8, ref=(math.cos(math.pi / 8), 0, math.sin(math.pi / 8)))
    cap = [(0.235 * math.cos(math.pi / 8 + i * math.pi / 4), 1.05, 0.235 * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]
    poly(k, cap, "steel_dark", face_to=(0, 5, 0), axis_u=(1, 0, 0))
    # ---- neck between the capital and the housing, a vent on its back
    k.box((0, 1.10, -0.07), (0.36, 0.16, 0.24), {"*": "steel", "-z": {"band": "vent", "us": 1.0 / 0.36 * 1.0, "v": (0.08, 0.92)}, "+x": "rivet_strip", "-x": "rivet_strip"}, skip=("-y",))
    # ---- key deck
    Fd, axd = frame((0, 1.045, 0.215), 0.62)
    deck(k, Fd, 0.42, 0.15, 0.0225, u0=0.08 / 4)
    for sx in (-1, 1):
        gusset(k, (sx * 0.17, 1.03, 0.12), Fd(sx * 0.17, -0.0225, 0.13), (sx * 0.17, 0.90, 0.10))
    # ---- screen under its hood
    F, ax = frame((0, 1.45, -0.08), -0.32)
    shrine(k, ks, F, ax, sw=0.40, sh=0.27, bw=0.455, bh=0.345, wing_x=0.48, eave_y=0.365, apex_y=0.515,
           z_back=-0.09, z_bez=0.085, z_scr=0.068, z_wing=0.12, z_eave=0.215, z_apex=0.26)
    # ---- grab rails from the wings down to the deck
    for sx in (-1, 1):
        rail(k, [F(sx * 0.47, 0.12, 0.02), F(sx * 0.535, 0.12, 0.02), Fd(sx * 0.535, 0.0, 0.07), Fd(sx * 0.41, 0.0, 0.07)])
    # ---- cable trunk from the neck into the floor, with a floor collar
    hose = [(0.10, 1.10, -0.17), (0.15, 0.96, -0.28), (0.25, 0.48, -0.335), (0.30, 0.12, -0.32), (0.30, 0.0, -0.32)]
    r = 0.042
    k.sweep(np.array(hose), Profile.circle(r, 6, {"band": "hose"}), flip=True, us=k.bands["hose"]["m"] / (2 * math.pi * r), N0=(1, 0, 0))
    k.lathe((0.30, 0, -0.32), [(0.085, 0.0), (0.085, 0.03), (0.055, 0.05)], [{"band": "brass", "u_span": 0.125}, {"band": "rib_brass", "u_span": 0.125}], smooth=[False], n=6)
    return k, ks


def build_wall():
    k, ks = Kit(), Kit()
    F, ax = frame((0, 1.45, 0.0), 0.0)
    # ---- back plate bolted to the wall, a vent apron under the shelf
    p = [F(-0.64, -0.80, 0.012), F(0.64, -0.80, 0.012), F(0.64, -0.44, 0.012), F(-0.64, -0.44, 0.012)]
    k.quad(p[0], p[1], p[2], p[3], {"band": "vent", "us": 1.0 / 1.28 * 2.0}, u0=0.0, face_to=F(0, -0.6, 5))
    for sx in (-1, 1):
        q = [F(sx * 0.64, -0.80, 0.0), F(sx * 0.64, -0.80, 0.012), F(sx * 0.64, -0.44, 0.012), F(sx * 0.64, -0.44, 0.0)]
        k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=F(sx * 5, -0.6, 0))
    q = [F(-0.64, -0.80, 0.0), F(0.64, -0.80, 0.0), F(0.64, -0.80, 0.012), F(-0.64, -0.80, 0.012)]
    k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=F(0, -5, 0))
    # ---- screen under its hood, flat on the wall
    shrine(k, ks, F, ax, sw=0.50, sh=0.35, bw=0.56, bh=0.43, wing_x=0.59, eave_y=0.455, apex_y=0.635,
           z_back=0.0, z_bez=0.11, z_scr=0.092, z_wing=0.14, z_eave=0.22, z_apex=0.27, back=False)
    # ---- key shelf on two brass brackets
    Fd, axd = frame((0, 0.95, 0.165), 0.5)
    deck(k, Fd, 0.50, 0.15, 0.0225, u0=(2.0 + 0.0) / 4)
    for sx in (-1, 1):
        gusset(k, (sx * 0.36, 0.99, 0.012), Fd(sx * 0.36, -0.0225, 0.10), (sx * 0.36, 0.72, 0.012))
    # ---- grab rails either side of the hood
    for sx in (-1, 1):
        rail(k, [F(sx * 0.585, 0.22, 0.06), F(sx * 0.655, 0.22, 0.06), F(sx * 0.655, -0.30, 0.06), F(sx * 0.585, -0.30, 0.06)])
    # ---- conduit dropping to the floor, two brass clamps, a floor shoe
    cx, w, d = 0.30, 0.13, 0.055
    y0, y1 = 0.0, 0.66
    k.quad((cx - w / 2, y0, d), (cx + w / 2, y0, d), (cx + w / 2, y1, d), (cx - w / 2, y1, d), {"band": "conduit", "us": 1.0}, face_to=(cx, 0.3, 5))
    for sx in (-1, 1):
        k.quad((cx + sx * w / 2, y0, 0), (cx + sx * w / 2, y0, d), (cx + sx * w / 2, y1, d), (cx + sx * w / 2, y1, 0), "steel_dark", face_to=(cx + sx * 5, 0.3, 0))
    for y in (0.16, 0.50):
        k.box((cx, y, d / 2 + 0.006), (w + 0.05, 0.05, d + 0.012), "rib_brass", skip=("-z",))
    k.box((cx, 0.03, d / 2 + 0.01), (w + 0.07, 0.06, d + 0.03), "steel_bare", skip=("-z", "-y"))
    return k, ks


if __name__ == "__main__":
    from prop import export_prop
    ao = "--noao" not in sys.argv
    for name, fn in (("console", build_stand), ("console_wall", build_wall)):
        k, ks = fn()
        print(name, k.stats()["main_tris"], "+", ks.stats()["main_tris"], "tris")
        export_prop(name, [{"name": "Body", "kit": k}, {"name": "Screen", "kit": ks, "parent": "Body"}], ao=ao,
                    ao_strength=0.55, ao_distance=0.5, ground=True, extra={"screen_y": 1.45, "faces": "+z", "wall": name.endswith("wall")})
