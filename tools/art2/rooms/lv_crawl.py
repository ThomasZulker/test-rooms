"""UNDERCROFT (lv_crawl), v2 art. CLAUDE PROPOSAL: the belly of the troopship Palmer.

    python3 tools/art2/rooms/lv_crawl.py [--alarm] [--samples 96] [--size 2048] [--nobake]

Layout truth: scripts/prologue/rooms/lv_crawl.gd (+ lv_crawl_bombs.gd); collision is the
greybox's. Everything is built in the ship's LOCAL frame and shifted to the world
(SHIP = -400, 0, 0) just before the bake.

CLAUDE PROPOSAL (the idea): the one place aboard that is all machinery and no ceremony.
  PUMP ROOM   Ballast pump 2 stands in its sump under a pointed steel bay, between two lit
              louvred lancets, like an altar nobody meant to build: a bolted bone-enamel
              barrel, a discharge head with a flanged main out of either side, an oxblood
              finned motor on a lantern stool, a gauge board at eye height. Low pipe aisles
              either side. Key = cold light from the lancets and the teal sump lamps;
              accent = one warm work light and the warm lamp inside the conduit mouth.
  CONDUIT 3   A 1.2 x 1.1 m crawlway: a rib every metre, panels set back between the ribs so
              cables and pipes run outside the clear section, a drain down the middle, frame
              numbers painted on the floor counting along the route, small warm lamps with
              dark between. West leg = cables, north leg = pipes round the pipe chase, east
              leg = the lining is off and the ship's frames show. The step is a ship's frame
              the conduit climbs over.
  CABLE LOCKER  Swept empty; one painted board on a nail, a candle stub, a place to kneel.
  STAIR HALL  A tall narrow shaft: steel stair, cold light falling through a grating in the
              crown, the warm conduit mouth at the foot, the hatch DL4 under a cross vault.
--alarm builds the escape state (flag lv_escape) as its own model: red emergency lamps, the
pump stopped, the starboard cable tray down and burning, a burst main venting steam.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit, arch_pts

args = sys.argv[1:]
ALARM = "--alarm" in args
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 96
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 2048
NAME = "lv_crawl_alarm" if ALARM else "lv_crawl"
ORIGIN = np.array([-400.0, 0.0, 0.0])

k = Kit()
k.sheet("crawl")
rng = np.random.default_rng(11)

GLOW = "glow_ffffff_2.4"
WARM = (1.0, 0.60, 0.28)
SOFT = (1.0, 0.74, 0.46)                    # the conduit's service lamps: paler, so the steel keeps its colour
AMBER = (1.0, 0.44, 0.10)
TEAL = (0.22, 0.92, 0.80)
COLD = (0.50, 0.72, 1.0)
RED = (1.0, 0.10, 0.05)
SHIP_TEAL = RED if ALARM else TEAL          # the ship's own circuits go red under the alarm
SHIP_COLD = RED if ALARM else COLD
SHIP_WARM = RED if ALARM else SOFT          # conduit service lamps (ship circuit)
SHIP_AMBER = RED if ALARM else AMBER
DIM = (0.62, 0.66, 0.72)                    # tints for tiling materials in the dark places
DARK = (0.42, 0.46, 0.52)

# ---------------------------------------------------------------------------- the layout's numbers (ship-local)
FL = -6.0                    # pump room floor
SUMP = -7.2
ACEIL = -2.6                 # aisle ceiling = springing of the bay
BX = -21.0                   # bay / pump axis
PUMP = v3(-21.0, SUMP, -53.4)
PX0, PX1, PZ0, PZ1 = -27.0, -15.0, -55.0, -49.0
BAY = arch_pts(6.0, 3.2, 12)             # the bay's section above the springing (x, y)
TW, TH = 1.2, 1.1            # conduit clear section
REC, RECC = 0.14, 0.10       # how far the conduit's panels sit back behind the ribs (walls, ceiling)
HZ0, HZ1 = -61.0, -57.0      # stair hall
HX0, HX1 = -32.5, -9.5
HSPRING, HRISE = 3.7, 2.1
HALL = arch_pts(4.0, HRISE, 12)


# ============================================================================ helpers
class Fr:
    """A wall frame: P(a, y, d) = point a metres along the wall, y up, d into the room."""
    def __init__(self, o, u, n):
        self.o, self.u, self.n = v3(o), unit(v3(u)), unit(v3(n))

    def P(self, a, y, d=0.0):
        return self.o + self.u * a + UP * y + self.n * d


def is_band(spec):
    return isinstance(spec, str) and spec in k.bands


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


def _area(nodes):
    a = 0.0
    poly = list(nodes) + [nodes[0]]
    for (x0, y0), (x1, y1) in zip(poly[:-1], poly[1:]):
        a += x0 * y1 - x1 * y0
    return a


def sweep_closed(path, nodes, segs, B, toward, u0=0.0, col=None, caps=None, smooth=False):
    """Sweep a closed section (x across = along B, y = depth toward the point `toward`)."""
    prof = Profile(nodes, segs, smooth=smooth, closed=True)
    return k.sweep(np.asarray(path, np.float64), prof, B=B, toward=toward, flip=_area(nodes) > 0, u0=u0, col=col, caps=caps)


def sweep_open(path, nodes, segs, B, toward, u0=0.0, col=None, smooth=False):
    """Sweep an open section standing on a surface: nodes run from one foot over the top to the other."""
    prof = Profile(nodes, segs, smooth=smooth)
    closed = list(nodes) + [nodes[0]]
    return k.sweep(np.asarray(path, np.float64), prof, B=B, toward=toward, flip=_area(closed) > 0, u0=u0, col=col)


def lathe(c, nodes, segs, **kw):
    """k.lathe with the profile forced counter-clockwise in (r, h): normals point out."""
    nodes = [tuple(map(float, q)) for q in nodes]
    segs = [segs] * (len(nodes) - 1) if isinstance(segs, dict) else ([{"band": segs}] * (len(nodes) - 1) if isinstance(segs, str) else list(segs))
    segs = [{"band": s} if isinstance(s, str) else s for s in segs]
    poly = [(0.0, nodes[0][1])] + nodes + [(0.0, nodes[-1][1])]
    if _area(poly) < 0:
        nodes, segs = nodes[::-1], segs[::-1]
    if "smooth" not in kw:
        kw["smooth"] = False
    k.lathe(c, nodes, segs, **kw)


def rect(fr, a0, a1, y0, y1, mat, d=0.0, scale=0.5, col=None):
    """Flat rectangle on a wall frame, tiling material (world-projected UVs)."""
    if a1 - a0 < 1e-4 or y1 - y0 < 1e-4:
        return
    P = [fr.P(a0, y0, d), fr.P(a1, y0, d), fr.P(a1, y1, d), fr.P(a0, y1, d)]
    k.plane(P, mat, scale, col=col, face_to=fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0))


def band_rect(fr, a0, a1, y0, y1, band, d=0.0, u0=None, col=None, v=(0.0, 1.0), us=1.0, vertical=False):
    """Trim band on a wall frame: U runs along the wall (or up it with vertical=True)."""
    if a1 - a0 < 1e-4 or y1 - y0 < 1e-4:
        return
    spec = {"band": band, "v": v, "us": us}
    if vertical:
        p0, p1, p2, p3 = fr.P(a0, y0, d), fr.P(a0, y1, d), fr.P(a1, y1, d), fr.P(a1, y0, d)
        u0 = y0 / k.u_m if u0 is None else u0
    else:
        p0, p1, p2, p3 = fr.P(a0, y0, d), fr.P(a1, y0, d), fr.P(a1, y1, d), fr.P(a0, y1, d)
        u0 = a0 * us / k.u_m if u0 is None else u0
    k.quad(p0, p1, p2, p3, spec, u0=u0, col=col, face_to=fr.P((a0 + a1) / 2, (y0 + y1) / 2, d + 1.0))


def stiffener(fr, a, y0, y1, w=0.07, d=0.05, band="rivet_strip", v=(0.08, 0.56), col=None):
    """A vertical T-bar riveted to a wall: its flange stands d proud."""
    band_rect(fr, a - w / 2, a + w / 2, y0, y1, band, d=d, v=v, vertical=True, col=col)
    for sg in (-1.0, 1.0):
        A, B, C, D_ = fr.P(a + sg * w / 2, y0, 0), fr.P(a + sg * w / 2, y0, d), fr.P(a + sg * w / 2, y1, d), fr.P(a + sg * w / 2, y1, 0)
        k.quad(A, D_, C, B, "steel_dark", face_to=fr.P(a + sg, (y0 + y1) / 2, d / 2), col=col)


def batten(fr, a0, a1, y, h=0.07, d=0.03, band="crawl:wood", clips=0.3, col=None):
    """A horizontal cable batten on a wall with a row of empty brass saddles."""
    band_rect(fr, a0, a1, y - h / 2, y + h / 2, band, d=d, col=col)
    for yy, to in ((y + h / 2, 1.0), (y - h / 2, -1.0)):
        k.quad(fr.P(a0, yy, 0), fr.P(a1, yy, 0), fr.P(a1, yy, d), fr.P(a0, yy, d), {"band": band, "col": (0.6, 0.6, 0.6)}, face_to=fr.P((a0 + a1) / 2, yy + to, d / 2))
    for aa, sg in ((a0, -1.0), (a1, 1.0)):
        k.quad(fr.P(aa, y - h / 2, 0), fr.P(aa, y + h / 2, 0), fr.P(aa, y + h / 2, d), fr.P(aa, y - h / 2, d), {"band": band, "col": (0.6, 0.6, 0.6)}, face_to=fr.P(aa + sg, y, d / 2))
    n = int((a1 - a0 - 0.1) / clips) + 1
    for i in range(n):
        a = a0 + 0.08 + i * (a1 - a0 - 0.16) / max(n - 1, 1)
        c_ = fr.P(a, y, d + 0.009)
        Bm = np.stack([fr.u, UP, fr.n], 1)
        k.box(c_, (0.022, h + 0.03, 0.018), {"*": "brass"}, basis=Bm, skip=("-z",))


def _cut(r, h):
    a0, a1, y0, y1 = r
    b0, b1, c0, c1 = h
    if b0 >= a1 - 1e-6 or b1 <= a0 + 1e-6 or c0 >= y1 - 1e-6 or c1 <= y0 + 1e-6:
        return [r]
    out = []
    if b0 > a0:
        out.append((a0, b0, y0, y1))
    if b1 < a1:
        out.append((b1, a1, y0, y1))
    m0, m1 = max(a0, b0), min(a1, b1)
    if c0 > y0:
        out.append((m0, m1, y0, c0))
    if c1 < y1:
        out.append((m0, m1, c1, y1))
    return out


def course(fr, a0, a1, y0, y1, spec, d=0.0, holes=(), col=None, scale=0.5, us=1.0):
    """One horizontal course of a wall (band or tiling material) with rectangular holes (a0, a1, y0, y1) left out."""
    R = [(a0, a1, y0, y1)]
    for h in holes:
        R = [q for r in R for q in _cut(r, h)]
    for b0, b1, c0, c1 in R:
        if is_band(spec):
            band_rect(fr, b0, b1, c0, c1, spec, d=d, v=((y1 - c1) / (y1 - y0), (y1 - c0) / (y1 - y0)), col=col, us=us)
        else:
            rect(fr, b0, b1, c0, c1, spec, d=d, scale=scale, col=col)


def stack(fr, a0, a1, y0, courses, holes=(), col=None, lip="steel_dark"):
    """Courses [(spec, height, depth)] from y0 up, with lips where the depth changes. Returns the top."""
    y, prev = y0, None
    for spec, h, d in courses:
        course(fr, a0, a1, y, y + h, spec, d, holes, col=col)
        if prev is not None and abs(prev - d) > 1e-4:
            spans = [(a0, a1)]
            for b0, b1, c0, c1 in holes:
                if c0 < y - 1e-6 and c1 > y + 1e-6:
                    spans = [s for (s0, s1) in spans for s in ((s0, min(s1, b0)), (max(s0, b1), s1)) if s[1] - s[0] > 1e-4]
            for s0, s1 in spans:
                k.quad(fr.P(s0, y, prev), fr.P(s1, y, prev), fr.P(s1, y, d), fr.P(s0, y, d), lip,
                       face_to=fr.P((s0 + s1) / 2, y + (1.0 if d > prev else -1.0), (prev + d) / 2), u0=s0 / k.u_m)
        prev = d
        y += h
    return y


def poly_on(fr, pts, mat, d=0.0, scale=0.5, col=None):
    """Convex polygon (a, y) on a wall frame."""
    P = [fr.P(a, y, d) for a, y in pts]
    k.plane(P, mat, scale, col=col, face_to=np.mean(P, 0) + fr.n)


def fan_on(fr, pts, centre, mat, d=0.0, scale=0.5, col=None):
    """Fan of triangles from `centre` (a, y) to the polyline pts, on a wall frame (arch heads, gables)."""
    P = [fr.P(a, y, d) for a, y in pts] + [fr.P(centre[0], centre[1], d)]
    Pn = np.array(P)
    if mat.startswith("glow"):
        UV = np.zeros((len(P), 2))
    else:
        UV = k.tile_uv(Pn, fr.n, scale)
    k.emit(Pn, UV, [(i, i + 1, len(P) - 1) for i in range(len(P) - 2)], mat, face_to=Pn[-1] + fr.n, col=col)


def box(c, s, spec="steel", **kw):
    k.box(c, s, spec, **kw)


def bx(x0, x1, y0, y1, z0, z1, spec="steel", **kw):
    """Box from its extents."""
    k.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), spec, **kw)


def yaw_basis(yaw):
    """Rotation about +Y by yaw (Godot convention): columns are the rotated x, y, z axes."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], np.float64)


def euler_basis(rx, ry, rz):
    """Godot's Basis.from_euler (YXZ order): R = Y(ry) * X(rx) * Z(rz)."""
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Y @ X @ Z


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


def tex_quad(P, band, u0m, u1m, v=(0.0, 1.0), face_to=None, col=None):
    """A piece of a band (u0m..u1m metres along it) stretched over the quad P (bottom-left, bottom-right, top-right, top-left)."""
    va, vb = k.band_v(band, *v)
    UV = [(u0m / k.u_m, vb), (u1m / k.u_m, vb), (u1m / k.u_m, va), (u0m / k.u_m, va)]
    k.emit(np.asarray(P, np.float64), UV, [(0, 1, 2, 3)], k._band_mat(band), face_to=face_to, col=col)


def decal(name, centre, normal, up=UP, **kw):
    return k.decal_named(name, centre, normal, up, **kw)


def flange(c, axis, r, t=0.05, lip=0.06, band="crawl:flange", n=10):
    """Bolted pipe flange: a ring of radius r + lip, t thick, centred at c across `axis`."""
    lathe(c, [(r, -t / 2), (r + lip, -t / 2), (r + lip, t / 2), (r, t / 2)], [{"band": "steel_dark"}, {"band": band}, {"band": "steel_dark"}], n=n, axis=axis)


def collar(c, axis, r, w=0.07):
    """Wall plate where a pipe goes through a bulkhead."""
    lathe(c, [(r + w, 0.0), (r + w, 0.02), (r, 0.03)], [{"band": "steel_bare"}, {"band": "steel_dark"}], n=10, axis=axis)


def hand_wheel(c, axis, r=0.16, band="pipe_brass", spokes=4, hub="steel_bare"):
    """Valve hand wheel: rim, spokes, hub. axis = spindle direction (the wheel faces along it)."""
    c, ax = v3(c), unit(v3(axis))
    e1 = unit(np.cross(ax, UP if abs(ax[1]) < 0.9 else v3(1, 0, 0)))
    e2 = np.cross(ax, e1)
    ring = [c + (e1 * math.cos(a) + e2 * math.sin(a)) * r for a in np.linspace(0, 2 * math.pi, 11)]
    prof = Profile.circle(r * 0.11, 5, {"band": band})
    k.sweep(np.array(ring[:-1]), prof, closed=True, flip=True, us=k.bands[band]["m"] / (2 * math.pi * r * 0.11))
    for i in range(spokes):
        a = math.pi * i / spokes + 0.3
        d = e1 * math.cos(a) + e2 * math.sin(a)
        Bm = np.stack([d, ax, np.cross(d, ax)], 1)
        k.box(c, (2 * r, r * 0.12, r * 0.14), band if band in ("oxblood", "brass") else "steel_bare", basis=Bm, skip=("+x", "-x"))
    lathe(c - ax * r * 0.18, [(r * 0.24, 0.0), (r * 0.24, r * 0.3), (r * 0.12, r * 0.42), (0.0, r * 0.42)], hub, n=6, axis=ax)


def bolt_row(p0, p1, n, normal, r=0.022, band="steel_bare"):
    """A row of bolt heads between p0 and p1 standing off along `normal`."""
    p0, p1, nn = v3(p0), v3(p1), unit(v3(normal))
    for i in range(n):
        p = p0 + (p1 - p0) * ((i + 0.5) / n)
        lathe(p, [(r, 0.0), (r, 0.014), (0.0, 0.014)], band, n=6, axis=nn)


# ============================================================================ PUMP ROOM: shell
PORT_W = Fr((PX0, 0, 0), (0, 0, 1), (1, 0, 0))      # a = z
STAR_W = Fr((PX1, 0, 0), (0, 0, 1), (-1, 0, 0))     # a = z
BACK_W = Fr((0, 0, PZ0), (1, 0, 0), (0, 0, 1))      # a = x
DOOR_W = Fr((0, 0, PZ1), (1, 0, 0), (0, 0, -1))     # a = x
C_PUMP = v3(BX, -4.0, -52.0)

AISLE = [("rivet_strip", 0.25, 0.03), ("hull", 1.9, 0.0), ("strake", 0.5, 0.025), ("hull", 0.25, 0.0), ("girder", 0.5, 0.06)]   # -6 .. -2.6
MOUTH = (-52.6, -51.4, FL, -4.9)                     # conduit mouth in the port wall (a = z)
SLOT_Y = (-4.7, -4.2)


def bay_y(x):
    """Height of the bay's vault above local x."""
    hw, rise = 3.0, 3.2
    c = (rise * rise - hw * hw) / (2 * hw)
    R = hw + c
    return ACEIL + math.sqrt(max(R * R - (abs(x - BX) + c) ** 2, 0.0))


def isec(depth, width, web=0.07, fl=0.05, web_band="girder", face="strake", hide_back=False):
    """An I-section (closed profile for sweep_closed): y = 0 lies on the carrying surface."""
    hw, t, D = width / 2, web / 2, depth
    nodes = [(-hw, 0), (hw, 0), (hw, fl), (t, fl), (t, D - fl), (hw, D - fl), (hw, D), (-hw, D), (-hw, D - fl), (-t, D - fl), (-t, fl), (-hw, fl)]
    wv = {"band": web_band}
    segs = [None if hide_back else {"band": face}, {"band": "steel_bare"}, {"band": "steel_dark"}, wv, {"band": "steel_dark"}, {"band": "steel_bare"},
            {"band": face}, {"band": "steel_bare"}, {"band": "steel_dark"}, wv, {"band": "steel_dark"}, {"band": "steel_bare"}]
    return nodes, segs


