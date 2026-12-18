"""SLEEPERS' NAVE (lv_nave), v2 art. CLAUDE PROPOSAL: the nave of a steel cathedral where a regiment sleeps.

    python3 tools/art2/rooms/lv_nave.py [--alarm] [--samples 96] [--size 2048] [--nobake]

Layout truth: scripts/prologue/rooms/lv_nave.gd (collision is the greybox's).
Everything is built in the room's LOCAL frame (door DL1 at the origin, the nave runs
toward -z, +x = starboard) and shifted to the world (SHIP = -400, 0, 0) before the bake.
Own textures: tools/art2/tex_nave.py (sheet cr_nave, decal atlas cr_decal_nave).

Big read (CLAUDE PROPOSAL): a narrow lancet-vaulted nave, 60 m from the hangar hatch to
the sealed sanctuary bulkhead. Dark steel piers with brass-edged vault shafts carry
pointed arcades; in every arch a rack of three tiers of glass-fronted berths in bone
enamel and brass, a sleeper under a blanket in each (alive, asleep), and a second
register of berths seen through the arch heads. Night-blue star vault on brass-and-steel
ribs. Two light layers: on berth power only the berths' blue status lights, the ward
dais' amber screen, the cold plant and the red seal on the bulkhead burn (the base
lightmap); the main bus (the "bus" layer, one zone per bay) brings up pendant lanterns,
the corona over the dais, pier sconces, floor guide strips and the berths' own lights.
--alarm builds the escape state (flag lv_escape) as its own model: every berth behind an
armoured shutter, three lanterns down, vault ribs across the aisle, the gallery bridge
broken, fires, red lamps; the way out (gallery, stairs, hatch) is the only cold light.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit, arch_pts

args = sys.argv[1:]
ALARM = "--alarm" in args
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 96
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 2048
NAME = "lv_nave_alarm" if ALARM else "lv_nave"
ORIGIN = np.array([-400.0, 0.0, 0.0])
CIRCUIT = {"axis": (0, 0, -1), "from": 0.0, "to": 60.0, "zones": [3.0, 7.5, 12.5, 17.5, 22.5, 30.0, 37.5, 42.5, 47.5, 52.5, 57.0]}

k = Kit()
k.sheet("nave")                              # the room's own bands: "nave:berth_rail" ...
k.sheet("trim", prefix="od", alias="od")     # the Order's bands: "od:seal_glass" ...
rng = np.random.default_rng(2000)

# ---------------------------------------------------------------- layout numbers (lv_nave.gd)
HALF, RACK, WALL, GAL, SPRING, RISE, CEIL = 3.5, 4.0, 8.0, 5.0, 8.5, 5.5, 9.8
PIERS = [-5.0, -10.0, -15.0, -20.0, -25.0, -35.0, -40.0, -45.0, -50.0, -55.0]
BAYS = [(-1.4, -4.6), (-5.4, -9.6), (-10.4, -14.6), (-15.4, -19.6), (-20.4, -24.6), (-25.4, -34.6),
        (-35.4, -39.6), (-40.4, -44.6), (-45.4, -49.6), (-50.4, -54.6), (-55.4, -58.6)]
CROSS = 5
Z0, Z1 = -1.0, -59.0
DAIS = v3(0, 0, -24)
C_ROOM = v3(0, 4, -30)
TIERS = (0.75, 2.05, 3.35)               # y0 of the three lower tiers
UPPER = (5.3, 6.6)                       # y0 of the two tiers of the upper register
SCAN = (-1, 2, 0, -11.45)                # the berth the player scans: side, bay, tier, z


def bay_zone(z):
    """Zone of the switched circuit a point at local z belongs to (= bay index)."""
    for i, (za, zb) in enumerate(BAYS):
        if z >= zb - 0.4:
            return i
    return len(BAYS) - 1


def has_pods(sx, i):
    return i != CROSS and (sx < 0 or i >= 3)


def has_upper(sx, i):
    return i != CROSS and (sx < 0 or i >= 7)


# One glow material; the lamp colour is the vertex colour (glow shader multiplies by COLOR).
GLOW = "glow_ffffff_2.4"
WARM = (1.0, 0.60, 0.28)
AMBER = (1.0, 0.44, 0.10)
BLUE = (0.26, 0.50, 1.0)
BERTH = (0.30, 0.54, 1.0)                 # the spill of the berths' status lights
ICE = (0.36, 0.66, 1.0)
COLD = (0.62, 0.78, 1.0)
RED = (1.0, 0.10, 0.05)
SEAL = (1.0, 0.07, 0.04)
BUS_LAMP = RED if ALARM else WARM        # the ship's own lamps turn red under the alarm


# ============================================================================ helpers
class Fr:
    """A wall frame: P(a, y, d) = point a metres along the wall, y up, d off the wall toward
    the viewer. u = UP x n, so `a` always grows to the right of somebody looking at the wall
    (lettering reads the right way round)."""
    def __init__(self, o, n):
        self.o, self.n = v3(o), unit(v3(n))
        self.u = np.cross(UP, self.n)

    def P(self, a, y, d=0.0):
        return self.o + self.u * a + UP * y + self.n * d

    def A(self, p):
        return float(np.dot(v3(p) - self.o, self.u))

    def span(self, pa, pb):
        """(a0, a1), a0 < a1, of two points on the wall (or two z values for a side wall)."""
        a, b = self.Az(pa) if np.isscalar(pa) else self.A(pa), self.Az(pb) if np.isscalar(pb) else self.A(pb)
        return (a, b) if a < b else (b, a)

    def Az(self, z):
        return float(z * self.u[2] - np.dot(self.o, self.u))


def side(sx, x=HALF):
    """Frame of a plane x = sx * x that looks at the nave's axis."""
    return Fr((sx * x, 0, 0), (-sx, 0, 0))


def out_side(sx, x):
    """Frame of a plane x = sx * x that looks away from the nave's axis (toward the hull)."""
    return Fr((sx * x, 0, 0), (sx, 0, 0))


def zface(z, nz):
    """Frame of a plane z = const that looks along nz (+1: toward the hatch, -1: toward the bulkhead)."""
    return Fr((0, 0, z), (0, 0, nz))


def ribbon(A, B, spec, face_to=None, face_away=None, u0=0.0, col=None, N=None, target=None):
    """Strip between two polylines A and B. spec: band name / {"band":..} / {"mat":.., "vs":..}."""
    spec = {"band": spec} if isinstance(spec, str) else spec
    A, B = np.asarray(A, np.float64), np.asarray(B, np.float64)
    n = len(A)
    cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(A[1:] - A[:-1], axis=1))])
    if "band" in spec:
        va, vb = k.band_v(spec["band"], *spec.get("v", (0.0, 1.0)))
        u = u0 + cum * spec.get("us", 1.0) / k.u_m
        mat = k._band_mat(spec["band"])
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


def sweep_on(path, nodes, segs, out, side_pt, closed=False, smooth=False, u0=0.0, col=None):
    """Sweep a moulding that lies on a surface. nodes = (h, w): h = height off the
    surface along `out`, w = offset across the path toward the point `side_pt`."""
    path = np.asarray(path, np.float64)
    out = unit(v3(out))
    m = min(len(path) // 2, len(path) - 2)
    T = unit(path[m + 1] - path[m])
    Nn = np.cross(out, T)
    if np.dot(Nn, v3(side_pt) - (path[m] + path[m + 1]) / 2.0) < 0:
        path = path[::-1]
    nodes = [tuple(map(float, q)) for q in nodes]
    area = 0.0
    poly = nodes + [nodes[0]]
    for (x0, y0), (x1, y1) in zip(poly[:-1], poly[1:]):
        area += x0 * y1 - x1 * y0
    prof = Profile(nodes, segs, smooth=smooth)
    return k.sweep(path, prof, B=out, closed=closed, flip=area > 0, u0=u0, col=col)


def lathe(c, nodes, segs, **kw):
    """k.lathe with the profile forced counter-clockwise in (r, h): normals point out."""
    nodes = [tuple(map(float, q)) for q in nodes]
    segs = [segs] * (len(nodes) - 1) if isinstance(segs, dict) else list(segs)
    area = 0.0
    poly = [(0.0, nodes[0][1])] + nodes + [(0.0, nodes[-1][1])]
    poly = poly + [poly[0]]
    for (x0, y0), (x1, y1) in zip(poly[:-1], poly[1:]):
        area += x0 * y1 - x1 * y0
    if area < 0:
        nodes, segs = nodes[::-1], segs[::-1]
    if "smooth" not in kw:
        kw["smooth"] = False
    k.lathe(c, nodes, segs, **kw)


def rect(fr, a0, a1, y0, y1, mat, d=0.0, scale=0.5, col=None, uv=None):
    """Flat rectangle on a wall frame, tiling material (world-projected UVs) or explicit uv."""
    if a1 - a0 < 1e-4 or y1 - y0 < 1e-4:
        return
    P = [fr.P(a0, y0, d), fr.P(a1, y0, d), fr.P(a1, y1, d), fr.P(a0, y1, d)]
    cen = fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0)
    if uv is not None:
        k.emit(P, uv, [(0, 1, 2, 3)], mat, face_to=cen, col=col)
    else:
        k.plane(P, mat, scale, col=col, face_to=cen)


def band_rect(fr, a0, a1, y0, y1, band, d=0.0, u0=0.0, col=None, v=(0.0, 1.0), us=1.0, vertical=False):
    """Trim band on a wall frame: U runs along the wall (or up it with vertical=True)."""
    if a1 - a0 < 1e-4 or y1 - y0 < 1e-4:
        return
    spec = {"band": band, "v": v, "us": us}
    if vertical:
        p0, p1, p2, p3 = fr.P(a0, y0, d), fr.P(a0, y1, d), fr.P(a1, y1, d), fr.P(a1, y0, d)
    else:
        p0, p1, p2, p3 = fr.P(a0, y0, d), fr.P(a1, y0, d), fr.P(a1, y1, d), fr.P(a0, y1, d)
    k.quad(p0, p1, p2, p3, spec, u0=u0, col=col, face_to=fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0))


def poly_on(fr, pts, mat, d=0.0, scale=0.5, col=None):
    """Convex polygon (a, y) on a wall frame."""
    P = [fr.P(a, y, d) for a, y in pts]
    cen = np.mean(P, 0) + fr.n
    k.plane(P, mat, scale, col=col, face_to=cen)


def course(fr, a0, a1, y, prof, segs, u0=0.0, m0=0.0, m1=0.0, col=None):
    """A horizontal moulding on a wall frame from a0 to a1. prof = [(d, dy), ...] from the
    bottom up along the room side of the section; one band (or None) per segment. m0 / m1:
    +1 mitres that end outward (an outside corner: the course grows by d), -1 inward, 0 square."""
    for (d_i, y_i), (d_j, y_j), spec in zip(prof[:-1], prof[1:], segs):
        if spec is None:
            continue
        spec = {"band": spec} if isinstance(spec, str) else spec
        p0, p1 = fr.P(a0 - m0 * d_i, y + y_i, d_i), fr.P(a1 + m1 * d_i, y + y_i, d_i)
        p2, p3 = fr.P(a1 + m1 * d_j, y + y_j, d_j), fr.P(a0 - m0 * d_j, y + y_j, d_j)
        dd, dy = d_j - d_i, y_j - y_i
        n3 = fr.n * dy - UP * dd
        mid = (p0 + p1 + p2 + p3) / 4.0
        if "band" in spec:
            k.quad(p0, p1, p2, p3, spec, u0=u0, col=col, face_to=mid + n3)
        else:
            k.plane([p0, p1, p2, p3], spec["mat"], spec.get("vs", 0.5), col=col if col is not None else spec.get("col"), face_to=mid + n3)


def arch_fill(fr, ac, spring, pts, mat, d, scale=0.5, col=None):
    """Fill the head of an arch (above its springing line) with a tiling material."""
    P = [fr.P(ac + x, spring + y, d) for x, y in pts]
    cen = fr.P(ac, spring, d)
    Pn = np.vstack([P, cen])
    UV = k.tile_uv(Pn, fr.n, scale)
    k.emit(Pn, UV, [(i, i + 1, len(P)) for i in range(len(P) - 1)], mat, face_to=cen + fr.n, col=col)


def box(c, s, spec="steel", **kw):
    k.box(c, s, spec, **kw)


def yaw_basis(yaw):
    """Rotation about +Y by yaw (Godot convention): columns are the rotated x, y, z axes."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], np.float64)


def euler_basis(rx, ry, rz):
    """Godot's Basis.from_euler (YXZ order): R = Ry @ Rx @ Rz."""
    cx, sx_ = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    Rx = np.array([[1, 0, 0], [0, cx, -sx_], [0, sx_, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Ry @ Rx @ Rz


def glow_quad(p0, p1, p2, p3, color, face_to, gain=1.0):
    k.emit([p0, p1, p2, p3], np.zeros((4, 2)), [(0, 1, 2, 3)], GLOW, face_to=face_to, col=tuple(c * gain for c in color) + (1.0,))


def glow_rect(fr, a0, a1, y0, y1, color, d=0.0, gain=1.0):
    glow_quad(fr.P(a0, y0, d), fr.P(a1, y0, d), fr.P(a1, y1, d), fr.P(a0, y1, d), color, fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0), gain)


def glow_box(c, s, color, gain=1.0, skip=(), basis=None):
    c = v3(c)
    Bm = np.eye(3) if basis is None else np.asarray(basis, np.float64)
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


def tint(v, a=1.0):
    return (v, v, v, a) if np.isscalar(v) else tuple(v) + (a,)


# ============================================================================ shell: vault and ribs
VA = arch_pts(2 * HALF, RISE, 8)          # the vault section, y above the springing
RIB_Z = [-1.25] + PIERS[:5] + [-30.0] + PIERS[5:] + [-58.75]
RIBP = Profile([(-0.25, 0.0), (-0.25, 0.12), (-0.09, 0.40), (0.09, 0.40), (0.25, 0.12), (0.25, 0.0)],
               [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}], smooth=False)
# the same section closed (the back is never seen), so that a torn end gets a cap
RIBC = Profile([(-0.25, 0.0), (-0.25, 0.12), (-0.09, 0.40), (0.09, 0.40), (0.25, 0.12), (0.25, 0.0)],
               [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}, None], smooth=False, closed=True)
RIB_TORN = {-15.0: (2, 7), -40.0: (10, 13)} if ALARM else {}     # rib z -> the span of the arch (indices of VA) that has come down


def vault_y(x):
    """Height of the vault surface at local x."""
    x = abs(x)
    h = len(VA) // 2
    for (xa, ya), (xb, yb) in zip(VA[h:-1], VA[h + 1:]):
        if xa <= x <= xb + 1e-9:
            return SPRING + ya + (yb - ya) * (x - xa) / max(xb - xa, 1e-9)
    return SPRING


def vault_n(x):
    """Unit normal (x, y) of the vault surface at local x, pointing into the room
    (the section is two arcs: toward the arc's centre)."""
    if abs(x) < 1e-6:
        return np.array([0.0, -1.0])
    c = (RISE * RISE - HALF * HALF) / (2 * HALF)
    cx = c if x < 0 else -c
    n = np.array([cx - x, -(vault_y(x) - SPRING)])
    return n / np.linalg.norm(n)


