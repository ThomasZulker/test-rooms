"""RELIQUARY HOLD (lv_hold), v2 art. CLAUDE PROPOSAL: a counting house in the crypt of a steel cathedral.

    python3 tools/art2/rooms/lv_hold.py [--alarm] [--samples 96] [--size 2048] [--nobake]

Layout truth: scripts/prologue/rooms/lv_hold.gd (collision is the greybox's).
Everything here is built in the ship's LOCAL frame (+x starboard, -z forward, the
pit floor at y -6, the gantry at y 0) and shifted to the world (SHIP = -400, 0, 0)
just before the bake. Own textures: tools/art2/tex_hold.py (sheet "hold", atlas "hold").

Big read from the hatch (DL2, high on the starboard gantry): five pointed barrel
vaults on plate girders, washed cold from lamp strips on the girders. Below, canyons
of stores: the Crusaders' grey and navy containers (frames, castings, door bars,
numbers, rust) and, taking the hold over, the Order's crates: every one the same
limewashed slab, WEIGHT LOGGED stencilled dead level on each side, nothing else,
squared up to the millimetre. Dead ahead the crane still holds one of them over the
one crate that was opened by hand, and one hard white work lamp hangs in front of
that crate: the only hard light in the room, with dust in its cone. Across the pit,
two storeys tall on the port wall, the Lit Door in relief, rolled over in white, its
two floods still dutifully lit.
Warm against cold: amber bulkhead lamps under the gantry (seen through the arcade),
warm floods on the white wall, amber rings on the sentry plinths; cold above.
--alarm builds the escape state (flag lv_escape) as its own model: the load has come
down across the arena, red lamps, three fires, smoke under the vaults.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit, arch_pts

args = sys.argv[1:]
ALARM = "--alarm" in args
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 96
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 2048
NAME = "lv_hold_alarm" if ALARM else "lv_hold"
ORIGIN = np.array([-400.0, 0.0, 0.0])

k = Kit()
k.sheet("hold")                                # the room's own sheet: "hold:crate", "hold:bale_side"...
k.sheet("trim", prefix="od", alias="od")       # the Order's bands: "od:iron_plate", "od:discs"...
rng = np.random.default_rng(11)

PIT, SPRING = -6.0, 4.5
X0, X1, Z0, Z1 = -32.0, -10.0, -47.0, -15.0    # inner faces of the port / starboard / forward / aft walls
GX = -14.0                                     # pit edge of the gantry
BAYS = [(-47.0, -41.0, 3.8), (-41.0, -35.0, 3.8), (-35.0, -25.0, 5.2), (-25.0, -20.0, 3.4), (-20.0, -15.0, 3.4)]
FRAMES = [-41.0, -35.0, -25.0, -20.0]
RIBX = [-26.5, -21.0, -15.5]
PIERS = [-40.0, -36.0, -32.0, -28.0, -24.0, -18.2]
CRATE = v3(-23.3, PIT, -30.0)                  # the opened crate (floor centre)
C_ROOM = v3(-21.0, -1.0, -30.0)

# One glow material; the lamp colour is the vertex colour (the glow shader multiplies by COLOR).
GLOW = "glow_ffffff_2.4"
WARM = (1.0, 0.58, 0.26)
AMBER = (1.0, 0.42, 0.10)
COLD = (0.50, 0.74, 1.0)
PALE = (1.0, 0.90, 0.76)
WHITE = (1.0, 0.95, 0.84)
RED = (1.0, 0.10, 0.05)
SHIP_COLD = RED if ALARM else COLD             # the ship's own lamps turn red under the alarm
SHIP_WARM = RED if ALARM else WARM
SHIP_AMBER = RED if ALARM else AMBER
SHIP_PALE = RED if ALARM else PALE


def lc(color):
    """Bake colour of a lamp: the alarm red is baked a little warmer so it does not go black on blue steel."""
    return (1.0, 0.16, 0.08) if tuple(color) == RED else tuple(color)


# ============================================================================ helpers
class Fr:
    """A wall frame: P(a, y, d) = point at coordinate a along the wall, height y, d into the room.
    `a` is the world coordinate that runs along the wall (z for the port / starboard walls, x for
    the forward / aft walls), so layout numbers can be used as they are."""
    def __init__(self, o, u, n):
        self.o, self.u, self.n = v3(o), unit(v3(u)), unit(v3(n))
        self.right = float(np.dot(self.u, np.cross(UP, self.n))) > 0     # does +a run to the viewer's right?

    def P(self, a, y, d=0.0):
        return self.o + self.u * a + UP * y + self.n * d


PORT = Fr((X0, 0, 0), (0, 0, 1), (1, 0, 0))       # a = z
STAR = Fr((X1, 0, 0), (0, 0, 1), (-1, 0, 0))      # a = z
FWD = Fr((0, 0, Z0), (1, 0, 0), (0, 0, 1))        # a = x
AFT = Fr((0, 0, Z1), (1, 0, 0), (0, 0, -1))       # a = x


def bmat(band):
    return k._band_mat(band)


def ribbon(A, B, spec, face_to=None, face_away=None, u0=0.0, col=None, N=None, target=None):
    """Strip between two polylines A and B. spec: band name / {"band":..} / {"mat":.., "vs":..}."""
    spec = {"band": spec} if isinstance(spec, str) else spec
    A, B = np.asarray(A, np.float64), np.asarray(B, np.float64)
    n = len(A)
    cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(A[1:] - A[:-1], axis=1))])
    if "band" in spec:
        va, vb = k.band_v(spec["band"], *spec.get("v", (0.0, 1.0)))
        u = u0 + cum * spec.get("us", 1.0) / k.u_m
        mat = bmat(spec["band"])
    else:
        s = spec.get("vs", 0.5)
        wid = float(np.mean(np.linalg.norm(B - A, axis=1)))
        va, vb = 0.0, wid * s
        u = u0 + cum * s
        mat = spec["mat"]
    UV = np.concatenate([np.stack([u, np.full(n, va)], -1), np.stack([u, np.full(n, vb)], -1)])
    faces = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
    k.emit(np.concatenate([A, B]), UV, faces, mat, N=N, face_to=face_to, face_away=face_away,
           col=col if col is not None else spec.get("col"), target=target)


def sweep_on(path, nodes, segs, out, side, closed=False, smooth=False, u0=0.0, col=None):
    """Sweep a moulding that lies on a surface. nodes = (h, w): h = height off the
    surface along `out`, w = offset across the path toward the point `side`."""
    path = np.asarray(path, np.float64)
    out = unit(v3(out))
    m = min(len(path) // 2, len(path) - 2)
    T = unit(path[m + 1] - path[m])
    Nn = np.cross(out, T)
    if np.dot(Nn, v3(side) - (path[m] + path[m + 1]) / 2.0) < 0:
        path = path[::-1]
    nodes = [tuple(map(float, q)) for q in nodes]
    area = 0.0
    poly = nodes + [nodes[0]]
    for (xa, ya), (xb, yb) in zip(poly[:-1], poly[1:]):
        area += xa * yb - xb * ya
    prof = Profile(nodes, segs, smooth=smooth)
    return k.sweep(path, prof, B=out, closed=closed, flip=area > 0, u0=u0, col=col)


def lathe(c, nodes, segs, **kw):
    """k.lathe with the profile forced counter-clockwise in (r, h): normals point out."""
    nodes = [tuple(map(float, q)) for q in nodes]
    segs = [segs] * (len(nodes) - 1) if isinstance(segs, dict) else list(segs)
    area = 0.0
    poly = [(0.0, nodes[0][1])] + nodes + [(0.0, nodes[-1][1])]
    poly = poly + [poly[0]]
    for (xa, ya), (xb, yb) in zip(poly[:-1], poly[1:]):
        area += xa * yb - xb * ya
    if area < 0:
        nodes, segs = nodes[::-1], segs[::-1]
    if "smooth" not in kw:
        kw["smooth"] = False
    k.lathe(c, nodes, segs, **kw)


def rect(fr, a0, a1, y0, y1, mat, d=0.0, scale=0.5, col=None, uv=None):
    """Flat rectangle on a wall frame, tiling material (world-projected UVs) or explicit uv
    (given for the corners bottom-left, bottom-right, top-right, top-left as the viewer sees them)."""
    if a1 - a0 < 1e-4 or y1 - y0 < 1e-4:
        return
    if not fr.right:
        a0, a1 = a1, a0
    P = [fr.P(a0, y0, d), fr.P(a1, y0, d), fr.P(a1, y1, d), fr.P(a0, y1, d)]
    cen = fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0)
    if uv is not None:
        k.emit(P, uv, [(0, 1, 2, 3)], mat, face_to=cen, col=col)
    else:
        k.plane(P, mat, scale, col=col, face_to=cen)


def band_rect(fr, a0, a1, y0, y1, band, d=0.0, u0=0.0, col=None, v=(0.0, 1.0), us=1.0, vertical=False):
    """Trim band on a wall frame, never mirrored: U runs to the viewer's right (or up the wall
    with vertical=True, the band's top edge to the left)."""
    spec = {"band": band, "v": v, "us": us}
    lo, hi = (a0, a1) if fr.right else (a1, a0)          # lo = the viewer's left
    if vertical:
        p0, p1, p2, p3 = fr.P(hi, y0, d), fr.P(hi, y1, d), fr.P(lo, y1, d), fr.P(lo, y0, d)
    else:
        p0, p1, p2, p3 = fr.P(lo, y0, d), fr.P(hi, y0, d), fr.P(hi, y1, d), fr.P(lo, y1, d)
    k.quad(p0, p1, p2, p3, spec, u0=u0, col=col, face_to=fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0))


def lip(fr, a0, a1, y, d0, d1, band="steel_dark", up=True, col=None):
    """Horizontal ledge on a wall between depths d0 and d1 at height y, facing up or down."""
    k.quad(fr.P(a0, y, d0), fr.P(a1, y, d0), fr.P(a1, y, d1), fr.P(a0, y, d1), band, col=col,
           face_to=fr.P((a0 + a1) / 2, y + (1.0 if up else -1.0), (d0 + d1) / 2))


def cheek(fr, a, y0, y1, d0, d1, toward, band="steel_dark", col=None):
    """Vertical return on a wall at coordinate a between depths d0 and d1, facing toward +a (1) or -a (-1)."""
    k.quad(fr.P(a, y0, d0), fr.P(a, y1, d0), fr.P(a, y1, d1), fr.P(a, y0, d1), band, col=col,
           face_to=fr.P(a + toward, (y0 + y1) / 2, (d0 + d1) / 2))


def poly_on(fr, pts, mat, d=0.0, scale=0.5, col=None):
    """Convex polygon (a, y) on a wall frame."""
    P = [fr.P(a, y, d) for a, y in pts]
    k.plane(P, mat, scale, col=col, face_to=np.mean(P, 0) + fr.n)


def fan_on(fr, pts, centre, mat, d=0.0, scale=0.5, col=None):
    """Star-shaped polygon (a, y) on a wall frame, fanned from `centre`."""
    P = np.array([fr.P(a, y, d) for a, y in pts] + [fr.P(centre[0], centre[1], d)])
    UV = k.tile_uv(P, fr.n, scale)
    k.emit(P, UV, [(i, i + 1, len(pts)) for i in range(len(pts) - 1)], mat, face_to=P[-1] + fr.n, col=col)


def wall_on(fr, a0, a1, y0, stack, u0=0.0, lipband="steel_dark", cap=True):
    """k.wall on a frame: courses (spec, height, depth) from y0 up, U running to the viewer's right."""
    lo, hi = (a0, a1) if fr.right else (a1, a0)
    pa, pb = fr.P(lo, 0, 0), fr.P(hi, 0, 0)
    inward = fr.P((a0 + a1) / 2, 0, 5.0)
    top = k.wall((pa[0], pa[2]), (pb[0], pb[2]), y0, stack, inward=(inward[0], inward[2]), u0=u0, lip=lipband, cap=cap)
    # kit.wall turns the lips between courses the wrong way round (a ledge top faces down, the underside of an
    # overhang faces up, so both are culled from where they are seen): add them again facing the right way
    y, prev = y0, None
    for spec, h, depth in stack:
        if prev is not None and abs(prev - depth) > 1e-4:
            lip(fr, a0, a1, y, min(prev, depth), max(prev, depth), lipband, up=depth < prev)
        prev = depth
        y += h
    return top


def courses(table, y_from, y_to=99.0):
    """Clip a course table [(y0, y1, spec, depth)] to y_from..y_to -> (start height, stack for k.wall)."""
    out, start = [], None
    for y0, y1, spec, depth in table:
        a, b = max(y0, y_from), min(y1, y_to)
        if b - a < 1e-4:
            continue
        if start is None:
            start = a
        sp = {"band": spec} if isinstance(spec, str) else dict(spec)
        if "band" in sp and (a > y0 + 1e-6 or b < y1 - 1e-6):
            sp["v"] = ((y1 - b) / (y1 - y0), (y1 - a) / (y1 - y0))
        out.append((sp, b - a, depth))
    return start, out


def box(c, s, spec="steel", **kw):
    k.box(c, s, spec, **kw)


