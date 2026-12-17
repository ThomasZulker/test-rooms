"""HANGAR NARTHEX (lv_bay), v2 art. CLAUDE PROPOSAL: the porch of a steel cathedral.

    python3 tools/art2/rooms/lv_bay.py [--alarm] [--samples 96] [--size 2048] [--nobake]

Layout truth: scripts/prologue/rooms/lv_bay.gd (collision is the greybox's).
Everything here is built in the room's LOCAL frame (door DL1 at the origin,
+z = bay mouth) and shifted to the world (SHIP = -400, 0, 0) just before the bake.

Big read: seven four-centred (Tudor) ribs carry a night-blue vault from the
hatch wall (a "west front": portal, gallery, painted-out emblem, brass rose) to
the bay mouth, which is open to the planet. Key light = cold planet-shine
through the mouth; accent = warm lamps (pad rim, lanterns by the hatch).
The launch well is dark: teal service strips, one warm lamp by the log terminal.
--alarm builds the escape state (flag lv_escape) as its own model: gantry torn
away, the slung container down across the deck, red lamps, re-entry fire outside.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit

args = sys.argv[1:]
ALARM = "--alarm" in args
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 96
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 2048
NAME = "lv_bay_alarm" if ALARM else "lv_bay"
ORIGIN = np.array([-400.0, 0.0, 0.0])

k = Kit()
rng = np.random.default_rng(7)

HW, Z0, Z1 = 12.0, 1.0, 39.0
SPRING, RISE = 6.0, 7.0
EDGE = 14.5            # deck edge: the launch well starts here
WELL = -5.0
SILL = -3.8            # top of the low sill under the bay mouth (the planet shows over it)
PAD = v3(0, 0, 26)
RIBZ = [Z0 + (Z1 - Z0) * i / 6.0 for i in range(7)]
C_ROOM = v3(0, 3, 20)

# One glow material; the lamp colour is the vertex colour (glow shader multiplies by COLOR).
GLOW = "glow_ffffff_2.4"
WARM = (1.0, 0.58, 0.26)
AMBER = (1.0, 0.42, 0.10)
TEAL = (0.20, 0.95, 0.80)
COLD = (0.45, 0.70, 1.0)
FIELD = (0.30, 0.75, 1.0)
RED = (1.0, 0.10, 0.05)
ROSE = (1.0, 0.66, 0.30)
SHIP_LAMP = RED if ALARM else WARM          # the ship's own lamps turn red under the alarm
SHIP_TEAL = RED if ALARM else TEAL
PAD_LAMP = RED if ALARM else AMBER


# ============================================================================ helpers
def tudor(hw, rise, r1, th_deg, n1=6, n2=5):
    """Four-centred arch: tight haunch arcs (radius r1 over th_deg) then long crown
    arcs to a pointed apex. Points (x, y) from (-hw, 0) over (0, rise) to (hw, 0)."""
    th = math.radians(th_deg)
    c1x = -hw + r1
    left = [(c1x - r1 * math.cos(th * i / n1), r1 * math.sin(th * i / n1)) for i in range(n1 + 1)]
    p1 = left[-1]
    ux, uy = math.cos(th), -math.sin(th)
    dx, dy = -p1[0], rise - p1[1]
    den = 2.0 * (dx * ux + dy * uy)
    if den > 1e-6:
        r2 = (dx * dx + dy * dy) / den
        c2 = (p1[0] + r2 * ux, p1[1] + r2 * uy)
        a0 = math.atan2(p1[1] - c2[1], p1[0] - c2[0])
        a1 = math.atan2(rise - c2[1], -c2[0])
        for i in range(1, n2 + 1):
            a = a0 + (a1 - a0) * i / n2
            left.append((c2[0] + r2 * math.cos(a), c2[1] + r2 * math.sin(a)))
    else:
        for i in range(1, n2 + 1):
            left.append((p1[0] + dx * i / n2, p1[1] + dy * i / n2))
    left[-1] = (0.0, rise)
    return left + [(-x, y) for x, y in reversed(left[:-1])]


def arch_c(R, c, n=8):
    """Two-centred pointed arch from its radius R and centre offset c (c > 0: pointed).
    Half-width = R - c, rise = sqrt(R^2 - c^2). Points from the left springing to the right."""
    a1 = math.acos(c / R)
    left = [(c - R * math.cos(a1 * i / n), R * math.sin(a1 * i / n)) for i in range(n + 1)]
    left[-1] = (0.0, left[-1][1])
    return left + [(-x, y) for x, y in reversed(left[:-1])]


def arch_hr(hw, rise, n=8):
    c = (rise * rise - hw * hw) / (2.0 * hw)
    return arch_c(hw + c, c, n)


VA = tudor(HW, RISE, 3.2, 66.0, 6, 5)          # the vault section, y above the springing


def vault_y(x):
    """Height of the vault surface above the deck at local x."""
    x = abs(x)
    for (xa, ya), (xb, yb) in zip(VA[len(VA) // 2:-1], VA[len(VA) // 2 + 1:]):
        if xa <= x <= xb + 1e-9:
            t = (x - xa) / max(xb - xa, 1e-9)
            return SPRING + ya + (yb - ya) * t
    return SPRING


def vault_n(x):
    """Unit normal of the vault surface at local x, pointing into the room (x, y)."""
    e = 0.05
    xa, xb = x - e, x + e
    t = np.array([xb - xa, vault_y(xb) - vault_y(xa)])
    n = np.array([t[1], -t[0]])
    n = n / np.linalg.norm(n)
    return n if n[1] < 0 else -n


class Fr:
    """A wall frame: P(a, y, d) = point a metres along the wall, y up, d into the room."""
    def __init__(self, o, u, n):
        self.o, self.u, self.n = v3(o), unit(v3(u)), unit(v3(n))

    def P(self, a, y, d=0.0):
        return self.o + self.u * a + UP * y + self.n * d


STAR = Fr((HW, 0, 0), (0, 0, 1), (-1, 0, 0))       # starboard wall (x = +12), a = z
PORT = Fr((-HW, 0, 0), (0, 0, 1), (1, 0, 0))       # port wall (x = -12), a = z
HATCH = Fr((0, 0, Z0), (1, 0, 0), (0, 0, 1))       # hatch wall (z = 1), a = x


def ribbon(A, B, spec, face_to=None, face_away=None, u0=0.0, col=None, N=None, target=None):
    """Strip between two polylines A and B. spec: band name / {"band":..} / {"mat":.., "vs":..}."""
    spec = {"band": spec} if isinstance(spec, str) else spec
    A, B = np.asarray(A, np.float64), np.asarray(B, np.float64)
    n = len(A)
    cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(A[1:] - A[:-1], axis=1))])
    if "band" in spec:
        va, vb = k.band_v(spec["band"], *spec.get("v", (0.0, 1.0)))
        u = u0 + cum * spec.get("us", 1.0) / k.u_m
        mat = "trim"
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
    m = len(path) // 2
    m = min(m, len(path) - 2)
    T = unit(path[m + 1] - path[m])
    Nn = np.cross(out, T)
    if np.dot(Nn, v3(side) - (path[m] + path[m + 1]) / 2.0) < 0:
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


def face_holes(fr, a0, a1, y0, y1, holes, mat, d=0.0, scale=0.5, col=None):
    """Wall face a0..a1 x y0..y1 with arched openings cut out.
    holes: (ac, hw, sill, spring, pts) with pts = arch points relative to (ac, spring)."""
    cur = a0
    for ac, hw, sill, spring, pts in sorted(holes, key=lambda h: h[0]):
        rect(fr, cur, ac - hw, y0, y1, mat, d, scale, col)
        rect(fr, ac - hw, ac + hw, y0, sill, mat, d, scale, col)
        for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
            poly_on(fr, [(ac + xa, spring + ya), (ac + xb, spring + yb), (ac + xb, y1), (ac + xa, y1)], mat, d, scale, col)
        cur = ac + hw
    rect(fr, cur, a1, y0, y1, mat, d, scale, col)


def recess(fr, ac, hw, sill, spring, pts, depth, reveal="rib_steel", sill_band="steel_bare", moulding=True, col=None):
    """An arched niche sunk `depth` behind the wall face: reveal, sill and a brass
    moulding round the opening. Returns the outline [(a, y)] (left jamb foot, over, right foot)."""
    outline = [(ac - hw, sill), (ac - hw, spring)] + [(ac + x, spring + y) for x, y in pts[1:-1]] + [(ac + hw, spring), (ac + hw, sill)]
    A = [fr.P(a, y, 0.0) for a, y in outline]
    B = [fr.P(a, y, -depth) for a, y in outline]
    ribbon(A, B, reveal, face_to=fr.P(ac, (sill + spring) / 2.0, -depth / 2.0), col=col)
    k.quad(fr.P(ac - hw, sill, 0), fr.P(ac + hw, sill, 0), fr.P(ac + hw, sill, -depth), fr.P(ac - hw, sill, -depth), sill_band,
           face_to=fr.P(ac, sill + 1.0, -depth / 2.0))
    if moulding:
        sweep_on(A, [(0.0, 0.0), (0.05, 0.015), (0.05, 0.085), (0.0, 0.11)],
                 [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], fr.n, fr.P(ac, spring + 50.0, 0.0))
    return outline


def arch_fill(fr, ac, spring, pts, mat, d, scale=0.5, col=None):
    """Fill the head of an arch (above its springing line) with a tiling material."""
    P = [fr.P(ac + x, spring + y, d) for x, y in pts]
    cen = fr.P(ac, spring, d)
    Pn = np.vstack([P, cen])
    nrm = fr.n
    UV = k.tile_uv(Pn, nrm, scale)
    k.emit(Pn, UV, [(i, i + 1, len(P)) for i in range(len(P) - 1)], mat, face_to=cen + fr.n, col=col)


def box(c, s, spec="steel", **kw):
    k.box(c, s, spec, **kw)


def yaw_basis(yaw):
    """Rotation about +Y by yaw (Godot convention): columns are the rotated x, y, z axes."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], np.float64)


def glow_quad(p0, p1, p2, p3, color, face_to, gain=1.0):
    k.emit([p0, p1, p2, p3], np.zeros((4, 2)), [(0, 1, 2, 3)], GLOW, face_to=face_to, col=tuple(c * gain for c in color) + (1.0,))


def glow_box(c, s, color, gain=1.0, skip=()):
    c = v3(c)
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    F = {"+x": [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)], "-x": [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)],
         "+z": [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)], "-z": [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)],
         "+y": [(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)], "-y": [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]}
    for name, q in F.items():
        if name in skip:
            continue
        P = [c + v3(p) for p in q]
        glow_quad(P[0], P[1], P[2], P[3], color, np.mean(P, 0) + (np.mean(P, 0) - c) * 10.0, gain)


def glow_lathe(c, nodes, color, gain=1.0, n=8, axis=UP):
    lathe(c, nodes, {"mat": GLOW, "vs": 1.0}, n=n, axis=axis, smooth=True, col=tuple(x * gain for x in color) + (1.0,))


# ============================================================================ shell: vault, ribs, piers
RIBP = Profile([(-0.26, 0.0), (-0.26, 0.16), (-0.15, 0.36), (-0.08, 0.5), (0.08, 0.5), (0.15, 0.36), (0.26, 0.16), (0.26, 0.0)],
               [{"band": "steel"}, {"band": "rib_steel"}, {"band": "steel_dark"}, {"band": "rib_brass"}, {"band": "steel_dark"}, {"band": "rib_steel"}, {"band": "steel"}],
               smooth=False)


def rib_z(i):
    return min(max(RIBZ[i], Z0 + 0.26), Z1 - 0.9)


def surf_rib(path, normals, w, d, side_band="rib_steel", bot_band="rib_brass", u0=0.0):
    """A rib hugging a curved surface: path on the surface, normals into the room."""
    path, normals = np.asarray(path, np.float64), unit(np.asarray(normals, np.float64))
    T = np.gradient(path, axis=0)
    T = unit(T)
    S = unit(np.cross(normals, T))
    a, b = path - S * w / 2, path - S * w * 0.28 + normals * d
    c, e = path + S * w * 0.28 + normals * d, path + S * w / 2
    ribbon(a, b, side_band, N=np.concatenate([-S + normals * 0.3] * 2), u0=u0)
    ribbon(b, c, bot_band, N=np.concatenate([normals] * 2), u0=u0)
    ribbon(c, e, side_band, N=np.concatenate([S + normals * 0.3] * 2), u0=u0)


def build_vault():
    zs = np.linspace(Z0, Z1, 13)
    G = np.array([[(x, SPRING + y, z) for (x, y) in VA] for z in zs])
    k.grid(G, "vault", face_to=C_ROOM)
    for i in range(6):                                   # ribs (the 7th is the mouth frame)
        z = rib_z(i)
        k.sweep(np.array([(x, SPRING + y, z) for (x, y) in VA]), RIBP, B=(0, 0, 1), toward=(0, SPRING, z))
    # arc-length parameter across the vault, for the diagonals
    pts = np.array(VA)
    s = np.concatenate([[0.0], np.cumsum(np.linalg.norm(pts[1:] - pts[:-1], axis=1))])
    s /= s[-1]
    nrm2 = [vault_n(x) for x, _ in VA]
    for i in range(6):
        za, zb = rib_z(i), (rib_z(i + 1) if i < 5 else Z1 - 0.9)
        for sgn in (1, -1):                              # diagonal ribs: each bay reads as a cross vault
            path, nn = [], []
            for j, (x, y) in enumerate(VA):
                t = s[j] if sgn > 0 else 1.0 - s[j]
                path.append((x, SPRING + y - 0.01, za + (zb - za) * t))
                nn.append((nrm2[j][0], nrm2[j][1], 0.0))
            surf_rib(path[1:-1], nn[1:-1], 0.24, 0.16, "steel", "rib_brass")
        zc = (za + zb) / 2.0                             # boss where the diagonals cross
        lathe((0, 13.0 - 0.02, zc), [(0.0, -0.34), (0.16, -0.3), (0.3, -0.2), (0.36, -0.08), (0.36, 0.0)],
              [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}, {"band": "steel_dark"}], n=10)
    # ridge and two purlins a side
    for x, w, d in ((0.0, 0.3, 0.2), (-10.1, 0.26, 0.2), (10.1, 0.26, 0.2), (-5.2, 0.2, 0.14), (5.2, 0.2, 0.14)):
        n2 = vault_n(x) if abs(x) > 0.01 else np.array([0.0, -1.0])
        path = [(x, vault_y(x) - 0.01, z) for z in np.linspace(Z0, Z1 - 0.7, 13)]
        surf_rib(path, [(n2[0], n2[1], 0.0)] * len(path), w, d, "rivet_strip" if abs(x) > 6 else "steel", "rib_brass" if x == 0.0 else "steel_dark")