def build_vault():
    zs = [Z0] + RIB_Z[1:-1] + [Z1]
    G = np.array([[(x, SPRING + y, z) for (x, y) in VA] for z in zs])
    k.grid(G, "vault", face_to=C_ROOM)
    # transverse ribs; their shafts run down the pier faces to the deck
    for z in RIB_Z:
        arch = [(x, SPRING + y, z) for (x, y) in VA]
        port_leg = [(-HALF, 0.0, z)] if z != -30.0 else []
        if z in RIB_TORN:
            j0, j1 = RIB_TORN[z]
            k.sweep(np.array(port_leg + arch[:j0 + 1]), RIBC, B=(0, 0, 1), toward=(0, SPRING, z), caps="recess")
            k.sweep(np.array(arch[j1:] + [(HALF, 0.0, z)]), RIBC, B=(0, 0, 1), toward=(0, SPRING, z), caps="recess")
            # what is left of the lost span: a stub hanging from the upper break, about to follow
            pa, pb = v3(arch[j1]), v3(arch[j1 - 1])
            if abs(pa[0]) > abs(pb[0]):
                pa, pb = v3(arch[j0]), v3(arch[j0 + 1])
            d = unit(pb - pa)
            d = unit(d + v3(0, -0.9, 0.25))
            k.sweep(np.array([pa, pa + d * 1.1]), RIBC, B=(0, 0, 1), toward=(0, SPRING - 3.0, z), caps="recess", col=(0.7, 0.62, 0.58, 1.0))
        else:
            k.sweep(np.array(port_leg + arch + [(HALF, 0.0, z)]), RIBP, B=(0, 0, 1), toward=(0, SPRING, z))
        for sx in (-1, 1):
            if z == -30.0 and sx < 0:
                # the crossing rib lands on a corbel over the wide arch to the hold
                box((-3.28, 8.2, z), (0.45, 0.6, 0.62), {"*": "rib_steel", "-y": "steel_dark", "+x": "rib_brass"}, skip=("-x", "+y"))
                box((-3.38, 7.75, z), (0.25, 0.4, 0.42), {"*": "brass", "-y": "steel_dark"}, skip=("-x", "+y"))
                continue
            xs = sx * (HALF - 0.2)
            skip = ("+x",) if sx > 0 else ("-x",)
            box((xs, 8.5, z), (0.5, 0.34, 0.62), {"*": "rib_brass", "+y": "steel_dark", "-y": "steel_dark"}, skip=skip)          # capital
            box((xs, 8.28, z), (0.44, 0.1, 0.56), {"*": "brass", "-y": "steel_dark"}, skip=skip + ("+y",))
            box((xs, 5.82, z), (0.46, 0.12, 0.58), {"*": "brass", "+y": "steel_dark", "-y": "steel_dark"}, skip=skip)            # ring at the impost
            box((xs - sx * 0.02, 0.3, z), (0.5, 0.6, 0.64), {"*": "plinth", "+y": "steel_bare"}, skip=skip + ("-y",))           # base
            box((xs, 0.66, z), (0.45, 0.12, 0.57), {"*": "brass", "+y": "steel_dark"}, skip=skip + ("-y",))
    # diagonal brass ribs: every bay reads as a cross vault; a boss where they meet
    pts = np.array(VA)
    s = np.concatenate([[0.0], np.cumsum(np.linalg.norm(pts[1:] - pts[:-1], axis=1))])
    s /= s[-1]
    nrm = [vault_n(x) for x, _ in VA]
    for za, zb in zip(RIB_Z[:-1], RIB_Z[1:]):
        for sgn in (1, -1):
            path, nn = [], []
            for j, (x, y) in enumerate(VA):
                t = s[j] if sgn > 0 else 1.0 - s[j]
                path.append((x, SPRING + y - 0.005, za + (zb - za) * t))
                nn.append((nrm[j][0], nrm[j][1], 0.0))
            path, nn = np.array(path), unit(np.array(nn))
            T = unit(np.gradient(path, axis=0))
            S = unit(np.cross(nn, T))
            ridge = path + nn * 0.07
            ribbon(path - S * 0.07, ridge, "brass", N=np.concatenate([-S + nn * 0.5] * 2))
            ribbon(ridge, path + S * 0.07, "brass", N=np.concatenate([S + nn * 0.5] * 2))
        zc = (za + zb) / 2.0
        lathe((0, SPRING + RISE - 0.02, zc), [(0.0, -0.3), (0.07, -0.26), (0.2, -0.12), (0.22, 0.0)],
              [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=8)
    # ridge rib
    k.sweep(np.array([(0, SPRING + RISE - 0.03, Z0), (0, SPRING + RISE - 0.03, Z1)]),
            Profile([(-0.13, 0.0), (-0.05, 0.14), (0.05, 0.14), (0.13, 0.0)], [{"band": "rib_steel"}, {"band": "brass"}, {"band": "rib_steel"}]),
            B=(1, 0, 0), toward=(0, 0, -30))
    # string course under the vault, between the shafts
    for sx in (-1, 1):
        fr = side(sx)
        cuts = [Z0] + [z for z in RIB_Z[1:-1] if not (z == -30.0 and sx < 0)] + [Z1]
        for za, zb in zip(cuts[:-1], cuts[1:]):
            a0, a1 = fr.span(za - (0.25 if za != Z0 else 0.5), zb + (0.25 if zb != Z1 else 0.5))
            course(fr, a0, a1, SPRING, [(-0.06, -0.2), (0.06, -0.14), (0.06, 0.1), (0.0, 0.16)], ["steel_dark", "rib_brass", "steel"], u0=abs(za) * 0.07)


# ============================================================================ piers
def pier(sx, z, wz=0.8, rack_aft=True, rack_fwd=True, low_aft=None, low_fwd=None, aisle_from=GAL):
    """A pier of the arcade (box x 3.5..4.5, z +- wz/2). rack_aft / rack_fwd: a berth rack
    butts against that face (x beyond 4.0 is hidden below the ledge). low_aft / low_fwd: that
    face carries a low impost at the given height (the wide arch to the hold)."""
    fr = side(sx)
    ac = fr.Az(z)
    h = wz / 2.0
    # nave face: two strips either side of the shaft
    if h > 0.26:
        for a0, a1 in ((ac - h, ac - 0.25), (ac + 0.25, ac + h)):
            band_rect(fr, a0, a1, 0.6, SPRING - 0.2, "rivet_strip", vertical=True, u0=abs(z) * 0.13)
    # the two faces that look along the nave
    for zf, nz, rack, low in ((z + h, 1, rack_aft, low_aft), (z - h, -1, rack_fwd, low_fwd)):
        f2 = zface(zf, nz)
        xa, xb = sorted((f2.A((sx * HALF, 0, zf)), f2.A((sx * RACK, 0, zf))))
        xc, xd = sorted((f2.A((sx * RACK, 0, zf)), f2.A((sx * 4.5, 0, zf))))
        top = 5.7 if low is None else low - 0.1
        rect(f2, xa, xb, 0.6, top, "steel", col=tint(0.92))
        rect(f2, xc, xd, GAL if rack else 0.6, top, "steel", col=tint(0.92))
        if low is not None:
            x0, x1 = min(xa, xc), max(xb, xd)
            course(f2, x0, x1, low - 0.1, [(0.0, 0.0), (0.06, 0.05), (0.06, 0.19), (0.0, 0.24)], ["steel_dark", "rib_brass", "brass"])
    # foot and impost wrap the three sides that show (not a side the wide arch springs from)
    p = [(sx * 4.5, 0.0, z + h), (sx * HALF, 0.0, z + h), (sx * HALF, 0.0, z - h), (sx * 4.5, 0.0, z - h)]
    sweep_on(p, [(0.0, 0.1), (0.5, 0.1), (0.6, 0.0)], [{"band": "plinth"}, {"band": "steel_bare"}], UP, (sx * 4.0, 0, z - 10.0))
    p = [(x, 5.7, zz) for x, _, zz in p]
    if low_aft is not None:
        p = p[1:]
    if low_fwd is not None:
        p = p[:-1]
    side_pt = (sx * 4.0, 5.7, z - 10.0) if low_fwd is None else (0.0, 5.7, z)
    sweep_on(p, [(0.0, 0.0), (0.05, 0.07), (0.19, 0.07), (0.24, 0.0)], [{"band": "steel_dark"}, {"band": "rib_brass"}, {"band": "brass"}], UP, side_pt)
    # the face that looks at the hull (seen from the gallery, the stairs, the arms of the crossing)
    fo = out_side(sx, 4.5)
    a0, a1 = fo.span(z + h, z - h)
    rect(fo, a0, a1, aisle_from, CEIL, "steel", col=tint(0.85))


def build_piers():
    for z in PIERS:
        for sx in (-1, 1):
            i_aft = bay_zone(z + 1.0)
            i_fwd = bay_zone(z - 1.0)
            kw = {}
            if sx < 0 and z == -25.0:
                kw["low_fwd"] = 3.3
            if sx < 0 and z == -35.0:
                kw["low_aft"] = 3.3
            r_aft = has_pods(sx, i_aft) or (sx > 0 and z == -15.0)
            r_fwd = has_pods(sx, i_fwd)
            pier(sx, z, 0.8, r_aft, r_fwd, aisle_from=0.6 if (sx > 0 and z > -12) else GAL, **kw)
    pier(1, -30.0, 0.8, False, False, aisle_from=0.0)


# ============================================================================ arcades
def arcade(sx, za, zb, spring=5.9, rise=2.6, back=False):
    """One arch of the arcade between two pier faces: the spandrel wall up to the string
    course (6 cm behind the pier face), a soffit as deep as the piers, a brass archivolt."""
    fr = side(sx)
    a0, a1 = fr.span(za, zb)
    ac, span = (a0 + a1) / 2.0, a1 - a0
    pts = arch_pts(span, rise, 6)
    for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
        poly_on(fr, [(ac + xa, spring + ya), (ac + xb, spring + yb), (ac + xb, SPRING), (ac + xa, SPRING)], "steel", d=-0.06)
    A = [fr.P(ac + x, spring + y, -0.06) for x, y in pts]
    B = [fr.P(ac + x, spring + y, -0.94) for x, y in pts]
    ribbon(A, B, {"mat": "steel", "vs": 0.5}, face_to=fr.P(ac, spring - 1.0, -0.5), col=tint(0.8))
    sweep_on(A, [(0.0, 0.0), (0.08, 0.0), (0.08, 0.12), (0.0, 0.18)], [{"band": "steel_dark"}, {"band": "rib_brass"}, {"band": "steel"}], fr.n, fr.P(ac, spring + 50.0, 0.0))
    if back:
        fo = out_side(sx, 4.44)
        b0, b1 = fo.span(za, zb)
        bc = (b0 + b1) / 2.0
        for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
            poly_on(fo, [(bc + xa, spring + ya), (bc + xb, spring + yb), (bc + xb, CEIL), (bc + xa, CEIL)], "steel", col=tint(0.85))
        sweep_on([fo.P(bc + x, spring + y, 0.0) for x, y in pts], [(0.0, 0.0), (0.05, 0.0), (0.05, 0.1), (0.0, 0.1)],
                 [{"band": "steel_dark"}, {"band": "rib_steel"}, {"band": "steel_dark"}], fo.n, fo.P(bc, spring + 50.0, 0.0))


def build_arcades():
    for i, (za, zb) in enumerate(BAYS):
        for sx in (-1, 1):
            if i == CROSS:
                if sx < 0:
                    arcade(sx, za, zb, 3.3, 5.2)                 # the one wide arch: the way to the hold
                else:
                    arcade(sx, za, -29.6, back=True)
                    arcade(sx, -30.4, zb, back=True)
                continue
            arcade(sx, za, zb, back=(sx > 0 and i <= 6))


# ============================================================================ floors
RUNNER = (0.74, 0.74, 0.76, 1.0)


def build_floors():
    up = v3(0, 50, -30)
    # the runner: bone slabs between brass inlays, mirrored about the centre line; the dais sits on it
    for z0, z1 in ((Z0, DAIS[2] + 3.1), (DAIS[2] - 3.1, Z1 + 0.9)):
        for sx in (-1, 1):
            k.quad((sx * 1.18, 0.02, z0), (sx * 1.18, 0.02, z1), (0, 0.02, z1), (0, 0.02, z0), {"band": "nave:runner", "v": (0.0, 0.907)}, face_to=up, u0=-z0 / 4.0, col=RUNNER)
            k.quad((sx * 1.30, 0.0, z0), (sx * 1.30, 0.0, z1), (sx * 1.18, 0.02, z1), (sx * 1.18, 0.02, z0), {"band": "nave:runner", "v": (0.907, 1.0)}, face_to=up, u0=-z0 / 4.0, col=RUNNER)
    # deck either side of the runner, bay by bay (the piers stand on it)
    cuts = [Z0, -12.5, -25.0, -35.0, -47.5, Z1]
    for za, zb in zip(cuts[:-1], cuts[1:]):
        for sx in (-1, 1):
            k.plane([(sx * 1.30, 0, za), (sx * RACK, 0, za), (sx * RACK, 0, zb), (sx * 1.30, 0, zb)], "deck", face_to=up)
    k.plane([(-1.3, 0, DAIS[2] + 3.1), (1.3, 0, DAIS[2] + 3.1), (1.3, 0, DAIS[2] - 3.1), (-1.3, 0, DAIS[2] - 3.1)], "deck", face_to=up)
    # starboard: the foot of the stairs; both arms of the crossing
    k.plane([(RACK, 0, Z0), (WALL, 0, Z0), (WALL, 0, -5.0), (RACK, 0, -5.0)], "deck", face_to=up)
    for sx in (-1, 1):
        k.plane([(sx * RACK, 0, -25.4), (sx * WALL, 0, -25.4), (sx * WALL, 0, -34.6), (sx * RACK, 0, -34.6)], "deck", face_to=up)


# ============================================================================ the berth module
def sleeper(RF, ac, y_m, hd, d_c, var, lod=0, gain=1.0):
    """Somebody asleep under a blanket: a loft from the feet to the shoulders, a head on a
    pillow. hd = +1: head toward +a. var picks the blanket and the face. lod 1: far berths."""
    def pt(l, w, h):
        return RF.P(ac + hd * l, y_m + h, d_c - w)
    ring = [(-1.0, 0.0), (-0.82, 0.62), (0.0, 1.0), (0.82, 0.62), (1.0, 0.0)] if lod == 0 else [(-1.0, 0.0), (-0.3, 1.0), (0.9, 0.3)]
    vr = [0.0, 0.2, 0.5, 0.8, 1.0] if lod == 0 else [0.05, 0.5, 0.9]
    st = [(-0.90, 0.03, 0.10), (-0.85, 0.25, 0.13), (-0.58, 0.14, 0.14), (-0.28, 0.17, 0.165), (0.0, 0.19, 0.19), (0.26, 0.24, 0.21), (0.47, 0.20, 0.225), (0.55, 0.09, 0.13)]
    if lod:
        st = [st[0], st[1], st[3], st[5], st[7]]
    va, vb = k.band_v("nave:shroud")
    bv = var % 2
    P, UV = [], []
    for l, H, hw in st:
        t = (0.55 - l) / 1.45
        for (rw, rh), v in zip(ring, vr):
            P.append(pt(l, rw * hw, rh * H))
            UV.append((bv * 0.5 + 0.02 + 0.46 * t, va + (vb - va) * v))
    nr = len(ring)
    F = [(r * nr + c, r * nr + c + 1, (r + 1) * nr + c + 1, (r + 1) * nr + c) for r in range(len(st) - 1) for c in range(nr - 1)]
    k.emit(P, UV, F, "cr_nave", face_away=pt(0.0, 0.0, 0.02), col=(1, 1, 1, 0.8 * gain))
    # the head on its pillow, in profile to the glass: rings from the crown to the collar,
    # each from the far side over the face (the nose line is the top) to the pillow side
    hv = (var // 2 + var) % 4
    va, vb = k.band_v("nave:head")
    hc = 0.135
    if lod == 0:
        rl = [(0.115, 0.030, 0.035, 0.0, 0.0), (0.08, 0.068, 0.085, 0.0, 0.0), (0.02, 0.080, 0.100, 0.0, 0.0), (-0.04, 0.078, 0.102, 0.026, 0.0),
              (-0.085, 0.058, 0.078, 0.0, 0.0), (-0.12, 0.05, 0.052, 0.0, -0.02), (-0.16, 0.09, 0.07, 0.0, -0.03), (-0.22, 0.14, 0.06, 0.0, -0.035)]
        ang, vv = [-100, -60, -25, 0, 25, 60, 100], [0.0, 0.11, 0.234, 0.328, 0.477, 0.70, 1.0]
    else:
        rl = [(0.115, 0.04, 0.04, 0.0, 0.0), (0.03, 0.08, 0.10, 0.0, 0.0), (-0.06, 0.07, 0.10, 0.0, 0.0), (-0.17, 0.08, 0.06, 0.0, -0.03)]
        ang, vv = [-90, 0, 90], [0.03, 0.33, 0.95]
    P, UV = [], []
    for dl, w, t, bump, dy in rl:
        u_px = min(5.0 + (0.115 - dl) * 942.0, 250.0)
        for th, v in zip(ang, vv):
            r = math.radians(th)
            P.append(pt(0.72 + dl, -math.sin(r) * w, hc + dy + math.cos(r) * t + (bump if th == 0 else (bump * 0.25 if abs(th) < 30 else 0.0))))
            UV.append((hv * 0.25 + u_px / 1024.0, va + (vb - va) * v))
    nr = len(ang)
    F = [(r * nr + c, r * nr + c + 1, (r + 1) * nr + c + 1, (r + 1) * nr + c) for r in range(len(rl) - 1) for c in range(nr - 1)]
    k.emit(P, UV, F, "cr_nave", face_away=pt(0.72, 0.0, 0.1), col=(1, 1, 1, 0.75 * gain))
    if lod == 0:
        c = pt(0.73, 0.0, 0.04)
        k.box(c, (0.52, 0.08, 0.46), {"band": "nave:linen"}, skip=("-y",), col=(1, 1, 1, 0.8 * gain))


def berth(RF, ac, y0, hd, var, glass="frost_a", lod=0, plate=None, zone_glow=0.55):
    """One berth in a rack whose front plane is RF: the opening is 1.9 x 1.02 m at
    (ac, y0 + 0.2 .. y0 + 1.22); behind the glass (a decal 3 cm back) a padded cell with a
    light bar painted on its back wall, and the sleeper. Everything behind the glass is on
    the bus circuit: its texture's lamp texels follow the bay's level."""
    a0, a1 = ac - 0.95, ac + 0.95
    yb, yt = y0 + 0.2, y0 + 1.22
    y_m, y_c = y0 + 0.30, y0 + 1.25
    dg, db = -0.03, -0.78
    # sill and head of the opening
    for y, s in ((yb, 1), (yt, -1)):
        k.quad(RF.P(a0, y, 0.0), RF.P(a1, y, 0.0), RF.P(a1, y, dg), RF.P(a0, y, dg), "steel_dark", face_to=RF.P(ac, y + s, 0.0))
    if ALARM:
        return
    bus(True)
    g = zone_glow
    back = 1 if hd > 0 else 0
    band_rect(RF, a0, a1, y_m, y_c, "nave:berth_back", d=db, u0=back * 0.5, us=2.0 / 1.9, col=(1, 1, 1, g))
    cg = np.array([[1, 1, 1, 0.3 * g], [1, 1, 1, 0.3 * g], [1, 1, 1, 0.9 * g], [1, 1, 1, 0.9 * g]])
    k.quad(RF.P(a0, y_c, dg), RF.P(a1, y_c, dg), RF.P(a1, y_c, db), RF.P(a0, y_c, db), {"band": "nave:berth_pad", "us": 0.33}, col=cg, face_to=RF.P(ac, y0, -0.4))
    k.quad(RF.P(a0, y_m, dg), RF.P(a1, y_m, dg), RF.P(a1, y_m, db), RF.P(a0, y_m, db), {"band": "nave:linen", "us": 0.17}, col=cg * np.array([1, 1, 1, 0.8]), face_to=RF.P(ac, y0 + 5, -0.4))
    for a, s in ((a0, 1), (a1, -1)):
        ce = np.array([[1, 1, 1, 0.3 * g], [1, 1, 1, 0.85 * g], [1, 1, 1, 0.85 * g], [1, 1, 1, 0.3 * g]])
        k.quad(RF.P(a, y_m, dg), RF.P(a, y_m, db), RF.P(a, y_c, db), RF.P(a, y_c, dg), {"band": "nave:berth_pad", "us": 0.26}, col=ce, face_to=RF.P(a + s, y0 + 0.7, -0.4))
    sleeper(RF, ac, y_m, hd, -0.38, var, lod, g)
    bus(False)
    if glass == "frost_c":
        # the berth the player looks into: its inspection lamp was left on (berth power), so the sleeper shows in the dark
        la = ac + hd * 0.3
        glow_quad(RF.P(la - 0.16, y_c - 0.006, -0.3), RF.P(la + 0.16, y_c - 0.006, -0.3), RF.P(la + 0.16, y_c - 0.006, -0.36), RF.P(la - 0.16, y_c - 0.006, -0.36),
                  (0.75, 0.88, 1.0), RF.P(la, y0, -0.33), 0.7)
    k.decal_named("nave:" + glass, RF.P(ac, y0 + 0.71, dg), RF.n, UP, w=1.9, h=1.02, lift=0.002)
    if plate is not None:
        k.decal_named("nave:plate_%02d" % (plate % 32), RF.P(ac - 0.718, y0 + 0.06, 0.0), RF.n, UP, w=0.3, lift=0.003)


def rack_face(RF, a0, a1, tiers, cols, i, sx, lod=0, upper=False):
    """The front of one bay of a rack: rails between the tiers (two berths to a tile of the
    rail band), brass stiles, and a berth in every opening."""
    clear = a1 - a0
    ac_bay = (a0 + a1) / 2.0
    wide = len(cols) == 2
    ra0, ra1 = (a0, a1) if wide else (ac_bay - 1.05, ac_bay + 1.05)
    ys = [y0 - 0.08 for y0 in tiers] + ([tiers[-1] + 1.22] if upper else [])
    for j, y in enumerate(ys):
        band_rect(RF, ra0, ra1, y, y + 0.28, "nave:berth_rail", us=4.0 / 4.2, col=(1, 1, 1, 0.62))
    ylo, yhi = tiers[0] + 0.2, tiers[-1] + 1.22
    stiles = [(ra0, ra0 + 0.05, 0, 1), (ra1 - 0.05, ra1, 1, 0)] + ([(ac_bay - 0.1, ac_bay + 0.1, 1, 1)] if wide else [])
    for s0, s1, left, right in stiles:
        band_rect(RF, s0, s1, ylo - 0.28, yhi + (0.28 if upper else 0.0), "rib_brass", d=0.03, vertical=True, v=(0.1, 0.9))
        for a, on, s in ((s0, left, -1), (s1, right, 1)):
            if on:
                k.quad(RF.P(a, ylo - 0.28, 0.03), RF.P(a, yhi, 0.03), RF.P(a, yhi, -0.03), RF.P(a, ylo - 0.28, -0.03), "brass", face_to=RF.P(a + s, 2.0, 0.0))
    if not wide:
        # single-berth bays (the first and the last): enamel service panels fill the sides
        for f0, f1 in ((a0, ra0), (ra1, a1)):
            rect(RF, f0, f1, ys[0], yhi + (0.28 if upper else 0.0), "enamel")
    for t, y0 in enumerate(tiers):
        for c, zp in enumerate(cols):
            ac = RF.Az(zp)
            zc = (cols[0] + cols[-1]) / 2.0
            hd_z = 1.0 if (t + i + int(zp < zc)) % 2 == 0 else -1.0
            hd = hd_z * RF.u[2]
            var = int(rng.integers(0, 8))
            scan = (not upper) and (sx, i, t) == SCAN[:3] and abs(zp - SCAN[3]) < 0.1
            glass = "frost_c" if scan else "frost_a"
            berth(RF, ac, y0, hd, var, glass=glass, lod=lod, plate=None if upper else int(rng.integers(0, 32)))
            BERTHS.append(dict(RF=RF, ac=ac, y0=y0, hd=hd, upper=upper, sx=sx, bay=i, tier=t, scan=scan))


BERTHS = []                               # every berth built: frame, centre, tier ... (for effects, decals, lights)
SHUT_LAMPS = []                           # (frame, a, y) of the blue lamp at the foot of every shuttered berth (alarm)


def shutter_face(RF, a0, a1, y_lo, y_hi, ribs, cols, lamp_y, u0=0.0):
    """The armoured shutter that has come down over one bay of a rack (alarm): lapped courses
    with a pressed rib at every lap, a post at either end, and at the foot of every berth one
    small blue lamp: still alive in there."""
    df = 0.07
    ys = [y_lo] + [r for r in ribs if y_lo + 0.02 < r < y_hi - 0.02] + [y_hi]
    us = 4.0 / 4.2
    for j, (ya, yb) in enumerate(zip(ys[:-1], ys[1:])):
        f = min((yb - ya) / 0.578, 1.0)
        v = (0.0, f) if j < len(ys) - 2 else (1.0 - f, 1.0)
        band_rect(RF, a0 + 0.1, a1 - 0.1, ya, yb, "nave:shutter", d=df, u0=u0 + j * 0.25, us=us, v=v)
    for r in ys[1:-1]:
        course(RF, a0 + 0.1, a1 - 0.1, r, [(df, -0.07), (df + 0.045, -0.03), (df + 0.045, 0.03), (df, 0.07)], ["steel_dark", "rib_steel", "steel_dark"], u0=u0 + r)
    course(RF, a0 + 0.1, a1 - 0.1, y_hi, [(df, 0.0), (0.0, 0.0)], ["steel_dark"])
    for e0, e1 in ((a0, a0 + 0.18), (a1 - 0.18, a1)):
        band_rect(RF, e0, e1, y_lo, y_hi, "rivet_strip", d=df + 0.09, vertical=True, u0=u0)
        for a, sgn in ((e0, -1), (e1, 1)):
            k.quad(RF.P(a, y_lo, 0.0), RF.P(a, y_hi, 0.0), RF.P(a, y_hi, df + 0.09), RF.P(a, y_lo, df + 0.09), "steel_dark", face_to=RF.P(a + sgn, (y_lo + y_hi) / 2, 0.05))
        course(RF, e0, e1, y_hi, [(df + 0.09, 0.0), (0.0, 0.0)], ["steel_dark"])
    for zp in cols:
        ac = RF.Az(zp)
        d0 = df if lamp_y > y_lo else 0.0
        band_rect(RF, ac - 0.29, ac + 0.29, lamp_y - 0.06, lamp_y + 0.06, "steel_dark", d=d0 + 0.025)
        for a, sgn in ((ac - 0.29, -1), (ac + 0.29, 1)):
            k.quad(RF.P(a, lamp_y - 0.06, d0), RF.P(a, lamp_y + 0.06, d0), RF.P(a, lamp_y + 0.06, d0 + 0.025), RF.P(a, lamp_y - 0.06, d0 + 0.025), "steel_dark", face_to=RF.P(a + sgn, lamp_y, d0))
        for y, sgn in ((lamp_y - 0.06, -1), (lamp_y + 0.06, 1)):
            k.quad(RF.P(ac - 0.29, y, d0), RF.P(ac + 0.29, y, d0), RF.P(ac + 0.29, y, d0 + 0.025), RF.P(ac - 0.29, y, d0 + 0.025), "steel_dark", face_to=RF.P(ac, y + sgn, d0))
        glow_rect(RF, ac - 0.25, ac + 0.25, lamp_y - 0.03, lamp_y + 0.03, (0.36, 0.62, 1.0), d=d0 + 0.03, gain=0.9)
        SHUT_LAMPS.append((RF, ac, lamp_y, d0 + 0.03))


def bay_cols(za, zb):
    zc, clear = (za + zb) / 2.0, za - zb
    return [zc + 1.05, zc - 1.05] if clear >= 4.0 else [zc]


def build_racks():
    for i, (za, zb) in enumerate(BAYS):
        for sx in (-1, 1):
            if has_pods(sx, i):
                RF = side(sx, RACK)
                a0, a1 = RF.span(za, zb)
                # plinth, then the three tiers, then the cornice that carries the ledge
                course(RF, a0, a1, 0.0, [(0.05, 0.0), (0.05, 0.5), (0.0, 0.55), (0.0, 0.67)], ["plinth", "steel_bare", "rib_brass"], u0=i * 0.31)
                if ALARM:
                    shutter_face(RF, a0, a1, 0.67, 4.57, [1.0 + 0.58 * j for j in range(7)], bay_cols(za, zb), 0.61, u0=i * 0.37 + (0.5 if sx > 0 else 0.0))
                else:
                    rack_face(RF, a0, a1, TIERS, bay_cols(za, zb), i, sx)
                top = [(0.0, 4.57), (0.06, 4.63), (0.06, 5.0)]
                course(RF, a0, a1, 0.0, top, ["steel_dark", {"band": "cornice", "v": (0.0, 0.8)}], u0=i * 0.17)
            if has_upper(sx, i):
                UF = side(sx, 5.1)
                a0, a1 = UF.span(za, zb)
                if ALARM:
                    shutter_face(UF, a0, a1, UPPER[0] - 0.08, 8.1, [5.6 + 0.58 * j for j in range(5)], bay_cols(za, zb), 5.34, u0=i * 0.29)
                else:
                    rack_face(UF, a0, a1, UPPER, bay_cols(za, zb), i, sx, lod=1, upper=True)
                rect(UF, a0, a1, GAL, UPPER[0] - 0.08, "steel", col=tint(0.8))
                course(UF, a0, a1, 0.0, [(0.0, 8.1), (0.06, 8.16), (0.06, 8.5), (0.0, 8.56), (0.0, CEIL)], ["steel_dark", {"band": "cornice", "v": (0.1, 0.8)}, "steel_dark", {"mat": "steel", "col": tint(0.7)}], u0=i * 0.23)
    # ledge on top of the racks and the wall strips of the upper register behind the piers
    up = v3(0, 50, -30)
    for sx, runs in ((-1, ((Z0, -25.4), (-34.6, Z1))), (1, ((-40.4, Z1),))):
        UF = side(sx, 5.1)
        for za, zb in runs:
            k.plane([(sx * 4.06, GAL, za), (sx * 5.1, GAL, za), (sx * 5.1, GAL, zb), (sx * 4.06, GAL, zb)], "steel", face_to=up, col=tint(0.8))
            k.plane([(sx * 4.44, CEIL, za), (sx * 5.1, CEIL, za), (sx * 5.1, CEIL, zb), (sx * 4.44, CEIL, zb)], "steel", face_to=(0, -50, -30), col=tint(0.6))
            cur = za
            for ba, bb in BAYS:
                if ba > za + 1e-6 or bb < zb - 1e-6:
                    continue
                if cur - ba > 0.05:
                    b0, b1 = UF.span(cur, ba)
                    rect(UF, b0, b1, GAL, CEIL, "steel", col=tint(0.8))
                cur = bb
            if cur - zb > 0.05:
                b0, b1 = UF.span(cur, zb)
                rect(UF, b0, b1, GAL, CEIL, "steel", col=tint(0.8))


# ============================================================================ wall elevations
def stack(fr, a0, a1, y0, courses, u0=0.0, lip="steel_dark", cap=True, foot=False):
    """A wall elevation on a frame: a stack of horizontal courses (spec, height, depth).
    spec: a band name / {"band":..} (U along the wall) or {"mat":..} (tiling; "panel" is
    laid in whole 1 m panels). Lips between courses of different depth are closed."""
    y, prev = y0, (0.0 if foot else None)
    for spec, h, d in courses:
        if prev is not None and abs(prev - d) > 1e-4:
            course(fr, a0, a1, y, [(prev, 0.0), (d, 0.0)], [lip], u0=u0)
        if isinstance(spec, str) or "band" in spec:
            sp = {"band": spec} if isinstance(spec, str) else spec
            band_rect(fr, a0, a1, y, y + h, sp["band"], d=d, u0=u0, v=sp.get("v", (0.0, 1.0)), us=sp.get("us", 1.0), col=sp.get("col"))
        elif spec["mat"] == "panel":
            w = a1 - a0
            n = max(1, int(round(w)))
            rect(fr, a0, a1, y, y + h, "panel", d=d, uv=[(0, 1), (n / 2.0, 1), (n / 2.0, 0), (0, 0)], col=spec.get("col"))
        else:
            rect(fr, a0, a1, y, y + h, spec["mat"], d=d, scale=spec.get("vs", 0.5), col=spec.get("col"))
        prev = d
        y += h
    if cap and prev:
        course(fr, a0, a1, y, [(prev, 0.0), (0.0, 0.0)], [lip], u0=u0)
    return y


def pilaster(fr, a, y0, y1, w=0.26, d=0.12, band="rivet_strip"):
    band_rect(fr, a - w / 2, a + w / 2, y0, y1, band, d=d, vertical=True)
    for s in (-1, 1):
        e = a + s * w / 2
        k.quad(fr.P(e, y0, 0.0), fr.P(e, y1, 0.0), fr.P(e, y1, d), fr.P(e, y0, d), "steel_dark", face_to=fr.P(e + s, (y0 + y1) / 2, d / 2))


def handrail(a, b, h=1.05, posts=None):
    """Hand rail from a to b (walk-surface points): posts, brass top rail, iron mid rail."""
    a, b = v3(a), v3(b)
    L = float(np.linalg.norm(b - a))
    n = posts or max(2, int(round(L / 1.4)) + 1)
    for i in range(n):
        p = a + (b - a) * (i / (n - 1))
        k.pipe([p, p + UP * h], r=0.028, band="pipe_iron", n=5, caps=None)
        lathe(p, [(0.07, 0.0), (0.07, 0.04), (0.035, 0.07)], [{"band": "steel_dark"}, {"band": "steel_bare"}], n=5)
    k.pipe([a + UP * h, b + UP * h], r=0.034, band="pipe_brass", n=6)
    k.pipe([a + UP * (h * 0.52), b + UP * (h * 0.52)], r=0.02, band="pipe_iron", n=5, caps=None)


# ============================================================================ hatch wall (the west end)
LANCET_COL = (1.0, 0.45, 0.16) if ALARM else (0.50, 0.70, 1.0)


def lancet(fr, ac, hw, sill, spring, rise, gain=0.6, d=0.03):
    """A lancet light: glowing glass in a brass frame with a mullion and a transom."""
    pts = arch_pts(2 * hw, rise, 4)
    outline = [(ac - hw, sill)] + [(ac + x, spring + y) for x, y in pts] + [(ac + hw, sill)]
    P = [fr.P(a, y, d) for a, y in outline]
    cen = fr.P(ac, (sill + spring) / 2.0, d)
    n = len(P)
    top = spring + rise
    C = [tuple(c * gain * (0.55 + 0.45 * (y - sill) / (top - sill)) for c in LANCET_COL) + (1.0,) for a, y in outline]
    C.append(tuple(c * gain * 0.75 for c in LANCET_COL) + (1.0,))
    k.emit(P + [cen], np.zeros((n + 1, 2)), [(i, i + 1, n) for i in range(n - 1)] + [(n - 1, 0, n)], GLOW, face_to=cen + fr.n, col=np.array(C))
    path = [fr.P(a, y, 0.0) for a, y in outline]
    sweep_on(path, [(0.0, -0.02), (0.07, 0.0), (0.07, 0.07), (0.0, 0.1)], [{"band": "steel_dark"}, {"band": "rib_brass"}, {"band": "brass"}],
             fr.n, fr.P(ac, top + 50.0, 0.0), closed=True)
    band_rect(fr, ac - 0.025, ac + 0.025, sill, top - 0.04, "brass", d=d + 0.012, vertical=True)
    band_rect(fr, ac - hw, ac + hw, spring - 0.03, spring + 0.03, "brass", d=d + 0.012)


def build_hatch_wall():
    fr = zface(Z0, -1)                     # a = -x
    # the door hole is x -3..3, y 0..6: the door model fills it, flush with this face
    for a0, a1 in ((-HALF, -3.0), (3.0, HALF)):
        rect(fr, a0, a1, 0.0, 6.0, "steel")
    course(fr, -3.1, 3.1, 6.0, [(0.0, 0.0), (0.09, 0.05), (0.09, 0.27), (0.0, 0.32)], ["steel_dark", "rib_brass", "brass"])
    rect(fr, -HALF, HALF, 6.0, 6.5, "steel")
    stack(fr, -3.05, 3.05, 6.5, [("arcade", 1.0, 0.06)], foot=True)
    rect(fr, -HALF, HALF, 7.5, SPRING, "steel")
    k.decal_named("nave:st_nave", fr.P(0.0, 8.0, 0.0), fr.n, UP, w=3.3, lift=0.006, col=(1, 1, 1, 0.8))
    arch_fill(fr, 0.0, SPRING, VA, "steel", 0.0, col=tint(0.85))
    # the west window: three lancets that borrow the hangar's light
    lancet(fr, 0.0, 0.42, 9.3, 11.5, 1.25, gain=0.62)
    for s in (-1, 1):
        lancet(fr, s * 1.28, 0.36, 9.3, 10.5, 1.05, gain=0.5)
    course(fr, -2.0, 2.0, 9.05, [(0.0, 0.0), (0.07, 0.04), (0.07, 0.14), (0.0, 0.18)], ["steel_dark", "rib_brass", "brass"])
    # starboard of the nave: the wall at the foot of the stairs
    a0, a1 = fr.A((WALL, 0, Z0)), fr.A((4.5, 0, Z0))
    stack(fr, a0, a1, 0.0, [("plinth", 0.5, 0.06), ({"mat": "panel"}, 2.0, 0.0), ("greeble", 1.0, 0.05), ({"mat": "steel"}, 4.0, 0.0),
                            ("cornice", 0.5, 0.08), ({"mat": "hull"}, 1.8, 0.0)], u0=0.5)


# ============================================================================ the sanctuary bulkhead
def build_bulkhead():
    fr = zface(Z1, 1)                      # a = x, d = metres in front of the end wall
    arch_fill(fr, 0.0, SPRING, VA, "steel", 0.0, col=tint(0.8))
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 2.75, sx * 3.35))
        rect(fr, x0, x1, 0.0, 8.0, "steel", d=0.9)                                          # jamb
        ji = side(sx, 2.75)
        b0, b1 = ji.span(Z1 + 0.4, Z1 + 0.9)
        band_rect(ji, b0, b1, 0.0, 8.0, "girder", vertical=True)
        jo = out_side(sx, 3.35)
        b0, b1 = jo.span(Z1 + 0.4, Z1 + 0.9)
        rect(jo, b0, b1, 0.0, 8.0, "steel", col=tint(0.7))
        e0, e1 = sorted((sx * 2.66, sx * 2.78))
        band_rect(fr, e0, e1, 0.0, 8.0, "rib_brass", d=0.93, vertical=True, v=(0.25, 0.75))
        # the leaf: hull plate, four heavy bands, a stile along the seam
        l0, l1 = sorted((sx * 0.11, sx * 2.75))
        rect(fr, l0, l1, 0.0, 8.0, "hull", d=0.4)
        b0, b1 = sorted((sx * 0.225, sx * 2.675))
        for y in (0.8, 2.7, 4.9, 6.9):
            course(fr, b0, b1, y - 0.15, [(0.4, 0.0), (0.53, 0.04), (0.53, 0.26), (0.4, 0.3)], ["steel_dark", "rivet_strip", "steel_dark"], u0=y * 0.3)
        e = sx * 0.11
        k.quad(fr.P(e, 0.0, 0.3), fr.P(e, 8.0, 0.3), fr.P(e, 8.0, 0.4), fr.P(e, 0.0, 0.4), "steel_dark", face_to=fr.P(e - sx, 4.0, 0.35))
        # bar clamps
        for y in (1.75, 5.85):
            k.box((sx * 2.6, y, Z1 + 0.7), (0.6, 0.85, 0.5), {"*": {"mat": "steel", "col": tint(0.8)}}, skip=("-z",), bevel=0.05)
            for dy in (-0.28, 0.28):
                lathe((sx * 2.6, y + dy, Z1 + 0.95), [(0.07, 0.0), (0.07, 0.03), (0.04, 0.05), (0.0, 0.05)], [{"band": "brass"}, {"band": "brass"}, {"band": "brass"}],
                      n=6, axis=(0, 0, 1), ref=(1, 0, 0))
        # light strips down the jambs: they come up last, with the bus
        bus(True)
        c0, c1 = sorted((sx * 3.0, sx * 3.1))
        band_rect(fr, c0, c1, 1.1, 7.5, "lampstrip", d=0.915, vertical=True, col=(0.62, 0.86, 1.0, 1.0) if not ALARM else ALARM_STRIP)
        bus(False)
        c0, c1 = sorted((sx * 2.96, sx * 3.14))
        band_rect(fr, c0, c1, 1.04, 7.56, "steel_dark", d=0.908, vertical=True)
    # the seam: black, with interlocking teeth
    band_rect(fr, -0.11, 0.11, 0.0, 8.0, "recess", d=0.3, vertical=True)
    sd = 1.0
    for y in (0.75, 2.3, 5.2, 6.45, 7.5):
        k.box((sd * 0.13, y, Z1 + 0.5), (0.52, 0.44, 0.22), {"*": {"band": "steel", "col": tint(0.6)}}, skip=("-z",), bevel=0.035, edge="rib_steel")
        sd = -sd
    # lintel and the two locking bars
    course(fr, -3.35, 3.35, 8.0, [(0.0, 0.0), (1.0, 0.0), (1.0, 0.5), (1.0, 0.9), (1.1, 0.9), (1.1, 1.04), (0.0, 1.04)],
           ["steel_dark", "girder", {"band": "cornice", "v": (0.0, 0.8)}, "steel_dark", "rib_brass", "steel"])
    for y in (1.75, 5.85):
        k.box((0.0, y, Z1 + 0.6), (5.5, 0.44, 0.3), {"+z": "girder", "*": "steel_dark"}, skip=("-z", "-x", "+x"))
    # the painted-out emblem over the lintel, three metres tall, in its brass frame
    if not k.decal_named("paintout_emblem", fr.P(0.0, 10.6, 0.0), fr.n, UP, h=3.0, lift=0.02):
        rect(fr, -0.94, 0.94, 9.1, 12.1, "enamel", d=0.02)
    fp = [fr.P(-1.0, 9.06, 0), fr.P(-1.0, 12.14, 0), fr.P(1.0, 12.14, 0), fr.P(1.0, 9.06, 0)]
    k.sweep(np.array(fp), Profile([(0.0, -0.05), (0.07, -0.03), (0.07, 0.03), (0.0, 0.05)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], smooth=False),
            B=fr.n, closed=True, flip=True)
    rect(fr, -1.0, 1.0, 9.06, 12.14, "steel", d=0.012, col=tint(0.75))
    seal_slab(fr)