def build_pump_shell():
    def fl(x0, x1, z0, z1, mat, y=FL, col=None, scale=0.5):
        k.plane([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], mat, scale, col=col, face_to=((x0 + x1) / 2, y + 5, (z0 + z1) / 2))

    # ---- floor: deck plate in the aisles, grating round the sump
    fl(PX0, -23.6, PZ0, PZ1, "deck")
    fl(-18.4, PX1, PZ0, PZ1, "deck")
    fl(-23.6, -18.4, -51.2, PZ1, "deck")
    fl(-23.6, -23.0, PZ0, -51.2, "grate", scale=1.0)
    fl(-19.0, -18.4, PZ0, -51.2, "grate", scale=1.0)
    fl(-23.0, -19.0, -51.8, -51.2, "grate", scale=1.0)
    # kerb angle round the sump mouth and the border of the grating
    for a, b in (((-23.0, -55.0), (-23.0, -51.8)), ((-23.0, -51.8), (-19.0, -51.8)), ((-19.0, -51.8), (-19.0, -55.0))):
        pa, pb = v3(a[0], FL, a[1]), v3(b[0], FL, b[1])
        mid = (pa + pb) / 2
        out = unit(mid - v3(BX, FL, -53.4)) * v3(1, 0, 1)
        out = unit(v3(out[0] if abs(out[0]) > abs(out[2]) else 0.0, 0, out[2] if abs(out[2]) >= abs(out[0]) else 0.0))
        k.quad(pa, pb, pb + out * 0.07, pa + out * 0.07, "steel_bare", face_to=mid + UP)
    for x in (-23.6, -18.4):
        k.quad((x - 0.03, FL + 0.003, PZ0), (x - 0.03, FL + 0.003, -51.17), (x + 0.03, FL + 0.003, -51.17), (x + 0.03, FL + 0.003, PZ0), "steel_bare", face_to=(x, 0, -53))
    k.quad((-23.63, FL + 0.003, -51.2), (-18.37, FL + 0.003, -51.2), (-18.37, FL + 0.003, -51.14), (-23.63, FL + 0.003, -51.14), "steel_bare", face_to=(BX, 0, -51.2))
    # ---- the sump: wet plate, stained walls
    fl(-23.0, -19.0, PZ0, -51.8, "hull", y=SUMP, col=(0.55, 0.62, 0.66))
    sw = Fr((-23.0, 0, 0), (0, 0, 1), (1, 0, 0))
    se = Fr((-19.0, 0, 0), (0, 0, 1), (-1, 0, 0))
    sf = Fr((0, 0, -51.8), (1, 0, 0), (0, 0, -1))
    for fr, a0, a1 in ((sw, PZ0, -51.8), (se, PZ0, -51.8), (sf, -23.0, -19.0)):
        stack(fr, a0, a1, SUMP, [("strake", 0.5, 0.0), ("hull", 0.45, 0.0), ("rivet_strip", 0.25, 0.02)], col=(0.8, 0.86, 0.9))
    # ---- aisle walls
    stack(PORT_W, PZ0, PZ1, FL, AISLE, holes=[MOUTH])
    stack(STAR_W, PZ0, PZ1, FL, AISLE)
    stack(DOOR_W, PX0, -24.0, FL, AISLE)
    stack(DOOR_W, -18.0, PX1, FL, AISLE)
    stack(BACK_W, PX0, -24.0, FL, AISLE, holes=[(-25.5, -24.0) + SLOT_Y])
    stack(BACK_W, -18.0, PX1, FL, AISLE, holes=[(-18.0, -16.5) + SLOT_Y])
    # ---- the bay's back wall: plating up to the springing, then the gable
    stack(BACK_W, -24.0, -18.0, FL, [("rivet_strip", 0.25, 0.03), ("hull", 2.4, 0.0), ("strake", 0.5, 0.025), ("rivet_strip", 0.25, 0.05)])
    course(BACK_W, -23.0, -19.0, SUMP, FL, "hull", col=(0.8, 0.86, 0.9))
    gable = [(BX + x, ACEIL + y) for x, y in BAY]
    fan_on(BACK_W, gable, (BX, ACEIL), "hull", col=(0.85, 0.9, 0.95))
    # over the door block (its top is y = 0): the last sliver of wall under the crown
    top = [(BX + x, ACEIL + y) for x, y in BAY if ACEIL + y > 0.0]
    xe = top[0][0]
    fan_on(DOOR_W, [(2 * BX - xe + 0.0, 0.0)] + [(2 * BX - a, y) for a, y in top] + [(2 * BX - top[-1][0], 0.0)], (BX, 0.0), "hull", col=(0.85, 0.9, 0.95))
    # ---- aisle ceilings and their frames
    for x0, x1 in ((PX0, -24.4), (-17.6, PX1)):
        k.plane([(x0, ACEIL, PZ0), (x1, ACEIL, PZ0), (x1, ACEIL, PZ1), (x0, ACEIL, PZ1)], "steel", 0.5, col=DIM, face_to=((x0 + x1) / 2, -9, -52))
        for z in (-50.6, -53.4):
            bx(x0, x1, ACEIL - 0.2, ACEIL, z - 0.15, z + 0.15, {"+z": "rivet_strip", "-z": "rivet_strip", "-y": "steel_dark"}, skip=("+y", "+x", "-x"))
    # ---- arcade beams carrying the springing, and responds at the door end (outside the door block)
    for x0, x1, inner in ((-24.4, -24.0, 1), (-18.0, -17.6, -1)):
        bx(x0, x1, ACEIL - 0.5, ACEIL, PZ0, PZ1, {"+x": "girder", "-x": "girder", "-y": "steel_dark"}, skip=("+y", "+z", "-z"))
        rz = -49.36                                               # respond: a plated post, its bands running up it
        band_rect(Fr((0, 0, rz), (1, 0, 0), (0, 0, -1)), x0, x1, FL, ACEIL - 0.5, "girder", vertical=True, v=(0.1, 0.9))
        band_rect(Fr((x1, 0, 0), (0, 0, 1), (1, 0, 0)), rz, PZ1, FL, ACEIL - 0.5, "rivet_strip", vertical=True)
        band_rect(Fr((x0, 0, 0), (0, 0, 1), (-1, 0, 0)), rz, PZ1, FL, ACEIL - 0.5, "rivet_strip", vertical=True)
        bx(x0 - (0.04 if inner > 0 else 0.0), x1 + (0.04 if inner < 0 else 0.0), FL, FL + 0.22, -49.42, PZ1, "steel_dark", skip=("-y", "+z"), bevel=0.02)   # no foot inside the door's width
    # ---- the vault: riveted plating in two leaves (a sharp ridge), ridge beam
    half = len(BAY) // 2
    for pts, cx in ((BAY[:half + 1], -22.5), (BAY[half:], -19.5)):
        P = [[(BX + x, ACEIL + y, z) for x, y in pts] for z in (PZ1, -51.0, -53.0, PZ0)]
        k.grid(P, "steel", 0.5, face_to=(BX, -3.0, -52.0), col=(0.8, 0.86, 0.95))
    # ---- portal frames: the legs are the layout's piers (0.4 x 0.45 at x = -21 +/- 2.8)
    nodes, segs = isec(0.40, 0.45)
    for z in (-52.0, -54.775):
        path = [(BX - 3.0, FL, z)] + [(BX + x, ACEIL + y, z) for x, y in BAY] + [(BX + 3.0, FL, z)]
        sweep_closed(path, nodes, segs, (0, 0, 1), (BX, -3.0, z))
        for sx in (-1, 1):                                   # base plates and gussets
            xc = BX + sx * 2.8
            bx(xc - 0.28, xc + 0.28, FL, FL + 0.05, z - 0.3, min(z + 0.3, -49.0), "steel_bare", skip=("-y",))
            bolt_row((xc - 0.24, FL + 0.05, z + 0.26), (xc + 0.24, FL + 0.05, z + 0.26), 2, UP)
    # lighter ribs between the frames
    tn = [(-0.05, 0.0), (-0.05, 0.14), (-0.13, 0.14), (-0.13, 0.18), (0.13, 0.18), (0.13, 0.14), (0.05, 0.14), (0.05, 0.0)]
    ts = [{"band": "rivet_strip", "v": (0.1, 0.6)}, {"band": "steel_dark"}, {"band": "steel_bare"}, {"band": "rib_steel"}, {"band": "steel_bare"}, {"band": "steel_dark"},
          {"band": "rivet_strip", "v": (0.1, 0.6)}]
    for z in (-50.5, -53.4):
        sweep_open([(BX + x, ACEIL + y, z) for x, y in BAY], tn, ts, (0, 0, 1), (BX, -3.0, z))
    # (no rib where the vault meets the DL3 wall: nothing stands within 0.2 m of the door's face)


# ============================================================================ CONDUIT 3: the tube
# Collision is a 1.2 x 1.1 box section. Ribs stand flush with its planes; everything between the
# ribs sits back by REC (walls) / RECC (ceiling), so cables, pipes and lamps stay out of the clear way.
def tp(axis, s, c, y):
    return v3(s, y, c) if axis == "x" else v3(c, y, s)


def tube_fr(axis, plane, facing):
    """Frame of a tube wall: a = distance along the run, plane = the wall's cross coordinate, facing = +1 / -1."""
    if axis == "x":
        return Fr((0, 0, plane), (1, 0, 0), (0, 0, facing))
    return Fr((plane, 0, 0), (0, 0, 1), (facing, 0, 0))


W_CABLE = [("crawl:lining", 0.5, 0.0), ("conduit", 0.25, 0.0), ("hose", 0.25, 0.0), ("rivet_strip", 0.2, 0.0)]     # west leg: cable ways
W_LINED = [("crawl:lining", 0.5, 0.0), ("steel", 0.7, 0.0)]
W_PLATE = [("strake", 0.5, 0.0), ("steel", 0.7, 0.0)]                                                              # the lining is off: ship's plating
TCOL = (0.9, 0.9, 0.92, 0.0)        # alpha 0: no emission from the bands used as cable ways


def twall(axis, plane, facing, s0, s1, y0, courses, holes=(), col=TCOL):
    stack(tube_fr(axis, plane, facing), s0, s1, y0, courses, holes=holes, col=col)


def tflat(axis, s0, s1, c0, c1, y, mat, col, up, scale=0.5):
    k.plane([tp(axis, s0, c0, y), tp(axis, s1, c0, y), tp(axis, s1, c1, y), tp(axis, s0, c1, y)], mat, scale, col=col,
            face_to=tp(axis, (s0 + s1) / 2, (c0 + c1) / 2, y + (5.0 if up else -5.0)))


def drain(axis, s0, s1, c, y):
    """The drain channel down the middle of the conduit floor."""
    k.quad(tp(axis, s0, c - 0.125, y + 0.004), tp(axis, s1, c - 0.125, y + 0.004), tp(axis, s1, c + 0.125, y + 0.004), tp(axis, s0, c + 0.125, y + 0.004),
           "crawl:drain", face_to=tp(axis, (s0 + s1) / 2, c, y + 5.0), u0=s0 / k.u_m)


def rib(axis, s, lo, hi, y0, y1, w=0.1, sides=("lo", "hi", "top"), inner="steel", side="steel_dark", rec=REC, recc=RECC, col=None):
    """One conduit rib: posts on the walls and a bar under the ceiling, flush with the clear section."""
    a, b = s - w / 2, s + w / 2
    mid = tp(axis, s, (lo + hi) / 2, (y0 + y1) / 2)
    yt = y1 + recc
    for name, c_in, c_out in (("lo", lo, lo - rec), ("hi", hi, hi + rec)):
        if name not in sides:
            continue
        k.quad(tp(axis, a, c_in, y0), tp(axis, a, c_in, y1), tp(axis, b, c_in, y1), tp(axis, b, c_in, y0), inner, face_to=mid, col=col, u0=y0 / k.u_m)
        for ss, sgn in ((a, -1.0), (b, 1.0)):
            k.quad(tp(axis, ss, c_in, y0), tp(axis, ss, c_in, yt), tp(axis, ss, c_out, yt), tp(axis, ss, c_out, y0), side,
                   face_to=tp(axis, ss + sgn, (c_in + c_out) / 2, (y0 + y1) / 2), col=col, u0=y0 / k.u_m)
    if "top" in sides:
        k.quad(tp(axis, a, lo, y1), tp(axis, a, hi, y1), tp(axis, b, hi, y1), tp(axis, b, lo, y1), inner, face_to=mid, col=col)
        for ss, sgn in ((a, -1.0), (b, 1.0)):
            k.quad(tp(axis, ss, lo, y1), tp(axis, ss, hi, y1), tp(axis, ss, hi, yt), tp(axis, ss, lo, yt), side,
                   face_to=tp(axis, ss + sgn, (lo + hi) / 2, y1 + recc / 2), col=col)


LOW, HIGH = -6.0, -5.0
C1Z = (-52.6, -51.4)         # leg 1 (west from the pump room): cross range in z
C2X = (-31.6, -30.4)         # leg 2 (aft along the hull): cross range in x
C3Z = (-56.6, -55.4)         # leg 3 (east behind the pump room): cross range in z
STEP_X = -27.0
# rib stations along the route, numbered FR 31.. from the pump room mouth: (frame number, axis, station)
RIBS1 = [(31, -27.05), (32, -28.0), (33, -29.0), (34, -30.33)]
RIBS2 = [(35, -52.67), (36, -53.35), (37, -54.65), (38, -55.33)]
RIBS3A = [(39, -30.33), (40, -29.65), (41, -28.3), (42, -27.1)]
RIBS3B = [(43, -26.4), (44, -25.55), (45, -23.85), (46, -22.9), (47, -21.95), (48, -21.0), (49, -20.05), (50, -19.1), (51, -18.15), (52, -16.45),
          (53, -15.45), (54, -14.5), (55, -13.67), (56, -12.33), (57, -11.65), (58, -10.45)]
WIN = (-54.6, -53.4, -5.72, -5.22)                    # chase window in leg 2's inboard wall (a = z)
SLOTS = [(-25.5, -23.9) + SLOT_Y, (-18.1, -16.5) + SLOT_Y]
BRANCH = (-13.6, -12.4, HIGH, HIGH + TH)
EXIT = (-11.6, -10.4, HIGH, HIGH + TH)


def build_conduit_shell():
    lo1, hi1 = C1Z
    lo2, hi2 = C2X
    lo3, hi3 = C3Z
    top_lo, top_hi = LOW + TH, HIGH + TH                  # clear ceilings: -4.9 and -3.9
    # ---- leg 1: west from the pump room mouth (cable ways)
    twall("x", lo1 - REC, 1, hi2 + REC, PX0, LOW, W_CABLE)
    twall("x", hi1 + REC, -1, lo2 - REC, PX0, LOW, W_CABLE)
    tflat("x", hi2 + REC, PX0, lo1 - REC, hi1 + REC, top_lo + RECC, "steel", DARK, False)
    tflat("x", hi2 + REC, PX0, lo1 - REC, hi1 + REC, LOW, "deck", DIM, True)
    rib("x", -27.05, lo1, hi1, LOW, top_lo, inner="rivet_strip", w=0.1)
    rib("x", -28.0, lo1, hi1, LOW, top_lo)
    rib("x", -29.0, lo1, hi1, LOW, top_lo, w=0.34, inner="rivet_strip")          # the bolted flange grate 1 hangs in
    rib("x", -30.33, lo1, hi1, LOW, top_lo, w=0.14)
    # ---- leg 2: aft along the hull side (pipes round the chase)
    twall("z", lo2 - REC, 1, lo3 - REC, hi1 + REC, LOW, W_PLATE)
    twall("z", hi2 + REC, -1, hi3 + REC, lo1 - REC, LOW, W_LINED, holes=[WIN])
    tflat("z", lo3 - REC, hi1 + REC, lo2 - REC, hi2 + REC, top_lo + RECC, "steel", DARK, False)
    tflat("z", lo3 - REC, hi1 + REC, lo2 - REC, hi2 + REC, LOW, "deck", DIM, True)
    rib("z", -52.67, lo2, hi2, LOW, top_lo, w=0.14, sides=("lo", "top"))
    rib("z", -53.35, lo2, hi2, LOW, top_lo)
    rib("z", -54.65, lo2, hi2, LOW, top_lo)
    rib("z", -55.33, lo2, hi2, LOW, top_lo, w=0.14, sides=("lo", "top"))
    # the chase window: reveal through the wall, bars
    wz0, wz1, wy0, wy1 = WIN
    for (pa, pb, to) in ((((hi2 + REC, wy0, wz0), (hi2 + REC, wy0, wz1)), ((-29.9, wy0, wz1), (-29.9, wy0, wz0)), (0, 1, 0)),
                         (((hi2 + REC, wy1, wz0), (hi2 + REC, wy1, wz1)), ((-29.9, wy1, wz1), (-29.9, wy1, wz0)), (0, -1, 0))):
        k.quad(pa[0], pa[1], pb[0], pb[1], "steel_dark", face_to=np.mean([pa[0], pa[1], pb[0], pb[1]], 0) + v3(to))
    for z, sg in ((wz0, 1.0), (wz1, -1.0)):
        k.quad((hi2 + REC, wy0, z), (-29.9, wy0, z), (-29.9, wy1, z), (hi2 + REC, wy1, z), "steel_dark", face_to=(-30.1, (wy0 + wy1) / 2, z + sg))
    for i in range(6):
        z = wz0 + 0.1 + 0.2 * i
        bx(-30.215, -30.185, wy0, wy1, z - 0.015, z + 0.015, "steel_bare", skip=("+y", "-y"))
    # ---- leg 3a: east along the after bulkhead to the step; the well gives head room for the bomb jump
    twall("x", lo3 - REC, 1, lo2 - REC, -29.6, LOW, W_PLATE)
    twall("x", lo3 - REC, 1, -29.6, STEP_X, LOW, [("strake", 0.5, 0.0), ("steel", 1.7, 0.0)])
    twall("x", hi3 + REC, -1, hi2 + REC, -29.6, LOW, W_PLATE)
    twall("x", hi3 + REC, -1, -29.6, STEP_X, LOW, [("strake", 0.5, 0.0), ("steel", 1.7, 0.0)])
    tflat("x", hi2 + REC, -29.6, lo3 - REC, hi3 + REC, top_lo + RECC, "steel", DARK, False)
    tflat("x", hi2 + REC, STEP_X, lo3 - REC, hi3 + REC, LOW, "deck", DIM, True)
    wf = Fr((-29.6, 0, 0), (0, 0, 1), (1, 0, 0))                                   # the well's west face
    course(wf, lo3 - REC, hi3 + REC, top_lo, top_hi + RECC, "strake", col=TCOL)
    rib("x", -30.33, lo3, hi3, LOW, top_lo, w=0.14)
    rib("x", -29.65, lo3, hi3, LOW, top_lo)
    rib("x", -28.3, lo3, hi3, LOW, top_hi)
    rib("x", -27.1, lo3, hi3, LOW, top_hi, w=0.2, inner="crawl:hazard_y")          # the frame the conduit climbs over
    # the step: the web of a ship's frame, its top flange worn bright
    rf = Fr((STEP_X, 0, 0), (0, 0, 1), (-1, 0, 0))
    course(rf, lo3 - REC, hi3 + REC, LOW, LOW + 0.5, "strake")
    course(rf, lo3 - REC, hi3 + REC, LOW + 0.5, HIGH - 0.06, "strake")
    course(rf, lo3 - REC, hi3 + REC, HIGH - 0.06, HIGH, "steel_bare", d=0.012)
    k.quad((STEP_X - 0.012, HIGH - 0.06, lo3), (STEP_X - 0.012, HIGH - 0.06, hi3), (STEP_X, HIGH - 0.06, hi3), (STEP_X, HIGH - 0.06, lo3), "steel_dark", face_to=(STEP_X, -9, -56))
    # ---- leg 3b/c: the long run behind the pump room (the lining is off: plating and frames)
    twall("x", lo3 - REC, 1, STEP_X, -10.4 + REC, HIGH, W_PLATE, holes=[EXIT])
    twall("x", hi3 + REC, -1, STEP_X, -10.4 + REC, HIGH, W_PLATE, holes=SLOTS + [BRANCH])
    tflat("x", -29.6, -10.4 + REC, lo3 - REC, hi3 + REC, top_hi + RECC, "steel", DARK, False)
    tflat("x", STEP_X, -10.4 + REC, lo3 - REC, hi3 + REC, HIGH, "deck", DIM, True)
    ef = Fr((-10.4 + REC, 0, 0), (0, 0, 1), (-1, 0, 0))
    stack(ef, lo3 - REC, hi3 + REC, HIGH, W_PLATE, col=TCOL)
    for n, s in RIBS3B:
        sides = ("lo", "hi", "top")
        if n == 58:
            sides = ("hi", "top")
        rib("x", s, lo3, hi3, HIGH, top_hi, w=0.14 if n in (55, 56) else 0.12, sides=sides,
            inner="rivet_strip" if n in (55, 56) else {"band": "rivet_strip", "v": (0.08, 0.56)}, side="steel_dark")
        if n not in (55, 56, 57, 58):                                              # knee plates at the foot of each frame
            for cz, co in ((lo3, lo3 - REC), (hi3, hi3 + REC)):
                for sg in (-1.0, 1.0):
                    if n == 44 and sg > 0 or n == 45 and sg < 0 or n == 51 and sg > 0 or n == 52 and sg < 0 or True:
                        P = [(s + sg * 0.05, HIGH, (cz + co) / 2), (s + sg * 0.3, HIGH, (cz + co) / 2), (s + sg * 0.05, HIGH + 0.26, (cz + co) / 2)]
                        k.emit(np.array(P), [(0.1, k.band_v("steel_bare")[0]), (0.16, k.band_v("steel_bare")[0]), (0.1, k.band_v("steel_bare")[1])], [(0, 1, 2)], "trim",
                               face_to=(s + sg * 0.1, HIGH + 0.1, -56.0), col=(0.5, 0.52, 0.56, 1.0))
    # the exit into the stair hall: a short bolted trunk through the hall wall
    jx0, jx1 = EXIT[0], EXIT[1]
    for x, sg in ((jx0, 1.0), (jx1, -1.0)):
        z1 = lo3 - REC if sg > 0 else lo3
        k.quad((x, HIGH, HZ1), (x, top_hi, HZ1), (x, top_hi, z1), (x, HIGH, z1), "rivet_strip", face_to=(x + sg, -4.4, -56.8))
    k.quad((jx1, HIGH, lo3), (jx1 + REC, HIGH, lo3), (jx1 + REC, top_hi + RECC, lo3), (jx1, top_hi + RECC, lo3), "steel_dark", face_to=(jx1, -4.4, -56.0))
    k.quad((jx0, top_hi, HZ1), (jx1, top_hi, HZ1), (jx1, top_hi, lo3), (jx0, top_hi, lo3), "rivet_strip", face_to=(-11, -9, -56.8))
    k.quad((jx0, top_hi, lo3), (jx1, top_hi, lo3), (jx1, top_hi + RECC, lo3), (jx0, top_hi + RECC, lo3), "steel_dark", face_to=(-11, -3.85, -56.0))
    tflat("x", jx0, jx1, HZ1, lo3 - REC, HIGH, "deck", DIM, True)
    # ---- the side branch to the cable locker (grate 2 hangs at its mouth)
    bx0, bx1 = BRANCH[0], BRANCH[1]
    for x, sg in ((bx0, 1.0), (bx1, -1.0)):
        k.quad((x, HIGH, hi3 + REC), (x, top_hi, hi3 + REC), (x, top_hi, -54.4), (x, HIGH, -54.4), "rivet_strip", face_to=(x + sg, -4.4, -54.9))
    k.quad((bx0, top_hi, hi3 + REC), (bx1, top_hi, hi3 + REC), (bx1, top_hi, -54.4), (bx0, top_hi, -54.4), "rivet_strip", face_to=(-13, -9, -54.9))
    k.quad((bx0, top_hi, hi3 + REC), (bx1, top_hi, hi3 + REC), (bx1, top_hi + RECC, hi3 + REC), (bx0, top_hi + RECC, hi3 + REC), "steel_dark", face_to=(-13, -3.85, -56.0))
    tflat("x", bx0, bx1, hi3 + REC, -54.4, HIGH, "deck", DIM, True)
    # ---- the slots into the pump room: reveals through the bulkhead, bars
    for x0, x1, y0, y1 in SLOTS:
        za, zb = hi3 + REC, PZ0
        k.quad((x0, y0, za), (x1, y0, za), (x1, y0, zb), (x0, y0, zb), "steel_dark", face_to=((x0 + x1) / 2, y0 + 1, -55.1))
        k.quad((x0, y1, za), (x1, y1, za), (x1, y1, zb), (x0, y1, zb), "steel_dark", face_to=((x0 + x1) / 2, y1 - 1, -55.1))
        for x, sg in ((x0, 1.0), (x1, -1.0)):
            k.quad((x, y0, za), (x, y0, zb), (x, y1, zb), (x, y1, za), "steel_dark", face_to=(x + sg, (y0 + y1) / 2, -55.1))
        for i in range(8):
            x = x0 + 0.1 + 0.2 * i
            bx(x - 0.015, x + 0.015, y0, y1, -55.215, -55.185, "steel_bare", skip=("+y", "-y"))
    # ---- the drain down the middle of the floor
    drain("x", -31.0, PX0, -52.0, LOW)
    drain("z", -56.0, -52.0, -31.0, LOW)
    drain("x", -31.0, STEP_X - 0.02, -56.0, LOW)
    drain("x", STEP_X + 0.1, -11.0, -56.0, HIGH)
    for x, z in ((-31.0, -52.0), (-31.0, -56.0)):                                  # a clean-out plate where it turns
        k.quad((x - 0.17, LOW + 0.006, z + 0.17), (x + 0.17, LOW + 0.006, z + 0.17), (x + 0.17, LOW + 0.006, z - 0.17), (x - 0.17, LOW + 0.006, z - 0.17),
               {"band": "rivet_strip"}, face_to=(x, 0, z))