def pier(fr, a, y_floor):
    """Engaged pier under a rib: pilaster strip, half-round shaft, moulded base and capital."""
    sgn = 1.0 if fr.n[0] < 0 else -1.0           # starboard wall: shaft faces -x
    # pilaster behind the shaft (rivet strips show either side of it)
    for s0, s1 in ((-0.45, -0.2), (0.2, 0.45)):
        band_rect(fr, a + s0, a + s1, 0.0, SPRING, "rivet_strip", d=0.1, vertical=True)
    band_rect(fr, a - 0.2, a + 0.2, 0.0, SPRING, "steel_dark", d=0.1, vertical=True)
    for sd in (-1, 1):
        e = a + sd * 0.45
        k.quad(fr.P(e, 0.0, 0.0), fr.P(e, SPRING, 0.0), fr.P(e, SPRING, 0.1), fr.P(e, 0.0, 0.1), "steel_dark", face_to=fr.P(e + sd, 3.0, 0.05))
    S = SPRING
    nodes = [(0.31, 0.0), (0.31, 0.22), (0.25, 0.34), (0.2, 0.4), (0.2, S - 1.0), (0.24, S - 0.94), (0.24, S - 0.84), (0.2, S - 0.78),
             (0.2, S - 0.62), (0.3, S - 0.36), (0.33, S - 0.3), (0.33, S - 0.08), (0.29, S)]
    segs = [{"band": "steel"}, {"band": "rib_steel"}, {"band": "brass"}, {"band": "pipe_iron"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"},
            {"band": "steel"}, {"band": "rib_steel"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}]
    c = fr.P(a, 0.0, 0.08)
    arc = (math.pi / 2, math.pi * 1.5) if sgn > 0 else (-math.pi / 2, math.pi / 2)
    lathe(c, nodes, segs, n=10, arc=arc, ref=(1, 0, 0))
    if y_floor < -0.1:
        # in the well the pier stands on a hull buttress
        for s0, s1, band in ((-0.45, 0.45, None),):
            rect(fr, a - 0.45, a + 0.45, y_floor, -0.5, "hull", d=0.3)
            for sd in (-1, 1):
                e = a + sd * 0.45
                k.quad(fr.P(e, y_floor, 0.05), fr.P(e, -0.5, 0.05), fr.P(e, -0.5, 0.3), fr.P(e, y_floor, 0.3), "steel_dark", face_to=fr.P(e + sd, -2.5, 0.2))
            band_rect(fr, a - 0.45, a + 0.45, y_floor, y_floor + 0.5, "strake", d=0.34)
            band_rect(fr, a - 0.5, a + 0.5, -0.5, 0.0, "girder", d=0.36, v=(0.0, 1.0))
            for sd in (-1, 1):
                e = a + sd * 0.5
                k.quad(fr.P(e, -0.5, 0.2), fr.P(e, 0.0, 0.2), fr.P(e, 0.0, 0.36), fr.P(e, -0.5, 0.36), "steel_dark", face_to=fr.P(e + sd, -0.25, 0.3))
            k.quad(fr.P(a - 0.5, 0.0, 0.0), fr.P(a + 0.5, 0.0, 0.0), fr.P(a + 0.5, 0.0, 0.36), fr.P(a - 0.5, 0.0, 0.36), "steel_bare", face_to=fr.P(a, 1.0, 0.2))
            k.quad(fr.P(a - 0.5, -0.5, 0.0), fr.P(a + 0.5, -0.5, 0.0), fr.P(a + 0.5, -0.5, 0.36), fr.P(a - 0.5, -0.5, 0.36), "steel_dark", face_to=fr.P(a, -1.5, 0.2))


# ============================================================================ side walls
LANCET = arch_hr(1.0, 1.8, 7)       # 2 m lancet niche head


def wall_bay(fr, a0, a1, y_floor, idx):
    """One bay of a side wall between two piers: plinth, two lancet niches with
    service band and tall enamel panels, cornice. In the well: hull lining below."""
    za, zb = a0 + 0.45, a1 - 0.45
    zm = (a0 + a1) / 2.0
    inward = (0.0, zm)
    k.wall((fr.o[0], za), (fr.o[0], zb), 0.0, [("plinth", 0.5, 0.12)], inward=inward, u0=idx * 0.37)
    holes = []
    for j, ac in enumerate((zm - 1.36, zm + 1.36)):
        holes.append((ac, 1.0, 0.5, 3.5, LANCET))
        recess(fr, ac, 1.0, 0.5, 3.5, LANCET, 0.3)
        band_rect(fr, ac - 1.0, ac + 1.0, 0.5, 1.5, "greeble", d=-0.3, u0=((idx * 2 + j) % 4) * 0.25)
        rect(fr, ac - 1.0, ac + 1.0, 1.5, 3.5, "panel", d=-0.3, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
        arch_fill(fr, ac, 3.5, LANCET, "vault", -0.3)
        qi = (idx * 2 + j) % 8                           # brass quatrefoil roundel in the head
        va, vb = k.band_v("quatrefoil")
        rect(fr, ac - 0.4, ac + 0.4, 3.62, 4.42, "trim", d=-0.27, uv=[(qi / 8.0, vb), ((qi + 1) / 8.0, vb), ((qi + 1) / 8.0, va), (qi / 8.0, va)])
    face_holes(fr, za, zb, 0.5, 5.5, holes, "steel")
    k.wall((fr.o[0], za), (fr.o[0], zb), 5.5, [("cornice", 0.5, 0.2)], inward=inward, u0=idx * 0.21)


def wall_hull(fr, a0, a1):
    """Hull lining of the launch well below deck level, with the deck-level girder."""
    k.wall((fr.o[0], a0), (fr.o[0], a1), WELL, [({"mat": "hull"}, 4.0, 0.05), ("strake", 0.5, 0.1), ("girder", 0.5, 0.2)],
           inward=(0.0, (a0 + a1) / 2), cap=True)


def build_side_walls():
    for fr in (STAR, PORT):
        for i in range(6):
            a0 = rib_z(i) if i > 0 else Z0 + 0.26
            a1 = rib_z(i + 1) if i < 5 else Z1 - 0.9
            if i == 5:
                a1 = Z1 - 0.25
            wall_bay(fr, a0, a1, 0.0, i + (0 if fr is STAR else 3))
            pier(fr, a0, 0.0 if a0 < EDGE else WELL)
        # the well lining, bay by bay between the buttresses
        cuts = [EDGE] + [rib_z(i) for i in range(3, 6)] + [Z1]
        for a0, a1 in zip(cuts[:-1], cuts[1:]):
            wall_hull(fr, a0 + (0.45 if a0 > EDGE else 0.0), a1 - (0.45 if a1 < Z1 else 0.0))


# ============================================================================ floors
def build_floors():
    # inner deck: plates either side of the aisle, light strips along the aisle (the ship's own lamps)
    y = 0.0
    xs = [-HW, -1.5, -1.3, 1.3, 1.5, HW]
    for x0, x1, kind in ((-HW, -1.5, "deck"), (-1.3, 1.3, "aisle"), (1.5, HW, "deck")):
        z_end = EDGE - 0.25
        k.plane([(x0, y, Z0), (x1, y, Z0), (x1, y, z_end), (x0, y, z_end)], "deck", face_to=(0, 5, 8),
                col=(0.92, 0.95, 1.0) if kind == "aisle" else None)
    for sx in (-1, 1):                                   # guide strips toward the hatch
        xa, xb = sx * 1.3, sx * 1.5
        lo, hi = min(xa, xb), max(xa, xb)
        k.quad((lo, y, 2.0), (lo, y, EDGE - 0.25), (hi, y, EDGE - 0.25), (hi, y, 2.0), "lampstrip", face_to=(0, 5, 8),
               col=SHIP_TEAL + (0.3,))
        k.plane([(lo, y, Z0), (hi, y, Z0), (hi, y, 2.0), (lo, y, 2.0)], "deck", face_to=(0, 5, 8))
    # hazard edge along the drop into the well; a tread plate where the gantry lands
    for x0, x1, band in ((-HW, -1.5, "hazard"), (-1.5, 1.5, "tread"), (1.5, 8.9, "hazard"), (8.9, HW, "tread")):
        k.quad((x0, y, EDGE), (x1, y, EDGE), (x1, y, EDGE - 0.25), (x0, y, EDGE - 0.25), band, face_to=(0, 5, 8), u0=x0 / 4.0)
    # deck slab edge seen from the well
    k.quad((-HW, -0.5, EDGE), (HW, -0.5, EDGE), (HW, 0.0, EDGE), (-HW, 0.0, EDGE), "girder", face_to=(0, 0, 30))
    # the well floor: dark plates, a drain channel, hazard ring round the pad column
    yw = WELL
    for x0, x1, mat, sc in ((-HW, 4.0, "deck", 0.5), (4.0, 4.6, "grate", 1.0), (4.6, HW, "deck", 0.5)):
        k.plane([(x0, yw, EDGE), (x1, yw, EDGE), (x1, yw, Z1), (x0, yw, Z1)], mat, sc, face_to=(0, 5, 26),
                col=(0.62, 0.68, 0.74) if mat == "deck" else None)


def build_well_walls():
    # front wall of the well (under the deck edge), facing the pad
    fr = Fr((0, 0, EDGE), (1, 0, 0), (0, 0, 1))
    rect(fr, -HW, HW, WELL + 0.5, -1.0, "hull")
    band_rect(fr, -HW, HW, WELL, WELL + 0.5, "strake", d=0.06)
    band_rect(fr, -HW, HW, -1.0, -0.5, "strake", d=0.06, u0=0.4)
    for y in (WELL + 0.5, -1.0):
        k.quad(fr.P(-HW, y, 0), fr.P(HW, y, 0), fr.P(HW, y, 0.06), fr.P(-HW, y, 0.06), "steel_dark", face_to=fr.P(0, y + (1 if y < -2 else -1), 0.03))
    # sill wall under the bay mouth, facing the pad
    fs = Fr((0, 0, Z1), (1, 0, 0), (0, 0, -1))
    rect(fs, -HW, HW, WELL + 0.5, SILL - 0.5, "hull")
    band_rect(fs, -HW, HW, WELL, WELL + 0.5, "strake", d=0.06)
    band_rect(fs, -HW, HW, SILL - 0.5, SILL, "girder", d=0.1)
    k.quad(fs.P(-HW, SILL - 0.5, 0), fs.P(HW, SILL - 0.5, 0), fs.P(HW, SILL - 0.5, 0.1), fs.P(-HW, SILL - 0.5, 0.1), "steel_dark", face_to=fs.P(0, WELL, 0.05))
    k.quad(fs.P(-HW, WELL + 0.5, 0), fs.P(HW, WELL + 0.5, 0), fs.P(HW, WELL + 0.5, 0.06), fs.P(-HW, WELL + 0.5, 0.06), "steel_dark", face_to=fs.P(0, 0, 0.03))
    # sill top: a broad steel coaming the air-field emitters sit on
    k.plane([(-HW, SILL, Z1 - 0.1), (HW, SILL, Z1 - 0.1), (HW, SILL, Z1 + 0.9), (-HW, SILL, Z1 + 0.9)], "steel", face_to=(0, 5, 39))


# ============================================================================ bay mouth
def build_mouth():
    zc = 39.2
    prof = Profile([(-0.7, 0.0), (-0.7, 0.5), (-0.4, 0.9), (0.2, 0.9), (0.5, 0.6), (0.7, 0.6), (0.7, 0.0)],
                   [{"band": "strake"}, {"band": "hazard"}, {"band": "girder"}, {"band": "steel_bare"}, {"band": "steel"}, {"band": "steel_dark"}], smooth=False)
    path = [(-HW, SILL, zc), (-HW, SPRING, zc)] + [(x, SPRING + y, zc) for x, y in VA[1:-1]] + [(HW, SPRING, zc), (HW, SILL, zc)]
    path = path[::-1]
    k.sweep(np.array(path), prof, B=(0, 0, 1))
    # air-field emitters on the frame's inner face and along the sill
    P = np.array(path)
    cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(P[1:] - P[:-1], axis=1))])
    total = cum[-1]
    n = 26
    for i in range(n):
        s = total * (i + 0.5) / n
        j = int(np.searchsorted(cum, s) - 1)
        j = min(max(j, 0), len(P) - 2)
        t = (s - cum[j]) / max(cum[j + 1] - cum[j], 1e-9)
        p = P[j] + (P[j + 1] - P[j]) * t
        T = unit(P[j + 1] - P[j])
        Nn = np.cross(v3(0, 0, 1), T)
        if np.dot(Nn, v3(0, 4, zc) - p) < 0:
            Nn = -Nn
        c = p + Nn * 0.98 + v3(0, 0, 0.12)
        B = np.stack([T, Nn, np.cross(T, Nn)], 1)
        k.box(c, (0.5, 0.16, 0.34), "steel_dark", basis=B, bevel=0.03, skip=("-y",))
        lc = c + Nn * 0.085
        q = [lc - T * 0.17 - B[:, 2] * 0.07, lc + T * 0.17 - B[:, 2] * 0.07, lc + T * 0.17 + B[:, 2] * 0.07, lc - T * 0.17 + B[:, 2] * 0.07]
        glow_quad(q[0], q[1], q[2], q[3], FIELD if not ALARM else (1.0, 0.45, 0.15), lc + Nn, 0.5)
    for i in range(11):
        x = -11.0 + i * 2.2
        box((x, SILL + 0.08, zc + 0.12), (0.5, 0.16, 0.34), "steel_dark", bevel=0.03, skip=("-y",))
        glow_quad((x - 0.17, SILL + 0.165, zc + 0.05), (x + 0.17, SILL + 0.165, zc + 0.05), (x + 0.17, SILL + 0.165, zc + 0.19), (x - 0.17, SILL + 0.165, zc + 0.19),
                  FIELD if not ALARM else (1.0, 0.45, 0.15), (x, 5, zc), 0.5)