def seal_slab(fr):
    """The Order's seal on the lock: a slab of red sealing glass strapped across the seam,
    rows of their small black lettering on it. A rectangle, not a ring: nothing eye-like."""
    x0, x1, y0, y1, df = -1.1, 1.1, 2.6, 4.8, 0.98
    rows = 9
    hrow = (y1 - y0) / rows
    for r in range(rows):
        band_rect(fr, x0, x1, y0 + r * hrow, y0 + (r + 1) * hrow, "od:seal_glass", d=df, u0=r * 0.37, col=(1, 1, 1, 0.6))
    for a, s in ((x0, -1), (x1, 1)):
        k.quad(fr.P(a, y0, df - 0.12), fr.P(a, y1, df - 0.12), fr.P(a, y1, df), fr.P(a, y0, df), "od:seal_glass", face_to=fr.P(a + s, 3.7, df))
    for y, s in ((y0, -1), (y1, 1)):
        k.quad(fr.P(x0, y, df - 0.12), fr.P(x1, y, df - 0.12), fr.P(x1, y, df), fr.P(x0, y, df), "od:seal_glass", face_to=fr.P(0, y + s, df))
    # iron straps: two across the seam, bolted to the leaves
    for y in (3.15, 4.25):
        band_rect(fr, -1.45, 1.45, y - 0.094, y + 0.094, "od:iron_strap", d=df + 0.025, u0=y)
        for a, s in ((-1.45, -1), (1.45, 1)):
            k.quad(fr.P(a, y - 0.094, 0.4), fr.P(a, y + 0.094, 0.4), fr.P(a, y + 0.094, df + 0.025), fr.P(a, y - 0.094, df + 0.025), "od:iron_dark", face_to=fr.P(a + s, y, 0.7))
        for s in (-1, 1):
            k.quad(fr.P(-1.45, y + s * 0.094, 0.4), fr.P(1.45, y + s * 0.094, 0.4), fr.P(1.45, y + s * 0.094, df + 0.025), fr.P(-1.45, y + s * 0.094, df + 0.025), "od:iron_dark",
                   face_to=fr.P(0, y + s, 0.7))
    # an iron frame holds the slab's edges (straps run ACROSS only: a strap down the seam would make a cross)
    for yc in (y0, y1):
        band_rect(fr, x0 - 0.06, x1 + 0.06, yc - 0.06, yc + 0.06, "od:iron_dark", d=df + 0.02, u0=yc * 0.3)
    for sa in (-1, 1):
        w0, w1 = sorted((sa * (x1 - 0.06), sa * (x1 + 0.06)))
        band_rect(fr, w0, w1, y0 + 0.06, y1 - 0.06, "od:iron_dark", d=df + 0.02, vertical=True, u0=sa * 0.1)
        k.quad(fr.P(sa * (x1 + 0.06), y0 - 0.06, df - 0.12), fr.P(sa * (x1 + 0.06), y1 + 0.06, df - 0.12), fr.P(sa * (x1 + 0.06), y1 + 0.06, df + 0.02), fr.P(sa * (x1 + 0.06), y0 - 0.06, df + 0.02),
               "od:iron_dark", face_to=fr.P(sa * 5.0, 3.7, df))
    # standoffs that hold the slab off the leaves
    for a in (-0.95, 0.95):
        for y in (2.78, 4.62):
            k.box(fr.P(a, y, 0.63), (0.18, 0.18, 0.46), {"band": "od:iron_dark"}, skip=("+z", "-z"))
    # the lettering (ink only): a block either side of the seam strap, a line above and below
    for s in (-1, 0, 1):
        k.decal_named("nave:seal_rows", fr.P(s * 0.72, 3.7, df), fr.n, UP, h=0.84, lift=0.003)
    for s in (-1, 1):
        k.decal_named("order_text_2", fr.P(s * 0.5, 2.84, df), fr.n, UP, w=0.78, lift=0.003)
        k.decal_named("order_text_2", fr.P(s * 0.5, 4.565, df), fr.n, UP, w=0.78, lift=0.003)


