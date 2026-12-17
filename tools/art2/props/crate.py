"""Crusader supply crate (CLAUDE PROPOSAL look): a light bone-enamel case in a
thin steel frame with cast corners, a lid with brass draw latches, grab bars
and an oxblood stencil number. Paler and thinner than the room's containers:
it reads as the thing a shot will break.

    python3 tools/art2/props/crate.py
writes assets/art2/props/crate.glb/.json (1.1 m cube, as scripts/crate3d.gd)
and crate_small.glb/.json (0.62 m). Origin on the floor, centre of the base.
Nodes: "Body" (one material, cr_props) and "Shard1".."Shard7": the panels the
crate bursts into. They are parked above the crate in the file (so their baked
shading is clean); scripts/art/props/crate.gd hides them and burst() throws
them from the positions in the json ("shards").
Needs tools/art2/tex_props.py to have been run (cr_props.json).
"""
import json, math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, ROOT, v3, UP, unit


def props_kit():
    k = Kit()
    meta = json.load(open(os.path.join(ROOT, "assets", "art2", "crusader", "cr_props.json")))
    k.bands, k.u_m, k.trim = meta["bands"], meta["u_metres"], "cr_props"
    return k


def build(S=1.1):
    """S = edge length. Returns (body kit, [(shard kit, home position, outward normal)])."""
    k = props_kit()
    g = S / 1.1                      # everything scales with the crate
    hb = 0.535 * g                   # body half width
    y0, y1 = 0.05 * g, 0.85 * g      # body bottom / top (the lid sits above)
    fw, rd, sl = 0.085 * g, 0.028 * g, 0.02 * g      # frame width, panel recess, slope
    us = 1.0 / g
    shards = []
    sides = [((0, 0, 1), (1, 0, 0)), ((1, 0, 0), (0, 0, -1)), ((0, 0, -1), (-1, 0, 0)), ((-1, 0, 0), (0, 0, 1))]
    for si, (n, t) in enumerate(sides):
        n, t = v3(n), v3(t)

        def P(a, y, d=0.0):
            return t * a + UP * y + n * (hb - d)
        out = [(-hb, y0), (hb, y0), (hb, y1), (-hb, y1)]
        inn = [(-hb + fw, y0 + fw), (hb - fw, y0 + fw), (hb - fw, y1 - fw), (-hb + fw, y1 - fw)]
        pan = [(-hb + fw + sl, y0 + fw + sl), (hb - fw - sl, y0 + fw + sl), (hb - fw - sl, y1 - fw - sl), (-hb + fw + sl, y1 - fw - sl)]
        cen = P(0, (y0 + y1) / 2) + n
        for i in range(4):
            j = (i + 1) % 4
            # frame rail: the band runs along the rail, its outer edge on the crate's edge
            k.quad(P(*out[i]), P(*out[j]), P(*inn[j]), P(*inn[i]), {"band": "crate_frame", "us": us}, face_to=cen)
            k.quad(P(*inn[i]), P(*inn[j]), P(*pan[j], rd), P(*pan[i], rd), {"band": "crate_slope", "us": us}, face_to=cen)
        pw = pan[1][0] - pan[0][0]
        ph = pan[2][1] - pan[0][1]
        b = k.bands["crate_side"]
        k.quad(P(*pan[0], rd), P(*pan[1], rd), P(*pan[2], rd), P(*pan[3], rd),
               {"band": "crate_side", "us": 1.0 / pw}, u0=(si % 2) * 0.5, face_to=cen)
        shards.append(("side", P(0, (y0 + y1) / 2, rd), n, t, pw, ph, (si % 2) * 0.5))
    # ---- underside and two skids
    k.quad((-hb, y0, hb), (hb, y0, hb), (hb, y0, -hb), (-hb, y0, -hb), "crate_dark", face_to=(0, -5, 0))
    for sz in (-1, 1):
        k.box((0, y0 / 2, sz * 0.34 * g), (0.98 * g, y0, 0.13 * g), {"*": {"band": "crate_strap", "us": us}}, skip=("+y", "-y"))
    # ---- cast corners, standing proud of the frame
    cs, pr = 0.135 * g, 0.012 * g
    for sx in (-1, 1):
        for sz in (-1, 1):
            for yy in (y0 + cs / 2 - pr, y1 - cs / 2 + pr * 0.4):
                k.box((sx * (hb - cs / 2 + pr), yy, sz * (hb - cs / 2 + pr)), (cs, cs, cs), {"*": {"band": "crate_cast", "us": us}})
    # ---- seam, then the lid: an overhanging rim and a bevelled top
    hs = hb - 0.02 * g
    ly0, ly1 = 0.872 * g, S
    hl = 0.55 * g
    bv = 0.035 * g
    for n, t in sides:
        n, t = v3(n), v3(t)
        k.quad(t * -hs + UP * y1 + n * hs, t * hs + UP * y1 + n * hs, t * hs + UP * ly0 + n * hs, t * -hs + UP * ly0 + n * hs, "crate_dark", face_to=n * 5 + UP * y1)
        a, b2 = t * -hl + n * hl, t * hl + n * hl
        k.quad(a + UP * ly0, b2 + UP * ly0, b2 + UP * (ly1 - bv), a + UP * (ly1 - bv), {"band": "crate_rim", "us": us}, face_to=n * 5 + UP * ly1)
        ai, bi = t * -(hl - bv) + n * (hl - bv), t * (hl - bv) + n * (hl - bv)
        k.quad(a + UP * (ly1 - bv), b2 + UP * (ly1 - bv), bi + UP * ly1, ai + UP * ly1, {"band": "crate_frame", "us": us}, face_to=n * 5 + UP * (ly1 + 5))
        # lid underside lip (seen from below when the crate sits on a ledge)
        k.quad(t * -hl + n * hl + UP * ly0, t * hl + n * hl + UP * ly0, t * hs + n * hs + UP * ly0, t * -hs + n * hs + UP * ly0, "crate_dark", face_to=n * hl + UP * (ly0 - 5))
    ht = hl - bv
    k.quad((-ht, ly1, ht), (ht, ly1, ht), (ht, ly1, -ht), (-ht, ly1, -ht), {"band": "crate_lid", "us": 1.0 / (2 * ht)}, face_to=(0, 50, 0))
    shards.append(("lid", v3(0, ly1, 0), UP, v3(1, 0, 0), 2 * ht, 2 * ht, 0.0))
    # ---- brass draw latches across the seam, front and back
    lw, lh, ld = 0.085 * g, 0.19 * g, 0.03 * g
    for sz in (-1, 1):
        for sx in (-1, 1):
            c = v3(sx * 0.27 * g, (y1 + ly0) / 2 + 0.01 * g, sz * (hl + ld / 2 - 0.004 * g))
            face = "+z" if sz > 0 else "-z"
            k.box(c, (lw, lh, ld), {"*": "crate_brass", face: {"band": "crate_latch", "us": 0.125 / lw}}, skip=("-z" if sz > 0 else "+z",))
    # ---- grab bars on the two sides, in the panel recess
    for sx in (-1, 1):
        x_in, x_out = sx * (hb - rd - 0.005 * g), sx * (hb + 0.03 * g)
        yb = y0 + (y1 - y0) * 0.37
        path = [(x_in, yb, -0.17 * g), (x_out, yb, -0.17 * g), (x_out, yb, 0.17 * g), (x_in, yb, 0.17 * g)]
        r = 0.016 * g
        k.sweep(np.array(path), Profile.circle(r, 4, {"band": "crate_grip"}), flip=True, us=4.0 * us, N0=(0, 1, 0))
        for zz in (-0.17 * g, 0.17 * g):          # mounting pads
            k.box((sx * (hb - rd + 0.006 * g), yb, zz), (0.012 * g, 0.075 * g, 0.075 * g), "crate_brass", skip=("-x" if sx > 0 else "+x",))
    # ---- shards: 4 side panels, the lid in two, one bent frame rail
    out = []

    def panel(band, home, n, t, w, h, u0, u_frac=(0.0, 1.0), cut=0.0):
        """A loose panel: both faces textured, corners knocked off by `cut`."""
        sk = props_kit()
        up = np.cross(n, t)
        hw, hh = w / 2, h / 2
        pts = [(-hw, -hh + cut), (-hw + cut * 1.4, -hh), (hw, -hh), (hw, hh - cut * 0.7), (hw - cut, hh), (-hw, hh)]
        Pp = np.array([t * a + up * b_ for a, b_ in pts])
        va, vb = sk.band_v(band)
        bw = (u_frac[1] - u_frac[0]) * 0.5
        UV = np.array([(u0 + u_frac[0] * 0.5 + (a + hw) / w * bw, vb + (va - vb) * (b_ + hh) / h) for a, b_ in pts])
        faces = [(0, i, i + 1) for i in range(1, len(pts) - 1)]
        sk.emit(Pp, UV, faces, "trim", face_to=n * 5)
        vd = sk.band_v("crate_rim", 0.3, 0.6)                 # the inside: plain enamel
        sk.emit(Pp - n * 0.004 * g, np.array([((a + hw) / sk.u_m, vd[0] + (vd[1] - vd[0]) * (b_ + hh) / h) for a, b_ in pts]), faces, "trim", face_to=-n * 5,
                col=(0.72, 0.72, 0.74, 1.0))
        out.append((sk, v3(home), v3(n)))

    for kind, home, n, t, w, h, u0 in shards:
        if kind == "side":
            panel("crate_side", home, n, t, w, h, u0, cut=0.12 * g)
        else:
            for sx in (-1, 1):       # the lid breaks in two along its oxblood band
                panel("crate_lid", home + v3(0, 0, sx * h / 4), UP, v3(1, 0, 0), w, h / 2, 0.0, cut=0.1 * g)
    sk = props_kit()
    sk.box((0, 0, 0), (0.9 * g, 0.07 * g, 0.03 * g), {"*": {"band": "crate_frame", "us": us}})
    out.append((sk, v3(0, y1 - fw / 2, hb), v3(0, 0, 1)))
    return k, out


