"""Crusader ship door (prop "door_cr"). CLAUDE PROPOSAL.

A recessed cathedral portal instead of a hatch. Each side of the wall shows a
porch (1 m deep on the ship: every door wall there is 1 m thick on each side of
the door plane) that steps inward in three orders: ivory nook shafts with brass
capitals carry ivory arch rolls round pointed archivolts (a ring of small
votive lamps, a ring of pierced brass quatrefoils), the innermost soffit is a
strip of the night vault. Inside the arch: an ivory enamel tympanum with the
scraped steel disc where the ship's emblem was, and a bulkhead lamp over the
door. The door: two oxblood plank leaves with brass straps under a low
four-centred head, a brass lock boss split across them whose ring and lens
carry the door colour. The leaves slide sideways into the jambs.

    python3 tools/art2/props/door_cr.py [--noao] [--depth 1.0] [--name door_cr]
writes assets/art2/props/door_cr.glb / .json (scripts/art/props/door_cr.gd drives it).
--depth / --name build a variant for another wall (the porch is depth m each side).

Prop space (Godot): origin = middle of the doorway on the floor, in the wall's
mid-plane. x -3..3 across, y 0..6 up, z -1..+1 through the wall. It fills the
6 x 6 x 2 m hole and is the same from both rooms. The passable box (x -1.5..1.5,
y 0..3.5) is empty when the leaves are open; the floor is flat (drawn 4 mm up
so it never fights a room floor that runs into the hole).

Nodes
  Frame          everything static (cr_trim, cr_enamel, cr_vault)
    Frame_decals                 the glass of the votive lamp ring, on both faces (trim UVs)
  LeafL, LeafR   the leaves, closed; they open by sliding along x (-/+ SLIDE)
    LeafL_decals, LeafR_decals   the lock's glowing ring and lens (one glow material)
    LockL, LockR                 the bolts, stowed; when locked they slide THROW
                                 toward the seam and meet across the lens
Materials: cr_trim, cr_enamel, cr_vault, glow_4099ff_2.6, lamps_cr_trim (lamp glass).
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, arch_pts, v3, UP, unit

args = sys.argv[1:]
D = float(args[args.index("--depth") + 1]) if "--depth" in args else 1.0     # half thickness of the wall
NAME = args[args.index("--name") + 1] if "--name" in args else "door_cr"

# ---------------------------------------------------------------- dimensions (metres)
HOLE_HW, HOLE_H = 3.0, 6.0
W, CLEAR_H = 1.5, 3.5                 # passable half width and height
AIM_Y = 1.52                          # lock boss centre = the engine's aim point
LIFT = 0.004                          # the floor is drawn this far up
SLOT = 0.24                           # half width of the pocket the leaves run in
Z_W = 0.40                            # the door wall (tympanum) plane
HEAD_RISE, HEAD_R1, HEAD_TH = 0.60, 0.40, 78.0    # door head: four-centred, apex 4.10
HW0, ARC_C = 1.90, 0.85               # innermost order: half span, arc centre offset (two-centred pointed arch)
STEP, CHAM = 0.27, 0.06               # each order steps out this much; brass chamfer on the outer arris
N_ARC = 8                             # segments per half arch
Y_TOP = 5.88                          # apex of the outer chamfer (a 12 cm lintel strip above it)
ROLL_R = 0.08                         # nook shafts and arch rolls
Z_F = D - 0.04                        # spandrel plane (the corner posts and the lintel stand 4 cm proud)
Z1 = Z_W + (Z_F - CHAM - Z_W) / 3.0
Z2 = Z_W + (Z_F - CHAM - Z_W) * 2.0 / 3.0
Z3 = Z_F - CHAM
X_POST = HW0 + 2 * STEP + CHAM        # 2.50: inner edge of the corner posts
PL_H, PL_TOP, PL_OUT = 0.36, 0.40, 0.03   # base course
LEAF_T, LEAF_H = 0.07, HEAD_RISE + CLEAR_H + 0.07
SLIDE = 1.53                          # leaf travel (3 cm past the jamb face: nothing shows when open)
THROW = 0.42                          # bolt travel
GLOW = "glow_4099ff_2.6"              # beam blue (0.25, 0.6, 1.0); the script owns a copy and recolours it
LAMP_LIFT = 0.006                     # the lamp glass strip stands this far proud of its brass frames

IVORY = (1.0, 1.0, 1.0, 1.0)
STEEL_TINT = (0.34, 0.40, 0.50, 1.0)  # enamel tile tinted to vigil steel (outer faces of a thin-wall porch)
A0, A1 = math.radians(-143.13), math.radians(53.13)    # visible arc of a roll standing 0.8 r into its nook


# ---------------------------------------------------------------- curves
def tudor_pts(hw, rise, r1, th_deg, n1=3, n2=2):
    """Four-centred arch (x, y) from (-hw, 0) over (0, rise) to (hw, 0): tight
    haunches (radius r1 over th degrees), then long crown arcs to a point."""
    th = math.radians(th_deg)
    c1 = np.array([-hw + r1, 0.0])
    d = np.array([-math.cos(th), math.sin(th)])
    w = np.array([0.0, rise]) - c1
    r2 = (w @ w - 2 * r1 * (w @ d) + r1 * r1) / (2 * (r1 - w @ d))
    c2 = c1 + (r1 - r2) * d
    assert c2[0] > 0.0, "door head is not pointed"
    pts = [c1 + r1 * np.array([math.cos(math.pi - th * i / n1), math.sin(math.pi - th * i / n1)]) for i in range(n1 + 1)]
    a0, a1 = math.atan2(d[1], d[0]), math.atan2(rise - c2[1], -c2[0])
    pts += [c2 + r2 * np.array([math.cos(a0 + (a1 - a0) * i / n2), math.sin(a0 + (a1 - a0) * i / n2)]) for i in range(1, n2 + 1)]
    left = [(float(p[0]), float(p[1])) for p in pts]
    left[0], left[-1] = (-hw, 0.0), (0.0, rise)
    return left + [(-x, y) for x, y in reversed(left[:-1])]


def off_poly(P, off):
    """Offset a 2D polyline to its left-hand... outer side (the side Kit.sweep
    calls +N for B = +z) with mitred joints: the same points the sweep makes."""
    P = np.asarray(P, np.float64)
    T = unit(P[1:] - P[:-1])
    Nn = np.stack([-T[:, 1], T[:, 0]], -1)
    out = [P[0] + Nn[0] * off]
    for i in range(1, len(P) - 1):
        out.append(P[i] + (Nn[i - 1] + Nn[i]) / (1.0 + float(Nn[i - 1] @ Nn[i])) * off)
    out.append(P[-1] + Nn[-1] * off)
    return np.array(out)


R0 = HW0 + ARC_C
RISE0 = math.sqrt(R0 * R0 - ARC_C * ARC_C)
_arc = arch_pts(2 * HW0, RISE0, N_ARC)
_probe = off_poly([(-HW0, -1.0)] + _arc + [(HW0, -1.0)], 2 * STEP + CHAM)
Y_S = Y_TOP - float(_probe[N_ARC + 1][1])                      # springing of the three orders
PATH0 = [(-HW0, 0.0)] + [(x, Y_S + y) for x, y in _arc] + [(HW0, 0.0)]          # innermost intrados
PATH3 = np.array([(x, y, 0.0) for x, y in PATH0])
HEAD = tudor_pts(W, HEAD_RISE, HEAD_R1, HEAD_TH)
APER = [(-W, 0.0)] + [(x, CLEAR_H + y) for x, y in HEAD] + [(W, 0.0)]           # the door aperture
APER3 = np.array([(x, y, 0.0) for x, y in APER])
OUTER = off_poly(PATH0, 2 * STEP + CHAM)                       # outer edge of the brass chamfer
NOOKS = [(Z_W, 0.0), (Z1, STEP), (Z2, 2 * STEP)]               # (z, offset) of the three re-entrant corners


def arc_y(x):
    """Height of the innermost intrados (true arc) at x."""
    return Y_S + math.sqrt(max(R0 * R0 - (abs(x) + ARC_C) ** 2, 0.0))


def head_y(x):
    """Height of the door head (its polyline) at x."""
    xs = [p[0] for p in HEAD]
    ys = [p[1] for p in HEAD]
    return CLEAR_H + float(np.interp(x, xs, ys))


def plen(P):
    P = np.asarray(P, np.float64)
    return float(np.sum(np.linalg.norm(P[1:] - P[:-1], axis=1)))


# ---------------------------------------------------------------- helpers
def add_copy(dst, src, s=(1.0, 1.0, 1.0)):
    """Append a (mirrored) copy of Mesh src to Mesh dst."""
    a = src.arrays()
    if a is None:
        return
    s = np.asarray(s, np.float64)
    base = dst.n
    dst.P.append(a["P"] * s)
    dst.N.append(a["N"] * s)
    dst.UV.append(a["UV"].copy())
    dst.COL.append(a["COL"].copy())
    dst.n += len(a["P"])
    flip = float(np.prod(s)) < 0.0
    for i, m in enumerate(a["mats"]):
        F = a["F"][a["MID"] == i]
        if flip:
            F = F[:, [0, 2, 1]]
        dst.F.setdefault(m, []).extend([(int(f[0]) + base, int(f[1]) + base, int(f[2]) + base) for f in F])


def merge(dst, src, s=(1.0, 1.0, 1.0)):
    add_copy(dst.main, src.main, s)
    add_copy(dst.decal, src.decal, s)


def seg_sweep(k, path, a, b, spec, centre=None, flip=True, target=None):
    """One flat strip of a stepped section (profile nodes a -> b = (z, offset))
    swept along the portal. centre = texture metres to put at the apex."""
    u0 = 0.0
    if centre is not None:
        half = plen(path) / 2.0
        if "band" in spec:
            u0 = (centre - half * spec.get("us", 1.0)) / k.u_m
        else:
            u0 = centre - half * spec.get("vs", 0.5)
    k.sweep(path, Profile([a, b], [spec], smooth=False), B=(0, 0, 1), flip=flip, u0=u0, target=target)


def roll(k, path, zc, oc, r, band, nseg=3, u0=0.0):
    """Engaged round moulding (shaft up the jamb, roll round the arch)."""
    nodes = [(zc + r * math.cos(A0 + (A1 - A0) * i / nseg), oc + r * math.sin(A0 + (A1 - A0) * i / nseg)) for i in range(nseg + 1)]
    segs = [{"band": band, "v": (i / nseg, (i + 1) / nseg)} for i in range(nseg)]
    k.sweep(path, Profile(nodes, segs, smooth=True), B=(0, 0, 1), flip=True, u0=u0)


def flat_quads(k, A, B, spec, face_to, u0=0.0):
    """Ribbon between polylines A (image-bottom of the band) and B (image-top),
    one flat quad per segment, U running along A."""
    A, B = np.asarray(A, np.float64), np.asarray(B, np.float64)
    u = u0
    for i in range(len(A) - 1):
        k.quad(A[i], A[i + 1], B[i + 1], B[i], spec, u0=u, face_to=face_to)
        u += float(np.linalg.norm(A[i + 1] - A[i])) * (spec.get("us", 1.0) if isinstance(spec, dict) else 1.0) / k.u_m


def tile_poly(k, pts, uv, mat, face_to, col=None):
    """Flat convex polygon with explicit tile UVs."""
    k.emit(np.asarray(pts, np.float64), np.asarray(uv, np.float64), [(0, i, i + 1) for i in range(1, len(pts) - 1)], mat, face_to=face_to, col=col)


def band_poly(k, pts, band, face_to, col=None, f=(0.0, 1.0)):
    """Flat convex polygon on a plain trim band (planar mapping)."""
    P = np.array(pts, np.float64)
    n = unit(np.cross(P[1] - P[0], P[2] - P[0]))
    au = unit(P[1] - P[0])
    av = np.cross(n, au)
    va, vb = k.band_v(band, *f)
    s = P @ av
    t = (s - s.min()) / max(s.max() - s.min(), 1e-6)
    UV = np.stack([(P @ au - (P @ au).min()) / k.u_m, va + (vb - va) * t], -1)
    k.emit(P, UV, [(0, i, i + 1) for i in range(1, len(P) - 1)], "trim", face_to=face_to, col=col)


# ---------------------------------------------------------------- the frame, one side (z > 0)
def porch():
    """Everything of the frame on the +z side of the door wall. The -z side is its mirror."""
    k = Kit()
    air = v3(0.0, 1.5, D + 3.0)
    # ---- the three orders: soffits (running into the wall) and faces (in the wall plane)
    seg_sweep(k, PATH3, (Z_W, 0.0), (Z1, 0.0), {"mat": "vault", "vs": 0.5, "v0": 0.56}, centre=0.5)          # night vault over the door
    # ring of votive lamps: the brass lancets are part of the frame (their own glow is off);
    # the lit glass is a second strip LAMP_LIFT proud of it in the decal mesh, same UVs, so the
    # door script can give it the door colour (lamps.gdshader draws only the glass)
    seg_sweep(k, PATH3, (Z1, 0.0), (Z1, STEP), {"band": "lancets", "us": 0.5 / STEP, "col": (1, 1, 1, 0.0)}, centre=0.125)
    seg_sweep(k, PATH3, (Z1 + LAMP_LIFT, 0.0), (Z1 + LAMP_LIFT, STEP), {"band": "lancets", "us": 0.5 / STEP, "col": (1, 1, 1, 0.75)}, centre=0.125, target=k.decal)
    k.decal.F["lamps_cr_trim"] = k.decal.F.pop("cr_trim")
    seg_sweep(k, PATH3, (Z1, STEP), (Z2, STEP), {"band": "strake"}, centre=0.0)
    seg_sweep(k, PATH3, (Z2, STEP), (Z2, 2 * STEP), {"band": "quatrefoil", "us": 0.5 / STEP}, centre=0.25)   # pierced brass
    seg_sweep(k, PATH3, (Z2, 2 * STEP), (Z3, 2 * STEP), {"band": "plinth", "v": (1.0, 0.0)}, centre=0.5)     # voussoir plates, brass line outward
    seg_sweep(k, PATH3, (Z3, 2 * STEP), (Z_F, 2 * STEP + CHAM), {"band": "brass"})
    # ---- nook shafts running on as arch rolls
    for i, (zn, on) in enumerate(NOOKS):
        roll(k, PATH3, zn + 0.8 * ROLL_R, on - 0.8 * ROLL_R, ROLL_R, "enamel", u0=0.07 + 0.31 * i)
    # ---- capitals and bases (right jamb; mirrored to the left below)
    kr = Kit()
    arc = (A0 - math.pi / 2, A1 - math.pi / 2)
    for zn, on in NOOKS:
        c = (HW0 + on - 0.8 * ROLL_R, 0.0, zn + 0.8 * ROLL_R)
        r = ROLL_R
        kr.lathe(c, [(r + 0.045, PL_TOP), (r + 0.004, PL_TOP + 0.15)], [{"band": "brass"}], n=4, arc=arc, ref=(1, 0, 0))
        kr.lathe(c, [(r + 0.002, Y_S - 0.25), (r + 0.03, Y_S - 0.215), (r + 0.07, Y_S - 0.065), (r + 0.07, Y_S + 0.005)],
                 [{"band": "brass"}, {"band": "brass"}, {"band": "rib_brass", "v": (0.2, 0.8)}], smooth=False, n=4, arc=arc, ref=(1, 0, 0))
    # ---- base course round the stepped jamb
    A = [(W, Z_W), (HW0, Z_W), (HW0, Z1), (HW0 + STEP, Z1), (HW0 + STEP, Z2), (HW0 + 2 * STEP, Z2), (HW0 + 2 * STEP, Z3), (X_POST, Z_F)]
    Q = -off_poly([(-z, x) for x, z in A], PL_OUT)       # air side of this plan path
    Q = [(q[1] * -1.0, q[0] * -1.0) for q in Q]
    Q = [(x, z) for x, z in Q]
    lo = [(x, LIFT, z) for x, z in Q]
    hi = [(x, PL_H, z) for x, z in Q]
    wall = [(x, PL_TOP, z) for x, z in A]
    flat_quads(kr, lo, hi, {"band": "plinth"}, air, u0=0.03)
    flat_quads(kr, hi, wall, {"band": "steel_bare"}, air + v3(0, 30, 0))
    for j in (0, -1):                                    # its two ends
        pa, pq = A[j], Q[j]
        kr.quad((pa[0], LIFT, pa[1]), (pq[0], LIFT, pq[1]), (pq[0], PL_H, pq[1]), (pa[0], PL_TOP, pa[1]), "steel_dark",
                face_to=(0.0, 0.2, pa[1]) if j == 0 else (pa[0], 0.2, D + 5.0))
    merge(k, kr)
    merge(k, kr, (-1, 1, 1))
    # ---- door wall: ivory enamel from the door head up to the inner arch, and down both jambs
    xs = sorted(set([round(p[0], 6) for p in HEAD] + [-1.0, 1.0, -1.7, 1.7, -HW0, HW0]))
    V0 = Y_S + RISE0 + 0.42                               # tile row: the oxblood stripe hides above the apex
    for xa, xb in zip(xs[:-1], xs[1:]):
        xm = (xa + xb) / 2.0
        cell = math.floor(min(abs(xa), abs(xb)) + 1e-6)
        ya, yb = (head_y(xa), head_y(xb)) if abs(xm) < W else (0.0, 0.0)
        pts = [(xa, ya, Z_W), (xb, yb, Z_W), (xb, arc_y(xb), Z_W), (xa, arc_y(xa), Z_W)]
        uv = [((abs(p[0]) - cell) * 0.5, (V0 - p[1]) * 0.5) for p in pts]
        tile_poly(k, pts, uv, "enamel", air)
    # ---- the scraped disc: the ship's emblem was here
    dc = (0.0, Y_S + RISE0 - 0.47, Z_W)
    k.lathe(dc, [(0.345, 0.0), (0.325, 0.03), (0.28, 0.03), (0.27, 0.012), (0.0, 0.012)],
            [{"band": "brass"}, {"band": "rib_brass", "v": (0.2, 0.8)}, {"band": "steel_dark"}, {"band": "steel_bare", "u_span": 0.25}],
            smooth=False, n=10, axis=(0, 0, 1), ref=(1, 0, 0))
    # ---- bulkhead lamp over the door
    ly = CLEAR_H + HEAD_RISE + 0.145
    k.box((0, ly, Z_W + 0.045), (0.46, 0.20, 0.09), {"*": "brass", "+y": "steel_dark"}, skip=("+z", "-z"))
    k.quad((-0.23, ly - 0.10, Z_W + 0.09), (0.23, ly - 0.10, Z_W + 0.09), (0.23, ly + 0.10, Z_W + 0.09), (-0.23, ly + 0.10, Z_W + 0.09),
           {"band": "light_bar"}, u0=0.005, face_to=air)
    # ---- floor of the porch: three rows of bolted plates, a brass threshold bar
    for za, zb, hw in ((Z_W, Z1, HW0), (Z1, Z2, HW0 + STEP), (Z2, D, X_POST)):
        k.quad((-hw, LIFT, zb), (hw, LIFT, zb), (hw, LIFT, za), (-hw, LIFT, za), {"band": "strake"}, u0=-hw / k.u_m, face_to=(0, 9, 1))
    k.quad((-W, LIFT, Z_W), (W, LIFT, Z_W), (W, LIFT, SLOT), (-W, LIFT, SLOT), {"band": "rib_brass"}, u0=-W / k.u_m, face_to=(0, 9, 1))
    k.quad((-W, LIFT, 0.0), (W, LIFT, 0.0), (W, LIFT, SLOT), (-W, LIFT, SLOT), {"band": "tread"}, u0=-W / k.u_m, face_to=(0, 9, 1))
    # ---- outer face: girder posts, a lintel strip, ivory spandrels with an access hatch in each corner
    for sx in (-1, 1):
        k.quad((sx * HOLE_HW, 0, D), (sx * HOLE_HW, HOLE_H, D), (sx * X_POST, HOLE_H, D), (sx * X_POST, 0, D), {"band": "girder"}, face_to=air)
        k.quad((sx * X_POST, 0, Z_F), (sx * X_POST, Y_TOP, Z_F), (sx * X_POST, Y_TOP, D), (sx * X_POST, 0, D), {"band": "steel_dark"}, face_to=(0, 3, D))
    k.quad((-X_POST, Y_TOP, D), (X_POST, Y_TOP, D), (X_POST, HOLE_H, D), (-X_POST, HOLE_H, D), {"band": "rivet_strip", "v": (0.2, 0.8)}, u0=-X_POST / k.u_m, face_to=air)
    k.quad((-X_POST, Y_TOP, Z_F), (X_POST, Y_TOP, Z_F), (X_POST, Y_TOP, D), (-X_POST, Y_TOP, D), {"band": "steel_dark"}, face_to=(0, 0, D))
    hatch_top = Y_TOP - 0.226                              # tile: the hatch panel's top seam sits on the lintel
    n = N_ARC + 1
    for sx, pts in ((-1, OUTER[1:n + 1]), (1, OUTER[n:2 * n])):
        P = [(sx * X_POST, Y_TOP, Z_F)] + [(p[0], p[1], Z_F) for p in pts]
        uv = [((abs(p[0]) - 0.632) * 0.5, 0.486 + (hatch_top - p[1]) * 0.5) for p in P]
        k.emit(np.array(P), np.array(uv), [(0, i, i + 1) for i in range(1, len(P) - 1)], "enamel", face_to=air)
    return k


def frame():
    k = Kit()
    half = porch()
    merge(k, half)
    merge(k, half, (1, 1, -1))
    # ---- lining of the aperture (brass) and the pocket the leaves run in (bolted plate), one sweep through the wall
    prof = Profile([(Z_W, 0.0), (SLOT, 0.0), (0.0, 0.0), (-SLOT, 0.0), (-Z_W, 0.0)],
                   [{"band": "rib_brass"}, {"band": "strake", "v": (0.0, 0.5)}, {"band": "strake", "v": (0.5, 0.0)}, {"band": "rib_brass"}], smooth=False)
    k.sweep(APER3, prof, B=(0, 0, 1), u0=0.02)
    # ---- outside of the block (only seen where a wall is thinner than the porch is deep)
    for sx in (-1, 1):
        k.plane([(sx * HOLE_HW, 0, -D), (sx * HOLE_HW, 0, D), (sx * HOLE_HW, HOLE_H, D), (sx * HOLE_HW, HOLE_H, -D)], "enamel", col=STEEL_TINT, face_to=(sx * 9, 3, 0))
    k.plane([(-HOLE_HW, HOLE_H, D), (HOLE_HW, HOLE_H, D), (HOLE_HW, HOLE_H, -D), (-HOLE_HW, HOLE_H, -D)], "enamel", col=STEEL_TINT, face_to=(0, 99, 0))
    return k


# ---------------------------------------------------------------- the leaves
ST = 0.15                                # stile width
RAILS = ((0.0, 0.30), (1.22, 1.82), (CLEAR_H - 0.05, LEAF_H))      # bottom rail, lock rail, top rail
ZP = 0.045                               # plank plane (the stiles and rails stand at LEAF_T)
BOSS = [(0.36, 0.0), (0.34, 0.065), (0.292, 0.09), (0.242, 0.09), (0.18, 0.09), (0.165, 0.04)]     # (radius, height off the leaf)
NB = 10                                  # segments round each half of the lock boss
SLEEVE = (0.50, 0.72)                    # brass sleeve the bolt runs in (x range, right leaf)
BOLT = (0.42, 1.04)                      # the bolt, stowed
STRAPS = (0.76, 2.28, 2.98)


def leaf_face(k):
    """Outer (+z) face of the right leaf, x 0..W."""
    zf = LEAF_T
    out = v3(0.75, 2.0, 9.0)
    # stiles (full height) and rails
    k.quad((ST, 0, zf), (ST, LEAF_H, zf), (0, LEAF_H, zf), (0, 0, zf), {"band": "rivet_strip"}, u0=0.03, face_to=out)
    k.quad((W, 0, zf), (W, LEAF_H, zf), (W - ST, LEAF_H, zf), (W - ST, 0, zf), {"band": "rivet_strip"}, u0=0.55, face_to=out)
    (b0, b1), (l0, l1), (t0, t1) = RAILS
    k.quad((ST, b0, zf), (W - ST, b0, zf), (W - ST, b1, zf), (ST, b1, zf), {"band": "strake", "v": (0.0, 0.6)}, u0=0.1, face_to=out)
    k.quad((ST, l0, zf), (W - ST, l0, zf), (W - ST, l1, zf), (ST, l1, zf), {"band": "strake"}, u0=0.45, face_to=out)
    k.quad((ST, t0, zf), (W - ST, t0, zf), (W - ST, t0 + 0.5, zf), (ST, t0 + 0.5, zf), {"band": "strake"}, u0=0.7, face_to=out)
    k.quad((ST, t0 + 0.5, zf), (W - ST, t0 + 0.5, zf), (W - ST, t1, zf), (ST, t1, zf), {"band": "rivet_strip", "v": (0.1, 0.9)}, u0=0.2, face_to=out)
    # two fields of oxblood planks, set back
    npl = 6
    pw = (W - 2 * ST) / npl
    for fi, (y0, y1) in enumerate(((b1, l0), (l1, t0))):
        for i in range(npl):
            xa, xb = ST + i * pw, ST + (i + 1) * pw
            k.quad((xb, y0, ZP), (xb, y1, ZP), (xa, y1, ZP), (xa, y0, ZP), {"band": "oxblood"}, u0=0.137 * i + 0.31 * fi, face_to=out)
        mid = v3((ST + W - ST) / 2, (y0 + y1) / 2, zf)
        k.quad((ST, y0, ZP), (W - ST, y0, ZP), (W - ST, y0, zf), (ST, y0, zf), {"band": "steel_dark"}, face_to=mid)
        k.quad((ST, y1, ZP), (W - ST, y1, ZP), (W - ST, y1, zf), (ST, y1, zf), {"band": "steel_dark"}, face_to=mid)
        k.quad((ST, y0, ZP), (ST, y1, ZP), (ST, y1, zf), (ST, y0, zf), {"band": "steel_dark"}, face_to=mid)
        k.quad((W - ST, y0, ZP), (W - ST, y1, ZP), (W - ST, y1, zf), (W - ST, y0, zf), {"band": "steel_dark"}, face_to=mid)
    # brass straps from the hanging edge, pointed like strap hinges
    zs, sh = zf + 0.014, 0.055
    for i, y in enumerate(STRAPS):
        xa, xt = 0.44, 0.27
        k.quad((xa, y - sh, zs), (W, y - sh, zs), (W, y + sh, zs), (xa, y + sh, zs), {"band": "rib_brass", "v": (0.27, 0.73), "us": 2.0}, u0=0.11 * i, face_to=out)
        band_poly(k, [(xa, y - sh, zs), (xa, y + sh, zs), (xt, y, zs)], "brass", out)
        k.quad((xa, y + sh, ZP), (W, y + sh, ZP), (W, y + sh, zs), (xa, y + sh, zs), {"band": "brass"}, face_to=(0.75, y + 5, zs))
        k.quad((xa, y - sh, ZP), (W, y - sh, ZP), (W, y - sh, zs), (xa, y - sh, zs), {"band": "brass"}, face_to=(0.75, y - 5, zs))
    # half of the lock boss (brass collar, bezel), closed on the seam
    c = (0.0, AIM_Y, zf)
    k.lathe(c, BOSS[:3], [{"band": "rib_brass", "v": (0.2, 0.8), "u_span": 0.25}, {"band": "brass"}], smooth=False, n=NB, axis=(0, 0, 1), ref=(1, 0, 0), arc=(-math.pi / 2, math.pi / 2))
    k.lathe(c, BOSS[3:], [{"band": "brass"}, {"band": "steel_dark"}], smooth=False, n=NB, axis=(0, 0, 1), ref=(1, 0, 0), arc=(-math.pi / 2, math.pi / 2))
    for sy in (-1, 1):
        cut = [(0.0, AIM_Y + sy * r, zf + h) for r, h in BOSS] + [(0.0, AIM_Y + sy * BOSS[-1][0], zf), (0.0, AIM_Y + sy * BOSS[0][0], zf)]
        band_poly(k, cut[:1] + cut[1:][::1], "steel_dark", (-9.0, AIM_Y, zf))
    # the glowing ring and lens (decal mesh: no baked occlusion; its own material)
    arc = (-math.pi / 2, math.pi / 2)
    k.lathe(c, [(BOSS[2][0], 0.088), (BOSS[3][0], 0.088)], [{"mat": GLOW, "vs": 1.0}], n=NB, axis=(0, 0, 1), ref=(1, 0, 0), arc=arc, target=k.decal)
    rl = BOSS[-1][0]
    # the lens: a bright heart, a darker iris round it, domed 3 cm
    ang = np.linspace(arc[0], arc[1], NB + 1)
    ri = rl * 0.5
    P = [(0.0, AIM_Y, zf + 0.07)] + [(ri * math.cos(a), AIM_Y + ri * math.sin(a), zf + 0.062) for a in ang] + [(rl * math.cos(a), AIM_Y + rl * math.sin(a), zf + 0.04) for a in ang]
    col = [(1.0, 1.0, 1.0, 1.0)] + [(0.78, 0.78, 0.78, 1.0)] * (NB + 1) + [(0.3, 0.3, 0.3, 1.0)] * (NB + 1)
    F = [(0, i, i + 1) for i in range(1, NB + 1)] + [(i, i + NB + 1, i + NB + 2, i + 1) for i in range(1, NB + 1)]
    k.emit(np.array(P), np.zeros((len(P), 2)), F, GLOW, col=np.array(col), face_to=(0.2, AIM_Y, 9.0), target=k.decal)
    # the bolt's sleeve
    zb = 0.222
    k.box(((SLEEVE[0] + SLEEVE[1]) / 2, AIM_Y, (zf + zb) / 2), (SLEEVE[1] - SLEEVE[0], 0.17, zb - zf),
          {"+z": {"band": "rib_brass", "us": 2.0}, "*": "brass"}, skip=("-z",))


def leaf_r():
    k = Kit()
    f = Kit()
    leaf_face(f)
    merge(k, f)
    merge(k, f, (1, 1, -1))
    # meeting edge: hazard stripes, seen while the leaves move
    k.quad((0, 0, LEAF_T), (0, LEAF_H, LEAF_T), (0, LEAF_H, -LEAF_T), (0, 0, -LEAF_T), {"band": "hazard", "us": 1.0}, face_to=(-9, 2, 0))
    return k


def bolt_r():
    """The right leaf's bolts (both faces), stowed."""
    k = Kit()
    f = Kit()
    cx, ln = (BOLT[0] + BOLT[1]) / 2, BOLT[1] - BOLT[0]
    f.box((cx, AIM_Y, 0.19), (ln, 0.10, 0.036), {"+z": {"band": "hazard", "us": 2.0}, "-x": "brass", "*": "steel_bare"}, skip=("-z",))
    merge(k, f)
    merge(k, f, (1, 1, -1))
    return k