# ============================================================================ stairs
def build_stairs():
    n, run, rise = 20, 0.45, 0.25
    x0, x1 = RACK, WALL
    for i in range(n):
        y = rise * (i + 1)
        zf, zb = -5.0 - run * i, -5.0 - run * (i + 1)
        up = (6, y + 5, zf)
        k.quad((x0, y, zf), (x1, y, zf), (x1, y, zf - 0.16), (x0, y, zf - 0.16), "tread", face_to=up, u0=i * 0.31)
        k.plane([(x0, y, zf - 0.16), (x1, y, zf - 0.16), (x1, y, zb), (x0, y, zb)], "deck", face_to=up)
        k.quad((x0, y - rise, zf), (x1, y - rise, zf), (x1, y, zf), (x0, y, zf), "steel_dark", face_to=(6, y, zf + 5), u0=i * 0.17)
        k.quad((x0, y - 0.04, zf + 0.004), (x1, y - 0.04, zf + 0.004), (x1, y, zf + 0.004), (x0, y, zf + 0.004), {"band": "brass", "v": (0.1, 0.9)}, face_to=(6, y, zf + 5), u0=i * 0.13)   # brass nosing: the steps read in any light
    # the closed side that looks at the nave, with its stringer
    fr = side(1, RACK)                     # a = z
    poly_on(fr, [(-14.0, 0.0), (-5.0, 0.0), (-5.0, 0.25), (-13.55, 5.0), (-14.0, 5.0)], "steel", col=tint(0.9))
    k.quad(fr.P(-13.55, 4.55, 0.03), fr.P(-5.36, 0.0, 0.03), fr.P(-5.0, 0.25, 0.03), fr.P(-13.55, 5.0, 0.03), "girder", face_to=fr.P(-9, 2.5, 3.0))
    k.quad(fr.P(-13.55, 4.55, 0.0), fr.P(-5.36, 0.0, 0.0), fr.P(-5.36, 0.0, 0.03), fr.P(-13.55, 4.55, 0.03), "steel_dark", face_to=fr.P(-9, 0.0, 0.0))
    handrail((4.15, 0.3, -5.45), (4.15, 5.05, -14.0), posts=8)
    # the berth-power guide line: in the deck from the hatch to the foot of the stairs ...
    for (xa, za), (xb, zb) in (((1.75, -2.6), (6.0, -2.6)), ((6.0, -2.6), (6.0, -4.92))):
        t = unit(v3(xb - xa, 0, zb - za))
        sdir = np.cross(UP, t)
        for w, y, glow in ((0.09, 0.006, False), (0.035, 0.010, True)):
            q = [v3(xa, y, za) - sdir * w - t * w, v3(xb, y, zb) - sdir * w + t * w, v3(xb, y, zb) + sdir * w + t * w, v3(xa, y, za) + sdir * w - t * w]
            if glow:
                glow_quad(q[0], q[1], q[2], q[3], COLD if ALARM else BLUE, v3(xa, 50, za), 0.85)
            else:
                k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=v3(xa, 50, za))
    # ... and up the hull wall: the one light on the stairs when the bus is dead
    hf = side(1, WALL)
    A0, A1 = (-13.8, 6.4), (-5.2, 1.6)
    dv = unit(np.array([A1[0] - A0[0], A1[1] - A0[1]]))
    nv = np.array([-dv[1], dv[0]])
    for w, d, glow in ((0.11, 0.012, False), (0.05, 0.02, True)):
        q = [hf.P(A0[0] - nv[0] * w, A0[1] - nv[1] * w, d), hf.P(A1[0] - nv[0] * w, A1[1] - nv[1] * w, d),
             hf.P(A1[0] + nv[0] * w, A1[1] + nv[1] * w, d), hf.P(A0[0] + nv[0] * w, A0[1] + nv[1] * w, d)]
        if glow:
            glow_quad(q[0], q[1], q[2], q[3], COLD if ALARM else BLUE, hf.P(-9, 4, 3.0), 0.9)
        else:
            k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=hf.P(-9, 4, 3.0))


# ============================================================================ gallery
RAILS = [(-14.05, -14.6), (-15.4, -19.6), (-20.4, -24.6), (-25.4, -29.6), (-30.4, -34.6), (-35.4, -39.6)]
GAP = (-26.0, -28.8)                      # the break in the bridge (alarm)


def build_gallery():
    up, dn = v3(6, 50, -27), v3(6, -50, -27)
    # floor: plate aft and forward, a grate bridge over the cold plant
    for za, zb in ((-14.0, -25.4), (-34.6, -40.4)):
        k.plane([(3.94, GAL, za), (WALL, GAL, za), (WALL, GAL, zb), (3.94, GAL, zb)], "deck", face_to=up)
    spans = [(-25.4, -34.6)] if not ALARM else [(-25.4, GAP[0]), (GAP[1], -34.6)]
    ef = side(1, RACK)
    for za, zb in spans:
        k.plane([(RACK, GAL, za), (WALL, GAL, za), (WALL, GAL, zb), (RACK, GAL, zb)], "grate", 1.0, face_to=up)
        k.plane([(RACK, GAL - 0.3, za), (WALL, GAL - 0.3, za), (WALL, GAL - 0.3, zb), (RACK, GAL - 0.3, zb)], "steel", face_to=dn, col=tint(0.55))
        a0, a1 = ef.span(za, zb)
        band_rect(ef, a0, a1, GAL - 0.3, GAL, "girder", v=(0.2, 0.8))
    for z in (-25.9, -34.1):
        k.box((6.0, 4.5, z), (4.0, 0.4, 0.4), {"+z": "girder", "-z": "girder", "*": "steel_dark"}, skip=("+y", "+x"))
    # the bit of rack front between the head of the stairs and the first pier: a service cabinet
    a0, a1 = ef.span(-14.0, -14.6)
    stack(ef, a0, a1, 0.0, [("plinth", 0.5, 0.05), ({"mat": "enamel"}, 4.07, 0.0)], cap=False)
    course(ef, a0, a1, 0.0, [(0.0, 4.57), (0.06, 4.63), (0.06, 5.0)], ["steel_dark", {"band": "cornice", "v": (0.0, 0.8)}])
    # rails along the edge
    for za, zb in RAILS:
        if ALARM and za == -25.4:
            continue
        handrail((4.2, GAL, za), (4.2, GAL, zb), posts=4 if za - zb > 1 else 2)
    if ALARM:
        handrail((4.2, GAL, GAP[1] - 0.3), (4.2, GAL, -29.6), posts=2)
    handrail((4.0, GAL, -40.3), (5.2, GAL, -40.3), posts=2)
    # the berth-power guide line in the deck: from the head of the stairs along the gallery to the hatch
    gx = 5.6
    runs = [((gx, -14.25), (gx, -34.0)), ((gx, -34.0), (7.22, -34.0))] if not ALARM else \
           [((gx, -14.25), (gx, GAP[0] - 0.12)), ((gx, GAP[1] + 0.12), (gx, -34.0)), ((gx, -34.0), (7.22, -34.0))]
    for (xa, za), (xb, zb) in runs:
        t = unit(v3(xb - xa, 0, zb - za))
        sdir = np.cross(UP, t)
        for w, y, glow in ((0.09, 0.004, False), (0.035, 0.008, True)):
            q = [v3(xa, GAL + y, za) - sdir * w, v3(xb, GAL + y, zb) - sdir * w, v3(xb, GAL + y, zb) + sdir * w, v3(xa, GAL + y, za) + sdir * w]
            if glow:
                glow_quad(q[0], q[1], q[2], q[3], COLD if ALARM else BLUE, v3(xa, GAL + 50, za), 0.85)
            else:
                k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=v3(xa, GAL + 50, za))
    # beams under the ceiling, one per pier, and the two mains that run above the wall
    for z in (-5.0, -10.0, -15.0, -20.0, -25.0, -30.0, -35.0, -40.0):
        k.box((6.25, CEIL - 0.2, z), (3.5, 0.4, 0.35), {"+z": "girder", "-z": "girder", "-y": "rivet_strip", "*": "steel_dark"}, skip=("+y", "+x", "-x"))
    for x, y, r, band, nn in ((7.70, 9.0, 0.16, "pipe_ivory", 8), (7.78, 8.55, 0.09, "pipe_brass", 6)):
        k.pipe([(x, y, Z0 - 0.05), (x, y, -29.7 - r), (x, CEIL + 0.1, -30.3 - r)], r=r, band=band, n=nn, bend=0.3)
        k.pipe([(x, CEIL + 0.1, -37.7 + r), (x, y, -38.3 + r), (x, y, -40.35)], r=r, band=band, n=nn, bend=0.3)
    # soldiers' lockers, resealed with the ward chaplain's tape
    lf = side(1, 7.2)
    a0, a1 = lf.span(-15.58, -19.42)
    band_rect(lf, a0, a1, GAL + 0.2, GAL + 2.2, "locker", us=0.5 / 0.64)
    band_rect(lf, a0, a1, GAL, GAL + 0.2, "steel_dark")
    for zf, nz in ((-15.55, 1), (-19.45, -1)):
        f2 = zface(zf, nz)
        b0, b1 = sorted((f2.A((7.2, 0, zf)), f2.A((WALL, 0, zf))))
        rect(f2, b0, b1, GAL, GAL + 2.2, "steel", col=tint(0.9))
    k.box((7.6, GAL + 2.26, -17.5), (0.86, 0.12, 4.0), {"*": "steel_bare", "+y": "steel_dark"}, skip=("-y", "+x"))
    for i in range(6):
        z = -15.9 - i * 0.64
        tilt = float(rng.uniform(-0.05, 0.05))
        if i == 2:
            # the one whose lining was pulled loose: tape torn, a tongue of cloth out of the door
            k.decal_named("nave:tape_loose", lf.P(lf.Az(z) - 0.2, GAL + 1.12, 0.0), lf.n, UP, h=0.36, lift=0.012)
            c = lf.P(lf.Az(z) + 0.27, GAL + 0.62, 0.0)
            k.quad(c + UP * 0.0 - lf.u * 0.07, c + UP * 0.0 + lf.u * 0.07 + lf.n * 0.05, c + UP * 0.5 + lf.u * 0.04 + lf.n * 0.02, c + UP * 0.5 - lf.u * 0.05, "od:cloth", face_to=c + lf.n)
            continue
        k.decal_named("nave:tape", lf.P(lf.Az(z), GAL + 1.26 + float(rng.uniform(-0.04, 0.04)), 0.0), lf.n, (0, 1, tilt), w=0.6, lift=0.008)


