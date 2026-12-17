"""The hunter's gunship - CLAUDE PROPOSAL (original design; nothing here is taken from any existing ship).

An armoured dart: a spade-nosed lifting body under layered bronze plates, a long
dorsal canopy slot of cyan glass, two engine nacelles hugging the rear flanks
(three nozzle petals over an energy coil, echoing the arm cannon), short
anhedral wings ending in ventral skid fins, twin canted tail fins, and a raked
stern with a boarding ramp that opens into a warm-lit alcove.

    python3 tools/art2/props/gunship.py [--noao] [--samples N]
writes assets/art2/props/gunship.glb + gunship.json (needs tools/art2/tex_hunter.py run first).

Prop space: origin on the floor under the hull centre, nose toward -Z, +Y up, metres.
Nodes: Hull (all fixed geometry), Gear (child of Hull), Ramp (pivot = hinge,
modelled CLOSED), Stays (pivot = hull anchors, modelled along +Z; posed by
scripts/art/props/gunship.gd). Game collision this fills (prologue):
body box centre (0,1.9,-0.3) size (3.4,2.6,8.6); wing box centre (0,1.5,1.2) size (7.6,0.5,3.2).
"""
import json, math, os, sys
import numpy as np
from scipy.interpolate import PchipInterpolator
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from kit import Kit, Profile, v3, unit, UP, ROOT

ARGS = sys.argv[1:]
NOAO = "--noao" in ARGS
SAMPLES = int(ARGS[ARGS.index("--samples") + 1]) if "--samples" in ARGS else 64
META = json.load(open(os.path.join(ROOT, "assets", "art2", "hunter", "hn_trim.json")))
PLATES, MARKS = META["plates"], META["marks"]
SHEET_H = float(META["height_px"])
RNG = np.random.default_rng(7)

GLOW_ENGINE = "glow_ff5a22_0.12"     # engine throat; animated by gunship.gd
GLOW_NAV_A = "glow_4fe3ff_3.0"      # fin-tip lights (cyan)
GLOW_NAV_B = "glow_ffe2b8_3.0"      # belly / mast beacon (warm white)
X, Y, Z = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)


def mk():
    k = Kit(theme="hunter", prefix="hn")
    b = k.bands   # names the kit uses as defaults
    b.update(steel=b["graphite"], steel_bare=b["edge"], steel_dark=b["dark"], pipe_iron=b["strut"])
    k.no_ao = []  # vertex ranges that must not be darkened by baked AO (glow, emissive strips)
    k.ao_min = []  # (a, b, floor): vertex ranges whose AO is limited (the lit alcove)
    return k


hull, gear, ramp, stays = mk(), mk(), mk(), mk()
gear.ao_floor, stays.ao_floor, ramp.ao_floor = 0.60, 0.66, 0.50


def smooth01(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


# ============================================================================ hull surface
ZS = np.array([-4.90, -4.80, -4.52, -4.00, -3.00, -2.00, -1.00, 0.00, 1.20, 2.60, 3.85])
_T = dict(
    yt=[1.30, 1.36, 1.47, 1.68, 2.05, 2.56, 2.88, 2.94, 2.88, 2.92, 2.94],   # roof centre height
    yb=[1.26, 1.20, 1.08, 0.92, 0.78, 0.70, 0.66, 0.66, 0.66, 0.68, 0.72],   # belly centre height
    w=[0.40, 0.62, 0.90, 1.16, 1.40, 1.55, 1.62, 1.64, 1.64, 1.56, 1.30],    # half width at the chine
    ym=[1.28, 1.28, 1.28, 1.30, 1.34, 1.42, 1.52, 1.58, 1.60, 1.60, 1.58],   # chine height
    wr=[0.22, 0.30, 0.36, 0.42, 0.52, 0.64, 0.76, 0.86, 0.92, 0.92, 0.86],   # roof half width
    dr=[0.00, 0.01, 0.03, 0.06, 0.09, 0.12, 0.14, 0.15, 0.16, 0.16, 0.16],   # roof edge drop
    wb=[0.30, 0.46, 0.66, 0.86, 1.04, 1.16, 1.24, 1.28, 1.28, 1.24, 1.14],   # belly half width
    rb=[0.00, 0.01, 0.03, 0.05, 0.07, 0.09, 0.10, 0.10, 0.10, 0.10, 0.10],   # belly edge rise
    # flank curvature: negative = concave, which pinches the nose flanks into a thin chine shelf
    bu=[-0.55, -0.55, -0.55, -0.55, -0.55, -0.55, -0.50, -0.34, -0.05, 0.20, 0.22],
    bl=[-0.40, -0.40, -0.40, -0.35, -0.25, -0.10, 0.05, 0.14, 0.16, 0.16, 0.16],
)
_F = {n: PchipInterpolator(ZS, np.array(v)) for n, v in _T.items()}
BULGE_ROOF, BULGE_BELLY = 0.30, 0.35
S0, S1 = float(ZS[0]), float(ZS[-1])
SILL_Y, HINGE_Z = 0.80, 3.85
RAKE = math.tan(math.radians(30.0))
LINTEL_Y = 2.445
RAMP_LEN = (LINTEL_Y - SILL_Y) / math.cos(math.radians(30.0))     # 1.90
OW = 0.95                      # hatch opening half width
DL = v3(0, math.cos(math.radians(30.0)), math.sin(math.radians(30.0)))    # along the closed ramp, hinge -> top
NO = v3(0, -math.sin(math.radians(30.0)), math.cos(math.radians(30.0)))   # stern plane normal (out, aft)


def rake_f(y):
    return min(y - SILL_Y, LINTEL_Y - SILL_Y) + 0.22 * (1.0 - math.exp(-max(y - LINTEL_Y, 0.0) / 0.22))


def plane_z(y):
    """z of the raked stern plane at height y."""
    return HINGE_Z + RAKE * rake_f(y)


def fr(s):
    s = min(max(s, S0), S1)
    return {n: float(f(s)) for n, f in _F.items()}


def sec2(s, t, seg=None):
    """Half cross-section (x >= 0) at station s. t in [0, 4]: roof 0-1, upper flank 1-2, lower flank 2-3, belly 3-4."""
    p = fr(s)
    K = [(0.0, p["yt"]), (p["wr"], p["yt"] - p["dr"]), (p["w"], p["ym"]), (p["wb"], p["yb"] + p["rb"]), (0.0, p["yb"])]
    CN = [(p["wr"], p["yt"]), (p["w"], p["yt"] - p["dr"]), (p["w"], p["yb"] + p["rb"]), (p["wb"], p["yb"])]
    i = min(int(t), 3) if seg is None else seg
    u = min(max(t - i, 0.0), 1.0)
    A, B = np.array(K[i]), np.array(K[i + 1])
    mid = (A + B) / 2.0
    C = mid + (BULGE_ROOF, p["bu"], p["bl"], BULGE_BELLY)[i] * (np.array(CN[i]) - mid)
    return (1 - u) ** 2 * A + 2 * u * (1 - u) * C + u * u * B


def hull_p(s, t, seg=None):
    """Point on the hull. t < 0 mirrors to the port side."""
    sg = -1.0 if t < 0 else 1.0
    x, y = sec2(s, abs(t), seg)
    sc = min(max(s, S0), S1)
    z = sc + RAKE * float(smooth01((sc - 2.6) / 1.25)) * rake_f(y)
    return v3(sg * x, y, z)


def hull_pn(s, t, seg=None, mir=False):
    """(point, outward normal). seg pins the segment at an integer t; mir = port side."""
    t = abs(t)
    i = min(int(t), 3) if seg is None else seg
    e = 2e-3
    sa, sb = max(s - e, S0), min(s + e, S1)
    ta, tb = max(t - e, i), min(t + e, i + 1)
    P = hull_p(s, t, i)
    n = np.cross(hull_p(s, tb, i) - hull_p(s, ta, i), hull_p(sb, t, i) - hull_p(sa, t, i))
    up_sign = 1.0 if i < 2 else -1.0        # roof and upper flank face up, lower flank and belly face down
    if n[1] * up_sign < 0:
        n = -n
    n = unit(n)
    if abs(t - 1.0) < 1e-9:           # the shoulder shades soft
        j = 1 - i
        tj = (1.0 - e, 1.0) if j == 0 else (1.0, 1.0 + e)
        n2 = np.cross(hull_p(s, tj[1], j) - hull_p(s, tj[0], j), hull_p(sb, t, j) - hull_p(sa, t, j))
        if n2[1] < 0:
            n2 = -n2
        n = unit(n + unit(n2))
    if mir:
        P = P * v3(-1, 1, 1)
        n = n * v3(-1, 1, 1)
    return P, n


def roof_y(s, x):
    """Height of the roof surface at |x| (inside the roof segment)."""
    p = fr(s)
    a = BULGE_ROOF
    # x(u) = wr * ((1 + a) * u - a * u^2)
    q = min(abs(x) / max(p["wr"], 1e-6), 1.0)
    u = ((1 + a) - math.sqrt(max((1 + a) ** 2 - 4 * a * q, 0.0))) / (2 * a)
    return float(sec2(s, u, 0)[1])


# ============================================================================ builders
def patch(k, PF, ss, tt, uvf, mat, h=0.0, col=None, colf=None):
    """Smooth grid on a parametric surface PF(s, t) -> (P, N), lifted by h."""
    P = np.zeros((len(ss), len(tt), 3))
    N = np.zeros_like(P)
    UV = np.zeros((len(ss), len(tt), 2))
    C = np.zeros((len(ss), len(tt), 4))
    for i, s in enumerate(ss):
        for j, t in enumerate(tt):
            p, n = PF(s, t)
            P[i, j], N[i, j] = p + n * h, n
            UV[i, j] = uvf(s, t, p, i, j)
            C[i, j] = colf(s, t, p) if colf else (col if col is not None else (1, 1, 1, 1))
    R, Cn = len(ss), len(tt)
    faces = [(r * Cn + c, r * Cn + c + 1, (r + 1) * Cn + c + 1, (r + 1) * Cn + c) for r in range(R - 1) for c in range(Cn - 1)]
    k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), faces, mat, N=N.reshape(-1, 3), col=C.reshape(-1, 4))