def build_chase():
    """The pipe chase: seen only through the barred window in leg 2."""
    x0, x1, z0, z1, y0, y1 = -29.9, -27.5, -54.9, -53.1, LOW, -2.4
    for fr, a0, a1 in ((Fr((x0, 0, 0), (0, 0, 1), (1, 0, 0)), z0, z1), (Fr((x1, 0, 0), (0, 0, 1), (-1, 0, 0)), z0, z1),
                       (Fr((0, 0, z0), (1, 0, 0), (0, 0, 1)), x0, x1), (Fr((0, 0, z1), (1, 0, 0), (0, 0, -1)), x0, x1)):
        holes = [WIN] if fr.o[0] == x0 and abs(fr.n[0]) > 0.5 else []
        stack(fr, a0, a1, y0, [("strake", 0.5, 0.0), ("hull", 3.1, 0.0)], holes=holes, col=TCOL)
    k.plane([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], "grate", 1.0, face_to=(-28.7, 0, -54), col=DIM)
    k.plane([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], "steel", 0.5, face_to=(-28.7, -9, -54), col=DARK)


# ============================================================================ CABLE LOCKER: shell
LX0, LX1, LZ0, LZ1, LY1 = -14.4, -11.2, -54.4, -51.4, -2.4
L_N = Fr((0, 0, LZ1), (1, 0, 0), (0, 0, -1))      # the back wall (the board hangs here), a = x
L_S = Fr((0, 0, LZ0), (1, 0, 0), (0, 0, 1))
L_W = Fr((LX0, 0, 0), (0, 0, 1), (1, 0, 0))
L_E = Fr((LX1, 0, 0), (0, 0, 1), (-1, 0, 0))
LOCKER_WALL = [("rivet_strip", 0.25, 0.02), ("steel", 1.6, 0.0), ("strake", 0.5, 0.02), ("rivet_strip", 0.25, 0.04)]


def build_locker_shell():
    stack(L_N, LX0, LX1, HIGH, LOCKER_WALL)
    stack(L_S, LX0, LX1, HIGH, LOCKER_WALL, holes=[BRANCH])
    stack(L_W, LZ0, LZ1, HIGH, LOCKER_WALL)
    stack(L_E, LZ0, LZ1, HIGH, LOCKER_WALL)
    k.plane([(LX0, HIGH, LZ0), (LX1, HIGH, LZ0), (LX1, HIGH, LZ1), (LX0, HIGH, LZ1)], "grate", 1.0, face_to=(-12.8, 0, -52.9), col=(0.85, 0.85, 0.85))
    k.plane([(LX0, LY1, LZ0), (LX1, LY1, LZ0), (LX1, LY1, LZ1), (LX0, LY1, LZ1)], "steel", 0.5, face_to=(-12.8, -9, -52.9), col=DIM)


# ============================================================================ STAIR HALL: shell
H_S = Fr((0, 0, HZ0), (1, 0, 0), (0, 0, 1))       # the hatch wall (DL4), a = x
H_N = Fr((0, 0, HZ1), (1, 0, 0), (0, 0, -1))      # the aft wall (pipes, conduit mouth, alcove), a = x
H_E = Fr((HX1, 0, 0), (0, 0, 1), (-1, 0, 0))
H_W = Fr((HX0, 0, 0), (0, 0, 1), (1, 0, 0))
HZC = -59.0
UPPER = [("rivet_strip", 0.25, 0.03), ("hull", 2.95, 0.0), ("girder", 0.5, 0.06)]                                     # landing level: 0 .. 3.7
LOWER = [("rivet_strip", 0.25, 0.03), ("hull", 2.0, 0.0), ("strake", 0.5, 0.025), ("hull", 1.75, 0.0), ("strake", 0.5, 0.025)]   # -5 .. 0
ALC = (-32.5, -28.7, 0.0, 3.4)
STAIR_A, STAIR_B, NSTEP = -13.5, -20.5, 20


def tudor(hw, rise, r1, th_deg, n1=6, n2=5):
    """Four-centred arch: tight haunch arcs (radius r1 over th_deg) then long crown arcs to a pointed apex."""
    th = math.radians(th_deg)
    c1x = -hw + r1
    left = [(c1x - r1 * math.cos(th * i / n1), r1 * math.sin(th * i / n1)) for i in range(n1 + 1)]
    p1 = left[-1]
    ux, uy = math.cos(th), -math.sin(th)
    dx, dy = -p1[0], rise - p1[1]
    den = 2.0 * (dx * ux + dy * uy)
    r2 = (dx * dx + dy * dy) / den
    c2 = (p1[0] + r2 * ux, p1[1] + r2 * uy)
    a0 = math.atan2(p1[1] - c2[1], p1[0] - c2[0])
    a1 = math.atan2(rise - c2[1], -c2[0])
    for i in range(1, n2 + 1):
        a = a0 + (a1 - a0) * i / n2
        left.append((c2[0] + r2 * math.cos(a), c2[1] + r2 * math.sin(a)))
    left[-1] = (0.0, rise)
    return left + [(-x, y) for x, y in reversed(left[:-1])]


LUN_X0, LUN_X1 = -27.2, -20.8                     # the cross vault over the hatch, between the two landing frames
LUN_C, LUN_HW = -24.0, 3.2
LUN = tudor(LUN_HW, HRISE, 1.5, 62.0, 6, 6)       # its section (x, y above the springing)


