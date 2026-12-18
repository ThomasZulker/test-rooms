"""Thurifer, the Order's censer engine (CLAUDE PROPOSAL look), the model of the
engine's "drone" kind (docs/ENEMIES.md): an iron censer that flies by itself.
A riveted iron lid over a bowl banded in white lettered enamel, embers showing
through the slots of its mouth and the pierced lid, a brass gimbal ring
tumbling round it with four ember beads. The embers are the tell: dull at
rest, white-hot when it arms.

    python3 tools/art2/enemies/thurifer_od.py [--noao]
writes assets/art2/props/thurifer_od.glb/.json. Faces -Z, origin at its
centre, inside the kind's sphere (radius 0.7 m).
Nodes: "Body" (od_trim; its embers are the node "Embers", glow_ffffff_2,
recoloured by scripts/art/props/thurifer_od.gd); "Ring" (the code tumbles
it) with "RingEmbers" under it.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit
from order_bits import od_kit

GLOW = "glow_ffffff_2"
MOUTH = v3(0.0, -0.02, -0.40)       # centre of the mouth's glass
MR = 0.19                           # mouth radius


def build_body():
    k, kg = od_kit(), od_kit()
    # ---- the vessel: foot knob, bowl, lettered band, rim, riveted lid, finial
    prof = [(0.0, -0.53), (0.085, -0.52), (0.11, -0.46), (0.075, -0.42), (0.24, -0.37), (0.40, -0.21), (0.455, -0.06), (0.455, 0.045), (0.49, 0.06), (0.49, 0.10),
            (0.44, 0.115), (0.40, 0.22), (0.27, 0.36), (0.13, 0.42), (0.09, 0.47), (0.12, 0.52), (0.07, 0.565), (0.0, 0.57)]
    segs = [{"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}, {"band": "iron_dark", "u_span": 0.125}, {"band": "iron_edge", "u_span": 0.5},
            {"band": "iron", "u_span": 1.0}, {"band": "iron_plate", "u_span": 1.0, "v": (0.08, 0.5)}, {"band": "text1", "u_span": 1.0}, {"band": "brass", "u_span": 0.5},
            {"band": "iron_edge", "u_span": 0.5}, {"band": "iron_dark", "u_span": 0.5}, {"band": "iron_plate", "u_span": 1.0, "v": (0.5, 0.95)},
            {"band": "iron_plate", "u_span": 1.0, "v": (0.05, 0.5)}, {"band": "iron", "u_span": 0.5}, {"band": "brass", "u_span": 0.25}, {"band": "brass", "u_span": 0.25},
            {"band": "brass", "u_span": 0.25}, {"band": "brass", "u_span": 0.125}]
    k.lathe((0, 0, 0), prof, segs, smooth=[False] * 16, n=10)
    # ---- the mouth: a short iron throat on the front, a brass lip, four slats, the fire behind them
    ax = (0, 0, -1)
    k.lathe(MOUTH + v3(0, 0, 0.14), [(MR + 0.065, 0.0), (MR + 0.065, 0.20), (MR + 0.03, 0.235), (MR, 0.235), (MR, 0.15)],
            [{"band": "iron", "u_span": 0.5}, {"band": "brass", "u_span": 0.5}, {"band": "brass", "u_span": 0.25}, {"band": "recess", "u_span": 0.25}], smooth=[False] * 3, n=10, axis=ax)
    for i in range(4):
        y = MOUTH[1] + (i - 1.5) * 0.092
        hw = math.sqrt(max((MR + 0.01) ** 2 - (y - MOUTH[1]) ** 2, 0.0004))
        k.box((0, y, MOUTH[2] - 0.075), (2 * hw, 0.034, 0.03), {"*": "iron_dark", "-z": "iron_edge", "+y": "iron_edge"}, skip=("+z",))
    n = 10
    c = MOUTH + v3(0, 0, -0.02)
    P = [c + v3(0, 0, -0.02)] + [c + v3(math.cos(2 * math.pi * i / n) * MR, math.sin(2 * math.pi * i / n) * MR, 0.0) for i in range(n)]
    col = np.array([[1.0, 1.0, 1.0, 1.0]] + [[0.5, 0.5, 0.5, 1.0]] * n)
    kg.emit(P, [(0.5, 0.5)] * len(P), [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], GLOW, face_to=c + v3(0, 0, -5), col=col)
    # ---- the lid is pierced: eight ember slits round it, standing a hair off the iron
    for i in range(8):
        a = (i + 0.5) * 2 * math.pi / 8
        if abs(math.sin(a) + 1.0) < 0.5 and False:
            continue
        rad = v3(math.cos(a), 0, math.sin(a))
        p0 = rad * 0.385 + UP * 0.245          # on the lid's lower slope (0.40, 0.22) -> (0.27, 0.36)
        p1 = rad * 0.295 + UP * 0.342
        tg = np.cross(UP, rad)
        nrm = unit(np.cross(tg, p1 - p0))
        if np.dot(nrm, rad) < 0:
            nrm = -nrm
        w = 0.026
        q = [p0 - tg * w + nrm * 0.006, p0 + tg * w + nrm * 0.006, p1 + tg * w * 0.6 + nrm * 0.006, p1 - tg * w * 0.6 + nrm * 0.006]
        kg.emit(q, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 1, 2, 3)], GLOW, face_to=q[0] + nrm * 5, col=(0.6, 0.6, 0.6, 1.0))
    # ---- two lugs where the gimbal would bear, a drive vane on the back
    for sx in (-1, 1):
        k.lathe((sx * 0.47, 0.08, 0.0), [(0.07, 0.0), (0.07, 0.05), (0.035, 0.07), (0.0, 0.07)], [{"band": "brass", "u_span": 0.25}, {"band": "iron_edge", "u_span": 0.125}, {"band": "iron_edge", "u_span": 0.125}],
                smooth=[False, False], n=6, axis=(sx, 0, 0))
    k.box((0, -0.04, 0.47), (0.05, 0.36, 0.16), {"*": "iron", "+z": "iron_edge"}, skip=("-z",), bevel=0.01, edge="iron_edge")
    return k, kg


def build_ring():
    k, kg = od_kit(), od_kit()
    r, w = 0.635, 0.042
    k.lathe((0, 0, 0), [(r - w, 0.0), (r, -w * 0.7), (r + w, 0.0), (r, w * 0.7), (r - w, 0.0)],
            [{"band": "brass", "u_span": 1.0}, {"band": "iron_strap", "u_span": 1.0, "v": (0.1, 0.9)}, {"band": "iron_strap", "u_span": 1.0, "v": (0.1, 0.9)}, {"band": "brass", "u_span": 1.0}],
            smooth=[False] * 3, n=16, axis=(0, 0, 1), ref=(1, 0, 0))
    for i in range(4):          # an ember bead at each quarter, in a brass cup
        a = i * math.pi / 2 + math.pi / 4
        c = v3(math.cos(a) * r, math.sin(a) * r, 0.0)
        s = 0.05
        P = [c + v3(0, 0, s * 1.5), c + v3(0, 0, -s * 1.5)] + [c + v3(math.cos(a + j * math.pi / 2) * s, math.sin(a + j * math.pi / 2) * s, 0) * 1.25 for j in range(4)]
        F = []
        for j in range(4):
            F += [(0, 2 + j, 2 + (j + 1) % 4), (1, 2 + (j + 1) % 4, 2 + j)]
        for f in F:
            pts = [P[x] for x in f]
            kg.emit(pts, [(0, 0), (1, 0), (0.5, 1)], [(0, 1, 2)], GLOW, face_to=c + (np.mean(pts, 0) - c) * 20)
    return k, kg


if __name__ == "__main__":
    from prop import export_prop
    ao = "--noao" not in sys.argv
    body, embers = build_body()
    ring, beads = build_ring()
    parts = [{"name": "Body", "kit": body}, {"name": "Embers", "kit": embers, "parent": "Body", "ao": False},
             {"name": "Ring", "kit": ring, "parent": "Body", "ao": False}, {"name": "RingEmbers", "kit": beads, "parent": "Ring", "ao": False}]
    print("thurifer_od", {p["name"]: p["kit"].stats()["main_tris"] for p in parts}, sum(p["kit"].stats()["main_tris"] for p in parts))
    export_prop("thurifer_od", parts, ao=ao, ao_strength=0.5, ao_distance=0.4, ground=False, extra={"faces": "-z", "radius": 0.7})
