"""Reader of the Order (CLAUDE PROPOSAL look), the model of the engine's
"warden" kind (docs/ENEMIES.md): a soldier-chaplain in a white habit that
falls in folds to the floor, with a crude copy of a hunter's armour over it
in white glazed plate: a round cuirass, two bowl pauldrons, a blank helm with
one dark slit and a circlet of lettering. A lettered scapular hangs down the
front under a red seal, the Plain Word hangs on its back as a ceramic tablet,
and the right arm ends in an iron bolt-caster whose muzzle glows before it
fires. No face, no picture, no symbol but the struck ring.

    python3 tools/art2/enemies/reader_od.py [--noao]
writes assets/art2/props/reader_od.glb/.json. Faces -Z, origin on the floor,
about the kind's capsule (radius 0.45 m, 1.9 m tall).
Nodes: "Body"; "ArmR" (pivot at the right shoulder, 0.42 / 1.40 / 0: the code
pitches it); "Muzzle" under ArmR and "Slit" on the helm (glow_ffffff_2, both
recoloured by scripts/art/props/reader_od.gd for the tell). Four draws.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit
from order_bits import od_kit

GLOW = "glow_ffffff_2"
SHOULDER = v3(0.42, 1.40, 0.0)
MUZZLE = v3(0.0, -0.10, -0.72)          # relative to the shoulder pivot
TZ = 0.80                               # the torso is this deep (front to back) against its width


def squash(k, i0, sz, about_z=0.0):
    """Flatten everything added to kit k since chunk index i0 front to back."""
    for mesh in (k.main,):
        for arr in mesh.P[i0:]:
            arr[:, 2] = about_z + (arr[:, 2] - about_z) * sz


def skirt_r(y):
    """Radius of the habit at height y (waist 0.98 -> floor)."""
    t = (0.98 - y) / 0.96
    return 0.25 + 0.19 * (t ** 0.8)


def build_body():
    k = od_kit()
    # ---------------- the habit: nine soft folds that deepen toward the floor
    gores = 9
    cols = 2 * gores
    ys = [0.98, 0.80, 0.58, 0.34, 0.11]
    va, vb = k.band_v("cloth")
    P, UV = [], []
    for y in ys:
        t = (0.98 - y) / 0.87
        row, ruv = [], []
        for c in range(cols + 1):
            a = 2 * math.pi * c / cols + 0.17
            ridge = (c % 2 == 0)
            deep = 0.075 * t ** 1.2
            r = skirt_r(y) * (1.0 + (deep if ridge else -deep))
            sway = 0.012 * t * math.sin(3 * a + y * 4.0)
            row.append((math.cos(a) * (r + sway), y, math.sin(a) * (r + sway) * (TZ + (1 - TZ) * t)))
            ruv.append(((0.98 - y) / k.u_m, va if ridge else vb))
        P.append(row)
        UV.append(ruv)
    k.grid(np.array(P), "trim", uv=np.array(UV), face_away=(0, 0.5, 0))
    # the hem: a woven band round the bottom, following the folds
    ha, hb = k.band_v("cloth_hem")
    P, UV = [], []
    for y, v in ((0.11, ha), (0.015, hb)):
        t = (0.98 - y) / 0.87
        row, ruv = [], []
        for c in range(cols + 1):
            a = 2 * math.pi * c / cols + 0.17
            ridge = (c % 2 == 0)
            deep = 0.075 * min(t, 1.0) ** 1.2
            r = skirt_r(max(y, 0.02)) * (1.0 + (deep if ridge else -deep)) + (0.012 if y < 0.1 else 0.0)
            row.append((math.cos(a) * r, y, math.sin(a) * r))
            ruv.append((c / cols * 0.75, v))
        P.append(row)
        UV.append(ruv)
    k.grid(np.array(P), "trim", uv=np.array(UV), face_away=(0, 0.06, 0))
    # ---------------- torso: habit, the cuirass strapped over it, an iron gorget
    i0 = len(k.main.P)
    # ... and over the plate the cowl of the habit, rolled thick round the neck
    prof = [(0.25, 0.98), (0.265, 1.07), (0.285, 1.09), (0.285, 1.13), (0.325, 1.28), (0.31, 1.40), (0.245, 1.452), (0.272, 1.478), (0.272, 1.528), (0.205, 1.588), (0.12, 1.588)]
    segs = [{"band": "cloth", "u_span": 0.5}, {"band": "iron_edge", "u_span": 0.5}, {"band": "iron_strap", "u_span": 0.5, "v": (0.1, 0.9)}, {"band": "glaze", "u_span": 0.5},
            {"band": "glaze", "u_span": 0.5}, {"band": "glaze", "u_span": 0.5}, {"band": "recess", "u_span": 0.25}, {"band": "cloth_hem", "u_span": 0.5},
            {"band": "cloth", "u_span": 0.5}, {"band": "cloth", "u_span": 0.25}]
    k.lathe((0, 0, 0), prof, segs, smooth=[False, False, False, True, True, False, False, True, True], n=10)
    # the hood itself hangs empty down the back, over the top of the tablet
    ha_ = v3(0.0, 1.535, 0.17)
    hb_ = v3(0.0, 1.335, 0.40)
    k.lathe(ha_, [(0.15, -0.03), (0.135, 0.10), (0.075, 0.22), (0.0, float(np.linalg.norm(hb_ - ha_)))],
            [{"band": "cloth", "u_span": 0.25}, {"band": "cloth", "u_span": 0.25}, {"band": "cloth", "u_span": 0.25}], smooth=[True, True], n=6, axis=unit(hb_ - ha_))
    # the rope girdle and its two ends
    k.lathe((0, 0, 0), [(0.255, 0.955), (0.285, 0.975), (0.285, 1.005), (0.255, 1.025)], [{"band": "rope", "u_span": 0.5}] * 3, smooth=[True, True], n=10)
    squash(k, i0, TZ)
    for dx, ln in ((-0.10, 0.34), (-0.145, 0.27)):
        top = v3(dx, 0.97, -(0.285 * TZ + 0.012))
        k.sweep(np.array([top, top + v3(-0.01, -ln * 0.5, -0.025), top + v3(-0.015, -ln, -0.05)]), Profile.circle(0.016, 4, {"band": "rope"}), flip=True, us=1.0, N0=(1, 0, 0))
        k.box(top + v3(-0.015, -ln - 0.03, -0.05), (0.045, 0.06, 0.045), "rope", skip=("+y",))
    # ---------------- the scapular: one lettered strip down the front, the lines running down it
    sa, sb = k.band_v("cloth_text")
    rows = [(1.385, 0.215 * TZ + 0.05, 0.085), (1.28, 0.325 * TZ + 0.012, 0.10), (1.10, 0.29 * TZ + 0.015, 0.105), (0.97, 0.29 * TZ + 0.018, 0.105), (0.60, None, 0.11), (0.26, None, 0.115)]
    P, UV = [], []
    run = 0.0
    prev = None
    for y, z, hw in rows:
        if z is None:
            t = (0.98 - y) / 0.87
            z = skirt_r(y) * (1.0 + 0.075 * t ** 1.2) * (TZ + (1 - TZ) * t) + 0.02
        pt = v3(0, y, -z)
        if prev is not None:
            run += float(np.linalg.norm(pt - prev))
        prev = pt
        P.append([(-hw, y, -z), (hw, y, -z)])
        UV.append([(run / k.u_m, sa), (run / k.u_m, sb)])
    k.grid(np.array(P), "trim", uv=np.array(UV), face_to=(0, 1.0, -5))
    # its end: a hem bar, and the red seal that pins it at the breast (the struck ring)
    y, z = 0.26, -P[-1][0][2]
    k.quad((-0.115, 0.215, -z - 0.004), (0.115, 0.215, -z - 0.004), (0.115, 0.262, -z - 0.004), (-0.115, 0.262, -z - 0.004), {"band": "cloth_hem", "us": 1.0}, face_to=(0, 0.2, -5))
    sz_ = 0.325 * TZ + 0.022
    s = 0.075
    k.quad((s, 1.275 - s, -sz_), (-s, 1.275 - s, -sz_), (-s, 1.275 + s, -sz_), (s, 1.275 + s, -sz_), {"band": "discs", "us": 0.1875 * k.u_m / (2 * s)}, face_to=(0, 1.275, -5))
    # ---------------- the Plain Word on its back: a ceramic tablet hung from two straps
    bz = 0.31 * TZ + 0.035
    k.box((0, 1.19, bz), (0.30, 0.40, 0.035), {"*": "glaze", "+z": {"band": "text_fine", "us": 0.25 * k.u_m / 0.30}, "-z": "iron_dark"}, bevel=0.006, edge="iron_edge")
    for sx in (-1, 1):
        k.box((sx * 0.10, 1.41, bz - 0.01), (0.035, 0.10, 0.02), "iron_strap", skip=("-y",))
    # ---------------- pauldrons: two glazed bowls, far too big (the copy of a hunter's shoulders)
    for sx in (-1, 1):
        c = v3(sx * 0.405, 1.385, 0.0)
        tilt = unit(v3(sx * 0.38, 1.0, 0.0))
        k.lathe(c, [(0.205, 0.0), (0.205, 0.035), (0.185, 0.10), (0.125, 0.165), (0.0, 0.19)],
                [{"band": "iron_strap", "u_span": 0.5, "v": (0.1, 0.9)}, {"band": "glaze", "u_span": 0.5}, {"band": "glaze", "u_span": 0.5}, {"band": "glaze", "u_span": 0.25}],
                smooth=[False, True, True], n=8, axis=tilt)
        k.lathe(c, [(0.0, -0.005), (0.205, 0.0)], [{"band": "recess", "u_span": 0.25}], smooth=[], n=8, axis=tilt, flip=True)
    # ---------------- the helm: a blank glazed dome, one slit, a circlet of lettering
    prof = [(0.11, 1.555), (0.165, 1.60), (0.178, 1.68), (0.178, 1.765), (0.170, 1.80), (0.105, 1.875), (0.0, 1.895)]
    segs = [{"band": "iron_dark", "u_span": 0.25}, {"band": "glaze", "u_span": 0.25}, {"band": "glaze", "u_span": 0.25}, {"band": "text1", "u_span": 0.5},
            {"band": "glaze", "u_span": 0.25}, {"band": "glaze", "u_span": 0.25}]
    k.lathe((0, 0, 0), prof, segs, smooth=[False, True, False, False, True], n=10)
    k.box((0, 1.722, -0.165), (0.21, 0.042, 0.04), {"*": "recess"}, skip=("+z",))
    for yy in (1.748, 1.696):       # iron lips above and below the slit
        k.box((0, yy, -0.172), (0.24, 0.012, 0.03), "iron_edge", skip=("+z",))
    # ---------------- left arm: a bell sleeve, the hand lost inside it
    a, b = v3(-0.415, 1.40, 0.0), v3(-0.475, 0.93, -0.11)
    ax = unit(b - a)
    L = float(np.linalg.norm(b - a))
    k.lathe(a, [(0.075, 0.0), (0.085, L * 0.5), (0.125, L)], [{"band": "cloth", "u_span": 0.25}, {"band": "cloth", "u_span": 0.25}], smooth=[True], n=6, axis=ax)
    k.lathe(a, [(0.125, L), (0.135, L + 0.012), (0.0, L - 0.05)], [{"band": "cloth_hem", "u_span": 0.25}, {"band": "recess", "u_span": 0.125}], smooth=[False], n=6, axis=ax)
    return k


SLIT = v3(0.0, 1.722, -0.1862)


def build_slit():
    """The light in the slit of the helm (its own node: it takes the tell's colour)."""
    kg = od_kit()
    w, h = 0.098, 0.017
    P = [SLIT + v3(-w, -h, 0), SLIT + v3(w, -h, 0), SLIT + v3(w, h, 0), SLIT + v3(-w, h, 0)]
    col = np.array([[0.55, 0.55, 0.55, 1.0]] * 4)
    kg.emit(P, [(0.5, 0.5)] * 4, [(0, 1, 2), (0, 2, 3)], GLOW, face_to=SLIT + v3(0, 0, -5), col=col)
    return kg


def build_arm():
    """The right arm, built in body space (the exporter subtracts the pivot)."""
    k, kg = od_kit(), od_kit()
    S = SHOULDER
    el = S + v3(0.02, -0.12, -0.20)
    ax = unit(el - S)
    L = float(np.linalg.norm(el - S))
    k.lathe(S, [(0.085, -0.02), (0.10, L * 0.6), (0.115, L + 0.04)], [{"band": "cloth", "u_span": 0.25}, {"band": "cloth_hem", "u_span": 0.25}], smooth=[False], n=6, axis=ax)
    # the bolt-caster: iron breech, a white lettered sleeve, brass bands, the bore
    base = S + v3(0.0, -0.10, -0.15)
    prof = [(0.0, -0.02), (0.105, 0.0), (0.118, 0.03), (0.118, 0.19), (0.098, 0.21), (0.098, 0.39), (0.112, 0.41), (0.112, 0.455), (0.086, 0.475), (0.086, 0.545), (0.102, 0.545), (0.102, 0.57), (0.068, 0.57), (0.068, 0.50)]
    segs = [{"band": "iron_dark", "u_span": 0.25}, {"band": "iron_edge", "u_span": 0.25}, {"band": "iron_plate", "u_span": 0.5, "v": (0.05, 0.5)}, {"band": "iron_edge", "u_span": 0.25},
            {"band": "text1", "u_span": 0.5}, {"band": "brass", "u_span": 0.25}, {"band": "brass", "u_span": 0.25}, {"band": "iron_edge", "u_span": 0.25}, {"band": "iron", "u_span": 0.25},
            {"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.25}, {"band": "iron_edge", "u_span": 0.125}, {"band": "recess", "u_span": 0.125}]
    k.lathe(base, prof, segs, smooth=[False] * 12, n=8, axis=(0, 0, -1))
    # a rope sling from the breech up to the shoulder
    k.sweep(np.array([base + v3(0, 0.118, -0.06), base + v3(-0.01, 0.17, -0.03), S + v3(-0.02, 0.06, -0.02)]), Profile.circle(0.014, 4, {"band": "rope"}), flip=True, us=1.0, N0=(1, 0, 0))
    # the muzzle's fire
    c = S + MUZZLE + v3(0, 0, 0.02 + 0.15 - 0.15)
    c = base + v3(0, 0, -0.535)
    n = 8
    P = [c + v3(0, 0, -0.012)] + [c + v3(math.cos(2 * math.pi * i / n) * 0.068, math.sin(2 * math.pi * i / n) * 0.068, 0.0) for i in range(n)]
    col = np.array([[1.0, 1.0, 1.0, 1.0]] + [[0.5, 0.5, 0.5, 1.0]] * n)
    kg.emit(P, [(0.5, 0.5)] * len(P), [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], GLOW, face_to=c + v3(0, 0, -5), col=col)
    return k, kg


if __name__ == "__main__":
    from prop import export_prop
    ao = "--noao" not in sys.argv
    body = build_body()
    arm, glow = build_arm()
    parts = [{"name": "Body", "kit": body}, {"name": "ArmR", "kit": arm, "pivot": tuple(SHOULDER), "parent": "Body"},
             {"name": "Muzzle", "kit": glow, "pivot": tuple(SHOULDER + MUZZLE), "parent": "ArmR", "ao": False},
             {"name": "Slit", "kit": build_slit(), "pivot": tuple(SLIT), "parent": "Body", "ao": False}]
    print("reader_od", {p["name"]: p["kit"].stats()["main_tris"] for p in parts}, sum(p["kit"].stats()["main_tris"] for p in parts))
    export_prop("reader_od", parts, ao=ao, ao_strength=0.5, ao_distance=0.5, ground=True, extra={"faces": "-z", "shoulder": [float(v) for v in SHOULDER]})