def band_uv(k, band, us=1.0, u0=0.0, flip=False, t0=0.0, t1=1.0, vf=(0.0, 1.0)):
    """uvf for patch(): u along s (metres), band V across t0..t1."""
    va, vb = k.band_v(band, *vf)
    if flip:
        va, vb = vb, va

    def f(s, t, p, i, j):
        return (u0 + s * us / k.u_m, va + (vb - va) * (abs(t) - t0) / (t1 - t0))
    return f


def pick_plate(aspect, kind="bronze"):
    names = [n for n in sorted(PLATES) if PLATES[n]["kind"] == kind]
    sc = [abs(math.log(max(aspect, 1e-3) / PLATES[n]["aspect"])) + 0.35 * RNG.random() for n in names]
    return names[int(np.argmin(sc))]


def plate(k, PF, s0, s1, t0, t1, name=None, ns=None, nt=None, h=0.03, col=None, flip_u=None, flip_v=False, inset=0.024, kind="bronze"):
    """A raised armour plate over the param rectangle [s0,s1] x [t0,t1] of PF:
    a top face lifted by h with a chamfer ring down to the surface. UVs land on
    one painted plate of the trim sheet so painted bevel and wear follow the edge."""
    sm, tm = (s0 + s1) / 2.0, (t0 + t1) / 2.0
    Ls = np.linalg.norm(PF(s1, tm)[0] - PF(s0, tm)[0])
    Lt = np.linalg.norm(PF(sm, t1)[0] - PF(sm, t0)[0])
    if name is None:
        name = pick_plate(Ls / max(Lt, 1e-6), kind)
    pl = PLATES[name]
    ns = ns or max(1, int(math.ceil(Ls / 0.62)))
    nt = nt or (2 if Lt > 0.34 else 1)
    isn, itn = inset * (s1 - s0) / max(Ls, 1e-6), inset * (t1 - t0) / max(Lt, 1e-6)
    if flip_u is None:
        flip_u = RNG.random() < 0.5
    bv0, bv1 = k.band_v(pl["band"], *pl.get("vf", (0.0, 1.0)))
    pu0, pu1 = pl["u0"], pl["u1"]
    eu_o, eu_i = 1.5 / 1024.0, 9.0 / 1024.0
    ev_o, ev_i = 1.5 / SHEET_H, 9.0 / SHEET_H
    Uo, Ui = (pu0 + eu_o, pu1 - eu_o), (pu0 + eu_i, pu1 - eu_i)
    Vo, Vi = (bv0 + ev_o, bv1 - ev_o), (bv0 + ev_i, bv1 - ev_i)
    if flip_u:
        Uo, Ui = Uo[::-1], Ui[::-1]
    if flip_v:
        Vo, Vi = Vo[::-1], Vi[::-1]
    c4 = tuple(col) if col is not None else (1.0, 1.0, 1.0, 1.0)
    si = np.linspace(s0 + isn, s1 - isn, ns + 1)
    ti = np.linspace(t0 + itn, t1 - itn, nt + 1)
    ui = np.linspace(Ui[0], Ui[1], ns + 1)
    vi = np.linspace(Vi[0], Vi[1], nt + 1)
    P = np.zeros((ns + 1, nt + 1, 3))
    N = np.zeros_like(P)
    UV = np.zeros((ns + 1, nt + 1, 2))
    for i in range(ns + 1):
        for j in range(nt + 1):
            p, n = PF(si[i], ti[j])
            P[i, j], N[i, j], UV[i, j] = p + n * h, n, (ui[i], vi[j])
    Cn = nt + 1
    faces = [(r * Cn + c, r * Cn + c + 1, (r + 1) * Cn + c + 1, (r + 1) * Cn + c) for r in range(ns) for c in range(nt)]
    k.emit(P.reshape(-1, 3), UV.reshape(-1, 2), faces, "trim", N=N.reshape(-1, 3), col=c4)
    # chamfer ring: four strips, flat shaded
    so = si.copy(); so[0], so[-1] = s0, s1
    to = ti.copy(); to[0], to[-1] = t0, t1
    uo = ui.copy(); uo[0], uo[-1] = Uo
    vo = vi.copy(); vo[0], vo[-1] = Vo
    edges = [[(i, 0) for i in range(ns + 1)], [(i, nt) for i in range(ns + 1)],
             [(0, j) for j in range(nt + 1)], [(ns, j) for j in range(nt + 1)]]
    for e in edges:
        Pt, Pb, Ut, Ub, Nn = [], [], [], [], []
        for (i, j) in e:
            pb, nb = PF(so[i], to[j])
            pb = pb + nb * 0.003
            pt = P[i, j]
            out = (pb - pt) + N[i, j] * (h - 0.003)
            out = unit(out) if np.linalg.norm(out) > 1e-9 else N[i, j]
            Pt.append(pt); Pb.append(pb)
            Ut.append(UV[i, j]); Ub.append((uo[i], vo[j]))
            Nn.append(unit(N[i, j] * inset + out * h))
        m = len(e)
        Pe = np.array(Pt + Pb)
        Ne = np.array(Nn + Nn)
        fe = [(a, a + 1, m + a + 1, m + a) for a in range(m - 1)]
        k.emit(Pe, np.array(Ut + Ub), fe, "trim", N=Ne, col=c4)


def planar(o, ua, va, n):
    """PF for plate()/patch() on a plane: P = o + ua*s + va*t."""
    o, ua, va, n = v3(o), v3(ua), v3(va), unit(v3(n))
    return lambda s, t: (o + ua * s + va * t, n)


def face(k, pts, band, uax, vax, out=None, to=None, away=None, u0=0.0, us=1.0, vf=(0.0, 1.0), col=None, vspan=None, vorg=None, mat="trim"):
    """Flat convex polygon mapped to a trim band: U along uax (world metres), band V across its extent along vax."""
    P = np.array([v3(p) for p in pts])
    a, b = P @ unit(v3(uax)), P @ unit(v3(vax))
    b0 = b.min() if vorg is None else vorg
    bs = max((b.max() - b.min()) if vspan is None else vspan, 1e-6)
    va, vb = k.band_v(band, *vf)
    UV = np.stack([u0 + a * us / k.u_m, vb - (b - b0) / bs * (vb - va)], -1)
    cen = P.mean(0)
    kw = {}
    if out is not None:
        kw["face_to"] = cen + unit(v3(out)) * 100.0
    elif to is not None:
        kw["face_to"] = v3(to)
    elif away is not None:
        kw["face_away"] = v3(away)
    k.emit(P, UV, [(0, i, i + 1) for i in range(1, len(P) - 1)], mat, col=col, **kw)


def tile(k, pts, mat="belly", scale=0.5, out=None, to=None, col=None):
    P = np.array([v3(p) for p in pts])
    cen = P.mean(0)
    k.plane(P, mat, scale, col=col, face_to=(cen + unit(v3(out)) * 100.0) if out is not None else to)


def mark(k, name, centre, normal, up, w=None, lift=0.006, col=None):
    """A stencil placard from the marks band (never mirrored: U runs to the viewer's right)."""
    m = MARKS[name]
    w = w or m["m"][0]
    h = w * m["m"][1] / m["m"][0]
    n = unit(v3(normal))
    upv = unit(v3(up) - n * np.dot(v3(up), n))
    rt = np.cross(upv, n)
    c = v3(centre) + n * lift
    P = [c - rt * w / 2 - upv * h / 2, c + rt * w / 2 - upv * h / 2, c + rt * w / 2 + upv * h / 2, c - rt * w / 2 + upv * h / 2]
    v0, v1 = k.band_v("marks")
    UV = [(m["u0"], v1), (m["u1"], v1), (m["u1"], v0), (m["u0"], v0)]
    k.emit(P, UV, [(0, 1, 2, 3)], "trim", N=[n] * 4, col=col)


