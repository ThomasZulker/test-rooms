"""The Order's courier (prop "order_courier"). CLAUDE PROPOSAL.

A windowless black iron coffin of a ship: the Order keeps no images, so its
courier has no window, no lens, no lamp, no number and no name. It is blind by
doctrine and finds its way by sound: the one bright thing on it is a plain
polished brass BELL hung mouth-down under the keel (a sounding bell: struck,
then listened to). Everything else is forged plate bound with riveted straps.

Shape: a long hexagonal casket with a flat keel, hard chines and a knife-edge
stem; two wings like cleaver blades (spine aft, ground edge forward, drooping);
two engine drums at the stern quarters with a dull ember grille in each throat;
a skeg; a strongbox hatch in the belly; carrying rails along the chines; two
lifting bands with forged eyes on the back, by which it hangs from the cradle.

Prop space = the placeholder's (scripts/prologue/rooms/lv_bay.gd _shuttle):
origin at the body centre, +Y up, nose toward +Z. About 10.2 m long over the
drums, 6.8 m across the wing tips, bell lip at y = -2.33, lug eyes at y = 1.83.

Nodes:  Hull     everything that is black iron
        Bell     the brass bell and its iron tongue (pivot at the hang point)
        Embers   the two throat grilles (the script drives their glow)
        Hangers  shackles and drop rods from the lug eyes up to y = 3.8, where the
                 placeholder's cradle clamps ended (hide it if the roof cradle
                 comes down to the eyes itself)

    python3 tools/art2/props/order_courier.py [--noao]
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit
from order_bits import od_kit, disc, sq_bolt

IRON = {"mat": "iron", "vs": 0.5}

# ------------------------------------------------------------------ hull sections
# z, half width, keel y, back y, keel half width, back half width, chine top y, flank top y
KEYS = np.array([
    (-4.60, 1.12, -1.20, 1.14, 0.80, 0.52, -0.86, 0.66),
    (-3.50, 1.225, -1.30, 1.22, 0.86, 0.58, -0.93, 0.70),
    (-2.00, 1.37, -1.38, 1.30, 0.98, 0.66, -0.99, 0.74),
    (-0.60, 1.50, -1.40, 1.34, 1.10, 0.72, -1.00, 0.76),
    (2.00, 1.75, -1.40, 1.34, 1.32, 0.80, -0.97, 0.76),
    (3.50, 1.05, -1.02, 1.24, 0.52, 0.46, -0.50, 0.70),
    (4.45, 0.36, -0.28, 1.12, 0.08, 0.12, 0.10, 0.70),
    (4.80, 0.035, 0.26, 1.04, 0.02, 0.02, 0.46, 0.78),
])
HARD = [2.0, 3.5, 4.45]          # creases in the plan (each lies under a strap)
Z0, Z1 = KEYS[0, 0], KEYS[-1, 0]
CHAMFER = 0.04
EDGE = (0.78, 0.80, 0.84, 1.0)     # tint of worn edges: bright enough to draw the facets, never brighter than the bell


def key(z):
    return np.array([np.interp(z, KEYS[:, 0], KEYS[:, i]) for i in range(1, 8)])


def corners(z):
    """The eight corners of the hull section at z, counter-clockwise seen from the nose side (+z)."""
    w, yb, yt, kb, kt, yl, yh = key(z)
    r = [(kb, yb), (w, yl), (w * 0.92, yh), (kt, yt)]
    return np.array(r + [(-x, y) for x, y in reversed(r)])


def section(z, grow=0.0, chamfer=CHAMFER):
    """16 points: each corner chamfered. grow > 0 offsets the outline outward."""
    c = corners(z)
    n = len(c)
    out = []
    for i in range(n):
        p, a, b = c[i], c[i - 1], c[(i + 1) % n]
        da, db = a - p, b - p
        la, lb = np.linalg.norm(da), np.linalg.norm(db)
        t = min(chamfer, 0.3 * la, 0.3 * lb)
        out.append(p + da / la * t)
        out.append(p + db / lb * t)
    out = np.array(out)
    if grow:
        m = len(out)
        e = np.roll(out, -1, 0) - out
        en = unit(np.stack([e[:, 1], -e[:, 0]], -1))            # outward for a counter-clockwise outline
        res = []
        for i in range(m):
            n0, n1 = en[i - 1], en[i]
            mv = unit(n0 + n1)
            res.append(out[i] + mv * grow / max(float(np.dot(mv, n1)), 0.5))
        out = np.array(res)
    return out


def ring3(z, grow=0.0):
    s = section(z, grow)
    return np.concatenate([s, np.full((len(s), 1), z)], 1)


def build_hull(k, straps):
    """Plates: sixteen strakes (eight faces, eight chamfers) lofted nose to tail, broken at the creases."""
    zs = sorted(set([Z0, Z1] + HARD + list(np.arange(-4.2, 4.4, 0.42)) + [z + s * (hw + 0.03) for z, hw, _ in straps for s in (-1, 1)]))
    zs = [z for i, z in enumerate(zs) if i == 0 or z - zs[i - 1] > 0.06]
    for h in HARD:                                   # make sure the creases are exactly on a station
        j = int(np.argmin([abs(z - h) for z in zs]))
        zs[j] = h
    R = np.array([ring3(z) for z in zs])             # (stations, 16, 3)
    ref = section(-0.6)
    girth = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.roll(ref, -1, 0) - ref, axis=1))])
    breaks = [0] + [zs.index(h) for h in HARD] + [len(zs) - 1]
    for j in range(16):
        j1 = (j + 1) % 16
        is_chamfer = (j % 2 == 0)                    # 0-1 is the chamfer of corner 0, 1-2 a face, ...
        vmid = (girth[j] + girth[j + 1]) / 2.0
        for b0, b1 in zip(breaks[:-1], breaks[1:]):
            A, B = R[b0:b1 + 1, j], R[b0:b1 + 1, j1]
            P = np.stack([A, B], 1)
            zz = np.array(zs[b0:b1 + 1])
            wid = np.linalg.norm(B - A, axis=1)
            cen = v3(0, 0, (zz[0] + zz[-1]) / 2)
            if is_chamfer:
                va, vb = k.band_v("iron_edge")
                UV = np.stack([np.stack([zz / k.u_m, np.full(len(zz), va)], -1), np.stack([zz / k.u_m, np.full(len(zz), vb)], -1)], 1)
                mat = "trim"
            else:
                u = zz * 0.5 + j * 0.37
                UV = np.stack([np.stack([u, (vmid - wid / 2) * 0.5], -1), np.stack([u, (vmid + wid / 2) * 0.5], -1)], 1)
                mat = "iron"
            F = [(r * 2, r * 2 + 1, r * 2 + 3, r * 2 + 2) for r in range(len(zz) - 1)]
            k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), F, mat, face_away=cen, col=EDGE if is_chamfer else None)
    # transom (flat stern plate) and its frame
    t = ring3(Z0)
    c = t.mean(0)
    Pc = np.vstack([t, c])
    k.emit(Pc, k.tile_uv(Pc, v3(0, 0, -1), 0.5), [(i, (i + 1) % 16, 16) for i in range(16)], "iron", face_to=c + v3(0, 0, -5))
    disc(k, (0, 0.1, Z0 - 0.02), (0, 0, -1), 0.36, "boss", n=10, dome=0.05, rings=1)
    # stem: the knife edge at the nose
    s = ring3(Z1)
    c = s.mean(0)
    va, vb = k.band_v("iron_edge")
    k.emit(np.vstack([s, c]), [(0.1, va)] * 16 + [(0.1, vb)], [(i, (i + 1) % 16, 16) for i in range(16)], "trim", face_to=c + v3(0, 0, 5))


def strap(k, z, hw=0.10, t=0.045, band="iron_strap", sides="iron"):
    """A riveted strap right round the hull at z (it follows the taper)."""
    a_in, b_in = ring3(z - hw, -0.012), ring3(z + hw, -0.012)
    a, b = ring3(z - hw, t), ring3(z + hw, t)
    n = len(a)
    seg = np.linalg.norm(np.roll(a, -1, 0) - a, axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg)])
    va, vb = k.band_v(band)
    sa, sb = k.band_v(sides)
    cen = v3(0, 0, z)
    for i in range(n):
        j = (i + 1) % n
        u0, u1 = cum[i] / k.u_m, cum[i + 1] / k.u_m
        mid = (a[i] + a[j] + b[i] + b[j]) / 4.0
        out = mid + (mid - cen) * 3.0
        k.emit([a[i], a[j], b[j], b[i]], [(u0, va), (u1, va), (u1, vb), (u0, vb)], [(0, 1, 2, 3)], "trim", face_to=out)
        k.emit([a_in[i], a_in[j], a[j], a[i]], [(u0, sa), (u1, sa), (u1, sb), (u0, sb)], [(0, 1, 2, 3)], "trim", face_to=mid + v3(0, 0, -5))
        k.emit([b_in[i], b_in[j], b[j], b[i]], [(u0, sa), (u1, sa), (u1, sb), (u0, sb)], [(0, 1, 2, 3)], "trim", face_to=mid + v3(0, 0, 5))


def keel_y(z, top=False):
    kk = key(z)
    return kk[2] if top else kk[1]


def rail_bar(k, z0, z1, hw=0.13, t=0.055, top=False, n=None, band="iron_plate", x=0.0):
    """A flat bar along the keel (or the back): raised, chamfered, lofted along the hull line."""
    n = n or max(2, int(abs(z1 - z0) / 0.45) + 1)
    zs = np.linspace(z0, z1, n)
    sg = 1.0 if top else -1.0
    rows = []
    for z in zs:
        y = keel_y(z, top)
        rows.append([(x - hw, y - sg * 0.01, z), (x - hw, y + sg * (t - 0.018), z), (x - hw + 0.02, y + sg * t, z),
                     (x + hw - 0.02, y + sg * t, z), (x + hw, y + sg * (t - 0.018), z), (x + hw, y - sg * 0.01, z)])
    R = np.array(rows)
    specs = ["iron", "iron_edge", band, "iron_edge", "iron"]
    for j, sp in enumerate(specs):
        va, vb = k.band_v(sp, *((0.1, 0.9) if sp == band else (0.0, 1.0)))
        P = R[:, [j, j + 1]]
        UV = np.stack([np.stack([zs / k.u_m, np.full(n, va)], -1), np.stack([zs / k.u_m, np.full(n, vb)], -1)], 1)
        F = [(r * 2, r * 2 + 1, r * 2 + 3, r * 2 + 2) for r in range(n - 1)]
        mid = P.reshape(-1, 3).mean(0)
        look = mid + v3((-1 if j < 2 else (1 if j > 2 else 0)) * 5.0, sg * (5.0 if j == 2 else 1.0), 0)
        k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), F, "trim", face_to=look)
    for z, s in ((z0, -1), (z1, 1)):                       # end caps
        y = keel_y(z, top)
        P = [(x - hw, y, z), (x + hw, y, z), (x + hw - 0.02, y + sg * t, z), (x - hw + 0.02, y + sg * t, z)]
        k.quad(P[0], P[1], P[2], P[3], "iron_edge", face_to=v3(x, y, z + s * 5.0))


# ------------------------------------------------------------------ wings: cleaver blades
def wing(k, sx):
    a = 0.50                                              # droop (rad)
    root = v3(sx * 1.05, 0.10, 0.0)
    out = v3(sx * math.cos(a), -math.sin(a), 0.0)         # along the span
    nrm = v3(sx * math.sin(a), math.cos(a), 0.0)          # blade normal (upper side)
    span = 2.62
    # stations along the span: (s, z of the ground edge, z of the spine, half thickness at the spine)
    st = [(0.0, 0.35, -3.30, 0.125), (0.55, 0.12, -3.30, 0.11), (1.5, -0.75, -3.30, 0.085), (span, -1.95, -3.22, 0.05)]
    BEV = 0.30                                            # width of the ground bevel behind the edge
    rows = {"edge": [], "bt": [], "st": [], "sb": [], "bb": []}
    for s, ze, zsp, th in st:
        p = root + out * s
        tb = th * 0.34
        rows["edge"].append(p + v3(0, 0, ze))
        rows["bt"].append(p + v3(0, 0, ze - BEV) + nrm * tb)
        rows["bb"].append(p + v3(0, 0, ze - BEV) - nrm * tb)
        rows["st"].append(p + v3(0, 0, zsp) + nrm * th)
        rows["sb"].append(p + v3(0, 0, zsp) - nrm * th)
    R = {kk: np.array(v) for kk, v in rows.items()}
    ss = np.array([s[0] for s in st])
    n = len(st)

    def strip(A, B, mat, look, band_v=None, sub=1):
        """Loft between two rows of points (A -> B across), `sub` pieces across."""
        cols = [A + (B - A) * (i / sub) for i in range(sub + 1)]
        P = np.stack(cols, 1)                              # (n, sub+1, 3)
        if mat == "iron":
            # tile UV in the blade plane: u along z, v along the span
            UV = np.stack([np.stack([c_[:, 2] * 0.5 + 0.21 * sx, ss * 0.5 + 0.13], -1) for c_ in cols], 1)
        else:
            va, vb = k.band_v(band_v)
            UV = np.stack([np.stack([ss / k.u_m + 0.3, np.full(n, va + (vb - va) * (i / sub))], -1) for i in range(sub + 1)], 1)
        C = sub + 1
        F = [(r * C + i, r * C + i + 1, (r + 1) * C + i + 1, (r + 1) * C + i) for r in range(n - 1) for i in range(sub)]
        k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), F, "iron" if mat == "iron" else "trim", face_to=look)

    cen = root + out * span / 2 + v3(0, 0, -1.6)
    strip(R["bt"], R["st"], "iron", cen + nrm * 9, sub=3)                 # upper face
    strip(R["bb"], R["sb"], "iron", cen - nrm * 9, sub=3)                 # lower face
    strip(R["edge"], R["bt"], "trim", cen + nrm * 9 + v3(0, 0, 4), "iron_edge")   # ground bevels
    strip(R["edge"], R["bb"], "trim", cen - nrm * 9 + v3(0, 0, 4), "iron_edge")
    strip(R["sb"], R["st"], "trim", cen + v3(0, 0, -9), "iron_strap")     # the spine: a strap with bolts
    # tip: a thin sliver
    tip = [R["edge"][-1], R["bt"][-1], R["st"][-1], R["sb"][-1], R["bb"][-1]]
    va, vb = k.band_v("iron_edge")
    k.emit(tip, [(0.2, va), (0.25, vb), (0.5, vb), (0.5, va), (0.25, va)], [(0, 1, 2), (0, 2, 3), (0, 3, 4)], "trim", face_to=np.mean(tip, 0) + out * 5)
    # two straps across the blade, both faces (riveted reinforcement where the plates lap)
    for s_mid in (0.62, 1.62):
        for sg in (1, -1):
            pts = []
            for ds in (-0.085, 0.085):
                s = s_mid + ds
                ze = np.interp(s, ss, [q[1] for q in st]) - BEV - 0.03
                zsp = np.interp(s, ss, [q[2] for q in st]) + 0.02
                th = np.interp(s, ss, [q[3] for q in st])
                p = root + out * s
                pts.append((p + v3(0, 0, ze) + nrm * sg * (th * 0.34 + 0.02 + (th * 0.66) * 0.03), p + v3(0, 0, zsp) + nrm * sg * (th + 0.02)))
            (a0, a1), (b0, b1) = pts
            k.quad(a1, a0, b0, b1, "iron_strap", face_to=cen + nrm * sg * 9)
            lift = nrm * sg * 0.025
            k.quad(a1 - lift, a0 - lift, a0, a1, "iron", face_to=(a0 + a1) / 2 - out * 5)
            k.quad(b1 - lift, b0 - lift, b0, b1, "iron", face_to=(b0 + b1) / 2 + out * 5)
            k.quad(a0 - lift, b0 - lift, b0, a0, "iron_edge", face_to=(a0 + b0) / 2 + v3(0, 0, 5))
    # root collar: a forged block on the flank that the blade is driven through.
    # The hull tapers, so the collar follows the line where blade and flank meet.
    def s_at(z):
        return (0.96 * key(z)[0] - abs(root[0])) / math.cos(a)
    za, zb = -3.34, 0.42
    sa, sb = s_at(za), s_at(zb)
    d = unit(v3(0, 0, zb - za) + out * (sb - sa))
    pp = unit(np.cross(nrm, d)) * (1.0 if np.dot(np.cross(nrm, d), out) > 0 else -1.0)
    cc = root + out * ((sa + sb) / 2 + 0.07) + v3(0, 0, (za + zb) / 2)
    bx = np.stack([d, unit(nrm), pp], 1)
    L = float(np.hypot(zb - za, sb - sa)) + 0.16
    k.box(cc, (L, 0.44, 0.34), {"*": "iron_plate", "+y": IRON, "-y": IRON}, basis=bx, bevel=0.035, edge="iron_edge", skip=("-z",))
    for f in (-0.4, 0.0, 0.4):
        for sg in (1, -1):
            sq_bolt(k, cc + d * (f * L) + pp * 0.02 + nrm * sg * 0.22, nrm * sg, 0.11, 0.045, up=d)


# ------------------------------------------------------------------ engine drums
DRUM_C = (1.50, 0.20, -4.40)
THROAT_Z = -0.74


def drum(k, sx):
    c = v3(sx * DRUM_C[0], DRUM_C[1], DRUM_C[2])
    nodes = [(0.445, THROAT_Z), (0.47, -0.95), (0.57, -0.95), (0.61, -0.80), (0.665, -0.80), (0.665, -0.60), (0.625, -0.60),
             (0.645, 0.26), (0.69, 0.26), (0.69, 0.46), (0.645, 0.46), (0.60, 0.62), (0.33, 0.98), (0.0, 1.03)]
    dark = (0.32, 0.30, 0.30, 1.0)
    segs = [{"band": "iron_dark", "col": dark}, {"band": "iron_edge", "col": EDGE}, {"band": "iron"}, {"band": "iron_edge"}, {"band": "iron_strap"},
            {"band": "iron_edge"}, IRON, {"band": "iron_edge"}, {"band": "iron_strap"}, {"band": "iron_edge"}, {"band": "iron"},
            IRON, {"band": "iron_plate", "v": (0.1, 0.9)}]
    sm = [False] * 12
    k.lathe(c, nodes, segs, smooth=sm, n=12, axis=(0, 0, 1), ref=(0, 1, 0))
    # feed pipe from the hull over the drum
    k.pipe([(sx * 1.0, 0.9, -3.7), (sx * 1.25, 1.0, -3.85), (sx * 1.5, 0.92, -4.3), (sx * 1.5, 0.84, -4.95)], r=0.055, band="iron", n=6, bend=0.18, caps="iron_edge")
    k.pipe([(sx * 1.0, -0.62, -3.6), (sx * 1.3, -0.56, -3.85), (sx * 1.5, -0.47, -4.5)], r=0.045, band="iron", n=6, bend=0.18, caps="iron_edge")


def embers(k):
    for sx in (-1, 1):
        c = v3(sx * DRUM_C[0], DRUM_C[1], DRUM_C[2] + THROAT_Z - 0.005)
        disc(k, c, (0, 0, -1), 0.45, "ember", n=12, up=(0, 1, 0))


# ------------------------------------------------------------------ belly: hatch, bell seat, skeg, rails
def hatch(k):
    """Strongbox door in the keel plate: a slab on two hinge barrels, held by one bar."""
    z0, z1, hw = -1.62, 0.05, 0.68
    zc = (z0 + z1) / 2
    y = float(np.mean([keel_y(z0), keel_y(z1)]))
    k.box((0, y - 0.02, zc), (hw * 2, 0.07, z1 - z0), {"*": "iron_edge", "-y": IRON}, bevel=0.03, edge="iron_edge", skip=("+y",))
    # frame: four bars round the door
    for xx, zz, sxx, szz in ((0, z0 - 0.07, hw * 2 + 0.28, 0.10), (0, z1 + 0.07, hw * 2 + 0.28, 0.10), (-hw - 0.09, zc, 0.10, z1 - z0 + 0.04), (hw + 0.09, zc, 0.10, z1 - z0 + 0.04)):
        yy = keel_y(zz)
        k.box((xx, yy - 0.012, zz), (sxx, 0.05, szz), {"*": "iron", "-y": {"band": "iron", "us": 1.0}}, bevel=0.012, edge="iron_edge", skip=("+y",))
    # hinge barrels on the port side
    for zz in (z0 + 0.3, z1 - 0.3):
        k.lathe((-hw - 0.09, y - 0.055, zz - 0.17), [(0.0, 0.0), (0.05, 0.0), (0.05, 0.34), (0.0, 0.34)], [{"band": "iron_edge"}, {"band": "iron"}, {"band": "iron_edge"}], smooth=False, n=6, axis=(0, 0, 1), ref=(0, 1, 0))
        k.box((-hw + 0.1, y - 0.062, zz), (0.42, 0.02, 0.16), {"*": "iron", "-y": "iron_strap"}, skip=("+y",))
    # locking bar across the door, bolted at both ends
    k.box((0.02, y - 0.085, zc), (hw * 2 + 0.36, 0.06, 0.17), {"*": "iron_edge", "-y": {"band": "iron_strap"}}, bevel=0.012, edge="iron_edge", skip=("+y",))
    for xx in (-hw - 0.1, hw + 0.12):
        sq_bolt(k, (xx, y - 0.115, zc), (0, -1, 0), 0.10, 0.045, up=(0, 0, 1), ang=0.2)


def skeg(k):
    """Ventral fin at the stern: a blade, edge down."""
    z0, z1 = -4.52, -2.75
    pts_top = [(z, keel_y(z) + 0.02) for z in (z0, -3.9, -3.3, z1)]
    low = [(z0 + 0.02, -1.78), (-3.95, -1.95), (-3.45, -1.80), (z1, keel_y(z1) - 0.02)]
    th = [0.09, 0.09, 0.08, 0.05]
    for sx in (-1, 1):
        P, UV = [], []
        for (zt, yt), (zl, yl), t in zip(pts_top, low, th):
            ym = yl + (yt - yl) * 0.28
            P += [(sx * t, yt, zt), (sx * t * 0.8, ym, (zt + zl * 2) / 3), (0.0, yl, zl)]
            UV += [(zt * 0.5, yt * 0.5), (zt * 0.5, ym * 0.5), (zl * 0.5, yl * 0.5)]
        n = len(pts_top)
        Fm = [(r * 3, r * 3 + 1, (r + 1) * 3 + 1, (r + 1) * 3) for r in range(n - 1)]
        Fe = [(r * 3 + 1, r * 3 + 2, (r + 1) * 3 + 2, (r + 1) * 3 + 1) for r in range(n - 1)]
        P = np.array(P, np.float64)
        k.emit(P, UV, Fm, "iron", face_to=P.mean(0) + v3(sx * 5, 0, 0))
        va, vb = k.band_v("iron_edge")
        UVe = [(p[2] / k.u_m, va if i % 3 == 1 else vb) for i, p in enumerate(P)]
        k.emit(P, UVe, Fe, "trim", face_to=P.mean(0) + v3(sx * 5, -2, 0))
    # stern post
    k.quad((-th[0], pts_top[0][1], z0), (th[0], pts_top[0][1], z0), (0, low[0][1], z0 + 0.02), (0, low[0][1], z0 + 0.02), "iron_edge", face_to=(0, -1.3, -9))


def cutwater(k):
    """The stem: a forged blade along the chin, from the keel up to the nose tip."""
    zs = [2.35, 2.9, 3.5, 4.0, 4.45, 4.8, 4.86]
    proud = [0.0, 0.10, 0.15, 0.17, 0.17, 0.14, 0.0]
    th = 0.06
    rows = []
    for z, pr in zip(zs, proud):
        zz = min(z, Z1)
        y = keel_y(zz)
        hw = min(th, key(zz)[3] * 0.9)
        if z > Z1:
            rows.append([(-0.01, 1.0, Z1 + 0.02), (0.0, 0.62, z), (0.01, 1.0, Z1 + 0.02)])
        else:
            rows.append([(-hw, y + 0.03, z), (0.0, y - pr, z + (0.05 if pr else 0.0)), (hw, y + 0.03, z)])
    R = np.array(rows)
    va, vb = k.band_v("iron_edge")
    for j, sx in ((0, -1), (1, 1)):
        P = R[:, [j, j + 1]]
        UV = np.stack([np.stack([np.array(zs) / k.u_m, np.full(len(zs), va)], -1), np.stack([np.array(zs) / k.u_m, np.full(len(zs), vb)], -1)], 1)
        F = [(r * 2, r * 2 + 1, r * 2 + 3, r * 2 + 2) for r in range(len(zs) - 1)]
        k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), F, "trim", face_to=v3(sx * 9, -3, 3.5), col=EDGE)


def chine_rails(k):
    """Carrying rails along both chines (the ship is handled like a bier)."""
    for sx in (-1, 1):
        pts = []
        zs = np.linspace(-1.75, 1.75, 6)
        for z in zs:
            w, yb, yt, kb, kt, yl, yh = key(z)
            a, b = v3(kb, yb, z), v3(w, yl, z)
            mid = (a + b) / 2
            nrm = unit(v3(-(b - a)[1], (b - a)[0], 0.0))
            if nrm[1] > 0:
                nrm = -nrm
            p = mid + nrm * 0.15
            pts.append(v3(sx * p[0], p[1], z))
            # stanchion
            foot = mid - nrm * 0.02
            bx = np.stack([v3(0, 0, 1), v3(sx * nrm[0], nrm[1], 0), unit(np.cross(v3(0, 0, 1), v3(sx * nrm[0], nrm[1], 0)))], 1)
            k.box(v3(sx * (foot[0] + nrm[0] * 0.085), foot[1] + nrm[1] * 0.085, z), (0.07, 0.17, 0.05), "iron", basis=bx, bevel=0.008, edge="iron_edge", skip=("-y",))
            k.box(v3(sx * (mid[0] + nrm[0] * 0.012), mid[1] + nrm[1] * 0.012, z), (0.2, 0.024, 0.16), {"*": "iron_edge", "+y": "iron"}, basis=bx, skip=("-y",))
        ext = [pts[0] - v3(0, 0, 0.16)] + pts + [pts[-1] + v3(0, 0, 0.16)]
        r = 0.042
        k.sweep(np.array(ext), Profile.circle(r, 6, {"band": "iron"}), caps="iron_edge", us=k.bands["iron"]["m"] / (2 * math.pi * r), flip=True)


def lug(k, z):
    """Forged lifting eye on the back, on its lifting band (hole axis along x)."""
    y0 = keel_y(z, True) + 0.07
    k.box((0, y0 + 0.07, z), (0.62, 0.16, 0.74), {"*": "iron_plate", "+y": IRON}, bevel=0.03, edge="iron_edge", skip=("-y",))
    ey = y0 + 0.14 + 0.28
    # web under the eye
    for sz in (-1, 1):
        P = [(-0.075, y0 + 0.14, z + sz * 0.33), (0.075, y0 + 0.14, z + sz * 0.33), (0.075, ey, z + sz * 0.22), (-0.075, ey, z + sz * 0.22)]
        k.quad(P[0], P[1], P[2], P[3], "iron", face_to=(0, ey, z + sz * 5))
    for sxx in (-1, 1):
        P = [(sxx * 0.075, y0 + 0.14, z - 0.33), (sxx * 0.075, y0 + 0.14, z + 0.33), (sxx * 0.075, ey, z + 0.22), (sxx * 0.075, ey, z - 0.22)]
        k.quad(P[0], P[1], P[2], P[3], {"band": "iron_plate", "v": (0.15, 0.85)}, face_to=(sxx * 5, ey, z))
    # the eye: a ring (rectangular section) about the x axis
    nodes = [(0.11, -0.075), (0.27, -0.075), (0.27, 0.075), (0.11, 0.075), (0.11, -0.075)]
    k.lathe((0, ey, z), nodes, [{"band": "iron"}, {"band": "iron_plate", "v": (0.1, 0.9)}, {"band": "iron"}, {"band": "iron_dark"}],
            smooth=False, n=10, axis=(1, 0, 0), ref=(0, 1, 0))
    return ey


def hanger(k, z, ey):
    """Drop link from the eye up to the cradle (y = 3.8): two forged link plates
    pinned through the eye, a spreader between them, a pin head at the top."""
    top = 3.8
    for sxx in (-1, 1):
        x = sxx * 0.135
        P = [(-0.17, ey - 0.26), (0.17, ey - 0.26), (0.17, ey + 0.22), (0.11, ey + 0.5), (0.11, top - 0.42), (0.17, top - 0.2), (0.17, top),
             (-0.17, top), (-0.17, top - 0.2), (-0.11, top - 0.42), (-0.11, ey + 0.5), (-0.17, ey + 0.22)]
        P3 = np.array([(x + sxx * 0.03, y, z + zz) for zz, y in P])
        cen = np.array([x + sxx * 0.03, (ey + top) / 2, z])
        k.emit(np.vstack([P3, cen]), [(p[2] * 0.5, -p[1] * 0.5) for p in np.vstack([P3, cen])], [(i, (i + 1) % 12, 12) for i in range(12)], "iron", face_to=cen + v3(sxx * 5, 0, 0))
        P3b = P3 - v3(sxx * 0.06, 0, 0)
        k.emit(np.vstack([P3b, cen - v3(sxx * 0.06, 0, 0)]), [(p[2] * 0.5, -p[1] * 0.5) for p in np.vstack([P3b, cen])], [(i, (i + 1) % 12, 12) for i in range(12)], "iron", face_to=cen - v3(sxx * 5, 0, 0))
        for i in range(12):                                   # the plate's edge
            j = (i + 1) % 12
            mid = (P3[i] + P3[j]) / 2
            k.quad(P3b[i], P3b[j], P3[j], P3[i], {"band": "iron_edge", "col": EDGE}, face_to=mid + (mid - cen) * v3(0, 1, 1) * 5)
        sq_bolt(k, (x + sxx * 0.03, ey, z), (sxx, 0, 0), 0.15, 0.05, up=(0, 1, 0), ang=0.3)
        sq_bolt(k, (x + sxx * 0.03, top - 0.2, z), (sxx, 0, 0), 0.15, 0.05, up=(0, 1, 0), ang=-0.2)
    k.box((0, (ey + top) / 2 + 0.1, z), (0.21, 0.22, 0.16), "iron", bevel=0.0)        # spreader
    k.box((0, top - 0.2, z), (0.21, 0.2, 0.2), "iron_dark")                           # the cradle's own pin block sits here


# ------------------------------------------------------------------ the bell
BELL_AT = (0.0, -1.43, 1.15)        # hang point (node pivot)


def bell(k):
    c = v3(BELL_AT)
    inside = (0.42, 0.36, 0.30, 1.0)
    S = 1.1
    nodes = [(0.0, -0.20), (0.44, -0.24), (0.60, -0.56), (0.80, -0.78), (0.87, -0.885), (0.955, -0.90),
             (0.955, -0.855), (0.82, -0.75), (0.64, -0.57), (0.555, -0.37), (0.53, -0.20), (0.45, -0.10), (0.25, -0.05), (0.13, -0.05)]
    nodes = [(r * S, y * S) for r, y in nodes]
    segs = [{"band": "brass", "col": inside}] * 4 + [{"band": "brass"}] * 9
    sm = [True, True, True, False, False, False, True, True, True, True, True, False]
    k.lathe(c, nodes, segs, smooth=sm, n=20, u_span=1.0)
    # crown: an iron staple block the bell is bolted to
    k.lathe(c, [(0.14, -0.07), (0.18, -0.055), (0.18, 0.0)], [{"band": "iron_edge", "col": EDGE}, {"band": "iron"}], smooth=False, n=8)
    # tongue: iron rod and ball
    k.lathe(c, [(0.0, -0.955), (0.10, -0.925), (0.15, -0.82), (0.10, -0.72), (0.04, -0.66), (0.04, -0.2)],
            [{"band": "iron_edge", "col": EDGE}, {"band": "iron"}, {"band": "iron"}, {"band": "iron"}, {"band": "iron_dark"}], smooth=[True, True, True, False], n=8)


def bell_seat(k):
    """Headstock on the keel: the block the bell hangs from."""
    c = v3(BELL_AT)
    y = keel_y(c[2])
    k.box((0, y - 0.045, c[2]), (0.62, 0.11, 0.62), {"*": "iron_plate", "-y": IRON}, bevel=0.025, edge="iron_edge", skip=("+y",))
    for sx in (-1, 1):
        for sz in (-1, 1):
            sq_bolt(k, (sx * 0.22, y - 0.10, c[2] + sz * 0.22), (0, -1, 0), 0.09, 0.04, up=(0, 0, 1), ang=0.15 * sx * sz)


# ------------------------------------------------------------------ assemble
STRAPS = [(-4.47, 0.08, 0.04), (-3.5, 0.10, 0.045), (-2.0, 0.17, 0.07), (2.0, 0.17, 0.07), (3.5, 0.10, 0.045), (4.38, 0.07, 0.035)]


def build():
    hull = od_kit()
    build_hull(hull, STRAPS)
    for z, hw, t in STRAPS:
        strap(hull, z, hw, t, band="iron_strap" if hw < 0.15 else "iron_plate")
    rail_bar(hull, 0.30, 2.5)                       # keel bar, hatch to where the stem blade begins
    rail_bar(hull, -4.45, -1.85)                    # and hatch to stern (the skeg grows out of it)
    rail_bar(hull, -4.45, 3.42, top=True)           # spine bar on the back
    for sx in (-1, 1):
        wing(hull, sx)
        drum(hull, sx)
    hatch(hull)
    cutwater(hull)
    skeg(hull)
    chine_rails(hull)
    bell_seat(hull)
    eyes = [lug(hull, z) for z in (-2.0, 2.0)]
    b = od_kit()
    bell(b)
    e = od_kit()
    embers(e)
    h = od_kit()
    for z, ey in zip((-2.0, 2.0), eyes):
        hanger(h, z, ey)
    return hull, b, e, h, eyes


if __name__ == "__main__":
    hull, b, e, h, eyes = build()
    tris = {n: kk.main.tri_count() for n, kk in (("Hull", hull), ("Bell", b), ("Embers", e), ("Hangers", h))}
    print(tris, "total", sum(tris.values()), "lug eye y", eyes)
    print(hull.stats())
    if "--nobake" not in sys.argv:
        from prop import export_prop
        export_prop("order_courier", [
            {"name": "Hull", "kit": hull},
            {"name": "Bell", "kit": b, "pivot": BELL_AT},
            {"name": "Embers", "kit": e},
            {"name": "Hangers", "kit": h},
        ], ao="--noao" not in sys.argv, ground=False, ao_distance=1.6,
            extra={"proposal": "Claude proposal", "length_m": 10.2, "bell_at": list(BELL_AT), "lug_eyes": [[0.0, eyes[0], -2.0], [0.0, eyes[1], 2.0]],
                   "hang_top_y": 3.8, "ember_at": [[-DRUM_C[0], DRUM_C[1], DRUM_C[2] - 0.95], [DRUM_C[0], DRUM_C[1], DRUM_C[2] - 0.95]]})