if __name__ == "__main__":
    from prop import export_prop
    for name, S in (("crate", 1.1), ("crate_small", 0.62)):
        k, shards = build(S)
        parts = [{"name": "Body", "kit": k}]
        homes = []
        for i, (sk, home, n) in enumerate(shards):
            park = v3(0.0, 3.0 + 1.5 * i, 0.0)           # parked clear of the body for the AO bake
            for arr in sk.main.P:
                arr += park
            parts.append({"name": "Shard%d" % (i + 1), "kit": sk, "pivot": tuple(park), "parent": "Body"})
            homes.append([round(float(v), 4) for v in home] + [round(float(v), 3) for v in n])
        # Vertex AO is useless on a mesh this coarse (every panel corner sits in a
        # crease and the whole panel goes black), so shade by hand: darker toward the floor.
        for P, C in zip(k.main.P, k.main.COL):
            C[:, :3] *= (0.70 + 0.30 * np.clip(P[:, 1] / (0.45 * S), 0.0, 1.0))[:, None]
        tris = k.stats()["main_tris"] + sum(s.stats()["main_tris"] for s, _, _ in shards)
        print(name, k.stats()["main_tris"], "body tris,", tris, "with shards")
        export_prop(name, parts, ao=False, extra={"size": S, "shards": homes})