def glow_box(k, c, s, mat):
    a = k.main.n
    k.box(c, s, {"mat": mat, "vs": 1.0})
    k.no_ao.append((a, k.main.n))


def keep_lit(k, fn):
    a = k.main.n
    fn()
    k.no_ao.append((a, k.main.n))


def tint(v, a=1.0):
    return (v, v, v, a)


# ============================================================================ HULL: base skin
SS = [S0, -4.8, -4.52, -4.2, -3.6, -3.0, -2.5, -2.0, -1.5, -1.0, -0.4, 0.4, 1.2, 2.0, 2.6, 3.0, 3.4, 3.85]


def soot_col(s, t, p):
    """Vertex tint: scorched belly (worst aft and along the keel), soot on the flank behind the nozzles."""
    v = 1.0
    if abs(t) >= 3.0:
        v = 0.92 - 0.3 * float(smooth01((p[2] + 1.0) / 4.0)) * (0.6 + 0.4 * (1.0 - abs(p[0]) / 1.3))
    elif abs(t) >= 2.0:
        v = 0.95 - 0.12 * (abs(t) - 2.0)
    if p[2] > 3.0 and abs(p[0]) > 1.2 and p[1] < 2.5:
        v *= 0.72
    return (v, v, v, 1.0)


for mir in (False, True):
    for seg, tt, band in ((0, [0.0, 0.5, 1.0], "graphite"), (1, [1.0, 1.33, 1.67, 2.0], "panel"), (2, [2.0, 2.5, 3.0], "panel")):
        PF = (lambda sg, mr: (lambda s, t: hull_pn(s, t, sg, mr)))(seg, mir)
        patch(hull, PF, SS, tt, band_uv(hull, band, t0=seg, t1=seg + 1, flip=(seg == 2), u0=0.37 * seg), "trim", colf=soot_col)
    PF = (lambda mr: (lambda s, t: hull_pn(s, t, 3, mr)))(mir)
    patch(hull, PF, SS, [3.0, 3.5, 4.0], lambda s, t, p, i, j: (p[0] * 0.5, p[2] * 0.5), "belly", colf=soot_col)

# nose edge: the thin worn blade that closes the prow
nose = [hull_p(S0, t) for t in (-2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0)]
nose_b = [hull_p(S0, t) for t in (-2.0, -2.5, -3.0, -3.5, 4.0, 3.5, 3.0, 2.5, 2.0)]
Pn = np.array(nose + nose_b)
va, vb = hull.band_v("edge")
hull.emit(Pn, np.stack([Pn[:, 0] / 4.0, np.where(np.arange(len(Pn)) < 9, va, vb)], -1),
          [(i, i + 1, 9 + i + 1, 9 + i) for i in range(8)], "trim", N=np.tile(v3(0, 0, -1), (len(Pn), 1)))

# ============================================================================ HULL: armour plates (layered)
# Bronze over the back and upper flanks, graphite along the lower flanks: (s0, s1[, t0, t1]) per plate.
ROOF = [(-4.56, -3.45, 0.10, 0.95), (-3.40, -2.50, 0.08, 0.95), (-2.45, -1.72, 0.08, 0.95), (-1.67, -0.40, 0.50, 0.95),
        (-0.35, 0.95, 0.50, 0.95), (1.00, 1.95, 0.30, 0.95), (2.00, 3.08, 0.30, 0.95), (3.13, 3.80, 0.30, 0.95)]
UP1 = [(-4.50, -3.55), (-3.50, -2.30), (-2.25, -1.15), (-1.10, 0.20), (0.25, 1.35), (1.40, 2.50), (2.55, 3.78)]
UP2 = [(-4.64, -4.00), (-3.95, -2.90), (-2.85, -1.70), (-1.65, -0.60), (-0.55, 0.75), (0.80, 2.00), (2.05, 3.10), (3.15, 3.80)]
LOW = [(-4.46, -3.30), (-3.25, -2.00), (-1.95, -0.70), (-0.65, 0.70), (0.75, 2.00), (2.05, 3.10), (3.15, 3.78)]
for mir in (False, True):
    def PFs(seg, mr=mir):
        return lambda s, t: hull_pn(s, t, seg, mr)
    for (a, b, t0, t1) in ROOF:
        plate(hull, PFs(0), a, b, t0, t1, col=tint(RNG.uniform(0.9, 1.04)))
    for (a, b) in UP1:
        plate(hull, PFs(1), a, b, 1.05, 1.50, col=tint(RNG.uniform(0.9, 1.04)))
    for (a, b) in UP2:
        v = RNG.uniform(0.9, 1.04) * (0.66 if a > 3.0 else 1.0)
        plate(hull, PFs(1), a, b, 1.54, 1.90, col=tint(v))
    for (a, b) in LOW:
        v = RNG.uniform(0.88, 1.02) * (0.66 if a > 3.0 else 1.0)
        plate(hull, PFs(2), a, b, 2.10, 2.62, col=tint(v), kind="graphite")

# ---- chine moulding (thin gold line right round the ship) and the one cyan light line above it
cs = [3.85, 3.2, 2.4, 1.2, 0.0, -1.0, -2.0, -3.0, -3.8, -4.35, -4.66, -4.83, S0]
path = [hull_p(s, 2.0) for s in cs]
path = path + [p * v3(-1, 1, 1) for p in reversed(path)]
CH = Profile([(-0.035, -0.012), (0.0, 0.032), (0.035, -0.012)], [{"band": "gold", "v": (0.0, 0.5)}, {"band": "gold", "v": (0.5, 1.0)}], smooth=[True])
hull.sweep(np.array(path), CH, B=(0, 1, 0), toward=(0, 1.28, -60))
for mir in (False, True):
    PF = (lambda mr: (lambda s, t: hull_pn(s, t, 1, mr)))(mir)
    keep_lit(hull, lambda: patch(hull, PF, list(np.linspace(-4.42, -0.7, 9)), [1.925, 1.978], band_uv(hull, "slit", t0=1.925, t1=1.978), "trim", h=0.012))

# ---- dorsal canopy: a long, low lancet of cyan glass in a gold frame (a slot, not a windshield)
CS0, CS1 = -1.66, 0.96


def canopy(s):
    u = (s - CS0) / (CS1 - CS0)
    g = math.sin(math.pi * min(max(u, 0.0), 1.0) ** 0.8)
    cw, ch = 0.31 * g ** 0.7, 0.10 * g ** 0.6
    out = []
    for fx, fh in ((1.0, -0.012), (0.84, 0.3), (0.5, 0.82), (0.0, 1.0)):
        x = cw * fx
        out.append((x, roof_y(s, x) + ch * fh, s))
    return out


cst = list(np.linspace(CS0, CS1, 10))
rows = [canopy(s) for s in cst]
G = np.array([[(-r[1][0], r[1][1], r[1][2]), (-r[2][0], r[2][1], r[2][2]), r[3], r[2], r[1]] for r in rows])
va, vb = hull.band_v("glass", 0.08, 0.92)
uvg = np.array([[(s * 1.6 / 4.0, va + (vb - va) * f) for f in (0.0, 0.3, 0.5, 0.7, 1.0)] for s in cst])
keep_lit(hull, lambda: hull.grid(G, "trim", uv=uvg, face_to=(0, 50, -2), col=(1, 1, 1, 0.55)))
for sg in (1, -1):
    Gf = np.array([[(sg * r[0][0], r[0][1], r[0][2]), (sg * r[1][0], r[1][1], r[1][2])] for r in rows])
    va, vb = hull.band_v("gold")
    uvf = np.array([[(s / 4.0, va), (s / 4.0, vb)] for s in cst])
    hull.grid(Gf, "trim", uv=uvf, face_to=(sg * 30, 30, -2))

# ---- dorsal spine with louvres, from the canopy to the stern hood
sp = [0.9, 1.15, 1.6, 2.0, 2.4, 2.8, 3.3, 3.62]
spath = [hull_p(s, 0.0) + v3(0, (-0.11 if i in (0, len(sp) - 1) else -0.01), 0) for i, s in enumerate(sp)]
SP = Profile([(-0.2, 0.0), (-0.15, 0.085), (0.15, 0.085), (0.2, 0.0)],
             [{"band": "bronze_d"}, {"band": "vent"}, {"band": "bronze_d"}], smooth=[False, False])
hull.sweep(np.array(spath), SP, B=(1, 0, 0), toward=(0, 60, 0))
for sg in (1, -1):
    hull.sweep(np.array([p + v3(sg * 0.2, 0.004, 0) for p in spath[1:-1]]),
               Profile([(-0.018, 0.0), (0.0, 0.02), (0.018, 0.0)], {"band": "gold"}, smooth=[True]), B=(1, 0, 0), toward=(0, 60, 0))

