"""Ash mite (CLAUDE PROPOSAL look), the model of the engine's "scuttler" kind
(docs/ENEMIES.md): kiln vermin, a coal that walks. Five ash-grey armour
plates overlap down its back like a woodlouse; the body under them is charred
crust split by glowing cracks, and every gap between two plates shows the fire
inside. A shovel head with two bone hooks either side of a furnace mouth, six
jointed legs, two tail prongs. It glows hotter before it charges.

    python3 tools/art2/enemies/mite_bio.py [--noao]
writes assets/art2/props/mite_bio.glb/.json. Faces -Z. Origin 0.4 m above its
soles (the kind's origin); fits the kind's box, 1.2 x 0.8 x 1.2 m. The hind
feet stand 0.52 m behind the origin: the code rears it up about them.
Nodes: "Body" (armour, jaws, spines), "Core" (the burning body, unshaded by
the AO bake; scripts/art/props/mite_bio.gd turns its fire up for the tell),
"LegsA" and "LegsB" (the two tripods of a six-legged walk, moved by the script).
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bio import bio_kit, tube, shell, v3, unit

SOLE = -0.40
NC = 9                    # points across a plate
# armour plates, front to rear. Each row: z, crown height, half width, rim height, how far the rim sweeps back
PLATES = [
    [(-0.640, -0.105, 0.30, -0.225, 0.11), (-0.545, 0.050, 0.40, -0.205, 0.09), (-0.405, 0.170, 0.47, -0.175, 0.06), (-0.270, 0.262, 0.50, -0.150, 0.06)],
    [(-0.335, 0.160, 0.47, -0.160, 0.02), (-0.225, 0.245, 0.51, -0.155, 0.04), (-0.105, 0.290, 0.53, -0.145, 0.06), (-0.015, 0.335, 0.545, -0.135, 0.09)],
    [(-0.085, 0.235, 0.51, -0.150, 0.02), (0.035, 0.300, 0.535, -0.145, 0.04), (0.155, 0.315, 0.535, -0.140, 0.06), (0.245, 0.345, 0.53, -0.130, 0.09)],
    [(0.180, 0.245, 0.50, -0.145, 0.02), (0.285, 0.290, 0.495, -0.140, 0.04), (0.385, 0.285, 0.47, -0.135, 0.06), (0.465, 0.300, 0.44, -0.125, 0.08)],
    [(0.405, 0.205, 0.42, -0.140, 0.02), (0.495, 0.215, 0.37, -0.130, 0.03), (0.575, 0.160, 0.27, -0.110, 0.03), (0.650, 0.060, 0.10, -0.070, 0.02)],
]
TH = math.radians(86.0)


def plate_pt(row, a):
    """Point on a plate row at a = -1 (left rim) .. 1 (right rim)."""
    z, crown, hw, yb, bow = row
    th = a * TH
    y = yb + (crown - yb) * max(math.cos(th), 0.0) ** 0.72 - 0.035 * abs(a) ** 6
    return v3(hw * math.sin(th) * (1.0 + 0.05 * abs(a) ** 6), y, z + bow * a * a)


def build_body():
    k, kc = bio_kit(), bio_kit()
    inside = v3(0.0, -0.10, 0.02)
    cols = [-1.0 + 2.0 * i / (NC - 1) for i in range(NC)]
    for pi, rows in enumerate(PLATES):
        grid = [[plate_pt(r, a) for a in cols] for r in rows]
        tone = (1.0, 1.0, 1.0, 1.0) if pi else (0.92, 0.9, 0.88, 1.0)
        shell(k, grid, "plate", inside, u0=0.37 * pi, col=tone, us=0.8)
        # under the rear lip of every plate but the last: the fire shows
        rim = grid[-1]
        if pi < len(PLATES) - 1:
            under = [p + v3(0.0, -0.05, -0.065) - v3(p[0] * 0.07, 0.0, 0.0) for p in rim]
            shell(kc, [under, rim], "ember", v3(0.0, 0.6, rows[-1][0] - 0.3), u0=0.21 * pi)
        else:
            under = [p + v3(0.0, -0.035, -0.05) - v3(p[0] * 0.1, 0.0, 0.0) for p in rim]
            shell(k, [under, rim], "dark", v3(0.0, 0.6, 0.3))
        # the side rims are thick too: a dark return under each lappet
        for side in (0, NC - 1):
            edge = [g[side] for g in grid]
            inn = [p + v3(-p[0] * 0.09, -0.012, 0.0) for p in edge]
            pair = [[e, i_] for e, i_ in zip(edge, inn)] if side == 0 else [[i_, e] for e, i_ in zip(edge, inn)]
            shell(k, pair, "dark", v3(0.0, 0.5, rows[1][0]))
    # low spines along the crowns of the three big plates
    for pi in (1, 2, 3):
        row = PLATES[pi][2]
        for a in (-0.46, 0.0, 0.46):
            p = plate_pt(row, a)
            out = unit(p - v3(0.0, -0.25, row[0]))
            hgt = 0.085 if a == 0.0 else 0.07
            tube(k, [p - out * 0.01, p + out * hgt + v3(0, 0, 0.04)], [0.032, 0.0], "bone", n=4, col=(0.62, 0.56, 0.5, 1.0), u0=0.11 * pi)
    # the head: two bone hooks either side of the mouth, two feelers
    for sx in (-1.0, 1.0):
        pts = [(sx * 0.14, -0.20, -0.47), (sx * 0.275, -0.235, -0.615), (sx * 0.255, -0.255, -0.745), (sx * 0.095, -0.265, -0.815)]
        cl = np.array([[0.55, 0.5, 0.45, 1.0], [0.85, 0.8, 0.74, 1.0], [1.0, 0.97, 0.9, 1.0], [1.0, 1.0, 0.95, 1.0]])
        tube(k, pts, [0.058, 0.05, 0.034, 0.0], "bone", n=5, col=cl, u0=0.3, flat=(1.0, 0.75))
        pts = [(sx * 0.19, -0.02, -0.56), (sx * 0.33, 0.12, -0.70), (sx * 0.47, 0.10, -0.80), (sx * 0.60, -0.03, -0.76)]
        tube(k, pts, [0.017, 0.013, 0.009, 0.0], "chitin", n=3, u0=0.05)
        # tail prongs
        pts = [(sx * 0.085, 0.0, 0.60), (sx * 0.155, 0.02, 0.73), (sx * 0.185, 0.085, 0.83)]
        tube(k, pts, [0.03, 0.022, 0.0], "bone", n=4, col=(0.7, 0.64, 0.58, 1.0), u0=0.6)
    # ---------------- the body itself: a coal. Charred crust, cracks that glow
    zc = [-0.53, -0.47, -0.30, -0.08, 0.14, 0.36, 0.52, 0.585]
    rad = [0.0, 0.17, 0.33, 0.405, 0.41, 0.36, 0.22, 0.0]
    tube(kc, [(0.0, -0.085, z) for z in zc], rad, "crust", n=8, vrep=4, N0=(1, 0, 0), flat=(1.0, 0.53), us=0.9)
    # the furnace mouth, under the lip of the head plate
    mc = v3(0.0, -0.185, -0.455)
    ring = [mc + v3(math.cos(t) * 0.125, math.sin(t) * 0.062, -0.045 + 0.02 * abs(math.cos(t))) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
    va, vb = kc.band_v("ember")
    P = [mc] + ring
    UV = [(0.5, (va + vb) / 2)] + [(0.5 + 0.03 * math.cos(t), va + (vb - va) * (0.5 + 0.45 * math.sin(t))) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
    kc.emit(P, UV, [(0, 1 + i, 1 + (i + 1) % 8) for i in range(8)], "trim", face_to=mc + v3(0, 0, -5))
    # a dark collar round the mouth so it reads as a hole in the head
    outer = [mc + (p - mc) * 1.45 + v3(0, 0, 0.03) for p in ring]
    shell(k, [[*outer, outer[0]], [*ring, ring[0]]], "dark", mc + v3(0, 0, 5))
    return k, kc


HIPS = [(-0.27, -0.42, -0.50, -0.515), (0.03, 0.055, 0.065, 0.06), (0.31, 0.45, 0.525, 0.52)]     # z of hip, knee, shin, foot


def build_legs():
    """Two kits: tripod A (left front, right middle, left rear) and tripod B."""
    ka, kb = bio_kit(), bio_kit()
    for i, (zh, zk, zs, zf) in enumerate(HIPS):
        for sx in (-1.0, 1.0):
            k = ka if (i % 2 == 0) == (sx < 0) else kb
            pts = [(sx * 0.27, -0.17, zh), (sx * 0.585, 0.02, zk), (sx * 0.675, -0.20, zs), (sx * 0.635, SOLE + 0.005, zf)]
            cl = np.array([[0.8, 0.8, 0.8, 1.0], [1.0, 1.0, 1.0, 1.0], [1.0, 1.0, 1.0, 1.0], [1.5, 1.4, 1.2, 1.0]])
            tube(k, pts, [0.062, 0.052, 0.034, 0.004], "chitin", n=4, vrep=2, col=cl, u0=0.07 * i, N0=(0, 1, 0))
            # a knee cap
            kn = v3(pts[1])
            tube(k, [kn + v3(sx * -0.02, -0.01, 0), kn + v3(sx * 0.055, 0.055, 0.0)], [0.05, 0.0], "bone", n=4, col=(0.5, 0.45, 0.4, 1.0))
    return ka, kb


if __name__ == "__main__":
    from prop import export_prop
    ao = "--noao" not in sys.argv
    body, core = build_body()
    la, lb = build_legs()
    parts = [{"name": "Body", "kit": body}, {"name": "Core", "kit": core, "parent": "Body", "ao": False},
             {"name": "LegsA", "kit": la, "parent": "Body"}, {"name": "LegsB", "kit": lb, "parent": "Body"}]
    print("mite_bio", {p["name"]: p["kit"].stats()["main_tris"] for p in parts}, sum(p["kit"].stats()["main_tris"] for p in parts))
    export_prop("mite_bio", parts, ao=ao, ao_strength=0.55, ao_distance=0.35, ground=False,
                extra={"faces": "-z", "sole": SOLE, "hind_foot": [0.4, 0.52]})
