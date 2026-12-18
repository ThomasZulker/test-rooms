"""Crusader deck sentry gun (CLAUDE PROPOSAL look) for the engine's "bulwark"
kind (docs/ENEMIES.md): a squat octagonal mount bolted to the deck and an
armoured head like a knight's great helm in bone enamel, a brass crest over
it, one lens deep in the slot under the brow and a short bolt-caster below.
In standby the head sits down in its collar and a shutter closes the slot.

    python3 tools/art2/enemies/sentry_cr.py [--noao]
writes assets/art2/props/sentry_cr.glb/.json. Faces -Z, origin on the floor,
fits the kind's box (1.4 x 1.6 x 1.4 m).
Nodes: "Base"; "Head" (pivot 1.1 m up: the code yaws it); "Eye" under Head
(pivot at the lens: the code swells it during the tell; material
glow_ffffff_2, recoloured by scripts/art/props/sentry_cr.gd); "Shutter" under
Head (shown in standby only).
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit

HEAD_Y = 1.1
EYE = v3(0.0, 0.03, -0.50)          # lens centre, relative to the head pivot
GLOW = "glow_ffffff_2"
OCT = (math.cos(math.pi / 8), 0, math.sin(math.pi / 8))     # lathe reference: flats face front and sides


def poly(k, pts, band, face_to, col=None, f=(0.0, 1.0)):
    P = np.array(pts, np.float64)
    n = unit(np.cross(P[1] - P[0], P[2] - P[0]))
    au = unit(P[1] - P[0])
    av = np.cross(n, au)
    va, vb = k.band_v(band, *f)
    s = P @ av
    t = (s - s.min()) / max(s.max() - s.min(), 1e-6)
    UV = np.stack([(P @ au - (P @ au).min()) / k.u_m, va + (vb - va) * t], -1)
    k.emit(P, UV, [(0, i, i + 1) for i in range(1, len(P) - 1)], "trim", face_to=face_to, col=col)


def build_base():
    k = Kit()
    prof = [(0.70, 0.0), (0.70, 0.07), (0.62, 0.13), (0.62, 0.20), (0.56, 0.24), (0.56, 0.56), (0.44, 0.66), (0.36, 0.68), (0.36, 0.80), (0.43, 0.84), (0.43, 0.90), (0.30, 0.92)]
    segs = [{"band": "steel_dark", "u_span": 1.0}, {"band": "steel_bare", "u_span": 1.0}, {"band": "hazard", "u_span": 1.0}, {"band": "steel", "u_span": 1.0},
            {"band": "vent", "u_span": 1.0}, {"band": "strake", "u_span": 1.0, "v": (0.0, 0.5)}, {"band": "brass", "u_span": 0.5}, {"band": "rib_steel", "u_span": 0.5},
            {"band": "steel_dark", "u_span": 0.5}, {"band": "rib_brass", "u_span": 0.5}, {"band": "steel_dark", "u_span": 0.5}]
    k.lathe((0, 0, 0), prof, segs, smooth=[False] * 10, n=8, ref=OCT)
    # four deck bolts with brass washers, on the diagonal flats' foot
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        c = v3(math.cos(a) * 0.63, 0.07, math.sin(a) * 0.63)
        k.lathe(c, [(0.055, 0.0), (0.055, 0.02), (0.032, 0.02), (0.032, 0.05), (0.0, 0.05)],
                [{"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}], smooth=[False] * 3, n=6)
    # an armoured cable from the deck into the back of the drum
    path = np.array([(0.30, 0.0, 0.66), (0.30, 0.10, 0.66), (0.26, 0.30, 0.60), (0.20, 0.40, 0.52)])
    k.sweep(path, Profile.circle(0.045, 6, {"band": "hose"}), flip=True, us=1.0, N0=(1, 0, 0))
    return k


def build_head():
    """Geometry relative to the floor origin (the exporter subtracts the pivot)."""
    k = Kit()
    O = v3(0, HEAD_Y, 0)
    # turret ring that rides on the collar
    k.lathe(O + v3(0, -0.20, 0), [(0.40, 0.0), (0.50, 0.03), (0.50, 0.09), (0.44, 0.12)],
            [{"band": "steel_dark", "u_span": 0.5}, {"band": "rivet_strip", "u_span": 1.0, "v": (0.15, 0.85)}, {"band": "brass", "u_span": 0.5}], smooth=[False, False], n=8, ref=OCT)
    # the helm: eight flat faces of bone enamel, a dark skirt, an oxblood band, a flat crown
    prof = [(0.44, -0.08), (0.58, -0.04), (0.60, 0.10), (0.56, 0.24), (0.52, 0.29), (0.36, 0.43), (0.14, 0.50), (0.0, 0.50)]
    segs = [{"band": "steel_dark", "u_span": 0.5}, {"band": "enamel", "u_span": 1.0}, {"band": "enamel", "u_span": 1.0}, {"band": "oxblood", "u_span": 1.0},
            {"band": "enamel", "u_span": 1.0}, {"band": "steel", "u_span": 0.5}, {"band": "steel_dark", "u_span": 0.25}]
    k.lathe(O, prof, segs, smooth=[False] * 6, n=8, ref=OCT)
    # brass crest from brow to nape, standing proud of the helm
    crest = [(-0.60, 0.20), (-0.50, 0.37), (-0.30, 0.52), (0.0, 0.58), (0.30, 0.52), (0.50, 0.37), (0.58, 0.20)]      # (z, y)
    for i in range(len(crest) - 1):
        (z0, y0), (z1, y1) = crest[i], crest[i + 1]
        for sx in (-1, 1):
            x = sx * 0.028
            k.quad(O + v3(x, y0 - 0.10, z0 * 0.86), O + v3(x, y1 - 0.10, z1 * 0.86), O + v3(x, y1, z1), O + v3(x, y0, z0), {"band": "rib_brass", "us": 1.0}, face_to=O + v3(sx * 5, 0.3, 0))
        k.quad(O + v3(-0.028, y0, z0), O + v3(-0.028, y1, z1), O + v3(0.028, y1, z1), O + v3(0.028, y0, z0), "brass", face_to=O + v3(0, 5, (z0 + z1) / 2 * 3))
    # the face: a heavy brow, the slot under it (dark, the lens deep inside), cheek plates, the caster housing
    k.box(O + v3(0, 0.155, -0.50), (0.66, 0.11, 0.26), {"*": "steel", "-z": {"band": "rivet_strip", "us": 1.0}, "+y": "steel_bare"}, skip=("+z",), bevel=0.012)
    k.box(O + v3(0, 0.03, -0.435), (0.50, 0.15, 0.14), "recess", skip=("+z", "+y"))
    for sx in (-1, 1):
        k.box(O + v3(sx * 0.29, 0.02, -0.49), (0.10, 0.19, 0.22), {"*": "steel", "-z": "brass"}, skip=("+z", "+y"), bevel=0.01)
    k.box(O + v3(0, -0.125, -0.49), (0.40, 0.14, 0.24), {"*": "steel_dark", "-z": {"band": "vent", "us": 2.0 / 0.4 * 0.5, "v": (0.1, 0.9)}}, skip=("+z", "+y"), bevel=0.01)
    # brass bezel round the lens
    k.lathe(O + EYE + v3(0, 0, 0.03), [(0.13, 0.0), (0.13, 0.035), (0.10, 0.05)], [{"band": "brass", "u_span": 0.25}, {"band": "rib_brass", "u_span": 0.25}], smooth=[False], n=8, axis=(0, 0, -1))
    # the bolt-caster: a short barrel under the slot, a brass muzzle ring
    k.lathe(O + v3(0, -0.13, -0.58), [(0.085, 0.0), (0.085, 0.20), (0.10, 0.20), (0.10, 0.27), (0.07, 0.27), (0.07, 0.20)],
            [{"band": "pipe_iron", "u_span": 0.25}, {"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.25}, {"band": "steel_dark", "u_span": 0.125}, {"band": "recess", "u_span": 0.125}],
            smooth=[False] * 4, n=6, axis=(0, 0, -1))
    # trunnion bosses on the sides, a power pack with a vent on the back
    for sx in (-1, 1):
        k.lathe(O + v3(sx * 0.57, 0.04, 0.0), [(0.17, 0.0), (0.17, 0.05), (0.11, 0.08), (0.05, 0.08), (0.05, 0.11), (0.0, 0.11)],
                [{"band": "steel", "u_span": 0.25}, {"band": "brass", "u_span": 0.25}, {"band": "steel_dark", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}],
                smooth=[False] * 4, n=8, axis=(sx, 0, 0))
    k.box(O + v3(0, 0.07, 0.56), (0.42, 0.26, 0.16), {"*": "steel", "+z": {"band": "vent", "us": 2.0 / 0.42 * 0.5, "v": (0.08, 0.92)}}, skip=("-z",), bevel=0.012)
    # two short aerials on the nape
    for sx in (-1, 1):
        k.box(O + v3(sx * 0.16, 0.50, 0.40), (0.014, 0.30, 0.014), "steel_bare", skip=("-y",))
    return k


def build_eye():
    k = Kit()
    c = v3(0, HEAD_Y, 0) + EYE
    n = 8
    pts = [c + v3(math.cos(2 * math.pi * i / n) * 0.10, math.sin(2 * math.pi * i / n) * 0.10, 0.0) for i in range(n)]
    P = [c + v3(0, 0, -0.035)] + pts          # a shallow dome toward the front
    F = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    col = np.array([[1.0, 1.0, 1.0, 1.0]] + [[0.55, 0.55, 0.55, 1.0]] * n)
    k.emit(P, [(0.5, 0.5)] * len(P), F, GLOW, face_to=c + v3(0, 0, -5), col=col)
    return k


def build_shutter():
    """Closes the slot in standby: three steel slats."""
    k = Kit()
    O = v3(0, HEAD_Y, 0)
    for i in range(3):
        y = 0.075 - i * 0.048
        k.box(O + v3(0, y, -0.515), (0.48, 0.044, 0.03), {"*": "steel_dark", "-z": {"band": "rib_steel", "us": 1.0, "v": (0.2, 0.8)}}, skip=("+z",))
    return k


if __name__ == "__main__":
    from prop import export_prop
    ao = "--noao" not in sys.argv
    base, head, eye, shut = build_base(), build_head(), build_eye(), build_shutter()
    piv = (0.0, HEAD_Y, 0.0)
    parts = [{"name": "Base", "kit": base}, {"name": "Head", "kit": head, "pivot": piv, "parent": "Base"},
             {"name": "Eye", "kit": eye, "pivot": tuple(v3(piv) + EYE), "parent": "Head", "ao": False},
             {"name": "Shutter", "kit": shut, "pivot": piv, "parent": "Head"}]
    print("sentry_cr", {p["name"]: p["kit"].stats()["main_tris"] for p in parts}, sum(p["kit"].stats()["main_tris"] for p in parts))
    export_prop("sentry_cr", parts, ao=ao, ao_strength=0.5, ao_distance=0.5, ground=True,
                extra={"head_y": HEAD_Y, "eye": [float(v) for v in EYE], "faces": "-z", "standby_drop": 0.42})