# ============================================================================ HULL: stern - transom frame, alcove, shelf
end_t = [3.0, 2.75, 2.5, 2.25, 2.0, 1.75, 1.5, 1.25, 1.0, 0.75, 0.5, 0.25, 0.0]
outer = [hull_p(S1, t, 2 if t >= 2 else (1 if t >= 1 else 0)) for t in end_t]
outer = outer + [p * v3(-1, 1, 1) for p in reversed(outer[:-1])]
outer += [hull_p(S1, -3.5, 3), hull_p(S1, 4.0, 3), hull_p(S1, 3.5, 3)]


def near_rect(p):
    x, y = float(np.clip(p[0], -OW, OW)), float(np.clip(p[1], SILL_Y, LINTEL_Y))
    if abs(x) < OW and SILL_Y < y < LINTEL_Y:      # inside: push to the nearest edge
        d = [OW - abs(x), y - SILL_Y, LINTEL_Y - y]
        i = int(np.argmin(d))
        if i == 0:
            x = math.copysign(OW, x)
        elif i == 1:
            y = SILL_Y
        else:
            y = LINTEL_Y
    return v3(x, y, plane_z(y))


inner = [near_rect(p) for p in outer]
nq = len(outer)
cum = np.concatenate([[0.0], np.cumsum([np.linalg.norm(outer[(i + 1) % nq] - outer[i]) for i in range(nq)])])
va, vb = hull.band_v("armor_s")
Pr, UVr, Fr = [], [], []
for i in range(nq + 1):
    Pr += [outer[i % nq], inner[i % nq]]
    UVr += [(cum[i] / 4.0, va), (cum[i] / 4.0, vb)]
for i in range(nq):
    Fr.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
hull.emit(np.array(Pr), np.array(UVr), Fr, "trim", face_to=v3(0, 1.6, 4.4) + NO * 100.0, col=tint(0.86))
# gold rim round the opening
rim_path = [v3(-OW, SILL_Y, plane_z(SILL_Y)), v3(-OW, LINTEL_Y, plane_z(LINTEL_Y)), v3(OW, LINTEL_Y, plane_z(LINTEL_Y)), v3(OW, SILL_Y, plane_z(SILL_Y))]
hull.sweep(np.array(rim_path), Profile([(-0.045, 0.0), (-0.03, 0.022), (0.03, 0.022), (0.045, 0.0)], {"band": "gold"}, smooth=[True, True]),
           B=tuple(NO), toward=(0, 1.6, 4.3))

# alcove (inward-facing), mapped to the warm-lit cabin band: locker courses, conduit course, inner door
alc0 = hull.main.n
ZB = 2.25
LOCK, COND = (44 / 128.0, 1.0), (0.0, 44 / 128.0)
CEIL_Y, CEIL_Z = 2.62, 4.15
cab = v3(0, 1.7, 3.2)
for i in range(4):
    z0, z1 = ZB + i * (HINGE_Z - ZB) / 4.0, ZB + (i + 1) * (HINGE_Z - ZB) / 4.0
    face(hull, [(-OW, SILL_Y, z1), (OW, SILL_Y, z1), (OW, SILL_Y, z0), (-OW, SILL_Y, z0)], "tread", X, -Z, to=cab, col=(1.0, 0.9, 0.8, 1.0))
for sg in (1, -1):
    x = sg * OW
    for n_, (y0, y1) in enumerate(((SILL_Y, 1.45), (1.45, 2.10))):
        face(hull, [(x, y0, ZB), (x, y0, plane_z(y0)), (x, y1, plane_z(y1)), (x, y1, ZB)], "cabin", Z * (-sg), Y, to=cab, vf=LOCK, u0=0.125 * n_ + 0.03)
    face(hull, [(x, 2.10, ZB), (x, 2.10, plane_z(2.10)), (x, LINTEL_Y, plane_z(LINTEL_Y)), (x, CEIL_Y, CEIL_Z), (x, CEIL_Y, ZB)], "cabin", Z * (-sg), Y, to=cab, vf=COND)
face(hull, [(-OW, CEIL_Y, ZB), (OW, CEIL_Y, ZB), (OW, CEIL_Y, CEIL_Z), (-OW, CEIL_Y, CEIL_Z)], "cabin", X, Z, to=cab, vf=LOCK, col=(1, 1, 1, 0.7))
face(hull, [(-OW, CEIL_Y, CEIL_Z), (OW, CEIL_Y, CEIL_Z), (OW, LINTEL_Y, plane_z(LINTEL_Y)), (-OW, LINTEL_Y, plane_z(LINTEL_Y))], "cabin", X, Z, to=cab, vf=COND, col=(1, 1, 1, 0.8))
for n_, (y0, y1, vf_) in enumerate(((SILL_Y, 1.45, LOCK), (1.45, 2.10, LOCK), (2.10, CEIL_Y, COND))):
    face(hull, [(-OW, y0, ZB), (OW, y0, ZB), (OW, y1, ZB), (-OW, y1, ZB)], "cabin", X, Y, to=cab, vf=vf_, u0=0.0625 * n_)
plate(hull, planar((-0.48, SILL_Y + 0.05, ZB), X, Y, Z), 0.0, 0.96, 0.0, 1.66, name="cabin_door", ns=1, nt=1, h=0.045, flip_u=False)     # inner door
face(hull, [(-0.48, SILL_Y, ZB + 0.003), (0.48, SILL_Y, ZB + 0.003), (0.48, SILL_Y + 0.05, ZB + 0.003), (-0.48, SILL_Y + 0.05, ZB + 0.003)], "gold", X, Y, out=Z)
hull.ao_min.append((alc0, hull.main.n, 0.62))
# warm lamps: ceiling panel, a strip over the shelf, two porch lights under the hood
keep_lit(hull, lambda: face(hull, [(-0.45, CEIL_Y - 0.008, 2.9), (0.45, CEIL_Y - 0.008, 2.9), (0.45, CEIL_Y - 0.008, 3.1), (-0.45, CEIL_Y - 0.008, 3.1)], "warm", X, Z, out=-Y, col=(1, 1, 1, 0.9)))
keep_lit(hull, lambda: face(hull, [(OW - 0.006, 2.14, 3.9), (OW - 0.006, 2.14, 4.3), (OW - 0.006, 2.19, 4.3), (OW - 0.006, 2.19, 3.9)], "warm", Z, Y, out=-X, col=(1, 1, 1, 0.8)))
pc_n = unit(np.cross(X, v3(0, LINTEL_Y - CEIL_Y, plane_z(LINTEL_Y) - CEIL_Z)))
pc_n = pc_n if pc_n[1] < 0 else -pc_n
for sx in (-0.52, 0.52):
    c0 = v3(sx, CEIL_Y, CEIL_Z) + (v3(0, LINTEL_Y, plane_z(LINTEL_Y)) - v3(0, CEIL_Y, CEIL_Z)) * 0.55 + pc_n * 0.006
    dv = unit(v3(0, LINTEL_Y - CEIL_Y, plane_z(LINTEL_Y) - CEIL_Z)) * 0.07
    keep_lit(hull, lambda: face(hull, [c0 - X * 0.2 - dv, c0 + X * 0.2 - dv, c0 + X * 0.2 + dv, c0 - X * 0.2 + dv], "warm", X, dv, out=pc_n, col=(1, 1, 1, 1.0)))
SH = dict(x0=0.58, x1=OW, z0=3.9, z1=4.33, y=1.80)
hull.box(((SH["x0"] + SH["x1"]) / 2, SH["y"] - 0.025, (SH["z0"] + SH["z1"]) / 2), (SH["x1"] - SH["x0"], 0.05, SH["z1"] - SH["z0"]),
         {"+y": "bronze", "*": "gold"}, skip=("+x",))
for z in (SH["z0"] + 0.05, SH["z1"] - 0.05):      # brackets
    for out in (Z, -Z):
        face(hull, [(OW, SH["y"] - 0.05, z), (SH["x0"] + 0.06, SH["y"] - 0.05, z), (OW, SH["y"] - 0.3, z)], "bronze_d", X, Y, out=out)
# hinge barrels on the sill
for x0, x1 in ((-0.86, -0.5), (-0.18, 0.18), (0.5, 0.86)):
    hull.pipe([(x0, SILL_Y - 0.03, HINGE_Z + 0.02), (x1, SILL_Y - 0.03, HINGE_Z + 0.02)], 0.05, "strut", n=6, caps="dark")
# stay anchor lugs on the jambs
STAY_A = v3(0, 1.25, 3.98)
STAY_X = 0.875
for sg in (1, -1):
    hull.box((sg * (OW - 0.04), STAY_A[1], STAY_A[2]), (0.12, 0.12, 0.12), "graphite", bevel=0.015, edge="edge")

# ============================================================================ HULL: engine nacelles
NAC_X, NAC_Y = 2.25, 1.72
NOZ_Z = 3.02      # core nozzle exit
THROAT_Z = 2.45
THROAT_R = 0.30
NSEG = 18
INTAKE_RAKE = 0.42