def lun_y(x):
    """Height of the cross vault's barrel at x."""
    d = abs(x - LUN_C)
    half = LUN[len(LUN) // 2:]
    for (xa, ya), (xb, yb) in zip(half[:-1], half[1:]):
        if xa - 1e-9 <= d <= xb + 1e-9:
            return HSPRING + ya + (yb - ya) * (d - xa) / max(xb - xa, 1e-9)
    return HSPRING


def hall_y(z):
    """Height of the hall's vault at z."""
    hw, rise = 2.0, HRISE
    c = (rise * rise - hw * hw) / (2 * hw)
    R = hw + c
    return HSPRING + math.sqrt(max(R * R - (abs(z - HZC) + c) ** 2, 0.0))


def hall_z_at(y):
    """South-side z where the hall's vault is at height y."""
    hw, rise = 2.0, HRISE
    c = (rise * rise - hw * hw) / (2 * hw)
    R = hw + c
    return HZC - (math.sqrt(max(R * R - (y - HSPRING) ** 2, 0.0)) - c)


def lun_x_at(y, side):
    """x on the given side (-1 / +1) of the cross vault where its barrel is at height y (bisection)."""
    a, b = 0.0, LUN_HW
    for _ in range(40):
        m = (a + b) / 2
        if lun_y(LUN_C + m) > y:
            a = m
        else:
            b = m
    return LUN_C + side * (a + b) / 2


def stair_y(x):
    """Walk surface (the layout's ramp) under x in the hall."""
    if x >= STAIR_A:
        return HIGH
    if x <= STAIR_B:
        return 0.0
    return HIGH + (STAIR_A - x) / (STAIR_A - STAIR_B) * 5.0


def build_hall_shell():
    # ---- floors
    k.plane([(STAIR_A, HIGH, HZ0), (HX1, HIGH, HZ0), (HX1, HIGH, HZ1), (STAIR_A, HIGH, HZ1)], "deck", 0.5, face_to=(-11.5, 0, HZC))
    k.plane([(HX0, 0, HZ0), (STAIR_B, 0, HZ0), (STAIR_B, 0, HZ1), (HX0, 0, HZ1)], "deck", 0.5, face_to=(-26, 5, HZC))
    k.plane([(ALC[0], 0, HZ1), (ALC[1], 0, HZ1), (ALC[1], 0, -55.2), (ALC[0], 0, -55.2)], "grate", 1.0, face_to=(-30.6, 5, -56))
    # ---- the stair: twenty steps, nosing band, deck plate tread, riveted riser
    run = (STAIR_A - STAIR_B) / NSTEP
    for i in range(NSTEP):
        y = HIGH + 0.25 * (i + 1)
        xf, xb = STAIR_A - run * i, STAIR_A - run * (i + 1)
        up = v3(xf, y + 5, HZC)
        k.quad((xf, y, HZ1), (xf, y, HZ0), (xf - 0.1, y, HZ0), (xf - 0.1, y, HZ1), {"band": "tread", "v": (0.0, 0.45)}, face_to=up, u0=i * 0.37)
        k.plane([(xf - 0.1, y, HZ0), (xb, y, HZ0), (xb, y, HZ1), (xf - 0.1, y, HZ1)], "deck", 0.5, face_to=up)
        k.quad((xf, y - 0.25, HZ1), (xf, y - 0.25, HZ0), (xf, y, HZ0), (xf, y, HZ1), "rivet_strip", face_to=(xf + 5, y, HZC), u0=i * 0.23)
    # ---- walls. Hatch wall: door block DL4 is x -27..-21, y 0..6 (left empty)
    stack(H_S, HX0, -27.0, 0.0, UPPER)
    stack(H_S, -21.0, STAIR_B, 0.0, UPPER)
    stack(H_S, STAIR_B, HX1, 0.0, UPPER)
    stack(H_N, ALC[1], HX1, 0.0, UPPER)
    course(H_N, ALC[0], ALC[1], 3.4, 3.7, "rivet_strip", d=0.06)
    for fr in (H_S, H_N):
        stack(fr, STAIR_A, HX1, HIGH, LOWER, holes=[EXIT] if fr is H_N else [])
        # beside the stair: plating down to the pitch line
        poly = [(STAIR_B, 0.0), (STAIR_A, 0.0), (STAIR_A, HIGH)]
        P = [fr.P(a, y, 0.0) for a, y in poly]
        k.plane(P, "hull", 0.5, face_to=np.mean(P, 0) + fr.n)
    stack(H_E, HZ0, HZ1, HIGH, LOWER)
    stack(H_E, HZ0, HZ1, 0.0, UPPER)
    stack(H_W, HZ0, HZ1, 0.0, UPPER)
    for fr in (H_E, H_W):                                   # gables under the vault
        fan_on(fr, [(HZC + z, HSPRING + y) for z, y in HALL], (HZC, HSPRING), "hull", col=(0.85, 0.9, 0.95))
    # ---- the valve alcove off the landing
    an = Fr((0, 0, -55.2), (1, 0, 0), (0, 0, -1))
    ae = Fr((ALC[1], 0, 0), (0, 0, 1), (-1, 0, 0))
    aw = Fr((ALC[0], 0, 0), (0, 0, 1), (1, 0, 0))
    ALCW = [("rivet_strip", 0.25, 0.03), ("hull", 2.65, 0.0), ("strake", 0.5, 0.025)]
    stack(an, ALC[0], ALC[1], 0.0, ALCW)
    stack(ae, HZ1, -55.2, 0.0, ALCW)
    stack(aw, HZ1, -55.2, 0.0, ALCW)
    k.plane([(ALC[0], 3.4, HZ1), (ALC[1], 3.4, HZ1), (ALC[1], 3.4, -55.2), (ALC[0], 3.4, -55.2)], "steel", 0.5, face_to=(-30.6, -5, -56), col=DIM)
    # ---- the vault: two leaves along the hall; over the hatch bay the south leaf opens into a cross vault
    half = len(HALL) // 2
    north = HALL[half:]
    south = HALL[:half + 1]
    VC = (0.8, 0.86, 0.95)
    WELL_X = (-13.1, -10.3)                                  # the light well in the crown (see build_hall)
    xs = [HX0, LUN_X0, LUN_X1, -17.0, WELL_X[0], WELL_X[1], HX1]
    P = [[(x, HSPRING + y, HZC + z) for z, y in north[2:]] for x in xs]
    k.grid(P, "steel", 0.5, face_to=(-21, 0, HZC), col=VC)
    for xa, xb in ((HX0, LUN_X0), (LUN_X1, HX1)):
        xx = [xa, xb] if xb - xa < 6 else [xa, -17.0, WELL_X[0], WELL_X[1], xb]
        P = [[(x, HSPRING + y, HZC + z) for z, y in south[:-2]] for x in xx]
        k.grid(P, "steel", 0.5, face_to=(-21, 0, HZC), col=VC)
    for xa, xb in ((HX0, WELL_X[0]), (WELL_X[1], HX1)):      # the crown strips either side of the ridge, left out over the well
        for pts, clip in ((north[:3], None), (south[-3:], (LUN_X0, LUN_X1))):
            spans = [(xa, xb)]
            if clip and xa < clip[0] < xb:
                spans = [(xa, clip[0]), (clip[1], xb)]
            for s0, s1 in spans:
                P = [[(x, HSPRING + y, HZC + z) for z, y in pts] for x in (s0, s1)]
                k.grid(P, "steel", 0.5, face_to=(-21, 0, HZC), col=VC)
    # cross vault, lunette part: columns in x, each running from the hatch wall to the groin
    NX, NT = 24, 6
    P = []
    for i in range(NX + 1):
        x = LUN_X0 + (LUN_X1 - LUN_X0) * i / NX
        y = lun_y(x)
        zg = hall_z_at(y) if y > HSPRING + 1e-6 else HZ0
        P.append([(x, y, HZ0 + (zg - HZ0) * t / NT) for t in range(NT + 1)])
    k.grid(P, "steel", 0.5, face_to=(LUN_C, 0, -60.0), col=VC)
    # cross vault, hall part: columns in z, each running from the bay edge to the groin (both sides)
    for side, xe in ((-1, LUN_X0), (1, LUN_X1)):
        P = []
        for z, yv in south:
            y = HSPRING + yv
            xg = lun_x_at(y, side) if yv > 1e-6 else xe
            P.append([(xe + (xg - xe) * t / NT, y, HZC + z) for t in range(NT + 1)])
        k.grid(P, "steel", 0.5, face_to=(LUN_C, 0, HZC), col=VC)
    # ---- frames: portal sections whose legs are the layout's buttress columns (0.4 x 0.35)
    nodes, segs = isec(0.35, 0.40)
    for x, fy in ((-27.4, 0.0), (-20.6, 0.0), (-17.0, -2.5), (-13.5, HIGH), (-9.9, HIGH)):
        base = fy - (0.3 if STAIR_B < x < STAIR_A else 0.0)
        path = [(x, base, HZ0)] + [(x, HSPRING + y, HZC + z) for z, y in HALL] + [(x, base, HZ1)]
        sweep_closed(path, nodes, segs, (1, 0, 0), (x, 2.0, HZC))


# ============================================================================ PUMP ROOM: the pump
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
    prof = Profile(nodes, segs, smooth=smooth)
    return k.sweep(path, prof, B=out, closed=closed, flip=_area(nodes) > 0, u0=u0, col=col)


def pipe(pts, r, band="pipe_iron", n=8, bend=0.25, caps="steel_dark", col=None):
    return k.pipe(pts, r=r, band=band, n=n, bend=bend, caps=caps, col=col)


def strap(p, r, top_y):
    """Pipe hanger: a strap round the pipe and a rod up to the structure."""
    p = v3(p)
    bx(p[0] - 0.012, p[0] + 0.012, p[1] + r, top_y, p[2] - 0.012, p[2] + 0.012, "steel_bare", skip=("+y", "-y"))
    bx(p[0] - 0.035, p[0] + 0.035, p[1] - r - 0.012, p[1] + r + 0.012, p[2] - r - 0.012, p[2] + r + 0.012, "steel_dark")


def bulkhead_lamp(p, normal, color, power, size=0.6, up=UP, w=0.2, h=0.11, halo=True, light_off=0.12, gain=1.0):
    """Small caged bulkhead lamp: backplate, glass, two guard bars. p = point on the wall."""
    p, nn = v3(p), unit(v3(normal))
    upv = unit(v3(up) - nn * np.dot(v3(up), nn))
    rt = np.cross(upv, nn)
    Bm = np.stack([rt, upv, nn], 1)
    k.box(p + nn * 0.012, (w + 0.06, h + 0.06, 0.024), "steel_dark", basis=Bm, skip=("-z",))
    P = [p + nn * 0.075 + rt * sx * w / 2 * 0.86 + upv * sy * h / 2 * 0.8 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    Q = [p + nn * 0.024 + rt * sx * w / 2 + upv * sy * h / 2 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    col = tuple(c * gain for c in color) + (1.0,)
    k.emit(P + Q, np.zeros((8, 2)), [(0, 1, 2, 3), (4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3)], GLOW, face_to=p + nn * 5.0, col=col)
    for s in (-0.3, 0.3):
        k.box(p + nn * 0.085 + rt * s * w, (0.012, h + 0.05, 0.012), "steel_bare", basis=Bm, skip=("+y", "-y", "-z"))
    k.light(p + nn * light_off, color=color, energy=power, size=0.06)
    if halo:
        k.anchor("halo", p + nn * 0.1, nn, color=list(color), size=size)


PUMP_STOPPED = ALARM


def build_pump():
    c = v3(BX, 0.0, -53.4)
    N = 24
    D, F, B_, O = "steel_dark", "crawl:flange", "steel_bare", "oxblood"
    # ---- drip tray, foot ring, the bolted barrel (two tiers of bone-enamel plating, seams staggered)
    lathe(c, [(1.36, SUMP), (1.36, SUMP + 0.14), (1.31, SUMP + 0.14), (1.31, SUMP + 0.07), (1.2, SUMP + 0.07)], [D, B_, D, {"band": D, "col": (0.5, 0.55, 0.6)}], n=N)
    lathe(c, [(1.2, SUMP + 0.07), (1.2, SUMP + 0.57)], ["crawl:skirt"], n=N, u_span=2.0)
    lathe(c, [(1.2, SUMP + 0.57), (1.33, SUMP + 0.57), (1.33, SUMP + 0.68), (1.22, SUMP + 0.68)], [D, F, D], n=N, u_span=4.0)
    lathe(c, [(1.22, -6.52), (1.22, -5.52)], ["crawl:casing"], n=N, u_span=2.0)
    lathe(c, [(1.22, -5.52), (1.30, -5.52), (1.30, -5.42), (1.22, -5.42)], [D, F, D], n=N, u_span=4.0)
    lathe(c, [(1.22, -5.42), (1.22, -4.42)], ["crawl:casing"], n=N, u_span=2.0, ref=(0, 0, 1))
    # ---- the main joint: two heavy flanges bolted face to face
    lathe(c, [(1.22, -4.42), (1.36, -4.42), (1.36, -4.355), (1.32, -4.355), (1.32, -4.335), (1.36, -4.335), (1.36, -4.27), (1.24, -4.27)],
          [D, F, D, "recess", D, F, D], n=N, u_span=4.0)
    # ---- discharge head: oxblood dome, top flange
    k.lathe(c, [(1.24, -4.27), (1.31, -4.05), (1.31, -3.7), (1.22, -3.42), (1.04, -3.24), (0.8, -3.17)],
            [{"band": O}] * 5, smooth=True, n=N, u_span=1.0)
    lathe(c, [(0.8, -3.17), (0.88, -3.17), (0.88, -3.09), (0.6, -3.09), (0.6, -3.02), (0.5, -3.02)], [D, F, D, B_, D], n=N, u_span=2.0)
    dome = [(1.24, -4.27), (1.31, -4.05), (1.31, -3.7), (1.22, -3.42), (1.04, -3.24), (0.8, -3.17)]
    for i in range(8):                                               # cast stiffening webs up the head
        a = math.pi / 8 + i * math.pi / 4
        rad = v3(math.cos(a), 0, math.sin(a))
        tang = v3(-math.sin(a), 0, math.cos(a))
        path = [c + rad * r + UP * y for r, y in dome]
        sweep_open(path, [(-0.022, -0.01), (-0.022, 0.05), (0.022, 0.05), (0.022, -0.01)], [{"band": O}, {"band": "steel_bare", "col": (0.75, 0.5, 0.45)}, {"band": O}], tang, c + rad * 9 + UP * -3.7)
    # ---- lantern stool: four legs, the shaft and its gland in the open, a brass coupling
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        p = c + v3(math.cos(a) * 0.5, 0, math.sin(a) * 0.5)
        k.box((p[0], -2.86, p[2]), (0.16, 0.34, 0.12), {"*": "rivet_strip"}, basis=yaw_basis(-a + math.pi / 2), skip=("+y", "-y"))
    lathe(c, [(0.26, -3.02), (0.26, -2.94), (0.16, -2.9), (0.16, -2.84)], ["brass", "rib_brass", "brass"], n=10)
    lathe(c, [(0.09, -2.84), (0.09, -2.7)], [B_], n=8)
    lathe(c, [(0.15, -2.8), (0.15, -2.72)], ["rib_brass"], n=8)
    lathe(c, [(0.5, -2.7), (0.66, -2.7), (0.66, -2.62)], [D, F], n=N, u_span=2.0)
    # ---- motor: oxblood, finned, end bells, a cowl on top
    lathe(c, [(0.66, -2.62), (0.71, -2.56)], [D], n=N)
    lathe(c, [(0.71, -2.56), (0.71, -1.86)], ["crawl:fins"], n=N, u_span=1.0)
    k.lathe(c, [(0.71, -1.86), (0.64, -1.76), (0.46, -1.7)], [{"band": O}] * 2, smooth=True, n=N, u_span=1.0)
    lathe(c, [(0.46, -1.7), (0.46, -1.63), (0.0, -1.6)], [D, {"band": D, "col": (0.6, 0.62, 0.66)}], n=12)
    lathe(c + v3(0, -1.6, 0), [(0.05, 0.0), (0.05, 0.05), (0.0, 0.07)], [B_, B_], n=6)        # lifting eye boss
    # blower on the motor's port-front quarter: this is what turns (the fan anchor sits in its mouth).
    # Off the axis and guarded by plain louvre bars, so it never reads as a cross or a roundel over the arch.
    ba = math.radians(-36.0)
    bn = v3(math.sin(ba), 0, math.cos(ba))
    brt = np.cross(UP, bn)
    Bb = np.stack([brt, UP, bn], 1)
    bc = c + v3(0, -2.2, 0) + bn * 0.69
    lathe(bc, [(0.25, 0.0), (0.25, 0.15), (0.21, 0.17), (0.21, 0.06), (0.0, 0.06)], [O, B_, "recess", "recess"], n=12, axis=tuple(bn), ref=UP)
    for yy in (-0.12, -0.04, 0.04, 0.12):
        hw = math.sqrt(0.215 ** 2 - yy ** 2)
        k.box(bc + bn * 0.165 + UP * yy, (hw * 2, 0.018, 0.014), B_, basis=Bb, skip=("+x", "-x", "-z"))
    k.anchor("fan", bc + bn * 0.1, tuple(bn), radius=0.2, rpm=0.0 if PUMP_STOPPED else 190.0, color=[0.55, 0.6, 0.66])
    # terminal box on the motor's starboard quarter, armoured cable down to the starter
    ta = math.radians(40.0)
    tn = v3(math.sin(ta), 0, math.cos(ta))
    tcn = c + v3(0, -2.2, 0) + tn * 0.76
    Bm = np.stack([np.cross(UP, tn), UP, tn], 1)
    k.box(tcn, (0.34, 0.44, 0.12), D, basis=Bm, skip=("-z", "+z"), bevel=0.012)
    rt = np.cross(UP, tn)
    P = [tcn + tn * 0.061 + rt * sx * 0.16 + UP * sy * 0.21 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    tex_quad(P, "crawl:board", 3.0, 3.5, face_to=tcn + tn * 3)
    pipe([tcn - UP * 0.22, tcn - UP * 0.62 + tn * 0.1, (-19.9, -3.2, -52.45), (-19.62, -4.3, -52.5)], 0.03, "hose", n=5, bend=0.12, caps=None)
    # ---- the mains: sea suction in from port, discharge out to starboard, each as thick as a man
    for sx, y, r, band in ((-1, -3.6, 0.28, "pipe_iron"), (1, -3.9, 0.22, "pipe_ivory")):
        x0 = BX + sx * 1.24
        lathe((x0, y, -53.4), [(r + 0.1, 0.0), (r + 0.02, 0.14), (r + 0.02, 0.2)], [O, O], n=12, axis=(sx, 0, 0), smooth=True)
        flange((x0 + sx * 0.23, y, -53.4), (sx, 0, 0), r, t=0.07, lip=0.08, n=12)
    # ---- gauge board at eye height on the barrel's front, on two brackets, with its own hooded lamp
    gz = -53.4 + 1.37
    gy0, gy1, gx0, gx1 = -5.28, -4.53, BX - 0.625, BX + 0.625
    bx(gx0, gx1, gy0, gy1, gz - 0.09, gz, D, skip=("+z",), bevel=0.0)
    tex_quad([(gx0, gy0, gz), (gx1, gy0, gz), (gx1, gy1, gz), (gx0, gy1, gz)], "crawl:board", 0.0, 1.25, face_to=(BX, -4.9, 0))
    for x in (gx0 + 0.2, gx1 - 0.2):
        bx(x - 0.03, x + 0.03, gy0 + 0.1, gy1 - 0.1, -53.4 + 1.2, gz - 0.09, D, skip=("+z", "-z"))
    bx(gx0 + 0.15, gx1 - 0.15, gy1 + 0.02, gy1 + 0.06, gz - 0.08, gz + 0.1, D)                      # lamp hood
    bx(gx0 + 0.02, gx1 - 0.02, gy1 + 0.06, gy1 + 0.25, gz - 0.06, gz + 0.012, {"+z": "night", "*": D}, skip=("-z",))  # name board (proud of the main flange)
    decal("crawl:ballast_pump_2", (BX, gy1 + 0.155, gz + 0.012), (0, 0, 1), w=1.08)
    glow_quad((gx0 + 0.25, gy1 + 0.018, gz + 0.02), (gx1 - 0.25, gy1 + 0.018, gz + 0.02), (gx1 - 0.25, gy1 + 0.018, gz + 0.08), (gx0 + 0.25, gy1 + 0.018, gz + 0.08),
              WARM, (BX, -9, gz + 0.05), 0.9)
    k.light((BX, gy1 - 0.02, gz + 0.16), color=(1.0, 0.7, 0.42), energy=14.0, size=0.3)
    # gauge lines: three small-bore brass tubes from the board down to their tappings on the barrel
    for gx, yt, side in ((gx0 + 0.21, -5.62, -1), (BX, -5.8, 0), (gx1 - 0.21, -5.62, 1)):
        pipe([(gx, gy0 + 0.01, gz - 0.05), (gx, yt + 0.06, gz - 0.05), (gx + side * 0.05, yt, gz - 0.09), (gx + side * 0.05, yt, gz - 0.16)], 0.011, "pipe_brass", n=4, bend=0.04, caps=None)
        lathe((gx + side * 0.05, yt, gz - 0.13), [(0.022, 0.0), (0.022, 0.03)], ["brass"], n=6, axis=(0, 0, 1))
    # status lamps on the board (the six in the bottom row of the texture)
    lamp_y = gy0 + 0.75 * (1.0 - 518.0 / 562.0) + 0.045
    for i, (u, colr, per) in enumerate(((0.156, [1.0, 0.7, 0.2], 2.6), (0.375, [1.0, 0.7, 0.2], 0.0), (0.484, [1.0, 0.25, 0.15], 1.1), (0.594, [0.3, 1.0, 0.75], 3.7))):
        if per <= 0.0:
            continue
        cc = [1.0, 0.15, 0.08] if ALARM else colr
        k.anchor("blink", (gx0 + u, lamp_y, gz + 0.012), (0, 0, 1), color=cc, size=0.07, period=0.5 if ALARM else per, duty=0.5, phase=0.17 * i)
    # sight glasses either side of the board: amber when the pump runs, red under the alarm
    for sx in (-1, 1):
        a = math.radians(48.0)
        p = c + v3(sx * math.sin(a) * 1.25, 0, math.cos(a) * 1.25)
        for yy in (-5.36, -4.62):
            lathe((p[0], yy, p[2]), [(0.035, -0.04), (0.035, 0.04)], ["brass"], n=6)
        glow_box((p[0], -4.99, p[2]), (0.028, 0.66, 0.028), SHIP_AMBER, 0.75, skip=("+y", "-y"))
    k.light((BX - 1.05, -4.99, -52.3), color=RED if ALARM else AMBER, energy=4.0, size=0.2)
    k.light((BX + 1.05, -4.99, -52.3), color=RED if ALARM else AMBER, energy=4.0, size=0.2)
    # inspection lamp inside the lantern (the shaft turns in its light) and the gland that weeps
    glow_box((BX, -2.78, -53.4 - 0.3), (0.2, 0.05, 0.04), SHIP_AMBER, 0.8)
    k.light((BX, -2.82, -53.25), color=RED if ALARM else AMBER, energy=8.0, size=0.1)
    if not PUMP_STOPPED:
        k.anchor("steam", (BX + 0.18, -2.9, -53.2), (0.5, 0.6, 0.6), length=0.7, period=5.5, color=[0.8, 0.86, 0.95], opacity=0.35)
    k.anchor("drip", (BX - 0.9, SUMP + 0.9, -52.55), (0, -1, 0), fall=0.8, period=2.3)
    # a wiping rag left over the front rail
    R_ = np.zeros((5, 4, 3))
    for i, (dz, dy) in enumerate(((-0.05, -0.2), (-0.038, -0.07), (0.0, 0.036), (0.04, -0.06), (0.05, -0.26))):
        for c_ in range(4):
            xx = -20.42 + 0.085 * c_ + 0.012 * math.sin(i * 1.7 + c_)
            R_[i, c_] = (xx, FL + 1.05 + dy + (0.02 * math.cos(c_ * 2.1) if i in (0, 4) else 0.0), -51.8 + dz + 0.006 * math.sin(c_ * 2.3 + i))
    cloth_grid(R_, None, tint=(0.95, 0.82, 0.7), face_to=(-20.3, FL + 1.6, -51.8))
    # ---- priming pump in the sump's forward port corner (the layout's "motor")
    mc = v3(-22.4, -6.78, -52.42)
    lathe(mc, [(0.2, -0.32), (0.23, -0.28), (0.23, 0.18), (0.18, 0.24), (0.0, 0.26)], [D, {"band": "crawl:fins", "v": (0.25, 0.75)}, O, O], n=10, axis=(1, 0, 0))
    lathe(mc + v3(-0.42, 0, 0), [(0.0, -0.08), (0.26, -0.08), (0.26, 0.08), (0.2, 0.1)], [D, F, D], n=10, axis=(1, 0, 0))
    bx(-22.95, -21.95, SUMP, SUMP + 0.14, -52.72, -52.12, D, skip=("-y",), bevel=0.015)
    pipe([(-22.82, -6.78, -52.42), (-22.82, -6.78, -53.0), (-22.2, -6.78, -53.0)], 0.07, "pipe_brass", n=6, bend=0.1)
    # ---- hand rail round the sump (the layout's rails collide): posts, brass top rail, toe board
    for si, (a, b) in enumerate((((-23.0, -54.95), (-23.0, -51.8)), ((-23.0, -51.8), (-19.0, -51.8)), ((-19.0, -51.8), (-19.0, -54.95)))):
        pa, pb = v3(a[0], FL, a[1]), v3(b[0], FL, b[1])
        L = float(np.linalg.norm(pb - pa))
        n = int(round(L / 1.05)) + 1
        for i in range(n):
            p = pa + (pb - pa) * i / (n - 1)
            if i == 0 and si > 0:
                continue                                              # the corner post belongs to the run before
            pipe([p, p + UP * 1.05], 0.026, "pipe_iron", n=5, caps=None)
            lathe(p, [(0.06, 0.0), (0.06, 0.03), (0.03, 0.05)], [D, B_], n=6)
        pipe([pa + UP * 1.05, pb + UP * 1.05], 0.032, "pipe_brass", n=6)
        pipe([pa + UP * 0.55, pb + UP * 0.55], 0.018, "pipe_iron", n=5, caps=None)
        out = unit((pa + pb) / 2 - v3(BX, FL, -53.4)) * 0.0
        d = unit(pb - pa)
        nrm = np.cross(UP, d)
        for sg in (-1.0, 1.0):
            k.quad(pa + nrm * sg * 0.012 + UP * 0.02, pb + nrm * sg * 0.012 + UP * 0.02, pb + nrm * sg * 0.012 + UP * 0.145, pa + nrm * sg * 0.012 + UP * 0.145,
                   "crawl:hazard_y", face_to=(pa + pb) / 2 + nrm * sg * 3 + UP * 0.08)
        k.quad(pa - nrm * 0.012 + UP * 0.145, pb - nrm * 0.012 + UP * 0.145, pb + nrm * 0.012 + UP * 0.145, pa + nrm * 0.012 + UP * 0.145, B_, face_to=(pa + pb) / 2 + UP * 3)


def lancet(xc):
    """Louvred vent in the bay's gable: slats, a cold lamp trunk behind them."""
    hw, sill, spring = 0.38, -2.25, -1.45
    arch = [(xc + x, spring + y) for x, y in arch_pts(2 * hw, 0.75, 6)]
    outline = [(xc - hw, sill)] + arch + [(xc + hw, sill)]
    col = tuple(c_ * 0.55 for c_ in SHIP_COLD) + (1.0,)
    fan_on(BACK_W, outline + [outline[0]], (xc, spring - 0.3), GLOW, d=0.012, col=col)     # closed: no notch at the sill
    sweep_on([BACK_W.P(a, y, 0.0) for a, y in outline + [outline[0]]], [(0.0, -0.06), (0.11, -0.06), (0.11, 0.0), (0.0, 0.0)],
             [{"band": "steel_dark"}, {"band": "rib_steel", "v": (0.3, 0.7)}, {"band": "steel_dark"}], BACK_W.n, BACK_W.P(xc, sill - 50.0, 0.0))

    def half_w(y):
        if y <= spring:
            return hw
        right = arch[len(arch) // 2:]
        for (xa, ya), (xb, yb) in zip(right[:-1], right[1:]):
            if yb - 1e-9 <= y <= ya + 1e-9:
                return (xa + (xb - xa) * (ya - y) / max(ya - yb, 1e-9)) - xc
        return 0.0
    y = sill + 0.07
    while y < spring + 0.7:
        w = half_w(y) - 0.01
        if w > 0.05:
            k.quad(BACK_W.P(xc - w, y + 0.05, 0.02), BACK_W.P(xc + w, y + 0.05, 0.02), BACK_W.P(xc + w, y - 0.035, 0.1), BACK_W.P(xc - w, y - 0.035, 0.1),
                   "steel_dark", face_to=BACK_W.P(xc, y - 3.0, 3.0), col=(0.22, 0.24, 0.28, 1.0))    # dark against the lit trunk: a louvre is a silhouette
            k.quad(BACK_W.P(xc - w, y - 0.035, 0.1), BACK_W.P(xc + w, y - 0.035, 0.1), BACK_W.P(xc + w, y - 0.02, 0.1), BACK_W.P(xc - w, y - 0.02, 0.1),
                   "steel_bare", face_to=BACK_W.P(xc, y, 3.0), col=(0.4, 0.44, 0.5, 1.0))
        y += 0.115
    lc = (1.0, 0.14, 0.07) if ALARM else (0.74, 0.86, 1.0)
    k.light(BACK_W.P(xc, -1.55, 0.3), color=lc, energy=330.0 if not ALARM else 130.0, kind="area", size=0.7, direction=(0.0, -0.55, 1.0), spot=150.0)
    k.anchor("halo", BACK_W.P(xc, -1.5, 0.14), (0, 0, 1), color=list(SHIP_COLD), size=1.5, energy=0.6)
    k.anchor("shaft", BACK_W.P(xc, -1.5, 0.12), (-0.12 * np.sign(xc - BX), -0.62, 1.0), length=4.6, w0=0.7, w1=1.6, color=list(SHIP_COLD), strength=0.11)


def build_pump_room():
    D, F, B_ = "steel_dark", "crawl:flange", "steel_bare"
    lancet(BX - 1.78)
    lancet(BX + 1.78)
    # ---- teal lamps down in the sump (they light the barrel's foot from below), the door lamp's own light
    for fr_x, nx in ((-23.0, 1.0), (-19.0, -1.0)):
        bulkhead_lamp((fr_x + nx * 0.02, -6.82, -52.5), (nx, 0, 0), SHIP_TEAL, 20.0 if not ALARM else 12.0, size=0.6, light_off=0.2)
    k.light((BX, FL + 4.245, PZ1 - 0.35), color=(1.0, 0.82, 0.6), energy=130.0, size=0.3)
    # ---- hoist rail under the ridge, trolley and chain block parked over the motor
    bx(BX - 0.07, BX + 0.07, 0.36, 0.52, PZ0, PZ1 - 0.12, {"+x": "rivet_strip", "-x": "rivet_strip", "-y": "steel_bare"}, skip=("+y", "+z", "-z"))
    bx(BX - 0.16, BX + 0.16, 0.2, 0.4, -53.62, -53.18, "oxblood", bevel=0.02)
    pipe([(BX, 0.2, -53.4), (BX, -0.72, -53.4)], 0.022, "chain", n=5, caps=None)
    pipe([(BX + 0.1, 0.2, -53.4), (BX + 0.1, -0.2, -53.4), (BX + 0.34, -1.2, -53.2)], 0.014, "chain", n=4, caps=None, bend=0.2)
    lathe((BX, -0.92, -53.4), [(0.0, 0.0), (0.07, 0.04), (0.09, 0.14), (0.05, 0.2), (0.0, 0.2)], [B_, "oxblood", B_, B_], n=8)
    pipe([(BX, -0.92, -53.4), (BX, -1.02, -53.4), (BX + 0.07, -1.09, -53.4), (BX + 0.06, -1.0, -53.4)], 0.016, "steel_bare", n=4, bend=0.04, caps=None)
    # ---- the mains across the aisles
    pipe([(BX - 1.47, -3.6, -53.4), (PX0 + 0.02, -3.6, -53.4)], 0.28, "pipe_iron", n=12, caps=None)
    flange((PX0 + 0.08, -3.6, -53.4), (1, 0, 0), 0.28, t=0.06, lip=0.09, n=12)
    flange((-24.9, -3.6, -53.4), (1, 0, 0), 0.28, t=0.12, lip=0.07, n=12)
    strap((-25.9, -3.6, -53.4), 0.28, ACEIL)
    pipe([(BX + 1.47, -3.9, -53.4), (-15.38, -3.9, -53.4), (-15.38, -3.9, -54.42)], 0.22, "pipe_ivory", n=10, bend=0.42, caps=None)
    flange((-15.38, -3.9, -54.4), (0, 0, 1), 0.22, t=0.06, lip=0.07)
    strap((-16.5, -3.9, -53.4), 0.22, ACEIL)
    # discharge valve over the starboard aisle with its spindle down to a deck stand
    vx = -17.35
    lathe((vx, -3.9, -53.4), [(0.3, -0.16), (0.3, 0.16)], ["oxblood"], n=10, axis=(1, 0, 0))
    for sx in (-1, 1):
        flange((vx + sx * 0.19, -3.9, -53.4), (1, 0, 0), 0.22, t=0.06, lip=0.13)
    lathe((vx, -3.9, -53.4), [(0.14, -0.3), (0.14, -0.5), (0.2, -0.5), (0.2, -0.56), (0.05, -0.56)], ["oxblood", D, F, D], n=8)
    pipe([(vx, -4.46, -53.4), (vx, -4.98, -53.4)], 0.022, "steel_bare", n=5, caps=None)
    lathe((vx, FL, -53.4), [(0.16, 0.0), (0.16, 0.03), (0.07, 0.08), (0.055, 0.86), (0.09, 0.9), (0.09, 0.98), (0.03, 1.0)], [B_, D, "oxblood", D, "rib_brass", D], n=8)
    hand_wheel((vx, -4.96, -53.4), UP, r=0.21, band="oxblood")
    # somebody's watch jacket left over that wheel (the crew's own life): you pass it going down the aisle
    jacket((vx, -4.945, -53.4), (0.45, 0.0, 1.0))
    # branch lines on the back bulkhead
    pipe([(PX0 + 0.02, -3.55, -54.75), (-24.62, -3.55, -54.75), (-24.62, -3.57, -53.66)], 0.16, "pipe_iron", n=8, bend=0.3, caps=None)
    collar((PX0, -3.55, -54.75), (1, 0, 0), 0.16)
    pipe([(-17.72, -3.55, PZ0 + 0.02), (-17.72, -3.55, -54.75), (-15.55, -3.55, -54.75)], 0.16, "pipe_iron", n=8, bend=0.2, caps=None)
    collar((-17.72, -3.55, PZ0), (0, 0, 1), 0.16)
    pipe([(PX0 + 0.02, -3.15, -54.82), (-25.3, -3.15, -54.82), (-25.3, -3.15, -53.7), (-25.3, -3.34, -53.4)], 0.045, "pipe_brass", n=6, bend=0.12, caps=None)
    # gauge on the suction main where the brass line taps in
    lathe((-25.3, -3.3, -53.4 + 0.3), [(0.1, 0.0), (0.1, 0.05), (0.0, 0.05)], ["brass", {"band": "enamel", "col": (0.9, 0.9, 0.85)}], n=10, axis=(0, 0, 1))
    # risers in the corners
    pipe([(-15.3, FL, -54.7), (-15.3, ACEIL, -54.7)], 0.2, "pipe_ivory", n=10, caps=None)
    flange((-15.3, -5.2, -54.7), UP, 0.2, t=0.07, lip=0.07)
    flange((-15.3, -3.0, -54.7), UP, 0.2, t=0.07, lip=0.07)
    pipe([(-15.3, FL, -49.4), (-15.3, ACEIL, -49.4)], 0.14, "pipe_iron", n=8, caps=None)
    pipe([(-26.7, FL, -49.35), (-26.7, ACEIL, -49.35)], 0.14, "pipe_iron", n=8, caps=None)
    flange((-26.7, -4.4, -49.35), UP, 0.14, t=0.06, lip=0.06)
    flange((-15.3, -3.4, -49.4), UP, 0.14, t=0.06, lip=0.06)
    # two lines along the starboard side, through the valve cabinet
    pipe([(-15.3, -4.6, -49.55), (-15.25, -4.6, -49.9), (-15.25, -4.6, -54.2), (-15.3, -4.6, -54.52)], 0.12, "pipe_iron", n=8, bend=0.15, caps=None)
    pipe([(-15.3, -4.2, -49.55), (-15.22, -4.2, -49.8), (-15.22, -4.2, -54.3), (-15.3, -4.2, -54.52)], 0.07, "pipe_brass", n=6, bend=0.12, caps=None)
    for z in (-50.0, -53.0, -54.0):
        bx(PX1 - 0.08, PX1, -4.76, -4.08, z - 0.025, z + 0.025, D, skip=("+x",))
    # ---- cable trays under the aisle ceilings
    for xc, fallen in ((-26.2, False), (-15.9, ALARM)):
        z0, z1 = PZ0 + 0.1, PZ1 - 0.1
        if fallen:
            z0 = -50.1                                              # the after part has come down (see build_alarm)
        cable_tray(v3(xc, -2.98, (z0 + z1) / 2), z1 - z0, np.eye(3))
        for z in (-50.6, -53.4):
            if z0 < z < z1:
                for sx in (-0.33, 0.33):
                    bx(xc + sx - 0.012, xc + sx + 0.012, -2.98, ACEIL - 0.2, z - 0.012, z + 0.012, B_, skip=("+y", "-y"))
    # ---- valve cabinet on the starboard side (collides: 1.0 x 2.0 x 1.8)
    cx0, cz0, cz1, cy1 = -16.0, -52.3, -50.5, -4.0
    cab = Fr((cx0, 0, 0), (0, 0, 1), (-1, 0, 0))
    bx(cx0, PX1, FL, cy1, cz0, cz1, {"+y": "steel_dark", "+z": "strake", "-z": "strake"}, skip=("-y", "+x", "-x"))
    course(cab, cz0, cz1, cy1 - 0.12, cy1, "rivet_strip", us=1.0)
    course(cab, cz0, cz1, FL, FL + 0.12, "steel_dark")
    for a0, a1 in ((cz0, cz0 + 0.1), (cz1 - 0.1, cz1)):
        course(cab, a0, a1, FL + 0.12, cy1 - 0.12, "steel")
    # upper part: the tag board and a junction box cover
    y0, y1 = cy1 - 0.12 - 0.75, cy1 - 0.12
    P = lambda a, y, d=0.0: cab.P(a, y, d)
    tex_quad([P(cz0 + 0.1, y0), P(cz0 + 1.1, y0), P(cz0 + 1.1, y1), P(cz0 + 0.1, y1)], "crawl:board", 2.0, 3.0, face_to=P(-51.4, -4.5, 3))
    tex_quad([P(cz0 + 1.1, y0), P(cz0 + 1.6, y0), P(cz0 + 1.6, y1), P(cz0 + 1.1, y1)], "crawl:board", 3.5, 4.0, face_to=P(-51.4, -4.5, 3))
    # lower part: an open bay with three valves on stubs, their wheels out in the aisle's edge
    ly0, ly1 = FL + 0.12, y0
    for a0, a1, to in ((cz0 + 0.1, cz1 - 0.1, None),):
        k.quad(P(a0, ly0, -0.3), P(a1, ly0, -0.3), P(a1, ly1, -0.3), P(a0, ly1, -0.3), {"mat": "hull", "vs": 0.5, "col": DARK}, face_to=P(-51.4, -5.2, 3))
        k.quad(P(a0, ly0, 0.0), P(a1, ly0, 0.0), P(a1, ly0, -0.3), P(a0, ly0, -0.3), D, face_to=P(-51.4, -4, -0.15))
        k.quad(P(a0, ly1, 0.0), P(a1, ly1, 0.0), P(a1, ly1, -0.3), P(a0, ly1, -0.3), D, face_to=P(-51.4, -9, -0.15))
        k.quad(P(a0, ly0, 0.0), P(a0, ly0, -0.3), P(a0, ly1, -0.3), P(a0, ly1, 0.0), D, face_to=P(-51.4, -5.2, -0.15))
        k.quad(P(a1, ly0, 0.0), P(a1, ly0, -0.3), P(a1, ly1, -0.3), P(a1, ly1, 0.0), D, face_to=P(-51.4, -5.2, -0.15))
    for i, (a, band) in enumerate(((-51.95, "oxblood"), (-51.4, "pipe_brass"), (-50.85, "oxblood"))):
        yv = -5.25 if i != 1 else -5.05
        pipe([P(a, ly0, -0.2), P(a, ly1, -0.2)], 0.06, "pipe_iron" if i != 1 else "pipe_ivory", n=6, caps=None)
        lathe(P(a, yv, -0.2), [(0.1, -0.1), (0.1, 0.1)], [band if band == "oxblood" else "brass"], n=8)
        pipe([P(a, yv, -0.2), P(a, yv, 0.06)], 0.02, B_, n=5, caps=None)
        hand_wheel(P(a, yv, 0.07), cab.n, r=0.15, band=band)
    # hose reel on the cabinet's forward end, hose trailing to the deck
    rc = v3(-15.5, -5.0, cz1)
    lathe(rc, [(0.1, 0.0), (0.34, 0.0), (0.34, 0.025), (0.24, 0.025), (0.24, 0.17), (0.34, 0.17), (0.34, 0.195), (0.1, 0.195)], [D, "oxblood", D, "hose", D, "oxblood", D], n=12, axis=(0, 0, 1))
    lathe(rc + v3(0, 0, 0.195), [(0.1, 0.0), (0.06, 0.03), (0.0, 0.03)], [B_, B_], n=8, axis=(0, 0, 1))
    pipe([(-15.5 - 0.24, -5.02, cz1 + 0.1), (-15.76, -5.6, cz1 + 0.11), (-15.72, -5.95, cz1 + 0.2), (-15.9, -5.97, cz1 + 0.55)], 0.03, "hose", n=5, bend=0.12)
    lathe((-15.9, -5.97, cz1 + 0.55), [(0.03, 0.0), (0.035, 0.08), (0.02, 0.14)], ["brass", "brass"], n=6, axis=(-0.3, 0.0, 1))
    # small cold lamp over the cabinet so the starboard aisle is dim, not black
    bulkhead_lamp((-16.85, ACEIL - 0.2, -50.6), (0, -1, 0), SHIP_COLD, 50.0 if not ALARM else 26.0, size=0.7, up=(1, 0, 0))
    # a small caged pendant by the discharge valve: it finds the wheel and the jacket left on it
    pendant(-16.9, -52.45, ACEIL, -3.5, SHIP_COLD, 80.0 if not ALARM else 36.0, scale=0.55)
    # ---- the conduit mouth: bolted frame, lamp, its first rib shows inside
    mz0, mz1, my1 = MOUTH[0], MOUTH[1], MOUTH[3]
    for z0, z1 in ((mz0 - 0.14, mz0), (mz1, mz1 + 0.14)):
        bx(PX0, PX0 + 0.06, FL, my1 + 0.14, z0, z1, {"+x": "rivet_strip", "*": "steel_dark"}, skip=("-x", "-y"))
    bx(PX0, PX0 + 0.06, my1, my1 + 0.14, mz0, mz1, {"+x": "rivet_strip", "*": "steel_dark"}, skip=("-x", "+z", "-z"))
    bulkhead_lamp(PORT_W.P(-52.0, my1 + 0.3, 0.03), PORT_W.n, WARM, 40.0, size=0.8, w=0.26)
    # ---- the work light: a tripod flood by the after bulkhead, aimed across the deck in front of the mouth
    work_light(v3(-25.7, FL, -54.0), 0.6)
    # ---- drip tray and bucket under the weeping flange on the suction main
    bx(-25.2, -24.6, FL, FL + 0.06, -53.7, -53.1, {"+y": {"band": "steel_dark", "col": (0.5, 0.56, 0.6)}, "*": "steel_bare"}, skip=("-y",))
    k.anchor("drip", (-24.9, -3.9, -53.4), (0, -1, 0), fall=2.04, period=3.4)
    # ---- tool box and a mug by the work light
    tb = v3(-26.45, FL, -53.2)
    Bm = yaw_basis(0.35)
    k.box(tb + UP * 0.12, (0.52, 0.24, 0.24), {"*": "oxblood", "+y": "steel_dark"}, basis=Bm, skip=("-y",), bevel=0.012)
    k.box(tb + UP * 0.25, (0.2, 0.02, 0.03), "brass", basis=Bm, skip=("-y",))
    lathe(tb + Bm @ v3(0.16, 0.24, 0.02), [(0.04, 0.0), (0.042, 0.09), (0.036, 0.09), (0.034, 0.012), (0.0, 0.012)], ["enamel", "steel_bare", {"band": "recess"}, {"band": "recess"}], n=8)
    k.box(tb + Bm @ v3(0.215, 0.29, 0.02), (0.03, 0.05, 0.012), "enamel", basis=Bm)


def cable_tray(c, length, Bm):
    """Ladder tray with its cables (local: length along z, 0.7 wide)."""
    c = v3(c)
    Bm = np.asarray(Bm, np.float64)
    T = lambda x, y, z: c + Bm @ v3(x, y, z)
    L = length / 2
    k.box(c, (0.7, 0.012, length), {"-y": {"band": "vent", "us": 1.0}, "+y": "steel_dark"}, basis=Bm, skip=("+x", "-x", "+z", "-z"))
    for sx in (-0.35, 0.35):
        k.box(T(sx, 0.03, 0), (0.014, 0.07, length), "steel_bare", basis=Bm, skip=("+z", "-z"))
    for x, r, band in ((-0.24, 0.04, "hose"), (-0.13, 0.03, "hose"), (-0.02, 0.045, "hose"), (0.12, 0.035, "pipe_brass"), (0.24, 0.03, "hose")):
        k.pipe([T(x, 0.006 + r, -L), T(x, 0.006 + r, L)], r=r, band=band, n=5, caps="steel_dark")


def cloth_grid(P, shade=None, tint=(1.0, 1.0, 1.0), band="crawl:cloth", face_to=None):
    """A smooth cloth surface from a (rows, cols, 3) grid. The band's U runs down the rows (it tiles),
    its height spans the columns. shade (rows, cols) darkens the valleys of the folds."""
    P = np.asarray(P, np.float64)
    R, C = P.shape[:2]
    v0, v1 = k.band_v(band)
    dv = np.concatenate([[0.0], np.cumsum(np.linalg.norm(P[1:, C // 2] - P[:-1, C // 2], axis=1))])
    UV = np.zeros((R, C, 2))
    for c in range(C):
        UV[:, c, 0] = dv / k.u_m
        UV[:, c, 1] = v0 + (v1 - v0) * (0.04 + 0.92 * c / (C - 1))
    col = np.ones((R, C, 4))
    sh = np.ones((R, C)) if shade is None else np.asarray(shade)
    for i in range(3):
        col[:, :, i] = tint[i] * sh
    faces = [(r * C + c, r * C + c + 1, (r + 1) * C + c + 1, (r + 1) * C + c) for r in range(R - 1) for c in range(C - 1)]
    k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), faces, k._band_mat(band), col=col.reshape(-1, 4), face_to=face_to)


def jacket(o, n):
    """A watch jacket left over a horizontal valve wheel: collar on the wheel (o = the wheel's top centre),
    the open front hanging down the side n. Navy cloth, oxblood facings, brass buttons."""
    o, n = v3(o), unit(v3(n))
    rt = np.cross(UP, n)
    out = [0.02, 0.13, 0.225, 0.262, 0.268, 0.258, 0.25, 0.246, 0.252]
    yy = [0.034, 0.038, 0.022, -0.07, -0.21, -0.37, -0.52, -0.66, -0.76]
    hw = [0.10, 0.15, 0.205, 0.238, 0.24, 0.236, 0.236, 0.242, 0.252]
    gap = [0.05, 0.055, 0.05, 0.03, 0.014, 0.016, 0.02, 0.026, 0.034]
    R, C = len(out), 5

    def pt(i, x):
        """Point of row i at sideways offset x (metres)."""
        ax = abs(x)
        o_ = out[i] - 0.85 * x * x                                     # the body curves round
        y_ = yy[i]
        if i <= 3:                                                    # the yoke slopes off the round wheel
            y_ -= 0.3 * max(0.0, ax - 0.1) * (1.0 if i < 3 else 0.5)
            o_ -= 0.25 * max(0.0, ax - 0.1)
        fold = 0.0
        if i >= 3:
            amp = 0.007 * (i - 2)
            fold = amp * math.cos(x * 34.0 + 0.6 * i) + 0.5 * amp * math.cos(x * 61.0 + 1.3)
        if i == R - 1:
            y_ += 0.012 * math.cos(x * 40.0)
        return o + rt * x + UP * y_ + n * (o_ + fold), fold

    for sx in (-1.0, 1.0):                                             # the two fronts
        P = np.zeros((R, C, 3))
        S = np.ones((R, C))
        for i in range(R):
            for c in range(C):
                x = sx * (gap[i] + (hw[i] - gap[i]) * c / (C - 1))
                P[i, c], f = pt(i, x)
                S[i, c] = 0.9 + (9.0 * f if i >= 3 else 0.0) + (0.1 if i < 3 else 0.0)
        cloth_grid(P, np.clip(S, 0.55, 1.0), face_to=o + n * 3 + UP * 0.3)
        # the facing down the front edge and round the neck: oxblood
        E = np.zeros((R, 2, 3))
        for i in range(R):
            w_ = 0.05 if i < 3 else 0.034
            a_, _ = pt(i, sx * gap[i])
            b_, _ = pt(i, sx * (gap[i] + w_))
            E[i, 0], E[i, 1] = a_ + n * 0.006 + UP * (0.004 if i < 3 else 0.0), b_ + n * 0.006 + UP * (0.004 if i < 3 else 0.0)
        cloth_grid(E, None, tint=(0.95, 0.36, 0.3), face_to=o + n * 3 + UP * 0.3)
        # sleeve: hangs from the shoulder, a slack bend at the elbow, oxblood cuff
        sh_, _ = pt(3, sx * hw[3])
        el = sh_ + rt * sx * 0.035 - UP * 0.3 - n * 0.035
        cu = sh_ + rt * sx * (0.05 if sx > 0 else 0.015) - UP * (0.6 if sx > 0 else 0.56) + n * (0.0 if sx > 0 else 0.03)
        k.pipe([sh_ + UP * 0.03 - n * 0.03, sh_ - UP * 0.06 - n * 0.04 + rt * sx * 0.02, el, cu], r=0.05, band="crawl:cloth", n=6, bend=0.1, caps="recess")
        d_ = unit(cu - el)
        lathe(cu - d_ * 0.07, [(0.054, 0.0), (0.054, 0.072)], [{"band": "crawl:cloth", "col": (0.95, 0.36, 0.3)}], n=6, axis=tuple(d_))
    # the lining seen in the opening
    L = np.zeros((R - 2, 2, 3))
    for j, i in enumerate(range(2, R)):
        for c, sx in enumerate((-1.0, 1.0)):
            q, _ = pt(i, sx * (gap[i] + 0.02))
            L[j, c] = q - n * 0.022
    cloth_grid(L, None, tint=(0.4, 0.16, 0.14), face_to=o + n * 3)
    for i in (4, 5, 6, 7):                                             # buttons
        q, _ = pt(i, gap[i] + 0.02)
        lathe(q + n * 0.008 - UP * 0.03, [(0.013, 0.0), (0.009, 0.006), (0.0, 0.007)], ["brass", "brass"], n=6, axis=tuple(n))


def work_light(base, yaw):
    """Tripod flood: the layout's work light (its glint sits on the lens)."""
    base = v3(base)
    Bm = yaw_basis(yaw)
    fwd = Bm @ v3(0, 0, 1)
    top = base + UP * 1.72
    for i in range(3):
        a = yaw + math.pi / 2 + i * 2 * math.pi / 3
        foot = base + v3(math.cos(a) * 0.45, 0.0, math.sin(a) * 0.45)
        pipe([foot, base + UP * 0.95], 0.02, "steel_bare", n=5, caps=None)
        lathe(foot, [(0.035, 0.0), (0.035, 0.02), (0.0, 0.02)], ["rubber", "rubber"], n=5)
    pipe([base + UP * 0.6, top], 0.026, "pipe_iron", n=6, caps=None)
    lathe(base + UP * 0.95, [(0.05, -0.04), (0.05, 0.04)], ["steel_dark"], n=6)
    hc = base + v3(0.05, 1.85, 0.08)
    # yoke and the lamp head: a deep flood housing with a hazard-yellow rim and guard bars
    for sx in (-0.27, 0.27):
        k.box(hc + Bm @ v3(sx, -0.06, 0), (0.016, 0.3, 0.04), "steel_bare", basis=Bm)
    k.box(top + UP * 0.0, (0.56, 0.02, 0.04), "steel_bare", basis=Bm)
    k.box(hc + Bm @ v3(0, 0, -0.03), (0.5, 0.32, 0.16), {"*": "steel_dark", "+z": "recess"}, basis=Bm, bevel=0.015)
    for (sz, h, off) in (((0.5, 0.035, 0.03), 0.0, 0.1425), ((0.5, 0.035, 0.03), 0.0, -0.1425)):
        k.box(hc + Bm @ v3(0, off, 0.055), sz, "crawl:hazard_y", basis=Bm)
    for sx in (-0.2325, 0.2325):
        k.box(hc + Bm @ v3(sx, 0, 0.055), (0.035, 0.25, 0.03), "crawl:hazard_y", basis=Bm)
    P = [hc + Bm @ v3(sx * 0.215, sy * 0.125, 0.056) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    glow_quad(P[0], P[1], P[2], P[3], WARM, hc + fwd * 3, 1.0)
    for sx in (-0.08, 0.08):
        k.box(hc + Bm @ v3(sx, 0, 0.075), (0.01, 0.26, 0.01), "steel_bare", basis=Bm, skip=("+y", "-y"))
    for i in range(5):                                                  # cooling fins on the back
        k.box(hc + Bm @ v3(-0.16 + 0.08 * i, 0, -0.13), (0.012, 0.24, 0.05), "steel_dark", basis=Bm, skip=("+z",))
    # its cable: down the post, across the deck to a socket on the after bulkhead
    pipe([hc + Bm @ v3(0.0, -0.12, -0.11), base + v3(-0.04, 1.2, -0.06), base + v3(-0.05, 0.08, -0.12), base + v3(-0.3, 0.025, -0.5), (base[0] + 0.1, FL + 0.025, PZ0 + 0.2),
          (base[0] + 0.12, FL + 0.5, PZ0 + 0.06)], 0.018, "hose", n=5, bend=0.12, caps=None)
    bx(base[0] + 0.02, base[0] + 0.22, FL + 0.46, FL + 0.7, PZ0, PZ0 + 0.07, {"+z": {"band": "crawl:board", "v": (0.0, 1.0)}, "*": "steel_dark"}, skip=("-z",))
    aim = unit(fwd + v3(0, -0.32, 0))
    k.light(hc + fwd * 0.22, color=(1.0, 0.58, 0.26), energy=600.0, size=0.25, kind="spot", direction=aim, spot=125.0, blend=0.6)
    k.anchor("halo", hc + fwd * 0.12, fwd, color=list(WARM), size=1.2)
    k.anchor("lamp", hc + fwd * 0.9 + UP * 0.05, color=[1.0, 0.62, 0.3], energy=1.3, range=8.5)


# ============================================================================ CONDUIT 3: dressing
def tube_lamp(p_shell, normal, color=None, power=36.0, up=UP, halo=0.45):
    """Service lamp in a conduit bay: a stand-off block on the set-back panel so the glass just
    shows past the ribs (1.5 cm inside the clear section: within the 3 cm allowed)."""
    p, nn = v3(p_shell), unit(v3(normal))
    upv = unit(v3(up) - nn * np.dot(v3(up), nn))
    Bm = np.stack([np.cross(upv, nn), upv, nn], 1)
    k.box(p + nn * 0.035, (0.2, 0.12, 0.07), "steel_dark", basis=Bm, skip=("-z",))
    col = color or SHIP_WARM
    bulkhead_lamp(p + nn * 0.07, nn, col, power * (0.6 if ALARM and color is None else 1.0), size=halo, up=up, w=0.13, h=0.065, light_off=0.13, gain=0.9)


def sag(a, b, n, drop=0.035):
    """Points of a cable from a to b that droops a little between n clips."""
    a, b = v3(a), v3(b)
    out = []
    for i in range(n):
        p0, p1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        out += [p0, (p0 + p1) / 2 - UP * drop]
    return out + [b]


def fr_number(n, pos, ahead):
    """Frame number painted on the conduit floor, reading in the direction of travel."""
    decal("crawl:fr_%d" % n, pos, UP, up=ahead, w=0.36, col=(0.82, 0.82, 0.78, 0.9))


def build_conduit():
    D, B_ = "steel_dark", "steel_bare"
    lo1, hi1 = C1Z
    lo2, hi2 = C2X
    lo3, hi3 = C3Z
    s1, n1 = lo1 - REC, hi1 + REC            # leg 1 shell planes (south, north)
    w2, e2 = lo2 - REC, hi2 + REC            # leg 2 shell planes (west, east)
    s3, n3 = lo3 - REC, hi3 + REC            # leg 3 shell planes (south, north)
    # ---- leg 1: cable ways. Two loose cables on the south side, a brass line on the north, a junction box
    k.pipe(sag((-27.02, -5.05, s1 + 0.05), (-30.24, -5.05, s1 + 0.05), 3, 0.03), r=0.026, band="hose", n=5, bend=0.3, caps=None)
    k.pipe(sag((-27.02, -4.97, s1 + 0.04), (-30.24, -4.98, s1 + 0.04), 3, 0.025), r=0.018, band="hose", n=5, bend=0.3, caps=None)
    # the low bundle on the south side: three cables in cleats, one of them in conduit, all inside the recess
    for y, r, band, dz in ((-5.72, 0.03, "hose", 0.05), (-5.64, 0.022, "pipe_iron", 0.085), (-5.57, 0.02, "hose", 0.045)):
        k.pipe(sag((-27.02, y, s1 + dz), (-30.24, y, s1 + dz), 4, 0.012 if band == "hose" else 0.0), r=r, band=band, n=5, bend=0.3, caps=None)
    for x in (-27.5, -28.5, -29.55, -30.0):
        bx(x - 0.02, x + 0.02, -5.79, -5.51, s1, s1 + 0.115, {"+z": "steel_bare", "*": D}, skip=("-z",))
    # and on the north side under the brass line: a second conduit with a pull box
    pipe([(-27.02, -5.62, n1 - 0.04), (-28.5, -5.62, n1 - 0.04), (-28.5, -5.5, n1 - 0.04)], 0.022, "pipe_iron", n=5, bend=0.05, caps=None)
    pipe([(-30.24, -5.62, n1 - 0.04), (-28.65, -5.62, n1 - 0.04), (-28.65, -5.5, n1 - 0.04)], 0.022, "pipe_iron", n=5, bend=0.05, caps=None)
    pipe([(-27.02, -5.04, n1 - 0.05), (-31.7, -5.04, n1 - 0.05)], 0.03, "pipe_brass", n=6, caps=None)
    jb = Fr((0, 0, n1), (1, 0, 0), (0, 0, -1))
    bx(-28.72, -28.42, -5.5, -5.08, n1 - 0.07, n1, D, skip=("+z", "-z"))
    tex_quad([jb.P(-28.42, -5.5, 0.07), jb.P(-28.72, -5.5, 0.07), jb.P(-28.72, -5.08, 0.07), jb.P(-28.42, -5.08, 0.07)], "crawl:board", 3.0, 3.5, face_to=(-28.57, -5.3, -52.0))
    pipe([(-28.57, -5.08, n1 - 0.04), (-28.57, -5.04, n1 - 0.05)], 0.02, "hose", n=5, caps=None)
    tube_lamp((-27.62, -5.24, n1), (0, 0, -1), power=40.0)
    tube_lamp((-29.75, -5.24, s1), (0, 0, 1))
    # bolts round the flange grate 1 hangs in, on both of its faces
    for x, sg in ((-29.17, -1.0), (-28.83, 1.0)):
        for z in (lo1 - 0.07, hi1 + 0.07):
            bolt_row((x, LOW + 0.1, z), (x, LOW + 1.0, z), 4, (sg, 0, 0), r=0.02)
        bolt_row((x, LOW + TH + 0.05, lo1 + 0.1), (x, LOW + TH + 0.05, hi1 - 0.1), 4, (sg, 0, 0), r=0.02)
    # ---- leg 2: pipes along the inboard wall, round the chase window; a stringer on the hull side
    for y, r, band in ((-5.0, 0.045, "pipe_iron"), (-5.11, 0.03, "pipe_brass")):
        pipe([(e2 + 0.02, y, -52.86), (e2 - 0.06, y, -52.86), (e2 - 0.06, y, -55.14), (e2 + 0.02, y, -55.14)], r, band, n=6, bend=0.07, caps=None)
    pipe([(e2 + 0.02, -5.84, -53.0), (e2 - 0.05, -5.84, -53.0), (e2 - 0.05, -5.84, -53.32)], 0.035, "pipe_ivory", n=6, bend=0.06, caps=None)
    lathe((e2 - 0.06, -5.0, -53.02), [(0.07, -0.04), (0.07, 0.04)], ["oxblood"], n=6, axis=(0, 0, 1))
    pipe([(e2 - 0.06, -5.0, -53.02), (e2 - 0.115, -5.0, -53.02)], 0.012, B_, n=4, caps=None)
    hand_wheel((e2 - 0.115, -5.0, -53.02), (-1, 0, 0), r=0.06, band="oxblood", spokes=2)
    bx(w2, w2 + 0.05, -5.42, -5.34, -56.6, -51.4, {"+x": {"band": "rivet_strip", "v": (0.1, 0.5)}, "+y": D, "-y": D}, skip=("-x", "+z", "-z"))
    # two service pipes low along the hull side, with unions, clipped to the plating
    for y, r, band in ((-5.74, 0.05, "pipe_ivory"), (-5.6, 0.035, "pipe_iron")):
        pipe([(w2 + 0.075, y, -51.28), (w2 + 0.075, y, -56.72)], r, band, n=6, caps=None)
        for z in (-52.25, -54.0, -55.85):
            lathe((w2 + 0.075, y, z), [(r + 0.018, -0.035), (r + 0.018, 0.035)], ["steel_bare" if band == "pipe_ivory" else "brass"], n=6, axis=(0, 0, 1))
    for z in (-53.1, -54.9):
        bx(w2, w2 + 0.14, -5.82, -5.52, z - 0.02, z + 0.02, {"+x": "steel_bare", "*": D}, skip=("-x",))
    tube_lamp((w2, -5.24, -53.0), (1, 0, 0))
    tube_lamp((-31.0, -5.24, s3), (0, 0, 1), color=SHIP_TEAL, power=46.0)         # the layout's cold lamp at the turns
    k.anchor("drip", (e2 - 0.06, -5.06, -55.0), (0, -1, 0), fall=0.9, period=2.9)
    # ---- leg 3a and the step
    # (no line crosses the open turn from leg 2 into leg 3a: the chase camera rides just under the ceiling there)
    pipe([(-30.24, -5.02, s3 + 0.06), (-29.62, -5.02, s3 + 0.06), (-29.5, -4.2, s3 + 0.06), (-27.0, -4.12, s3 + 0.06)], 0.045, "pipe_iron", n=6, bend=0.12, caps=None)
    tube_lamp((-28.1, -4.32, n3), (0, 0, -1), power=60.0, halo=0.5)          # high in the well: it lights the riser
    A_ = AMBER                                                                # guidance: stays amber under the alarm
    glow_quad((STEP_X, HIGH + 0.005, lo3 + 0.05), (STEP_X, HIGH + 0.005, hi3 - 0.05), (STEP_X + 0.06, HIGH + 0.005, hi3 - 0.05), (STEP_X + 0.06, HIGH + 0.005, lo3 + 0.05),
              A_, (STEP_X, 0, -56), 0.45)                                       # the step's edge
    glow_quad((STEP_X - 0.52, LOW + 0.007, lo3 + 0.15), (STEP_X - 0.52, LOW + 0.007, hi3 - 0.15), (STEP_X - 0.38, LOW + 0.007, hi3 - 0.15), (STEP_X - 0.38, LOW + 0.007, lo3 + 0.15),
              A_, (STEP_X - 0.45, 0, -56), 0.4)                                # where to set the bomb
    for dz in (-0.35, 0.35):                                                  # two marks up the step's face
        glow_quad((STEP_X - 0.005, -5.85, -56 + dz - 0.04), (STEP_X - 0.005, -5.85, -56 + dz + 0.04), (STEP_X - 0.005, -5.15, -56 + dz + 0.04), (STEP_X - 0.005, -5.15, -56 + dz - 0.04),
                  A_, (-30, -5.5, -56), 0.4)
    k.light((STEP_X - 0.35, -5.5, -56.0), color=AMBER, energy=10.0, size=0.3)
    k.light((STEP_X + 0.3, -4.75, -56.0), color=AMBER, energy=4.0, size=0.2)
    # ---- leg 3b/c: bare plating; one main and one cable along it, a stringer each side, a junction box, a valve
    pipe([(-27.0, -4.12, s3 + 0.06), (-11.74, -4.12, s3 + 0.06)], 0.045, "pipe_iron", n=6, caps=None)
    k.pipe(sag((-26.9, -4.07, n3 - 0.04), (-13.76, -4.07, n3 - 0.04), 13, 0.03), r=0.02, band="hose", n=5, bend=0.3, caps=None)
    for a0, a1 in ((-26.95, -25.5), (-23.9, -18.1), (-16.5, -13.74)):
        bx(a0, a1, -4.82, -4.76, n3 - 0.045, n3, {"-z": {"band": "rivet_strip", "v": (0.1, 0.5)}, "+y": D, "-y": D}, skip=("+z", "+x", "-x"))
    bx(-26.95, -11.7, -4.66, -4.6, s3, s3 + 0.045, {"+z": {"band": "rivet_strip", "v": (0.1, 0.5)}, "+y": D, "-y": D}, skip=("-z", "+x", "-x"))
    sb = Fr((0, 0, s3), (1, 0, 0), (0, 0, 1))
    bx(-21.75, -21.2, -4.56, -4.2, s3, s3 + 0.07, D, skip=("+z", "-z"))
    tex_quad([sb.P(-21.75, -4.56, 0.07), sb.P(-21.2, -4.56, 0.07), sb.P(-21.2, -4.2, 0.07), sb.P(-21.75, -4.2, 0.07)], "crawl:board", 3.5, 4.0, face_to=(-21.5, -4.4, -56.0))
    lathe((-24.6, -4.12, s3 + 0.06), [(0.07, -0.04), (0.07, 0.04)], ["oxblood"], n=6, axis=(1, 0, 0))
    pipe([(-24.6, -4.12, s3 + 0.06), (-24.6, -4.12, s3 + 0.118)], 0.012, B_, n=4, caps=None)
    hand_wheel((-24.6, -4.12, s3 + 0.118), (0, 0, 1), r=0.06, band="oxblood", spokes=2)
    for x, wall, colr, pw in ((-26.0, "s", None, 56.0), (-22.45, "n", SHIP_TEAL, 64.0), (-19.35, "s", None, 56.0), (-15.95, "n", None, 56.0)):
        if wall == "s":
            tube_lamp((x, -4.36, s3), (0, 0, 1), color=colr, power=pw)
        else:
            tube_lamp((x, -4.02, n3), (0, 0, -1), color=colr, power=pw)
    tube_lamp((-14.08, -4.36, s3), (0, 0, 1), power=46.0)                        # side-lights the locker grate and its bolted flange
    tube_lamp((-10.4 + REC, -4.3, -55.75), (-1, 0, 0), power=56.0)               # the end of the run: you can see it from the step
    # light spilling in through the two slots from the pump room: the work light's warm through the port one,
    # the bay's cold through the starboard one (the fire's glow under the alarm). The bake carries the real
    # spill; these two only strengthen it so the bars throw their stripes across the tube.
    for (x0, x1, y0, y1), colr, pw in zip(SLOTS, ((1.0, 0.72, 0.44), (1.0, 0.42, 0.14) if ALARM else (0.62, 0.8, 1.0)), (26.0, 30.0)):
        xm, ym = (x0 + x1) / 2, (y0 + y1) / 2
        k.light((xm, ym, -55.12), color=colr, energy=pw, kind="area", size=0.5, direction=(0.0, -0.3, -1.0), spot=140.0)
        k.anchor("shaft", (xm, ym, n3 - 0.02), (0.0, -0.42, -1.0), length=1.15, w0=x1 - x0 - 0.1, w1=x1 - x0 + 0.1, h0=y1 - y0 - 0.1, h1=y1 - y0 + 0.2,
                 color=list(colr), strength=0.1)
    # bolts round the branch mouth (grate 2) and a lintel bar over it
    for x in (-13.67, -12.33):
        bolt_row((x, HIGH + 0.12, hi3 + 0.001), (x, HIGH + 1.0, hi3 + 0.001), 4, (0, 0, -1), r=0.02)
    # ---- frame numbers on the floor, counting along the route
    for n, s in RIBS1:
        fr_number(n, (s - 0.32, LOW, -51.72), (-1, 0, 0))
    for n, s in RIBS2:
        fr_number(n, (-30.72, LOW, s - 0.32), (0, 0, -1))
    for n, s in RIBS3A[:-1]:
        fr_number(n, (s + 0.32, LOW, -56.28), (1, 0, 0))
    fr_number(42, (STEP_X + 0.32, HIGH, -56.28), (1, 0, 0))
    for n, s in RIBS3B[:-1]:
        fr_number(n, (s + (0.34 if n not in (55,) else 0.5), HIGH, -56.28), (1, 0, 0))
    fr_number(58, (-11.0, HIGH, -56.72), (0, 0, -1))


def build_chase_dressing():
    """Pipe chase: the three risers, the suction main crossing them, an amber warning strip."""
    D = "steel_dark"
    for z, r, band in ((-54.5, 0.14, "pipe_iron"), (-54.0, 0.22, "pipe_ivory"), (-53.5, 0.14, "pipe_iron")):
        pipe([(-28.6, LOW, z), (-28.6, -2.4, z)], r, band, n=8, caps=None)
        flange((-28.6, LOW + 0.5, z), UP, r, t=0.06, lip=0.06)
        lathe((-28.6, LOW, z), [(r + 0.1, 0.0), (r + 0.1, 0.04), (r, 0.06)], ["steel_bare", D], n=8)
    pipe([(-29.9, -3.6, -53.4), (-27.5, -3.6, -53.4)], 0.28, "pipe_iron", n=10, caps=None)
    col = AMBER
    glow_quad((-27.51, -5.6, -54.125), (-27.51, -5.6, -53.875), (-27.51, -3.0, -53.875), (-27.51, -3.0, -54.125), col, (-29, -4, -54), 0.8)
    k.light((-27.75, -5.0, -54.0), color=(1.0, 0.56, 0.2), energy=120.0, kind="area", size=0.6, direction=(-1, 0, 0), spot=160.0)
    k.light((-27.75, -3.6, -54.0), color=(1.0, 0.56, 0.2), energy=50.0, size=0.3)


# ============================================================================ CABLE LOCKER: dressing (follows the layout's notes)
BOARD = v3(-12.6, -3.4, -51.43)


def build_locker():
    D, B_ = "steel_dark", "steel_bare"
    # three cables up the corner and over on a tray under the deckhead, out through the far side
    for x, z in ((-14.25, -53.05), (-14.05, -52.9), (-13.85, -52.75)):
        pipe([(x, HIGH, -51.6), (x, -2.52, -51.6), (x, -2.52, z), (LX1 + 0.02, -2.52, z)], 0.05, "hose", n=6, bend=0.14, caps=None)
        lathe((x, HIGH, -51.6), [(0.09, 0.0), (0.09, 0.03), (0.05, 0.05)], [B_, D], n=6)
        collar((LX1, -2.52, z), (-1, 0, 0), 0.05, w=0.04)
    for y in (-4.3, -3.3):                                                   # cleats holding the three to the bulkhead
        bx(-14.36, -13.74, y - 0.03, y + 0.03, -51.68, -51.52, {"*": B_}, skip=("+z",))
        bx(-14.36, -13.74, y - 0.02, y + 0.02, -51.52, LZ1, D, skip=("+z", "-z"))
    bx(-14.3, -11.3, -2.63, -2.57, -53.15, -52.65, {"-y": {"band": "vent"}, "+y": D, "*": B_})
    for x in (-13.9, -12.8, -11.7):                                          # tray hangers
        for z in (-53.13, -52.67):
            bx(x - 0.012, x + 0.012, -2.57, LY1, z - 0.012, z + 0.012, B_, skip=("+y", "-y"))
    # empty cable hooks along the starboard side: the locker has been emptied and swept
    for z in (-53.9, -53.3, -52.7, -52.1):
        pipe([(LX1 - 0.005, -3.2, z), (LX1 - 0.14, -3.2, z), (LX1 - 0.18, -3.14, z), (LX1 - 0.16, -3.06, z)], 0.014, "steel_bare", n=4, bend=0.04, caps=None)
        lathe((LX1, -3.2, z), [(0.04, 0.0), (0.04, 0.012), (0.0, 0.012)], [B_, D], n=6, axis=(-1, 0, 0))
    # the bulkheads' own structure, and what the cables left behind: stiffeners, empty battens, deck beams
    y0s, y1s = HIGH + 0.25, LY1 - 0.75
    for a in (-13.5, -11.72):
        stiffener(L_N, a, y0s, y1s)
    for a in (-14.05, -11.95, -11.55):
        stiffener(L_S, a, y0s, y1s)
    for fr in (L_W, L_E):
        for a in (-53.65, -52.65):
            stiffener(fr, a, y0s, y1s)
    batten(L_W, -54.3, -51.95, -3.72)
    batten(L_W, -54.3, -51.95, -4.3)
    batten(L_S, -14.3, -13.72, -3.72)
    batten(L_S, -12.28, -11.3, -3.72)
    batten(L_E, -54.3, -51.5, -3.72, d=0.03)
    for z in (-53.9, -52.4):                                                  # deck beams under the deckhead
        bx(LX0, LX1, LY1 - 0.1, LY1, z - 0.04, z + 0.04, {"-y": {"band": "rivet_strip", "v": (0.08, 0.56)}, "*": D}, skip=("+y", "-x", "+x"))
    # one coil of light cable left on a peg, and the broom the place is swept with
    cc = L_W.P(-53.15, -3.3, 0.075)
    lathe(cc, [(0.13, -0.03), (0.16, -0.045), (0.2, -0.03), (0.2, 0.03), (0.16, 0.045), (0.13, 0.03), (0.13, -0.03)], ["hose"] * 6, n=12, axis=(1, 0, 0), smooth=True)
    pipe([L_W.P(-53.15, -3.1, 0.0), L_W.P(-53.15, -3.1, 0.13), L_W.P(-53.15, -3.05, 0.15)], 0.014, B_, n=4, bend=0.03, caps=None)
    pipe([cc + v3(0.0, -0.17, 0.02), cc + v3(0.01, -0.42, 0.05), cc + v3(0.0, -0.5, 0.0)], 0.014, "hose", n=4, bend=0.05, caps=None)
    bh = v3(LX0 + 0.3, HIGH + 0.035, LZ0 + 0.22)                              # broom: head on the deck, handle leaning in the corner
    Bb = yaw_basis(math.radians(35.0))
    k.box(bh + UP * 0.05, (0.3, 0.04, 0.06), {"*": "crawl:wood"}, basis=Bb)
    k.box(bh - UP * 0.005, (0.29, 0.07, 0.045), {"*": {"band": "hose", "col": (0.75, 0.6, 0.4)}}, basis=Bb, skip=("+y",))
    pipe([bh + UP * 0.06, (LX0 + 0.07, HIGH + 1.42, LZ0 + 0.07)], 0.014, "crawl:wood", n=5, caps="steel_dark")
    # the board on its nail; under it a shelf bracket, a jar lid, the tallow stub, resin on a bolt head
    bz = float(BOARD[2])
    k.box(BOARD, (0.3, 0.4, 0.04), {"*": "crawl:wood"}, skip=("+z",))
    decal("crawl:board_lit_door", BOARD + v3(0, 0, -0.021), (0, 0, -1), w=0.3, lift=0.002)
    nail = BOARD + v3(0, 0.26, 0.0)
    lathe((nail[0], nail[1], LZ1), [(0.006, 0.0), (0.006, 0.05), (0.014, 0.05), (0.014, 0.058), (0.0, 0.06)], [B_, D, B_, B_], n=5, axis=(0, 0, -1))
    for sx in (-1, 1):                                                       # the cord it hangs by
        P = [BOARD + v3(sx * 0.1, 0.2, -0.01), BOARD + v3(sx * 0.1 + 0.008, 0.2, -0.01), nail + v3(0.004, 0.0, -0.045), nail + v3(-0.004, 0.0, -0.045)]
        k.quad(P[0], P[1], P[2], P[3], {"band": "crawl:wood", "col": (0.75, 0.7, 0.6)}, face_to=np.mean(P, 0) + v3(0, 0, -1))
    sh = BOARD + v3(0, -0.5, -0.1)
    k.box(sh, (0.5, 0.05, 0.22), {"+y": "steel_dark", "*": "steel"}, skip=("+z",))
    for sx in (-0.2, 0.2):                                                   # gussets under the shelf
        P = [sh + v3(sx, -0.025, 0.11), sh + v3(sx, -0.025, -0.08), sh + v3(sx, -0.2, 0.11)]
        uv = [(0.1, k.band_v("steel_bare")[0]), (0.15, k.band_v("steel_bare")[0]), (0.1, k.band_v("steel_bare")[1])]
        k.emit(np.array(P), uv, [(0, 1, 2)], "trim", face_to=np.mean(P, 0) + v3(1, 0, 0))
        k.emit(np.array(P), uv, [(0, 1, 2)], "trim", face_to=np.mean(P, 0) + v3(-1, 0, 0))
    lid = BOARD + v3(0.0, -0.475, -0.12)
    lathe(lid, [(0.062, 0.0), (0.066, 0.018), (0.058, 0.018), (0.056, 0.006), (0.0, 0.006)], ["brass", B_, "steel_dark", {"band": "enamel", "col": (0.85, 0.8, 0.68)}], n=10)
    flame = BOARD + v3(0.0, -0.36, -0.12)
    lathe((flame[0], lid[1] + 0.006, flame[2]), [(0.032, 0.0), (0.03, 0.082), (0.012, 0.09), (0.0, 0.086)],
          [{"band": "enamel", "col": (1.0, 0.93, 0.74)}, {"band": "enamel", "col": (1.0, 0.9, 0.66)}, {"band": "enamel", "col": (0.9, 0.78, 0.5)}], n=7, smooth=True)
    lathe(sh + v3(0.19, 0.025, -0.05), [(0.022, 0.0), (0.022, 0.016), (0.0, 0.016)], [B_, B_], n=6)                 # the bolt head
    lathe(sh + v3(0.19, 0.041, -0.05), [(0.012, 0.0), (0.008, 0.008), (0.0, 0.01)], [{"band": "brass", "col": (1.0, 0.62, 0.25)}] * 2, n=5, smooth=True)   # resin
    # a folded watch blanket to kneel on
    kp = v3(-12.6, HIGH, -51.95)
    k.box(kp + UP * 0.03, (0.52, 0.06, 0.34), {"*": "crawl:cloth"}, skip=("-y",), bevel=0.012, edge="crawl:cloth")
    # the candle: its own small light (the scripted flame adds the live one)
    k.light(flame + v3(0, 0.06, -0.05), color=(1.0, 0.6, 0.26), energy=55.0, size=0.05)
    k.anchor("halo", flame + v3(0, 0.03, 0), (0, 0, -1), color=[1.0, 0.7, 0.36], size=0.45, energy=0.7)


# ============================================================================ STAIR HALL: dressing
def pendant(x, z, y_top, y_lamp, color, power, scale=1.0):
    """Caged pendant on a chain."""
    s = scale
    k.pipe([(x, y_top, z), (x, y_lamp + 0.4 * s, z)], r=0.02, band="chain", n=5, caps=None)
    lathe((x, y_lamp, z), [(0.03 * s, 0.4 * s), (0.07 * s, 0.36 * s), (0.24 * s, 0.26 * s), (0.26 * s, 0.2 * s), (0.2 * s, 0.19 * s)],
          ["steel_bare", "steel_dark", "steel_dark", "steel_bare"], n=8)
    glow_lathe((x, y_lamp, z), [(0.0, -0.12 * s), (0.1 * s, -0.1 * s), (0.17 * s, 0.0), (0.17 * s, 0.19 * s)], color, n=8, gain=0.9)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        px, pz = x + math.cos(a) * 0.19 * s, z + math.sin(a) * 0.19 * s
        box((px, y_lamp + 0.04 * s, pz), (0.016 * s, 0.34 * s, 0.016 * s), "steel_bare", skip=("+y", "-y"))
    lathe((x, y_lamp - 0.13 * s, z), [(0.0, -0.02 * s), (0.2 * s, 0.0), (0.2 * s, 0.02 * s)], ["steel_bare", "steel_bare"], n=8)
    k.light((x, y_lamp - 0.14 * s, z), color=color, energy=power * 0.85, kind="area", size=0.3 * s, direction=(0.0, -1.0, 0.0), spot=165.0)
    k.light((x, y_lamp - 0.02, z), color=color, energy=power * 0.3, size=0.2 * s)
    k.anchor("halo", (x, y_lamp + 0.05, z), (0, -1, 0), color=list(color), size=1.3 * s)


def build_hall():
    D, B_, F = "steel_dark", "steel_bare", "crawl:flange"
    # ---- stair: stringers against both walls, hand rails following the pitch
    pitch_a, pitch_b = v3(STAIR_A, HIGH, 0), v3(STAIR_B, 0.0, 0)
    for fr, zc in ((H_S, HZ0), (H_N, HZ1)):
        A = [fr.P(STAIR_A + 0.15, HIGH, 0.03), fr.P(STAIR_B, 0.0 + 0.1, 0.03)]
        Bq = [fr.P(STAIR_A + 0.15, HIGH + 0.5, 0.03), fr.P(STAIR_B, 0.6, 0.03)]
        ribbon(A, Bq, "girder", face_to=fr.P(-17, 0, 2.0))
        k.quad(Bq[0], Bq[1], fr.P(STAIR_B, 0.6, 0.0), fr.P(STAIR_A + 0.15, HIGH + 0.5, 0.0), "steel_bare", face_to=fr.P(-17, 5, 0.02))
        P0, P1 = fr.P(STAIR_A + 0.3, HIGH + 1.0, 0.09), fr.P(STAIR_B - 0.5, 0.0 + 1.0, 0.09)
        P1 = fr.P(STAIR_B, 0.0 + 1.19, 0.09)
        P0 = fr.P(STAIR_A, HIGH + 1.19, 0.09)
        end = STAIR_B - (0.4 if fr is H_S else 0.6)                             # on the hatch wall the rail stops short of the door's width
        pipe([fr.P(STAIR_A + 0.5, HIGH + 1.0, 0.09), P0 - UP * 0.19 + v3(0.0, 0, 0), P1 - UP * 0.19 * 0, fr.P(end, 1.0, 0.09)], 0.032, "pipe_brass", n=6, bend=0.15)
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            a = STAIR_A + (STAIR_B - STAIR_A) * t
            y = HIGH + 5.0 * t + (1.0 + 0.19 * t)
            pipe([fr.P(a, y - 0.02, 0.0), fr.P(a, y - 0.02, 0.09)], 0.014, "steel_bare", n=4, caps=None)
    # ---- pipes climbing out of the undercroft up the aft wall, the two mains under the springing
    for x, r, band in ((-12.25, 0.16, "pipe_iron"), (-12.62, 0.1, "pipe_brass"), (-12.98, 0.16, "pipe_ivory")):
        pipe([(x, HIGH, -57.2), (x, 4.75, -57.2)], r, band, n=8, caps=None)
        lathe((x, HIGH, -57.2), [(r + 0.08, 0.0), (r + 0.08, 0.04), (r, 0.06)], [B_, D], n=8)
        flange((x, -3.3, -57.2), UP, r, t=0.06, lip=0.055)
        flange((x, 0.9, -57.2), UP, r, t=0.06, lip=0.055)
    for y in (-2.0, 2.2):
        bx(-13.2, -12.05, y - 0.04, y + 0.04, -57.4, HZ1, {"*": B_}, skip=("+z",))
    pipe([(HX1 + 0.02, 3.2, -57.25), (-28.6, 3.2, -57.25), (-28.6, 3.2, HZ1 + 0.02)], 0.2, "pipe_iron", n=8, bend=0.2, caps=None)
    pipe([(HX1 + 0.02, 2.75, -57.2), (-28.42, 2.75, -57.2), (-28.42, 2.75, HZ1 + 0.02)], 0.1, "pipe_brass", n=6, bend=0.14, caps=None)
    collar((HX1, 3.2, -57.25), (-1, 0, 0), 0.2)
    collar((-28.6, 3.2, HZ1), (0, 0, -1), 0.2)
    for x in (-11.5, -15.2, -18.8, -22.5, -26.0):
        bx(x - 0.03, x + 0.03, 2.6, 3.45, -57.5, HZ1, {"*": B_}, skip=("+z",))
        flange((x + 0.5, 3.2, -57.25), (1, 0, 0), 0.2, t=0.06, lip=0.06)
    pipe([(HX1 + 0.02, -1.2, -60.75), (-9.8, -1.2, -60.75), (-9.8, 4.66, -60.75)], 0.22, "pipe_ivory", n=8, bend=0.3, caps=None)
    collar((HX1, -1.2, -60.75), (-1, 0, 0), 0.22)
    flange((-9.8, 1.6, -60.75), UP, 0.22, t=0.07, lip=0.06)
    # ---- the conduit's mouth at the foot of the stair: bolted frame, its warm lamp, a worn sill
    ex0, ex1, ey1 = EXIT[0], EXIT[1], EXIT[3]
    for x0, x1 in ((ex0 - 0.14, ex0), (ex1, ex1 + 0.14)):
        bx(x0, x1, HIGH, ey1 + 0.14, HZ1 - 0.06, HZ1, {"-z": "rivet_strip", "*": D}, skip=("+z", "-y"))
    bx(ex0, ex1, ey1, ey1 + 0.14, HZ1 - 0.06, HZ1, {"-z": "rivet_strip", "*": D}, skip=("+z", "+x", "-x"))
    bulkhead_lamp(H_N.P(-11.0, ey1 + 0.32, 0.03), H_N.n, WARM, 45.0, size=0.8, w=0.26)
    bulkhead_lamp(H_E.P(-59.6, -2.4, 0.03), H_E.n, SHIP_TEAL, 40.0 if not ALARM else 70.0, size=0.8)       # the layout's teal lamp at the foot
    # two small ship lamps up the stair, one each side: teal pools in the dark of the shaft, red under the alarm
    # (red light on navy plating needs more power to show the treads)
    bulkhead_lamp(H_N.P(-15.6, stair_y(-15.6) + 2.1, 0.03), H_N.n, SHIP_TEAL, 34.0 if not ALARM else 100.0, size=0.7)
    bulkhead_lamp(H_S.P(-18.7, stair_y(-18.7) + 2.1, 0.03), H_S.n, SHIP_TEAL, 34.0 if not ALARM else 100.0, size=0.7)
    # ---- the light well in the crown over the foot of the stair: real bars, cold light falling through
    wz = abs(HALL[len(HALL) // 2 - 2][0])
    wy = HSPRING + HALL[len(HALL) // 2 - 2][1]
    wx0, wx1 = -13.1, -10.3
    wtop = 6.7
    for z, sg in ((HZC - wz, 1.0), (HZC + wz, -1.0)):
        k.quad((wx0, wy, z), (wx1, wy, z), (wx1, wtop, z), (wx0, wtop, z), {"mat": "steel", "vs": 0.5, "col": DIM}, face_to=((wx0 + wx1) / 2, 6.2, z + sg))
    for x, sg in ((wx0, 1.0), (wx1, -1.0)):
        k.quad((x, wy, HZC - wz), (x, wy, HZC + wz), (x, wtop, HZC + wz), (x, wtop, HZC - wz), {"mat": "steel", "vs": 0.5, "col": DIM}, face_to=(x + sg, 6.2, HZC))
        # the crown's own triangle left open at the ends of the well (between the last arch points and the ridge)
        h2 = len(HALL) // 2
        P = [(x, HSPRING + yy, HZC + zz) for zz, yy in HALL[h2 - 2:h2 + 3]]
        k.plane(P, "steel", 0.5, col=DIM, face_to=(x + sg, 5.7, HZC))
    wc = tuple(c_ * 0.8 for c_ in ((1.0, 0.25, 0.15) if ALARM else (0.74, 0.86, 1.0)))
    glow_quad((wx0, wtop, HZC - wz), (wx1, wtop, HZC - wz), (wx1, wtop, HZC + wz), (wx0, wtop, HZC + wz), wc, ((wx0 + wx1) / 2, 0, HZC), 1.0)
    for i in range(9):
        x = wx0 + 0.16 + i * (wx1 - wx0 - 0.32) / 8
        bx(x - 0.02, x + 0.02, wy + 0.0, wy + 0.05, HZC - wz, HZC + wz, {"*": B_, "-y": D}, skip=("+z", "-z"))
    for z in (HZC - wz + 0.03, HZC + wz - 0.03):
        bx(wx0, wx1, wy - 0.02, wy + 0.06, z - 0.03, z + 0.03, {"*": "rivet_strip"}, skip=("+x", "-x"))
    for x in (wx0 + 0.03, wx1 - 0.03):
        bx(x - 0.03, x + 0.03, wy - 0.02, wy + 0.06, HZC - wz, HZC + wz, {"*": "rivet_strip"}, skip=("+z", "-z"))
    k.light(((wx0 + wx1) / 2, wtop - 0.25, HZC), color=(1.0, 0.2, 0.1) if ALARM else (0.72, 0.85, 1.0), energy=1500.0 if not ALARM else 1100.0, kind="area", size=0.7,
            direction=(-0.12, -1.0, 0.0), spot=150.0)
    k.anchor("shaft", ((wx0 + wx1) / 2, wy - 0.1, HZC), (-0.1, -1.0, 0.0), length=9.5, w0=2.4, w1=3.4, h0=0.6, h1=2.2, color=[1.0, 0.3, 0.2] if ALARM else [0.62, 0.8, 1.0], strength=0.12)
    k.anchor("dust", (-11.6, 0.5, HZC), (0, 1, 0), size=[3.0, 9.0, 3.0], color=[1.0, 0.4, 0.3] if ALARM else [0.7, 0.85, 1.0], count=40)
    # ---- the watch's lockers, let into the aft bulkhead across from the hatch (their badges painted out with the
    # rest: the shared locker band). Flush work: nothing stands out into the landing.
    lx0, lx1, ly0, ly1, ld = -26.0, -22.0, 0.14, 2.14, 0.05
    tex_quad([H_N.P(lx1, ly0, ld), H_N.P(lx0, ly0, ld), H_N.P(lx0, ly1, ld), H_N.P(lx1, ly1, ld)], "locker", 0.0, 4.0, face_to=H_N.P(-24, 1.0, 3.0), col=(0.66, 0.68, 0.72, 1.0))
    bx(lx0 - 0.07, lx1 + 0.07, 0.0, ly0, HZ1 - 0.08, HZ1, {"-z": "steel_dark", "+y": "steel_bare"}, skip=("-y", "+z"), bevel=0.012)
    bx(lx0 - 0.07, lx1 + 0.07, ly1, ly1 + 0.07, HZ1 - 0.1, HZ1, {"-z": {"band": "rivet_strip", "v": (0.1, 0.5)}, "+y": "steel_dark", "-y": "steel_dark"}, skip=("+z",))
    for a in (lx0 - 0.035, lx1 + 0.035):
        stiffener(H_N, a, ly0, ly1, w=0.07, d=0.08)
    # ---- the hatch DL4: cold pendant in the crossing, the painted-out plate hung over the door, a hazard sill
    pendant(-24.0, HZC, HSPRING + HRISE - 0.02, 4.35, SHIP_COLD if not ALARM else RED, 900.0 if not ALARM else 700.0, scale=1.15)
    ez = HZ0 + 0.3                                                            # 0.3 m in front of the door block: nothing touches the door
    for sx in (-0.17, 0.17):
        pipe([(-24.0 + sx, lun_y(-24.0 + sx) - 0.01, ez), (-24.0 + sx, 5.36, ez)], 0.012, "chain", n=4, caps=None)
    bx(-24.25, -23.75, 4.56, 5.36, ez - 0.02, ez + 0.02, {"+z": {"band": "enamel", "col": (0.3, 0.31, 0.33)}, "*": {"band": "brass", "col": (0.5, 0.5, 0.5)}}, skip=())
    decal("paintout_emblem", (-24.0, 4.96, ez + 0.02), (0, 0, 1), w=0.46, lift=0.003, col=(0.5, 0.5, 0.5, 1.0))
    k.quad((-26.4, 0.004, -60.5), (-21.6, 0.004, -60.5), (-21.6, 0.004, -60.3), (-26.4, 0.004, -60.3), {"band": "hazard", "v": (0.1, 0.9)}, face_to=(-24, 5, -60.4))
    # ---- the landing's port end: risers up through the deck against the end wall, an amber strip behind them
    for z, r, band in ((-60.4, 0.2, "pipe_iron"), (-59.7, 0.13, "pipe_brass"), (-59.0, 0.2, "pipe_ivory"), (-58.3, 0.13, "pipe_brass"), (-57.6, 0.2, "pipe_iron")):
        pipe([(-32.25, 0.0, z), (-32.25, min(5.4, hall_y(z) + 0.05), z)], r, band, n=8, caps=None)
        lathe((-32.25, 0.0, z), [(r + 0.09, 0.0), (r + 0.09, 0.04), (r, 0.06)], [B_, D], n=8)
        flange((-32.25, 2.0 if r > 0.15 else 1.2, z), UP, r, t=0.06, lip=0.055)
    for y in (1.5, 3.6):
        bx(HX0, -32.15, y - 0.08, y + 0.08, -60.8, -57.2, {"+x": "rivet_strip", "+y": D, "-y": D}, skip=("-x", "+z", "-z"))
    acol = AMBER
    k.quad(H_W.P(-60.2, 2.52, 0.02), H_W.P(-57.8, 2.52, 0.02), H_W.P(-57.8, 2.68, 0.02), H_W.P(-60.2, 2.68, 0.02), "lampstrip", face_to=(-30, 2.6, HZC), col=tuple(acol) + (1.0,))
    k.light((-32.3, 2.6, HZC), color=(1.0, 0.56, 0.2), energy=110.0, kind="area", size=2.2, direction=(1, 0, 0), spot=170.0)
    k.anchor("halo", (-32.3, 2.6, HZC), (1, 0, 0), color=list(acol), size=1.6, energy=0.5)
    # ---- valve alcove: manifold on its back wall, hand wheels, tags, a drip bucket; amber strip overhead
    for z, r, band in ((-56.6, 0.16, "pipe_iron"), (-56.1, 0.24, "pipe_ivory"), (-55.6, 0.16, "pipe_iron")):
        pipe([(-32.2, 0.0, z), (-32.2, 3.4, z)], r, band, n=8, caps=None)
        lathe((-32.2, 0.0, z), [(r + 0.08, 0.0), (r + 0.08, 0.04), (r, 0.06)], [B_, D], n=8)
    pipe([(-32.04, 1.3, -55.48), (-28.72, 1.3, -55.48)], 0.2, "pipe_iron", n=8, caps=None)
    pipe([(-32.04, 2.2, -55.4), (-28.72, 2.2, -55.4)], 0.12, "pipe_brass", n=8, caps=None)
    collar((ALC[1], 1.3, -55.48), (-1, 0, 0), 0.2)
    collar((ALC[1], 2.2, -55.4), (-1, 0, 0), 0.12)
    for i, x in enumerate((-31.3, -30.5, -29.7)):
        lathe((x, 1.3, -55.48), [(0.27, -0.14), (0.27, 0.14)], ["oxblood"], n=10, axis=(1, 0, 0))
        for sx in (-1, 1):
            flange((x + sx * 0.17, 1.3, -55.48), (1, 0, 0), 0.2, t=0.06, lip=0.11)
        pipe([(x, 1.3, -55.7), (x, 1.3, -55.98)], 0.022, B_, n=5, caps=None)
        lathe((x, 1.3, -55.72), [(0.09, 0.0), (0.09, 0.06), (0.05, 0.1)], ["oxblood", D], n=6, axis=(0, 0, -1))
        hand_wheel((x, 1.3, -55.99), (0, 0, -1), r=0.2, band="oxblood" if i != 1 else "pipe_brass")
        # a tag wired to each wheel
        P = [(x + 0.1, 0.92, -56.0), (x + 0.2, 0.92, -56.0), (x + 0.2, 1.08, -56.0), (x + 0.1, 1.08, -56.0)]
        k.quad(P[0], P[1], P[2], P[3], {"band": "brass"}, face_to=(x, 1.0, -58))
        k.quad(P[1], P[0], P[3], P[2], {"band": "brass"}, face_to=(x, 1.0, -50))
        pipe([(x + 0.15, 1.08, -56.0), (x + 0.12, 1.2, -55.99)], 0.004, B_, n=3, caps=None)
        # the brass line drops a branch into each valve
        pipe([(x, 2.2, -55.4), (x, 1.57, -55.44)], 0.04, "pipe_brass", n=5, caps=None)
    # drip bucket under the middle valve, its puddle
    lathe((-30.5, 0.0, -55.62), [(0.13, 0.0), (0.16, 0.3), (0.17, 0.3), (0.17, 0.32), (0.15, 0.32), (0.125, 0.03), (0.0, 0.03)],
          [B_, B_, B_, D, {"band": D, "col": (0.4, 0.5, 0.55)}, {"band": D, "col": (0.4, 0.5, 0.55)}], n=10)
    pipe([(-30.66, 0.3, -55.62), (-30.66, 0.46, -55.62), (-30.34, 0.46, -55.62), (-30.34, 0.3, -55.62)], 0.008, B_, n=4, bend=0.1, caps=None)
    k.anchor("drip", (-30.5, 1.02, -55.56), (0, -1, 0), fall=0.72, period=2.1)
    # tag board on the alcove's inboard wall, grab rail by the opening
    ae = Fr((ALC[1], 0, 0), (0, 0, 1), (-1, 0, 0))
    tex_quad([ae.P(-56.5, 1.2, 0.05), ae.P(-55.5, 1.2, 0.05), ae.P(-55.5, 1.95, 0.05), ae.P(-56.5, 1.95, 0.05)], "crawl:board", 2.0, 3.0, face_to=(-30, 1.5, -56))
    bx(ALC[1] - 0.05, ALC[1], 1.2, 1.95, -56.5, -55.5, D, skip=("-x", "+x"))
    for y in (1.05, 0.55):
        pipe([ae.P(-56.95, y, 0.0), ae.P(-56.95, y, 0.08), ae.P(-55.4, y, 0.08), ae.P(-55.4, y, 0.0)], 0.022 if y > 1 else 0.016, "pipe_brass" if y > 1 else "pipe_iron", n=5, bend=0.05, caps=None)
    # amber strip under the alcove's deckhead and the warm lamp over its opening (the head of the stair)
    k.quad((-32.2, 3.39, -56.25), (-29.0, 3.39, -56.25), (-29.0, 3.39, -55.95), (-32.2, 3.39, -55.95), "lampstrip", face_to=(-30.6, 0, -56.1), col=tuple(acol) + (1.0,))
    bx(-32.25, -28.95, 3.34, 3.4, -56.3, -55.9, {"*": D}, skip=("-y", "+y"))
    k.light((-30.6, 3.2, -56.1), color=(1.0, 0.6, 0.26), energy=170.0, kind="area", size=1.8, direction=(0, -1, 0), spot=165.0)
    bulkhead_lamp(H_N.P(-30.8, 3.55, 0.07), H_N.n, WARM, 90.0, size=1.0, w=0.3, h=0.12)


def build_structure():
    build_pump_shell()
    build_conduit_shell()
    build_chase()
    build_locker_shell()
    build_hall_shell()


# ============================================================================ decals and wear
def wd(fr, a, y, name, w=None, d=0.0, col=(1, 1, 1, 1), up=UP, h=None):
    """Decal on a wall frame."""
    return k.decal_named(name, fr.P(a, y, d), fr.n, up, w=w, h=h, col=col)


def fd(name, x, y, z, ahead, w=None, col=(1, 1, 1, 1)):
    """Decal on a floor, its top toward `ahead`."""
    return k.decal_named(name, (x, y, z), UP, ahead, w=w, col=col)


def build_decals():
    soft = (1, 1, 1, 0.75)
    faint = (1, 1, 1, 0.5)
    # ---- pump room: the mouth must be found in two seconds: stencil, lamp, worn path, arrow
    wd(PORT_W, -52.0, -4.26, "crawl:conduit_3", w=1.3)
    wd(PORT_W, -53.72, -4.86, "crawl:no_suits", w=1.25)
    wd(PORT_W, -52.0, -4.78, "handprint_soot", w=0.16, d=0.06, col=soft)
    wd(PORT_W, -52.52, -5.3, "handprint_soot", w=0.15, d=0.06, col=faint, up=(0, 0.9, -0.4))
    k.decal_named("crawl:path_wear", (-23.6, FL, -51.2), UP, unit(v3(0.447, 0, -0.894)), w=3.4, col=soft)
    fd("crawl:path_wear", -26.0, FL, -52.0, (0, 0, -1), w=2.3, col=soft)
    fd("arrow_y", -25.75, FL, -52.0, (0, 0, 1), w=0.8, col=(1, 1, 1, 0.85))
    for ax, az in ((-22.55, -50.62), (-24.2, -51.45)):                         # the same marking twice more, leading from the door (the layout's guide strips)
        fd("arrow_y", ax, FL, az, (-0.447, 0, 0.894), w=0.74, col=(1, 1, 1, 1.0))
    fd("scuff_1", -26.6, FL, -52.0, (0, 0, -1), w=1.1, col=soft)
    fd("crawl:sump", BX, FL, -51.45, (0, 0, -1), w=0.62, col=(1, 1, 1, 0.85))
    wd(PORT_W, -53.4, -4.06, "crawl:sea_suction", w=0.78)
    wd(BACK_W, -16.35, -3.12, "crawl:discharge", w=0.72)
    wd(DOOR_W, -25.55, -3.86, "crawl:hold_2", w=0.9)
    wd(STAR_W, -51.4, -3.66, "crawl:valves", w=1.0)
    # leaks and scale where the pipes come through, rust under the slots
    wd(PORT_W, -53.4, -4.9, "leak_2", h=1.5, col=soft)
    wd(PORT_W, -54.75, -4.55, "leak_1", h=1.1, col=soft)
    wd(BACK_W, -24.9, -5.25, "leak_1", h=1.0, col=soft)
    wd(BACK_W, -17.3, -5.25, "rust_1", w=0.6, col=soft)
    wd(BACK_W, -26.2, -5.0, "crawl:scale_1", h=1.1, col=soft)
    wd(STAR_W, -54.2, -5.3, "crawl:scale_2", h=0.9, col=soft)
    wd(STAR_W, -49.9, -5.2, "leak_4", h=1.5, col=faint)
    wd(BACK_W, -21.9, -5.1, "leak_3", h=2.0, col=faint)
    wd(BACK_W, -20.2, -6.6, "crawl:scale_2", h=0.9, col=soft)
    sw = Fr((-23.0, 0, 0), (0, 0, 1), (1, 0, 0))
    se = Fr((-19.0, 0, 0), (0, 0, 1), (-1, 0, 0))
    wd(sw, -53.6, -6.65, "crawl:scale_1", h=1.0, col=soft)
    wd(se, -52.4, -6.6, "crawl:scale_2", h=0.95, col=soft)
    fd("crawl:puddle_1", -22.45, SUMP, -54.3, (0, 0, -1), w=0.9)
    fd("crawl:puddle_2", -19.5, SUMP, -52.3, (1, 0, 0), w=0.6)
    fd("oil_1", -24.9, FL, -53.0, (1, 0, 0), w=1.0, col=soft)
    fd("crawl:puddle_2", -24.9, FL + 0.061, -53.4, (0, 0, -1), w=0.5)
    fd("oil_2", -17.3, FL, -53.5, (0, 0, -1), w=0.7, col=soft)
    fd("oil_3", -16.9, FL, -51.3, (1, 0, 0), w=1.2, col=faint)
    fd("scuff_2", BX, FL, -50.3, (0, 0, -1), w=1.0, col=faint)
    fd("dust_edge", -26.0, FL, -49.3, (0, 0, -1), w=2.0, col=soft)
    fd("dust_edge", -16.0, FL, -49.3, (0, 0, -1), w=2.0, col=soft)
    # the crew: chalk on steel
    wd(PORT_W, -54.2, -4.45, "crawl:chalk_sweats", w=0.52, col=(1, 1, 1, 0.9))
    wd(BACK_W, -24.9, -4.0, "crawl:chalk_leak", w=0.42, col=(1, 1, 1, 0.85))
    pier = Fr((-18.4, 0, 0), (0, 0, 1), (-1, 0, 0))
    wd(pier, -52.0, -5.05, "crawl:chalk_ok", w=0.3, d=0.002, col=(1, 1, 1, 0.9))
    wd(PORT_W, -53.05, -5.35, "tally_marks", w=0.36, col=(1, 1, 1, 0.8))
    # plates and placards
    for ang, name, yy, ww in ((-67.5, "crawl:plate_pump", -4.78, 0.3), (67.5, "crawl:plate_motor", -4.72, 0.24)):   # maker's plates on the barrel's quarters
        a_ = math.radians(ang)
        pn = v3(math.sin(a_), 0, math.cos(a_))
        k.decal_named(name, v3(BX, yy, -53.4) + pn * (1.22 * math.cos(math.radians(7.5))), pn, UP, w=ww, lift=0.003)
    front = Fr((0, 0, -51.8), (1, 0, 0), (0, 0, 1))
    bx(BX - 0.2, BX + 0.2, FL + 0.56, FL + 0.8, -51.83, -51.815, {"*": "steel_dark"})
    k.decal_named("crawl:placard_shaft", (BX, FL + 0.68, -51.812), (0, 0, 1), UP, w=0.36)
    cab = Fr((-16.0, 0, 0), (0, 0, 1), (-1, 0, 0))
    wd(cab, -50.72, -4.07, "crawl:placard_drain", w=0.26, d=0.001)
    # ---- conduit
    s1, n1 = C1Z[0] - REC, C1Z[1] + REC
    w2, e2 = C2X[0] - REC, C2X[1] + REC
    s3, n3 = C3Z[0] - REC, C3Z[1] + REC
    S1 = tube_fr("x", s1, 1)
    N1 = tube_fr("x", n1, -1)
    W2 = tube_fr("z", w2, 1)
    E2 = tube_fr("z", e2, -1)
    S3 = tube_fr("x", s3, 1)
    N3 = tube_fr("x", n3, -1)
    wd(S1, -28.42, -5.72, "crawl:chalk_bolts", w=0.42, col=(1, 1, 1, 0.9))
    fd("scorch_2", -28.72, LOW, -52.1, (-1, 0, 0), w=0.8, col=(1, 1, 1, 0.7))
    fd("scorch_2", -29.3, LOW, -51.85, (-1, 0, 0), w=0.6, col=(1, 1, 1, 0.5))
    wd(N1, -28.2, -5.55, "scorch_3", h=0.8, col=(1, 1, 1, 0.5))
    wd(S1, -29.5, -5.5, "scorch_2", w=0.6, col=(1, 1, 1, 0.5))
    fd("scuff_1", -27.6, LOW, -52.0, (0, 0, 1), w=1.0, col=faint)
    wd(E2, -54.0, -5.87, "crawl:pipe_chase", w=0.62, col=(1, 1, 1, 0.9))
    fd("crawl:puddle_1", -30.75, LOW, -54.95, (0, 0, -1), w=0.7)
    wd(W2, -54.1, -5.3, "leak_1", h=0.9, col=soft)
    wd(W2, -52.3, -5.4, "rust_3", w=0.4, col=soft)
    wd(S3, -28.75, -5.32, "crawl:chalk_step", w=0.42, col=(1, 1, 1, 0.92))
    wd(S3, -27.7, -5.0, "crawl:chalk_arrow", w=0.34, col=(1, 1, 1, 0.9), up=(-1, 0.25, 0))
    k.decal_named("crawl:mind_step", (STEP_X - 0.001, -5.5, -56.0), (-1, 0, 0), UP, w=0.5)
    wf = Fr((-29.6, 0, 0), (0, 0, 1), (1, 0, 0))
    wd(wf, -56.0, -4.42, "crawl:chalk_head", w=0.4, col=(1, 1, 1, 0.9))
    fd("scorch_2", STEP_X - 0.45, LOW, -56.0, (1, 0, 0), w=0.85, col=(1, 1, 1, 0.55))
    fd("crawl:puddle_2", -29.2, LOW, -56.25, (1, 0, 0), w=0.5)
    wd(N3, -14.1, -4.24, "crawl:cable_locker", w=0.62, col=(1, 1, 1, 0.9))
    fd("scorch_2", -13.0, HIGH, -55.75, (0, 0, 1), w=0.7, col=(1, 1, 1, 0.5))
    wd(N3, -14.95, -4.62, "crawl:chalk_ok", w=0.26, col=(1, 1, 1, 0.8))
    ef = Fr((-10.4 + REC, 0, 0), (0, 0, 1), (-1, 0, 0))
    wd(ef, -56.0, -4.68, "crawl:stair_3", w=0.5, col=(1, 1, 1, 0.9))
    wd(ef, -56.05, -4.88, "arrow_w", w=0.4, col=(1, 1, 1, 0.8), up=(0, -1, 0))             # toward the exit trunk (-z)
    for x in (-24.7, -17.3):
        wd(N3, x - 0.3, -4.86, "rust_2", w=0.5, col=soft)
    wd(S3, -21.5, -4.8, "leak_1", h=0.42, col=soft)
    wd(S3, -17.0, -4.7, "rust_3", w=0.4, col=soft)
    fd("scuff_1", -20.0, HIGH, -56.0, (0, 0, 1), w=1.2, col=faint)
    fd("scuff_1", -15.0, HIGH, -56.0, (0, 0, -1), w=1.2, col=faint)
    # ---- cable locker: the traces of somebody who comes here to be unobserved
    wd(L_N, BOARD[0] + 0.02, -3.05, "crawl:soot_plume", h=0.5, col=(1, 1, 1, 0.55))
    k.decal_named("crawl:wax", BOARD + v3(0.1, -0.474, -0.14), UP, (0, 0, 1), w=0.09)
    fd("crawl:kneel", -12.6, HIGH + 0.062, -51.95, (0, 0, 1), w=0.46, col=(1, 1, 1, 0.6))
    wd(L_E, -52.4, -3.75, "crawl:chalk_tally", w=0.4, col=(1, 1, 1, 0.8))
    wd(L_S, -13.0, -3.62, "crawl:cable_locker", w=0.8, col=(1, 1, 1, 0.7))
    wd(L_W, -53.6, -4.2, "leak_1", h=0.9, col=faint)
    # ---- stair hall
    wd(H_N, -11.0, -3.22, "crawl:conduit_3_s", w=0.9)
    wd(H_E, -58.2, -3.3, "crawl:stair_3", w=0.85)
    wd(H_S, -11.6, -3.2, "crawl:berth_deck", w=1.25)
    wd(H_S, -12.6, -3.18, "arrow_w", w=0.55, up=(-0.5, -0.87, 0), col=(1, 1, 1, 0.9))     # up the stair (the decal's arrow points along its own +u)
    wd(H_N, -29.55, 3.55, "crawl:valves", w=0.85, d=0.062)
    wd(H_N, -11.9, -4.5, "handprint_soot", w=0.16, d=0.062, col=soft)
    fd("crawl:path_wear", -11.0, HIGH, -58.1, (1, 0, 0), w=2.0, col=soft)
    fd("scuff_2", -11.6, HIGH, -59.4, (0, 0, -1), w=0.9, col=faint)
    fd("oil_1", -23.2, 0.0, -58.3, (1, 0, 0), w=1.0, col=faint)
    fd("scuff_2", -24.0, 0.0, -59.9, (0, 0, -1), w=1.0, col=faint)
    fd("crawl:puddle_1", -30.45, 0.012, -55.85, (0, 0, -1), w=0.8)
    fd("dust_edge", -31.2, 0.0, -60.75, (0, 0, 1), w=2.0, col=soft)
    wd(H_W, -59.0, 1.2, "leak_2", h=1.4, col=soft)
    wd(H_W, -57.95, 0.9, "rust_1", w=0.6, col=soft)
    wd(H_S, -18.6, 1.7, "leak_3", h=2.4, col=faint)
    wd(H_N, -16.0, 1.2, "leak_2", h=1.6, col=faint)
    wd(H_N, -19.4, 1.5, "tally_marks", w=0.36, col=(1, 1, 1, 0.7))
    wd(H_E, -60.0, -3.6, "leak_4", h=1.8, col=faint)
    for i in (3, 9, 15):                                                      # worn treads where the boots land
        y = HIGH + 0.25 * (i + 1) + 0.002
        fd("scuff_1", STAIR_A - 0.35 * (i + 0.5), y, -59.2 + 0.3 * (i % 2), (1, 0, 0), w=0.9, col=faint)


# ============================================================================ effects and the lamps that light moving things
def beacon_fitting(p, n):
    """Red alarm beacon on a bulkhead: a dome on a base. Dark until the alarm."""
    p, n = v3(p), unit(v3(n))
    lathe(p, [(0.1, 0.0), (0.1, 0.035), (0.075, 0.05)], ["steel_dark", "steel_bare"], n=8, axis=n)
    if ALARM:
        glow_lathe(p + n * 0.05, [(0.07, 0.0), (0.06, 0.07), (0.0, 0.1)], RED, n=8, axis=n, gain=0.9)
        k.anchor("beacon", p + n * 0.1, n, color=list(RED), period=1.1, length=5.0, strength=0.5)
        k.light(p + n * 0.25, color=(1.0, 0.12, 0.06), energy=45.0, size=0.15)
    else:
        lathe(p + n * 0.05, [(0.07, 0.0), (0.06, 0.07), (0.0, 0.1)], [{"band": "oxblood"}, {"band": "oxblood"}], n=8, axis=n, smooth=True)


def build_fx():
    A = k.anchor
    cold = [1.0, 0.3, 0.2] if ALARM else [0.66, 0.8, 1.0]
    # pump room
    A("dust", (BX, -2.6, -52.6), (0, 1, 0), size=[5.0, 4.5, 5.0], color=cold, count=40)
    A("dust", (-25.4, -4.6, -52.4), (0, 1, 0), size=[3.0, 2.4, 4.0], color=[1.0, 0.72, 0.45], count=22)
    A("lamp", (BX, -1.9, -51.6), color=[1.0, 0.25, 0.15] if ALARM else [0.62, 0.78, 1.0], energy=1.2, range=10.0)
    beacon_fitting(DOOR_W.P(-24.9, -3.25, 0.06), DOOR_W.n)
    # stair hall
    A("lamp", (-17.0, 2.6, HZC), color=[1.0, 0.3, 0.18] if ALARM else [0.62, 0.78, 1.0], energy=1.3, range=15.0)
    beacon_fitting(H_N.P(-20.0, 3.0, 0.0), H_N.n)
    if not ALARM:
        A("steam", (-32.2, 2.05, -59.0), (0.8, 0.5, 0.2), length=0.6, period=9.0, color=[0.85, 0.85, 0.9], opacity=0.3)
    # the starter box on the starboard pier (it trips under the alarm)
    px = -18.4
    bx(px - 0.1, px, -4.76, -4.3, -52.21, -51.79, {"*": "steel_dark"}, skip=("+x",), bevel=0.012)
    tex_quad([(px - 0.101, -4.76, -52.21), (px - 0.101, -4.76, -51.79), (px - 0.101, -4.3, -51.79), (px - 0.101, -4.3, -52.21)], "crawl:board", 1.25, 2.0, face_to=(BX, -4.5, -52.0))
    pipe([(px - 0.05, -4.3, -52.0), (px - 0.05, ACEIL - 0.55, -52.0)], 0.025, "hose", n=5, caps=None)
    if ALARM:
        A("sparks", (px - 0.12, -4.5, -52.0), (-1, 0.3, 0), period=2.3, color=[1.0, 0.8, 0.5])
        A("blink", (px - 0.105, -4.63, -51.93), (-1, 0, 0), color=[1.0, 0.15, 0.08], size=0.08, period=0.5, duty=0.5)


def build_alarm():
    """The escape state: what the layout's `esc` branches put in the room."""
    A = k.anchor
    D = "steel_dark"
    # ---- pump room: the starboard cable tray has come down and burns by the after bulkhead
    Bm = euler_basis(0.2, 0.5, 1.1)
    cable_tray(v3(-17.2, -5.5, -52.0), 3.6, Bm)
    fp = v3(-16.6, FL, -53.3)
    A("fire", fp + UP * 0.05, (0, 1, 0), size=1.5, energy=1.0, light=1.0)
    A("smoke", fp + UP * 1.5, (0, 1, 0), size=2.0, rise=1.6, opacity=0.5)
    A("sparks", (-15.9, -2.98, -50.15), (0, -1, -0.4), period=1.4, color=[1.0, 0.85, 0.6])
    k.light(fp + UP * 0.9, color=(1.0, 0.42, 0.12), energy=320.0, size=0.5)
    # what burns: the tray's after length, its cables, lagging off the discharge
    k.box(fp + v3(0.25, 0.1, 0.2), (0.7, 0.05, 1.3), {"*": D}, basis=euler_basis(0.1, 0.9, 0.12), col=(0.4, 0.36, 0.34))
    for i, (dx, dz, yaw) in enumerate(((-0.3, 0.1, 0.4), (0.1, -0.3, 1.9), (0.35, 0.25, 2.7))):
        c0 = fp + v3(dx, 0.05, dz)
        d = v3(math.cos(yaw), 0, math.sin(yaw))
        pipe([c0 - d * 0.6, c0 + UP * 0.05, c0 + d * 0.55 + UP * 0.02], 0.04, "hose", n=5, bend=0.3, col=(0.45, 0.4, 0.38))
    fd("scorch_1", fp[0], FL, fp[2], (0, 0, -1), w=2.2)
    wd(STAR_W, -53.4, -5.0, "scorch_3", h=2.0, col=(1, 1, 1, 0.8))
    wd(BACK_W, -16.4, -5.2, "scorch_3", h=1.6, col=(1, 1, 1, 0.7))
    # cables hanging from the torn end of what is left of the tray
    for dx, ln in ((-0.2, 1.3), (0.0, 0.8), (0.22, 1.7)):
        pipe([(-15.9 + dx, -2.94, -50.0), (-15.9 + dx, -3.0, -50.3), (-15.9 + dx + 0.05, -2.98 - ln, -50.5 - 0.1 * ln)], 0.035, "hose", n=5, bend=0.15)
    # ---- the discharge main has burst at the valve: steam
    A("steam", (-16.98, -3.86, -53.28), (-0.25, 0.22, 1.0), length=3.2, period=0.0, color=[0.95, 0.88, 0.84], opacity=0.5, count=30)   # the jet, across the aisle
    A("steam", (-16.9, -3.98, -53.3), (0.3, -0.8, 0.6), length=2.2, period=1.3, color=[0.9, 0.84, 0.8], opacity=0.55, count=22)
    A("steam", (BX + 0.5, -3.05, -52.9), (0.2, 1.0, 0.5), length=1.6, period=2.6, color=[0.9, 0.8, 0.78], opacity=0.45)
    for a in (0.3, 1.5, 2.7, 4.4):                                             # the flange has sprung
        Bq = euler_basis(0.0, 0.0, a) @ euler_basis(0.5, 0.0, 0.0)
        k.box(v3(-16.98, -3.9, -53.4) + Bq @ v3(0, 0.3, 0.04), (0.14, 0.16, 0.02), {"*": "steel_bare"}, basis=Bq, col=(0.6, 0.55, 0.5))
    # ---- conduit: a weeping valve lets go into the long run
    A("steam", (-24.6, -4.1, C3Z[0] + 0.02), (0.3, -0.4, 1.0), length=0.9, period=1.8, color=[0.9, 0.82, 0.8], opacity=0.4)
    A("sparks", (-28.57, -5.2, C1Z[1] + 0.02), (0, -0.2, -1), period=3.1, color=[1.0, 0.8, 0.5])
    # ---- stair hall: fire on the landing in front of the valve alcove (lagging off the risers, a spilled drum)
    hp = v3(-30.5, 0.0, -58.6)
    A("fire", hp + UP * 0.05, (0, 1, 0), size=1.3, energy=1.0, light=1.0)
    A("smoke", hp + UP * 1.5, (0, 1, 0), size=2.0, rise=2.2, opacity=0.5)
    A("sparks", hp + v3(0.3, 0.5, -0.2), (0, 1, 0), period=1.7)
    k.light(hp + UP * 0.9, color=(1.0, 0.42, 0.12), energy=420.0, size=0.5)
    lathe(hp + v3(-0.35, 0.29, 0.25), [(0.0, -0.42), (0.28, -0.42), (0.29, -0.38), (0.29, 0.38), (0.28, 0.42), (0.0, 0.42)],
          ["steel_dark", "steel_bare", "hose", "steel_bare", "steel_dark"], n=10, axis=(0.92, 0.0, 0.39), col=(0.6, 0.5, 0.45, 1.0))
    k.box(hp + v3(0.3, 0.06, -0.15), (1.0, 0.04, 0.6), {"*": D}, basis=euler_basis(0.08, 0.5, 0.06), col=(0.4, 0.36, 0.34))
    k.box(hp + v3(0.1, 0.2, 0.35), (0.3, 0.3, 0.9), {"*": "enamel"}, basis=euler_basis(0.5, 1.2, 0.3), col=(0.35, 0.3, 0.27), skip=("-y",))
    fd("scorch_1", hp[0], 0.0, hp[2], (1, 0, 0), w=2.2)
    fd("oil_3", hp[0] + 0.4, 0.0, hp[2] + 0.4, (1, 0.3, 0), w=1.6)
    wd(H_W, -58.6, 1.4, "scorch_3", h=2.4, col=(1, 1, 1, 0.7))
    A("steam", (-32.2, 2.05, -59.7), (1.0, 0.3, 0.3), length=1.8, period=1.6, color=[0.9, 0.82, 0.8], opacity=0.5)


def lights():
    """Fill that has no fitting of its own is not allowed: every light above belongs to a modelled lamp.
    Only the door lamps (the door prop's own fittings) get their light here."""
    k.light((-24.0, 4.0, HZ0 + 0.75), color=(1.0, 0.82, 0.6), energy=110.0, size=0.3)


def build_all():
    build_structure()
    build_pump()
    build_pump_room()
    build_conduit()
    build_chase_dressing()
    build_locker()
    build_hall()
    build_decals()
    build_fx()
    if ALARM:
        build_alarm()
    lights()


def shift_to_world():
    for mesh in (k.main, k.decal):
        mesh.P = [p + ORIGIN for p in mesh.P]
    for l in k.lights:
        l["pos"] = list(np.array(l["pos"]) + ORIGIN)
    for f in k.fx:
        f["pos"] = list(map(float, np.array(f["pos"]) + ORIGIN))


ENV = {
    "bg_color": [0.002, 0.003, 0.005], "ambient_color": [0.30, 0.42, 0.55], "ambient_energy": 0.10,
    "fog_color": [0.02, 0.045, 0.06], "fog_density": 0.012, "glow_intensity": 0.95, "glow_bloom": 0.12,
    "glow_threshold": 1.0, "exposure": 1.0,
}
ENV_ALARM = dict(ENV, ambient_color=[0.7, 0.25, 0.18], ambient_energy=0.12, fog_color=[0.10, 0.03, 0.02], fog_density=0.018)


def casters():
    """Stand-ins for scripted things, so they shadow and bounce the bake: the two door blocks, the locker's crates."""
    out = []

    def quad(P):
        out.append((np.array(P, np.float64) + ORIGIN, np.array([(0, 1, 2), (0, 2, 3)])))

    def cube(c, s):
        c = v3(c)
        P, F = [], []
        for i, (ax, sg) in enumerate(((0, -1), (0, 1), (1, -1), (1, 1), (2, -1), (2, 1))):
            u, w = [a for a in range(3) if a != ax]
            for su, sw_ in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.array(c)
                p[ax] += sg * s[ax] / 2
                p[u] += su * s[u] / 2
                p[w] += sw_ * s[w] / 2
                P.append(p)
            F += [(i * 4, i * 4 + 1, i * 4 + 2), (i * 4, i * 4 + 2, i * 4 + 3)]
        out.append((np.array(P) + ORIGIN, np.array(F)))
    quad([(-24, -6, PZ1 + 0.02), (-18, -6, PZ1 + 0.02), (-18, 0, PZ1 + 0.02), (-24, 0, PZ1 + 0.02)])
    quad([(-27, 0, HZ0 - 0.02), (-21, 0, HZ0 - 0.02), (-21, 6, HZ0 - 0.02), (-27, 6, HZ0 - 0.02)])
    cube((-11.85, HIGH + 0.55, -52.1), (1.1, 1.1, 1.1))
    cube((-11.85, HIGH + 0.55, -53.4), (1.1, 1.1, 1.1))
    return out


if __name__ == "__main__":
    build_all()
    shift_to_world()
    st = k.stats()
    print(NAME, st["main_tris"], "tris,", st["decal_tris"], "decal tris,", len(k.lights), "lights,", len(k.fx), "anchors")
    print("  materials:", {m: n for m, n in st["mats"].items()})
    if "--nobake" not in args:
        from bake import build
        build(k, NAME, size=SIZE, samples=SAMPLES, world=(0.0015, 0.002, 0.003) if not ALARM else (0.004, 0.001, 0.0008),
              extra={"env": ENV_ALARM if ALARM else ENV}, casters=casters())