# ============================================================================ hatch wall (the west front)
PORTAL_R, PORTAL_C, PORTAL_S = 3.85, 0.25, 4.4        # intrados radius, centre offset, springing height
GALLERY = arch_hr(0.5, 0.85, 5)


def build_hatch_wall():
    fr = HATCH
    arch = arch_c(PORTAL_R, PORTAL_C, 10)
    hwp = PORTAL_R - PORTAL_C                          # 3.6
    # --- tympanum and jamb faces (wall plane), split at the door hole's edges
    pts = [(x, PORTAL_S + y) for x, y in arch]
    ins = []
    for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
        ins.append((xa, ya))
        for xe in (-3.0, 3.0):
            if xa < xe < xb:
                t = (xe - xa) / (xb - xa)
                ins.append((xe, ya + (yb - ya) * t))
    ins.append(pts[-1])
    for (xa, ya), (xb, yb) in zip(ins[:-1], ins[1:]):
        xm = (xa + xb) / 2
        if abs(xm) > 3.0:
            poly_on(fr, [(xa, 0.0), (xb, 0.0), (xb, yb), (xa, ya)], "steel")
        else:
            poly_on(fr, [(xa, 6.0), (xb, 6.0), (xb, yb), (xa, ya)], "enamel")
    # door reveal (the wall is 1 m thick; the door frame sits 0.52 m back)
    for sx in (-1, 1):
        k.quad((sx * 3.0, 0.0, 1.0), (sx * 3.0, 6.0, 1.0), (sx * 3.0, 6.0, 0.46), (sx * 3.0, 0.0, 0.46), {"band": "rivet_strip", "us": 1.0}, face_to=(0, 3, 0.8))
    k.quad((-3.0, 6.0, 1.0), (3.0, 6.0, 1.0), (3.0, 6.0, 0.46), (-3.0, 6.0, 0.46), "rivet_strip", face_to=(0, 3, 0.8))
    band_rect(fr, -3.3, 3.3, 6.0, 6.25, "rib_brass", d=0.08)                     # lintel
    for a0, a1, y0, y1, nx, ny in ((-3.3, 3.3, 6.25, 6.25, 0, 1), (-3.3, 3.3, 6.0, 6.0, 0, -1)):
        k.quad(fr.P(a0, y0, 0), fr.P(a1, y0, 0), fr.P(a1, y0, 0.08), fr.P(a0, y0, 0.08), "brass", face_to=fr.P(0, y0 + ny, 0.04))
    # --- archivolts: two moulded orders stepping out from the intrados
    path = [fr.P(-hwp, 0.0, 0.0), fr.P(-hwp, PORTAL_S, 0.0)] + [fr.P(x, PORTAL_S + y, 0.0) for x, y in arch[1:-1]] + [fr.P(hwp, PORTAL_S, 0.0), fr.P(hwp, 0.0, 0.0)]
    sweep_on(path, [(0.0, 0.0), (0.10, 0.0), (0.14, 0.04), (0.14, 0.17), (0.25, 0.17), (0.30, 0.22), (0.30, 0.36), (0.22, 0.44), (0.0, 0.44)],
             [{"band": "steel_dark"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "steel_dark"}, {"band": "steel_bare"}, {"band": "rib_steel"}, {"band": "brass"}, {"band": "steel"}],
             fr.n, fr.P(0, 60.0, 0.0))
    # jamb shafts with bases and capitals
    for sx in (-1, 1):
        nodes = [(0.2, 0.0), (0.2, 0.18), (0.15, 0.28), (0.12, 0.32), (0.12, PORTAL_S - 0.5), (0.15, PORTAL_S - 0.46), (0.15, PORTAL_S - 0.4),
                 (0.12, PORTAL_S - 0.36), (0.19, PORTAL_S - 0.12), (0.19, PORTAL_S)]
        segs = [{"band": "steel"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "pipe_brass"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"},
                {"band": "rib_brass"}, {"band": "brass"}]
        lathe(fr.P(sx * 3.3, 0.0, 0.0), nodes, segs, n=10, arc=(math.pi, 2 * math.pi), ref=(1, 0, 0), axis=UP)
    # --- seal bosses: flat mounting discs for the three Order seals
    for sx, sy in ((-4.7, 1.7), (4.7, 1.7), (0.0, 6.85)):
        lathe(fr.P(sx, sy, 0.0), [(0.64, 0.0), (0.64, 0.035), (0.58, 0.07), (0.0, 0.07)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "steel_dark"}],
              n=16, axis=(0, 0, 1), ref=(1, 0, 0))
    # --- lower wall either side of the portal: plinth, tall panels, service band, gallery of niches, cornice
    for sx in (-1, 1):
        x0, x1 = (4.04, HW - 0.3) if sx > 0 else (-HW + 0.3, -4.04)
        k.wall((x0, Z0), (x1, Z0), 0.0, [("plinth", 0.5, 0.12), ({"mat": "panel"}, 2.0, 0.04), ("greeble", 1.0, 0.09)], inward=(0, 5), u0=0.25 * sx)
        holes = []
        for j in range(5):
            ac = sx * (5.2 + 1.3 * j)
            holes.append((ac, 0.5, 3.8, 4.6, GALLERY))
            recess(fr, ac, 0.5, 3.8, 4.6, GALLERY, 0.24, reveal="steel_dark")
            rect(fr, ac - 0.5, ac + 0.5, 3.8, 4.6, "vault", d=-0.24)
            arch_fill(fr, ac, 4.6, GALLERY, "vault", -0.24)
            # the plinth where a figure stood (the Order took them down)
            box(fr.P(ac, 3.86, -0.12), (0.5, 0.12, 0.2), "brass", bevel=0.02, skip=("-y", "-z"))
        face_holes(fr, min(x0, x1), max(x0, x1), 3.5, 5.5, holes, "steel")
        k.wall((x0, Z0), (x1, Z0), 5.5, [("cornice", 0.5, 0.2)], inward=(0, 5))
    # --- the gable: frieze, plates up to the vault, pilaster strips
    band_y = 6.0
    for sx in (-1, 1):
        x0, x1 = (4.5, 10.4) if sx > 0 else (-10.4, -4.5)
        band_rect(fr, x0, x1, 6.15, 7.15, "arcade", d=0.07)
        for yy in (6.15, 7.15):
            k.quad(fr.P(x0, yy, 0), fr.P(x1, yy, 0), fr.P(x1, yy, 0.07), fr.P(x0, yy, 0.07), "steel_dark", face_to=fr.P(0, yy + (1 if yy > 7 else -1), 0.03))
    ext_r = PORTAL_R + 0.44
    ext = [(x, PORTAL_S + y) for x, y in arch_c(ext_r, PORTAL_C, 10)]
    ext_hw = ext_r - PORTAL_C

    def ext_y(x):
        for (xa, ya), (xb, yb) in zip(ext[:-1], ext[1:]):
            if xa - 1e-9 <= x <= xb + 1e-9:
                return ya + (yb - ya) * (x - xa) / max(xb - xa, 1e-9)
        return PORTAL_S

    xs = sorted(set([round(x, 4) for x, _ in VA] + [round(x, 4) for x, _ in ext]))
    for xa, xb in zip(xs[:-1], xs[1:]):
        xm = (xa + xb) / 2
        inside = abs(xm) < ext_hw
        la, lb = (ext_y(xa), ext_y(xb)) if inside else (6.0, 6.0)
        poly_on(fr, [(xa, la), (xb, lb), (xb, vault_y(xb)), (xa, vault_y(xa))], "steel", col=(0.85, 0.88, 0.95))
    for x in (-4.5, 4.5, -8.2, 8.2):                    # pilaster strips running up into the vault
        yt = vault_y(x) - 0.05
        band_rect(fr, x - 0.13, x + 0.13, 6.0, yt, "rivet_strip", d=0.12, vertical=True)
        for sd in (-1, 1):
            e = x + sd * 0.13
            k.quad(fr.P(e, 6.0, 0.0), fr.P(e, yt, 0.0), fr.P(e, yt, 0.12), fr.P(e, 6.0, 0.12), "steel_dark", face_to=fr.P(e + sd, 8, 0.06))