def nacelle(sg):
    chunk0 = len(hull.main.P)
    c = v3(sg * NAC_X, NAC_Y, 0.0)
    ref = (0, 1, 0)
    L = dict(n=NSEG, axis=(0, 0, 1), ref=ref)
    shell = [(0.405, -0.30), (0.470, -0.22), (0.545, 0.30), (0.580, 1.00), (0.530, 1.03), (0.525, 1.42), (0.575, 1.45),
             (0.535, 2.14), (0.450, 2.17), (0.43, 2.30), (0.385, NOZ_Z), (0.365, NOZ_Z)]
    segs = [{"band": "edge"}, {"band": "armor_s"}, {"band": "armor"}, {"band": "dark"}, {"band": "greeble"}, {"band": "bronze_d"},
            {"band": "armor_s", "v": (1.0, 0.0)}, {"band": "dark"}, {"band": "dark"}, {"band": "nozzle", "v": (0.5, 1.0), "col": tint(0.7)}, {"band": "soot"}]
    hull.lathe(c, shell, segs, smooth=[False] * 10, **L)
    # energy coil wound round the core nozzle, seen through the three gaps between the petals (the arm cannon's coil)
    a0 = hull.main.n
    zc = np.linspace(2.2, 3.0, 6)
    for kx in range(3):
        am = math.radians(60.0 + 120.0 * kx)
        for i in range(5):
            r0, r1 = 0.456 - 0.065 * (zc[i] - 2.2) / 0.8, 0.456 - 0.065 * (zc[i + 1] - 2.2) / 0.8
            hull.lathe(c, [(r0, zc[i]), (r1, zc[i + 1])], [{"band": "coil", "u_span": 0.0625, "col": (1, 1, 1, 0.45)}], n=2, axis=(0, 0, 1), ref=ref,
                       arc=(am - math.radians(13), am + math.radians(13)))
    hull.no_ao.append((a0, hull.main.n))
    # inside the nozzle: ribbed liner, throat glow graded from a hot core to a dull rim, flame-holder ring and
    # six radial vanes in front of it (so it reads as a burner, never as a flat disc), dark centre cone
    a0 = hull.main.n
    ZG = 2.66                                  # the liner glows faintly from here down to the throat
    RG = THROAT_R + (0.365 - THROAT_R) * (ZG - THROAT_Z) / (NOZ_Z - THROAT_Z)
    hull.lathe(c, [(0.365, NOZ_Z), (RG, ZG)], [{"band": "nozzle_in", "u_span": 0.5}], n=NSEG, axis=(0, 0, 1), ref=ref)
    cj = np.array(hull.main.COL[-1], np.float64)
    cj[:, :3] *= (0.42 + 0.58 * np.clip((hull.main.P[-1][:, 2] - ZG) / (NOZ_Z - ZG), 0.0, 1.0))[:, None]
    hull.main.COL[-1] = cj
    a_l = hull.main.n
    hull.lathe(c, [(RG, ZG), (THROAT_R, THROAT_Z)], [{"mat": GLOW_ENGINE, "vs": 1.0}], n=NSEG, axis=(0, 0, 1), ref=ref)
    cj = np.array(hull.main.COL[-1], np.float64)
    cj[:, :3] = (0.30 * np.clip((ZG - hull.main.P[-1][:, 2]) / (ZG - THROAT_Z), 0.0, 1.0))[:, None]
    hull.main.COL[-1] = cj
    i0 = len(hull.main.P)
    hull.lathe(c, [(THROAT_R, THROAT_Z), (0.215, THROAT_Z - 0.02), (0.12, THROAT_Z - 0.04)], [{"mat": GLOW_ENGINE, "vs": 1.0}, {"mat": GLOW_ENGINE, "vs": 1.0}],
               smooth=[True], n=NSEG, axis=(0, 0, 1), ref=ref)
    for j in range(i0, len(hull.main.P)):
        rr = np.hypot(hull.main.P[j][:, 0] - c[0], hull.main.P[j][:, 1] - c[1])
        g = 0.30 + 0.70 * np.clip((THROAT_R - rr) / (THROAT_R - 0.12), 0.0, 1.0) ** 1.5
        cj = np.array(hull.main.COL[j], np.float64)
        cj[:, :3] = g[:, None]
        hull.main.COL[j] = cj
    a1 = hull.main.n
    zv = THROAT_Z + 0.07
    hull.lathe(c, [(0.236, zv), (0.196, zv)], [{"band": "dark", "u_span": 0.25}], n=NSEG, axis=(0, 0, 1), ref=ref)
    for kx in range(6):
        am = math.radians(30.0 + 60.0 * kx)
        rad = v3(0, 1, 0) * math.cos(am) + v3(-1, 0, 0) * math.sin(am)
        tang = v3(-1, 0, 0) * math.cos(am) - v3(0, 1, 0) * math.sin(am)
        for (ra, rb) in ((0.105, 0.198), (0.234, 0.318)):
            q4 = [c + rad * ra - tang * 0.016 + Z * zv, c + rad * ra + tang * 0.016 + Z * zv,
                  c + rad * rb + tang * 0.02 + Z * (zv + 0.03 * (rb > 0.3)), c + rad * rb - tang * 0.02 + Z * (zv + 0.03 * (rb > 0.3))]
            face(hull, q4, "dark", rad, tang, out=Z)
    hull.lathe(c, [(0.13, THROAT_Z - 0.04), (0.09, 2.7), (0.0, 2.94)], [{"band": "soot"}, {"band": "soot"}], smooth=[True], n=10, axis=(0, 0, 1), ref=ref)
    hull.ao_min.append((a0, hull.main.n, 0.5))
    # intake: spinner, fan, dark duct, splitter vane
    hull.lathe(c, [(0.0, -0.06), (0.12, 0.14)], [{"band": "graphite", "u_span": 0.25}], n=10, axis=(0, 0, 1), ref=ref)
    hull.lathe(c, [(0.12, 0.14), (0.335, 0.18), (0.352, -0.10), (0.405, -0.30)], [{"band": "nozzle_in", "u_span": 0.5}, {"band": "dark"}, {"band": "graphite"}],
               smooth=[False, False], n=NSEG, axis=(0, 0, 1), ref=ref)
    hull.box(c + v3(0, 0, -0.06), (0.72, 0.035, 0.40), {"-z": "edge", "*": "graphite"}, skip=("+x", "-x", "+z"))
    # three nozzle petals (the arm cannon's three plates)
    for kx in range(3):
        am = math.radians(120.0 * kx)
        arc = (am - math.radians(51), am + math.radians(51))
        P = dict(n=6, axis=(0, 0, 1), ref=ref, arc=arc)
        prof = [(0.50, 2.12), (0.548, 2.12), (0.535, 2.62), (0.478, 3.15), (0.44, 3.15), (0.492, 2.62), (0.50, 2.12)]
        hull.lathe(c, prof, [{"band": "bronze_d"}, {"band": "nozzle", "v": (0.0, 0.45), "u_span": 0.25}, {"band": "nozzle", "v": (0.45, 1.0), "u_span": 0.25},
                             {"band": "bronze_d", "col": tint(0.75)}, {"band": "dark"}, {"band": "dark"}], smooth=[False] * 5, **P)
        for a in arc:        # petal side edges
            rad = v3(0, 1, 0) * math.cos(a) + v3(-1, 0, 0) * math.sin(a)
            q4 = [c + rad * r_ + Z * z_ for (r_, z_) in prof[:-1]]
            tang = v3(-1, 0, 0) * math.cos(a) - v3(0, 1, 0) * math.sin(a)
            face(hull, q4, "bronze_d", Z, rad, out=tang * (1 if a == arc[1] else -1), col=tint(0.8))
    # pylon fairing to the hull flank
    y0, y1 = NAC_Y - 0.2, NAC_Y + 0.24
    xi, xo = 1.48, NAC_X - 0.2
    for (yy, out) in ((y1, Y), (y0, -Y)):
        face(hull, [(sg * xi, yy, 0.05), (sg * xo, yy - 0.02, 0.2), (sg * xo, yy - 0.02, 2.5), (sg * xi, yy, 2.8)], "bronze", Z, X, out=out, col=tint(0.8))
    face(hull, [(sg * xi, y0, 0.05), (sg * xo, y0 - 0.02, 0.2), (sg * xo, y1 - 0.02, 0.2), (sg * xi, y1, 0.05)], "bronze_d", X, Y, out=-Z)
    face(hull, [(sg * xi, y0, 2.8), (sg * xo, y0 - 0.02, 2.5), (sg * xo, y1 - 0.02, 2.5), (sg * xi, y1, 2.8)], "soot", X, Y, out=Z)
    # rake the intake: the inboard lip reaches forward (shear of everything ahead of z = 0.3)
    for P in hull.main.P[chunk0:]:
        inb = np.clip(((NAC_X + 0.58) - np.abs(P[:, 0])) / 1.16, 0.0, 1.0)
        P[:, 2] -= INTAKE_RAKE * smooth01((0.8 - P[:, 2]) / 1.1) * inb


for sg in (1, -1):
    nacelle(sg)

# ============================================================================ HULL: wings, ventral fins, tail fins
W_ROOT = dict(x=2.72, yc=1.66, th=0.20, zl=-0.16, zt=2.86)
W_TIP = dict(x=3.78, yc=1.45, th=0.10, zl=0.86, zt=2.98)


