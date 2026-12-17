"""Order seals (props "order_seal" and "order_seal_iron"). CLAUDE PROPOSAL.

The Order shut a door by bolting an iron collar to it, laying one iron bar
across the collar and pouring red sealing-glass over both. The ring with the
bar through it IS their mark: a circle struck through, the refusal of a mark.
The glass is brittle: weapon fire shatters it and the bar falls away; the
collar and a few red teeth of glass stay on the door.

order_seal_iron: the same seal caged by two more iron straps and a forged hub,
so only six small windows of glass show. Beam fire glances off; a missile
cracks it.

Prop space: faces +Z, the back (z = 0) sits on the wall, radius 0.565 m,
0.27 m deep. Wall-mounted, no ground.

Nodes:  Collar  iron ring with eight square studs. Stays after breaking.
        Teeth   broken teeth of glass left in the collar; the script shows them
                after shatter() (and moves the node onto the collar at start)
        Glass   the poured disc: uneven facets, a stamped ring, the bed of the bar
        Bar     the cranked iron bar across it (at +0.5 rad, as the prologue had it)
        Bands   (iron variant only) two straps and the hub
        Shard   one sliver of glass: the script copies it for the burst, hidden otherwise

    python3 tools/art2/props/order_seal.py
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, v3, UP, unit
from order_bits import od_kit, disc, sq_bolt

BAR_ANG = 0.5
GLASS_Z = 0.14
GLASS_R = 0.372
DOME = 0.07
EDGE = (0.8, 0.82, 0.86, 1.0)
SHARD_AT = (0.0, 0.0, 4.0)          # built far from the seal so its AO stays clean
TEETH_AT = (0.0, 0.0, 2.5)          # likewise: the script puts the Teeth node back on the collar


def collar():
    k = od_kit()
    nodes = [(0.565, 0.0), (0.553, 0.06), (0.455, 0.06), (0.436, 0.18), (0.386, 0.18), (0.364, GLASS_Z - 0.005)]
    segs = [{"band": "iron_edge", "col": EDGE}, {"band": "iron_plate", "v": (0.30, 0.48)}, {"band": "iron"},
            {"band": "iron_edge", "col": EDGE}, {"band": "iron_dark"}]
    k.lathe((0, 0, 0), nodes, segs, smooth=False, n=16, axis=(0, 0, 1), ref=(0, 1, 0), u_span=1.0)
    for i in range(8):                                  # eight studs: square-headed bolts into the door
        a = 2 * math.pi * (i + 0.5) / 8
        rad = v3(math.cos(a), math.sin(a), 0)
        sq_bolt(k, rad * 0.503 + v3(0, 0, 0.06), (0, 0, 1), 0.072, 0.038, ang=a + 0.3 * math.sin(i * 2.7), up=(0, 1, 0))
    return k


def teeth():
    """What is left of the glass when the seal is broken: jagged red teeth round
    the inside of the collar. Its own node, shown by the script after shatter().
    (Built TEETH_AT away from the seal so the glass does not bake them black.)"""
    k = od_kit()
    off = v3(TEETH_AT)
    rng = np.random.default_rng(5)
    va, vb = k.band_v("seal_glass")
    for i in range(9):
        a = 2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / 9
        w = rng.uniform(0.10, 0.20)
        ln = rng.uniform(0.05, 0.15)
        rad = v3(math.cos(a), math.sin(a), 0)
        tan = v3(-math.sin(a), math.cos(a), 0)
        z = GLASS_Z - 0.004
        P = [rad * 0.372 - tan * w / 2 + v3(0, 0, z), rad * 0.372 + tan * w / 2 + v3(0, 0, z),
             rad * (0.372 - ln) + tan * rng.uniform(-0.05, 0.05) + v3(0, 0, z + rng.uniform(0.005, 0.04))]
        u = rng.uniform(0, 0.8)
        k.emit(np.array(P) + off, [(u, va), (u + 0.04, va), (u + 0.02, vb)], [(0, 1, 2)], "trim", face_to=off + v3(0, 0, 9))
    return k


def glass():
    k = od_kit()
    disc(k, (0, 0, GLASS_Z), (0, 0, 1), GLASS_R, "seal", n=10, up=UP, dome=DOME, rings=2, flat=True, jitter=0.09, seed=11, spin=0.2)
    return k


def bar_path(length, z_low, z_high, foot=0.10, rise=0.07):
    h = length / 2.0
    return [(-h, z_low), (-h + foot, z_low), (-h + foot + rise, z_high), (h - foot - rise, z_high), (h - foot, z_low), (h, z_low)]


def cranked(k, ang, pts, width, thick, band="iron_strap", bolt_at=None, col=None):
    """A flat iron bar through the centre at angle `ang`, following pts = [(s, z_top)].
    Every piece takes its own stretch of the strap texture so that one painted
    square bolt lands where it should: bolt_at[i] = distance along piece i
    (default: its middle; None on a slope = no bolt)."""
    d = v3(math.cos(ang), math.sin(ang), 0)
    p = v3(-math.sin(ang), math.cos(ang), 0)
    hw = width / 2.0
    va, vb = k.band_v(band, 0.08, 0.92)
    sa, sb = k.band_v("iron_edge")
    for i in range(len(pts) - 1):
        (s0, z0), (s1, z1) = pts[i], pts[i + 1]
        ln = math.hypot(s1 - s0, z1 - z0)
        flat = abs(z1 - z0) < 1e-6
        if bolt_at is not None and bolt_at[i] is not None:
            u0 = (0.75 - bolt_at[i]) / k.u_m          # painted bolts sit at 0.25 + 0.5 n metres of texture
        elif flat:
            u0 = (0.75 - ln / 2) / k.u_m
        else:
            u0 = 0.40 / k.u_m                         # between two bolts
        u1 = u0 + ln / k.u_m
        a, b = d * s0 + v3(0, 0, z0), d * s1 + v3(0, 0, z1)
        up = unit(np.cross(b - a, p))
        if up[2] < 0:
            up = -up
        P = [a - p * hw, b - p * hw, b + p * hw, a + p * hw]
        k.emit(P, [(u0, vb), (u1, vb), (u1, va), (u0, va)], [(0, 1, 2, 3)], "trim", face_to=(a + b) / 2 + up * 5, col=col)
        for sg in (-1, 1):
            Q = [a + p * hw * sg, b + p * hw * sg, b + p * hw * sg - up * thick, a + p * hw * sg - up * thick]
            k.emit(Q, [(u0, sa), (u1, sa), (u1, sb), (u0, sb)], [(0, 1, 2, 3)], "trim", face_to=(a + b) / 2 + p * sg * 5, col=EDGE)
    for (s, z), sg in ((pts[0], -1), (pts[-1], 1)):
        c = d * s + v3(0, 0, z)
        Q = [c - p * hw, c + p * hw, c + p * hw - v3(0, 0, thick), c - p * hw - v3(0, 0, thick)]
        k.emit(Q, [(0.1, sa), (0.13, sa), (0.13, sb), (0.1, sb)], [(0, 1, 2, 3)], "trim", face_to=c + d * sg * 5, col=EDGE)


def bar():
    k = od_kit()
    cranked(k, BAR_ANG, bar_path(1.20, 0.10, 0.245), 0.118, 0.05)
    return k


def bands():
    k = od_kit()
    for i in (1, 2):
        a = BAR_ANG + i * math.pi / 3
        cranked(k, a, [(-0.47, 0.222), (0.0, 0.222), (0.47, 0.222)], 0.10, 0.04, bolt_at=[0.06, 0.41])
    # hub: forged boss over the crossing, a square nut in its middle
    disc(k, (0, 0, 0.256), (0, 0, 1), 0.17, "boss", n=8, dome=0.035, rings=1, spin=BAR_ANG)
    va, vb = k.band_v("iron_edge")
    P, UV = [], []
    for j in range(9):
        a = 2 * math.pi * j / 8 + BAR_ANG
        P += [(math.cos(a) * 0.17, math.sin(a) * 0.17, 0.256), (math.cos(a) * 0.178, math.sin(a) * 0.178, 0.20)]
        UV += [(j * 0.03, va), (j * 0.03, vb)]
    k.emit(P, UV, [(j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2) for j in range(8)], "trim", face_away=(0, 0, 0.22), col=EDGE)
    return k


def shard():
    """One sliver of red glass (4 triangles), centred on its own node."""
    k = od_kit()
    c = v3(SHARD_AT)
    P = [c + v3(-0.055, -0.02, 0.0), c + v3(0.06, -0.035, 0.004), c + v3(0.01, 0.07, -0.004), c + v3(0.0, 0.0, 0.028)]
    va, vb = k.band_v("seal_glass")
    uv = [(0.31, va), (0.34, va), (0.325, vb), (0.325, (va + vb) / 2)]
    for f in ((0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)):
        pts = [P[i] for i in f]
        k.emit(pts, [uv[i] for i in f], [(0, 1, 2)], "trim", face_away=c + v3(0, 0, 0.008))
    return k


def build(iron):
    parts = [{"name": "Collar", "kit": collar()}, {"name": "Glass", "kit": glass()}, {"name": "Bar", "kit": bar()}]
    if iron:
        parts.append({"name": "Bands", "kit": bands()})
    parts.append({"name": "Teeth", "kit": teeth(), "pivot": TEETH_AT})
    parts.append({"name": "Shard", "kit": shard(), "pivot": SHARD_AT})
    return parts


if __name__ == "__main__":
    from prop import export_prop
    for name, iron in (("order_seal", False), ("order_seal_iron", True)):
        parts = build(iron)
        tris = {p["name"]: p["kit"].main.tri_count() for p in parts}
        print(name, tris, "total", sum(tris.values()))
        export_prop(name, parts, ao="--noao" not in sys.argv, ground=False, ao_distance=0.5, ao_strength=0.8,
                    extra={"proposal": "Claude proposal", "radius_m": 0.565, "depth_m": 0.28, "faces": "+Z", "iron": iron,
                           "aim": [0.0, 0.0, 0.15], "triangles": sum(tris.values())})