def gallery_wall(fr, a0, a1, y0=GAL):
    return stack(fr, a0, a1, y0, [("plinth", 0.5, 0.06), ({"mat": "panel"}, 2.0, 0.0), ("cornice", 0.5, 0.08), ({"mat": "hull"}, CEIL - y0 - 3.0, 0.0)])


def build_star_wall():
    """The starboard hull wall: beside the stairs, along the gallery, round the gallery hatch (DL8)."""
    fr = side(1, WALL)                     # a = z
    # beside the stairs: hull plating up to the cornice line
    a0, a1 = fr.span(Z0, -14.0)
    stack(fr, a0, a1, 0.0, [({"mat": "hull"}, 7.5, 0.0), ("cornice", 0.5, 0.08), ({"mat": "hull"}, 1.8, 0.0)])
    # along the gallery, either side of the hatch (hole z -31..-37, y 5 up)
    for za, zb in ((-14.0, -31.0), (-37.0, -40.4)):
        a0, a1 = fr.span(za, zb)
        gallery_wall(fr, a0, a1)
    for z in (-5.0, -10.0, -15.0, -20.0, -25.0, -30.0, -38.0):
        pilaster(fr, z, 0.0 if z > -14 else GAL, CEIL - 0.4)
    # the forward end of the gallery: the end of the upper register
    f2 = zface(-40.4, 1)
    gallery_wall(f2, 5.2, WALL)
    k.decal_named("nave:st_berths", f2.P(6.6, GAL + 3.25, 0.0), f2.n, UP, w=2.3, lift=0.006, col=(1, 1, 1, 0.75))
    # the hatch's portal: a low round arch under the gallery ceiling, 20 cm clear of the door
    pf = side(1, 7.34)
    spring = GAL + 1.3
    pts = arch_pts(6.6, 3.3, 8)
    ac = pf.Az(-34.0)
    for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
        poly_on(pf, [(ac + xa, spring + ya), (ac + xb, spring + yb), (ac + xb, CEIL), (ac + xa, CEIL)], "steel", col=tint(0.9))
    path = [(7.8, GAL, -34.0 - 3.3)] + [(7.8, spring + y, -34.0 + x) for x, y in pts] + [(7.8, GAL, -34.0 + 3.3)]
    k.sweep(np.array(path), Profile([(-0.5, 0.0), (-0.5, 0.12), (-0.5, 0.32), (-0.42, 0.4), (0.0, 0.4)],
                                    [{"band": "brass"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "steel_dark"}], smooth=False),
            B=(1, 0, 0), toward=(7.8, GAL + 2.0, -34.0))
    for zf, nz in ((-30.7, 1), (-37.3, -1)):
        f3 = zface(zf, nz)
        b0, b1 = sorted((f3.A((7.3, 0, zf)), f3.A((WALL, 0, zf))))
        rect(f3, b0, b1, GAL, CEIL, "steel", col=tint(0.8))
    # under the bridge: hull plating behind the cold plant
    a0, a1 = fr.span(-25.4, -34.6)
    rect(fr, a0, a1, 0.0, GAL - 0.3, "hull", col=tint(0.9))
    dn = v3(6, -50, -20)
    k.plane([(4.44, CEIL, Z0), (WALL, CEIL, Z0), (WALL, CEIL, -40.4), (4.44, CEIL, -40.4)], "steel", face_to=dn, col=tint(0.6))


# ============================================================================ the crossing: port arm (the way to the hold)
def build_port_arm():
    fr = side(-1, WALL)                    # the hull wall x = -8; a = -z
    a0, a1 = fr.span(-25.4, -34.6)
    ac = 30.0
    hw, spring, rise = 3.35, 5.0, 3.7
    arch = arch_pts(2 * hw, rise, 8)
    # wall outside the portal
    for b0, b1 in ((a0, ac - hw), (ac + hw, a1)):
        stack(fr, b0, b1, 0.0, [("plinth", 0.5, 0.06), ({"mat": "hull"}, CEIL - 0.5, 0.0)], cap=False)
    for (xa, ya), (xb, yb) in zip(arch[:-1], arch[1:]):
        poly_on(fr, [(ac + xa, spring + ya), (ac + xb, spring + yb), (ac + xb, CEIL), (ac + xa, CEIL)], "hull")
    # inside it: jamb strips beside the door hole (z -27..-33, y 0..6) and an enamel tympanum over it
    pts = [(-hw, 0.0)] + [(x, spring + y) for x, y in arch] + [(hw, 0.0)]
    ins = []
    for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
        ins.append((xa, ya))
        for xe in (-3.0, 3.0):
            if xa < xe < xb:
                ins.append((xe, ya + (yb - ya) * (xe - xa) / (xb - xa)))
    ins.append(pts[-1])
    for (xa, ya), (xb, yb) in zip(ins[:-1], ins[1:]):
        if abs(xb - xa) < 1e-6:
            continue
        if abs((xa + xb) / 2) > 3.0:
            poly_on(fr, [(ac + xa, 0.0), (ac + xb, 0.0), (ac + xb, yb), (ac + xa, ya)], "steel")
        else:
            poly_on(fr, [(ac + xa, 6.0), (ac + xb, 6.0), (ac + xb, yb), (ac + xa, ya)], "enamel")
    course(fr, ac - 3.1, ac + 3.1, 6.0, [(0.0, 0.0), (0.08, 0.04), (0.08, 0.24), (0.0, 0.28)], ["steel_dark", "rib_brass", "brass"])
    k.decal_named("nave:st_hold", fr.P(ac, 7.05, 0.0), fr.n, UP, w=1.7, lift=0.006, col=(0.25, 0.28, 0.34, 0.9))
    # two moulded orders round the opening
    path = [fr.P(ac - hw, 0.0, 0.0), fr.P(ac - hw, spring, 0.0)] + [fr.P(ac + x, spring + y, 0.0) for x, y in arch[1:-1]] + [fr.P(ac + hw, spring, 0.0), fr.P(ac + hw, 0.0, 0.0)]
    sweep_on(path, [(0.0, 0.0), (0.45, 0.0), (0.5, 0.05), (0.5, 0.33), (0.3, 0.4), (0.3, 0.62), (0.2, 0.72), (0.0, 0.72)],
             [{"band": "girder"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "steel_dark"}, {"band": "rib_steel"}, {"band": "brass"}, {"band": "steel"}],
             fr.n, fr.P(ac, 60.0, 0.0))
    # threshold strip (berth power) and the floor guides that come up with the bus
    for w, y, glow in ((0.16, 0.004, False), (0.07, 0.008, True)):
        q = [(-7.25 - w, y, -27.0), (-7.25 - w, y, -33.0), (-7.25 + w, y, -33.0), (-7.25 + w, y, -27.0)]
        if glow:
            glow_quad(q[0], q[1], q[2], q[3], BLUE, (-7.25, 50, -30), 0.8)
        else:
            k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=(-7.25, 50, -30))
    bus(True)
    for dz in (-1.3, 1.3):
        z = -30.0 + dz
        k.quad((-4.0, 0.004, z + 0.07), (-7.0, 0.004, z + 0.07), (-7.0, 0.004, z - 0.07), (-4.0, 0.004, z - 0.07), "lampstrip", face_to=(-5.5, 50, z), col=STRIP)
    bus(False)
    k.pipe([(-7.7, 9.3, -25.45), (-7.7, 9.3, -34.55)], r=0.2, band="pipe_ivory", n=8)
    # the two side walls: the ends of the racks, with the upper register above
    for zf, nz in ((-25.4, -1), (-34.6, 1)):
        f2 = zface(zf, nz)
        b0, b1 = sorted((f2.A((-WALL, 0, zf)), f2.A((-4.5, 0, zf))))
        stack(f2, b0, b1, 0.0, [("plinth", 0.5, 0.06), ({"mat": "panel"}, 2.0, 0.0), ("greeble", 1.0, 0.05), ({"mat": "enamel"}, 1.07, 0.0)], u0=0.5 if nz > 0 else 0.375, cap=False)
        course(f2, b0, b1, 0.0, [(0.0, 4.57), (0.06, 4.63), (0.06, 5.0), (0.0, 5.0)], ["steel_dark", {"band": "cornice", "v": (0.0, 0.8)}, "steel"])
        c0, c1 = sorted((f2.A((-WALL, 0, zf)), f2.A((-5.1, 0, zf))))
        stack(f2, c0, c1, GAL, [({"mat": "steel"}, 3.0, 0.0), ("conduit", 0.25, 0.04), ({"mat": "steel", "col": tint(0.8)}, 1.55, 0.0)])
    dn = v3(-6, -50, -30)
    k.plane([(-4.44, CEIL, -25.4), (-WALL, CEIL, -25.4), (-WALL, CEIL, -34.6), (-4.44, CEIL, -34.6)], "steel", face_to=dn, col=tint(0.6))
    # the Lit Door on the pier beside the way to the hold, painted out by the Order
    k.decal_named("paintout_emblem", (-4.0, 1.78, -34.6), (0, 0, 1), UP, h=1.42, lift=0.006)


# ============================================================================ the crossing: starboard arm (the cold plant)
def build_cold_plant():
    # two coolant tanks: bone enamel, frosted to the knee, a blue level ring each
    ring = COLD if ALARM else ICE
    for z in (-31.5, -33.6):
        c = (6.5, 0.0, z)
        nodes = [(0.9, 0.0), (0.97, 0.1), (0.95, 0.3), (0.95, 1.1), (0.95, 1.46), (0.985, 1.48), (0.985, 1.6), (0.95, 1.62), (0.95, 3.0), (0.66, 3.5), (0.14, 3.62)]
        segs = [{"band": "steel_dark"}, {"band": "steel_bare"}, {"band": "nave:rime", "v": (1.0, 0.0)}, {"band": "enamel"}, {"band": "brass"},
                {"mat": GLOW, "vs": 1.0, "col": tuple(v * 0.55 for v in ring) + (1.0,)}, {"band": "brass"}, {"band": "enamel"}, {"band": "rib_brass"}, {"band": "steel_bare"}]
        lathe(c, nodes, segs, n=12)
        k.pipe([(6.5, 3.55, z), (6.5, 4.1, z), (7.7, 4.1, z)], r=0.12, band="nave:rime_pipe", n=6, bend=0.2)
    # mains along the hull wall, the pump, a valve chest between the tanks
    k.pipe([(7.7, 4.1, -25.45), (7.7, 4.1, -34.55)], r=0.2, band="nave:rime_pipe", n=8)
    k.pipe([(7.75, 0.5, -25.45), (7.75, 0.5, -34.55)], r=0.14, band="pipe_ivory", n=7)
    k.box((7.4, 0.6, -26.6), (1.0, 1.2, 1.4), {"-x": {"band": "greeble"}, "+z": {"band": "vent"}, "-z": {"band": "vent"}, "+y": {"mat": "steel"}}, skip=("-y", "+x"), bevel=0.04)
    pf = side(1, 6.9)
    a = pf.Az(-26.6)
    glow_rect(pf, a - 0.3, a + 0.3, 1.06, 1.12, ring, d=0.012, gain=0.6)
    mf = side(1, 7.3)
    a0, a1 = mf.span(-32.1, -33.0)
    band_rect(mf, a0, a1, 0.9, 1.9, "greeble", u0=0.5125)
    k.box((7.65, 1.4, -32.55), (0.7, 1.0, 0.9), {"*": "steel_dark", "+y": "steel_bare"}, skip=("-x", "+x", "-y"))
    k.box((7.65, 0.45, -32.55), (0.5, 0.9, 0.6), "steel_dark", skip=("+x", "-y", "+y"))
    # hoses into the rack walls
    hoses = [[(6.3, 2.4, -34.3), (6.1, 2.7, -34.45), (5.7, 2.9, -34.62)], [(6.9, 2.0, -34.35), (7.0, 1.4, -34.5), (6.8, 1.0, -34.62)],
             [(7.7, 4.0, -26.1), (7.3, 3.6, -25.75), (6.9, 3.3, -25.38)], [(7.7, 4.0, -25.9), (7.6, 3.2, -25.6), (7.4, 2.6, -25.38)],
             [(6.5, 2.2, -32.2), (6.9, 2.5, -32.55), (6.5, 2.2, -32.9)]]
    for h in hoses:
        k.pipe(h, r=0.06, band="hose", n=6, bend=0.25, caps=None)
        for p in (h[0], h[-1]):
            if abs(p[2] + 25.38) < 0.05 or abs(p[2] + 34.62) < 0.05:
                nz = 1 if p[2] < -30 else -1
                lathe((p[0], p[1], p[2] + nz * 0.02), [(0.11, 0.0), (0.11, 0.04), (0.075, 0.07)], [{"band": "brass"}, {"band": "brass"}], n=6, axis=(0, 0, nz), ref=(1, 0, 0))
    # the rack ends that close the arm, fore and aft
    for zf, nz in ((-25.4, -1), (-34.6, 1)):
        f2 = zface(zf, nz)
        b0, b1 = sorted((f2.A((WALL, 0, zf)), f2.A((4.5, 0, zf))))
        stack(f2, b0, b1, 0.0, [("plinth", 0.5, 0.06), ({"mat": "steel"}, 2.5, 0.0), ("vent", 0.5, 0.04), ({"mat": "steel"}, 1.2, 0.0)], u0=0.3)
    # ice: a sheet on the deck, rime on the walls, icicles under the main and the bridge beam
    D = k.decal_named
    D("nave:ice_sheet", (6.25, 0.0, -32.3), UP, (0, 0, 1), w=3.7, lift=0.006)
    D("nave:ice_sheet", (5.3, 0.0, -30.3), UP, (1, 0, 0.3), w=2.0, lift=0.007, col=(1, 1, 1, 0.8))
    D("nave:rime_patch", (WALL, 1.1, -32.6), (-1, 0, 0), UP, w=2.6, lift=0.008)
    D("nave:rime_patch", (WALL, 2.6, -29.6), (-1, 0, 0), UP, w=1.8, lift=0.008, col=(1, 1, 1, 0.7))
    D("nave:rime_patch", (6.3, 0.95, -34.6), (0, 0, 1), UP, w=2.2, lift=0.008)
    D("nave:rime_patch", (6.6, 0.8, -25.4), (0, 0, -1), UP, w=1.6, lift=0.008, col=(1, 1, 1, 0.6))
    D("nave:icicles", (7.7, 3.9 - 0.25, -32.4), (-1, 0, 0), UP, w=1.6, lift=0.0)
    D("nave:icicles", (7.7, 3.9 - 0.2, -29.6), (-1, 0, 0), UP, w=1.3, lift=0.0)
    D("nave:icicles", (6.3, 4.3 - 0.22, -34.1), (0, 0, 1), UP, w=1.4, lift=0.0)
    D("nave:st_cold", (4.9, 0.0, -27.2), UP, (1, 0, 0), w=1.6, lift=0.006, col=(1, 1, 1, 0.7))


# ============================================================================ the ward dais, its corona, the ward master's desk
def oct_pts(r, y):
    return [DAIS + v3(math.cos(a) * r, y, math.sin(a) * r) for a in (2 * math.pi * i / 8 + math.pi / 8 for i in range(8))]


def build_dais():
    hi, lo, inl, nose = oct_pts(2.5, 0.4), oct_pts(3.3, 0.0), oct_pts(1.9, 0.4), oct_pts(2.57, 0.365)
    up = DAIS + UP * 50.0
    for i in range(8):
        j = (i + 1) % 8
        k.plane([lo[i], lo[j], nose[j], nose[i]], "deck", face_to=up)
    ribbon(nose + [nose[0]], hi + [hi[0]], "brass", face_to=up)
    ribbon(hi + [hi[0]], inl + [inl[0]], {"band": "nave:runner", "v": (1.0, 0.62)}, face_to=up, col=RUNNER)
    k.plane(inl, "deck", face_to=up, col=tint(0.9))
    # light strips inside the rim: they come up with the bus (zone 4)
    bus(True)
    for i in range(8):
        j = (i + 1) % 8
        mid = (hi[i] + hi[j]) / 2.0
        out = unit((mid - DAIS) * v3(1, 0, 1))
        t = unit(hi[j] - hi[i])
        c = mid - out * 0.2 + UP * 0.004
        k.quad(c - t * 0.75 + out * 0.04, c + t * 0.75 + out * 0.04, c + t * 0.75 - out * 0.04, c - t * 0.75 - out * 0.04, "lampstrip", face_to=up, col=STRIP)
    bus(False)