def wing_sec(f):
    d = {k_: W_ROOT[k_] + (W_TIP[k_] - W_ROOT[k_]) * f for k_ in W_ROOT}
    x, yc, th, zl, zt = d["x"], d["yc"], d["th"], d["zl"], d["zt"]
    return dict(le=v3(x, yc, zl), t1=v3(x, yc + th / 2, zl + 0.24), t2=v3(x, yc + th / 2, zt - 0.36), te_t=v3(x, yc + 0.02, zt),
                te_b=v3(x, yc - 0.02, zt), b2=v3(x, yc - th / 2, zt - 0.36), b1=v3(x, yc - th / 2, zl + 0.24))


def wing(sg):
    M = v3(sg, 1, 1)
    S = [wing_sec(f) for f in (0.0, 0.5, 1.0)]
    for i in range(2):
        a, b = S[i], S[i + 1]
        # top: leading bevel with a worn edge strip, two plate rows, louvred trailing strip
        face(hull, [a["le"] * M, a["t1"] * M, b["t1"] * M, b["le"] * M], "bronze", Z, X * sg, out=v3(0, 1, -0.4))
        e0, e1 = a["le"] + (a["t1"] - a["le"]) * 0.2, b["le"] + (b["t1"] - b["le"]) * 0.2
        face(hull, [(a["le"] + v3(0, 0.004, -0.004)) * M, (e0 + v3(0, 0.006, 0)) * M, (e1 + v3(0, 0.006, 0)) * M, (b["le"] + v3(0, 0.004, -0.004)) * M], "edge", X * sg, Z, out=v3(0, 1, -0.4))
        va, vb = hull.band_v("armor_s")
        P4 = np.array([a["t1"] * M, a["t2"] * M, b["t2"] * M, b["t1"] * M])
        uo = 0.31 * i + (0.5 if sg < 0 else 0.0)
        UV = [(uo + a["t1"][2] / 4.0, va), (uo + a["t2"][2] / 4.0, va), (uo + b["t2"][2] / 4.0, vb), (uo + b["t1"][2] / 4.0, vb)]
        hull.emit(P4, UV, [(0, 1, 2, 3)], "trim", face_to=P4.mean(0) + Y * 100, col=tint(0.94 if i else 1.0))
        face(hull, [a["t2"] * M, a["te_t"] * M, b["te_t"] * M, b["t2"] * M], "vent", X * sg, Z, out=v3(0, 1, 0.3))
        face(hull, [a["te_t"] * M, a["te_b"] * M, b["te_b"] * M, b["te_t"] * M], "dark", X, Y, out=Z)
        for (p_, q_, out) in (("le", "b1", v3(0, -1, -0.4)), ("b1", "b2", -Y), ("b2", "te_b", v3(0, -1, 0.3))):     # underside: heat tiles
            tile(hull, [a[p_] * M, a[q_] * M, b[q_] * M, b[p_] * M], out=out, col=tint(0.85))


def ventral_fin(sg):
    """Swept blade turned down from the wing tip (fills the wing's collision box with something that reads solid)."""
    ys = [1.52, 1.10, 0.42]
    zf = [0.80, 1.22, 1.94]
    zr = [3.02, 2.94, 2.60]
    th = [0.05, 0.042, 0.018]
    M = v3(sg, 1, 1)
    CANT = 0.17

    def xc(y):
        return 3.78 + (1.52 - y) * CANT
    nrm = unit(v3(1.0, CANT, 0.0))
    up = unit(v3(-CANT, 1.0, 0.0))            # up along the blade
    spec = [("armor_s", (0.0, 1.0), 0.96), ("panel", (0.0, 1.0), 0.92)]
    for i in range(2):
        for side in (1, -1):
            def P(yi, z, sd=side):
                return (v3(xc(ys[yi]), ys[yi], z) + nrm * sd * th[yi]) * M
            q4 = [P(i + 1, zf[i + 1]), P(i + 1, zr[i + 1]), P(i, zr[i]), P(i, zf[i])]
            band = spec[i][0] if side > 0 else "panel"
            face(hull, q4, band, Z * (-sg * side), up * M, out=nrm * side * M, u0=0.3 * i + 0.11, col=tint(spec[i][2] if side > 0 else 0.78),
                 vf=(0.0, 1.0) if side > 0 else (1.0, 0.0))
        for (zz, zdir, band) in ((zf, -1.0, "edge"), (zr, 1.0, "graphite")):
            q4 = [(v3(xc(ys[i + 1]), ys[i + 1], zz[i + 1]) - nrm * th[i + 1]) * M, (v3(xc(ys[i + 1]), ys[i + 1], zz[i + 1]) + nrm * th[i + 1]) * M,
                  (v3(xc(ys[i]), ys[i], zz[i]) + nrm * th[i]) * M, (v3(xc(ys[i]), ys[i], zz[i]) - nrm * th[i]) * M]
            edge_dir = unit(v3(0, ys[i] - ys[i + 1], zz[i] - zz[i + 1]))
            out = unit(np.cross(nrm, edge_dir))
            out = out if out[2] * zdir > 0 else -out
            face(hull, q4, band, X, Y, out=out * M)
    face(hull, [(v3(xc(ys[0]), ys[0], zf[0]) - nrm * th[0]) * M, (v3(xc(ys[0]), ys[0], zf[0]) + nrm * th[0]) * M,
                (v3(xc(ys[0]), ys[0], zr[0]) + nrm * th[0]) * M, (v3(xc(ys[0]), ys[0], zr[0]) - nrm * th[0]) * M], "bronze_d", Z, X, out=Y)
    face(hull, [(v3(xc(ys[2]), ys[2], zf[2]) - nrm * th[2]) * M, (v3(xc(ys[2]), ys[2], zf[2]) + nrm * th[2]) * M,
                (v3(xc(ys[2]), ys[2], zr[2]) + nrm * th[2]) * M, (v3(xc(ys[2]), ys[2], zr[2]) - nrm * th[2]) * M], "edge", Z, X, out=-Y)
    # the painted cyan line along the break, and the hull number
    yl0, yl1 = 1.06, 1.14
    face(hull, [(v3(xc(yl0), yl0, 1.18) + nrm * 0.049) * M, (v3(xc(yl0), yl0, 2.92) + nrm * 0.049) * M, (v3(xc(yl1), yl1, 2.93) + nrm * 0.049) * M,
                (v3(xc(yl1), yl1, 1.08) + nrm * 0.049) * M], "pinline", Z * (-sg), up * M, out=nrm * M)
    mark(hull, "hull_no", (v3(xc(1.33), 1.33, 2.05) + nrm * 0.051) * M, nrm * M, up * M, w=0.6)


def tail_fin(sg):
    root = dict(x=NAC_X, y=2.22, zl=1.30, zt=3.02, th=0.06)
    tip = dict(x=NAC_X + 0.62, y=3.54, zl=2.62, zt=3.38, th=0.022)
    fr_ = [0.0, 0.55, 0.64, 1.0]
    bands = ["panel", "pinline", "armor_s"]

    def st(f):
        return {k_: root[k_] + (tip[k_] - root[k_]) * f for k_ in root}
    lean = unit(v3(tip["x"] - root["x"], tip["y"] - root["y"], 0))
    nrm = v3(lean[1], -lean[0], 0)        # starboard face normal
    M = v3(sg, 1, 1)
    for i in range(3):
        a, b = st(fr_[i]), st(fr_[i + 1])
        for side in (1, -1):
            def P(d, z, sd=side):
                return (v3(d["x"], d["y"], z) + nrm * sd * d["th"]) * M
            q4 = [P(a, a["zl"] + 0.07), P(a, a["zt"]), P(b, b["zt"]), P(b, b["zl"] + 0.07)]
            face(hull, q4, bands[i], Z * (-sg * side), lean * M, out=nrm * side * M, u0=0.4 * i + 0.2 * (side > 0), col=tint(0.95 if side > 0 else 0.86))
            q4 = [P(a, a["zl"]), P(a, a["zl"] + 0.07), P(b, b["zl"] + 0.07), P(b, b["zl"])]      # gold leading edge
            face(hull, q4, "gold", lean * M, Z, out=(nrm * side + v3(0, 0, -1.2)) * M)
        q4 = [(v3(a["x"], a["y"], a["zt"]) - nrm * a["th"]) * M, (v3(a["x"], a["y"], a["zt"]) + nrm * a["th"]) * M,
              (v3(b["x"], b["y"], b["zt"]) + nrm * b["th"]) * M, (v3(b["x"], b["y"], b["zt"]) - nrm * b["th"]) * M]
        face(hull, q4, "graphite", X, Y, out=Z)
    t = st(1.0)
    face(hull, [(v3(t["x"], t["y"], t["zl"]) - nrm * t["th"]) * M, (v3(t["x"], t["y"], t["zl"]) + nrm * t["th"]) * M,
                (v3(t["x"], t["y"], t["zt"]) + nrm * t["th"]) * M, (v3(t["x"], t["y"], t["zt"]) - nrm * t["th"]) * M], "edge", Z, X, out=Y)
    glow_box(hull, v3(sg * t["x"], t["y"] + 0.02, t["zt"] - 0.1), (0.07, 0.06, 0.16), GLOW_NAV_A)
    hull.box((sg * NAC_X, 2.25, 2.12), (0.2, 0.12, 1.7), "bronze_d", bevel=0.03, edge="edge")     # root fairing