def mirrored_x(src):
    k = Kit()
    merge(k, src, (-1, 1, 1))
    return k


def build():
    fr = frame()
    lr, br = leaf_r(), bolt_r()
    ll, bl = mirrored_x(lr), mirrored_x(br)
    return [
        {"name": "Frame", "kit": fr},
        {"name": "LeafL", "kit": ll},
        {"name": "LeafR", "kit": lr},
        {"name": "LockL", "kit": bl, "parent": "LeafL"},
        {"name": "LockR", "kit": br, "parent": "LeafR"},
    ]


def solids():
    """Collision boxes [cx, cy, cz, sx, sy, sz] for the stepped jambs and the arch
    crown on both faces: what the porch adds in front of the engine's own door
    slab (which ends 0.48 m from the mid-plane)."""
    z0 = 0.48
    out = []
    zb = (Z1 + Z2) / 2.0                                   # the two inner orders as one step
    for sz in (-1, 1):
        for sx in (-1, 1):
            xa = HW0 + 2 * STEP                            # outer order and the corner post
            out.append([sx * (xa + HOLE_HW) / 2, HOLE_H / 2, sz * (z0 + D) / 2, HOLE_HW - xa, HOLE_H, D - z0])
            if zb > z0 + 0.02:
                out.append([sx * (HW0 + xa) / 2, HOLE_H / 2, sz * (z0 + zb) / 2, xa - HW0, HOLE_H, zb - z0])
        yc = Y_S + RISE0 * 0.62                            # the arch crown, squared off
        out.append([0.0, (yc + HOLE_H) / 2, sz * (z0 + D) / 2, 2 * (HW0 + 2 * STEP), HOLE_H - yc, D - z0])
    return [[round(v, 3) for v in b] for b in out]


if __name__ == "__main__":
    parts = build()
    tris = {p["name"]: p["kit"].main.tri_count() + p["kit"].decal.tri_count() for p in parts}
    total = sum(tris.values())
    print(NAME, tris, "total", total)
    print("springing %.3f  inner apex %.3f  outer apex %.3f  door head %.3f" % (Y_S, Y_S + RISE0, Y_TOP, CLEAR_H + HEAD_RISE))
    if "--dry" not in args:
        from prop import export_prop
        export_prop(NAME, parts, ao="--noao" not in args, ground=False, ao_distance=1.0, ao_strength=0.7,
                    extra={"proposal": "Claude proposal", "triangles": total, "tris_per_node": tris,
                           "half_depth_m": D, "slide_m": SLIDE, "bolt_throw_m": THROW, "aim": [0.0, AIM_Y, 0.0],
                           "clear": [2 * W, CLEAR_H], "glow": GLOW, "lamp": [0.0, CLEAR_H + HEAD_RISE + 0.145, Z_W + 0.09],
                           "springing_m": round(Y_S, 3), "door_head_m": CLEAR_H + HEAD_RISE, "solids": solids()})