def build_corona():
    """A ring of eight lamp segments hung over the dais on four rods: dark until the bus is up."""
    c0 = DAIS + UP * 6.2
    lit = ("+z", "-z", "-y")
    for i in range(8):
        a = 2 * math.pi * i / 8
        dirv = v3(math.cos(a), 0, math.sin(a))
        Bm = yaw_basis(-a + math.pi / 2)
        c = c0 + dirv * 2.2
        spec = {"+z": {"band": "lancets", "v": (0.14, 0.86)}, "-z": {"band": "lancets", "v": (0.14, 0.86)}, "-y": {"band": "light_bar"}, "*": "brass"}
        bus(True)
        k.box(c, (1.84, 0.32, 0.14), spec, basis=Bm, skip=("+y", "+x", "-x"), col=None if not ALARM else (1.0, 0.25, 0.2, 1.0))
        bus(False)
        k.box(c, (1.84, 0.32, 0.14), spec, basis=Bm, skip=lit)
        a2 = a + math.pi / 8
        fc = c0 + v3(math.cos(a2), 0, math.sin(a2)) * 2.385
        lathe(fc, [(0.0, -0.36), (0.055, -0.2), (0.075, 0.0), (0.05, 0.2), (0.0, 0.44)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=5)
    for i in range(4):
        a = 2 * math.pi * i / 4 + math.pi / 4
        q = DAIS + v3(math.cos(a), 0, math.sin(a)) * 2.2
        tx, tz = q[0] * 0.72, q[2] + (DAIS[2] - q[2]) * 0.28
        k.pipe([(q[0], 6.36, q[2]), (tx, vault_y(tx) - 0.03, tz)], r=0.026, band="chain", n=5, caps=None)
        lathe((tx, vault_y(tx) - 0.02, tz), [(0.0, -0.14), (0.05, -0.1), (0.1, -0.02), (0.1, 0.0)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=6)


def build_desk():
    """The ward master's desk behind the log terminal: his berth board, a cold cup, the stool pushed back."""
    x0, x1 = 0.45, 1.45
    zf, zo = -25.3, -25.8                  # zf: the high edge, toward the hatch; zo: where he sat
    ylo, yhi, zs = 1.18, 1.30, -25.42
    f_front = zface(zf, 1)                 # looks at the hatch; a = x
    band_rect(f_front, x0, x1, 0.4, yhi, "greeble", u0=0.0, v=(0.05, 0.95))
    f_op = zface(zo, -1)                   # looks at the bulkhead; a = -x
    stack(f_op, -x1, -x0, 0.4, [("vent", 0.5, 0.0), ("rivet_strip", ylo - 0.9, 0.0)], cap=False)
    for x, s in ((x0, -1), (x1, 1)):
        P = [(x, 0.4, zo), (x, 0.4, zf), (x, yhi, zf), (x, yhi, zs), (x, ylo, zo)]
        k.plane(P, "steel", face_to=(x + s * 5, 0.8, -25.55))
    # the sloped top is the berth board: one small steady lamp for every berth of his watch
    k.quad((x1 - 0.02, ylo, zo + 0.01), (x0 + 0.02, ylo, zo + 0.01), (x0 + 0.02, yhi, zs), (x1 - 0.02, yhi, zs), {"band": "nave:board", "us": 1.0 / 0.96}, face_to=(0.95, 5.0, -27.0), col=(0.55, 0.78, 1.0, 1.0))
    k.quad((x1, yhi, zs), (x0, yhi, zs), (x0, yhi, zf), (x1, yhi, zf), "steel_bare", face_to=(0.95, 5.0, -25.4))
    # the cold cup and his log book on the shelf
    cc = v3(0.66, yhi, -25.36)
    lathe(cc, [(0.032, 0.0), (0.04, 0.09)], [{"band": "enamel"}], n=7)
    lathe(cc, [(0.04, 0.09), (0.033, 0.08), (0.0, 0.075)], [{"band": "brass"}, {"band": "recess"}], n=7)
    k.decal_named("nave:cup_ring", cc + v3(0.13, 0.0, 0.005), UP, (0, 0, 1), w=0.085, lift=0.002)
    k.box((1.18, yhi + 0.017, -25.36), (0.24, 0.034, 0.1), {"*": "oxblood", "-x": "enamel", "+x": "enamel"}, skip=("-y",), basis=yaw_basis(0.12))
    # the stool: pushed back from the desk and left half turned
    sc = v3(0.98, 0.4, -26.03)
    lathe(sc, [(0.2, 0.0), (0.2, 0.025), (0.05, 0.06), (0.04, 0.44), (0.09, 0.47)], [{"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "pipe_iron"}, {"band": "steel_dark"}], n=7)
    lathe(sc + UP * 0.47, [(0.19, 0.0), (0.205, 0.03), (0.19, 0.075), (0.0, 0.085)], [{"band": "steel_dark"}, {"band": "oxblood"}, {"band": "oxblood"}], n=8)
    ref = v3(math.sin(0.7), 0, -math.cos(0.7))
    k.lathe(sc + UP * 0.66, [(0.2, 0.0), (0.2, 0.26)], [{"band": "oxblood"}], n=4, arc=(-0.9, 0.9), ref=ref, flip=True)
    lathe(sc + UP * 0.66, [(0.215, 0.26), (0.215, 0.0)], [{"band": "steel_dark"}], n=4, arc=(-0.9, 0.9), ref=ref)
    for da in (-0.6, 0.6):
        d2 = v3(math.sin(0.7 + da), 0, -math.cos(0.7 + da))
        k.pipe([sc + UP * 0.5 + d2 * 0.17, sc + UP * 0.7 + d2 * 0.207], r=0.014, band="pipe_iron", n=4, caps=None)


# ============================================================================ lamp fittings
ALARM_STRIP = (1.0, 0.22, 0.16, 0.8)      # what the bus strips show under the alarm
STRIP = (0.45, 0.76, 1.0, 0.42) if not ALARM else ALARM_STRIP          # the cool floor guide strips


def bus(on=True):
    """Lamps on the main bus (their glow follows the bay's zone). The alarm state has no circuit."""
    if not ALARM:
        k.circuit(on)


def lantern(x, z, y_top, y_lamp, s=1.6):
    """Pendant lantern on a chain: brass roof, eight-sided glass (on the bus), brass foot."""
    k.pipe([(x, y_top, z), (x, y_lamp + 0.62 * s, z)], r=0.024, band="chain", n=5, caps=None)
    c = (x, y_lamp, z)
    lathe(c, [(0.03 * s, 0.62 * s), (0.07 * s, 0.56 * s), (0.3 * s, 0.4 * s), (0.33 * s, 0.34 * s), (0.27 * s, 0.32 * s)],
          [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}, {"band": "steel_dark"}], n=8)
    bus(True)
    glow_lathe(c, [(0.2 * s, -0.12 * s), (0.27 * s, 0.0), (0.27 * s, 0.32 * s)], BUS_LAMP, n=8)
    bus(False)
    lathe(c, [(0.0, -0.36 * s), (0.05 * s, -0.3 * s), (0.08 * s, -0.2 * s), (0.22 * s, -0.14 * s), (0.22 * s, -0.1 * s)],
          [{"band": "brass"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=8)
    for i in range(8):
        a = math.pi / 8 + i * math.pi / 4
        px, pz = x + math.cos(a) * 0.285 * s, z + math.sin(a) * 0.285 * s
        k.box((px, y_lamp + 0.11 * s, pz), (0.028 * s, 0.46 * s, 0.028 * s), "brass", skip=("+y", "-y"), basis=yaw_basis(-a))


def sconce_on(fr, a, y, d0=0.0):
    """A half lantern on a wall frame (its back plate d0 off the frame's plane). Returns the lamp's point."""
    band_rect(fr, a - 0.11, a + 0.11, y - 0.32, y + 0.34, "brass", d=d0 + 0.012, vertical=True)
    c = fr.P(a, y - 0.14, d0 + 0.03)
    arc = (-math.pi / 2, math.pi / 2)
    lathe(c, [(0.03, -0.11), (0.1, -0.02), (0.1, 0.0)], [{"band": "brass"}, {"band": "rib_brass"}], n=4, arc=arc, ref=fr.n)
    bus(True)
    lathe(c, [(0.085, 0.0), (0.085, 0.3)], {"mat": GLOW, "vs": 1.0}, n=4, arc=arc, ref=fr.n, smooth=True, col=tuple(BUS_LAMP) + (1.0,))
    bus(False)
    lathe(c, [(0.1, 0.3), (0.1, 0.33), (0.03, 0.43)], [{"band": "rib_brass"}, {"band": "brass"}], n=4, arc=arc, ref=fr.n)
    return fr.P(a, y, d0 + 0.16)


def sconce(sx, z, y=4.5):
    """A half lantern on the front of a pier shaft."""
    fr = side(sx, HALF - 0.4)
    return sconce_on(fr, fr.Az(z), y)


LOST = (2, 6, 8)                          # bays whose lantern has come down (alarm)
LANTERNS = []                             # (zone, lamp centre), filled by build_fittings
SCONCES = []


def lantern_spots():
    out = []
    for i, (za, zb) in enumerate(BAYS):
        if i in (4, 10):
            continue
        for z in ([(za + zb) / 2.0] if i != CROSS else [-27.5, -32.5]):
            out.append((i, -3.125 if i == 0 else z))
    return out


def build_fittings():
    for i, z in lantern_spots():
        y_top = SPRING + RISE - 0.3
        if ALARM and i in LOST:
            k.pipe([(0, y_top, z), (0.05, y_top - 1.1, z + 0.04)], r=0.024, band="chain", n=5, caps=None)      # what is left of the chain
            continue
        lantern(0.0, z, y_top, 10.35)
        LANTERNS.append((i, v3(0.0, 10.5, z)))
    for z in PIERS + [-30.0]:
        for sx in (-1, 1):
            if z == -30.0 and sx < 0:
                continue
            SCONCES.append((bay_zone(z + 0.1), sconce(sx, z), 42.0))
    # the aisle behind the starboard arcade: half lanterns on the backs of the piers (stairs, gallery, bridge) ...
    fo = out_side(1, 4.5)
    for z, y in ((-5.0, 3.1), (-10.0, 5.5), (-15.0, 7.4), (-20.0, 7.4), (-25.0, 7.4), (-30.0, 7.4), (-35.0, 7.4), (-40.0, 7.4)):
        SCONCES.append((bay_zone(z + 0.1), sconce_on(fo, fo.Az(z), y), 85.0))
    # ... and one either side of the gallery hatch
    hf = side(1, WALL)
    for z in (-30.0, -38.0):
        SCONCES.append((bay_zone(z + 0.1), sconce_on(hf, hf.Az(z), GAL + 2.3, d0=0.12), 60.0))
    SCONCES.append((CROSS, sconce_on(hf, hf.Az(-28.4), 2.9), 55.0))                 # the cold plant's work lamps, under the bridge:
    SCONCES.append((CROSS, sconce_on(hf, hf.Az(-32.55), 2.95), 48.0))               # this one behind the tanks rims them and shows the main
    # floor guide strips either side of the runner (not in the dais bay)
    bus(True)
    for i, (za, zb) in enumerate(BAYS):
        if i == 4:
            continue
        z0, z1 = za - 0.2, zb + 0.2
        if i == CROSS:
            z0 = -26.95
        for sx in (-1, 1):
            k.quad((sx * 1.40, 0.004, z0), (sx * 1.40, 0.004, z1), (sx * 1.50, 0.004, z1), (sx * 1.50, 0.004, z0), "lampstrip", face_to=(sx * 1.45, 50, z0), col=STRIP)
    bus(False)


# ============================================================================ decals and wear
def build_decals():
    D = k.decal_named
    # ---- the deck: bay numbers in front of the racks, walk-line wear, where things are
    n = 0
    for i, (za, zb) in enumerate(BAYS):
        zc = (za + zb) / 2.0
        for sx in (-1, 1):
            if not has_pods(sx, i):
                continue
            n += 1
            D("num_%02d_w" % (1 + (n - 1) % 12), (sx * 2.75, 0.0, zc), UP, (sx, 0, 0), h=0.34, lift=0.005, col=(1, 1, 1, 0.55))
    D("nave:st_berths", (-2.55, 0.0, -2.5), UP, (0, 0, -1), w=2.2, lift=0.005, col=(1, 1, 1, 0.6))
    D("nave:st_way_out", (0.0, 0.02, -2.7), UP, (0, 0, 1), w=1.5, lift=0.005, col=(0.3, 0.33, 0.4, 0.8))
    D("nave:st_ward", (0.0, 0.02, -19.9), UP, (0, 0, -1), w=1.3, lift=0.005, col=(0.3, 0.33, 0.4, 0.8))
    D("nave:st_gallery", (WALL, 2.3, -3.0), (-1, 0, 0), UP, w=1.9, lift=0.006, col=(1, 1, 1, 0.7))
    # (an arrow decal points along its text direction, up x normal: the stair arrow climbs towards -z)
    D("arrow_w", (WALL, 2.85, -3.0), (-1, 0, 0), (0, -0.87, -0.49), w=0.8, lift=0.006, col=(1, 1, 1, 0.7))
    D("nave:st_gallery", (6.0, GAL, -14.9), UP, (0, 0, -1), w=1.8, lift=0.005, col=(1, 1, 1, 0.5))
    D("nave:st_way_out", (WALL, GAL + 3.42, -28.6), (-1, 0, 0), UP, w=1.5, lift=0.006, col=(1, 1, 1, 0.75))        # from the gallery hatch: the hangar is aft
    D("arrow_w", (WALL, GAL + 3.42, -27.3), (-1, 0, 0), UP, w=0.7, lift=0.006, col=(1, 1, 1, 0.75))
    D("nave:st_way_out", (6.7, GAL, -23.4), UP, (0, 0, 1), w=1.3, lift=0.005, col=(1, 1, 1, 0.9))
    D("arrow_w", (6.7, GAL, -22.3), UP, (1, 0, 0), w=0.7, lift=0.005, col=(1, 1, 1, 0.9))
    for z, nm, w, a in ((-6.5, "scuff_1", 2.2, 0.8), (-15.8, "scuff_2", 1.6, 0.7), (-20.2, "scuff_1", 2.4, 0.9), (-28.4, "scuff_2", 1.8, 0.7), (-36.0, "scuff_1", 2.2, 0.7),
                        (-47.0, "scuff_2", 1.5, 0.6), (-56.6, "scuff_1", 2.4, 0.9)):
        D(nm, (float(rng.uniform(-0.5, 0.5)), 0.02, z), UP, (1, 0, float(rng.uniform(-0.3, 0.3))), w=w, lift=0.004, col=(1, 1, 1, a))
    D("scuff_1", (5.6, 0.0, -4.3), UP, (1, 0, 0), w=2.4, lift=0.004)
    D("scuff_2", (-5.9, 0.0, -30.2), UP, (0, 0, 1), w=1.9, lift=0.004)
    D("oil_2", (6.4, 0.0, -27.4), UP, (0.3, 0, 1), w=0.9, lift=0.004)
    D("oil_3", (5.0, 0.0, -3.2), UP, (0, 0, 1), w=1.2, lift=0.004, col=(1, 1, 1, 0.6))
    # ---- dust at the feet of the racks, leaks under the cornice of the stair wall, rust on the bulkhead
    for i, (za, zb) in enumerate(BAYS):
        for sx in (-1, 1):
            if has_pods(sx, i) and (i + (sx > 0)) % 2 == 0:
                RF = side(sx, RACK)
                a0, a1 = RF.span(za, zb)
                D("dust_edge", RF.P((a0 + a1) / 2 + float(rng.uniform(-0.6, 0.6)), 0.24, 0.05), RF.n, UP, w=2.0, lift=0.004, col=(1, 1, 1, 0.5))
    hf = side(1, WALL)
    for z, nm, hgt in ((-3.4, "leak_2", 2.2), (-8.1, "leak_3", 2.6), (-12.2, "leak_1", 1.6), (-22.2, "leak_4", 1.7), (-28.0, "leak_2", 1.6)):
        y = 7.5 if z > -14 else 9.5
        D(nm, hf.P(hf.Az(z), y - hgt / 2.0, 0.0), hf.n, UP, h=hgt, lift=0.005, col=(1, 1, 1, 0.7))
    bf = zface(Z1, 1)
    D("rust_1", bf.P(-1.6, 1.25, 0.4), bf.n, UP, w=0.8, lift=0.005, col=(1, 1, 1, 0.8))
    D("rust_2", bf.P(1.5, 3.3, 0.4), bf.n, UP, w=1.0, lift=0.005, col=(1, 1, 1, 0.7))
    D("leak_3", bf.P(-2.2, 6.75 - 1.2, 0.4), bf.n, UP, h=2.4, lift=0.005, col=(1, 1, 1, 0.6))
    D("leak_1", bf.P(1.9, 4.75 - 0.6, 0.4), bf.n, UP, h=1.2, lift=0.005, col=(1, 1, 1, 0.6))
    D("nave:st_sanctuary", bf.P(0.0, 8.26, 1.0), bf.n, UP, w=2.4, lift=0.005, col=(1, 1, 1, 0.6))
    # ---- the Order was here: notices on the bulkhead jambs, paint over the ship's marks
    D("order_text_3", bf.P(-3.05, 2.2, 0.9), bf.n, UP, w=0.42, lift=0.005)
    D("order_text_1", bf.P(3.05, 1.9, 0.9), bf.n, UP, w=0.5, lift=0.005)
    hw = zface(Z0, -1)
    D("paintout_2", hw.P(hw.A((6.2, 0, Z0)), 4.1, 0.0), hw.n, UP, w=1.0, lift=0.006)
    D("paintout_1", hf.P(hf.Az(-8.8), 3.3, 0.0), hf.n, UP, w=1.7, lift=0.006, col=(1, 1, 1, 0.9))
    # ---- small human things: a picture or a note stuck inside a few of the glasses, a tally under one berth
    lows = [b for b in BERTHS if not b["upper"]]
    for j, b in enumerate(lows):
        if j % 7 == 3 or b["scan"]:
            RF = b["RF"]
            nm = "nave:card_picture" if (j % 2 == 0 or b["scan"]) else "nave:card_note"
            D(nm, RF.P(b["ac"] - b["hd"] * 0.66, b["y0"] + 0.44, -0.03), RF.n, (float(rng.uniform(-0.15, 0.15)), 1, 0), w=0.11, lift=0.004)
    sb = [b for b in lows if b["scan"]]
    if sb:
        RF = sb[0]["RF"]
        D("tally_marks", RF.P(sb[0]["ac"] + 0.55, 0.61, 0.0), RF.n, UP, w=0.3, lift=0.004, col=(1, 1, 1, 0.8))
    if ALARM:
        D("scorch_1", (-1.3, 0.02, -10.2), UP, (0, 0, 1), w=2.6, lift=0.006)
        D("scorch_1", (1.7, 0.0, -18.3), UP, (1, 0, 0), w=2.4, lift=0.006)
        D("scorch_3", (-0.9, 0.02, -41.0), UP, (0, 0, 1), w=2.0, lift=0.006)
        D("scorch_2", (5.6, 0.0, -27.9), UP, (0, 0, 1), w=1.6, lift=0.008)
        D("handprint_soot", side(-1, RACK).P(side(-1, RACK).Az(-16.4), 1.5, 0.05), (1, 0, 0), UP, w=0.2, lift=0.004)


# ============================================================================ effects (anchors only; scripts/art/fx2.gd draws them)
def build_fx():
    A = k.anchor
    lamp = list(BUS_LAMP)
    for i, c in LANTERNS:
        zkw = {} if ALARM else {"zone": i}
        A("halo", c, (0, -1, 0), color=lamp, size=2.6, **zkw)
        A("dust", (0.0, 5.6, c[2]), (0, 1, 0), size=[3.4, 8.0, 3.4], color=[1.0, 0.8, 0.55] if not ALARM else [1.0, 0.3, 0.2], count=12, **zkw)
    for i, p, _ in SCONCES:
        A("halo", p, (0, 0, 1), color=lamp, size=0.7, **({} if ALARM else {"zone": i}))
    A("halo", DAIS + v3(0, 6.05, 0), (0, -1, 0), color=lamp, size=5.2, energy=0.8, **({} if ALARM else {"zone": 4}))
    A("dust", DAIS + v3(0, 3.2, 0), (0, 1, 0), size=[4.4, 5.0, 4.4], color=[1.0, 0.75, 0.45] if not ALARM else [1.0, 0.3, 0.2], count=16)
    # berth power: what glows when the bus is dead
    A("halo", (0.0, 1.9, -24.8), (0, 0, 1), color=list(AMBER), size=1.9, energy=0.8)
    if not ALARM:
        A("lamp", (0.0, 2.2, -24.2), color=[1.0, 0.58, 0.22], energy=0.9, range=7.0)
        for z in (-31.5, -33.6):
            A("halo", (5.45, 1.55, z), (-1, 0, 0), color=list(ICE), size=1.5, energy=0.8)
        A("halo", (6.86, 1.09, -26.6), (-1, 0, 0), color=list(ICE), size=0.8)
        A("lamp", (5.4, 1.8, -31.0), color=list(ICE), energy=0.7, range=7.0)
        for p in ((7.9, 2.9, -7.5), (7.9, 5.1, -11.5)):
            A("halo", p, (-1, 0, 0), color=list(BLUE), size=1.3, energy=0.7)
        A("halo", (-7.25, 0.1, -30.0), (0, 1, 0), color=list(BLUE), size=2.2, energy=0.6)
    A("halo", (0.0, 3.7, Z1 + 1.06), (0, 0, 1), color=list(SEAL), size=2.3, energy=0.2)
    A("halo", (0.0, 10.7, Z0 - 0.1), (0, 0, -1), color=list(LANCET_COL), size=3.6, energy=0.55)
    A("dust", (0.0, 5.0, -4.0), (0, 1, 0), size=[5.0, 8.0, 5.0], color=list(LANCET_COL), count=16)
    A("dust", (0.0, 4.0, -55.5), (0, 1, 0), size=[5.0, 7.0, 5.0], color=list(COLD), count=14)
    # the cold plant breathes: vapour creeping over the deck, a drip off the main
    vap = [0.78, 0.88, 1.0]
    A("steam", (6.2, 0.18, -32.6), (-1.0, 0.06, 0.25), length=2.6, period=0.0, color=vap, opacity=0.2, count=16)
    A("steam", (6.6, 0.16, -31.2), (-0.8, 0.05, 1.0), length=2.2, period=0.0, color=vap, opacity=0.16, count=12)
    A("steam", (6.5, 3.5, -33.6), (-0.4, -1.0, 0.2), length=1.2, period=7.0, color=vap, opacity=0.22, count=8)
    A("drip", (7.7, 3.86, -30.6), (0, -1, 0), fall=3.8)
    # every berth is alive: a steady trace on the screen at each sleeper's head (berth power),
    # and here and there a status light that pulses slowly
    for j, b in enumerate(BERTHS):
        RF = b["RF"]
        if not ALARM and not b["upper"]:
            hx = 1.64 if b["hd"] > 0 else 0.26
            A("screen", RF.P(b["ac"] - 0.95 + hx, b["y0"] + 1.25 - 0.297, -0.765), RF.n, w=0.27, h=0.15, mode="wave", color=[0.35, 1.0, 0.8])
        if not ALARM and j % 9 == 4:
            A("blink", RF.P(b["ac"], b["y0"] + 0.06, 0.02), RF.n, color=[0.4, 0.65, 1.0], size=0.34, period=float(rng.uniform(3.6, 5.2)), duty=0.22, energy=0.9)
    if ALARM:
        alarm_fx()


# ============================================================================ lights
def lights():
    L = k.light
    if ALARM:
        alarm_lights()
        return
    # ---- berth power (the base layer): what burns when the bus is dead
    # Every rack washes its own face and drops a pool at its foot, from behind the plane of the
    # pier fronts: the piers and their shafts stay black against the blue, the aisle between stays dark.
    for i, (za, zb) in enumerate(BAYS):
        zc = (za + zb) / 2.0
        wide = za - zb >= 4.0
        for sx in (-1, 1):
            if has_pods(sx, i):
                L((sx * 3.82, 0.95, zc), color=BERTH, energy=50.0 if wide else 30.0, kind="area", size=1.8 if wide else 1.2, direction=(-sx, -0.8, 0), spot=170.0)
                L((sx * 3.30, 2.6, zc), color=BERTH, energy=26.0 if wide else 15.0, kind="area", size=2.6 if wide else 1.6, direction=(sx, 0, 0), spot=120.0)
            if has_upper(sx, i):
                L((sx * 4.95, 6.6, zc), color=BERTH, energy=26.0 if wide else 15.0, kind="area", size=2.4, direction=(-sx, -0.25, 0), spot=170.0)
        if i not in (4, CROSS):
            L((0.0, 3.2, zc), color=BERTH, energy=9.0, kind="area", size=1.0, direction=(0, -1, 0), spot=110.0)        # just enough on the runner to walk by
    L((0.0, 1.85, -24.45), color=(1.0, 0.55, 0.2), energy=150.0, size=0.25)                      # the ward console's amber screen
    L((0.95, 1.55, -26.0), color=BLUE, energy=3.0, size=0.2)                                   # the berth board
    for z in (-6.0, -8.3, -10.6, -12.9):                                                       # stair guide strip
        L((7.6, (-5.0 - z) / 9.0 * 5.0 + 1.35, z), color=(0.34, 0.60, 1.0), energy=60.0, size=0.3)
    for p in ((5.6, 5.8, -17.0), (5.6, 5.8, -22.0), (5.6, 5.8, -27.0), (5.6, 5.8, -31.5), (6.6, 5.8, -34.0)):    # ... and the line along the gallery
        L(p, color=BLUE, energy=50.0, size=0.25)
    for p in ((3.6, 0.5, -2.6), (6.0, 0.5, -3.8)):                                             # ... and from the hatch to the foot of the stairs
        L(p, color=BLUE, energy=14.0, size=0.25)
    L((0.0, 9.3, Z1 + 0.95), color=COLD, energy=22.0, kind="area", size=1.2, direction=(0, 0.5, -1), spot=150.0)   # what is left over the lintel
    L((5.3, 1.6, -32.5), color=ICE, energy=34.0, size=0.5)                                      # cold plant: level rings
    L((6.6, 1.1, -26.6), color=ICE, energy=7.0, size=0.2)                                       # ... and the pump
    L((-7.0, 0.5, -30.0), color=BLUE, energy=16.0, size=0.4)                                    # threshold of the hold door
    L((0.0, 7.5, Z1 + 1.7), color=COLD, energy=60.0, kind="area", size=3.0, direction=(0, -1, -0.3), spot=160.0)    # strip under the lintel
    L((0.0, 3.7, Z1 + 1.6), color=SEAL, energy=7.0, size=0.5)                                  # the seal
    L((0.0, 10.7, Z0 - 0.5), color=LANCET_COL, energy=120.0, kind="area", size=2.2, direction=(0, -0.45, -1), spot=150.0)   # the west window
    sb = [b for b in BERTHS if b["scan"]]
    if sb:
        RF = sb[0]["RF"]
        L(RF.P(sb[0]["ac"] + sb[0]["hd"] * 0.3, sb[0]["y0"] + 1.16, -0.33), color=(0.75, 0.88, 1.0), energy=12.0, size=0.1)      # its inspection lamp
    # ---- the main bus (its own layer, one zone per bay)
    k.circuit(True)
    for i, c in LANTERNS:
        L((0.0, c[1] - 0.4, c[2]), color=(1.0, 0.76, 0.48), energy=1500.0, kind="spot", size=0.5, direction=(0, -1, 0), spot=115.0, blend=0.9)
        L((0.0, c[1], c[2]), color=(1.0, 0.72, 0.44), energy=330.0, size=0.5)
    L(DAIS + v3(0, 5.85, 0), color=(1.0, 0.78, 0.52), energy=420.0, size=1.5)
    L(DAIS + v3(0, 5.8, 0), color=(1.0, 0.80, 0.56), energy=520.0, kind="spot", size=1.2, direction=(0, -1, 0), spot=125.0, blend=0.9)
    for i, p, e in SCONCES:
        L(p, color=(1.0, 0.72, 0.44), energy=e, size=0.15)
    for i, (za, zb) in enumerate(BAYS):
        zc = (za + zb) / 2.0
        wide = za - zb >= 4.0
        for sx in (-1, 1):
            if has_pods(sx, i):
                L((sx * 3.86, 2.7, zc), color=(0.74, 0.86, 1.0), energy=62.0 if wide else 36.0, kind="area", size=3.4 if wide else 2.0, direction=(-sx, 0, 0), spot=170.0)
            if has_upper(sx, i):
                L((sx * 4.95, 6.6, zc), color=(0.74, 0.86, 1.0), energy=24.0 if wide else 14.0, kind="area", size=2.4, direction=(-sx, -0.25, 0), spot=170.0)
    for sx in (-1, 1):
        L((sx * 3.05, 4.3, Z1 + 1.1), color=(0.62, 0.86, 1.0), energy=45.0, kind="area", size=2.5, direction=(0, 0, 1), spot=160.0)
    L((-5.6, 0.25, -30.0), color=(0.62, 0.86, 1.0), energy=30.0, kind="area", size=2.0, direction=(0, 1, 0), spot=160.0)
    k.circuit(False)


# ============================================================================ the alarm: the ship is going down
WRECK = (0.5, 0.45, 0.42, 1.0)            # tint of things that fell and burned
FIRES = (((-1.3, 0.0, -10.2), 1.2, True), ((1.7, 0.0, -18.3), 1.2, True), ((-0.9, 0.0, -41.0), 1.2, True), ((5.6, 0.44, -27.6), 0.8, False))
BEACONS = ((-1, -10.0), (1, -20.0), (-1, -45.0), (1, -50.0))


def chunk(c, s, yaw, tilt=0.0, spec="steel_dark", col=WRECK):
    """A lump of wreckage on the deck: a crumpled mass, never a box (s = its bounding size)."""
    c = v3(c)
    rg = np.random.default_rng(int(abs(c[0] * 131 + c[2] * 71)) + 5)
    Bm = yaw_basis(yaw) @ euler_basis(tilt, 0.0, tilt * 0.6)
    rx, h, rz = s[0] / 2.0, s[1], s[2] / 2.0
    n = 6
    base = c - Bm[:, 1] * (h / 2.0)
    rings = [(1.0, 0.0), (0.92, 0.45), (0.55, 0.9)]
    P, UV = [], []
    va, vb = k.band_v(spec)
    jit = rg.uniform(0.72, 1.12, (len(rings), n))
    for i, (f, t) in enumerate(rings):
        for j in range(n + 1):
            a = 2 * math.pi * j / n + 0.3 * i
            r = f * jit[i, j % n]
            P.append(base + Bm[:, 0] * (math.cos(a) * rx * r) + Bm[:, 2] * (math.sin(a) * rz * r) + Bm[:, 1] * (h * t * (0.8 + 0.3 * jit[i, (j + 2) % n])))
            UV.append((0.07 * j + 0.11 * i, va + (vb - va) * t))
    top = base + Bm[:, 1] * h
    P.append(top)
    UV.append((0.3, vb))
    m = n + 1
    F = [(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for i in range(len(rings) - 1) for j in range(n)]
    F += [((len(rings) - 1) * m + j, (len(rings) - 1) * m + j + 1, len(P) - 1) for j in range(n)]
    k.emit(P, UV, F, k._band_mat(spec), face_away=base + Bm[:, 1] * (h * 0.3), col=col)


def shards(c, r, n, band="steel_dark", col=WRECK, seed=0, size=(0.1, 0.26)):
    """Torn plate lying about a point: flat triangles just off the deck."""
    rg = np.random.default_rng(seed)
    c = v3(c)
    va, vb = k.band_v(band)
    mat = k._band_mat(band)
    for i in range(n):
        a = rg.uniform(0, 2 * math.pi)
        d = rg.uniform(0.25, 1.0) * r
        o = c + v3(math.cos(a) * d, 0.012 + 0.003 * i, math.sin(a) * d)
        ya = rg.uniform(0, 2 * math.pi)
        sz = rg.uniform(*size)
        P = [o + v3(math.cos(ya + t) * sz * m, rg.uniform(0.0, 0.05), math.sin(ya + t) * sz * m) for t, m in ((0.0, 1.0), (2.2, 0.7), (4.1, 0.9))]
        k.emit(P, [(0.1 + 0.05 * i, va), (0.14 + 0.05 * i, vb), (0.18 + 0.05 * i, va)], [(0, 1, 2)], mat, face_to=o + UP * 5.0, col=col)


def fallen_rib(c, eul, size):
    """A length of vault rib where it came down (the layout's collision box): the rib's own section, torn ends."""
    Bm = euler_basis(*eul)
    ex, ey, ez = Bm[:, 0], Bm[:, 1], Bm[:, 2]
    L, H, Wd = size
    c = v3(c)
    base = c - ey * (H / 2.0)
    sy, sw = H / 0.40, Wd / 0.5
    prof = Profile([(-0.25 * sw, 0.0), (-0.25 * sw, 0.12 * sy), (-0.09 * sw, 0.40 * sy), (0.09 * sw, 0.40 * sy), (0.25 * sw, 0.12 * sy), (0.25 * sw, 0.0)],
                   [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}, {"band": "steel_dark"}], smooth=False, closed=True)
    k.sweep(np.array([base - ex * (L / 2.0), base + ex * (L / 2.0)]), prof, B=ez, toward=c + ey * 5.0, caps="recess", col=(0.74, 0.66, 0.62, 1.0))
    for sgn in (-1, 1):
        e = c + ex * sgn * (L / 2.0)
        shards((e[0], 0.0, e[2]), 0.7, 5, seed=int(abs(e[0] * 31 + e[2] * 17)))
        shards((e[0], 0.0, e[2]), 0.5, 2, band="brass", col=(0.8, 0.7, 0.6, 1.0), seed=int(abs(e[0] * 13 + e[2] * 7)))


def fallen_lantern(c, eul, seed=0):
    """A pendant lantern where it came down: the roof flattened on the deck, the cage splayed, the chain run out."""
    rg = np.random.default_rng(seed)
    Bm = euler_basis(*eul)
    c = v3(c)
    ax = Bm[:, 1]
    sc = 1.35
    base = c - ax * 0.13
    col = (0.8, 0.72, 0.66, 1.0)
    lathe(base, [(0.27 * sc, 0.0), (0.33 * sc, 0.03), (0.3 * sc, 0.09), (0.07 * sc, 0.2), (0.03 * sc, 0.26), (0.0, 0.27)],
          [{"band": "steel_dark"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}, {"band": "brass"}], n=8, axis=ax, ref=Bm[:, 0], col=col)
    for i in range(5):                                  # cage posts, flat on the deck
        a = rg.uniform(0, 2 * math.pi)
        d = rg.uniform(0.45, 0.8)
        k.box((c[0] + math.cos(a) * d, 0.02 + 0.006 * i, c[2] + math.sin(a) * d), (0.62, 0.035, 0.035), "brass", basis=yaw_basis(rg.uniform(0, 3.1)), skip=("-y",), col=col)
    fa = rg.uniform(0, 2 * math.pi)                     # the foot finial, rolled clear
    fc = v3(c[0] + math.cos(fa) * 0.95, 0.11, c[2] + math.sin(fa) * 0.95)
    fax = unit(v3(math.cos(fa + 1.2), 0.05, math.sin(fa + 1.2)))
    lathe(fc, [(0.0, -0.2), (0.06, -0.14), (0.1, -0.04), (0.11, 0.06), (0.0, 0.08)], [{"band": "brass"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "steel_dark"}], n=6, axis=fax, col=col)
    top = base + ax * 0.26                              # the chain
    ca = rg.uniform(0, 2 * math.pi)
    p1 = v3(c[0] + math.cos(ca) * 0.5, 0.03, c[2] + math.sin(ca) * 0.5)
    p2 = v3(c[0] + math.cos(ca + 0.5) * 1.2, 0.03, c[2] + math.sin(ca + 0.5) * 1.2)
    p3 = v3(c[0] + math.cos(ca + 0.2) * 1.9, 0.03, c[2] + math.sin(ca + 0.2) * 1.9)
    k.pipe([top, p1, p2, p3], r=0.024, band="chain", n=5, bend=0.12, caps=None)
    shards((c[0], 0.0, c[2]), 0.9, 7, band="brass", col=col, seed=seed + 5, size=(0.05, 0.13))
    for i in range(3):                                  # what is left of the element, still dull red
        o = v3(c[0] + rg.uniform(-0.5, 0.5), 0.03 + 0.004 * i, c[2] + rg.uniform(-0.5, 0.5))
        glow_quad(o + v3(-0.07, 0, -0.04), o + v3(0.07, 0, -0.05), o + v3(0.06, 0.01, 0.05), o + v3(-0.05, 0.01, 0.04), RED, o + UP * 5.0, 0.35)


def burning_heap(p, seed):
    """What burns at one of the layout's fires: a panel of the vault's web, lumps of lining, embers."""
    rg = np.random.default_rng(seed)
    p = v3(p)
    Bm = yaw_basis(rg.uniform(0, 6.28)) @ euler_basis(0.3, 0.0, 0.1)
    k.box(p + v3(0.12, 0.17, 0.08), (1.05, 0.05, 0.7), {"*": "steel_dark", "+y": {"mat": "vault"}}, basis=Bm, col=(0.55, 0.45, 0.4, 1.0))
    chunk(p + v3(-0.36, 0.13, -0.2), (0.42, 0.26, 0.5), rg.uniform(0, 3), 0.15)
    chunk(p + v3(0.3, 0.09, -0.36), (0.3, 0.18, 0.3), rg.uniform(0, 3), -0.2)
    shards(p, 1.15, 7, seed=seed)
    for i in range(3):
        o = p + v3(rg.uniform(-0.3, 0.3), 0.05 + 0.03 * i, rg.uniform(-0.3, 0.3))
        glow_quad(o + v3(-0.12, 0, -0.08), o + v3(0.12, 0, -0.08), o + v3(0.1, 0.02, 0.09), o + v3(-0.1, 0.02, 0.07), (1.0, 0.38, 0.08), o + UP * 5.0, 0.7)


def bridge_wreck():
    """The break in the gallery bridge: torn ends, a panel hanging from the forward one, the span on the deck below."""
    up = v3(6, 50, -27.4)
    for zb in GAP:
        nz = -1 if zb == GAP[0] else 1               # the end face looks into the gap
        f2 = zface(zb, nz)
        b0, b1 = sorted((f2.A((RACK, 0, zb)), f2.A((WALL, 0, zb))))
        band_rect(f2, b0, b1, GAL - 0.3, GAL, "girder", v=(0.2, 0.8), col=(0.6, 0.54, 0.5, 1.0))
        rg = np.random.default_rng(int(abs(zb) * 10))
        x = RACK + 0.12
        while x < WALL - 0.45:
            w = float(rg.uniform(0.35, 0.75))
            ln = float(rg.uniform(0.25, 0.75))
            drop = float(rg.uniform(0.2, 0.9)) * ln
            tip = v3(x + w * float(rg.uniform(0.3, 0.7)), GAL - drop, zb + nz * ln)
            P = [v3(x, GAL, zb), v3(x + w, GAL, zb), tip]
            k.plane(P, "grate", 1.0, face_to=tip + UP * 5.0)
            k.plane([p + v3(0, -0.012, 0) for p in P], "steel", 0.5, face_to=tip - UP * 5.0, col=tint(0.5))
            x += w + float(rg.uniform(0.02, 0.3))
        # the edge girder on the nave side, bent out past the break
        k.sweep(np.array([(RACK + 0.02, GAL - 0.15, zb), (RACK - 0.1, GAL - 0.32, zb + nz * 0.45), (RACK - 0.12, GAL - 0.75, zb + nz * 0.7)]),
                Profile([(-0.03, -0.15), (-0.03, 0.15), (0.03, 0.15), (0.03, -0.15)], [{"band": "girder", "v": (0.2, 0.8)}, {"band": "steel_dark"}, {"band": "girder", "v": (0.2, 0.8)}, {"band": "steel_dark"}], smooth=False, closed=True),
                B=(1, 0, 0), caps="recess", col=WRECK)
    # a panel of the deck still hanging from the forward break (hinged at the edge, down into the gap)
    ang = math.radians(52.0)
    ez = v3(0.05, -math.sin(ang), math.cos(ang))
    ex = unit(v3(1.0, 0.06, 0.0))
    ez = unit(ez - ex * np.dot(ez, ex))
    ey = np.cross(ez, ex)
    hinge = v3(6.1, GAL - 0.14, GAP[1])
    k.box(hinge + ez * 0.66, (3.6, 0.25, 1.3), {"+y": {"mat": "grate", "vs": 1.0}, "-y": {"mat": "steel", "col": tint(0.5)}, "*": {"band": "girder", "v": (0.2, 0.8)}},
          basis=np.stack([ex, ey, ez], -1), col=(0.75, 0.68, 0.64, 1.0))
    # the span itself on the deck under the gap: the layout's box, it carries a player
    k.box((5.9, 0.3, -27.4), (3.3, 0.28, 2.5), {"+y": {"mat": "grate", "vs": 1.0}, "*": {"band": "girder", "v": (0.2, 0.8)}}, basis=euler_basis(0.16, 0.12, 0.0), skip=("-y",),
          col=(0.75, 0.68, 0.64, 1.0))
    # a length of the hand rail, leaning where it landed
    Bm = euler_basis(0.3, 0.2, 1.1)
    rc = v3(4.4, 0.9, -27.0)
    k.pipe([rc - Bm[:, 0] * 1.3, rc + Bm[:, 0] * 1.3], r=0.034, band="pipe_brass", n=6)
    k.pipe([rc + Bm[:, 0] * 0.9, rc + Bm[:, 0] * 0.9 + Bm[:, 1] * 0.55], r=0.026, band="pipe_iron", n=5)
    k.pipe([rc - Bm[:, 0] * 0.5, rc - Bm[:, 0] * 0.5 + Bm[:, 1] * 0.5], r=0.026, band="pipe_iron", n=5)
    shards((5.0, 0.0, -26.2), 1.4, 9, seed=77)
    shards((6.6, 0.0, -29.0), 1.2, 7, seed=78)
    # torn conduit at the forward break: what the sparks come from
    k.pipe([(6.0, GAL - 0.36, GAP[1] - 0.6), (6.0, GAL - 0.38, GAP[1] - 0.05), (6.05, GAL - 0.75, GAP[1] + 0.3)], r=0.05, band="hose", n=6, bend=0.2, caps="recess")


def status_board():
    """The shutter status board across bay 4, port (the layout's screen anchor): SLEEPER HOLD SEALED,
    SEPARATION ARMED, 2000 STEADY. The live rows are the screen's; the box and the stencilled lines are ours."""
    fr = side(-1, RACK)
    ac = fr.Az(-22.5)
    d1 = 0.385                                # 1.5 cm behind the screen
    k.box(fr.P(ac, 3.07, (0.07 + d1) / 2.0), (d1 - 0.07, 1.5, 1.8), {"+x": "recess", "*": "steel_dark"}, skip=("-x",), bevel=0.04, edge="brass")
    for a in (ac - 0.7, ac + 0.7):            # hangers from the shutter's top rib
        band_rect(fr, a - 0.04, a + 0.04, 3.8, 4.5, "rib_steel", d=0.14, vertical=True)
    k.decal_named("nave:st_sealed", fr.P(ac, 3.6, d1), fr.n, UP, w=1.5, lift=0.004, col=(1.0, 0.92, 0.8, 1.0))
    k.decal_named("nave:st_armed", fr.P(ac - 0.36, 2.47, d1), fr.n, UP, w=0.86, lift=0.004, col=(1.0, 0.92, 0.8, 0.95))
    k.decal_named("nave:st_steady", fr.P(ac + 0.5, 2.47, d1), fr.n, UP, w=0.56, lift=0.004, col=(1.0, 0.92, 0.8, 0.95))
    # its own lamp: a hooded strip over the board
    k.box(fr.P(ac, 3.87, d1 + 0.06), (0.14, 0.05, 1.7), "steel_dark", skip=("-x",))
    glow_quad(fr.P(ac - 0.8, 3.843, d1 + 0.02), fr.P(ac + 0.8, 3.843, d1 + 0.02), fr.P(ac + 0.8, 3.843, d1 + 0.11), fr.P(ac - 0.8, 3.843, d1 + 0.11), (1.0, 0.8, 0.55), fr.P(ac, 0.0, d1 + 0.06), 0.7)


def beacon_lamp(sx, z):
    """A turning warning lamp on a pier shaft (alarm)."""
    fr = side(sx, HALF - 0.4)
    a = fr.Az(z)
    band_rect(fr, a - 0.09, a + 0.09, 6.2, 6.5, "steel_dark", d=0.012, vertical=True)
    c = fr.P(a, 6.28, 0.14)
    k.box(fr.P(a, 6.25, 0.075), (0.15, 0.05, 0.16), "steel_dark", skip=())
    lathe(c, [(0.07, 0.0), (0.07, 0.03)], [{"band": "brass"}], n=6)
    glow_lathe(c, [(0.06, 0.03), (0.06, 0.14), (0.0, 0.17)], RED, gain=0.9, n=6)
    return c + UP * 0.1


def alarm_extras():
    if not ALARM:
        return
    # vault ribs down across the aisle: exactly the layout's three boxes
    fallen_rib((-1.0, 0.32, -13.2), (0.0, 0.5, 0.06), (4.2, 0.45, 0.5))
    fallen_rib((-2.4, 0.2, -11.6), (0.0, -0.8, 0.0), (1.6, 0.4, 0.45))
    fallen_rib((0.9, 0.25, -42.6), (0.0, 1.2, 0.05), (3.0, 0.4, 0.45))
    chunk((-0.2, 0.1, -12.3), (0.4, 0.2, 0.3), 0.6, 0.1, spec="steel")
    chunk((1.9, 0.08, -43.4), (0.35, 0.16, 0.3), 1.9, -0.1, spec="steel")
    # two of the three lost lanterns lie where they hit
    fallen_lantern((1.4, 0.16, -12.2), (0.2, 0.7, 0.1), seed=3)
    fallen_lantern((-0.6, 0.16, -38.4), (0.1, 0.3, 0.25), seed=8)
    bridge_wreck()
    for j, (p, sz, lt) in enumerate(FIRES[:3]):
        burning_heap(p, 40 + j)
    chunk((5.3, 0.52, -27.7), (0.5, 0.2, 0.4), 0.4, 0.2)           # what burns on the fallen span
    status_board()
    for sx, z in BEACONS:
        beacon_lamp(sx, z)


def alarm_fx():
    A = k.anchor
    for p, sz, lt in FIRES:
        A("fire", (p[0], p[1] + 0.12, p[2]), (0, 1, 0), size=sz, light=lt)
        A("smoke", (p[0], p[1] + 1.3 * sz, p[2]), (0, 1, 0), size=2.0 * sz, glow=0.25, opacity=0.5, count=9)
    A("sparks", (0.0, 13.0, -12.5), (0, -1, 0), period=2.6)
    A("sparks", (0.0, 13.0, -37.5), (0, -1, 0), period=3.7)
    A("sparks", (6.05, GAL - 0.75, GAP[1] + 0.3), (0, -1, 0.5), period=1.9)
    A("sparks", (-2.9, 10.2, -15.0), (0.4, -1, 0), period=4.3)
    A("screen", (-3.6, 3.0, -22.5), (1, 0, 0), w=1.5, h=0.8, mode="text", color=[1.0, 0.42, 0.16])
    # smoke hangs under the vault and drifts toward the hatch
    for j, z in enumerate((-7.0, -15.0, -24.0, -33.0, -42.0, -51.0)):
        A("smoke", ((-1.2, 0.9, 0.2, -0.8, 1.1, -0.3)[j], 9.4, z), (0, 1, 0), size=4.5, rise=0.22, opacity=0.34, glow=0.12, count=6, drift=[0.0, 0.0, 0.18])
    # every shutter has a lamp at its foot; some breathe
    for j, (RF, a, y, d) in enumerate(SHUT_LAMPS):
        if j % 4 == 1:
            A("blink", RF.P(a, y, d + 0.012), RF.n, color=[0.4, 0.65, 1.0], size=0.5, period=float(rng.uniform(3.6, 5.2)), duty=0.3, energy=0.8)
    for sx, z in BEACONS:
        A("beacon", (sx * 2.96, 6.38, z), (0, 1, 0), color=list(RED), period=1.1, length=3.2, size=0.7)
    # the way out is the one cold light: the guide line from the gallery hatch, down the stairs, to the hangar hatch
    for p in ((7.9, 2.9, -7.5), (7.9, 5.1, -11.5)):
        A("halo", p, (-1, 0, 0), color=list(COLD), size=1.5, energy=0.8)
    A("halo", (0.0, 6.4, Z0 - 0.3), (0, 0, -1), color=list(COLD), size=2.6, energy=0.6)
    A("dust", (5.8, 6.3, -24.0), (0, 1, 0), size=[3.0, 2.4, 18.0], color=[1.0, 0.5, 0.3], count=14)


def alarm_lights():
    L = k.light
    red = (1.0, 0.20, 0.12)
    fire = (1.0, 0.45, 0.14)
    # the ship's own lamps, what is left of them, on emergency red
    for i, c in LANTERNS:
        L((0.0, c[1] - 0.4, c[2]), color=red, energy=1500.0, kind="spot", size=0.5, direction=(0, -1, 0), spot=115.0, blend=0.9)
        L((0.0, c[1], c[2]), color=red, energy=300.0, size=0.5)
    L(DAIS + v3(0, 5.85, 0), color=red, energy=360.0, size=1.5)
    L(DAIS + v3(0, 5.8, 0), color=red, energy=440.0, kind="spot", size=1.2, direction=(0, -1, 0), spot=125.0, blend=0.9)
    for i, p, e in SCONCES:
        L(p, color=red, energy=min(e, 36.0), size=0.15)
    # the fires
    for p, sz, lt in FIRES:
        L((p[0], p[1] + 0.8 * sz, p[2]), color=fire, energy=420.0 * sz * sz, size=0.5)
    # the shutters' foot lamps: a thin blue line along the racks
    for i, (za, zb) in enumerate(BAYS):
        zc = (za + zb) / 2.0
        wide = za - zb >= 4.0
        for sx in (-1, 1):
            if has_pods(sx, i):
                L((sx * 3.78, 0.62, zc), color=BERTH, energy=16.0 if wide else 9.0, kind="area", size=1.6 if wide else 1.0, direction=(-sx, -0.4, 0), spot=170.0)
            if has_upper(sx, i):
                L((sx * 4.9, 5.36, zc), color=BERTH, energy=7.0 if wide else 4.0, kind="area", size=1.6, direction=(-sx, -0.2, 0), spot=170.0)
    # the way out: cold white from the gallery hatch along the guide line, down the stairs, to the hangar hatch
    for p in ((5.6, 5.8, -17.0), (5.6, 5.8, -22.0), (5.6, 5.8, -25.2), (5.6, 5.8, -30.0), (5.6, 5.8, -32.5), (6.6, 5.8, -34.0)):
        L(p, color=COLD, energy=60.0, size=0.25)
    L((6.2, 8.6, -34.0), color=COLD, energy=70.0, kind="area", size=1.4, direction=(-0.2, -1, 0), spot=110.0)
    for z in (-6.0, -8.3, -10.6, -12.9):
        L((7.6, (-5.0 - z) / 9.0 * 5.0 + 1.35, z), color=COLD, energy=85.0, size=0.3)
    for p in ((3.6, 0.5, -2.6), (6.0, 0.5, -3.8)):
        L(p, color=COLD, energy=40.0, size=0.25)
    L((0.0, 6.6, Z0 - 1.6), color=COLD, energy=150.0, kind="area", size=2.4, direction=(0, -1, 0.25), spot=150.0)
    # the rest
    L((0.0, 1.85, -24.45), color=(1.0, 0.55, 0.2), energy=110.0, size=0.25)
    L((-3.4, 3.0, -22.5), color=(1.0, 0.42, 0.16), energy=14.0, kind="area", size=1.0, direction=(1, 0, 0), spot=160.0)
    L((-3.25, 3.84, -22.5), color=(1.0, 0.8, 0.55), energy=10.0, kind="area", size=1.4, direction=(-1.0, -0.8, 0), spot=140.0)   # the board's own strip
    L((5.3, 1.6, -32.5), color=COLD, energy=30.0, size=0.5)
    L((0.0, 7.5, Z1 + 1.7), color=COLD, energy=34.0, kind="area", size=3.0, direction=(0, -1, -0.3), spot=160.0)
    L((0.0, 9.3, Z1 + 0.95), color=COLD, energy=16.0, kind="area", size=1.2, direction=(0, 0.5, -1), spot=150.0)
    L((0.0, 3.7, Z1 + 1.6), color=SEAL, energy=7.0, size=0.5)
    L((0.0, 10.7, Z0 - 0.5), color=LANCET_COL, energy=220.0, kind="area", size=2.2, direction=(0, -0.45, -1), spot=150.0)   # the west window: the sky outside is on fire


def casters():
    """Stand-ins for scripted props so that they shadow the bake: the three doors, the ward console."""
    out = []
    for P in ([(-3.0, 0.0, -0.9), (3.0, 0.0, -0.9), (3.0, 6.0, -0.9), (-3.0, 6.0, -0.9)],
              [(-8.1, 0.0, -27.0), (-8.1, 0.0, -33.0), (-8.1, 6.0, -33.0), (-8.1, 6.0, -27.0)],
              [(8.1, 5.0, -31.0), (8.1, 5.0, -37.0), (8.1, 11.0, -37.0), (8.1, 11.0, -31.0)],
              [(-0.45, 0.4, -24.95), (0.45, 0.4, -24.95), (0.45, 1.45, -24.95), (-0.45, 1.45, -24.95)]):
        out.append((np.array(P, np.float64) + ORIGIN, np.array([(0, 1, 2), (0, 2, 3)])))
    return out


ENV = {
    "bg_color": [0.002, 0.003, 0.007], "ambient_color": [0.26, 0.38, 0.62], "ambient_energy": 0.16,
    "fog_color": [0.010, 0.018, 0.038], "fog_density": 0.008, "glow_intensity": 0.95, "glow_bloom": 0.12,
    "glow_threshold": 1.0, "exposure": 1.0,
}
ENV_ALARM = dict(ENV, ambient_color=[0.7, 0.3, 0.2], ambient_energy=0.22, fog_color=[0.12, 0.045, 0.025], fog_density=0.014)


def build_all():
    steps = [build_vault, build_piers, build_arcades, build_floors, build_racks, build_hatch_wall, build_bulkhead, build_stairs, build_gallery,
             build_star_wall, build_port_arm, build_cold_plant, build_dais, build_corona, build_desk, build_fittings, alarm_extras,
             build_decals, build_fx, lights]
    last = 0
    for fn in steps:
        fn()
        n = k.main.tri_count() + k.decal.tri_count()
        print("  %-18s %6d tris" % (fn.__name__, n - last))
        last = n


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
    print(NAME, st["main_tris"], "tris,", st["decal_tris"], "decal tris,", len(st["mats"]), "materials,", len(k.lights), "lights,", len(k.fx), "anchors")
    print("  " + ", ".join("%s %d" % (m, n) for m, n in sorted(st["mats"].items())))
    if "--nobake" not in args:
        from bake import build
        build(k, NAME, size=SIZE, samples=SAMPLES, world=(0.0015, 0.0025, 0.006) if not ALARM else (0.010, 0.004, 0.002),
              extra={"env": ENV_ALARM if ALARM else ENV}, casters=casters(), circuit=None if ALARM else CIRCUIT)