for sg in (1, -1):
    wing(sg)
    ventral_fin(sg)
    tail_fin(sg)

# ============================================================================ HULL: small things with jobs
# chin gun under the nose
cg = v3(0, fr(-3.72)["yb"] - 0.02, -3.72)
hull.lathe(cg + v3(0, 0.02, 0), [(0.0, -0.24), (0.2, -0.16), (0.26, 0.0), (0.2, 0.16), (0.0, 0.24)],
           [{"band": "bronze_d"}, {"band": "armor_s", "u_span": 0.5}, {"band": "armor_s", "u_span": 0.5, "v": (1.0, 0.0)}, {"band": "bronze_d"}],
           smooth=[True, True, True], n=10, axis=(1, 0, 0), ref=(0, 0, -1), arc=(-math.pi / 2, math.pi / 2))
for sx in (-0.09, 0.09):
    hull.pipe([cg + v3(sx, -0.1, -0.1), cg + v3(sx, -0.1, -1.05)], 0.032, "strut", n=6, caps="dark")
    hull.pipe([cg + v3(sx, -0.1, -0.92), cg + v3(sx, -0.1, -1.1)], 0.045, "bronze_d", n=6, caps="dark")
# under-wing hard points with slim pods
for sg in (1, -1):
    px, py, pz = sg * 3.2, 1.25, 1.5
    hull.box((px, py + 0.14, pz), (0.07, 0.22, 0.7), "graphite", bevel=0.015, edge="edge")
    hull.lathe((px, py, pz), [(0.0, -0.78), (0.07, -0.6), (0.1, -0.3), (0.1, 0.45), (0.075, 0.6), (0.0, 0.62)],
               [{"band": "edge", "u_span": 0.25}, {"band": "bronze", "u_span": 0.25}, {"band": "armor_s", "u_span": 0.25}, {"band": "bronze_d", "u_span": 0.25}, {"band": "dark"}],
               smooth=[True, False, False, False], n=8, axis=(0, 0, 1), ref=(0, 1, 0))
# antenna mast and whip on the stern hood, beacons on the mast and the belly
mb = hull_p(3.3, 0.0)
hull.box(mb + v3(0, 0.2, 0.25), (0.03, 0.42, 0.22), "graphite", bevel=0.008, edge="edge",
         basis=np.array([[1, 0, 0], [0, 1, 0.45], [0, -0.45, 1]]).T / np.array([1, math.hypot(1, 0.45), math.hypot(1, 0.45)]))
hull.pipe([mb + v3(0.32, 0.02, -0.2), mb + v3(0.32, 0.75, 0.02)], 0.011, "piston", n=5, caps="dark")
glow_box(hull, mb + v3(0, 0.43, 0.37), (0.05, 0.05, 0.07), GLOW_NAV_B)
glow_box(hull, v3(0, fr(0.6)["yb"] - 0.03, 0.6), (0.1, 0.05, 0.14), GLOW_NAV_B)
# sensor blister, starboard side of the glacis only (asymmetry on purpose: the prow must not read as a face)
bp, bn = hull_pn(-2.9, 1.3, 1)
bt = unit(np.cross(bn, X))
bt = bt if bt[2] < 0 else -bt
bs = unit(np.cross(bt, bn))
Bb = np.stack([bs, bn, bt], -1)
hull.box(bp + bn * 0.035, (0.2, 0.09, 0.62), {"+y": "graphite", "*": "bronze_d"}, basis=Bb, bevel=0.03, edge="edge", skip=("-y",))
for kx in range(3):
    lc = bp + bn * 0.083 + bt * (0.18 - 0.18 * kx)
    keep_lit(hull, lambda: face(hull, [lc - bs * 0.035 - bt * 0.035, lc + bs * 0.035 - bt * 0.035, lc + bs * 0.035 + bt * 0.035, lc - bs * 0.035 + bt * 0.035],
                                "slit", bt, bs, out=bn, vf=(0.3, 0.7), col=(1, 1, 1, 0.8)))
# nose gear bay
nb = fr(-2.9)["yb"]
face(hull, [(-0.24, nb - 0.006, -3.35), (0.24, nb - 0.006, -3.35), (0.24, nb - 0.004, -2.45), (-0.24, nb - 0.004, -2.45)], "greeble", Z, X, out=-Y)
# service placards
pp, pn = hull_pn(-1.75, 1.28, 1)
mark(hull, "tally", pp + pn * 0.034, pn, Y, w=0.46)
pp, pn = hull_pn(-3.2, 1.28, 1)
mark(hull, "lift", pp + pn * 0.034, pn, Y, w=0.36)
pp, pn = hull_pn(-3.2, 1.28, 1, True)
mark(hull, "lift", pp + pn * 0.034, pn, Y, w=0.36)
mark(hull, "coolant", v3(NAC_X, NAC_Y + 0.582, 0.72), Y, -Z, w=0.46)
mark(hull, "coolant", v3(-NAC_X, NAC_Y + 0.582, 0.72), Y, -Z, w=0.46)
wm = (wing_sec(0.5)["t1"] + wing_sec(0.5)["t2"]) / 2 + v3(0, 0.008, 0.5)
mark(hull, "no_step", wm, Y, -Z, w=0.5)
mark(hull, "no_step", wm * v3(-1, 1, 1), Y, -Z, w=0.5)

# ============================================================================ RAMP (closed pose; pivot = hinge)
HINGE = v3(0, SILL_Y, HINGE_Z)
RW, RTH = 0.93, 0.07
KERB = 0.11


def rp(x, l, d=0.0):
    """Ramp-local point: x across, l along from the hinge, d toward the inside of the ship."""
    return HINGE + X * x + DL * l - NO * d


for i in range(5):
    l0, l1 = i * RAMP_LEN / 5.0, (i + 1) * RAMP_LEN / 5.0
    face(ramp, [rp(-RW + KERB, l0, RTH), rp(RW - KERB, l0, RTH), rp(RW - KERB, l1, RTH), rp(-RW + KERB, l1, RTH)], "tread", X, DL, out=-NO)
for sg in (1, -1):
    Bm = np.stack([X, -NO, DL], -1)
    ramp.box(rp(sg * (RW - KERB / 2), RAMP_LEN / 2, RTH + 0.02), (KERB, 0.085, RAMP_LEN), {"+y": "bronze", "*": "graphite"}, basis=Bm, bevel=0.012, edge="edge", skip=("-y",))
    face(ramp, [rp(sg * RW, 0, 0), rp(sg * RW, RAMP_LEN, 0), rp(sg * RW, RAMP_LEN, RTH), rp(sg * RW, 0, RTH)], "graphite", DL, NO, out=X * sg)
face(ramp, [rp(-RW, RAMP_LEN, 0), rp(RW, RAMP_LEN, 0), rp(RW, RAMP_LEN, RTH + 0.045), rp(-RW, RAMP_LEN, RTH + 0.045)], "rubber", X, NO, out=DL)
face(ramp, [rp(-RW, 0, 0), rp(RW, 0, 0), rp(RW, RAMP_LEN, 0), rp(-RW, RAMP_LEN, 0)], "graphite", X, DL, out=NO, vspan=0.5)
PFr = planar(rp(-RW, 0, 0), X, DL, NO)
for (a, b, c0, c1) in ((0.02, 0.91, 0.03, 0.93), (0.95, 1.84, 0.03, 0.93), (0.02, 0.62, 0.97, 1.87), (0.66, 1.84, 0.97, 1.87)):
    plate(ramp, PFr, a, b, c0, c1, h=0.028, col=tint(RNG.uniform(0.74, 0.86)))

# ============================================================================ STAYS (modelled along +Z from the hull anchors)
RAMP_ANCHOR_L, RAMP_ANCHOR_D = 1.10, RTH + 0.075       # where the stays meet the ramp kerbs
OPEN_DEG = 83.9


def ramp_anchor(deg):
    a = math.radians(deg)
    p = DL * RAMP_ANCHOR_L - NO * RAMP_ANCHOR_D          # relative to the hinge, closed pose
    c, s_ = math.cos(a), math.sin(a)
    return HINGE + v3(0, p[1] * c - p[2] * s_, p[1] * s_ + p[2] * c)


STAY_LEN = float(np.linalg.norm(ramp_anchor(OPEN_DEG) - STAY_A))
for sg in (1, -1):
    o = STAY_A + X * (sg * STAY_X)
    stays.pipe([o, o + Z * (STAY_LEN * 0.56)], 0.036, "strut", n=6, caps="dark")
    stays.pipe([o + Z * (STAY_LEN * 0.5), o + Z * STAY_LEN], 0.021, "piston", n=6, caps="dark")
    stays.box(o + Z * (STAY_LEN - 0.02), (0.07, 0.07, 0.08), "graphite")
    stays.box(o + Z * 0.0, (0.085, 0.085, 0.09), "graphite")

