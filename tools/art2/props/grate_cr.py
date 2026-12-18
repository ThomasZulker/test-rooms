"""Crusader duct grate (CLAUDE PROPOSAL look): the light service grate a ball
bomb blows out (engine/entities/breakable.gd, need "bomb"). A bolted steel
frame, upright flat bars you can see through, a strap across them, and a
hazard-striped bottom rail: the stripe is the tell that this one comes off.

    python3 tools/art2/props/grate_cr.py
writes assets/art2/props/grate_cr.glb/.json: 1.2 m wide, 1.1 m high, 7 cm
thick, origin at its centre, the same on both faces (thin along z).
Nodes: "Body" and "Shard1".."Shard7" (four rails, three groups of bars),
parked above the grate in the file; scripts/art/props/grate_cr.gd throws them
from the positions in the json ("shards") when the grate breaks.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, v3, UP

W, H, T = 1.2, 1.1, 0.07
RW = 0.09                      # frame rail width
BARS = 6
BW, BT = 0.04, 0.018           # bar width, thickness


def rail_h(k, c, band):
    """A horizontal rail, length W, centred on c."""
    c = v3(c)
    k.box(c, (W, RW, T), {"*": "steel_dark", "+z": {"band": band, "us": 1.0, "v": (0.1, 0.9)}, "-z": {"band": band, "us": 1.0, "v": (0.1, 0.9)}, "+y": "steel", "-y": "steel"},
          bevel=0.008)
    for sx in (-1, 1):          # a brass bolt head at each end, both faces
        for sz in (-1, 1):
            k.lathe(c + v3(sx * (W / 2 - RW / 2), 0, sz * T / 2), [(0.026, 0.0), (0.026, 0.012), (0.012, 0.016), (0.0, 0.016)],
                    [{"band": "brass", "u_span": 0.125}, {"band": "brass", "u_span": 0.125}, {"band": "steel_bare", "u_span": 0.125}], smooth=[False, False], n=6, axis=(0, 0, sz))


def rail_v(k, c):
    """A side rail between the two horizontal ones."""
    c = v3(c)
    hh = H - 2 * RW
    for sz in (-1, 1):
        z = c[2] + sz * T / 2
        p = [(c[0] - sz * RW / 2, c[1] - hh / 2, z), (c[0] - sz * RW / 2, c[1] + hh / 2, z), (c[0] + sz * RW / 2, c[1] + hh / 2, z), (c[0] + sz * RW / 2, c[1] - hh / 2, z)]
        k.quad(p[0], p[1], p[2], p[3], {"band": "rivet_strip", "us": 1.0, "v": (0.1, 0.9)}, face_to=c + v3(0, 0, sz * 5))
    for sx in (-1, 1):
        x = c[0] + sx * RW / 2
        k.quad((x, c[1] - hh / 2, c[2] - T / 2), (x, c[1] - hh / 2, c[2] + T / 2), (x, c[1] + hh / 2, c[2] + T / 2), (x, c[1] + hh / 2, c[2] - T / 2), "steel_dark", face_to=c + v3(sx * 5, 0, 0))


def bars(k, c, xs):
    """Upright flat bars at the offsets xs from c, and a piece of the strap across them."""
    c = v3(c)
    hh = H - 2 * RW
    for x in xs:
        k.box(c + v3(x, 0, 0), (BW, hh, BT), {"*": "steel_bare", "+z": "steel", "-z": "steel"}, skip=("+y", "-y"))
    x0, x1 = min(xs) - 0.073, max(xs) + 0.073
    for sz in (-1, 1):
        k.box(c + v3((x0 + x1) / 2, 0.0, sz * (BT / 2 + 0.008)), (x1 - x0, 0.05, 0.016), {"*": "steel_dark", "+z": "rib_steel", "-z": "rib_steel"}, skip=("-z" if sz > 0 else "+z",))


def pieces():
    """[(build function, home centre, outward direction)]"""
    inner = W - 2 * RW
    step = inner / BARS
    xs = [-inner / 2 + step * (i + 0.5) for i in range(BARS)]
    out = [
        (lambda k, c: rail_h(k, c, "rivet_strip"), (0, H / 2 - RW / 2, 0), (0, 1, 0.6)),
        (lambda k, c: rail_h(k, c, "hazard"), (0, -H / 2 + RW / 2, 0), (0, 0.3, -0.8)),
        (rail_v, (-W / 2 + RW / 2, 0, 0), (-1, 0.2, 0.5)),
        (rail_v, (W / 2 - RW / 2, 0, 0), (1, 0.2, -0.5)),
    ]
    for g in range(3):
        grp = xs[g * 2:g * 2 + 2]
        cx = sum(grp) / 2
        out.append((lambda k, c, o=[x - cx for x in grp]: bars(k, c, o), (cx, 0, 0), ((g - 1) * 0.5, 0.4, 1 if g % 2 else -1)))
    return out


if __name__ == "__main__":
    from prop import export_prop
    body = Kit()
    parts = [{"name": "Body", "kit": body}]
    homes = []
    for i, (fn, home, n) in enumerate(pieces()):
        fn(body, home)
        sk = Kit()
        fn(sk, (0, 0, 0))
        park = v3(0.0, 3.0 + 1.5 * i, 0.0)
        for arr in sk.main.P:
            arr += park
        parts.append({"name": "Shard%d" % (i + 1), "kit": sk, "pivot": tuple(park), "parent": "Body"})
        nn = v3(n) / np.linalg.norm(v3(n))
        homes.append([round(float(v), 4) for v in home] + [round(float(v), 3) for v in nn])
    print("grate_cr", body.stats()["main_tris"], "tris")
    export_prop("grate_cr", parts, ao=False, extra={"width": W, "height": H, "thick": T, "shards": homes})
