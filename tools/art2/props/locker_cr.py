"""Crusader ready-use locker (CLAUDE PROPOSAL look): the wall locker a soldier
stands at to reload missiles (arms), recharge energy (aid) or both (muster).
An aumbry: a steel wall cabinet under a pointed gable with a lit pointed niche
that shows what it holds, a row of status lamps up each side and a tread step
with a lamp strip in front. One model, three kinds: the script shows the stock
for its kind and gives every lamp the kind's colour.

    python3 tools/art2/props/locker_cr.py [--noao]
writes assets/art2/props/locker_cr.glb/.json. Origin on the floor at the wall,
faces +z; fits the box of scripts/prologue/station.gd (1.5 wide, 2.4 high,
0.4 deep, with its 0.5 m step in front).
Nodes: "Body" (carcass, cr_trim), "Body_decals" (status lamp glass, material
lamps_cr_trim: the script recolours it), "Glow" (niche window and step strip,
glow_ffffff_2: the script recolours it), "StockArms" / "StockAid" /
"StockMuster" (what stands in the niche; parked above the model in the file so
their baked shading is clean: the script puts the one it shows at the origin).
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit, arch_pts

W, D = 1.5, 0.36                 # carcass width and depth
HW = W / 2
Y_STEP = 0.24                    # top of the step
Y_SILL, Y_SPRING, Y_APEX = 1.0, 1.60, 1.94      # the niche: sill, springing, apex
NHW = 0.44                       # niche half width
Y_TOP, Y_PEAK = 2.04, 2.4        # carcass top, gable peak
Z_BACK = 0.10                    # back of the niche
PIL = 0.60                       # pilasters run from here to the edge
PZ = 0.03                        # and stand this proud
GLOW = "glow_ffffff_2"
LAMP_LIFT = 0.004


def poly(k, pts, band, face_to, col=None, f=(0.0, 1.0), target=None, mat=None):
    """Flat convex polygon on a plain trim band (planar mapping)."""
    P = np.array(pts, np.float64)
    n = unit(np.cross(P[1] - P[0], P[2] - P[0]))
    au = unit(P[1] - P[0])
    av = np.cross(n, au)
    faces = [(0, i, i + 1) for i in range(1, len(P) - 1)]
    if mat is not None:
        UV = np.stack([P @ au, P @ av], -1)
        k.emit(P, UV, faces, mat, face_to=face_to, col=col, target=target)
        return
    va, vb = k.band_v(band, *f)
    s = P @ av
    t = (s - s.min()) / max(s.max() - s.min(), 1e-6)
    UV = np.stack([(P @ au - (P @ au).min()) / k.u_m, va + (vb - va) * t], -1)
    k.emit(P, UV, faces, "trim", face_to=face_to, col=col, target=target)


def niche_outline():
    """The opening, anticlockwise seen from the front: sill corners, jambs, arch."""
    arc = [(x, Y_SPRING + y) for x, y in arch_pts(2 * NHW, Y_APEX - Y_SPRING, n=5)]      # left springing -> apex -> right
    return [(-NHW, Y_SILL)] + arc + [(NHW, Y_SILL)]


def build_body():
    k, kg = Kit(), Kit()
    front = v3(0, 1.2, 5)
    # ---------------- the step: tread plate, hazard nosing, a lamp strip let into its top
    sz0, sz1 = D - 0.01, 0.85
    k.quad((-HW, Y_STEP, sz1), (HW, Y_STEP, sz1), (HW, Y_STEP, sz0), (-HW, Y_STEP, sz0), {"band": "tread", "us": 2.0, "v": (0.0, 1.0)}, face_to=(0, 5, 0.6))
    k.quad((-HW, 0.0, sz1), (HW, 0.0, sz1), (HW, Y_STEP, sz1), (-HW, Y_STEP, sz1), {"band": "hazard", "us": 1.0}, face_to=(0, 0.1, 5))
    for sx in (-1, 1):
        k.quad((sx * HW, 0.0, sz0), (sx * HW, 0.0, sz1), (sx * HW, Y_STEP, sz1), (sx * HW, Y_STEP, sz0), "steel_dark", face_to=(sx * 5, 0.1, 0.6))
    # the strip: a shallow brass tray across the step, its glass in the Glow part
    tz0, tz1 = 0.50, 0.62
    k.box((0, Y_STEP + 0.006, (tz0 + tz1) / 2), (1.26, 0.012, tz1 - tz0 + 0.04), "brass", skip=("-y",))
    kg.emit([(-0.61, Y_STEP + 0.0135, tz1), (0.61, Y_STEP + 0.0135, tz1), (0.61, Y_STEP + 0.0135, tz0), (-0.61, Y_STEP + 0.0135, tz0)],
            [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 1, 2, 3)], GLOW, face_to=(0, 5, 0.56))
    # ---------------- carcass sides and top
    for sx in (-1, 1):
        k.quad((sx * HW, 0.0, 0.0), (sx * HW, 0.0, D), (sx * HW, Y_TOP, D), (sx * HW, Y_TOP, 0.0), {"band": "strake", "us": 1.0}, face_to=(sx * 5, 1.0, 0.2))
    # ---------------- front, below the niche: kick, vent apron, brass line, sill rail
    y = Y_STEP - 0.02
    for band, h, us, proud in (("steel_dark", 0.10, 1.0, 0.0), ("vent", 0.46, 0.5 * 4.0 / (2 * PIL), 0.0), ("brass", 0.045, 1.0, 0.012), ("rivet_strip", Y_SILL - (Y_STEP - 0.02) - 0.605, 1.0, 0.0)):
        z = D + proud
        k.quad((-PIL, y, z), (PIL, y, z), (PIL, y + h, z), (-PIL, y + h, z), {"band": band, "us": us}, face_to=front)
        if proud:
            k.quad((-PIL, y + h, z), (PIL, y + h, z), (PIL, y + h, D), (-PIL, y + h, D), "brass", face_to=(0, y + 5, D))
            k.quad((-PIL, y, D), (PIL, y, D), (PIL, y, z), (-PIL, y, z), "steel_dark", face_to=(0, y - 5, D))
        y += h
    # ---------------- pilasters: a column of status lamps each side (glass recoloured by the script)
    for sx in (-1, 1):
        x0, x1 = sx * PIL, sx * HW
        z = D + PZ
        lo, hi = Y_STEP - 0.02, Y_TOP
        # a plain steel footing and cap, the lamp run between
        la, lb = 0.62, 1.82
        k.quad((min(x0, x1), lo, z), (max(x0, x1), lo, z), (max(x0, x1), la, z), (min(x0, x1), la, z), {"band": "rib_steel", "us": 1.0}, face_to=front)
        k.quad((min(x0, x1), lb, z), (max(x0, x1), lb, z), (max(x0, x1), hi, z), (min(x0, x1), hi, z), {"band": "rib_brass", "us": 1.0}, face_to=front)
        # lamp run: the light_bar band turned upright (U runs up), four capsules
        for tgt, lift, alpha in ((None, 0.0, 0.0), (k.decal, LAMP_LIFT, 0.8)):
            zz = z + lift
            k.quad((max(x0, x1), la, zz), (max(x0, x1), lb, zz), (min(x0, x1), lb, zz), (min(x0, x1), la, zz), {"band": "light_bar", "us": 0.5 * k.u_m / (lb - la)},      # four capsules (8 to one U)
                   col=(1, 1, 1, alpha), target=tgt, face_to=front)
        # returns: the pilaster's inner cheek and the outer side
        k.quad((x0, lo, D), (x0, lo, z), (x0, hi, z), (x0, hi, D), "steel_dark", face_to=(0, 1.2, D + 0.01))
        k.quad((x1, lo, D), (x1, lo, z), (x1, hi, z), (x1, hi, D), "steel_dark", face_to=(sx * 5, 1.2, D))
        k.quad((min(x0, x1), hi, z), (max(x0, x1), hi, z), (max(x0, x1), hi, D), (min(x0, x1), hi, D), "steel_dark", face_to=(sx * 0.67, hi + 5, D))
    k.decal.F["lamps_cr_trim"] = k.decal.F.pop("cr_trim")
    # ---------------- front, around the niche: ivory enamel, cut to the arch
    out = niche_outline()
    arc = out[1:-1]                      # left springing ... apex ... right springing
    mid = len(arc) // 2
    for sx in (-1, 1):
        side = arc[:mid + 1] if sx < 0 else arc[mid:]
        xo = sx * PIL
        # jamb strip beside the straight part of the opening
        k.quad((min(sx * NHW, xo), Y_SILL, D), (max(sx * NHW, xo), Y_SILL, D), (max(sx * NHW, xo), Y_SPRING, D), (min(sx * NHW, xo), Y_SPRING, D),
               {"band": "enamel", "us": 1.0}, face_to=front)
        # spandrel: fan from the top outer corner over the arch points
        corner = (xo, Y_TOP, D)
        pts = [(x, yy, D) for x, yy in side]
        for i in range(len(pts) - 1):
            poly(k, [corner, pts[i], pts[i + 1]], "enamel", front)
        poly(k, [corner, (xo, Y_SPRING, D), pts[0] if sx < 0 else pts[-1]], "enamel", front)
    poly(k, [(-PIL, Y_TOP, D), (arc[mid][0], arc[mid][1], D), (PIL, Y_TOP, D)], "enamel", front)
    # ---------------- the niche: reveals in dark steel, an oxblood sill, the lit window at the back
    for i in range(len(out) - 1):
        (xa, ya), (xb, yb) = out[i], out[i + 1]
        cen = v3((xa + xb) / 2, (ya + yb) / 2, (D + Z_BACK) / 2)
        k.quad((xa, ya, D), (xb, yb, D), (xb, yb, Z_BACK), (xa, ya, Z_BACK), {"band": "night", "us": 1.0}, face_to=v3(0, 1.4, (D + Z_BACK) / 2) * 0.5 + cen * 0.5)
    k.quad((-NHW, Y_SILL, D + 0.035), (NHW, Y_SILL, D + 0.035), (NHW, Y_SILL, Z_BACK), (-NHW, Y_SILL, Z_BACK), {"band": "oxblood", "us": 1.0}, face_to=(0, 5, 0.2))
    k.quad((-NHW, Y_SILL - 0.03, D + 0.035), (NHW, Y_SILL - 0.03, D + 0.035), (NHW, Y_SILL, D + 0.035), (-NHW, Y_SILL, D + 0.035), "brass", face_to=front)
    # back wall: a dark surround and the window (frosted glass, lit from behind in the kind's colour)
    k.emit([(x, yy, Z_BACK) for x, yy in out], np.array([(x / k.u_m, sum(k.band_v("recess")) / 2) for x, yy in out]), [(0, i, i + 1) for i in range(1, len(out) - 1)], "trim", face_to=front)
    win = [(x * 0.84, Y_SILL + 0.07 + (yy - Y_SILL) * 0.86) for x, yy in out]
    # brighter toward the arch head, as if the lamp sat up there
    wcol = np.array([[0.42 + 0.5 * (yy - Y_SILL) / (Y_APEX - Y_SILL)] * 3 + [1.0] for x, yy in win])
    kg.emit([(x, yy, Z_BACK + 0.004) for x, yy in win], [(x, yy) for x, yy in win], [(0, i, i + 1) for i in range(1, len(win) - 1)], GLOW, face_to=front, col=wcol)
    # two glazing bars across the window (they read against the light)
    for yy in (Y_SILL + 0.36, Y_SPRING + 0.02):
        k.box((0, yy, Z_BACK + 0.012), (2 * NHW * 0.86, 0.018, 0.016), "steel_dark", skip=("-z",))
    # ---------------- brass roll round the opening
    path = np.array([(x, yy, D + 0.012) for x, yy in out])
    k.sweep(path, Profile.circle(0.022, 5, {"band": "brass"}), flip=True, us=1.0, N0=(0, 0, 1))
    # ---------------- the gable: a pointed head over the carcass, brass rakes, the Lit Door in oxblood
    zf = D + PZ
    apex = (0.0, Y_PEAK)
    poly(k, [(-HW, Y_TOP, zf), (HW, Y_TOP, zf), (apex[0], apex[1], zf)], "steel", front)
    for sx in (-1, 1):
        a, b = v3(sx * HW, Y_TOP, 0.0), v3(0.0, Y_PEAK, 0.0)
        k.quad(a + v3(0, 0, zf), b + v3(0, 0, zf), b, a, {"band": "rib_brass", "us": 1.0}, face_to=(sx * 3, 5, 0.2))
    k.quad((-HW, Y_TOP, D), (HW, Y_TOP, D), (HW, Y_TOP, zf), (-HW, Y_TOP, zf), "steel_dark", face_to=(0, Y_TOP - 5, zf))      # the gable's underside lip
    k.quad((-PIL, Y_TOP - 0.05, D + 0.014), (PIL, Y_TOP - 0.05, D + 0.014), (PIL, Y_TOP, D + 0.014), (-PIL, Y_TOP, D + 0.014), {"band": "brass", "us": 1.0}, face_to=front)
    # a brass boss in the gable, with a small steel stud
    k.lathe((0, Y_TOP + 0.135, zf), [(0.075, 0.0), (0.075, 0.012), (0.05, 0.024), (0.028, 0.024), (0.02, 0.04), (0.0, 0.04)],
            [{"band": "brass", "u_span": 0.25}, {"band": "rib_brass", "u_span": 0.25}, {"band": "oxblood", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}],
            smooth=[False, False, False, False], n=8, axis=(0, 0, 1))
    return k, kg


# ---------------------------------------------------------------- what stands in the niche
def missile(k, kg, x, z, y0=Y_SILL + 0.012, s=1.0):
    """A stubby ready-use missile on its tail: ivory body, oxblood band, brass seeker."""
    prof = [(0.030, 0.0), (0.052, 0.012), (0.052, 0.30), (0.044, 0.318), (0.044, 0.345), (0.052, 0.36), (0.040, 0.455), (0.014, 0.505), (0.0, 0.51)]
    segs = [{"band": "steel_dark", "u_span": 0.125}, {"band": "enamel", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}, {"band": "oxblood", "u_span": 0.125},
            {"band": "steel_bare", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}]
    k.lathe((x, y0, z), [(r * s, h * s) for r, h in prof], segs, smooth=[False, False, False, False, False, True, True], n=6)
    for a in range(3):          # three tail fins
        ang = a * 2 * math.pi / 3 + 0.5
        d = v3(math.cos(ang), 0, math.sin(ang))
        c = v3(x, y0, z)
        p = [c + d * 0.050 * s, c + d * 0.088 * s, c + d * 0.050 * s + UP * 0.11 * s]
        for side in (1, -1):
            n = np.cross(UP, d) * side
            poly(k, p, "steel_bare", c + d * 0.07 * s + n * 5 + UP * 0.03)


def cell(k, x, z, y0=Y_SILL + 0.012, h=0.36, r=0.062):
    """An energy cell: a glass tube of light between brass caps, a carrying ring on top."""
    k.lathe((x, y0, z), [(r * 0.8, 0.0), (r * 1.12, 0.012), (r * 1.12, 0.055), (r * 0.96, 0.068)],
            [{"band": "steel_dark", "u_span": 0.125}, {"band": "rib_brass", "u_span": 0.25}, {"band": "brass", "u_span": 0.125}], smooth=[False, False], n=8)
    k.lathe((x, y0, z), [(r * 0.92, 0.068), (r * 0.92, h - 0.068)], [{"mat": GLOW, "vs": 1.0}], smooth=[], n=8)
    k.lathe((x, y0, z), [(r * 0.96, h - 0.068), (r * 1.12, h - 0.055), (r * 1.12, h - 0.012), (r * 0.5, h), (r * 0.5, h + 0.03), (0.0, h + 0.03)],
            [{"band": "brass", "u_span": 0.125}, {"band": "rib_brass", "u_span": 0.25}, {"band": "steel_dark", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}],
            smooth=[False, False, False, False], n=8)
    # two thin cage rods down the glass (so the tube is not a plain bar of light)
    for a in (0.6, 0.6 + math.pi):
        d = v3(math.cos(a), 0, math.sin(a))
        c = v3(x, y0 + h / 2, z) + d * r * 1.0
        k.box(c, (0.012, h - 0.12, 0.012), "brass", skip=("+y", "-y"))


def rack(k, x0, x1, z):
    """The retaining rail and its two posts."""
    yr = Y_SILL + 0.21
    k.box(((x0 + x1) / 2, yr, z), (x1 - x0, 0.022, 0.022), "steel_bare")
    for x in (x0 + 0.012, x1 - 0.012):
        k.box((x, Y_SILL + 0.105, z), (0.022, 0.21, 0.022), "steel_dark", skip=("-y",))


def build_stock(kind):
    k = Kit()
    zs = 0.235           # where the stock stands, front to back
    if kind == "arms":
        for x in (-0.285, -0.095, 0.095, 0.285):
            missile(k, None, x, zs)
        rack(k, -0.40, 0.40, zs + 0.075)
    elif kind == "aid":
        for x in (-0.24, 0.0, 0.24):
            cell(k, x, zs)
        rack(k, -0.40, 0.40, zs + 0.09)
    else:
        for x in (-0.31, -0.13):
            missile(k, None, x, zs)
        for x in (0.10, 0.29):
            cell(k, x, zs)
        rack(k, -0.40, 0.40, zs + 0.09)
    return k


if __name__ == "__main__":
    from prop import export_prop
    ao = "--noao" not in sys.argv
    k, kg = build_body()
    parts = [{"name": "Body", "kit": k}, {"name": "Glow", "kit": kg, "parent": "Body", "ao": False}]
    total = k.stats()["main_tris"] + kg.stats()["main_tris"] + k.stats()["decal_tris"]
    for i, kind in enumerate(("arms", "aid", "muster")):
        sk = build_stock(kind)
        park = v3(3.0 * (i + 1), 0.0, 0.0)          # parked beside the body for the AO bake
        for mesh in (sk.main, sk.decal):
            for arr in mesh.P:
                arr += park
        parts.append({"name": "Stock" + kind.capitalize(), "kit": sk, "pivot": tuple(park), "parent": "Body"})
        print(" stock", kind, sk.stats()["main_tris"], "tris")
        total += sk.stats()["main_tris"]
    print("locker_cr", k.stats()["main_tris"], "body tris,", total, "with all three stocks (one is shown)")
    export_prop("locker_cr", parts, ao=ao, ao_strength=0.4, ao_distance=0.35, ground=True,
                extra={"width": W, "height": Y_PEAK, "depth": D, "aim": [0.0, 1.45, D], "faces": "+z"})