def yaw_basis(yaw):
    """Rotation about +Y by yaw (Godot convention): columns are the rotated x, y, z axes."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], np.float64)


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], np.float64)


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], np.float64)


def glow_quad(p0, p1, p2, p3, color, face_to, gain=1.0):
    k.emit([p0, p1, p2, p3], np.zeros((4, 2)), [(0, 1, 2, 3)], GLOW, face_to=face_to, col=tuple(c * gain for c in color) + (1.0,))


def glow_box(c, s, color, gain=1.0, skip=(), basis=None):
    c = v3(c)
    Bm = np.eye(3) if basis is None else basis
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    F = {"+x": [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)], "-x": [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)],
         "+z": [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)], "-z": [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)],
         "+y": [(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)], "-y": [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]}
    for name, q in F.items():
        if name in skip:
            continue
        P = [c + Bm @ v3(p) for p in q]
        glow_quad(P[0], P[1], P[2], P[3], color, np.mean(P, 0) + (np.mean(P, 0) - c) * 10.0, gain)


def glow_lathe(c, nodes, color, gain=1.0, n=8, axis=UP):
    lathe(c, nodes, {"mat": GLOW, "vs": 1.0}, n=n, axis=axis, smooth=True, col=tuple(x * gain for x in color) + (1.0,))


def strip_up(x0, x1, z0, z1, y, color, gain=1.0, band="lampstrip", u0=0.0):
    """A lamp strip let into a floor (facing up); U runs along the longer side."""
    if abs(x1 - x0) >= abs(z1 - z0):
        p = [(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)]
    else:
        p = [(x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0)]
    k.quad(p[0], p[1], p[2], p[3], band, col=tuple(color) + (gain,), face_to=((x0 + x1) / 2, y + 5, (z0 + z1) / 2), u0=u0)


# ---------------------------------------------------------------------------- vault geometry
def bay_of(z):
    for b in BAYS:
        if b[0] - 1e-6 <= z <= b[1] + 1e-6:
            return b
    return BAYS[0]


def vault_y(z, bay=None):
    """Height of the vault surface at z (within its bay)."""
    z0, z1, rise = bay or bay_of(z)
    hw, zc = (z1 - z0) / 2.0, (z0 + z1) / 2.0
    c = (rise * rise - hw * hw) / (2 * hw)
    R = hw + c
    d = min(abs(z - zc), hw) + c
    return SPRING + math.sqrt(max(R * R - d * d, 0.0))


def bay_arch(bay, n):
    """Arch points (z, y) of a bay from its forward springing over the apex to its aft springing."""
    z0, z1, rise = bay
    return [((z0 + z1) / 2.0 + x, SPRING + y) for x, y in arch_pts(z1 - z0, rise, n)]


RIBP = Profile([(-0.2, 0.0), (-0.2, 0.12), (-0.085, 0.34), (0.085, 0.34), (0.2, 0.12), (0.2, 0.0)],
               [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}], smooth=False)
WALLRIB = Profile([(0.0, 0.3), (0.12, 0.3), (0.24, 0.1), (0.24, 0.0)],
                  [{"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}], smooth=False)


def surf_rib(path, normals, w, d, side_band="rib_steel", bot_band="rib_brass", u0=0.0):
    """A rib hugging a surface: path on the surface, normals into the room."""
    path, normals = np.asarray(path, np.float64), unit(np.asarray(normals, np.float64))
    T = unit(np.gradient(path, axis=0))
    S = unit(np.cross(normals, T))
    a, b = path - S * w / 2, path - S * w * 0.28 + normals * d
    c, e = path + S * w * 0.28 + normals * d, path + S * w / 2
    ribbon(a, b, side_band, N=np.concatenate([-S + normals * 0.3] * 2), u0=u0)
    ribbon(b, c, bot_band, N=np.concatenate([normals] * 2), u0=u0)
    ribbon(c, e, side_band, N=np.concatenate([S + normals * 0.3] * 2), u0=u0)


def build_vaults():
    for bi, bay in enumerate(BAYS):
        z0, z1, rise = bay
        n = 9 if z1 - z0 > 8 else (7 if z1 - z0 > 5.5 else 6)
        pts = bay_arch(bay, n)
        zc = (z0 + z1) / 2.0
        s = np.concatenate([[0.0], np.cumsum([math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts[:-1], pts[1:])])])
        xs = [X0] + RIBX + [X1]
        for half in (0, 1):                                  # two sheets, so the ridge stays a crease
            sl = slice(0, n + 1) if half == 0 else slice(n, 2 * n + 1)
            G = np.array([[(x, y, z) for (z, y) in pts[sl]] for x in xs])
            uv = np.array([[((x - X0) * 6.0 / 11.0, sv * 0.5) for sv in s[sl]] for x in xs])
            k.grid(G, "vault", uv=uv, face_to=(-21.0, SPRING - 2.0, zc))
        path = np.array([(0.0, y, z) for (z, y) in pts])
        for x in RIBX:                                       # transverse ribs every 5.5 m
            k.sweep(path + v3(x, 0, 0), RIBP, B=(1, 0, 0), toward=(x, SPRING, zc))
        k.sweep(path + v3(X0, 0, 0), WALLRIB, B=(1, 0, 0), toward=(X0, SPRING, zc))            # wall ribs frame the lunettes
        k.sweep((path + v3(X1, 0, 0))[::-1], WALLRIB, B=(-1, 0, 0), toward=(X1, SPRING, zc))
        # ridge rib, and a boss where each transverse rib crosses it
        yr = SPRING + rise - 0.015
        rp = [(x, yr, zc) for x in np.linspace(X0 + 0.2, X1 - 0.2, 5)]
        surf_rib(rp, [(0, -1, 0)] * len(rp), 0.2, 0.12, "steel", "rib_brass")
        for x in RIBX:
            lathe((x, yr - 0.5, zc), [(0.0, 0.0), (0.12, 0.05), (0.24, 0.18), (0.27, 0.32), (0.27, 0.42)],
                  [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}, {"band": "steel_dark"}], n=8)


# ============================================================================ floor
# Footprints (x0, x1, z0, z1) of everything that stands on the pit floor and hides it.
FOOT = [(-20, -14, -38.2, -35.6), (-25, -20, -38.2, -35.6), (-20, -14, -40.8, -38.2), (-26, -20, -40.8, -38.2),
        (-32, -29.4, -43.8, -37.8), (-32, -29.4, -37.8, -33.0), (-12.6, -10, -46.6, -42.6),
        (-32, -29.4, -27, -21), (-32, -29.4, -21, -15), (-20, -14, -24.4, -21.8), (-26, -20, -24.4, -21.8),
        (-29.4, -26, -24.4, -21.8), (-12.6, -10, -19.4, -15.4), (-24.6, -22, -33, -27), (-25, -14, -17.8, -15)]


def build_floor():
    e = 0.09                                                  # the deck runs on 9 cm under the stacks (their faces stand 4 cm inside the footprint)
    FT = [(max(f[0] + e, X0), min(f[1] - e, X1), max(f[2] + e, Z0), min(f[3] - e, Z1)) for f in FOOT]
    xs = sorted(set([X0, X1, -13.2, GX, -22.0, -24.6] + [f[0] for f in FT] + [f[1] for f in FT]))
    zs = sorted(set([Z0, Z1, -43.0, -42.0, -34.0, -26.0] + [f[2] for f in FT] + [f[3] for f in FT]))
    up = v3(-21, 50, -30)
    for xa, xb in zip(xs[:-1], xs[1:]):
        for za, zb in zip(zs[:-1], zs[1:]):
            xm, zm = (xa + xb) / 2, (za + zb) / 2
            if any(f[0] < xm < f[1] and f[2] < zm < f[3] for f in FT):
                continue
            under = xm > GX                                   # under the gantry: older, darker plates
            arena = -29.4 < xm < GX and -35.6 < zm < -24.4
            col = (0.80, 0.82, 0.86) if under else ((1.0, 1.0, 1.0) if arena else (0.90, 0.92, 0.95))
            k.plane([(xa, PIT, zb), (xb, PIT, zb), (xb, PIT, za), (xa, PIT, za)], "deck", 0.5, col=col, face_to=up)


# ============================================================================ walls
PIT_COURSES = [(-6.0, -5.5, "strake", 0.08), (-5.5, -0.5, {"mat": "hull", "vs": 0.5}, 0.03), (-0.5, 0.0, "girder", 0.12)]
UP_COURSES = [(0.0, 3.5, {"mat": "steel", "vs": 0.5}, 0.0), (3.5, 4.0, "lancets", 0.05), (4.0, 4.5, "cornice", 0.15)]
ALL_COURSES = PIT_COURSES + UP_COURSES


def wall_piece(fr, a0, a1, y_from, table=ALL_COURSES, u0=0.0, y_to=99.0):
    y, st = courses(table, y_from, y_to)
    if st:
        wall_on(fr, a0, a1, y, st, u0=u0)


def strip_pilaster(fr, a, y0, y1, w=0.3, d=0.1, band="rivet_strip"):
    """A flat pilaster strip standing d off a wall: breaks a long wall into bays."""
    band_rect(fr, a - w / 2, a + w / 2, y0, y1, band, d=d, vertical=True)
    for sd in (-1, 1):
        cheek(fr, a + sd * w / 2, y0, y1, 0.0, d, sd)


def build_walls():
    # ---- port wall: only what shows above the stacks, in the sentry alcove and in the forecourt corner
    # (each lower piece runs 10 cm on behind the taller stack next to it: no slit at the corner of a stack and the wall)
    for a0, a1, yb in ((-47.0, -43.7, PIT), (-43.7, -37.9, 1.8), (-37.9, -33.1, -0.8), (-33.1, -26.9, PIT), (-26.9, -21.1, 1.8), (-21.1, -15.0, -0.8)):
        segs = [a0] + [z + sd * 0.45 for z in FRAMES for sd in (-1, 1) if a0 < z + sd * 0.45 < a1] + [a1]
        for sa, sb in zip(segs[:-1], segs[1:]):
            if any(abs((sa + sb) / 2 - z) < 0.45 for z in FRAMES):
                continue                                     # behind a pilaster
            wall_piece(PORT, sa, sb, yb - 0.2 if yb > PIT else yb, u0=sa * 0.13)      # (20 cm down behind the stack top: no slit along the wall)
    # ---- starboard wall: below the gantry (and the forecourt corner), then the gantry storey between the pilasters
    y, st = courses([(-6.0, -5.5, "strake", 0.08), (-5.5, -5.0, {"mat": "hull", "vs": 0.5}, 0.03), (-5.0, -4.0, "greeble", 0.1),
                     (-4.0, -1.5, {"mat": "hull", "vs": 0.5}, 0.03), (-1.5, -1.25, "conduit", 0.09), (-1.25, -0.9, {"mat": "hull", "vs": 0.5}, 0.03),
                     (-0.9, -0.4, "girder", 0.12)], PIT)
    wall_on(STAR, -42.0, -19.3, y, st, cap=False)
    wall_piece(STAR, -47.0, -46.6, PIT, y_to=0.0)            # sliver between the forward wall and the corner stack
    wall_piece(STAR, -46.6, -42.7, -3.6, y_to=0.0)           # over the forecourt corner stack (the gantry storey above is star_bay's)
    wall_piece(STAR, -42.7, -42.0, PIT, y_to=0.0)
    wall_piece(STAR, -19.3, -15.4, -3.6, y_to=-0.4, table=PIT_COURSES[:2] + [(-0.5, -0.4, "steel_dark", 0.03)])
    wall_piece(STAR, -15.4, -15.0, PIT, y_to=-0.4, table=PIT_COURSES[:2] + [(-0.5, -0.4, "steel_dark", 0.03)])
    # ---- forward wall (DL3 hole x -24..-18, y -6..0)
    wall_piece(FWD, X0, -24.0, PIT, u0=0.3)
    wall_piece(FWD, -18.0, -12.6, PIT, u0=0.1)
    wall_piece(FWD, -12.6, X1, PIT)                          # (full height: it shows in the slot behind the corner stack)
    wall_piece(FWD, -24.0, -18.0, 0.0, table=UP_COURSES)
    for x in (-26.5, -15.5):
        strip_pilaster(FWD, x, 0.0, 4.0)
    # ---- aft wall: above the stairs, the corner stacks and the gantry
    wall_piece(AFT, -29.5, -25.0, PIT, u0=0.2)
    wall_piece(AFT, X0, -29.5, -1.0)
    wall_piece(AFT, -25.0, GX, 0.0, table=UP_COURSES)
    poly_on(AFT, [(-25.0, PIT), (-25.0 + 5.5 * 11.0 / 6.0, -0.5), (-25.0, -0.5)], "hull")      # beside the stairs, up to the gantry-level string
    poly_on(AFT, [(-25.0, PIT), (GX, 0.0), (GX, -0.4), (-25.0 + 0.4 * 11.0 / 6.0, PIT)], "hull")   # ...and 40 cm down behind the saw-tooth of the treads
    band_rect(AFT, -25.0, GX, -0.5, 0.0, "girder", d=0.12)
    lip(AFT, -25.0, GX, 0.0, 0.0, 0.12, "steel_dark")
    lip(AFT, -25.0, GX, -0.5, 0.0, 0.12, "steel_dark", up=False)
    wall_piece(AFT, GX, X1, 0.0, table=UP_COURSES)
    wall_piece(AFT, -12.6, X1, PIT, y_to=-0.4, table=PIT_COURSES[:2] + [(-0.5, -0.4, "steel_dark", 0.03)])
    wall_piece(AFT, GX, -12.6, PIT, y_to=-0.4, table=PIT_COURSES[:2] + [(-0.5, -0.4, "steel_dark", 0.03)])     # the pocket between the stairs and the corner stack
    for x in (-26.5, -21.0, -15.5):
        strip_pilaster(AFT, x, 0.0 if x > -25.5 else -0.0, 4.0)


def build_lunettes():
    """End walls of the vaults above the springing line (port and starboard)."""
    for bi, bay in enumerate(BAYS):
        z0, z1, rise = bay
        zc = (z0 + z1) / 2.0
        pts = bay_arch(bay, 6)
        for fr in (PORT, STAR):
            if fr is STAR and bi == 2:
                continue                                     # the hatch bay: built with the door
            fan_on(fr, pts, (zc, SPRING), "steel", col=(0.74, 0.78, 0.86))


# ============================================================================ girders, pilasters, knee braces
def build_frames():
    for z in FRAMES:
        xa, xb = X0, X1                                       # (into the walls: the pilasters stop under them)
        for sz in (-1, 1):
            zz = z + sz * 0.4
            fr = Fr((0, 0, zz), (1, 0, 0), (0, 0, sz))
            band_rect(fr, xa, xb, 3.8, 4.3, "girder", u0=0.17 * sz)
            band_rect(fr, xa, xb, 4.3, 4.425, "lampstrip", col=SHIP_COLD + (1.0 if not ALARM else 0.7,))
            band_rect(fr, xa, xb, 4.425, 4.6, "rivet_strip", v=(0.0, 0.7))
            # bottom flange, standing 15 cm proud of the web
            lip(fr, xa, xb, 3.8, 0.0, 0.15, "steel_bare", up=True)
            band_rect(fr, xa, xb, 3.73, 3.8, "steel_bare", d=0.15)
            k.quad((xa, 4.6, zz), (xb, 4.6, zz), (xb, 4.6, z), (xa, 4.6, z), "steel_dark", face_to=(-21, 9, zz))
        for za, zb, band in ((z - 0.55, z - 0.3, "rivet_strip"), (z - 0.3, z + 0.3, "steel_dark"), (z + 0.3, z + 0.55, "rivet_strip")):
            k.quad((xa, 3.73, za), (xb, 3.73, za), (xb, 3.73, zb), (xa, 3.73, zb), band, face_to=(-21, -9, z))
        # ---- port pilaster (x -32 .. -31.3, pit floor to the girder; the stacks hide its foot)
        yb = {-41.0: 1.8, -35.0: -0.8, -25.0: 1.8, -20.0: -0.8}[z]
        pilaster(PORT, z, yb, 0.7, 0.45)
        pilaster(STAR, z, 0.0, 0.6, 0.4, base=True)
        knee(z, X0 + 0.7, 1.8, 2.4, 2.0, 1)
        knee(z, X1 - 0.6, 2.4, 1.6, 1.4, -1)


def pilaster(fr, a, y0, depth, hw, base=False):
    """Wall pier under a girder: three vertical strips on the face, plain cheeks, a flared capital."""
    yt = 3.3
    e = hw - 0.14
    band_rect(fr, a - hw, a - e, y0, yt, "rivet_strip", d=depth, vertical=True)
    band_rect(fr, a - e, a + e, y0, yt, "steel", d=depth - 0.03, vertical=True, us=0.5)
    band_rect(fr, a + e, a + hw, y0, yt, "rivet_strip", d=depth, vertical=True)
    lip(fr, a - e, a + e, yt, depth - 0.03, depth, "steel_dark", up=False)      # close the sunk panel under the capital and at its foot
    lip(fr, a - e, a + e, y0, depth - 0.03, depth, "steel_dark", up=True)
    for sd in (-1, 1):
        cheek(fr, a + sd * e, y0, yt, depth - 0.03, depth, -sd)
        P = [fr.P(a + sd * hw, y0, 0.0), fr.P(a + sd * hw, y0, depth), fr.P(a + sd * hw, yt, depth), fr.P(a + sd * hw, yt, 0.0)]
        k.plane(P, "steel", 0.5, face_to=fr.P(a + sd * 3, (y0 + yt) / 2, depth / 2), col=(0.8, 0.84, 0.9))
    # capital: a corbel course flaring out to carry the girder
    c0, c1 = depth + 0.02, depth + 0.1
    for (ya, yb_, da, db, band) in ((yt, yt + 0.12, depth, c0, "brass"), (yt + 0.12, yt + 0.37, c0, c1, "rib_steel"), (yt + 0.37, 3.8, c1, c1, "rivet_strip")):
        hwa, hwb = hw + (da - depth), hw + (db - depth)
        A = [fr.P(a - hwa, ya, 0.0), fr.P(a - hwa, ya, da), fr.P(a + hwa, ya, da), fr.P(a + hwa, ya, 0.0)]
        B = [fr.P(a - hwb, yb_, 0.0), fr.P(a - hwb, yb_, db), fr.P(a + hwb, yb_, db), fr.P(a + hwb, yb_, 0.0)]
        ribbon(A, B, {"band": band, "v": (1.0, 0.0)}, face_away=fr.P(a, (ya + yb_) / 2, 0.0))
    if base:
        b0 = depth + 0.03
        A = [fr.P(a - hw - 0.03, y0, 0.0), fr.P(a - hw - 0.03, y0, b0), fr.P(a + hw + 0.03, y0, b0), fr.P(a + hw + 0.03, y0, 0.0)]
        B = [p + UP * 0.5 for p in A]
        ribbon(A, B, {"band": "plinth", "v": (1.0, 0.0)}, face_away=fr.P(a, y0 + 0.25, 0.0))
        k.plane([B[0], B[1], B[2], B[3]], "steel", face_to=fr.P(a, y0 + 5, depth / 2), col=(0.7, 0.72, 0.78))


def knee(z, x_wall, y_foot, rx, ry, sgn):
    """Curved knee brace from a pilaster up to the girder: a quarter arch in section."""
    cx, n = x_wall + sgn * rx, 7
    path = []
    for i in range(n + 1):
        t = (math.pi / 2) * i / n
        path.append((cx - sgn * rx * math.cos(t), y_foot + ry * math.sin(t), z))
    path = np.array(path)
    prof = Profile([(-0.17, 0.0), (-0.17, 0.26), (0.17, 0.26), (0.17, 0.0)], [{"band": "rivet_strip"}, {"band": "steel_dark"}, {"band": "rivet_strip"}], smooth=False)
    k.sweep(path, prof, B=(0, 0, 1), toward=(cx, y_foot, z))
    # the back of the brace (toward the wall and the girder) and a corbel under its foot
    A = path + v3(0, 0, -0.17)
    B = path + v3(0, 0, 0.17)
    ribbon(A, B, "steel_dark", face_away=(cx, y_foot, z))
    box((x_wall + sgn * 0.12, y_foot - 0.12, z), (0.24, 0.24, 0.4), "steel_dark", bevel=0.03, skip=("+y",))


# ============================================================================ the hatch bay (DL2) and the gantry storey of the starboard wall
LANCET = [(x, y) for x, y in arch_pts(1.8, 1.0, 6)]       # 1.8 m lancet niche head
P_HW, P_SPRING, P_RISE = 3.6, 4.2, 3.9                    # the hatch portal: half width, springing height, rise
PORTAL = arch_pts(2 * P_HW, P_RISE, 9)


def portal_y(dz):
    c = (P_RISE * P_RISE - P_HW * P_HW) / (2 * P_HW)
    R = P_HW + c
    return P_SPRING + math.sqrt(max(R * R - (min(abs(dz), P_HW) + c) ** 2, 0.0))


def recess(fr, ac, hw, sill, spring, pts, depth, reveal="rib_steel", sill_band="steel_bare", moulding=True):
    """An arched niche sunk `depth` behind the wall face: reveal, sill and a brass moulding round the opening."""
    outline = [(ac - hw, sill), (ac - hw, spring)] + [(ac + x, spring + y) for x, y in pts[1:-1]] + [(ac + hw, spring), (ac + hw, sill)]
    A = [fr.P(a, y, 0.0) for a, y in outline]
    B = [fr.P(a, y, -depth) for a, y in outline]
    ribbon(A, B, reveal, face_to=fr.P(ac, (sill + spring) / 2.0, -depth / 2.0))
    lip(fr, ac - hw, ac + hw, sill, 0.0, -depth, sill_band, up=True)
    if moulding:
        sweep_on(A, [(0.0, 0.0), (0.045, 0.015), (0.045, 0.075), (0.0, 0.1)],
                 [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], fr.n, fr.P(ac, spring + 50.0, 0.0))


def face_holes(fr, a0, a1, y0, y1, holes, mat, d=0.0, scale=0.5, col=None):
    """Wall face a0..a1 x y0..y1 with arched openings cut out. holes: (ac, hw, sill, spring, pts)."""
    cur = a0
    for ac, hw, sill, spring, pts in sorted(holes, key=lambda h: h[0]):
        rect(fr, cur, ac - hw, y0, y1, mat, d, scale, col)
        rect(fr, ac - hw, ac + hw, y0, sill, mat, d, scale, col)
        for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
            poly_on(fr, [(ac + xa, spring + ya), (ac + xb, spring + yb), (ac + xb, y1), (ac + xa, y1)], mat, d, scale, col)
        cur = ac + hw
    rect(fr, cur, a1, y0, y1, mat, d, scale, col)


def star_bay(a0, a1, niches, idx=0, y0=0.0):
    """A bay of the gantry storey: plinth, lancet niches (service band, bone panel), blind arcade strip, cornice."""
    fr = STAR
    wall_on(fr, a0, a1, y0, [("plinth", 0.5, 0.1)], u0=idx * 0.37)
    holes = []
    for j, ac in enumerate(niches):
        holes.append((ac, 0.9, y0 + 0.5, y0 + 2.3, LANCET))
        recess(fr, ac, 0.9, y0 + 0.5, y0 + 2.3, LANCET, 0.25)
        band_rect(fr, ac - 0.9, ac + 0.9, y0 + 0.5, y0 + 1.5, "greeble", d=-0.25, u0=((idx * 2 + j) % 4) * 0.25 + 0.0125)
        rect(fr, ac - 0.9, ac + 0.9, y0 + 1.5, y0 + 2.3, "panel", d=-0.25, scale=0.5)
        P = [fr.P(ac + x, y0 + 2.3 + y, -0.25) for x, y in LANCET] + [fr.P(ac, y0 + 2.3, -0.25)]
        k.emit(P, k.tile_uv(np.array(P), fr.n, 0.5), [(i, i + 1, len(LANCET)) for i in range(len(LANCET) - 1)], "vault", face_to=P[-1] + fr.n)
    face_holes(fr, a0, a1, y0 + 0.5, 3.5, holes, "steel")
    wall_on(fr, a0, a1, 3.5, [("lancets", 0.5, 0.05), ("cornice", 0.5, 0.15)], u0=idx * 0.21)
    lip(fr, a0, a1, 3.5, 0.0, 0.05, "steel_dark", up=False)


def build_star_wall():
    fr = STAR
    star_bay(-47.0, -41.4, [-44.2], 0)
    star_bay(-40.6, -35.4, [-39.3, -36.7], 1)
    star_bay(-24.6, -20.4, [], 2)
    star_bay(-19.6, -15.0, [-17.3], 3)
    # ---- the hatch bay: flanks, portal, tympanum, lunette
    zc = -30.0
    for a0, a1 in ((-34.6, zc - P_HW - 0.34), (zc + P_HW + 0.34, -25.4)):
        wall_on(fr, a0, a1, 0.0, [("plinth", 0.5, 0.1), ({"mat": "steel", "vs": 0.5}, 3.0, 0.0), ("lancets", 0.5, 0.05), ("cornice", 0.5, 0.15)])
        e = a1 if a1 < zc else a0
        cheek(fr, e, 3.5, 4.5, 0.0, 0.15, 1 if a1 < zc else -1)
    # jambs between the archivolt and the hole, the tympanum over the lintel
    zs = sorted(set([zc - P_HW, zc - 3.0, zc + 3.0, zc + P_HW] + [zc + x for x, _ in PORTAL]))
    for za, zb in zip(zs[:-1], zs[1:]):
        zm = (za + zb) / 2
        if abs(zm - zc) > 3.0:
            poly_on(fr, [(za, 0.5), (zb, 0.5), (zb, portal_y(zb - zc)), (za, portal_y(za - zc))], "steel", col=(0.86, 0.9, 0.96))
        else:
            poly_on(fr, [(za, 6.25), (zb, 6.25), (zb, portal_y(zb - zc)), (za, portal_y(za - zc))], "enamel")
    for sd in (-1, 1):
        a0, a1 = sorted((zc + sd * P_HW, zc + sd * 3.0))
        band_rect(fr, a0, a1, 0.0, 0.5, "plinth", d=0.06)
        lip(fr, a0, a1, 0.5, 0.0, 0.06, "steel_bare")
        cheek(fr, zc + sd * 3.0, 0.0, 0.5, 0.0, 0.06, -sd)
    band_rect(fr, zc - 3.3, zc + 3.3, 6.0, 6.25, "rib_brass", d=0.08)                      # lintel
    lip(fr, zc - 3.3, zc + 3.3, 6.25, 0.0, 0.08, "brass", up=True)
    lip(fr, zc - 3.3, zc + 3.3, 6.0, 0.0, 0.08, "brass", up=False)
    for sd in (-1, 1):
        cheek(fr, zc + sd * 3.3, 6.0, 6.25, 0.0, 0.08, sd, "brass")
    # door reveal: the wall is 1 m thick, the door leaves stand flush with its face; a thin steel return frames the hole
    # archivolt: two moulded orders stepping out from the portal line
    path = [fr.P(zc - P_HW, 0.5, 0.0), fr.P(zc - P_HW, P_SPRING, 0.0)] + [fr.P(zc + x, P_SPRING + y, 0.0) for x, y in PORTAL[1:-1]] + \
           [fr.P(zc + P_HW, P_SPRING, 0.0), fr.P(zc + P_HW, 0.5, 0.0)]
    sweep_on(path, [(0.0, 0.0), (0.07, 0.0), (0.1, 0.03), (0.1, 0.13), (0.17, 0.13), (0.2, 0.17), (0.2, 0.28), (0.14, 0.34), (0.0, 0.34)],
             [{"band": "steel_dark"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "steel_dark"}, {"band": "steel_bare"}, {"band": "rib_steel"}, {"band": "brass"}, {"band": "steel"}],
             fr.n, fr.P(zc, 60.0, 0.0))
    for sd in (-1, 1):                                       # plinth blocks the archivolt stands on, and slim jamb shafts
        box(fr.P(zc + sd * (P_HW + 0.17), 0.25, 0.11), (0.22, 0.5, 0.4), {"-x": "plinth", "*": "steel_dark"}, skip=("-y", "+x"))
        nodes = [(0.13, 0.5), (0.13, 0.62), (0.1, 0.7), (0.08, 0.74), (0.08, P_SPRING - 0.4), (0.11, P_SPRING - 0.36), (0.11, P_SPRING - 0.3),
                 (0.08, P_SPRING - 0.26), (0.14, P_SPRING - 0.08), (0.14, P_SPRING)]
        segs = [{"band": "steel"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "pipe_brass"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"},
                {"band": "rib_brass"}, {"band": "brass"}]
        lathe(fr.P(zc + sd * (P_HW - 0.22), 0.0, 0.0), nodes, segs, n=8, arc=(math.pi / 2, 1.5 * math.pi), ref=(1, 0, 0), axis=UP)
    # the lunette over the portal, up to the vault
    bay = BAYS[2]
    zs = sorted(set([z for z, _ in bay_arch(bay, 9)] + [zc + x for x, _ in PORTAL]))
    for za, zb in zip(zs[:-1], zs[1:]):
        la = portal_y(za - zc) if abs(za - zc) < P_HW else SPRING
        lb = portal_y(zb - zc) if abs(zb - zc) < P_HW else SPRING
        la, lb = max(la, SPRING), max(lb, SPRING)
        ha, hb = vault_y(za, bay), vault_y(zb, bay)
        if ha - la < 1e-3 and hb - lb < 1e-3:
            continue
        poly_on(fr, [(za, la), (zb, lb), (zb, hb), (za, ha)], "steel", col=(0.74, 0.78, 0.86))


# ============================================================================ the gantry
RAILS = [(-41.9, -40.8), (-35.6, -32.6), (-27.4, -17.85)]     # kick plates along the pit edge (z from, to)


def handrail(a, b, h0=0.5, h=1.05, posts=None):
    """Posts and a brass top rail over a kick plate from a to b (points at deck level)."""
    a, b = v3(a), v3(b)
    L = float(np.linalg.norm(b - a))
    n = posts or max(2, int(round(L / 1.4)) + 1)
    for i in range(n):
        p = a + (b - a) * (i / (n - 1))
        k.pipe([p + UP * h0, p + UP * h], r=0.026, band="pipe_iron", n=5, caps=None)
        lathe(p + UP * h0, [(0.06, 0.0), (0.06, 0.03), (0.03, 0.06)], [{"band": "steel_dark"}, {"band": "steel_bare"}], n=6)
    k.pipe([a + UP * h, b + UP * h], r=0.034, band="pipe_brass", n=6)
    k.pipe([a + UP * (h0 + (h - h0) * 0.5), b + UP * (h0 + (h - h0) * 0.5)], r=0.016, band="pipe_iron", n=4, caps=None)


def build_gantry():
    up = v3(-12, 50, -28)
    # ---- deck: plates, a worn tread strip along the pit edge, lamp strips where you may step off
    edge = [(-42.0, -38.2, "tread"), (-38.2, -35.6, "lamp"), (-35.6, -32.6, "tread"), (-32.6, -27.4, "gap"), (-27.4, -17.8, "tread"), (-17.8, Z1, "tread")]
    for za, zb, kind in edge:
        k.plane([(GX + 0.25, 0, zb), (X1, 0, zb), (X1, 0, za), (GX + 0.25, 0, za)], "deck", 0.5, face_to=up, col=(1.0, 0.98, 0.95))
        if kind == "tread":
            k.quad((GX, 0, za), (GX, 0, zb), (GX + 0.25, 0, zb), (GX + 0.25, 0, za), "tread", face_to=up, u0=za / 4.0)
        elif kind == "gap":                                   # the loading gap: hazard edge and an amber strip
            k.quad((GX, 0, za), (GX, 0, zb), (GX + 0.125, 0, zb), (GX + 0.125, 0, za), "lampstrip", face_to=up, col=SHIP_AMBER + (1.0,))
            k.quad((GX + 0.125, 0, za), (GX + 0.125, 0, zb), (GX + 0.25, 0, zb), (GX + 0.25, 0, za), {"band": "hazard", "v": (0.0, 0.5)}, face_to=up)
        else:                                                 # the step-off onto the stacks
            k.quad((GX, 0, za), (GX, 0, zb), (GX + 0.125, 0, zb), (GX + 0.125, 0, za), "lampstrip", face_to=up, col=SHIP_AMBER + (0.8,))
            k.quad((GX + 0.125, 0, za), (GX + 0.125, 0, zb), (GX + 0.25, 0, zb), (GX + 0.25, 0, za), {"band": "tread", "v": (0.0, 0.5)}, face_to=up)
    for za, zb in ((-37.6, -33.4), (-26.6, -18.4)):           # guide strips along the walk
        strip_up(-12.05, -11.95, za, zb, 0.005, SHIP_COLD, 0.45)
    strip_up(-11.85, -11.65, -33.0, -27.0, 0.005, SHIP_COLD, 0.7)     # the hatch threshold
    # ---- slab edge and soffit
    k.quad((GX, -0.5, -17.8), (GX, -0.5, -42.0), (GX, 0.0, -42.0), (GX, 0.0, -17.8), "girder", face_to=(-30, 0, -30))
    k.quad((GX, -0.5, -42.0), (X1, -0.5, -42.0), (X1, 0.0, -42.0), (GX, 0.0, -42.0), "girder", face_to=(-12, 0, -60))
    k.plane([(-13.3, -0.4, -42.0), (X1, -0.4, -42.0), (X1, -0.4, Z1), (-13.3, -0.4, Z1)], "steel", 0.5, face_to=(-12, -50, -28), col=(0.6, 0.63, 0.7))
    k.quad((GX, -0.5, -42.0), (-13.3, -0.5, -42.0), (-13.3, -0.5, -17.8), (GX, -0.5, -17.8), "steel_dark", face_to=(-13.6, -50, -28))
    k.quad((GX, -0.4, -17.8), (-13.3, -0.4, -17.8), (-13.3, -0.4, Z1), (GX, -0.4, Z1), "steel_dark", face_to=(-13.6, -50, -16))   # over the pocket behind the stairs
    k.quad((GX, -0.5, -17.8), (-13.3, -0.5, -17.8), (-13.3, -0.4, -17.8), (GX, -0.4, -17.8), "steel_dark", face_to=(-13.6, -0.45, 0))
    for z in [-41.6] + PIERS:                                 # cross beams under the slab at the piers
        box((-11.65, -0.57, z), (3.3, 0.34, 0.3), {"+z": "girder", "-z": "girder", "-y": "rivet_strip"}, skip=("+y", "+x", "-x"))
    # ---- kick plates and rails
    for za, zb in RAILS:
        box((GX - 0.05, 0.25, (za + zb) / 2), (0.1, 0.5, zb - za), {"-x": "strake", "+x": "plinth", "+y": "steel_bare", "*": "steel_dark"})
        handrail((GX - 0.05, 0, za + 0.08), (GX - 0.05, 0, zb - 0.08))
    box((-12.0, 0.25, -41.95), (3.9, 0.5, 0.1), {"-z": "strake", "+z": "plinth", "+y": "steel_bare", "*": "steel_dark"})
    handrail((-13.9, 0, -41.95), (-10.12, 0, -41.95))
    # ---- the loading gap: two posts, a chain unhooked and hanging from one
    for z in (-32.6, -27.4):
        box((GX - 0.05, 0.6, z), (0.2, 1.2, 0.2), {"*": "rivet_strip"}, skip=("-y", "+y"))
        box((GX - 0.05, 1.25, z), (0.24, 0.1, 0.24), "steel_bare", bevel=0.02, skip=("-y",))
        box((GX - 0.05, 0.95, z), (0.21, 0.25, 0.21), {"*": {"band": "hazard"}}, skip=("-y", "+y"))
    for z, sd in ((-32.6, 1), (-27.4, -1)):                   # the eyes the chain hooks into
        lathe((GX - 0.05, 1.08, z + sd * 0.13), [(0.05, -0.012), (0.065, 0.0), (0.05, 0.012)], [{"band": "steel_bare"}, {"band": "steel_bare"}], n=8, axis=(1, 0, 0))
    p = v3(GX - 0.05, 1.07, -32.6 + 0.15)
    k.pipe([p, p + v3(0, -0.2, 0.05), p + v3(0.02, -0.95, 0.07)], r=0.02, band="chain", n=4, bend=0.1, caps=None)
    box(p + v3(0.02, -1.0, 0.07), (0.03, 0.12, 0.07), "steel_bare", bevel=0.01)      # the hook on its end
    # ---- pipes under the slab along the starboard wall
    k.pipe([(-10.3, -0.9, -41.9), (-10.3, -0.9, -19.5)], r=0.1, band="pipe_iron", n=8, caps=None)
    k.pipe([(-10.62, -0.84, -41.9), (-10.62, -0.84, -19.5)], r=0.055, band="pipe_ivory", n=6, caps=None)
    for z in [-41.6] + PIERS:
        box((-10.42, -0.72, z), (0.5, 0.06, 0.08), "steel_dark", skip=("+y",))


# ============================================================================ the arcade under the gantry
def pier(z):
    """Arcade pier, 0.8 x 0.8 (collision): base, strips on the pit face, an impost at the springing."""
    xa, xb = GX, -13.2
    yt = -0.5
    for fr, hw in ((Fr((xa, 0, 0), (0, 0, 1), (-1, 0, 0)), 0.4), (Fr((xb, 0, 0), (0, 0, 1), (1, 0, 0)), 0.4)):
        band_rect(fr, z - 0.4, z - 0.26, PIT + 0.5, yt, "rivet_strip", vertical=True)
        band_rect(fr, z - 0.26, z + 0.26, PIT + 0.5, yt, "steel", d=-0.025, vertical=True, us=0.5)
        band_rect(fr, z + 0.26, z + 0.4, PIT + 0.5, yt, "rivet_strip", vertical=True)
        for sd in (-1, 1):
            cheek(fr, z + sd * 0.26, PIT + 0.5, yt, -0.025, 0.0, -sd)
        band_rect(fr, z - 0.44, z + 0.44, PIT, PIT + 0.5, "plinth", d=0.04)
        lip(fr, z - 0.44, z + 0.44, PIT + 0.5, 0.0, 0.04, "steel_bare")
    for sz in (-1, 1):                                        # the faces inside the arches
        fr = Fr((0, 0, z + sz * 0.4), (1, 0, 0), (0, 0, sz))
        rect(fr, xa, xb, PIT + 0.5, yt, "steel", col=(0.8, 0.84, 0.9))
        band_rect(fr, xa - 0.04, xb + 0.04, PIT, PIT + 0.5, "plinth", d=0.04)
        lip(fr, xa - 0.04, xb + 0.04, PIT + 0.5, 0.0, 0.04, "steel_bare")


def arcade_bay(za, zb):
    """Spandrel wall with a pointed opening between two piers (visual only: the collision is the piers)."""
    span = zb - za
    rise = max(2.4, span * 0.56)
    ys = PIT + 5.5 - rise
    zc = (za + zb) / 2
    pts = [(zc + x, ys + y) for x, y in arch_pts(span, rise, 7)]
    xo, xi = -13.9, -13.3
    for x, fr in ((xo, Fr((xo, 0, 0), (0, 0, 1), (-1, 0, 0))), (xi, Fr((xi, 0, 0), (0, 0, 1), (1, 0, 0)))):
        for (z0, y0), (z1, y1) in zip(pts[:-1], pts[1:]):
            poly_on(fr, [(z0, y0), (z1, y1), (z1, -0.5), (z0, -0.5)], "steel", col=(0.86, 0.9, 0.96))
        A = [fr.P(z, y, 0.0) for z, y in pts]
        sweep_on(A, [(0.0, 0.0), (0.07, 0.0), (0.1, 0.03), (0.1, 0.13), (0.0, 0.18)], [{"band": "steel_bare"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "steel_dark"}],
                 fr.n, fr.P(zc, 50.0, 0.0))
    A = [(xo, y, z) for z, y in pts]
    B = [(xi, y, z) for z, y in pts]
    ribbon(A, B, {"band": "strake", "us": 1.0}, face_to=(-13.6, ys - 1.0, zc))
    for sd, zz in ((1, za), (-1, zb)):                        # imposts at the springing, on the pier faces
        box((-13.6, ys - 0.11, zz + sd * 0.03), (0.86, 0.22, 0.06), {"*": "rib_brass", "+y": "brass", "-y": "brass"}, skip=("-z",) if sd > 0 else ("+z",))


def build_arcade():
    for z in [-41.6] + PIERS:
        pier(z)
    for za, zb in zip(PIERS[:-1], PIERS[1:]):
        arcade_bay(za + 0.4, zb - 0.4)
    # the slot between the two forward piers: a pipe chase
    for x, n in ((-13.75, (-1, 0, 0)), (-13.45, (1, 0, 0))):
        fr = Fr((x, 0, 0), (0, 0, 1), n)
        band_rect(fr, -41.2, -40.4, PIT, -0.5, "recess", vertical=True)
    for z, r, band in ((-41.0, 0.1, "pipe_iron"), (-40.78, 0.06, "pipe_ivory"), (-40.6, 0.075, "pipe_brass")):
        k.pipe([(-13.84, PIT, z), (-13.84, -0.5, z)], r=r, band=band, n=6, caps=None)
        k.pipe([(-13.36, PIT, z), (-13.36, -0.5, z)], r=r, band=band, n=6, caps=None)
    # the back of the stairs, seen from under the gantry
    fr = Fr((GX, 0, 0), (0, 0, 1), (1, 0, 0))
    wall_on(fr, -17.8, Z1, PIT, [("strake", 0.5, 0.06), ({"mat": "hull", "vs": 0.5}, 5.1, 0.0)])


# ============================================================================ the stairs along the aft wall
ST_A, ST_B, ST_N = v3(-25.0, PIT, -16.5), v3(-14.0, 0.0, -16.5), 40


def ramp_y(x):
    return PIT + (x - ST_A[0]) * 6.0 / 11.0


def build_stairs():
    za, zb = -17.8, Z1
    run, rise = 11.0 / ST_N, 6.0 / ST_N
    for i in range(ST_N):
        xf = ST_A[0] + run * i
        y = PIT + rise * (i + 0.5)
        up = v3(xf, y + 9, -16.4)
        k.quad((xf, y, zb), (xf, y, za), (xf + run, y, za), (xf + run, y, zb), {"band": "tread", "us": 1.0}, face_to=up, u0=i * 0.37)
        yl = PIT if i == 0 else y - rise
        k.quad((xf, yl, za), (xf, yl, zb), (xf, y, zb), (xf, y, za), {"band": "steel_dark"}, face_to=(xf - 5, y, -16.4))
    k.quad((GX, -rise / 2, za), (GX, -rise / 2, zb), (GX, 0, zb), (GX, 0, za), {"band": "steel_dark"}, face_to=(GX - 5, 0, -16.4))
    # ---- the closed side toward the lane: plates, built-in lockers under the high end, a stringer along the pitch
    fr = Fr((0, 0, za), (1, 0, 0), (0, 0, -1))
    xs = [-25.0, -22.25, -19.6, -14.6, -14.0]
    for xa, xb in zip(xs[:-1], xs[1:]):
        ya, yb_ = ramp_y(xa) - 0.3, ramp_y(xb) - 0.3
        lock = xa == -19.6
        y0 = PIT + 0.5
        if lock:
            band_rect(fr, xa, xb, PIT + 0.1, PIT + 2.1, "locker", d=0.02, u0=0.0)
            band_rect(fr, xa, xb, PIT + 2.1, PIT + 2.6, "vent", d=0.02, u0=0.1)
            band_rect(fr, xa, xb, PIT, PIT + 0.1, "steel_dark", d=0.02)
            y0 = PIT + 2.6
            lip(fr, xa, xb, y0, 0.0, 0.02, "steel_bare")
        else:
            band_rect(fr, xa, xb, PIT, PIT + 0.5, "strake", d=0.05, u0=xa * 0.1)
            lip(fr, xa, xb, PIT + 0.5, 0.0, 0.05, "steel_bare")
        if ya > y0 or yb_ > y0:
            poly_on(fr, [(xa, min(y0, ya)), (xb, y0), (xb, max(yb_, y0)), (xa, max(ya, min(y0, ya)))] if ya < y0 else [(xa, y0), (xb, y0), (xb, yb_), (xa, ya)], "hull")
    for x in xs[1:-1]:
        yt = ramp_y(x) - 0.3
        if yt > PIT + 0.6:
            band_rect(fr, x - 0.08, x + 0.08, PIT, yt, "rivet_strip", d=0.06, vertical=True, v=(0.0, 0.64))
            for sd in (-1, 1):
                cheek(fr, x + sd * 0.08, PIT, yt, 0.0, 0.06, sd)
    x1 = -25.0 + 0.4 * 11.0 / 6.0                             # where the string's lower edge leaves the deck
    A = [fr.P(-25.0, PIT, 0.07), fr.P(x1, PIT, 0.07), fr.P(GX, ramp_y(GX) - 0.4, 0.07)]
    B = [fr.P(-25.0, PIT + 0.12, 0.07), fr.P(x1, ramp_y(x1) + 0.12, 0.07), fr.P(GX, ramp_y(GX) + 0.12, 0.07)]
    ribbon(A[::-1], B[::-1], "girder", face_to=(-19, -3, -30))
    ribbon([p - fr.n * 0.07 for p in B], B, "steel_bare", face_to=(-19, 9, -17.8))
    ribbon([A[0] - fr.n * 0.07, B[0] - fr.n * 0.07], [A[0], B[0]], "steel_dark", face_to=(-40, -5.8, -17.8))
    ribbon([p + v3(0, 0, 0.14) for p in B], [p + v3(0, -0.1, 0.14) for p in B], "steel_dark", face_to=(-19, 0, 0))
    # ---- rail on the open side (no collision in the layout either), a wall rail on brackets on the aft wall
    P0, P1 = v3(-24.9, ramp_y(-24.9) + 0.12, za - 0.02), v3(GX - 0.1, ramp_y(GX - 0.1) + 0.12, za - 0.02)
    for i in range(9):
        p = P0 + (P1 - P0) * i / 8.0
        k.pipe([p, p + UP * 0.95], r=0.026, band="pipe_iron", n=5, caps=None)
    k.pipe([P0 + UP * 0.95, P1 + UP * 0.95], r=0.034, band="pipe_brass", n=6)
    k.pipe([P0 + UP * 0.5, P1 + UP * 0.5], r=0.016, band="pipe_iron", n=4, caps=None)
    W0, W1 = v3(-24.6, ramp_y(-24.6) + 1.0, zb - 0.09), v3(-14.3, ramp_y(-14.3) + 1.0, zb - 0.09)
    k.pipe([W0, W1], r=0.03, band="pipe_brass", n=6)
    for i in range(6):
        p = W0 + (W1 - W0) * (i + 0.5) / 6.0
        box(p + v3(0, -0.04, 0.045), (0.04, 0.05, 0.09), "steel_dark", skip=("+z",))
    # the amber strip at the foot
    strip_up(-26.3, -26.1, -17.6, -15.4, PIT + 0.005, SHIP_AMBER, 0.9)



# ============================================================================ stores: the Order's crates and the Crusaders' containers
GREY, NAVY = (0.60, 0.64, 0.68), (0.20, 0.29, 0.52)
INS = 0.04                 # every stack is drawn this much smaller than its collision box on its four sides:
                           # neighbours stand 8 cm apart, and the gap between them is dark


def order_crate(c, yaw, length, skip=(), top=True, bottom=False, gap=0.02, height=2.6, tag_end=None):
    """One crate of the Order: a limewashed slab on black iron, WEIGHT LOGGED dead level on each side.
    c = floor centre of the crate, long axis = local z. skip: faces '+x', '-x', '+z', '-z' not drawn."""
    c = v3(c)
    Bm = yaw_basis(yaw)
    hx, hz = 1.3 - INS, length / 2.0 - INS
    yb, yt = gap, height
    T = lambda x, y, z: c + Bm @ v3(x, y, z)
    sides = {"+x": ((hx, hz), (hx, -hz), (1, 0, 0)), "-x": ((-hx, -hz), (-hx, hz), (-1, 0, 0)),
             "+z": ((-hx, hz), (hx, hz), (0, 0, 1)), "-z": ((hx, -hz), (-hx, -hz), (0, 0, -1))}
    for name, (a, b, n) in sides.items():
        if name in skip:
            continue
        w = math.hypot(b[0] - a[0], b[1] - a[1])
        k.quad(T(a[0], yb, a[1]), T(b[0], yb, b[1]), T(b[0], yt, b[1]), T(a[0], yt, a[1]), "hold:crate", u0=0.5 - w / 8.0,
               face_to=T(n[0] * 9, 1.3, n[2] * 9))
        # the shadow gap under the crate: black iron skids set back from the face
        e = 0.03
        a2, b2 = (a[0] - n[0] * e, a[1] - n[2] * e), (b[0] - n[0] * e, b[1] - n[2] * e)
        k.quad(T(a2[0], 0.0, a2[1]), T(b2[0], 0.0, b2[1]), T(b2[0], yb, b2[1]), T(a2[0], yb, a2[1]), "od:iron_dark", face_to=T(n[0] * 9, 0.0, n[2] * 9))
        k.quad(T(a[0], yb, a[1]), T(b[0], yb, b[1]), T(b2[0], yb, b2[1]), T(a2[0], yb, a2[1]), "od:iron_dark", face_to=T((a[0] + b[0]) / 2, -9.0, (a[1] + b[1]) / 2))
        if not top:                                           # a rim on the lower crate, under the gap (nothing shows through the joint)
            r_ = 0.07
            a3, b3 = (a[0] - n[0] * r_, a[1] - n[2] * r_), (b[0] - n[0] * r_, b[1] - n[2] * r_)
            k.quad(T(a[0], yt, a[1]), T(b[0], yt, b[1]), T(b3[0], yt, b3[1]), T(a3[0], yt, a3[1]), "od:iron_dark", face_to=T((a[0] + b[0]) / 2, 9.0, (a[1] + b[1]) / 2))
    if tag_end:
        # the one crate end that is read at arm's length from the gantry: vent slots, the wired weight tag, the Order's seal
        a, b, n = sides[tag_end]
        ux, uz = (b[0] - a[0]) / (2 * hx), (b[1] - a[1]) / (2 * hx)
        mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        F = lambda s_, y, d=0.01: T(mx + ux * s_ + n[0] * d, y, mz + uz * s_ + n[2] * d)
        out = T(n[0] * 9, 2.0, n[2] * 9)
        tv0, tv1 = k.band_v("hold:tag")

        def tag_px(rect, s0, y0, sc):                          # rect = px (x0, y0, x1, y1) in the 1024 x 128 band
            w_, h_ = (rect[2] - rect[0]) / 256.0 * sc, (rect[3] - rect[1]) / 256.0 * sc
            tv = lambda py: tv0 + (tv1 - tv0) * py / 128.0
            k.emit([F(s0, y0), F(s0 + w_, y0), F(s0 + w_, y0 + h_), F(s0, y0 + h_)],
                   [(rect[0] / 1024.0, tv(rect[3])), (rect[2] / 1024.0, tv(rect[3])), (rect[2] / 1024.0, tv(rect[1])), (rect[0] / 1024.0, tv(rect[1]))],
                   [(0, 1, 2, 3)], "cr_hold", face_to=out)
            return w_, h_

        tag_px((8, 24, 366, 104), -0.56, 2.25, 0.8)            # vent plate (see TAG in tex_hold.py)
        tag_px((400, 34, 494, 94), 0.0, 1.97, 1.0)             # weight tag
        sv0, sv1 = k.band_v("od:discs")
        sc_, R = F(-0.3, 2.085, 0.03), 0.1
        P, UVs = [sc_], [(0.09375, (sv0 + sv1) / 2)]
        for i in range(12):
            an = 2 * math.pi * i / 12
            P.append(F(-0.3 + math.cos(an) * R, 2.085 + math.sin(an) * R, 0.03))
            UVs.append((0.09375 + 0.09375 * math.cos(an) * 0.98, (sv0 + sv1) / 2 - (sv1 - sv0) / 2 * math.sin(an) * 0.98))
        k.emit(P, UVs, [(0, i + 1, (i + 1) % 12 + 1) for i in range(12)], "od_trim", face_to=out)
        ribbon([F(-0.3 + math.cos(2 * math.pi * i / 12) * R, 2.085 + math.sin(2 * math.pi * i / 12) * R, 0.0) for i in range(13)], P[1:] + [P[1]], "od:iron", face_away=F(-0.3, 2.085, 0.0))
        k.pipe([F(-0.2, 2.085, 0.022), F(-0.1, 2.06, 0.03), F(0.0, 2.085, 0.022)], r=0.006, band="od:iron_dark", n=3, caps=None)   # the wire from seal to tag
    if top:
        u0 = 0.25 - hz / 4.0
        k.quad(T(0, yt, -hz), T(0, yt, hz), T(hx, yt, hz), T(hx, yt, -hz), "hold:crate_top", u0=u0, face_to=T(0, 9, 0))
        k.quad(T(0, yt, hz), T(0, yt, -hz), T(-hx, yt, -hz), T(-hx, yt, hz), "hold:crate_top", u0=u0, face_to=T(0, 9, 0))
    if bottom:
        n = 5
        for i in range(n):
            xa, xb = -hx + 2 * hx * i / n, -hx + 2 * hx * (i + 1) / n
            k.quad(T(xa, yb, hz), T(xa, yb, -hz), T(xb, yb, -hz), T(xb, yb, hz), "od:iron_plate", u0=i * 0.25, face_to=T(0, -9, 0))


def cr_container(c, yaw, length, tint, skip=(), num=None, doors=1, label=None, walk=False, emblem=None, wear=0):
    """Crusader cargo container, 2.6 x 2.6 x length (drawn INS smaller on its sides), long axis = local z.
    c = floor centre. doors: +1 / -1 = which end opens. skip: faces not drawn ('+x', '-x', '+z', '-z', '+y')."""
    c = v3(c) + UP * 1.3
    Bm = yaw_basis(yaw)
    hx, hy, hz = 1.3 - INS, 1.3, length / 2.0 - INS
    W = 2 * hx
    dark = tuple(t * 0.55 for t in tint)
    T = lambda x, y, z: c + Bm @ v3(x, y, z)
    ins = 0.06
    end_name = lambda s: "+z" if s > 0 else "-z"
    # corrugated panels, set in from the frame
    for sx in (-1, 1):
        if ("+x" if sx > 0 else "-x") in skip:
            continue
        P = [T(sx * (hx - ins), -hy + 0.12, -hz + 0.12), T(sx * (hx - ins), -hy + 0.12, hz - 0.12), T(sx * (hx - ins), hy - 0.12, hz - 0.12), T(sx * (hx - ins), hy - 0.12, -hz + 0.12)]
        k.plane(P, "cargo", 0.5, col=tint, face_to=T(sx * 9, 0, 0), uv_axes=(Bm @ v3(0, 0, 1), v3(0, -1, 0)))
    if "+y" not in skip:
        rc = tuple(min(t * (0.74 if walk else 0.9), 1.0) for t in tint)
        P = [T(-hx + 0.12, hy - 0.03, -hz + 0.12), T(hx - 0.12, hy - 0.03, -hz + 0.12), T(hx - 0.12, hy - 0.03, hz - 0.12), T(-hx + 0.12, hy - 0.03, hz - 0.12)]
        k.plane(P, "cargo", 0.5, col=rc, face_to=T(0, 9, 0), uv_axes=(Bm @ v3(0, 0, 1), Bm @ v3(1, 0, 0)))
    if end_name(-doors) not in skip:
        P = [T(-hx + 0.12, -hy + 0.12, -doors * (hz - ins)), T(hx - 0.12, -hy + 0.12, -doors * (hz - ins)), T(hx - 0.12, hy - 0.12, -doors * (hz - ins)), T(-hx + 0.12, hy - 0.12, -doors * (hz - ins))]
        k.plane(P, "cargo", 0.5, col=tint, face_to=T(0, 0, -doors * 9), uv_axes=(Bm @ v3(1, 0, 0), v3(0, -1, 0)))
    # frame: corner posts and rails (the top rails are the worn edge you land on)
    top_spec = {"+y": {"band": "tread", "v": (0.0, 0.56)}, "*": "steel"} if walk else "steel"
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box(T(sx * (hx - 0.07), 0, sz * (hz - 0.07)), (0.14, 2 * hy, 0.14), "steel", basis=Bm, col=dark, skip=("+y", "-y"))
        for sy in (-1, 1):
            if sy > 0 and "+y" in skip and ("+x" if sx > 0 else "-x") in skip:
                continue
            k.box(T(sx * (hx - 0.07), sy * (hy - 0.07), 0), (0.14, 0.14, 2 * hz - 0.28), "rivet_strip" if sy < 0 else top_spec, basis=Bm,
                  col=dark if not (walk and sy > 0) else None, skip=("+z", "-z", "-y") if sy < 0 else ("+z", "-z"))
    for sz in (-1, 1):
        for sy in (-1, 1):
            if end_name(sz) in skip and (sy < 0 or "+y" in skip):
                continue
            k.box(T(0, sy * (hy - 0.07), sz * (hz - 0.07)), (W - 0.28, 0.14, 0.14), "steel" if sy < 0 else top_spec, basis=Bm,
                  col=dark if not (walk and sy > 0) else None, skip=("+x", "-x", "-y") if sy < 0 else ("+x", "-x"))
    # corner castings
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                if sy < 0 and (end_name(sz) in skip) and (("+x" if sx > 0 else "-x") in skip):
                    continue
                k.box(T(sx * (hx - 0.08), sy * (hy - 0.08), sz * (hz - 0.08)), (0.2, 0.2, 0.2), "steel_bare", basis=Bm, col=(0.7, 0.72, 0.75),
                      skip=("-y",) if sy < 0 else (("+y",) if "+y" in skip else ()))
    # door end: two leaves, locking rods, handles
    if end_name(doors) not in skip:
        zd = doors * (hz - 0.05)
        for sx in (-1, 1):
            P = [T(sx * 0.012, -hy + 0.14, zd), T(sx * (hx - 0.14), -hy + 0.14, zd), T(sx * (hx - 0.14), hy - 0.14, zd), T(sx * 0.012, hy - 0.14, zd)]
            k.plane(P, "steel", 0.5, col=tuple(min(t * 1.5, 1.0) for t in tint), face_to=T(0, 0, doors * 9), uv_axes=(Bm @ v3(1, 0, 0), v3(0, -1, 0)))
            for rx in (0.32, 0.86):
                k.pipe([T(sx * rx, -hy + 0.12, zd + doors * 0.05), T(sx * rx, hy - 0.12, zd + doors * 0.05)], r=0.025, band="steel_bare", n=5, caps=None)
                k.box(T(sx * rx + 0.07, -0.25, zd + doors * 0.06), (0.2, 0.05, 0.04), "steel_bare", basis=Bm, skip=("-z",) if doors > 0 else ("+z",))
                for yy in (-0.95, 0.95):
                    k.box(T(sx * rx, yy, zd + doors * 0.045), (0.1, 0.08, 0.05), "steel_dark", basis=Bm, col=dark, skip=("-z",) if doors > 0 else ("+z",))
        k.box(T(0, 0, zd + doors * 0.009), (0.04, 2 * hy - 0.28, 0.022), "rubber", basis=Bm, skip=("+y", "-y", "-z" if doors > 0 else "+z"))
    # markings
    side = Bm @ v3(1, 0, 0)
    D = k.decal_named
    for sx in (-1, 1):
        if ("+x" if sx > 0 else "-x") in skip:
            continue
        f = sx * (hx - ins + 0.03)
        if num:
            D("num_%02d_w" % num, T(f, 0.55, -sx * (hz - 1.0)), side * sx, UP, h=0.5, lift=0.02)
            D("stencil_cargo_w", T(f, -0.55, -sx * (hz - 1.25)), side * sx, UP, h=0.3, lift=0.02, col=(1, 1, 1, 0.8))
        if label:
            D("hold:" + label, T(f, 0.42, sx * (hz - 1.6)), side * sx, UP, h=0.34, lift=0.02, col=(1, 1, 1, 0.85))
            D("hold:stow", T(f, -0.1, sx * (hz - 1.3)), side * sx, UP, h=0.2, lift=0.02, col=(1, 1, 1, 0.7))
        if emblem == sx:
            D("paintout_2", T(f, 0.05, 0.3 * sx), side * sx, UP, h=1.5, lift=0.02)
        r = rng.random()
        if wear and r < 0.75:
            D("rust_%d" % (1 + int(rng.integers(3))), T(f, -0.75, hz * float(rng.uniform(-0.5, 0.5))), side * sx, UP, w=float(rng.uniform(0.7, 1.1)), lift=0.02)
        if wear and r > 0.3:
            D("leak_%d" % (1 + int(rng.integers(4))), T(f, 0.25, hz * float(rng.uniform(-0.7, 0.7))), side * sx, UP, h=1.6, lift=0.02, col=(1, 1, 1, 0.75))


# (name, floor centre x, z, yaw, kind, tiers, length, per-tier skips, extra)
H2 = math.pi / 2
STACKS = [
    ("A", -17.0, -36.9, H2, "grey", 2, 6.0, [("+x", "-z"), ("+x",)], dict(doors=-1, walk=True, num=(6, 3), label=("stores", "rations"))),
    ("B", -22.5, -36.9, H2, "navy", 1, 5.0, [("+x", "+z")], dict(doors=-1, walk=True, num=(12,), label=("lamp_oil",))),
    ("C", -17.0, -39.5, H2, "white", 3, 6.0, [("-x", "-z"), ("-x", "-z"), ()], {}),
    ("D", -23.0, -39.5, H2, "white", 2, 6.0, [("+z",), ("+z",)], {}),
    ("E", -30.7, -40.8, 0.0, "white", 3, 6.0, [("-x", "+z"), ("-x", "+z"), ("-x",)], {}),
    ("F", -30.7, -35.4, 0.0, "white", 2, 4.8, [("-x", "-z"), ("-x", "-z")], {}),
    ("L", -11.3, -44.6, 0.0, "grey", 1, 4.0, [("+x",)], dict(doors=1, num=(2,), label=("stores",))),
    ("G", -30.7, -24.0, 0.0, "white", 3, 6.0, [("-x", "+z"), ("-x", "+z"), ("-x",)], {}),
    ("H", -30.7, -18.0, 0.0, "navy", 2, 6.0, [("-x", "-z", "+z"), ("-x", "-z", "+z")], dict(num=(8, 5), label=("rations", "stores"), emblem=1)),
    ("K", -17.0, -23.1, H2, "grey", 2, 6.0, [("-z",), ("-z",)], dict(doors=1, num=(9, 4), label=("stores", "lamp_oil"), walk=True)),
    ("J", -23.0, -23.1, H2, "grey", 3, 6.0, [("-z", "+z"), ("+z",), ()], dict(doors=-1, num=(11, 7, 1), label=("rations", "stores", "stores"), emblem=1)),
    ("I", -27.7, -23.1, H2, "navy", 1, 3.4, [("-z", "+z")], dict(num=(10,), walk=True)),
    ("M", -11.3, -17.4, 0.0, "grey", 1, 4.0, [("+x",)], dict(doors=-1, num=(5,), label=("lamp_oil",))),
]


def build_stacks():
    for name, x, z, yaw, kind, tiers, length, skips, ex in STACKS:
        for t in range(tiers):
            c = (x, PIT + 2.6 * t, z)
            sk = tuple(skips[t]) + (() if t == tiers - 1 else ("+y",))
            if kind == "white":
                order_crate(c, yaw, length, skip=sk, top=t == tiers - 1, tag_end="+z" if (name == "C" and t == 2) else None)
            else:
                base = GREY if kind == "grey" else NAVY
                tint = tuple(min(v * float(rng.uniform(0.9, 1.08)), 1.0) for v in base)
                cr_container(c, yaw, length, tint, skip=sk, num=ex.get("num", (None,) * 3)[t], doors=ex.get("doors", 1),
                             label=(ex.get("label") or (None,) * 3)[t], walk=ex.get("walk", False) and t == tiers - 1,
                             emblem=ex.get("emblem") if t == tiers - 1 else None, wear=1)
    # ---- the step row reads as steps: amber marker strips on the edges you hop down from
    strip_up(-19.72, -19.6, -38.06, -35.74, -0.8 + 0.004, SHIP_AMBER, 0.9)          # step 1, west edge
    strip_up(-19.5, -14.2, -35.86, -35.74, -0.8 + 0.004, SHIP_AMBER, 0.6)           # step 1, toward the arena
    strip_up(-24.84, -24.72, -38.06, -35.74, -3.4 + 0.004, SHIP_AMBER, 0.9)         # step 2, west edge
    strip_up(-24.6, -20.2, -35.86, -35.74, -3.4 + 0.004, SHIP_AMBER, 0.6)
    # ---- dark filler in the gaps between neighbours (so no slit shows the floor or the wall behind)
    # (never higher than the lower of the two neighbours, or it would cover the taller one's face)
    for (xa, xb, za, zb, y1) in ((-20.04, -19.96, -40.8, -38.2, -0.8), (-20.04, -19.96, -38.2, -35.6, -3.4), (-25.04, -19.96, -38.24, -38.16, -3.4), (-20.04, -13.96, -38.24, -38.16, -0.8),
                                 (-32.0, -29.4, -37.84, -37.76, -0.8), (-32.0, -29.4, -21.04, -20.96, -0.8), (-20.04, -19.96, -24.4, -21.8, -0.8),
                                 (-26.04, -25.96, -24.4, -21.8, -3.4), (-29.44, -29.36, -24.4, -21.8, -3.4)):
        box(((xa + xb) / 2, (PIT + y1) / 2 - 0.02, (za + zb) / 2), (xb - xa, y1 - PIT - 0.04, zb - za), "recess", skip=("-y",))


def mite_crate(c, skip=()):
    """A small sealed crate of the Order (the ash mites come out of these): an open iron-lined box,
    its lid is a scripted node that sits on top until the ambush."""
    c = v3(c)
    h, w, t = 1.1, 0.65, 0.05
    sides = {"+x": ((w, w), (w, -w), (1, 0, 0)), "-x": ((-w, -w), (-w, w), (-1, 0, 0)), "+z": ((-w, w), (w, w), (0, 0, 1)), "-z": ((w, -w), (-w, -w), (0, 0, -1))}
    for name, (a, b, n) in sides.items():
        nn = v3(n)
        if name not in skip:
            k.quad(c + v3(a[0], 0.02, a[1]), c + v3(b[0], 0.02, b[1]), c + v3(b[0], h, b[1]), c + v3(a[0], h, a[1]), {"band": "hold:crate", "v": (0.578, 1.0)},
                   u0=0.5 - 1.3 / 8.0, face_to=c + nn * 9 + UP * 0.5)
            k.decal_named("hold:weight_logged", c + nn * w + UP * 0.72, nn, UP, w=0.92, lift=0.006)
            # the iron strap round it
            e = 0.012
            k.quad(c + v3(a[0], 0.25, a[1]) + nn * e, c + v3(b[0], 0.25, b[1]) + nn * e, c + v3(b[0], 0.37, b[1]) + nn * e, c + v3(a[0], 0.37, a[1]) + nn * e,
                   {"band": "od:iron_strap", "v": (0.18, 0.82)}, face_to=c + nn * 9 + UP * 0.3)
        # inside: black iron
        ai, bi = (a[0] - n[0] * t - np.sign(a[0]) * t * abs(n[2]), a[1] - n[2] * t - np.sign(a[1]) * t * abs(n[0])), \
                 (b[0] - n[0] * t - np.sign(b[0]) * t * abs(n[2]), b[1] - n[2] * t - np.sign(b[1]) * t * abs(n[0]))
        k.quad(c + v3(bi[0], 0.12, bi[1]), c + v3(ai[0], 0.12, ai[1]), c + v3(ai[0], h, ai[1]), c + v3(bi[0], h, bi[1]), "od:iron_dark", face_to=c + UP * 0.6)
        k.quad(c + v3(a[0], h, a[1]), c + v3(b[0], h, b[1]), c + v3(bi[0], h, bi[1]), c + v3(ai[0], h, ai[1]), "od:iron_edge", face_to=c + nn * w + UP * 9)
    wi = w - t
    k.quad(c + v3(-wi, 0.12, wi), c + v3(wi, 0.12, wi), c + v3(wi, 0.12, -wi), c + v3(-wi, 0.12, -wi), "od:recess", face_to=c + UP * 9)


HATCHES = [((-10.75, PIT, -36.1), ("+x",)), ((-10.75, PIT, -23.9), ("+x",)), ((-28.6, PIT, -36.7), ("-x",)), ((-28.6, PIT, -25.2), ())]
PLINTHS = [(-30.2, PIT, -30.0), (-16.6, PIT, -25.4)]


def build_small():
    for c, sk in HATCHES:
        mite_crate(c, sk)
    for p in PLINTHS:
        # sentry plinth: a drum on a stepped foot, hazard ring, an amber lamp ring under the top (red under the alarm)
        lathe(p, [(0.9, 0.0), (0.9, 0.2), (0.87, 0.3), (0.85, 0.3), (0.85, 1.42), (0.87, 1.44), (0.87, 1.69), (0.85, 1.71), (0.85, 1.78), (0.88, 1.78), (0.88, 1.88), (0.85, 1.88),
                  (0.85, 2.0), (0.62, 2.0), (0.62, 1.975), (0.2, 1.975), (0.2, 1.992), (0.0, 1.992)],      # the top: a bolted ring round a shallow socket, a brass contact
              [{"band": "rivet_strip"}, {"band": "steel_bare"}, {"band": "steel_dark"}, {"mat": "hull", "vs": 0.5}, {"band": "steel_dark"}, {"band": "hazard"}, {"band": "steel_dark"},
               {"band": "steel"}, {"band": "steel_dark"}, {"band": "lampstrip", "col": SHIP_AMBER + (1.0,)}, {"band": "steel_dark"}, {"band": "rivet_strip", "v": (0.0, 0.5)},
               {"band": "rivet_strip", "v": (0.0, 0.5)}, {"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "brass"}, {"band": "brass"}], n=16)
        for a in (0.6, 2.2, 3.75, 5.3):                           # the lamp ring lights the drum's own foot and the deck round it
            k.light((p[0] + math.cos(a) * 1.12, p[1] + 1.8, p[2] + math.sin(a) * 1.12), color=lc(SHIP_AMBER), energy=16.0, size=0.3)
    # the back of the sentry alcove: lashing rails on the hull lining
    for y in (-4.9, -3.3):
        band_rect(PORT, -32.7, -27.3, y, y + 0.25, "hold:lash", d=0.07, u0=0.03)
        lip(PORT, -32.7, -27.3, y + 0.25, 0.0, 0.07, "steel_bare")
        lip(PORT, -32.7, -27.3, y, 0.0, 0.07, "steel_dark", up=False)



def build_painters():
    """CLAUDE PROPOSAL: how the emblem was reached. A ladder stands on the two-high stack beside the alcove and leans
    on the wall under the emblem's forward corner; a roller on its pole and a pail are left at its foot."""
    yt = -0.8                                                 # top of stack F
    foot, head = v3(-30.95, yt, -33.55), v3(X0 + 0.06, 3.4, -33.55)
    ax = unit(head - foot)
    L = float(np.linalg.norm(head - foot))
    Bl = np.stack([v3(0, 0, 1), ax, np.cross(v3(0, 0, 1), ax)], 1)
    for sz in (-0.21, 0.21):
        k.box((foot + head) / 2 + v3(0, 0, sz), (0.035, L, 0.07), "steel_bare", basis=Bl, col=(0.85, 0.85, 0.82))
        box(foot + v3(0.0, 0.015, sz), (0.1, 0.03, 0.06), "rubber", skip=("-y",))
    for i in range(1, int(L / 0.3)):
        c = foot + ax * (i * 0.3)
        k.pipe([c + v3(0, 0, -0.21), c + v3(0, 0, 0.21)], r=0.014, band="steel_bare", n=4, caps=None)
    # the roller on its pole, laid along the wall; a pail with whitewash down its side
    k.pipe([(X0 + 0.16, yt + 0.035, -37.2), (X0 + 0.16, yt + 0.035, -34.9)], r=0.018, band="pipe_ivory", n=5)
    k.pipe([(X0 + 0.16, yt + 0.05, -34.9), (X0 + 0.34, yt + 0.06, -34.82)], r=0.01, band="steel_bare", n=4, caps=None)
    k.pipe([(X0 + 0.34, yt + 0.06, -34.94), (X0 + 0.34, yt + 0.06, -34.66)], r=0.045, band="od:whitewash", n=6, caps="od:white")
    lathe((-31.35, yt, -34.25), [(0.12, 0.0), (0.15, 0.3), (0.16, 0.3), (0.16, 0.32), (0.135, 0.32), (0.125, 0.14), (0.0, 0.14)],
          [{"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "od:whitewash"}, {"band": "od:white"}], n=10)
    k.decal_named("hold:spatter_white", (-31.3, yt, -34.3), UP, (0, 0, 1), w=0.9, lift=0.006)
    k.decal_named("hold:spatter_white", (-31.2, yt, -33.5), UP, (1, 0, 0.4), w=0.6, lift=0.006, col=(1, 1, 1, 0.8))


# ============================================================================ the crane, its load, the work lamp
RUNX = (-27.3, -17.3)
LOAD = v3(-23.3, -1.0, -30.0)          # the slung crate (floor centre), yaw 0.05
LOAD_YAW = 0.05
LAMP = v3(-20.9, -2.75, -30.6)         # rim of the work lamp's shade
FALLEN = v3(-18.4, PIT, -31.6)         # where the load lies under the alarm, yaw 0.5


def spreader(c, Bm, lifted=True):
    """Lifting beam over a crate: a box girder along the crate, two cross beams, four short slings
    down to the lid's lifting sockets. c = centre of the crate's lid."""
    T = lambda x, y, z: c + Bm @ v3(x, y, z)
    k.box(T(0, 0.36, 0), (0.2, 0.22, 4.5), {"+x": "rivet_strip", "-x": "rivet_strip", "*": "steel_dark"}, basis=Bm)
    k.box(T(0, 0.52, 0), (0.1, 0.12, 0.34), "steel_bare", basis=Bm, bevel=0.02, skip=("-y",))       # the lifting eye
    for sz in (-1, 1):
        k.box(T(0, 0.33, sz * 2.0), (2.16, 0.16, 0.16), {"+z": {"band": "hazard", "v": (0.1, 0.74)}, "-z": {"band": "hazard", "v": (0.1, 0.74)}, "*": "steel_dark"}, basis=Bm)
        for sx in (-1, 1):
            if lifted:
                k.pipe([T(sx * 1.01, 0.26, sz * 2.0), T(sx * 1.01, 0.05, sz * 2.0)], r=0.022, band="chain", n=4, caps=None)
            k.box(T(sx * 1.01, 0.035, sz * 2.0), (0.09, 0.07, 0.05), "steel_bare", basis=Bm, skip=("-y",))   # shackle in the socket


def build_crane():
    # ---- runways: I-beams hung under the girders
    for x in RUNX:
        box((x, 3.745, -28.0), (0.36, 0.05, 18.0), {"-y": "steel_dark", "+x": "steel_bare", "-x": "steel_bare", "*": "steel_dark"}, skip=("+y",))
        box((x, 3.6, -28.0), (0.08, 0.24, 18.0), {"+x": "rivet_strip", "-x": "rivet_strip", "*": "steel_dark"}, skip=("+y", "-y"))
        box((x, 3.455, -28.0), (0.36, 0.05, 18.0), {"-y": "rivet_strip", "+y": "steel_bare", "+x": "steel_bare", "-x": "steel_bare", "*": "steel_dark"})
        for z in (-36.9, -19.1):                              # end stops
            box((x, 3.33, z), (0.3, 0.2, 0.14), {"+z": "hazard", "-z": "hazard", "*": "steel_dark"}, skip=("+y",))
        for z in (-35.0, -25.0, -20.0):                       # clamps to the girders' bottom flanges
            for sx in (-1, 1):
                box((x + sx * 0.25, 3.67, z), (0.1, 0.14, 0.5), "steel_dark", skip=("+y",), bevel=0.02)
        # end trucks of the bridge, with their wheels on the runway's bottom flange
        for sz in (-0.8, 0.8):                                # (one carriage under each girder: the slot between the girders stays
            box((x, 3.18, -30.0 + sz), (0.5, 0.5, 0.6), {"+x": "strake", "-x": "strake", "*": "steel_dark"}, bevel=0.03, skip=("+y",))   # open, the emblem shows through it from the hatch)
        for sz in (-0.8, 0.8):
            for sx in (-1, 1):
                lathe((x + sx * 0.085, 3.565, -30.0 + sz), [(0.085, -0.03), (0.085, 0.03), (0.0, 0.03)] if sx > 0 else [(0.0, -0.03), (0.085, -0.03), (0.085, 0.03)],
                      [{"band": "steel_bare"}, {"band": "steel_dark"}] if sx > 0 else [{"band": "steel_dark"}, {"band": "steel_bare"}], n=8, axis=(1, 0, 0))
                box((x + sx * 0.2, 3.5, -30.0 + sz), (0.03, 0.3, 0.26), "steel_dark", skip=("-y",))
    # ---- the bridge: two box girders (collision), an amber strip under each
    for dz in (-0.6, 0.6):
        z = -30.0 + dz
        box((-22.3, 3.18, z), (10.4, 0.5, 0.3), {"+z": "girder", "-z": "girder", "+y": "steel_dark", "*": "steel_dark"}, skip=("-y",))
        for za, zb, band, col in ((z - 0.15, z - 0.0625, "steel_dark", None), (z - 0.0625, z + 0.0625, "lampstrip", SHIP_AMBER + (0.9,)), (z + 0.0625, z + 0.15, "steel_dark", None)):
            k.quad((-27.5, 2.93, za), (-17.1, 2.93, za), (-17.1, 2.93, zb), (-27.5, 2.93, zb), band, col=col, face_to=(-22, -9, z))
        k.light((-24.5, 2.8, z), color=lc(SHIP_AMBER), energy=18.0, kind="area", size=2.5, direction=(0, -1, 0), spot=150.0)
        k.light((-19.5, 2.8, z), color=lc(SHIP_AMBER), energy=18.0, kind="area", size=2.5, direction=(0, -1, 0), spot=150.0)
    k.decal_named("hold:swl", (-20.2, 3.18, -29.25), (0, 0, 1), UP, h=0.2, lift=0.006)
    k.decal_named("hold:swl", (-25.6, 3.18, -30.75), (0, 0, -1), UP, h=0.2, lift=0.006)
    # ---- trolley and hoist
    tc = v3(-23.3, 2.75, -30.0)
    box(tc, (1.6, 0.5, 1.5), {"+z": "vent", "-z": "vent", "+x": "strake", "-x": "strake", "*": "steel_dark"}, bevel=0.04)
    box(tc + v3(0.81, -0.14, 0), (0.03, 0.16, 1.3), {"+x": {"band": "hazard", "v": (0.1, 0.74)}, "*": "steel_dark"}, skip=("-x",))
    box(tc + v3(0, -0.45, 0), (0.7, 0.4, 0.7), {"+x": "rivet_strip", "-x": "rivet_strip", "+z": "steel", "-z": "steel", "*": "steel_dark"}, bevel=0.03, skip=("+y",))
    for sz in (-0.2, 0.2):                                    # sheaves in the hoist block
        lathe(tc + v3(-0.36, -0.52, sz), [(0.0, 0.0), (0.16, 0.0), (0.16, 0.72), (0.0, 0.72)], [{"band": "steel_dark"}, {"band": "chain"}, {"band": "steel_dark"}], n=8, axis=(1, 0, 0))
    bc = RED if ALARM else AMBER
    glow_box(tc + v3(0.83, 0.12, 0.5), (0.05, 0.12, 0.12), bc, 0.9, skip=("-x",))
    if ALARM:
        k.anchor("beacon", tc + v3(0.87, 0.12, 0.5), (1, 0, 0), color=list(bc), period=0.7)
    else:
        k.anchor("blink", tc + v3(0.87, 0.12, 0.5), (1, 0, 0), color=list(bc), size=0.22, period=1.6, duty=0.35)
    if not ALARM:
        # ---- the slung crate: hoisted block to block, on a spreader; it hangs a hand's width out of square
        order_crate(LOAD, LOAD_YAW, 6.0, bottom=True)
        spreader(LOAD + UP * 2.6, yaw_basis(LOAD_YAW))
    else:
        # ---- the load has come down across the arena; the spreader lies over it, two falls dangle from the hoist
        Bm = yaw_basis(0.5)
        order_crate(FALLEN, 0.5, 6.0)
        Bs = Bm @ rot_z(0.5) @ yaw_basis(0.35)
        sp = FALLEN + Bm @ v3(-0.75, 2.6, 0.5)
        k.box(sp + Bs @ v3(0, 0.3, 0), (0.2, 0.22, 4.5), {"+x": "rivet_strip", "-x": "rivet_strip", "*": "steel_dark"}, basis=Bs)
        for sz in (-1, 1):
            k.box(sp + Bs @ v3(0, 0.27, sz * 2.0), (2.16, 0.16, 0.16), {"+z": {"band": "hazard", "v": (0.1, 0.74)}, "-z": {"band": "hazard", "v": (0.1, 0.74)}, "*": "steel_dark"}, basis=Bs)
        k.pipe([sp + Bs @ v3(1.0, 0.2, 2.0), FALLEN + Bm @ v3(0.9, 2.62, 2.3), FALLEN + Bm @ v3(1.34, 1.2, 2.7)], r=0.022, band="chain", n=4, bend=0.2, caps=None)
        k.pipe([sp + Bs @ v3(1.0, 0.2, -2.0), FALLEN + Bm @ v3(1.0, 2.62, -1.6), FALLEN + Bm @ v3(1.34, 0.7, -1.9)], r=0.022, band="chain", n=4, bend=0.2, caps=None)
        k.pipe([(-23.6, 2.15, -30.3), (-23.72, 0.9, -30.42), (-23.9, -0.6, -30.6)], r=0.03, band="chain", n=5, bend=0.4, caps=None)
        k.pipe([(-23.0, 2.15, -29.7), (-22.82, 1.3, -29.6), (-22.6, 0.4, -29.5)], r=0.03, band="chain", n=5, bend=0.4, caps=None)
        k.anchor("sparks", (-23.3, 2.1, -30.0), (0, -1, 0), period=2.1)
        # a panel sprung off it, propped against the wreck (layout: obox at (-20.6, -5.5, -28.6))
        Bp = yaw_basis(0.9) @ rot_x(0.2) @ rot_z(0.5)
        pc = v3(-20.6, -5.5, -28.6)
        P = [pc + Bp @ v3(-1.2, 0.06, 1.0), pc + Bp @ v3(1.2, 0.06, 1.0), pc + Bp @ v3(1.2, 0.06, -1.0), pc + Bp @ v3(-1.2, 0.06, -1.0)]
        k.quad(P[0], P[1], P[2], P[3], {"band": "hold:crate", "v": (0.0, 0.78)}, u0=0.2, face_to=pc + Bp @ v3(0, 9, 0))
        Q = [q - Bp @ v3(0, 0.04, 0) for q in P]
        k.quad(Q[1], Q[0], Q[3], Q[2], "od:iron_plate", face_to=pc - Bp @ v3(0, 9, 0))
        for i in range(4):
            j = (i + 1) % 4
            k.quad(Q[i], Q[j], P[j], P[i], "od:iron_edge", face_to=(P[i] + P[j]) / 2 + ((P[i] + P[j]) / 2 - pc))
    # ---- the work lamp: a cable from the bridge, an enamelled shade, the one hard light in the hold
    top = v3(LAMP[0], 2.93, LAMP[2])
    k.pipe([top, LAMP + UP * 0.62], r=0.018, band="rubber", n=5, caps=None)
    box(top - UP * 0.04, (0.14, 0.08, 0.14), "steel_dark", skip=("+y",))
    lathe(LAMP, [(0.44, -0.015), (0.44, 0.015), (0.17, 0.38), (0.09, 0.55), (0.09, 0.62), (0.03, 0.66)],
          [{"band": "brass"}, {"band": "steel_dark"}, {"band": "steel"}, {"band": "brass"}, {"band": "steel_dark"}], n=12)
    lamp_col = RED if ALARM else WHITE
    k.lathe(LAMP, [(0.42, 0.0), (0.16, 0.36), (0.0, 0.42)], [{"band": "enamel", "col": (1.0, 0.97, 0.9, 1.0)}, {"band": "enamel", "col": (1.0, 0.97, 0.9, 1.0)}], smooth=False, n=12, flip=True)
    glow_lathe(LAMP + UP * 0.12, [(0.0, -0.1), (0.1, -0.06), (0.13, 0.04), (0.09, 0.14), (0.0, 0.18)], lamp_col, n=8)
    for ang in (0.0, math.pi / 2):                            # guard bars under the rim
        k.box(LAMP - UP * 0.02, (0.86, 0.018, 0.018), "steel_bare", basis=yaw_basis(ang))


# ============================================================================ the opened crate
def build_open_crate():
    c = CRATE
    T = lambda x, y, z: c + v3(x, y, z)
    hx, hz, H = 1.3 - INS, 3.0 - INS, 2.6
    t = 0.08
    # ---- the shell: back and ends as every other crate, the lid, black iron inside
    order_crate(c, 0.0, 6.0, skip=("+x",))
    inside = c + v3(0.3, 1.3, 0)
    k.quad(T(-hx + t, 0.16, hz - t), T(-hx + t, 0.16, -hz + t), T(-hx + t, H - 0.16, -hz + t), T(-hx + t, H - 0.16, hz - t), {"band": "od:iron_plate", "us": 1.0}, face_to=inside)
    for sz in (-1, 1):
        k.quad(T(-hx + t, 0.16, sz * (hz - t)), T(hx, 0.16, sz * (hz - t)), T(hx, H - 0.16, sz * (hz - t)), T(-hx + t, H - 0.16, sz * (hz - t)), "od:iron_plate", face_to=inside)
    for i in range(5):
        xa, xb = -hx + t + (2 * hx - t) * i / 5.0, -hx + t + (2 * hx - t) * (i + 1) / 5.0
        k.quad(T(xa, 0.16, hz - t), T(xa, 0.16, -hz + t), T(xb, 0.16, -hz + t), T(xb, 0.16, hz - t), "od:iron_plate", u0=i * 0.31, face_to=inside)
        k.quad(T(xa, H - 0.16, hz - t), T(xa, H - 0.16, -hz + t), T(xb, H - 0.16, -hz + t), T(xb, H - 0.16, hz - t), "od:iron_plate", u0=i * 0.17, face_to=inside)
    # ---- the open side: the iron frame the sheet was torn from
    fx = hx - 0.07
    for sz in (-1, 1):
        k.box(T(fx, H / 2, sz * (hz - 0.07)), (0.14, H - 0.04, 0.14), {"*": "od:iron"}, skip=("+y", "-y"))
    k.box(T(fx, H - 0.11, 0), (0.14, 0.22, 2 * hz - 0.28), {"*": "od:iron", "-y": "od:iron_edge"}, skip=("+z", "-z", "+y"))
    k.box(T(fx, 0.11, 0), (0.14, 0.2, 2 * hz - 0.28), {"*": "od:iron", "+y": "od:iron_edge"}, skip=("+z", "-z", "-y"))
    # what is left of the sheet: a ragged fringe under the top rail, a strip still on the aft post
    r2 = np.random.default_rng(5)
    zs = np.linspace(-0.5, hz - 0.14, 12)
    lo = [H - 0.2 - (float(r2.uniform(0.01, 0.07)) if z < 0.75 else float(r2.uniform(0.06, 0.3))) for z in zs]   # (short over the cradle: the lamp must reach the fitted space)
    for i in range(len(zs) - 1):
        za, zb = zs[i], zs[i + 1]
        P = [T(hx + 0.004, lo[i], za), T(hx + 0.004, lo[i + 1], zb), T(hx + 0.004, H, zb), T(hx + 0.004, H, za)]
        ua, ub = 0.5 - za / 4.0, 0.5 - zb / 4.0
        v0, v1 = k.band_v("hold:crate")
        vv = lambda y: v0 + (v1 - v0) * (H - y) / H
        k.emit(P, [(ua, vv(lo[i])), (ub, vv(lo[i + 1])), (ub, v0), (ua, v0)], [(0, 1, 2, 3)], "cr_hold", face_to=T(9, 2, 0))
    xs_ = [hz - 0.14 - 0.34, hz - 0.14 - 0.12, hz - 0.14]
    ys_ = np.linspace(0.2, H - 0.3, 7)
    edge = [hz - 0.14 - w_ for w_ in (0.1, 0.44, 0.16, 0.52, 0.12, 0.36, 0.14)]            # torn in long teeth, the tips sprung outward
    out_ = [0.004 + 0.14 * max(0.0, (hz - 0.14 - e_) - 0.2) for e_ in edge]
    for i in range(len(ys_) - 1):
        P = [T(hx + 0.004, ys_[i], hz - 0.14), T(hx + out_[i], ys_[i], edge[i]), T(hx + out_[i + 1], ys_[i + 1], edge[i + 1]), T(hx + 0.004, ys_[i + 1], hz - 0.14)]
        v0, v1 = k.band_v("hold:crate")
        vv = lambda y: v0 + (v1 - v0) * (H - y) / H
        uu = lambda z: 0.5 - z / 4.0
        k.emit(P, [(uu(hz - 0.14), vv(ys_[i])), (uu(edge[i]), vv(ys_[i])), (uu(edge[i + 1]), vv(ys_[i + 1])), (uu(hz - 0.14), vv(ys_[i + 1]))], [(0, 1, 2, 3)], "cr_hold", face_to=T(9, 1, 0))
    # ---- the piece that hangs by its top edge, bent outward (it carries the end of the stencil and a burned handprint)
    v0, v1 = k.band_v("hold:crate")
    za, zb = -hz + 0.1, -0.55
    rows = [(hx + 0.01, H - 0.06), (hx + 0.13, 1.75), (hx + 0.42, 0.95), (hx + 0.62, 0.12)]            # (x, y) down the sheet
    dist = np.concatenate([[0.0], np.cumsum([math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(rows[:-1], rows[1:])])])
    cols = np.linspace(za, zb, 5)
    G, UV = [], []
    for ri, (x, y) in enumerate(rows):
        for ci, z in enumerate(cols):
            jag = (0.07 * math.sin(ri * 2.1 + 0.6) if ci == len(cols) - 1 else 0.0)
            bulge = 0.05 * math.sin(math.pi * ci / (len(cols) - 1)) * (ri / 3.0)
            G.append(T(x + bulge, y, z + jag))
            UV.append((0.5 - (z + jag) / 4.0, v0 + (v1 - v0) * (0.02 + dist[ri] / 2.56)))
    G, UV = np.array(G), np.array(UV)
    F = [(r * 5 + cc, r * 5 + cc + 1, (r + 1) * 5 + cc + 1, (r + 1) * 5 + cc) for r in range(3) for cc in range(4)]
    k.emit(G, UV, F, "cr_hold", face_to=T(9, 1.5, -1.7))
    b = k.bands["od:iron_plate"]
    UVi = np.stack([(G[:, 2] - c[2]) / 4.0, b["v0"] + (b["v1"] - b["v0"]) * ((H - G[:, 1] + c[1]) / 2.6 % 1.0)], -1)
    k.emit(G - v3(0.012, 0, 0), UVi, F, "od_trim", face_to=T(-9, 1.0, -1.7))
    k.decal_named("hold:handprint_burn", T(hx + 0.21, 1.47, -0.86), (0.94, 0.34, 0), UP, h=0.4, lift=0.012)
    # ---- the piece that lies on the deck in front (WEIGHT LOG..., face up)
    Bd = yaw_basis(0.22)
    dc = c + v3(2.75, 0.0, 1.3)
    nu, nv = 5, 4
    G, UV = [], []
    for j in range(nv):                                       # j: from the crate side (stencil top) outward
        for i in range(nu):                                   # i: along the sheet (toward -z)
            lx = -1.25 + 2.5 * j / (nv - 1)
            lz = 1.35 - 2.7 * i / (nu - 1)
            yy = 0.03 + 0.05 * abs(math.sin(i * 1.7 + j * 2.3)) * (0.3 + 0.7 * (j / (nv - 1)))
            if i == 0 and j == nv - 1:
                yy = 0.2                                      # one corner curled up
            if i == nu - 1:
                lz += 0.08 * math.sin(j * 2.4 + 1.0)          # the torn edge
            G.append(dc + Bd @ v3(lx, yy, lz))
            zz = 0.8 + lz                                     # where this point sat on the crate's side (local z)
            UV.append((0.5 - zz / 4.0, v0 + (v1 - v0) * (0.01 + 0.98 * j / (nv - 1))))
    F = [(j * nu + i, j * nu + i + 1, (j + 1) * nu + i + 1, (j + 1) * nu + i) for j in range(nv - 1) for i in range(nu - 1)]
    k.emit(np.array(G), np.array(UV), F, "cr_hold", face_to=dc + UP * 9)
    k.decal_named("hold:handprint_burn", dc + Bd @ v3(-0.1, 0.085, -1.05), (0, 1, 0), Bd @ v3(-1, 0, 0.3), h=0.4, lift=0.02)
    k.decal_named("scorch_3", dc + Bd @ v3(0.3, 0.0, -1.7), UP, (0, 0, 1), w=1.3, lift=0.006, col=(1, 1, 1, 0.7))
    # ---- packing: bales of cut-up vestments. Nothing of what the crate held is modelled.
    def bale(cx, y0, cz, sx, sy, sz, yaw=0.0, u0=0.0, top=True, skip=()):
        Bb = yaw_basis(yaw)
        cc = T(cx, y0 + sy / 2, cz)
        spec = {"+x": {"band": "hold:bale_side", "us": 1.0}, "-z": {"band": "hold:bale_side"}, "+z": {"band": "hold:bale_side"}, "+y": {"band": "hold:bale_top"}}
        for name, (nrm, a, bb, w) in {"+x": ((1, 0, 0), (sx / 2, sz / 2), (sx / 2, -sz / 2), sz), "+z": ((0, 0, 1), (-sx / 2, sz / 2), (sx / 2, sz / 2), sx),
                                      "-z": ((0, 0, -1), (sx / 2, -sz / 2), (-sx / 2, -sz / 2), sx)}.items():
            if name in skip:
                continue
            p0, p1 = cc + Bb @ v3(a[0], -sy / 2, a[1]), cc + Bb @ v3(bb[0], -sy / 2, bb[1])
            k.quad(p0, p1, p1 + UP * sy, p0 + UP * sy, {"band": "hold:bale_side", "v": (0.0, min(sy / 1.0, 1.0))}, u0=u0, face_to=cc + Bb @ (v3(nrm) * 9))
        if top:
            nq = max(1, int(round(sx / 1.0)))
            for i in range(nq):
                xa, xb = -sx / 2 + sx * i / nq, -sx / 2 + sx * (i + 1) / nq
                k.quad(cc + Bb @ v3(xa, sy / 2, sz / 2), cc + Bb @ v3(xa, sy / 2, -sz / 2), cc + Bb @ v3(xb, sy / 2, -sz / 2), cc + Bb @ v3(xb, sy / 2, sz / 2),
                       "hold:bale_top", u0=u0 + i * 0.37, face_to=cc + UP * 9)

    bale(-0.2, 0.16, -1.82, 1.9, 0.74, 2.0, 0.0, 0.05, top=False)
    bale(-0.22, 0.90, -1.78, 1.84, 0.66, 1.9, 0.035, 0.42)
    bale(-0.05, 1.56, -1.9, 1.5, 0.13, 1.5, -0.06, 0.7)
    bale(-0.25, 0.16, 1.77, 1.8, 0.6, 2.1, 0.0, 0.61, top=False)
    bale(-0.27, 0.76, 1.75, 1.76, 0.5, 2.04, -0.03, 0.23)
    bale(-0.35, 1.26, 1.9, 1.3, 0.4, 1.4, 0.05, 0.86)
    # iron keeper bars across the opening hold the bales in (the two by the gap were bent out of the way)
    for dz, bent in ((-2.3, 0), (-1.25, 1), (1.15, 1), (2.3, 0)):
        if not bent:
            k.box(T(0.8, 0.76, dz), (0.05, 1.24, 0.08), {"*": {"band": "od:iron_strap", "v": (0.2, 0.8)}}, skip=("-y",))
        else:
            sg = 1 if dz > 0 else -1
            k.pipe([T(0.8, 0.14, dz), T(0.82, 0.7, dz), T(1.0, 1.05, dz + sg * 0.12), T(1.32, 1.12, dz + sg * 0.3)], r=0.035, band="od:iron_dark", n=4, bend=0.2, caps="od:iron_edge")
    # ---- the cradle in the middle: packing built round one thing, and the fitted space is empty
    ya, yb_ = 1.24, 0.64                                      # back and front height of the tilted top
    xa, xb = -1.08, 0.72
    za, zb = -0.72, 0.62
    sl = lambda x: ya + (yb_ - ya) * (x - xa) / (xb - xa)
    k.quad(T(xb, 0.16, zb), T(xb, 0.16, za), T(xb, yb_, za), T(xb, yb_, zb), {"band": "hold:wool", "us": 1.0}, face_to=T(9, 0.4, 0))
    for zz, sg in ((za, -1), (zb, 1)):
        wv = k.band_v("hold:wool")
        k.emit([T(xa, 0.16, zz), T(xb, 0.16, zz), T(xb, yb_, zz), T(xa, ya, zz)], [(0.0, wv[1]), (0.45, wv[1]), (0.45, wv[0]), (0.0, wv[0])],
               [(0, 1, 2, 3)], "cr_hold", face_to=T(0, 0.5, zz + sg * 9))
    # tilted top with the recess: 0.62 x 0.42, the size of a roof tile, lined with blue felt
    rx0, rx1, rz0, rz1, dp = -0.1, 0.34, -0.36, 0.26, 0.09
    wv0, wv1 = k.band_v("hold:wool")
    fv0, fv1 = k.band_v("hold:felt")
    def top_pt(x, z, d=0.0):
        n = unit(v3(ya - yb_, xb - xa, 0.0))
        return T(x, sl(x), z) - n * d
    def wool_quad(x0, x1, z0, z1):
        n = max(1, int(math.ceil((z1 - z0) / 0.26)))            # the band tiles in V: strips of a quarter metre at most
        for i in range(n):
            s0, s1 = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
            uo = 0.17 * round((s0 - za) / 0.26)
            P = [top_pt(x0, s1), top_pt(x1, s1), top_pt(x1, s0), top_pt(x0, s0)]
            UVq = [((x0 - xa) / 4.0 + uo, wv1), ((x1 - xa) / 4.0 + uo, wv1), ((x1 - xa) / 4.0 + uo, wv0), ((x0 - xa) / 4.0 + uo, wv0)]
            k.emit(P, UVq, [(0, 1, 2, 3)], "cr_hold", face_to=T(2, 9, 0))
    wool_quad(xa, rx0, za, zb)
    wool_quad(rx1, xb, za, zb)
    wool_quad(rx0, rx1, za, rz0)
    wool_quad(rx0, rx1, rz1, zb)
    rim = [(rx0, rz0), (rx1, rz0), (rx1, rz1), (rx0, rz1)]
    cen = top_pt((rx0 + rx1) / 2, (rz0 + rz1) / 2, dp / 2)
    for i in range(4):
        (x0, z0), (x1, z1) = rim[i], rim[(i + 1) % 4]
        k.quad(top_pt(x0, z0, dp), top_pt(x1, z1, dp), top_pt(x1, z1), top_pt(x0, z0), {"band": "hold:felt", "us": 1.0}, face_to=cen, col=(0.75, 0.75, 0.8))
    k.quad(top_pt(rx0, rz1, dp), top_pt(rx1, rz1, dp), top_pt(rx1, rz0, dp), top_pt(rx0, rz0, dp), {"band": "hold:felt", "us": 1.0}, face_to=T(2, 9, 0))
    nrm = unit(v3(ya - yb_, xb - xa, 0.0))
    k.decal_named("hold:gilt_flakes", top_pt((rx0 + rx1) / 2, (rz0 + rz1) / 2, dp), nrm, (0, 0, 1), w=0.36, lift=0.004, col=(1, 1, 1, 0.8))
    # two webbing straps that held it down, cut and thrown back
    for zz, ln, sk in ((-0.17, 0.5, 0.05), (0.1, 0.36, -0.07)):
        # the half behind the space: thrown back up the slope, its cut end curling
        A = [top_pt(rx0 - 0.03, zz - 0.045, -0.012), top_pt(rx0 - ln, zz - 0.045 + sk, -0.012), top_pt(rx0 - ln - 0.1, zz - 0.03 + sk * 1.3, -0.06)]
        B = [top_pt(rx0 - 0.03, zz + 0.045, -0.012), top_pt(rx0 - ln, zz + 0.045 + sk, -0.012), top_pt(rx0 - ln - 0.1, zz + 0.06 + sk * 1.3, -0.06)]
        ribbon(A[::-1], B[::-1], "hold:strap", face_to=T(2, 9, zz))
        # the half in front: over the edge of the cradle, hanging down its face
        A = [top_pt(rx1 + 0.03, zz - 0.045, -0.012), top_pt(xb + 0.012, zz - 0.045 - sk, -0.012), T(xb + 0.014, yb_ - 0.22 - 0.1 * abs(sk) * 10, zz - 0.045 - sk)]
        B = [top_pt(rx1 + 0.03, zz + 0.045, -0.012), top_pt(xb + 0.012, zz + 0.045 - sk, -0.012), T(xb + 0.014, yb_ - 0.2 - 0.1 * abs(sk) * 10, zz + 0.045 - sk)]
        ribbon(A, B, "hold:strap", face_to=T(9, 3, zz))
    # ---- ash and gilt on the sill and the deck; the Order's seal, snapped in two
    k.decal_named("hold:ash_gilt_1", T(0.98, 0.16, -0.1), UP, (0, 0, 1), w=0.5, lift=0.004)
    k.decal_named("hold:ash_gilt_2", T(fx, 0.21, 0.1), UP, (1, 0, 0), h=0.13, lift=0.004)
    k.decal_named("hold:ash_gilt_1", T(1.85, 0.0, -0.25), UP, (0.3, 0, 1), w=1.0, lift=0.005)
    k.decal_named("hold:gilt_flakes", T(2.35, 0.0, 0.35), UP, (1, 0, 0), w=0.4, lift=0.005)
    k.decal_named("hold:gilt_flakes", T(1.6, 0.0, 0.55), UP, (0.5, 0, 1), w=0.3, lift=0.005, col=(1, 1, 1, 0.8))
    sv0, sv1 = k.band_v("od:discs")
    for (sx, sz, ang, tilt, half) in ((2.0, -0.6, 0.5, 0.0, 0), (2.5, -1.0, 2.3, 0.14, 1)):
        Bs = yaw_basis(ang) @ rot_x(tilt)
        sc = T(sx, 0.03 + 0.04 * (tilt > 0), sz)
        R, n = 0.2, 8
        ang0 = 0.0 if half == 0 else math.pi
        P, UVs = [sc + Bs @ v3(0, 0.02, 0)], [(0.09375, (sv0 + sv1) / 2)]
        for i in range(n + 1):
            a = ang0 + math.pi * i / n
            jag = 1.0
            P.append(sc + Bs @ v3(math.cos(a) * R * jag, 0.02, math.sin(a) * R * jag))
            UVs.append((0.09375 + 0.09375 * math.cos(a) * 0.98, (sv0 + sv1) / 2 + (sv1 - sv0) / 2 * math.sin(a) * 0.98))
        k.emit(P, UVs, [(0, i + 1, i + 2) for i in range(n)], "od_trim", face_to=sc + UP * 9)
        A = [p - Bs @ v3(0, 0.035, 0) for p in P[1:]] + [P[1] - Bs @ v3(0, 0.035, 0)]
        B = P[1:] + [P[1]]
        ribbon(A, B, "od:iron", face_away=sc)
    k.pipe([T(2.2, 0.03, -1.45), T(2.42, 0.03, -1.3), T(2.6, 0.09, -1.34)], r=0.022, band="od:iron_dark", n=4, bend=0.1, caps="od:iron_edge")   # the bar that was pressed into it


# ============================================================================ the emblem on the port wall
def build_emblem():
    """The Lit Door, two storeys tall, in relief on a slab; the Order has rolled white over all of it."""
    fr = PORT
    zc, ytop, s = -30.0, 9.05, 6.0 / 616.0
    WHT = {"mat": "od_whitewash", "vs": 0.5}

    def E(X, Y, d=0.0):
        return fr.P(zc - (X - 192.0) * s, ytop - Y * s, d)

    def A2(X, Y):
        return (zc - (X - 192.0) * s, ytop - Y * s)

    D0, D1 = 0.06, 0.13                                       # slab face, field face
    # slab: a plate with a steel frame, standing off the wall on its fixings
    a0, a1, y0, y1 = zc - 2.14, zc + 2.14, ytop - 6.22, ytop + 0.1
    ha = arch_pts(340.0, 241.4, 8)
    outline = [(192.0 + x, 261.4 - y) for x, y in ha] + [(362.0, 466.0), (192.0, 582.0), (22.0, 466.0)]
    # the slab's face around the shield, as strips between the slab edge and the outline
    ring = outline + [outline[0]]
    box_pts = []
    for X, Y in ring:
        ang = math.atan2(Y - 300.0, X - 192.0)
        dx, dy = math.cos(ang), math.sin(ang)
        tx = (230.0 if dx > 0 else -230.0) / dx if abs(dx) > 1e-6 else 1e9
        ty = ((626.0 - 300.0) if dy > 0 else (-10.0 - 300.0)) / dy if abs(dy) > 1e-6 else 1e9
        tt = min(tx, ty)
        box_pts.append((192.0 + dx * tt, 300.0 + dy * tt))
    for i in range(len(ring) - 1):
        P = [E(*ring[i], D0), E(*ring[i + 1], D0), E(*box_pts[i + 1], D0), E(*box_pts[i], D0)]
        k.plane(P, "od_whitewash", 0.5, face_to=np.mean(P, 0) + fr.n, col=(0.86, 0.86, 0.86))
    for (xa, ya, xb, yb, nx, ny) in ((-38, -10, 422, -10, 0, 1), (422, -10, 422, 626, -1, 0), (422, 626, -38, 626, 0, -1), (-38, 626, -38, -10, 1, 0)):
        k.quad(E(xa, ya, 0.0), E(xb, yb, 0.0), E(xb, yb, D0), E(xa, ya, D0), "steel_dark", face_to=E((xa + xb) / 2 - nx * 400, (ya + yb) / 2 - ny * 400, D0 / 2))
    # the shield: field, edge and border moulding
    P = [E(X, Y, D1) for X, Y in outline] + [E(192.0, 300.0, D1)]
    n = len(outline)
    # the field is cut round the doorway: fan from the door head centre is not star-shaped, so build it in rings
    door = [(192.0 - 58.0, 410.0), (192.0 - 58.0, 260.0)] + [(192.0 + x, 260.0 - y) for x, y in arch_pts(116.0, 96.0, 6)[1:-1]] + [(192.0 + 58.0, 260.0), (192.0 + 58.0, 410.0)]
    # upper field: between the door outline (jambs + head) and the shield's head + sides, matched by angle from (192, 330)
    def ray_hit(poly, ang, origin=(192.0, 330.0), closed=True):
        ox, oy = origin
        dx, dy = math.cos(ang), math.sin(ang)
        best = None
        pts = poly + ([poly[0]] if closed else [])
        for (x0, y0_), (x1, y1_) in zip(pts[:-1], pts[1:]):
            ex, ey = x1 - x0, y1_ - y0_
            den = dx * ey - dy * ex
            if abs(den) < 1e-9:
                continue
            t = ((x0 - ox) * ey - (y0_ - oy) * ex) / den
            u = ((x0 - ox) * dy - (y0_ - oy) * dx) / den
            if t > 1e-6 and -1e-6 <= u <= 1 + 1e-6 and (best is None or t < best):
                best = t
        return (ox + dx * best, oy + dy * best) if best is not None else None
    door_closed = door + [(192.0 + 58.0, 410.0), (192.0 - 58.0, 410.0)]
    angs = [math.radians(a) for a in np.linspace(0.0, 360.0, 49)]
    inner = [ray_hit(door_closed[:-2] + [(250.0, 410.0)], a) for a in angs]
    outer = [ray_hit(outline, a) for a in angs]
    for i in range(len(angs) - 1):
        if None in (inner[i], inner[i + 1], outer[i], outer[i + 1]):
            continue
        Pq = [E(*inner[i], D1), E(*inner[i + 1], D1), E(*outer[i + 1], D1), E(*outer[i], D1)]
        k.plane(Pq, "od_whitewash", 0.5, face_to=np.mean(Pq, 0) + fr.n, col=(1.0, 0.95, 0.93))
    A = [E(X, Y, D0) for X, Y in ring]
    B = [E(X, Y, D1) for X, Y in ring]
    ribbon(A, B, {"band": "od:white"}, face_away=E(192, 300, 0.0))
    sweep_on([E(X, Y, D1) for X, Y in ring], [(0.0, 0.07), (0.035, 0.085), (0.035, 0.15), (0.0, 0.17)], [{"band": "od:white"}, {"band": "od:glaze"}, {"band": "od:white"}],
             fr.n, E(192, 300, D1), closed=False)
    # the doorway: sunk, with a moulded frame
    DD = 0.03
    Pd = [E(X, Y, DD) for X, Y in door] + [E(192.0, 300.0, DD)]
    k.emit(Pd, k.tile_uv(np.array(Pd), fr.n, 0.5), [(i, i + 1, len(door)) for i in range(len(door) - 1)] + [(len(door) - 1, 0, len(door))], "od_whitewash",
           face_to=Pd[-1] + fr.n, col=(1.0, 1.0, 0.98))
    ribbon([E(X, Y, DD) for X, Y in door], [E(X, Y, D1) for X, Y in door], {"band": "od:white"}, face_to=E(192, 300, D1))
    sweep_on([E(X, Y, D1) for X, Y in door], [(0.0, 0.0), (0.05, 0.0), (0.05, 0.09), (0.0, 0.11)], [{"band": "od:white"}, {"band": "od:glaze"}, {"band": "od:white"}],
             fr.n, E(192, -900, D1))
    k.quad(E(134, 410, DD), E(250, 410, DD), E(250, 410, D1), E(134, 410, D1), "od:white", face_to=E(192, 300, D1))
    # raised parts: the leaves swung wide, plinth blocks, keystone lozenge, rays under the threshold, radiance over the head
    def raised(pts, h, col=(1.0, 0.97, 0.88)):
        top = [E(X, Y, D1 + h) for X, Y in pts]
        k.plane(top, "od_whitewash", 0.5, face_to=np.mean(top, 0) + fr.n, col=col)
        base = [E(X, Y, D1) for X, Y in pts]
        ribbon(base + [base[0]], top + [top[0]], {"band": "od:white"}, face_away=np.mean(base, 0))
    for sg in (-1.0, 1.0):
        raised([(192 + sg * 72, 268), (192 + sg * 72, 410), (192 + sg * 122, 438), (192 + sg * 122, 290)][::int(sg)], 0.05)
        raised([(192 + sg * 80, 286), (192 + sg * 80, 400), (192 + sg * 114, 419), (192 + sg * 114, 304)][::int(sg)], 0.085)
        raised([(192 + sg * 52.5, 407), (192 + sg * 52.5, 421), (192 + sg * 74.5, 421), (192 + sg * 74.5, 407)][::int(sg)], 0.1)
    raised([(192, 72 - 17.7), (192 - 11, 72), (192, 72 + 17.7), (192 + 11, 72)], 0.05, (1.0, 1.0, 0.96))
    inset = [(192.0 + (X - 192.0) * 0.86, 300.0 + (Y - 300.0) * 0.9) for X, Y in outline]
    for deg in (-30.0, -15.0, 0.0, 15.0, 30.0):
        pts = []
        for dd in (deg - 4.3, deg + 4.3):
            a = math.radians(90.0 - dd)                       # measured from straight down, in picture coordinates (Y down)
            dx, dy = math.cos(a), math.sin(a)
            t0 = (424.0 - 318.0) / dy
            hit = ray_hit(inset, math.atan2(dy, dx), origin=(192.0, 318.0))
            pts.append(((192.0 + dx * t0, 424.0), hit))
        (p0, h0), (p1, h1) = pts
        if h0 is None or h1 is None:
            continue
        raised([p0, h0, h1, p1], 0.035, (1.0, 1.0, 0.97))
    door_head = [(192.0 + x, 260.0 - y) for x, y in arch_pts(116.0, 96.0, 10)]
    for i, deg in enumerate((-62.0, -41.0, -20.5, 0.0, 20.5, 41.0, 62.0)):
        a = math.radians(deg)
        dx, dy = math.sin(a), -math.cos(a)
        hit = ray_hit(door_head, math.atan2(dy, dx), origin=(192.0, 260.0), closed=False)
        if hit is None:
            continue
        t0 = math.hypot(hit[0] - 192.0, hit[1] - 260.0) + 30.0
        ln = 46.0 if i % 2 else 30.0
        px_, py_ = -dy, dx
        b0 = (192.0 + dx * t0, 260.0 + dy * t0)
        tip = (192.0 + dx * (t0 + ln), 260.0 + dy * (t0 + ln))
        raised([(b0[0] - px_ * 6.0, b0[1] - py_ * 6.0), (b0[0] + px_ * 6.0, b0[1] + py_ * 6.0), tip], 0.03)
    # the white ran: drips below the slab, and the roller went over the edge here and there
    band_rect(fr, a0 + 0.2, a1 - 0.2, y0 - 0.375, y0, "od:whitewash_edge", d=0.012, v=(0.42, 1.0))
    k.decal_named("paintout_1", fr.P(zc - 2.5, 5.4, 0.0), fr.n, UP, w=1.6, lift=0.006)
    k.decal_named("paintout_2", fr.P(zc + 2.45, 7.2, 0.0), fr.n, UP, w=0.9, lift=0.006)



# ============================================================================ build
def build_all():
    build_floor()
    build_walls()
    build_lunettes()
    build_vaults()
    build_frames()
    build_star_wall()
    build_gantry()
    build_arcade()
    build_stairs()
    build_stacks()
    build_small()
    build_crane()
    build_open_crate()
    build_emblem()
    build_painters()
    build_deck_gear()
    build_decals()
    build_fx()
    lights()


# ============================================================================ lamps (every light hangs from or sits in a fitting)
def frame_basis(fr):
    return np.stack([fr.u, UP, fr.n], 1)


def bracket_lamp(fr, a, y, color, reach=0.45, power=55.0, d0=0.0):
    """Wall lamp on a scrolled brass arm, a small hanging lantern."""
    p0 = fr.P(a, y, d0 + 0.02)
    tip = fr.P(a, y + 0.28, d0 + reach)
    k.pipe([p0, fr.P(a, y, d0 + reach * 0.55), fr.P(a, y + 0.28, d0 + reach * 0.8), tip], r=0.028, band="brass", n=6, bend=0.14)
    lathe(p0 - fr.n * 0.02, [(0.11, 0.0), (0.11, 0.03), (0.06, 0.06), (0.0, 0.06)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=8, axis=fr.n, ref=(0, 1, 0))
    c = tip - UP * 0.34
    lathe(c, [(0.02, 0.36), (0.13, 0.26), (0.15, 0.22)], [{"band": "brass"}, {"band": "rib_brass"}], n=6)
    glow_lathe(c, [(0.1, 0.0), (0.14, 0.06), (0.14, 0.22)], color, n=6)
    lathe(c, [(0.0, -0.12), (0.04, -0.08), (0.1, -0.02), (0.1, 0.0)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=6)
    k.light(c + UP * 0.08 + fr.n * 0.05, color=lc(color), energy=power, size=0.16)
    k.anchor("halo", c + UP * 0.1, fr.n, color=list(color), size=0.9)


def bulkhead(fr, a, y, color, power, w=0.36, h=0.2, d0=0.0, lit=True):
    """Caged bulkhead lamp: backplate, glass, guard bars."""
    Bm = frame_basis(fr)
    c = fr.P(a, y, d0)
    k.box(c + fr.n * 0.03, (w + 0.12, h + 0.12, 0.06), "steel_dark", basis=Bm, skip=("-z",), bevel=0.012)
    if lit:
        glow_box(c + fr.n * 0.1, (w, h, 0.08), color, 1.0, skip=("-z",), basis=Bm)
    else:
        k.box(c + fr.n * 0.1, (w, h, 0.08), "recess", basis=Bm, skip=("-z",))
    for dx in (-w / 3, 0.0, w / 3):
        k.box(c + fr.u * dx + fr.n * 0.15, (0.018, h + 0.08, 0.018), "steel_bare", basis=Bm, skip=("-z",))
    k.box(c + fr.n * 0.15, (w + 0.08, 0.018, 0.018), "steel_bare", basis=Bm, skip=("-z",))
    if lit:
        k.light(c + fr.n * 0.32, color=lc(color), energy=power, size=0.14)
        k.anchor("halo", c + fr.n * 0.16, fr.n, color=list(color), size=1.0)


def flood(pos, aim, color, power, spot=70.0, hang=0.2, lit=True, halo=1.5):
    """Flood lamp on a drop rod: yoke, drum head, lens. The baked light is a spot along its axis."""
    pos, aim = v3(pos), v3(aim)
    ax = unit(aim - pos)
    side = unit(np.cross(ax, UP))
    k.pipe([pos + UP * hang, pos + UP * 0.2], r=0.022, band="pipe_iron", n=5, caps=None)
    Bm = np.stack([side, UP, np.cross(side, UP)], 1)
    k.box(pos + UP * 0.2, (0.4, 0.03, 0.05), "steel_dark", basis=Bm)
    for sd in (-1, 1):
        k.box(pos + side * sd * 0.19 + UP * 0.1, (0.025, 0.22, 0.05), "steel_dark", basis=Bm)
    lathe(pos, [(0.07, -0.2), (0.14, -0.15), (0.17, 0.0), (0.17, 0.09), (0.155, 0.1)], [{"band": "steel_dark"}, {"band": "steel"}, {"band": "hazard", "v": (0.0, 0.5)}, {"band": "steel_bare"}], n=8, axis=ax)
    lathe(pos, [(0.0, -0.2), (0.07, -0.2)], [{"band": "steel_dark"}], n=8, axis=ax)
    if lit:
        glow_lathe(pos, [(0.155, 0.1), (0.1, 0.125), (0.0, 0.135)], color, n=8, axis=ax)
        k.light(pos + ax * 0.3, color=lc(color), energy=power, size=0.1, kind="spot", direction=ax, spot=spot, blend=0.55)
        k.anchor("halo", pos + ax * 0.16, ax, color=list(color), size=halo, cone=0.5)
    else:
        lathe(pos, [(0.155, 0.1), (0.0, 0.11)], [{"band": "recess"}], n=8, axis=ax)


def pendant(x, z, y_top, y_lamp, color, power, scale=1.0):
    """Pendant lantern on a chain: brass roof, six-sided glass, brass foot."""
    sc = scale
    k.pipe([(x, y_top, z), (x, y_lamp + 0.62 * sc, z)], r=0.022, band="chain", n=5, caps=None)
    lathe((x, y_lamp, z), [(0.03 * sc, 0.62 * sc), (0.07 * sc, 0.56 * sc), (0.3 * sc, 0.4 * sc), (0.33 * sc, 0.34 * sc), (0.27 * sc, 0.32 * sc)],
          [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}, {"band": "steel_dark"}], n=6)
    glow_lathe((x, y_lamp, z), [(0.2 * sc, -0.12 * sc), (0.27 * sc, 0.0), (0.27 * sc, 0.32 * sc)], color, n=6)
    lathe((x, y_lamp, z), [(0.0, -0.34 * sc), (0.05 * sc, -0.3 * sc), (0.08 * sc, -0.2 * sc), (0.22 * sc, -0.14 * sc), (0.22 * sc, -0.1 * sc)],
          [{"band": "brass"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=6)
    for i in range(6):
        a = math.pi / 6 + i * math.pi / 3
        box((x + math.cos(a) * 0.285 * sc, y_lamp + 0.11 * sc, z + math.sin(a) * 0.285 * sc), (0.03 * sc, 0.46 * sc, 0.03 * sc), "brass", skip=("+y", "-y"))
    k.light((x, y_lamp + 0.1 * sc, z), color=lc(color), energy=power, size=0.3 * sc)
    k.anchor("halo", (x, y_lamp + 0.1 * sc, z), (0, -1, 0), color=list(color), size=1.7 * sc)


def strip_light(fr, a0, a1, y, color, power=45.0, d=0.07, aim_down=0.5):
    """Service strip light on a wall: a lamp strip in a shallow steel tray."""
    band_rect(fr, a0, a1, y - 0.0625, y + 0.0625, "lampstrip", d=d, col=tuple(color) + (1.0,))
    lip(fr, a0, a1, y + 0.0625, 0.0, d, "steel_dark", up=True)
    lip(fr, a0, a1, y - 0.0625, 0.0, d, "steel_dark", up=False)
    for e, sd in ((a0, -1), (a1, 1)):
        cheek(fr, e, y - 0.0625, y + 0.0625, 0.0, d, sd)
    k.light(fr.P((a0 + a1) / 2, y - 0.05, 0.35), color=lc(color), energy=power, kind="area", size=min(a1 - a0, 3.0), direction=fr.n + v3(0, -aim_down, 0), spot=160.0)
    k.anchor("halo", fr.P((a0 + a1) / 2, y, d + 0.05), fr.n, color=list(color), size=1.3)


def lights():
    L = k.light
    # ---- KEY: the work lamp. One hard white pool on the opened crate and the deck in front of it.
    wl = RED if ALARM else WHITE
    L(LAMP + UP * 0.05, color=(1.0, 0.22, 0.12) if ALARM else (1.0, 0.94, 0.8), energy=360.0 if not ALARM else 200.0, size=0.07, kind="spot", direction=(-0.22, -1, 0.02), spot=118.0, blend=0.3)
    # the pool on the deck throws light back into the crate: without it the packing above knee height is a black hole
    L((-21.55, -5.2, -30.0), color=(1.0, 0.3, 0.18) if ALARM else (1.0, 0.9, 0.74), energy=46.0 if not ALARM else 20.0, size=0.9, kind="point")
    # ---- cold lamp strips on the girders wash the vaults (red under the alarm)
    for z in FRAMES:
        for sz in (-1, 1):
            for x in (-28.0, -21.0, -14.0):
                L((x, 4.4, z + sz * 0.6), color=lc(SHIP_COLD), energy=105.0 if not ALARM else 80.0, kind="area", size=3.0, direction=(0, 0.7, sz), spot=160.0)
            for x in (-26.0, -18.5):                          # ...and down into the pit: the cold fill on decks and stack tops
                L((x, 3.7, z + sz * 0.75), color=lc(SHIP_COLD), energy=26.0 if not ALARM else 40.0, kind="area", size=4.0, direction=(0, -1, sz * 0.35), spot=150.0)
    # ---- two lanterns under the middle vault: the crane, the top of its load, the stack tops
    for z in (-27.2, -32.8):
        pendant(-21.0, z, vault_y(z) - 0.3, 6.3, SHIP_COLD if ALARM else (0.80, 0.88, 1.0), 650.0 if not ALARM else 330.0, 1.3)
    # ---- floods under the crane runways: warm on the white wall and its alcove, pale on the steps and the load
    lit = True
    EMER = (1.0, 0.26, 0.13)                                  # under the alarm the floods burn on the emergency circuit: red, a third as bright
    WW = (1.0, 0.80, 0.56)
    for pos, aim, col, pw, sp in (((-27.3, 3.2, -36.7), (-29.6, -1.6, -40.2), WW, 900.0, 75.0),
                                  ((-27.3, 3.2, -34.0), (-29.6, -3.6, -35.4), WW, 800.0, 70.0),
                                  ((-27.3, 3.2, -30.0), (-30.4, -4.8, -30.0), (1.0, 0.84, 0.62), 950.0, 66.0),
                                  ((-27.3, 3.2, -24.4), (-29.6, -1.6, -24.0), WW, 900.0, 75.0),
                                  ((-17.3, 3.2, -35.2), (-17.6, 0.7, -38.2), PALE, 520.0, 74.0),
                                  ((-17.3, 3.2, -31.4), (-17.2, -3.6, -35.6), PALE, 1100.0, 80.0),      # the faces of the step row, seen from the arena
                                  ((-27.3, 3.2, -32.2), (-22.6, -4.7, -35.6), PALE, 1300.0, 70.0),
                                  ((-27.3, 3.2, -35.4), (-23.0, -2.1, -38.2), PALE, 620.0, 80.0),       # the white face above step 2
                                  ((-27.3, 3.2, -36.9), (-23.4, -3.3, -36.9), PALE, 900.0, 66.0),       # the door ends of the step row (the risers)
                                  ((-17.3, 3.2, -36.4), (-23.3, -4.6, -33.0), PALE, 800.0, 50.0),       # the two ends of the opened crate
                                  ((-17.3, 3.2, -23.6), (-23.3, -4.6, -27.0), PALE, 800.0, 50.0),
                                  ((-17.3, 3.2, -21.4), (-19.0, -4.4, -19.6), PALE, 700.0, 95.0),
                                  ((-17.3, 3.2, -27.0), (-22.0, 0.3, -29.6), PALE, 1000.0, 48.0),
                                  ((-17.3, 3.2, -33.0), (-22.0, 0.3, -30.4), PALE, 1000.0, 48.0),
                                  ((-17.3, 3.2, -26.0), (-20.4, -4.6, -24.4), WW, 700.0, 70.0)):
        flood(pos, aim, EMER if ALARM else col, pw * (0.34 if ALARM else 1.0), sp, hang=0.23, lit=lit)
    # ---- the emblem's own floods, still lit: two on outriggers of the port runway square on to it, two raking up from its foot
    for dz in (-2.2, 2.2):
        box((-27.75, 3.33, -30.0 + dz), (0.6, 0.06, 0.1), "steel_dark", skip=("+x",))
        flood((-28.05, 3.1, -30.0 + dz), (X0, 6.3, -30.0 + dz * 0.25), EMER if ALARM else (1.0, 0.93, 0.8), 620.0 * (0.4 if ALARM else 1.0), 80.0, hang=0.23, lit=lit, halo=1.2)
    for dz in (-1.25, 1.25):
        box((X0 + 0.2, 2.5, -30.0 + dz), (0.4, 0.06, 0.12), "steel_dark", skip=("-x",))
        flood((X0 + 0.42, 2.72, -30.0 + dz), (X0 + 0.1, 6.4, -30.0 + dz * 0.6), EMER if ALARM else (1.0, 0.9, 0.74), 300.0 * (0.4 if ALARM else 1.0), 95.0, hang=-0.0, lit=lit, halo=1.2)
    # ---- warm amber bulkhead lamps under the gantry, one to an arcade bay (seen through the arches)
    for z in (-38.0, -34.0, -29.6, -26.0, -21.2):
        bulkhead(STAR, z, -2.3, SHIP_AMBER if ALARM else (1.0, 0.66, 0.36), 230.0 if not ALARM else 150.0, d0=0.03)
    bulkhead(Fr((GX, 0, 0), (0, 0, 1), (1, 0, 0)), -16.5, -2.6, SHIP_AMBER if ALARM else WARM, 60.0)
    # ---- the hatch (DL2): cold lamps on the pilasters either side (they stay cold under the alarm: the way out)
    for z in (-35.0, -25.0):
        bracket_lamp(STAR, z, 2.5, COLD, reach=0.45, power=150.0, d0=0.6)
    for z in (-41.0, -20.0):
        bracket_lamp(STAR, z, 2.5, SHIP_COLD, reach=0.45, power=190.0 if not ALARM else 60.0, d0=0.6)
    # a pale lamp between the niches by the step-off: the sealed crate end you read at arm's length, the way down
    bracket_lamp(STAR, -38.0, 2.6, SHIP_PALE, reach=0.5, power=260.0 if not ALARM else 90.0)
    # ---- DL3 forecourt: pale lamps either side of the door
    for x in (-25.3, -16.7):
        bracket_lamp(FWD, x, -2.7, COLD if ALARM else PALE, reach=0.5, power=130.0)       # (the ways out stay cold under the alarm)
    pendant(-21.0, -44.0, vault_y(-44.0) - 0.3, 0.3, SHIP_PALE, 700.0 if not ALARM else 300.0, 1.2)
    # ---- the stairs and the aft lane: cold strips stepping up the aft wall, a lantern from the girder over the lane
    for x in (-23.0, -20.0, -17.0):
        strip_light(AFT, x - 0.9, x + 0.9, ramp_y(x) + 2.3, COLD, power=170.0)
    bracket_lamp(AFT, -28.6, -3.0, COLD, reach=0.5, power=170.0)                       # the foot of the stairs
    strip_light(AFT, -13.3, -10.7, 2.7, COLD, power=190.0)                             # the head of the stairs, on the gantry
    pendant(-22.5, -19.6, 3.73, -0.1, SHIP_COLD, 800.0 if not ALARM else 260.0, 1.1)
    # ---- the alcove: a warm trough light over the sentry's stencil
    strip_light(PORT, -31.4, -28.6, -1.55, SHIP_PALE if ALARM else (1.0, 0.82, 0.58), power=90.0, d=0.08, aim_down=1.2)


# ============================================================================ floor fittings, decals and wear
def build_deck_gear():
    y = PIT + 0.004
    up = v3(-21, 50, -30)
    # lashing rails let into the deck along the feet of the stacks (amber marker lamps every 2 m)
    def lash_x(x0, x1, z, u0=0.0):                            # runs along x, 0.25 wide, centred on z
        k.quad((x0, y, z + 0.125), (x1, y, z + 0.125), (x1, y, z - 0.125), (x0, y, z - 0.125), "hold:lash", u0=u0, face_to=up)

    def lash_z(z0, z1, x, u0=0.0):
        k.quad((x - 0.125, y, z0), (x - 0.125, y, z1), (x + 0.125, y, z1), (x + 0.125, y, z0), "hold:lash", u0=u0, face_to=up)

    lash_z(-43.6, -33.2, -29.15, 0.1)
    lash_z(-26.8, -24.6, -29.15, 0.35)
    lash_x(-24.8, -14.2, -35.35, 0.05)
    lash_x(-25.8, -21.5, -24.65, 0.2)
    lash_x(-19.7, -14.2, -24.65, 0.45)
    lash_x(-25.8, -14.2, -41.05, 0.3)
    lash_x(-29.2, -25.2, -21.55, 0.15)
    # the crane's set-down zone round the opened crate: a hazard outline on the deck
    xa, xb, za, zb, w = -25.5, -21.1, -34.0, -26.0, 0.25
    for (p0, p1, p2, p3) in (((xa, y, za + w), (xb, y, za + w), (xb, y, za), (xa, y, za)), ((xa, y, zb), (xb, y, zb), (xb, y, zb - w), (xa, y, zb - w)),
                             ((xa, y, za + w), (xa, y, zb - w), (xa + w, y, zb - w), (xa + w, y, za + w)), ((xb - w, y, za + w), (xb - w, y, zb - w), (xb, y, zb - w), (xb, y, za + w))):
        k.quad(p0, p1, p2, p3, "hazard", face_to=up, col=(0.8, 0.8, 0.8, 1.0))
    # kerb strip at the foot of DL3, guide strip into the forecourt
    strip_up(-24.0, -18.0, -43.08, -42.92, PIT + 0.006, SHIP_COLD, 0.5)
    k.quad((-24.0, y, -45.0), (-18.0, y, -45.0), (-18.0, y, -45.25), (-24.0, y, -45.25), "tread", face_to=up)


def build_decals():
    D = k.decal_named
    Y = PIT
    # ---- lettering
    D("hold:sentry_standby", PORT.P(-30.0, -2.25, 0.03), PORT.n, UP, w=1.8, lift=0.006)
    D("hold:hold_02", PORT.P(-40.8, 2.75, 0.0), PORT.n, UP, w=2.6, lift=0.006, col=(1, 1, 1, 0.85))
    D("hold:hold_02", FWD.P(-13.0, 1.9, 0.0), FWD.n, UP, w=2.2, lift=0.006, col=(1, 1, 1, 0.85))
    D("hold:undercroft", FWD.P(-21.0, 0.62, 0.0), FWD.n, UP, w=2.3, lift=0.006)
    D("hold:nave", STAR.P(-30.0, 6.75, 0.0), STAR.n, UP, w=1.5, lift=0.006)
    D("hold:mind_drop", (-13.45, 0.0, -30.0), UP, (-1, 0, 0), w=1.9, lift=0.005)
    D("hold:mind_drop", (-13.45, 0.0, -36.9), UP, (-1, 0, 0), w=1.5, lift=0.005, col=(1, 1, 1, 0.8))
    D("stencil_keep_clear_y", (-20.4, Y, -32.9), UP, (-1, 0, 0), w=2.2, lift=0.005, col=(1, 1, 1, 0.75))
    D("arrow_y", (-27.6, Y, -19.8), UP, (0, 0, -1), w=1.2, lift=0.005, col=(1, 1, 1, 0.8))            # to the stairs
    D("arrow_y", (-12.0, Y, -27.0), UP, (-1, 0, 0), w=1.1, lift=0.005, col=(1, 1, 1, 0.7))
    D("arrow_w", (-21.0, Y, -41.9), UP, (-1, 0, 0), w=1.2, lift=0.005, col=(1, 1, 1, 0.7))            # to the undercroft
    D("chevrons", (-12.0, 0.0, -41.6), UP, (0, 0, 1), w=2.4, lift=0.005)
    # ---- the Order's hand: paint over the Crusaders' markings, their text on the plain steel
    D("paintout_1", FWD.P(-28.6, -2.6, 0.03), FWD.n, UP, w=2.0, lift=0.006)
    D("order_text_1", FWD.P(-28.6, -2.6, 0.03), FWD.n, UP, w=1.25, lift=0.012)
    D("paintout_2", AFT.P(-27.3, -2.9, 0.03), AFT.n, UP, w=1.1, lift=0.006)
    D("order_text_3", STAR.P(-44.2, 2.0, -0.245), STAR.n, UP, h=1.0, lift=0.006)
    D("hold:spatter_white", (-31.2, Y, -30.9), UP, (0, 0, 1), w=1.1, lift=0.005)
    D("hold:spatter_white", (-13.4, 0.0, -39.4), UP, (1, 0, 0), w=0.8, lift=0.005, col=(1, 1, 1, 0.8))
    D("hold:spatter_white", (-28.6, Y, -40.4), UP, (1, 0, 0.3), w=1.0, lift=0.005, col=(1, 1, 1, 0.8))
    # ---- wear on the decks
    for nm, x, z, w, a, al in (("scuff_1", -18.4, -30.2, 2.4, 0.3, 1.0), ("scuff_2", -15.6, -28.6, 2.0, 1.2, 0.9), ("oil_1", -26.9, -33.6, 1.6, 0.0, 1.0), ("oil_3", -19.2, -26.2, 2.0, 2.0, 0.9),
                               ("scuff_1", -27.6, -40.0, 2.2, 1.5, 0.9), ("oil_2", -21.6, -43.8, 1.2, 0.4, 1.0), ("scuff_2", -27.2, -19.6, 1.8, 0.2, 0.9), ("oil_1", -22.0, -19.9, 1.5, 1.0, 0.8),
                               ("scuff_1", -11.7, -33.0, 2.2, 1.57, 0.8), ("oil_3", -11.8, -24.0, 1.6, 0.6, 0.9), ("scuff_2", -16.2, -43.6, 1.8, 0.1, 0.8), ("oil_2", -27.4, -28.2, 1.2, 2.5, 0.9)):
        D(nm, (x, Y, z), UP, (math.cos(a), 0, math.sin(a)), w=w, lift=0.005, col=(1, 1, 1, al))
    for nm, x, z, w, a in (("scuff_1", -12.2, -30.0, 2.2, 0.1), ("scuff_2", -12.4, -36.8, 1.8, 1.57), ("scuff_1", -12.0, -20.5, 2.0, 1.5), ("oil_2", -11.2, -38.9, 0.9, 0.3)):
        D(nm, (x, 0.0, z), UP, (math.cos(a), 0, math.sin(a)), w=w, lift=0.005, col=(1, 1, 1, 0.8))
    D("scuff_1", (-17.2, -0.8 - 0.03, -36.9), UP, (1, 0, 0), w=2.2, lift=0.012)
    D("scuff_2", (-22.4, -3.4 - 0.03, -36.9), UP, (1, 0, 0), w=1.8, lift=0.012)
    # ---- leaks and rust on the walls, dust at their feet
    for fr, a, yy, h in ((PORT, -45.4, 2.6, 2.0), (PORT, -38.6, 3.0, 1.2), (PORT, -22.6, 3.0, 1.2), (PORT, -17.0, 2.2, 2.2), (FWD, -29.6, 2.6, 2.0), (FWD, -16.6, 2.5, 2.0), (FWD, -11.6, 2.4, 2.2),
                         (AFT, -28.0, 2.5, 2.0), (AFT, -18.4, 2.5, 2.0), (AFT, -12.0, 2.5, 2.0), (STAR, -45.8, -1.0, 2.0)):
        D("leak_%d" % (1 + int(rng.integers(4))), fr.P(a, yy, 0.0), fr.n, UP, h=h, lift=0.006, col=(1, 1, 1, 0.7))
    for z in (-39.6, -33.2, -27.8, -22.4):
        D("leak_%d" % (1 + int(rng.integers(4))), STAR.P(z, -2.6, 0.03), STAR.n, UP, h=2.2, lift=0.006, col=(1, 1, 1, 0.75))
    D("rust_2", STAR.P(-36.0, -4.6, 0.1), STAR.n, UP, w=1.0, lift=0.006)
    D("rust_1", FWD.P(-30.4, -4.9, 0.03), FWD.n, UP, w=1.1, lift=0.006)
    D("rust_3", AFT.P(-26.4, -4.8, 0.03), AFT.n, UP, w=1.0, lift=0.006)
    D("dust_edge", FWD.P(-28.0, Y + 0.75, 0.085), FWD.n, UP, w=2.0, lift=0.004, col=(1, 1, 1, 0.6))
    D("dust_edge", PORT.P(-30.0, Y + 0.75, 0.085), PORT.n, UP, w=2.0, lift=0.004, col=(1, 1, 1, 0.6))
    # ---- handlers' marks
    D("hold:chalk_1", (-17.6, -1.6, -35.6 - INS + 0.064), (0, 0, 1), UP, w=0.5, lift=0.02)
    D("hold:chalk_2", (-24.2, -4.9, -24.4 + INS - 0.064), (0, 0, -1), UP, w=0.42, lift=0.02)
    D("tally_marks", Fr((0, 0, -17.8), (1, 0, 0), (0, 0, -1)).P(-21.2, -4.4, 0.0), (0, 0, -1), UP, w=0.36, lift=0.006)
    D("handprint_soot", Fr((GX, 0, 0), (0, 0, 1), (-1, 0, 0)).P(-28.0, -4.5, 0.0), (-1, 0, 0), UP, w=0.2, lift=0.006)
    if ALARM:
        for x, z, w in ((-16.0, -33.4, 3.4), (-20.6, -27.6, 3.0), (-27.6, -42.6, 3.0), (-18.6, -30.2, 2.4)):
            D("scorch_1", (x, Y, z), UP, (0, 0, 1), w=w, lift=0.007)
        D("scorch_3", PORT.P(-41.0, -3.2, 0.0) + v3(2.64, 0, 0), (1, 0, 0), UP, w=1.8, lift=0.006)
        D("scorch_2", (FALLEN[0], PIT + 2.6, FALLEN[2]), UP, (1, 0, 0), w=1.6, lift=0.006)


# ============================================================================ effects (anchors only; scripts/art/fx2.gd draws them)
def build_fx():
    A = k.anchor
    lamp_c = [1.0, 0.94, 0.8] if not ALARM else [1.0, 0.3, 0.2]
    # the work lamp's cone, with dust in it
    # (the shaft and the bloom of the work lamp are the scripted WorkLamp node's; the art adds only the dust in the cone)
    A("dust", LAMP + v3(-0.3, -1.7, 0.0), (0, 1, 0), size=[3.2, 2.8, 3.2], color=lamp_c, count=46, energy=1.2)
    A("dust", (-21.0, 2.2, -30.0), (0, 1, 0), size=[12.0, 5.0, 9.0], color=[0.62, 0.78, 1.0] if not ALARM else [1.0, 0.4, 0.25], count=40)
    A("dust", (-12.0, -3.4, -30.0), (0, 1, 0), size=[3.0, 4.0, 16.0], color=[1.0, 0.7, 0.4] if not ALARM else [1.0, 0.3, 0.2], count=24)
    # real-time lamps for moving things (the arm cannon, enemies): at most four
    if not ALARM:
        A("lamp", LAMP + v3(-0.2, -0.4, 0), color=[1.0, 0.94, 0.8], energy=2.6, range=11.0)
        A("lamp", (-20.0, 5.4, -30.0), color=[0.72, 0.84, 1.0], energy=1.5, range=27.0)
        A("lamp", (-11.8, -2.6, -30.0), color=[1.0, 0.62, 0.3], energy=1.0, range=10.0)
    else:
        A("lamp", LAMP + v3(-0.2, -0.4, 0), color=[1.0, 0.3, 0.2], energy=1.6, range=9.0)
        A("lamp", (-20.0, 5.4, -30.0), color=[1.0, 0.28, 0.16], energy=1.3, range=27.0)
    # small lives
    A("blink", (-22.47, 2.62, -29.4), (1, 0, 0), color=[0.3, 1.0, 0.6] if not ALARM else [1.0, 0.2, 0.1], size=0.1, period=2.7, duty=0.5)
    A("steam", (-10.3, -1.0, -33.2), (-0.5, -1, 0.1), length=1.1, period=6.5, color=[0.8, 0.85, 0.95])
    A("drip", (-10.62, -0.9, -24.6), (0, -1, 0), fall=5.0)
    for z in (-38.0, -22.5):                                  # extractor fans in the port lunettes either side of the emblem
        fc = v3(X0, 5.75, z)
        lathe(fc, [(0.92, 0.0), (0.92, 0.1), (0.8, 0.17), (0.74, 0.17), (0.74, 0.02), (0.0, 0.02)],
              [{"band": "steel_dark"}, {"band": "rivet_strip", "v": (0.0, 0.5)}, {"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "recess"}], n=16, axis=(1, 0, 0), ref=(0, 1, 0))
        for ang in (0.0, math.pi / 2):                        # guard bars and the hub in front of the blades
            Bg = np.stack([v3(0, math.cos(ang), math.sin(ang)), v3(0, -math.sin(ang), math.cos(ang)), v3(1, 0, 0)], 1)
            k.box(fc + v3(0.16, 0, 0), (1.5, 0.035, 0.03), "steel_bare", basis=Bg, skip=("-z",))
        lathe(fc + v3(0.13, 0, 0), [(0.14, 0.0), (0.14, 0.05), (0.08, 0.08), (0.0, 0.08)], [{"band": "steel_dark"}, {"band": "brass"}, {"band": "brass"}], n=8, axis=(1, 0, 0), ref=(0, 1, 0))
        A("fan", (X0 + 0.07, 5.75, z), (1, 0, 0), radius=0.68, rpm=28.0 if not ALARM else 120.0)
    if ALARM:
        for i, (p, sz) in enumerate((((-16.0, PIT, -33.4), 1.5), ((-20.6, PIT, -27.6), 1.2), ((-27.6, PIT, -42.6), 1.1))):
            A("fire", (p[0], p[1] + 0.1, p[2]), (0, 1, 0), size=sz, light=(i == 0))        # (one real-time fire light: three with the two lamps)
            A("smoke", (p[0], p[1] + 1.6, p[2]), (0, 1, 0), size=2.2 * sz, rise=1.0, glow=0.25)
            A("sparks", (p[0] + 0.4, p[1] + 0.6, p[2] - 0.3), (0, 1, 0), period=1.3 + 0.5 * i)
            k.light((p[0], p[1] + 0.9, p[2]), color=(1.0, 0.45, 0.14), energy=210.0 * sz, size=0.5)
            # what burns: packing spilled from the wreck, a split drum
            Bm = yaw_basis(float(rng.uniform(0, 3)))
            k.box((p[0] + 0.45, p[1] + 0.2, p[2] + 0.3), (1.1, 0.4, 0.8), {"*": {"band": "hold:bale_side", "v": (0.0, 0.4)}, "+y": "hold:bale_top"}, basis=Bm, col=(0.5, 0.42, 0.4, 1.0), skip=("-y",))
            lathe((p[0] - 0.35, p[1], p[2] - 0.25), [(0.3, 0.0), (0.32, 0.06), (0.32, 0.5), (0.3, 0.56), (0.0, 0.56)],
                  [{"band": "steel_bare"}, {"band": "hose"}, {"band": "steel_bare"}, {"band": "steel_dark"}], n=10, col=(0.6, 0.5, 0.45, 1.0))
        # smoke gathering under the vaults, beacons on the pilasters by the ways out
        for x, z in ((-19.0, -31.0), (-24.0, -40.0), (-18.0, -22.0)):
            A("smoke", (x, 4.2, z), (0, 1, 0), size=5.0, rise=0.25, opacity=0.35, count=8, glow=0.1)
        for fr, z in ((STAR, -35.0), (STAR, -25.0), (PORT, -35.0), (PORT, -25.0)):
            A("beacon", fr.P(z, 3.0, 0.78), fr.n, color=list(RED), period=1.1)
        A("steam", (-10.3, -1.0, -27.2), (-0.6, -1, 0.0), length=2.2, period=1.8, color=[0.9, 0.8, 0.8])


def casters():
    """Stand-ins for scripted props, so they shadow the bake: the two doors, the standby sentries, the arms locker."""
    out = []

    def slab(p):
        return np.array(p, np.float64), np.array([(0, 1, 2), (0, 2, 3)])

    def cbox(c, s):
        c, h = v3(c), v3(s) / 2
        P = np.array([c + h * v3(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)])
        F = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
        return P, np.array(F)

    out.append(slab([(X1 + 0.02, 0, -33), (X1 + 0.02, 0, -27), (X1 + 0.02, 6, -27), (X1 + 0.02, 6, -33)]))
    out.append(slab([(-24, PIT, Z0 - 0.02), (-18, PIT, Z0 - 0.02), (-18, 0, Z0 - 0.02), (-24, 0, Z0 - 0.02)]))
    out.append(cbox((PLINTHS[0][0], PIT + 2.55, PLINTHS[0][2]), (1.4, 1.1, 1.4)))
    if not ALARM:
        out.append(cbox((PLINTHS[1][0], PIT + 2.55, PLINTHS[1][2]), (1.4, 1.1, 1.4)))
    out.append(cbox((-20.6, PIT + 1.0, -24.75), (1.3, 2.0, 0.6)))
    return [(P + ORIGIN, F) for P, F in out]


ENV = {
    "bg_color": [0.004, 0.006, 0.012], "ambient_color": [0.34, 0.44, 0.62], "ambient_energy": 0.20,
    "fog_color": [0.035, 0.06, 0.10], "fog_density": 0.010, "glow_intensity": 0.95, "glow_bloom": 0.12,
    "glow_threshold": 1.0, "exposure": 1.0,
}
ENV_ALARM = dict(ENV, ambient_color=[0.7, 0.3, 0.2], ambient_energy=0.24, fog_color=[0.15, 0.055, 0.03], fog_density=0.016)


def shift_to_world():
    for mesh in (k.main, k.decal):
        mesh.P = [p + ORIGIN for p in mesh.P]
    for l in k.lights:
        l["pos"] = list(np.array(l["pos"]) + ORIGIN)
    for f in k.fx:
        f["pos"] = list(map(float, np.array(f["pos"]) + ORIGIN))


if __name__ == "__main__":
    build_all()
    shift_to_world()
    st = k.stats()
    print(NAME, st["main_tris"], "tris,", st["decal_tris"], "decal tris,", len(k.lights), "lights,", len(k.fx), "anchors,", len(st["mats"]), "materials")
    if "--nobake" not in args:
        from bake import build
        build(k, NAME, size=SIZE, samples=SAMPLES, world=(0.003, 0.004, 0.008) if not ALARM else (0.012, 0.004, 0.002),
              extra={"env": ENV_ALARM if ALARM else ENV}, casters=casters())