# ============================================================================ GEAR
def leg(c, top, r=0.075, door=None, brace=None):
    """One landing leg: sleeve, polished piston, pad, drag brace, hydraulic hose, bay door."""
    x, z = c
    gear.pipe([(x, top + 0.12, z), (x, 0.50, z)], r, "strut", n=8, caps="dark")
    gear.lathe((x, 0.47, z), [(r, 0.0), (r + 0.03, 0.0), (r + 0.03, 0.07), (r, 0.07)], [{"band": "edge"}, {"band": "bronze", "u_span": 0.25}, {"band": "edge"}], n=8)
    gear.pipe([(x, 0.52, z), (x, 0.13, z)], r * 0.6, "piston", n=8, caps="dark")
    gear.lathe((x, 0.0, z), [(0.0, 0.0), (0.27, 0.0), (0.3, 0.035), (0.26, 0.085), (0.12, 0.13), (0.1, 0.17), (0.0, 0.17)],
               [{"band": "rubber"}, {"band": "rubber"}, {"band": "bronze", "u_span": 0.5}, {"band": "graphite", "u_span": 0.5}, {"band": "edge"}, {"band": "graphite"}],
               smooth=[False] * 5, n=10)
    if brace is not None:
        gear.pipe([(x, 0.56, z), (x + brace[0], top + 0.1, z + brace[1])], 0.032, "strut", n=6, caps="dark")
        gear.pipe([(x + brace[0] * 0.5, 0.2 + (top - 0.2) * 0.55, z + brace[1] * 0.5), (x, 0.17, z + brace[1] * 0.12)], 0.018, "piston", n=5, caps="dark")
    hz = z - 0.09
    gear.pipe([(x + 0.05, top + 0.1, hz), (x + 0.1, top * 0.55 + 0.2, hz - 0.05), (x + 0.11, 0.36, hz - 0.02), (x + 0.04, 0.16, hz + 0.02)], 0.016, "hose", n=5, bend=0.12, caps="dark")
    if door is not None:
        dx, dz, w, h = door
        o = v3(x + dx, top + 0.06, z + dz)
        dn = unit(v3(math.copysign(1.0, dx), -0.35, 0.0))
        ua = Z
        va2 = unit(np.cross(ua, dn))
        if va2[1] > 0:
            va2 = -va2
        plate(gear, planar(o - ua * w / 2, ua, va2, dn), 0.0, w, 0.0, h, h=0.02, ns=1, nt=1, col=tint(0.9), kind="graphite")
        face(gear, [o - ua * w / 2, o + ua * w / 2, o + ua * w / 2 + va2 * h, o - ua * w / 2 + va2 * h], "graphite", ua, va2, out=-dn, col=tint(0.7))


NOSE_GEAR = (0.0, -2.9)
MAIN_GEAR = (NAC_X, 1.25)
leg(NOSE_GEAR, fr(-2.9)["yb"], r=0.07, door=(0.3, 0.0, 0.7, 0.34), brace=(0.0, 0.55))
for sg in (1, -1):
    leg((sg * MAIN_GEAR[0], MAIN_GEAR[1]), NAC_Y - 0.56, r=0.085, door=(sg * 0.34, 0.0, 0.8, 0.4), brace=(0.0, -0.6))

# ============================================================================ export
PARTS = [{"name": "Hull", "kit": hull}, {"name": "Gear", "kit": gear, "parent": "Hull"},
         {"name": "Ramp", "kit": ramp, "pivot": tuple(HINGE)}, {"name": "Stays", "kit": stays, "pivot": tuple(STAY_A)}]


def stay_pose(deg):
    """(rotation about X, scale along Z) of the Stays node for a ramp angle."""
    d = ramp_anchor(deg) - STAY_A
    return math.atan2(-d[1], d[2]), float(np.hypot(d[1], d[2])) / STAY_LEN


def prebake_ao(samples=64, strength=0.58, distance=1.1, floor=0.50):
    """AO into vertex colour with the ramp OPEN and the stays posed (prop.export_prop
    bakes the glb's neutral pose, which would black out the alcove). Glow and
    emissive strips are left unshaded."""
    import bpy
    import prop
    from bake import g2b
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    srx, ssz = stay_pose(OPEN_DEG)
    pose = {"Ramp": (math.radians(OPEN_DEG), 1.0), "Stays": (srx, ssz)}
    objs = {}
    for p in PARTS:
        arr = p["kit"].main.arrays()
        pivot = np.asarray(p.get("pivot", (0, 0, 0)), np.float64)
        ob = prop._mesh_object(p["name"], arr, pivot)
        ob.location = g2b(pivot)
        rx, sz = pose.get(p["name"], (0.0, 1.0))
        ob.rotation_euler = (rx, 0.0, 0.0)
        ob.scale = (1.0, sz, 1.0)
        objs[p["name"]] = (ob, p["kit"], arr)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    w = bpy.data.worlds.new("w")
    scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    w.light_settings.distance = distance
    gm = bpy.data.meshes.new("ground")
    gm.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
    scene.collection.objects.link(bpy.data.objects.new("ground", gm))
    scene.render.bake.target = "VERTEX_COLORS"
    for nm, (ob, k, arr) in objs.items():
        me = ob.data
        for m in me.materials:
            m.use_nodes = True
        me.color_attributes.active_color = me.color_attributes["AO"]
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.bake(type="AO")
        n = len(me.vertices)
        aoc = np.empty(n * 4, np.float32)
        me.color_attributes["AO"].data.foreach_get("color", aoc)
        occ = 1.0 - strength * (1.0 - np.clip(aoc.reshape(n, 4)[:, :1], 0, 1))
        keep = np.zeros(n, bool)
        for a, b in k.no_ao:
            keep[a:b] = True
        for i, mname in enumerate(arr["mats"]):
            if mname.startswith("glow"):
                keep[np.unique(arr["F"][arr["MID"] == i])] = True
        occ[keep] = 1.0
        for a, b, fl in k.ao_min:
            occ[a:b] = np.maximum(occ[a:b], fl)
        # vertex AO goes black wherever a vertex is buried in its neighbour (rod ends, plate skirts): keep a floor
        occ = np.maximum(occ, getattr(k, "ao_floor", floor))
        occ[keep] = 1.0
        col = arr["COL"].copy()
        q = np.percentile(occ, [5, 25, 50, 75, 95])
        print("  AO %-6s mean %.2f  q5/25/50/75/95 %s  tint mean %.2f" % (nm, occ.mean(), np.round(q, 2), col[:, :3].mean()))
        col[:, :3] *= occ
        k.main.COL = [col]
    print("AO prebake done")


if __name__ == "__main__":
    from prop import export_prop
    total = 0
    for p in PARTS:
        st_ = p["kit"].stats()
        total += st_["main_tris"]
        print(p["name"], st_["main_tris"], st_["mats"])
    print("TOTAL tris", total)
    if not NOAO:
        prebake_ao(SAMPLES)
    srx, ssz = stay_pose(OPEN_DEG)
    crx, csz = stay_pose(0.0)
    fx = [{"kind": "engine", "pos": [sg * NAC_X, NAC_Y, NOZ_Z], "dir": [0, 0, 1], "radius": 0.36, "throat": [sg * NAC_X, NAC_Y, THROAT_Z]} for sg in (1, -1)]
    fx.append({"kind": "lamp_shelf", "pos": [0.9, SH["y"], 4.2], "dir": [0, 1, 0]})
    extra = {
        "ramp": {"hinge": list(map(float, HINGE)), "open_deg": OPEN_DEG, "length": RAMP_LEN, "half_width": RW,
                 "foot": list(map(float, HINGE + v3(0, DL[1] * math.cos(math.radians(OPEN_DEG)) - DL[2] * math.sin(math.radians(OPEN_DEG)),
                                                  DL[1] * math.sin(math.radians(OPEN_DEG)) + DL[2] * math.cos(math.radians(OPEN_DEG))) * RAMP_LEN))},
        "stays": {"pivot": list(map(float, STAY_A)), "length": STAY_LEN, "ramp_anchor": [RAMP_ANCHOR_L, RAMP_ANCHOR_D],
                  "open": [srx, ssz], "closed": [crx, csz]},
        "gear": {"nose": list(NOSE_GEAR), "main": [MAIN_GEAR[0], MAIN_GEAR[1]]},
        "materials": {"engine": GLOW_ENGINE, "nav_a": GLOW_NAV_A, "nav_b": GLOW_NAV_B},
        "collision": [{"centre": [0, 1.9, -0.3], "size": [3.4, 2.6, 8.6]}, {"centre": [0, 1.5, 1.2], "size": [7.6, 0.5, 3.2]}],
    }
    export_prop("gunship", PARTS, ao=False, fx=fx, extra=extra)