# ============================================================================ lamps (every light hangs from or sits in a fixture)
def lantern(x, z, y_top, y_lamp, power=150.0, scale=1.0, color=None):
    """Pendant lantern on a chain: brass roof, six-sided glass, brass foot."""
    col = color or SHIP_LAMP
    s = scale
    k.pipe([(x, y_top, z), (x, y_lamp + 0.62 * s, z)], r=0.022, band="chain", n=5, caps=None)
    lathe((x, y_lamp, z), [(0.03 * s, 0.62 * s), (0.07 * s, 0.56 * s), (0.3 * s, 0.4 * s), (0.33 * s, 0.34 * s), (0.27 * s, 0.32 * s)],
          [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}, {"band": "steel_dark"}], n=6)
    glow_lathe((x, y_lamp, z), [(0.2 * s, -0.12 * s), (0.27 * s, 0.0), (0.27 * s, 0.32 * s)], col, n=6)
    lathe((x, y_lamp, z), [(0.0, -0.34 * s), (0.05 * s, -0.3 * s), (0.08 * s, -0.2 * s), (0.22 * s, -0.14 * s), (0.22 * s, -0.1 * s)],
          [{"band": "brass"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=6)
    for i in range(6):                                   # cage bars over the glass
        a = math.pi / 6 + i * math.pi / 3
        px, pz = x + math.cos(a) * 0.285 * s, z + math.sin(a) * 0.285 * s
        box((px, y_lamp + 0.11 * s, pz), (0.03 * s, 0.46 * s, 0.03 * s), "brass", skip=("+y", "-y"))
    lc = (1.0, 0.16, 0.08) if ALARM and color is None else (1.0, 0.66, 0.36)
    k.light((x, y_lamp + 0.1 * s, z), color=lc, energy=power * (0.3 if ALARM and color is None else 1.0), size=0.3 * s)
    k.anchor("halo", (x, y_lamp + 0.1 * s, z), (0, -1, 0), color=list(col), size=1.5 * s)


def bracket_lamp(fr, a, y, reach=0.5, power=55.0, color=None):
    """Wall lamp on a scrolled brass arm (pier or wall), small hanging lantern."""
    col = color or SHIP_LAMP
    p0 = fr.P(a, y, 0.1)
    tip = fr.P(a, y + 0.28, reach)
    k.pipe([p0, fr.P(a, y, reach * 0.55), fr.P(a, y + 0.28, reach * 0.8), tip], r=0.028, band="brass", n=6, bend=0.14)
    lathe(p0 - fr.n * 0.02, [(0.11, 0.0), (0.11, 0.03), (0.06, 0.06), (0.0, 0.06)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=8, axis=fr.n,
          ref=(0, 1, 0))
    lc = tip - UP * 0.34
    lathe(lc, [(0.02, 0.36), (0.13, 0.26), (0.15, 0.22)], [{"band": "brass"}, {"band": "rib_brass"}], n=6)
    glow_lathe(lc, [(0.1, 0.0), (0.14, 0.06), (0.14, 0.22)], col, n=6)
    lathe(lc, [(0.0, -0.12), (0.04, -0.08), (0.1, -0.02), (0.1, 0.0)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=6)
    bc = (1.0, 0.16, 0.08) if ALARM and color is None else ((1.0, 0.66, 0.36) if color is None else color)
    k.light(lc + UP * 0.08 + fr.n * 0.05, color=bc, energy=power * (0.4 if ALARM and color is None else 1.0), size=0.16)
    k.anchor("halo", lc + UP * 0.1, fr.n, color=list(col), size=0.8)


def work_light(base, aim, h=1.35, power=120.0):
    """Caged work light on a post bolted to the pad rim, leaning in over the pad."""
    base, aim = v3(base), v3(aim)
    d = unit((aim - base) * v3(1, 0, 1))
    head = base + UP * h + d * 0.28
    k.pipe([base - UP * 0.5, base + UP * (h - 0.25), head], r=0.04, band="pipe_iron", n=6, bend=0.18)
    box(base - UP * 0.3, (0.22, 0.5, 0.22), "steel_dark", bevel=0.02)
    ax = unit(d - UP * 0.45)
    lathe(head, [(0.07, -0.1), (0.17, -0.06), (0.2, 0.06), (0.2, 0.12)], [{"band": "steel_dark"}, {"band": "hazard"}, {"band": "steel_bare"}], n=8, axis=ax)
    glow_lathe(head, [(0.185, 0.12), (0.12, 0.17), (0.0, 0.19)], PAD_LAMP, n=8, axis=ax)
    for i in range(2):                                   # guard bars across the lens
        sdir = unit(np.cross(ax, UP)) if i == 0 else unit(np.cross(ax, np.cross(ax, UP)))
        B = np.stack([sdir, unit(np.cross(ax, sdir)), ax], 1)
        k.box(head + ax * 0.2, (0.42, 0.025, 0.025), "steel_bare", basis=B)
    lc = (1.0, 0.14, 0.06) if ALARM else (1.0, 0.56, 0.22)
    k.light(head + ax * 0.3, color=lc, energy=power, size=0.2, kind="spot", direction=ax, spot=120.0, blend=0.7)
    k.anchor("halo", head + ax * 0.22, ax, color=list(PAD_LAMP), size=1.1)
    return head


# ============================================================================ the pad, its column and cradle arms
APO = 7.0 * math.cos(math.pi / 8)


def oct_r(th, apo=APO):
    a = (th + math.pi / 8) % (math.pi / 4) - math.pi / 8
    return apo / math.cos(a)


def build_pad():
    NA = 48
    ths = [2 * math.pi * i / NA for i in range(NA + 1)]

    def ring(fn, y=0.0):
        return np.array([(PAD[0] + math.cos(t) * fn(t), y, PAD[2] + math.sin(t) * fn(t)) for t in ths])

    r_in = lambda t: oct_r(t, APO - 0.27)
    r_out = lambda t: oct_r(t)
    up = PAD + v3(0, 9, 0)
    # centre disc, painted ring, field, hazard border
    for fa, fb, spec in ((lambda t: 0.0, lambda t: 2.75, "pad"), (lambda t: 2.75, lambda t: 3.0, "band:enamel"), (lambda t: 3.0, r_in, "pad"), (r_in, r_out, "band:hazard")):
        A, B = ring(fa), ring(fb)
        if spec.startswith("band:"):
            ribbon(B, A, spec[5:], face_to=up, col=(0.55, 0.55, 0.5) if spec.endswith("enamel") else None)
        else:
            P = np.concatenate([A, B])
            UVt = k.tile_uv(P, v3(0, 1, 0), 0.5)
            n = len(A)
            k.emit(P, UVt, [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)], spec, face_to=up)
    # rim girders, and the underside
    V = [PAD + v3(math.cos(math.pi / 8 + i * math.pi / 4) * 7.0, 0, math.sin(math.pi / 8 + i * math.pi / 4) * 7.0) for i in range(9)]
    for i in range(8):
        a, b = V[i], V[i + 1]
        out = (a + b) / 2 + ((a + b) / 2 - PAD) * 2
        k.quad(a - UP * 0.2, b - UP * 0.2, b, a, "hazard", face_to=out, u0=i * 0.3)
        k.quad(a - UP * 0.7, b - UP * 0.7, b - UP * 0.2, a - UP * 0.2, "girder", face_to=out, u0=i * 0.5)
    Pu = np.array([v - UP * 0.7 for v in V[:8]] + [PAD - UP * 0.7])
    k.emit(Pu, k.tile_uv(Pu, v3(0, 1, 0)), [(i, (i + 1) % 8, 8) for i in range(8)], "hull", face_to=PAD - UP * 9, col=(0.8, 0.8, 0.85))
    # guide lines for the gunship's skids (painted)
    for sx in (-1.2, 1.2):
        k.quad(PAD + v3(sx - 0.06, 0.005, -5.6), PAD + v3(sx - 0.06, 0.005, 5.6), PAD + v3(sx + 0.06, 0.005, 5.6), PAD + v3(sx + 0.06, 0.005, -5.6), "enamel", face_to=up, col=(0.55, 0.55, 0.5))
    # landing lights let into the deck at the middle of each side
    for i in range(8):
        t = i * math.pi / 4
        d, tg = v3(math.cos(t), 0, math.sin(t)), v3(-math.sin(t), 0, math.cos(t))
        c = PAD + d * 5.9
        k.quad(c - tg * 1.72 - d * 0.14 + UP * 0.004, c + tg * 1.72 - d * 0.14 + UP * 0.004, c + tg * 1.72 + d * 0.14 + UP * 0.004, c - tg * 1.72 + d * 0.14 + UP * 0.004,
               "rivet_strip", face_to=up)
        glow_quad(c - tg * 1.6 - d * 0.06 + UP * 0.008, c + tg * 1.6 - d * 0.06 + UP * 0.008, c + tg * 1.6 + d * 0.06 + UP * 0.008, c - tg * 1.6 + d * 0.06 + UP * 0.008,
                  PAD_LAMP, up, 0.85)
        k.anchor("blink", c + UP * 0.05, (0, 1, 0), color=list(PAD_LAMP), size=0.5, period=2.4, duty=0.82, phase=i / 8.0)
    # caged work lights on the four diagonal sides, just outside the walk edge
    for i in range(4):
        t = math.pi / 4 + i * math.pi / 2
        d = v3(math.cos(t), 0, math.sin(t))
        work_light(PAD + d * (APO + 0.16), PAD + v3(0, 1.2, 0))
    # column
    cb = PAD + v3(0, WELL, 0)
    lathe(cb, [(2.62, 0.0), (2.62, 0.3), (2.42, 0.5), (2.3, 0.56), (2.3, 2.1), (2.34, 2.12), (2.34, 2.26), (2.3, 2.28), (2.3, 3.45), (2.46, 3.6), (2.46, 3.8), (3.0, 4.3)],
          [{"band": "strake"}, {"band": "steel_dark"}, {"band": "brass"}, {"mat": "hull"}, {"band": "steel_dark"}, {"band": "lampstrip", "col": SHIP_TEAL + (1.0,)},
           {"band": "steel_dark"}, {"mat": "hull"}, {"band": "rib_steel"}, {"band": "rivet_strip"}, {"band": "girder"}], n=16)
    k.anchor("halo", cb + v3(0, 2.2, 2.4), (0, 0, 1), color=list(SHIP_TEAL), size=1.6)
    # hazard ring painted on the well floor round the column
    A = np.array([(cb[0] + math.cos(t) * 2.9, WELL + 0.004, cb[2] + math.sin(t) * 2.9) for t in ths])
    B = np.array([(cb[0] + math.cos(t) * 3.15, WELL + 0.004, cb[2] + math.sin(t) * 3.15) for t in ths])
    ribbon(B, A, "hazard", face_to=up)
    # cradle arms: four box girders from the column up to the pad's underside
    for i in range(4):
        t = math.pi / 4 + i * math.pi / 2
        d = v3(math.cos(t), 0, math.sin(t))
        a, b = PAD + d * 2.2 + UP * -3.3, PAD + d * 5.7 + UP * -0.72
        ax = unit(b - a)
        side = unit(np.cross(UP, ax))
        upv = np.cross(ax, side)
        B3 = np.stack([side, upv, ax], 1)
        L = float(np.linalg.norm(b - a))
        k.box((a + b) / 2, (0.46, 0.62, L), {"+x": "girder", "-x": "girder", "+y": "steel_dark", "-y": "rivet_strip"}, basis=B3, skip=("+z", "-z"), bevel=0.03)
        box(b - UP * 0.02 + d * 0.1, (0.9, 0.12, 0.9), "steel_dark", basis=yaw_basis(-t), bevel=0.02, skip=("+y",))


# ============================================================================ rails, gantry, stairs, landing
def handrail(a, b, h=1.05, posts=None, kick=True):
    """Hand rail from a to b (walk-surface points): posts, brass top rail, iron mid rail."""
    a, b = v3(a), v3(b)
    L = float(np.linalg.norm(b - a))
    n = posts or max(2, int(round(L / 1.35)) + 1)
    for i in range(n):
        p = a + (b - a) * (i / (n - 1))
        k.pipe([p, p + UP * h], r=0.028, band="pipe_iron", n=5, caps=None)
        lathe(p, [(0.07, 0.0), (0.07, 0.04), (0.035, 0.07)], [{"band": "steel_dark"}, {"band": "steel_bare"}], n=6)
    k.pipe([a + UP * h, b + UP * h], r=0.034, band="pipe_brass", n=6)
    k.pipe([a + UP * (h * 0.52), b + UP * (h * 0.52)], r=0.02, band="pipe_iron", n=5, caps=None)


def gantry(z0, z1, rails=True, lights_under=True):
    yt = 0.02
    up = v3(0, 9, (z0 + z1) / 2)
    k.plane([(-1.3, yt, z0), (1.3, yt, z0), (1.3, yt, z1), (-1.3, yt, z1)], "grate", 1.0, face_to=up)
    for sx in (-1, 1):
        lo, hi = sorted((sx * 1.3, sx * 1.5))
        k.quad((lo, yt, z0), (lo, yt, z1), (hi, yt, z1), (hi, yt, z0), {"band": "tread"}, face_to=up)
        k.quad((sx * 1.5, yt - 0.5, z0), (sx * 1.5, yt - 0.5, z1), (sx * 1.5, yt, z1), (sx * 1.5, yt, z0), "girder", face_to=(sx * 9, 0, (z0 + z1) / 2))
        k.quad((sx * 1.3, yt - 0.5, z0), (sx * 1.3, yt - 0.5, z1), (sx * 1.3, yt - 0.1, z1), (sx * 1.3, yt - 0.1, z0), "steel_dark", face_to=(0, -0.3, (z0 + z1) / 2))
        lo2, hi2 = sorted((sx * 1.3, sx * 1.5))
        k.quad((lo2, yt - 0.5, z0), (lo2, yt - 0.5, z1), (hi2, yt - 0.5, z1), (hi2, yt - 0.5, z0), {"band": "lampstrip", "col": SHIP_TEAL + (1.0 if lights_under else 0.0,)},
               face_to=(0, -9, (z0 + z1) / 2))
        if rails:
            handrail((sx * 1.45, yt, z0 + 0.12), (sx * 1.45, yt, z1 - 0.12))
    k.plane([(-1.3, yt - 0.1, z0), (1.3, yt - 0.1, z0), (1.3, yt - 0.1, z1), (-1.3, yt - 0.1, z1)], "steel", face_to=(0, -9, (z0 + z1) / 2), col=(0.55, 0.6, 0.65))
    nb = max(2, int((z1 - z0) / 1.3) + 1)
    for i in range(nb):                                  # cross beams
        z = z0 + 0.15 + (z1 - z0 - 0.3) * i / (nb - 1)
        box((0, yt - 0.28, z), (2.6, 0.34, 0.14), "steel_dark", skip=("+y", "+x", "-x"))
    if lights_under:
        zc = (z0 + z1) / 2
        k.light((0, -0.9, zc), color=(1.0, 0.16, 0.08) if ALARM else (0.2, 0.92, 0.8), energy=70.0, kind="area", size=2.6, direction=(0, -1, 0), spot=150.0)


def build_gantry():
    if not ALARM:
        gantry(EDGE, PAD[2] - APO + 0.02)
        for sx in (-1, 1):
            k.anchor("halo", (sx * 1.4, -0.5, 17.0), (0, -1, 0), color=list(SHIP_TEAL), size=1.4)
    else:
        # torn away: a stub on the deck side with its end bent down, the rest lies in the well
        gantry(EDGE, 16.0, rails=False, lights_under=False)
        up = v3(0, 9, 16)
        k.plane([(-1.5, 0.02, 16.0), (1.5, 0.02, 16.0), (1.3, -0.16, 16.45), (-1.1, -0.1, 16.3)], "grate", 1.0, face_to=up)
        k.plane([(-1.5, -0.08, 16.0), (1.5, -0.08, 16.0), (1.3, -0.26, 16.45), (-1.1, -0.2, 16.3)], "steel", face_to=(0, -9, 16), col=(0.5, 0.5, 0.55))
        for sx in (-1, 1):
            k.quad((sx * 1.5, -0.48, 16.0), (sx * 1.42, -0.7, 16.5 + 0.15 * sx), (sx * 1.42, -0.2, 16.5 + 0.15 * sx), (sx * 1.5, 0.02, 16.0), "girder",
                   face_to=(sx * 9, 0, 16))
            k.pipe([(sx * 1.45, 0.02, 14.7), (sx * 1.45, 1.05, 14.7), (sx * 1.45, 1.0, 15.6), (sx * 1.3, 0.5, 16.3 + 0.2 * sx)], r=0.03, band="pipe_brass", n=6, bend=0.2)
        k.anchor("sparks", (1.3, -0.1, 16.4), (0, -1, 0.4), period=1.7)
        k.anchor("sparks", (-1.2, -0.3, 16.3), (0, -1, 0.4), period=2.9)
        # the fallen span: where the greybox puts its wreck (local (0.6, -4.2, 17.6), tilted)
        cx, sxr = math.cos(0.5), math.sin(0.5)
        Rx = np.array([[1, 0, 0], [0, cx, -sxr], [0, sxr, cx]])
        cyw, syw = math.cos(0.3), math.sin(0.3)
        Ry = np.array([[cyw, 0, syw], [0, 1, 0], [-syw, 0, cyw]])
        cz, sz = math.cos(0.2), math.sin(0.2)
        Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
        Bm = Ry @ Rx @ Rz
        c = v3(0.6, -4.2, 17.6)
        k.box(c, (2.6, 0.12, 3.6), {"+y": {"mat": "grate", "vs": 1.0}, "-y": "steel_dark", "*": "steel_dark"}, basis=Bm)
        for sx in (-1, 1):
            k.box(c + Bm @ v3(sx * 1.4, -0.2, 0), (0.2, 0.5, 3.6), {"+x": "girder", "-x": "girder", "*": "steel_dark"}, basis=Bm)
        k.pipe([c + Bm @ v3(1.45, 0.05, -1.7), c + Bm @ v3(1.45, 1.0, -1.6), c + Bm @ v3(1.6, 0.9, 0.4), c + Bm @ v3(2.2, 0.2, 1.3)], r=0.03, band="pipe_brass", n=6, bend=0.2)
        k.pipe([c + Bm @ v3(-1.45, 0.05, 1.6), c + Bm @ v3(-1.5, 0.9, 1.5), c + Bm @ v3(-1.9, 0.6, -0.2)], r=0.03, band="pipe_brass", n=6, bend=0.2)


def build_stairs():
    a, b = v3(10.4, WELL, 27.5), v3(10.4, 0.0, 18.0)
    n = 20
    x0, x1 = 8.9, 11.9
    run = (a[2] - b[2]) / n
    for i in range(n):
        y = WELL + 0.25 * (i + 1)
        zf, zb = a[2] - run * i, a[2] - run * (i + 1)
        up = v3(10.4, y + 5, zf)
        k.quad((x0, y, zf), (x1, y, zf), (x1, y, zf - 0.2), (x0, y, zf - 0.2), {"band": "tread"}, face_to=up, u0=i * 0.31)
        k.plane([(x0, y, zf - 0.2), (x1, y, zf - 0.2), (x1, y, zb), (x0, y, zb)], "grate", 1.0, face_to=up)
        k.quad((x0, y - 0.25, zf), (x1, y - 0.25, zf), (x1, y, zf), (x0, y, zf), {"band": "steel_dark"}, face_to=v3(10.4, y, zf + 5))
    # stringers, soffit, posts
    for x, fx in ((x0, x0 - 5), (x1, x1 + 5)):
        A = [(x, a[1] - 0.3, a[2] + 0.2), (x, b[1] - 0.42, b[2])]
        B = [(x, a[1] + 0.32, a[2] + 0.2), (x, b[1] + 0.0, b[2] - 0.0)]
        ribbon(A, B, "girder", face_to=(fx, -2.5, 22.5))
    k.plane([(x0, a[1] - 0.3, a[2] + 0.2), (x1, a[1] - 0.3, a[2] + 0.2), (x1, b[1] - 0.42, b[2]), (x0, b[1] - 0.42, b[2])], "steel", face_to=(10.4, -9, 24), col=(0.5, 0.55, 0.6))
    for z in (24.4, 21.2):
        yt = WELL + (a[2] - z) / (a[2] - b[2]) * 5.0 - 0.4
        box((x0 + 0.12, (WELL + yt) / 2, z), (0.16, yt - WELL, 0.16), "rivet_strip", skip=("+y", "-y"))
    # hand rail on the open side, following the pitch
    P0, P1 = v3(x0 + 0.05, WELL + 0.25, a[2] - 0.2), v3(x0 + 0.05, 0.0, b[2] + 0.1)
    for i in range(6):
        p = P0 + (P1 - P0) * i / 5.0
        k.pipe([p, p + UP * 1.05], r=0.028, band="pipe_iron", n=5, caps=None)
    k.pipe([P0 + UP * 1.05, P1 + UP * 1.05], r=0.034, band="pipe_brass", n=6)
    k.pipe([P0 + UP * 0.55, P1 + UP * 0.55], r=0.02, band="pipe_iron", n=5, caps=None)
    # landing at the top of the stairs
    k.plane([(8.9, 0.0, EDGE), (HW, 0.0, EDGE), (HW, 0.0, 18.0), (8.9, 0.0, 18.0)], "deck", face_to=(10.4, 9, 16))
    k.quad((8.9, -0.4, 18.0), (8.9, -0.4, EDGE), (8.9, 0.0, EDGE), (8.9, 0.0, 18.0), "girder", face_to=(0, 0, 16), u0=0.2)
    k.quad((8.9, -0.4, 18.0), (HW, -0.4, 18.0), (HW, 0.0, 18.0), (8.9, 0.0, 18.0), "girder", face_to=(10.4, 0, 30))
    k.plane([(8.9, -0.4, EDGE), (HW, -0.4, EDGE), (HW, -0.4, 18.0), (8.9, -0.4, 18.0)], "steel", face_to=(10.4, -9, 16), col=(0.5, 0.55, 0.6))
    handrail((8.95, 0.0, 17.92), (8.95, 0.0, 14.62))
    for z in (15.0, 17.5):                               # knee braces under the landing
        k.pipe([(9.1, -0.4, z), (HW - 0.1, -2.6, z)], r=0.06, band="pipe_iron", n=6)


# ============================================================================ well dressing: tanks, pipes, fan, service lights
def fuel_tank(z):
    c = v3(-8.5, WELL, z)
    lathe(c, [(1.56, 0.0), (1.56, 0.25), (1.7, 0.4), (1.7, 1.16)], [{"band": "strake"}, {"band": "steel_dark"}, {"mat": "enamel"}], n=16)
    glow_lathe(c, [(1.705, 1.16), (1.705, 1.34)], PAD_LAMP if ALARM else AMBER, gain=0.9, n=16)
    lathe(c, [(1.7, 1.34), (1.7, 2.5), (1.52, 2.86), (1.0, 3.1), (0.36, 3.2), (0.36, 3.42), (0.0, 3.42)],
          [{"mat": "enamel"}, {"band": "oxblood"}, {"band": "steel"}, {"band": "steel_dark"}, {"band": "rib_brass"}, {"band": "brass"}], n=16)
    for h in (0.4, 1.1, 1.4, 2.5):
        lathe(c + UP * h, [(1.7, -0.04), (1.745, -0.03), (1.745, 0.03), (1.7, 0.04)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=16)
    # feed line up and over to the wall main
    k.pipe([c + UP * 3.4, c + UP * 3.9, (-11.45, WELL + 3.9, z), (-11.45, WELL + 1.5, z)], r=0.09, band="pipe_brass", n=7, bend=0.22)
    lathe((-11.45, WELL + 1.45, z), [(0.16, 0.0), (0.16, 0.1), (0.09, 0.14)], [{"band": "brass"}, {"band": "rib_brass"}], n=8)
    # rungs up the side facing the pad
    for i in range(7):
        yy = WELL + 0.5 + i * 0.38
        if 1.1 < yy - WELL < 1.45:
            continue
        box((-8.5 + 1.76, yy, z), (0.05, 0.035, 0.42), "steel_bare")
    k.light((-8.5 + 2.2, WELL + 1.25, z), color=(1.0, 0.14, 0.06) if ALARM else (1.0, 0.5, 0.16), energy=22.0, size=0.25)
    k.anchor("halo", (-8.5 + 1.75, WELL + 1.25, z), (1, 0, 0), color=list(PAD_LAMP if ALARM else AMBER), size=1.2)


def strip_light(fr, a0, a1, y, color, power=45.0, d=0.07):
    """Service strip light on a wall: lampstrip in a shallow steel tray."""
    band_rect(fr, a0, a1, y - 0.07, y + 0.07, "lampstrip", d=d, col=tuple(color) + (1.0,))
    k.quad(fr.P(a0, y + 0.07, 0), fr.P(a1, y + 0.07, 0), fr.P(a1, y + 0.07, d), fr.P(a0, y + 0.07, d), "steel_dark", face_to=fr.P((a0 + a1) / 2, y + 1, d / 2))
    k.quad(fr.P(a0, y - 0.07, 0), fr.P(a1, y - 0.07, 0), fr.P(a1, y - 0.07, d), fr.P(a0, y - 0.07, d), "steel_dark", face_to=fr.P((a0 + a1) / 2, y - 1, d / 2))
    lc = (1.0, 0.16, 0.08) if tuple(color) == RED else tuple(color)
    k.light(fr.P((a0 + a1) / 2, y - 0.05, 0.35), color=lc, energy=power, kind="area", size=min(a1 - a0, 3.0), direction=fr.n + v3(0, -0.5, 0), spot=160.0)
    k.anchor("halo", fr.P((a0 + a1) / 2, y, d + 0.05), fr.n, color=list(color), size=1.4)


def build_well():
    for z in (20.0, 32.0):
        fuel_tank(z)
    # service mains along the port wall, on saddles
    k.pipe([(-11.62, WELL + 0.8, EDGE + 0.1), (-11.62, WELL + 0.8, Z1 - 0.1)], r=0.3, band="pipe_iron", n=10, caps=None)
    k.pipe([(-11.72, WELL + 1.45, EDGE + 0.1), (-11.72, WELL + 1.45, Z1 - 0.1)], r=0.15, band="pipe_ivory", n=8, caps=None)
    for z in np.arange(16.2, 38.5, 3.1):
        box((-11.62, WELL + 0.25, z), (0.7, 0.5, 0.2), "steel_dark", bevel=0.03, skip=("-y",))
        box((-11.8, WELL + 1.15, z), (0.2, 0.5, 0.12), "steel_dark", skip=("-y", "+y"))
    # a branch climbs the wall and crosses overhead to the pad column (fuel for the cradle)
    k.pipe([(-11.62, WELL + 0.8, 29.4), (-11.62, WELL + 3.6, 29.4), (-2.25, WELL + 3.6, 26.75)], r=0.17, band="pipe_iron", n=8, bend=0.4)
    lathe((-11.62, WELL + 1.25, 29.4), [(0.24, 0.0), (0.24, 0.1), (0.17, 0.14)], [{"band": "brass"}, {"band": "rib_brass"}], n=8)
    k.anchor("steam", (-6.8, WELL + 3.6, 28.05), (0.2, -1, 0.3), length=1.6, period=5.5, color=[0.7, 0.8, 0.9])
    k.anchor("drip", (-4.5, WELL + 3.42, 27.4), (0, -1, 0), fall=3.4)
    # big extractor fan in the well's front wall
    ff = Fr((0, 0, EDGE), (1, 0, 0), (0, 0, 1))
    fc = ff.P(-5.6, -2.75, 0.0)
    lathe(fc, [(1.3, 0.0), (1.3, 0.14), (1.16, 0.26), (1.04, 0.26), (1.04, 0.03), (0.0, 0.03)],
          [{"band": "strake"}, {"band": "hazard"}, {"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "recess"}], n=20, axis=(0, 0, 1), ref=(1, 0, 0))
    for ang in (0.0, math.pi / 2):
        Bm = np.array([[math.cos(ang), -math.sin(ang), 0], [math.sin(ang), math.cos(ang), 0], [0, 0, 1]])
        k.box(fc + v3(0, 0, 0.24), (2.1, 0.07, 0.05), "steel_bare", basis=Bm)
    lathe(fc + v3(0, 0, 0.2), [(0.2, 0.0), (0.2, 0.06), (0.1, 0.1), (0.0, 0.1)], [{"band": "steel_dark"}, {"band": "brass"}, {"band": "brass"}], n=10, axis=(0, 0, 1), ref=(1, 0, 0))
    k.anchor("fan", fc + v3(0, 0, 0.1), (0, 0, 1), radius=0.98, rpm=40.0 if not ALARM else 140.0)
    # teal service strips (red under the alarm)
    fs = Fr((0, 0, Z1), (1, 0, 0), (0, 0, -1))
    strip_light(ff, 2.5, 7.5, -1.35, SHIP_TEAL, 60.0)
    strip_light(ff, -2.2, -0.2, -1.35, SHIP_TEAL, 30.0)
    strip_light(STAR, 29.5, 33.5, -1.3, SHIP_TEAL, 55.0, d=0.13)
    strip_light(STAR, 16.5, 19.5, -1.3, SHIP_TEAL, 40.0, d=0.13)
    strip_light(PORT, 32.0, 36.0, -1.3, SHIP_TEAL, 55.0, d=0.13)
    strip_light(PORT, 24.0, 27.6, -1.3, SHIP_TEAL, 40.0, d=0.13)
    # warm lamp over the bay log terminal (starboard wall, under the stairs' landing side)
    bracket_lamp(STAR, 22.0, WELL + 2.5, reach=0.55, power=70.0, color=WARM if not ALARM else None)


# ============================================================================ cargo, crane, watch post
GREY, NAVY, OXRED = (0.60, 0.64, 0.68), (0.20, 0.29, 0.52), (0.60, 0.15, 0.11)


def container(c, yaw, length, tint, num=None, doors=1, emblem=False, scorch=False):
    """Cargo container, 2.6 x 2.6 x length, long axis = local z. doors: +1 / -1 = which end opens."""
    c = v3(c)
    Bm = yaw_basis(yaw)
    W = 2.6
    hx, hy, hz = W / 2, W / 2, length / 2
    dark = tuple(t * 0.55 for t in tint)
    T = lambda x, y, z: c + Bm @ v3(x, y, z)
    # corrugated panels, set in from the frame
    ins = 0.06
    for sx in (-1, 1):
        P = [T(sx * (hx - ins), -hy + 0.12, -hz + 0.12), T(sx * (hx - ins), -hy + 0.12, hz - 0.12), T(sx * (hx - ins), hy - 0.12, hz - 0.12), T(sx * (hx - ins), hy - 0.12, -hz + 0.12)]
        k.plane(P, "cargo", 0.5, col=tint, face_to=T(sx * 9, 0, 0), uv_axes=(Bm @ v3(0, 0, 1), v3(0, -1, 0)))
    P = [T(-hx + 0.12, hy - ins, -hz + 0.12), T(hx - 0.12, hy - ins, -hz + 0.12), T(hx - 0.12, hy - ins, hz - 0.12), T(-hx + 0.12, hy - ins, hz - 0.12)]
    k.plane(P, "cargo", 0.5, col=tuple(t * 0.9 for t in tint), face_to=T(0, 9, 0), uv_axes=(Bm @ v3(0, 0, 1), Bm @ v3(1, 0, 0)))
    P = [T(-hx + 0.12, -hy + 0.12, -doors * (hz - ins)), T(hx - 0.12, -hy + 0.12, -doors * (hz - ins)), T(hx - 0.12, hy - 0.12, -doors * (hz - ins)), T(-hx + 0.12, hy - 0.12, -doors * (hz - ins))]
    k.plane(P, "cargo", 0.5, col=tint, face_to=T(0, 0, -doors * 9), uv_axes=(Bm @ v3(1, 0, 0), v3(0, -1, 0)))
    # frame: corner posts and rails
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box(T(sx * (hx - 0.07), 0, sz * (hz - 0.07)), (0.14, W, 0.14), "steel", basis=Bm, col=dark, skip=("+y", "-y"))
        for sy in (-1, 1):
            k.box(T(sx * (hx - 0.07), sy * (hy - 0.07), 0), (0.14, 0.14, length - 0.28), "rivet_strip" if sy < 0 else "steel", basis=Bm, col=dark, skip=("+z", "-z"))
    for sz in (-1, 1):
        for sy in (-1, 1):
            k.box(T(0, sy * (hy - 0.07), sz * (hz - 0.07)), (W - 0.28, 0.14, 0.14), "steel", basis=Bm, col=dark, skip=("+x", "-x"))
    # corner castings
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                k.box(T(sx * (hx - 0.08), sy * (hy - 0.08), sz * (hz - 0.08)), (0.2, 0.2, 0.2), "steel_bare", basis=Bm, col=(0.7, 0.72, 0.75))
    # door end: two leaves, locking rods, handles
    zd = doors * (hz - 0.05)
    for sx in (-1, 1):
        P = [T(sx * 0.02, -hy + 0.14, zd), T(sx * (hx - 0.14), -hy + 0.14, zd), T(sx * (hx - 0.14), hy - 0.14, zd), T(sx * 0.02, hy - 0.14, zd)]
        k.plane(P, "steel", 0.5, col=tuple(min(t * 1.5, 1.0) for t in tint), face_to=T(0, 0, doors * 9), uv_axes=(Bm @ v3(1, 0, 0), v3(0, -1, 0)))
        for rx in (0.32, 0.86):
            k.pipe([T(sx * rx, -hy + 0.12, zd + doors * 0.05), T(sx * rx, hy - 0.12, zd + doors * 0.05)], r=0.025, band="steel_bare", n=5, caps=None)
            k.box(T(sx * rx + 0.07, -0.25, zd + doors * 0.06), (0.2, 0.05, 0.04), "steel_bare", basis=Bm)
            for yy in (-0.95, 0.95):
                k.box(T(sx * rx, yy, zd + doors * 0.045), (0.1, 0.08, 0.05), "steel_dark", basis=Bm, col=dark)
    k.box(T(0, 0, zd + doors * 0.012), (0.04, W - 0.3, 0.02), "rubber", basis=Bm, skip=("+y", "-y"))
    # markings
    side = Bm @ v3(1, 0, 0)
    fwd = Bm @ v3(0, 0, 1)
    if num:
        for sx in (-1, 1):
            k.decal_named("num_%02d_w" % num, T(sx * (hx - ins + 0.03), 0.55, -sx * (hz - 1.0)), side * sx, UP, h=0.5, lift=0.02)
            k.decal_named("stencil_cargo_w", T(sx * (hx - ins + 0.03), -0.55, -sx * (hz - 1.25)), side * sx, UP, h=0.3, lift=0.02, col=(1, 1, 1, 0.8))
    if emblem:
        k.decal_named("emblem_lit_door", T(hx - ins + 0.03, 0.0, hz * 0.3), side, UP, h=1.5, lift=0.02, col=(1, 1, 1, 0.9))
    else:
        k.decal_named("paintout_2", T(hx - ins + 0.03, 0.1, hz * 0.35), side, UP, h=1.2, lift=0.02)
    k.decal_named("rust_%d" % (1 + int(rng.integers(3))), T(-(hx - ins + 0.03), -0.7, hz * 0.2), -side, UP, w=0.8, lift=0.02)
    k.decal_named("leak_%d" % (1 + int(rng.integers(4))), T(hx - ins + 0.03, 0.2, -hz * 0.55), side, UP, h=1.6, lift=0.02, col=(1, 1, 1, 0.8))
    if scorch:
        k.decal_named("scorch_1", T(hx - ins + 0.03, -0.3, 0.2), side, UP, w=1.8, lift=0.02)
        k.decal_named("scorch_3", T(-(hx - ins + 0.03), 0.2, -0.3), -side, UP, w=1.4, lift=0.02)


def build_cargo():
    container((-9.6, 1.3, 5.4), 0.0, 6.0, GREY, num=4)
    container((-9.6, 3.9, 5.4), 0.0, 6.0, GREY, num=7)
    container((-6.9, 1.3, 4.4), 0.0, 4.0, NAVY, num=11, emblem=True)
    container((-9.6, 1.3, 11.3), math.pi / 2, 4.4, GREY, num=2)
    # lashing rails on the deck under the stacks
    for x, z0, z1 in ((-10.6, 2.6, 8.2), (-8.6, 2.6, 8.2)):
        box((x, 0.03, (z0 + z1) / 2), (0.12, 0.06, z1 - z0), "steel_bare", skip=("-y",))


def build_crane():
    yb = 9.6
    zc = 9.0
    xl = 7.45
    # box girder across the hall, hung from the vault at both ends
    box((0, yb, zc), (2 * xl, 0.6, 0.5), {"+z": "girder", "-z": "girder", "-y": "rivet_strip", "+y": "steel_dark"}, skip=("+x", "-x"))
    box((0, yb - 0.34, zc), (2 * xl, 0.08, 0.8), {"+z": "steel_bare", "-z": "steel_bare", "-y": "steel_dark", "+y": "steel_dark"}, skip=("+x", "-x"))
    for sx in (-1, 1):
        for dz in (-0.5, 0.5):
            x = sx * (xl - 0.6)
            k.pipe([(x, yb + 0.3, zc + dz), (x, vault_y(x) - 0.05, zc + dz)], r=0.05, band="pipe_iron", n=6, caps=None)
        box((sx * (xl - 0.1), yb + 0.05, zc), (0.3, 0.9, 0.9), "steel_dark", bevel=0.03)
    for x in (-3.6, 0.0, 3.6):
        for dz in (-0.3, 0.3):
            k.pipe([(x, yb + 0.3, zc + dz), (x, vault_y(x) - 0.05, zc + dz * 3)], r=0.035, band="pipe_iron", n=5, caps=None)
    # trolley under the girder
    tx = 5.5
    ty = yb - 0.8
    box((tx, ty, zc), (1.8, 0.7, 1.5), {"+z": "vent", "-z": "vent", "+x": "steel", "-x": "steel", "-y": "steel_dark", "+y": "steel_dark"}, bevel=0.04)
    for sx in (-1, 1):
        for dz in (-1, 1):
            lathe((tx + sx * 0.6, ty + 0.4, zc + dz * 0.33), [(0.13, -0.04), (0.13, 0.04)], [{"band": "steel_bare"}], n=8, axis=(0, 0, 1))
    box((tx, ty - 0.1, zc + 0.78), (1.4, 0.25, 0.06), "hazard", skip=("-z",))
    lathe((tx - 0.6, ty - 0.52, zc), [(0.2, 0.0), (0.24, 0.02), (0.24, 0.1), (0.2, 0.12), (0.2, 1.08), (0.24, 1.1), (0.24, 1.18), (0.2, 1.2)],
          [{"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "steel_bare"}, {"band": "chain"}, {"band": "steel_bare"}, {"band": "steel_dark"}, {"band": "steel_bare"}],
          n=10, axis=(1, 0, 0))
    glow_box((tx + 0.92, ty + 0.1, zc + 0.5), (0.05, 0.12, 0.12), RED if ALARM else AMBER, 0.8, skip=("-x",))
    k.anchor("beacon", (tx + 0.95, ty + 0.1, zc + 0.5), (1, 0, 0), color=list(RED if ALARM else AMBER), period=1.4 if not ALARM else 0.7)
    if not ALARM:
        # the slung container, on a spreader beam
        cc = v3(5.5, 6.6, 9.0)
        yaw = 0.25
        Bm = yaw_basis(yaw)
        container(cc, yaw, 4.0, GREY, num=9)
        top = cc[1] + 1.3
        k.box((cc[0], top + 0.45, cc[2]), (0.16, 0.16, 3.4), "steel_bare", basis=Bm)
        for sz in (-1, 1):
            e = cc + Bm @ v3(0, 0, sz * 1.7) + UP * (1.3 + 0.45)
            for sx in (-1, 1):
                k.pipe([e, cc + Bm @ v3(sx * 1.2, 1.3, sz * 1.9)], r=0.018, band="chain", n=4, caps=None)
            k.pipe([e, (tx + sz * 0.5, ty - 0.35, zc)], r=0.02, band="chain", n=4, caps=None)
        k.decal_named("stencil_no_step_y", cc + Bm @ v3(-1.27, -0.9, 0.0), Bm @ v3(-1, 0, 0), UP, h=0.22, lift=0.02)
    else:
        # the load has come down across the approach; snapped falls dangle from the trolley
        container((1.5, 1.3, 8.6), 1.1, 4.0, GREY, num=9, scorch=True)
        k.pipe([(tx + 0.5, ty - 0.35, zc), (tx + 0.55, ty - 1.6, zc + 0.1), (tx + 0.9, ty - 2.3, zc + 0.3)], r=0.02, band="chain", n=4, bend=0.3, caps=None)
        k.pipe([(tx - 0.5, ty - 0.35, zc), (tx - 0.6, ty - 1.1, zc - 0.1)], r=0.02, band="chain", n=4, caps=None)
        k.anchor("sparks", (tx, ty - 0.4, zc), (0, -1, 0), period=2.3)
        Bm = yaw_basis(1.1 + 0.6)
        k.box((3.3, 0.1, 10.4), (0.16, 0.16, 3.4), "steel_bare", basis=Bm)
        k.pipe([(2.4, 2.62, 7.6), (3.0, 2.7, 9.0), (3.6, 0.3, 10.0)], r=0.018, band="chain", n=4, bend=0.3, caps=None)
        k.decal_named("scorch_2", (2.9, 0.0, 10.6), UP, (0, 0, 1), w=1.6)
        k.decal_named("scuff_2", (0.2, 0.0, 10.2), UP, (0, 0, 1), w=1.8)


def build_watch_post():
    # the dais
    x0, x1, z0, z1, yt = 6.8, 11.8, 1.4, 7.0, 0.3
    up = v3(9.3, 9, 4.2)
    k.plane([(x0 + 0.25, yt, z0), (x1, yt, z0), (x1, yt, z1 - 0.25), (x0 + 0.25, yt, z1 - 0.25)], "deck", face_to=up, col=(1.0, 0.97, 0.92))
    k.quad((x0, yt, z0), (x0, yt, z1), (x0 + 0.25, yt, z1), (x0 + 0.25, yt, z0), "tread", face_to=up)
    k.quad((x0 + 0.25, yt, z1), (x1, yt, z1), (x1, yt, z1 - 0.25), (x0 + 0.25, yt, z1 - 0.25), "tread", face_to=up)
    k.quad((x0, 0.0, z0), (x0, 0.0, z1), (x0, yt, z1), (x0, yt, z0), "rivet_strip", face_to=(0, 0.1, 4))
    k.quad((x0, 0.0, z1), (x1, 0.0, z1), (x1, yt, z1), (x0, yt, z1), "rivet_strip", face_to=(9, 0.1, 20))
    k.quad((x0, 0.0, z0), (x1, 0.0, z0), (x1, yt, z0), (x0, yt, z0), "rivet_strip", face_to=(9, 0.1, 0))
    # locker bank against the starboard wall
    fr = Fr((11.0, 0, 0), (0, 0, 1), (-1, 0, 0))
    la, lb = 1.7, 6.7
    open_a = la + 3.0
    band_rect(fr, la, open_a, yt, yt + 2.0, "locker", u0=0.0)
    band_rect(fr, open_a + 0.5, lb, yt, yt + 2.0, "locker", u0=0.875)
    band_rect(fr, la, lb, yt + 2.0, yt + 2.5, "vent", u0=0.1)
    k.quad(fr.P(la, yt + 2.5, 0), fr.P(lb, yt + 2.5, 0), fr.P(lb, yt + 2.5, -0.8), fr.P(la, yt + 2.5, -0.8), "steel_dark", face_to=fr.P(4, 9, -0.4))
    for a, sd in ((la, -1), (lb, 1)):
        P = [fr.P(a, yt, 0), fr.P(a, yt, -0.8), fr.P(a, yt + 2.5, -0.8), fr.P(a, yt + 2.5, 0)]
        k.plane(P, "steel", face_to=fr.P(a + sd * 5, 1.5, -0.4))
    # the open locker: dark inside, two shelves, an oxblood surcoat folded on one; the door hangs ajar
    ia, ib = open_a + 0.02, open_a + 0.48
    for (q, ft) in (([fr.P(ia, yt + 0.04, 0), fr.P(ia, yt + 0.04, -0.6), fr.P(ia, yt + 1.98, -0.6), fr.P(ia, yt + 1.98, 0)], fr.P(ia + 1, 1.3, -0.3)),
                    ([fr.P(ib, yt + 0.04, 0), fr.P(ib, yt + 0.04, -0.6), fr.P(ib, yt + 1.98, -0.6), fr.P(ib, yt + 1.98, 0)], fr.P(ib - 1, 1.3, -0.3)),
                    ([fr.P(ia, yt + 0.04, -0.6), fr.P(ib, yt + 0.04, -0.6), fr.P(ib, yt + 1.98, -0.6), fr.P(ia, yt + 1.98, -0.6)], fr.P(open_a + 0.25, 1.3, 1)),
                    ([fr.P(ia, yt + 0.04, 0), fr.P(ib, yt + 0.04, 0), fr.P(ib, yt + 0.04, -0.6), fr.P(ia, yt + 0.04, -0.6)], fr.P(open_a + 0.25, 3, -0.3)),
                    ([fr.P(ia, yt + 1.98, 0), fr.P(ib, yt + 1.98, 0), fr.P(ib, yt + 1.98, -0.6), fr.P(ia, yt + 1.98, -0.6)], fr.P(open_a + 0.25, 0, -0.3))):
        k.quad(q[0], q[1], q[2], q[3], "steel_dark", face_to=ft, col=(0.5, 0.5, 0.55))
    for a0, a1, y0, y1 in ((open_a, ia, yt, yt + 2.0), (ib, open_a + 0.5, yt, yt + 2.0)):
        band_rect(fr, a0, a1, y0, y1, "steel_bare", vertical=True)
    for yy in (yt + 0.75, yt + 1.45):
        box(fr.P(open_a + 0.25, yy, -0.3), (0.56, 0.025, 0.44), "steel_bare")
    box(fr.P(open_a + 0.25, yt + 0.82, -0.26), (0.4, 0.1, 0.3), "oxblood", bevel=0.02, skip=("-y",))
    box(fr.P(open_a + 0.2, yt + 1.52, -0.3), (0.2, 0.1, 0.24), "brass", bevel=0.02, skip=("-y",))
    ang = math.radians(40)
    hinge = fr.P(open_a, yt + 0.02, 0.0)
    dirv = v3(-math.sin(ang), 0, math.cos(ang))
    lv0, lv1 = k.band_v("locker")
    u_a, u_b = 6 / 8.0, 7 / 8.0
    q = [hinge, hinge + dirv * 0.5, hinge + dirv * 0.5 + UP * 1.96, hinge + UP * 1.96]
    outn = v3(-math.cos(ang), 0, -math.sin(ang))
    k.emit(q, [(u_a, lv1), (u_b, lv1), (u_b, lv0), (u_a, lv0)], [(0, 1, 2, 3)], "trim", face_to=np.mean(q, 0) + outn)
    q2 = [p - outn * 0.03 for p in q]
    k.quad(q2[0], q2[1], q2[2], q2[3], "steel_dark", face_to=np.mean(q2, 0) - outn)
    for (pa, pb) in ((1, 2), (2, 3), (0, 1)):
        k.quad(q[pa], q[pb], q2[pb], q2[pa], "steel_bare", face_to=(np.asarray(q[pa]) + q[pb]) / 2 + (np.asarray(q[pa]) + q[pb]) / 2 - np.mean(q, 0))
    # fascia with a strip light over the lockers
    box((11.42, yt + 2.72, (la + lb) / 2), (0.86, 0.44, lb - la + 0.2), {"-x": "rivet_strip", "*": "steel_dark"}, skip=("+x",))
    strip_light(Fr((10.99, 0, 0), (0, 0, 1), (-1, 0, 0)), la + 0.4, lb - 0.4, yt + 2.62, SHIP_LAMP, power=120.0, d=0.05)
    k.decal_named("stencil_watch_w", fr.P((la + lb) / 2, yt + 2.82, 0.012) + v3(-0.0, 0, 0), fr.n, UP, h=0.2, lift=0.006)
    k.decal_named("tally_marks", fr.P(la - 0.0, 1.6, -0.4) + v3(0, 0, -0.01), (0, 0, -1), UP, w=0.3, lift=0.006)
    # the watch desk on the hatch wall, a console face under it
    box((8.9, yt + 1.1, Z0 + 0.19), (1.9, 0.06, 0.38), "steel_bare", bevel=0.012)
    box((8.9, yt + 0.82, Z0 + 0.13), (1.8, 0.5, 0.26), {"+z": "console", "*": "steel_dark"}, skip=("-z", "+y"))
    k.anchor("screen", (8.9, yt + 1.5, Z0 + 0.1), (0, 0, 1), w=0.7, h=0.4, mode="text")
    # the watch officer's helm, left on the dais (scan point above it)
    helm(v3(8.6, yt, 5.6), math.radians(200))


def helm(c, yaw):
    Bm = yaw_basis(yaw)
    lathe(c, [(0.165, 0.0), (0.19, 0.02), (0.2, 0.12), (0.2, 0.24), (0.175, 0.31), (0.11, 0.365), (0.0, 0.385)],
          [{"band": "brass"}, {"band": "steel_bare"}, {"band": "rib_brass"}, {"band": "steel_bare"}, {"band": "steel_bare"}, {"band": "steel_bare"}], n=12, smooth=[False, False, False, True, True])
    f = Bm @ v3(0, 0, 1)
    s = Bm @ v3(1, 0, 0)
    k.box(c + f * 0.2 + UP * 0.19, (0.2, 0.03, 0.012), "recess", basis=Bm)                 # eye slit
    k.box(c + f * 0.205 + UP * 0.14, (0.03, 0.2, 0.014), "brass", basis=Bm)                # nasal bar
    for i in range(3):                                                                    # breaths
        k.box(c + f * 0.2 + s * 0.07 + UP * (0.06 + i * 0.03), (0.05, 0.012, 0.012), "recess", basis=Bm)
    k.box(c + UP * 0.39 - f * 0.02, (0.02, 0.08, 0.3), "oxblood", basis=Bm, bevel=0.006)   # officer's crest


# ============================================================================ the west front's ornaments, cradle rails, decals
def build_ornaments():
    fr = HATCH
    # the Crusader emblem over the hatch, painted out white by the Order, in its brass frame
    ec = fr.P(0.0, 9.62, 0.0)
    ew, eh = 1.22, 1.96
    if not k.decal_named("paintout_emblem", ec + fr.n * 0.03, fr.n, UP, h=eh, lift=0.004):
        rect(fr, -ew / 2, ew / 2, 9.62 - eh / 2, 9.62 + eh / 2, "enamel", d=0.03)
    path = [fr.P(-ew / 2 - 0.06, 9.62 - eh / 2 - 0.06, 0), fr.P(-ew / 2 - 0.06, 9.62 + eh / 2 + 0.06, 0), fr.P(ew / 2 + 0.06, 9.62 + eh / 2 + 0.06, 0), fr.P(ew / 2 + 0.06, 9.62 - eh / 2 - 0.06, 0)]
    k.sweep(np.array(path), Profile([(0.0, -0.05), (0.07, -0.03), (0.07, 0.03), (0.0, 0.05)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], smooth=False),
            B=fr.n, closed=True, flip=True)
    rect(fr, -ew / 2 - 0.06, ew / 2 + 0.06, 9.62 - eh / 2 - 0.06, 9.62 + eh / 2 + 0.06, "steel", d=0.02, col=(0.7, 0.72, 0.78))
    # the Order's lettering on the tympanum, either side of the top seal
    k.decal_named("order_text_1", fr.P(-1.75, 7.0, 0.0), fr.n, UP, h=0.85, lift=0.006)
    k.decal_named("order_text_2", fr.P(1.75, 6.95, 0.0), fr.n, UP, h=0.6, lift=0.006)
    # ship's name and bay number on the gable
    k.decal_named("stencil_palmer_w", fr.P(-7.0, 8.05, 0.0), fr.n, UP, w=3.6, lift=0.006, col=(1, 1, 1, 0.85))
    k.decal_named("stencil_bay_01_w", fr.P(6.9, 8.05, 0.0), fr.n, UP, w=2.7, lift=0.006, col=(1, 1, 1, 0.85))
    # rose window: brass tracery over glowing glass
    rc = fr.P(0.0, 11.72, 0.0)
    R = 0.92
    n = 24
    P = [rc + fr.n * 0.03]
    C = [(1.0, 0.8, 0.5, 1.0) if not ALARM else (1.0, 0.45, 0.2, 1.0)]
    for i in range(n):
        a = 2 * math.pi * i / n
        P.append(rc + fr.n * 0.03 + v3(math.cos(a) * R * 0.9, math.sin(a) * R * 0.9, 0))
        C.append((0.95, 0.36, 0.12, 1.0) if not ALARM else (0.8, 0.1, 0.04, 1.0))
    k.emit(P, np.zeros((n + 1, 2)), [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], GLOW, face_to=rc + fr.n * 5, col=np.array(C) * np.array([ROSE[0], ROSE[1] / 0.66 * 0.66, ROSE[2] / 0.3 * 0.3, 1.0]))
    ring = lambda c, r0, r1, h, nseg: lathe(c, [(r1, 0.0), (r1, h * 0.7), ((r0 + r1) / 2, h), (r0, h * 0.7), (r0, 0.0)],
                                           [{"band": "brass"}, {"band": "rib_brass"}, {"band": "rib_brass"}, {"band": "brass"}], n=nseg, axis=fr.n, ref=(1, 0, 0))
    ring(rc + fr.n * 0.02, R - 0.14, R + 0.04, 0.13, 24)
    ring(rc + fr.n * 0.03, 0.16, 0.25, 0.09, 12)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        pc = rc + fr.n * 0.03 + v3(math.cos(a) * 0.52, math.sin(a) * 0.52, 0)
        ring(pc, 0.185, 0.25, 0.08, 10)
        a2 = 2 * math.pi * i / 8
        d2 = v3(math.cos(a2), math.sin(a2), 0)
        Bm = np.stack([d2, np.cross(fr.n, d2), fr.n], 1)
        k.box(rc + fr.n * 0.06 + d2 * 0.52, (0.56, 0.035, 0.05), "brass", basis=Bm, skip=("-z",))
    k.light(rc + fr.n * 0.6, color=(1.0, 0.6, 0.3) if not ALARM else (1.0, 0.25, 0.1), energy=95.0, kind="area", size=1.6, direction=(0, -0.35, 1), spot=150.0)
    k.anchor("halo", rc + fr.n * 0.12, fr.n, color=list(ROSE), size=3.2)
    # cradle rails in the roof for the Order's courier (port side, over the well)
    yr = 9.35
    for x in (-8.25, -6.15):
        box((x, yr, 28.5), (0.2, 0.32, 8.0), {"+x": "girder", "-x": "girder", "*": "steel_dark"})
        for z in (24.9, 28.5, 32.1):
            k.pipe([(x, yr + 0.16, z), (x, vault_y(x) - 0.03, z)], r=0.045, band="pipe_iron", n=6, caps=None)
    for z in (25.3, 31.7):
        box((-7.2, yr, z), (2.1, 0.14, 0.14), "steel_bare", skip=("+x", "-x"))


def build_decals():
    D = k.decal_named
    # deck: walk-line wear, warnings at the drop, arrows to the hatch
    D("stencil_keep_clear_y", (-5.5, 0, EDGE - 0.75), UP, (0, 0, 1), w=2.6)
    D("stencil_keep_clear_y", (5.2, 0, EDGE - 0.75), UP, (0, 0, 1), w=2.6)
    D("stencil_deck_1_w", (-3.4, 0, 12.2), UP, (0, 0, -1), w=1.9, col=(1, 1, 1, 0.7))
    D("arrow_y", (0.0, 0, 11.0), UP, (-1, 0, 0), w=1.3, col=(1, 1, 1, 0.8))
    D("arrow_y", (0.0, 0, 5.0), UP, (-1, 0, 0), w=1.3, col=(1, 1, 1, 0.8))
    D("scuff_1", (0.2, 0, 13.6), UP, (1, 0, 0), w=2.4)
    D("scuff_2", (-0.3, 0, 2.4), UP, (0, 0, 1), w=2.2)
    D("scuff_1", (0.1, 0, 7.8), UP, (1, 0, 0.1), w=2.6, col=(1, 1, 1, 0.7))
    D("oil_3", (-6.2, 0, 9.4), UP, (0, 0, 1), w=1.8)
    D("oil_2", (4.2, 0, 6.3), UP, (0.4, 0, 1), w=1.1)
    D("scuff_2", (10.3, 0, 16.2), UP, (0, 0, 1), w=1.6)
    D("caution_corner", (-1.9, 0, EDGE - 0.6), UP, (0, 0, 1), w=0.6)
    D("caution_corner", (1.9, 0, EDGE - 0.6), UP, (1, 0, 0), w=0.6)
    # pad: engine scorch, oil, tie-down warnings
    D("scorch_1", PAD + v3(1.5, 0, 4.6), UP, (0, 0, 1), w=3.0)
    D("scorch_1", PAD + v3(-1.6, 0, 4.4), UP, (1, 0, 0), w=2.8)
    D("scorch_3", PAD + v3(0.2, 0, -4.2), UP, (0, 0, 1), w=2.0, col=(1, 1, 1, 0.8))
    D("oil_1", PAD + v3(2.4, 0, -1.0), UP, (0, 0, 1), w=1.6)
    D("oil_3", PAD + v3(-2.9, 0, 1.6), UP, (1, 0, 0.3), w=2.0)
    D("stencil_no_step_y", PAD + v3(0, 0, -5.2), UP, (0, 0, -1), w=1.5)
    D("num_01_w", PAD + v3(-4.6, 0, 0), UP, (1, 0, 0), h=0.9, col=(1, 1, 1, 0.7))
    D("chevrons", PAD + v3(0, 0, 4.9), UP, (0, 0, 1), w=3.0)
    D("scuff_1", PAD + v3(0.3, 0, -6.0), UP, (1, 0, 0), w=2.4)
    # the well: stencils on the hull lining, leaks under the mains, oil on the floor
    wf = Fr((0, 0, EDGE), (1, 0, 0), (0, 0, 1))
    D("stencil_hangar_w", wf.P(4.6, -2.6, 0.0), wf.n, UP, w=3.0, col=(1, 1, 1, 0.75))
    D("stencil_bay_01_y", wf.P(-9.6, -2.3, 0.0), wf.n, UP, w=2.2)
    for z, nm in ((17.0, "leak_2"), (23.6, "leak_3"), (28.2, "leak_1"), (35.4, "leak_4")):
        D(nm, PORT.P(z, -2.4, 0.055), PORT.n, UP, h=2.0)
    D("stencil_fuel_y", PORT.P(22.6, -2.0, 0.055), PORT.n, UP, w=1.5)
    D("stencil_fuel_y", PORT.P(34.4, -2.0, 0.055), PORT.n, UP, w=1.5)
    for z, nm in ((18.4, "leak_4"), (25.0, "leak_2"), (31.0, "leak_3"), (36.8, "leak_1")):
        D(nm, STAR.P(z, -2.2, 0.055), STAR.n, UP, h=2.2, col=(1, 1, 1, 0.8))
    D("rust_2", STAR.P(29.5, -3.6, 0.055), STAR.n, UP, w=1.3)
    D("oil_1", (-6.0, WELL, 22.4), UP, (0, 0, 1), w=2.0)
    D("oil_3", (-6.2, WELL, 30.2), UP, (1, 0, 0), w=2.4)
    D("oil_2", (3.0, WELL, 31.0), UP, (0, 0, 1), w=1.4)
    D("scuff_2", (10.4, WELL, 28.6), UP, (0, 0, 1), w=1.8)
    D("stencil_keep_clear_y", (0.0, WELL, 30.6), UP, (0, 0, -1), w=2.4, col=(1, 1, 1, 0.8))
    fs = Fr((0, 0, Z1), (1, 0, 0), (0, 0, -1))
    D("chevrons_r", fs.P(0.0, SILL - 0.25, 0.105), fs.n, UP, w=4.0)
    D("leak_3", fs.P(-10.2, SILL - 0.75, 0.0), fs.n, UP, h=0.9)
    D("leak_2", fs.P(9.4, SILL - 0.75, 0.0), fs.n, UP, h=0.9)
    # walls of the deck: dust at the plinths, leaks from the cornice, the Order's paint
    for fr, zs in ((STAR, (4.2, 10.6, 17.0, 29.6)), (PORT, (10.4, 16.9, 23.3, 36.0))):
        for z in zs:
            D("leak_%d" % (1 + int(rng.integers(4))), fr.P(z, 4.5, 0.0), fr.n, UP, h=1.9, col=(1, 1, 1, 0.7))
    D("paintout_1", STAR.P(10.5, 2.2, 0.0), STAR.n, UP, w=1.5)
    D("paintout_1", PORT.P(16.84, 2.4, 0.0), PORT.n, UP, w=1.5)
    D("order_text_3", PORT.P(10.5, 2.3, 0.0), PORT.n, UP, h=1.3)
    D("handprint_soot", STAR.P(13.2, 1.45, 0.1), STAR.n, UP, w=0.2)
    for j in (1, 3):
        D("paintout_2", HATCH.P(5.2 + 1.3 * j, 4.45, -0.235), HATCH.n, UP, w=0.8)
        D("paintout_2", HATCH.P(-(5.2 + 1.3 * j), 4.45, -0.235), HATCH.n, UP, w=0.8)
    D("dust_edge", HATCH.P(-6.5, 0.75, 0.125), HATCH.n, UP, w=2.0, col=(1, 1, 1, 0.6))
    if ALARM:
        D("scorch_1", (-4.0, 0, 7.0), UP, (0, 0, 1), w=3.2)
        D("scorch_1", (7.5, 0, 10.5), UP, (1, 0, 0), w=3.0)
        D("scorch_1", (-9.0, WELL, 24.0), UP, (0, 0, 1), w=3.4)
        D("scorch_3", PORT.P(24.0, -3.4, 0.055), PORT.n, UP, w=1.8)
        D("bullet_pits", STAR.P(11.6, 1.8, 0.0), STAR.n, UP, w=0.7)


# ============================================================================ effects (anchors only; scripts/art/fx2.gd draws them)
def build_fx():
    A = k.anchor
    cold = [0.62, 0.78, 1.0] if not ALARM else [1.0, 0.5, 0.2]
    inner = [(x * (HW - 0.9) / HW, SPRING + y * (RISE - 0.9) / RISE) for x, y in VA]
    A("airfield", (0, (SILL + 13.0) / 2.0, 39.3), (0, 0, -1), w=24.0, h=13.0 - SILL, arch_span=24.0, arch_spring=6.0 - SILL, arch_rise=7.0,
      color=list(FIELD if not ALARM else (1.0, 0.5, 0.2)), strength=0.6)
    for x, y in ((-5.5, 10.4), (0.0, 11.6), (5.5, 10.4)):
        A("shaft", (x, y, 38.6), (0.0, -0.42, -1.0), length=24.0, w0=3.2, w1=7.0, color=cold, strength=0.10 if not ALARM else 0.16)
    A("dust", (0, 3.2, 27.0), (0, 1, 0), size=[14.0, 6.0, 14.0], color=cold, count=70)
    A("dust", (0, 3.0, 8.0), (0, 1, 0), size=[9.0, 4.5, 9.0], color=[1.0, 0.75, 0.5] if not ALARM else [1.0, 0.3, 0.2], count=36)
    A("dust", (0, -2.6, 26.0), (0, 1, 0), size=[20.0, 3.6, 20.0], color=[0.4, 0.9, 0.8] if not ALARM else [1.0, 0.3, 0.2], count=30)
    # real-time lamps for moving things (ship, arm cannon, enemies): at most four
    if not ALARM:
        A("lamp", (0, 6.5, 35.0), color=[0.62, 0.76, 1.0], energy=1.7, range=28.0)
        A("lamp", (0, 4.5, 23.0), color=[1.0, 0.62, 0.3], energy=1.0, range=13.0)
        A("lamp", (0, 4.6, 6.5), color=[1.0, 0.7, 0.42], energy=1.1, range=13.0)
        A("lamp", (0, -3.0, 21.0), color=[0.3, 0.9, 0.82], energy=0.9, range=12.0)
    else:
        A("lamp", (0, 6.5, 35.0), color=[1.0, 0.5, 0.18], energy=2.2, range=28.0)
        A("lamp", (0, 4.5, 23.0), color=[1.0, 0.2, 0.1], energy=1.0, range=13.0)
        A("lamp", (0, 4.6, 6.5), color=[1.0, 0.24, 0.14], energy=1.1, range=13.0)
        A("lamp", (-6.0, -2.6, 23.0), color=[1.0, 0.42, 0.14], energy=1.1, range=12.0)
    # small lives: status lamps on the stores, a screen by the fuel mains, steam at a cornice pipe
    A("blink", (-8.2, 1.9, 8.46), (0, 0, 1), color=[0.3, 1.0, 0.6], size=0.12, period=3.1, duty=0.5)
    A("blink", (-5.55, 1.9, 6.46), (0, 0, 1), color=[1.0, 0.6, 0.2], size=0.12, period=1.7, duty=0.3)
    A("screen", (-11.9, -2.9, 26.0), (1, 0, 0), w=0.6, h=0.4, mode="bars")
    A("steam", (11.7, 6.2, 16.5), (-0.3, -1, 0), length=1.2, period=7.0, color=[0.8, 0.85, 0.95])
    A("drip", (-11.6, WELL + 0.5, 33.6), (0, -1, 0), fall=0.5)
    if ALARM:
        for p in ((-4.0, 0.0, 7.0), (7.5, 0.0, 10.5), (-9.0, WELL, 24.0)):
            A("fire", (p[0], p[1] + 0.1, p[2]), (0, 1, 0), size=1.3)
            A("smoke", (p[0], p[1] + 1.4, p[2]), (0, 1, 0), size=2.2)
            A("sparks", (p[0] + 0.4, p[1] + 0.6, p[2] - 0.3), (0, 1, 0), period=1.3)
            k.light((p[0], p[1] + 0.9, p[2]), color=(1.0, 0.42, 0.12), energy=230.0, size=0.5)
            # what is burning: torn plating and a split conduit drum
            Bm = yaw_basis(float(rng.uniform(0, 3)))
            k.box((p[0] + 0.5, p[1] + 0.18, p[2] + 0.3), (1.2, 0.05, 0.8), "steel_dark", basis=Bm @ np.array([[1, 0, 0], [0, 0.94, -0.34], [0, 0.34, 0.94]]), col=(0.5, 0.45, 0.42))
            k.box((p[0] - 0.4, p[1] + 0.25, p[2] - 0.2), (0.5, 0.5, 0.7), "steel", basis=Bm, bevel=0.04, col=(0.45, 0.4, 0.38), skip=("-y",))
            lathe((p[0] - 0.1, p[1], p[2] + 0.5), [(0.3, 0.0), (0.32, 0.06), (0.32, 0.5), (0.3, 0.56), (0.0, 0.56)],
                  [{"band": "steel_bare"}, {"band": "hose"}, {"band": "steel_bare"}, {"band": "steel_dark"}], n=10, col=(0.6, 0.5, 0.45, 1.0))
        for fr, i in ((STAR, 1), (PORT, 2), (STAR, 4), (PORT, 4)):
            A("beacon", fr.P(rib_z(i), 4.6, 0.45), fr.n, color=list(RED), period=1.1)
        A("steam", (-6.8, WELL + 3.6, 28.05), (0.2, -1, 0.3), length=2.4, period=1.6, color=[0.9, 0.8, 0.8])
        A("steam", (-11.6, WELL + 1.2, 19.0), (1, 0.3, 0), length=2.0, period=2.2, color=[0.9, 0.8, 0.8])

# ============================================================================ lights
def lights():
    L = k.light
    if not ALARM:
        # key: planet-shine through the bay mouth: a broad soft fill plus a harder pool raked down onto the pad
        for x in (-6.0, 6.0):
            L((x, 6.0, 43.5), color=(0.84, 0.90, 0.98), energy=1150.0, kind="area", size=12.0, direction=(0, -0.05, -1), spot=140.0)
        L((0.0, 9.5, 42.5), color=(0.88, 0.92, 0.97), energy=2300.0, kind="area", size=9.0, direction=(0, -0.42, -1), spot=75.0)
        # the well is dim, never black: cold spill under the pad and along the lining
        for x in (-10.2, 10.2):
            for z in (18.5, 26.0, 33.5):
                L((x, -1.5, z), color=(0.50, 0.82, 0.88), energy=480.0, size=0.6)
    else:
        for x in (-6.0, 6.0):
            L((x, 6.0, 43.5), color=(1.0, 0.64, 0.38), energy=1500.0, kind="area", size=12.0, direction=(0, -0.05, -1), spot=140.0)
        L((0.0, 9.5, 42.5), color=(1.0, 0.68, 0.42), energy=2700.0, kind="area", size=9.0, direction=(0, -0.42, -1), spot=75.0)
        # battery lights in the well stay cold: the one colour the fire does not own
        for x in (-10.2, 10.2):
            for z in (18.5, 33.5):
                L((x, -1.5, z), color=(0.62, 0.84, 1.0), energy=260.0, size=0.6)
    # warm lanterns over the inner deck (hung from the second rib) and bracket lamps on the piers
    for sx in (-1, 1):
        lantern(sx * 3.4, rib_z(1), vault_y(3.4) - 0.5, 4.6, power=700.0, scale=1.25)
    for fr in (STAR, PORT):
        for i, pw in ((1, 120.0), (2, 120.0), (3, 95.0), (4, 80.0), (5, 80.0)):
            bracket_lamp(fr, rib_z(i), 3.3, power=pw)
    for sx in (-1, 1):                                   # either side of the portal, over the seals
        bracket_lamp(HATCH, sx * 4.5, 3.9, reach=0.5, power=80.0)


def casters():
    """Stand-ins for scripted props, so they shadow the bake: gunship, courier, the door."""
    out = []

    def blob(c, r, n=12, m=8):
        c = v3(c)
        P, F = [], []
        for i in range(m + 1):
            ph = math.pi * i / m
            for j in range(n):
                th = 2 * math.pi * j / n
                P.append(c + v3(r[0] * math.sin(ph) * math.cos(th), r[1] * math.cos(ph), r[2] * math.sin(ph) * math.sin(th)))
        for i in range(m):
            for j in range(n):
                a, b = i * n + j, i * n + (j + 1) % n
                F.append((a, b, b + n))
                F.append((a, b + n, a + n))
        return np.array(P), np.array(F)

    out.append(blob(PAD + v3(0, 2.0, -0.3), (1.6, 1.15, 4.2)))          # gunship hull
    out.append(blob(PAD + v3(0, 1.55, 1.2), (3.7, 0.22, 1.5)))          # its wings
    if not ALARM:
        out.append(blob((-7.2, 7.3, 28.5), (1.6, 1.6, 4.6)))            # the Order's courier in the roof cradle
    P = np.array([(-3.0, 0.0, 0.5), (3.0, 0.0, 0.5), (3.0, 6.0, 0.5), (-3.0, 6.0, 0.5)], np.float64)
    out.append((P, np.array([(0, 1, 2), (0, 2, 3)])))                  # the hatch
    return [(P + ORIGIN, F) for P, F in out]


ENV = {
    "bg_color": [0.004, 0.006, 0.012], "ambient_color": [0.32, 0.44, 0.62], "ambient_energy": 0.22,
    "fog_color": [0.035, 0.07, 0.12], "fog_density": 0.011, "glow_intensity": 0.95, "glow_bloom": 0.12,
    "glow_threshold": 1.0, "exposure": 1.0,
}
ENV_ALARM = dict(ENV, ambient_color=[0.7, 0.3, 0.2], ambient_energy=0.25, fog_color=[0.16, 0.06, 0.03], fog_density=0.016)


def build_all():
    build_vault()
    build_side_walls()
    build_floors()
    build_well_walls()
    build_mouth()
    build_hatch_wall()
    build_pad()
    build_gantry()
    build_stairs()
    build_well()
    build_cargo()
    build_crane()
    build_watch_post()
    build_ornaments()
    build_decals()
    build_fx()
    lights()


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
    print(NAME, k.stats()["main_tris"], "tris,", k.stats()["decal_tris"], "decal tris,", len(k.lights), "lights,", len(k.fx), "anchors")
    if "--nobake" not in args:
        from bake import build
        build(k, NAME, size=SIZE, samples=SAMPLES, world=(0.003, 0.005, 0.011) if not ALARM else (0.012, 0.004, 0.002),
              extra={"env": ENV_ALARM if ALARM else ENV}, casters=casters())
