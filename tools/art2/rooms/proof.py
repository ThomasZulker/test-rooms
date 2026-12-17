"""Kit proof and Fx2 testbed: a pointed-vault nave corridor (5 m wide, 4 bays of 3 m)
with an anchor of every effect kind (scripts/art/fx2.gd).
    python3 tools/art2/rooms/proof.py [--samples 48] [--size 1024] [--only proof|proof_alarm]
    python3 tools/art2/rooms/proof.py --fx        rewrite only the "fx" lists of the sidecars (no bake)
Builds three rooms: "proof", "proof_alarm" (same walls; emergency light, beacons, fire, smoke)
and "proof_bus" (the lanterns are on a switched circuit, one zone per bay: the test room of
kit.circuit() / bake.build(circuit=) / Art2.set_zone; view it with --zones=1 or --zones=1,0.5,0,1).
"""
import json, math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, arch_pts, v3, UP, unit

args = sys.argv[1:]
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 48
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 1024
ONLY = args[args.index("--only") + 1] if "--only" in args else ""

HW, LEN, BAY = 2.5, 12.0, 3.0
SPRING, RISE = 2.75, 2.6
NB = int(LEN / BAY)
room_c = v3(0, 1.5, -LEN / 2)
WARM = [1.0, 0.72, 0.42]
COLD = [0.55, 0.72, 1.0]
RED = [1.0, 0.14, 0.05]
# the mouth in the near wall: a pointed opening onto space, held shut by an air field
M_SPAN, M_SPRING, M_RISE = 3.0, 2.3, 2.2


def vault_y(x):
    """Height of the vault web above the floor at x."""
    c = (RISE * RISE - HW * HW) / (2 * HW)
    return SPRING + math.sqrt((HW + c) ** 2 - (abs(x) + c) ** 2)


def make(alarm=False, bus=False):
    k = Kit()
    # ---- floor: deck plates, a recessed centre grating between tread strips
    k.plane([(-HW, 0, 0), (-0.6, 0, 0), (-0.6, 0, -LEN), (-HW, 0, -LEN)], "deck", face_to=room_c)
    k.plane([(0.6, 0, 0), (HW, 0, 0), (HW, 0, -LEN), (0.6, 0, -LEN)], "deck", face_to=room_c)
    k.plane([(-0.5, -0.06, 0), (0.5, -0.06, 0), (0.5, -0.06, -LEN), (-0.5, -0.06, -LEN)], "grate", scale=1.0, face_to=room_c)
    for sx in (-1, 1):
        x0, x1 = sx * 0.6, sx * 0.5
        k.quad((x0, 0.0, 0), (x0, 0.0, -LEN), (x1, 0.0, -LEN), (x1, 0.0, 0), {"band": "tread", "v": (0.0, 0.45)}, face_to=room_c)
        k.quad((x1, 0.0, 0), (x1, 0.0, -LEN), (x1, -0.06, -LEN), (x1, -0.06, 0), "steel_dark", face_to=v3(0, 0, -LEN / 2))

    # ---- walls: plinth, enamel cladding, blind arcade, cornice
    STACK = [("plinth", 0.5, 0.12), ({"mat": "enamel"}, 0.75, 0.03), ("arcade", 1.0, 0.07), ("cornice", 0.5, 0.18)]
    for sx in (-1, 1):
        k.wall((sx * HW, 0), (sx * HW, -LEN), 0.0, STACK, inward=(0, -LEN / 2))

    # ---- vault web (night-blue, brass stars) between the springings
    arc = arch_pts(2 * HW, RISE, 10)
    zs = np.linspace(0, -LEN, NB * 2 + 1)
    G = np.array([[(x, SPRING + y, z) for (x, y) in arc] for z in zs])
    k.grid(G, "vault", face_to=room_c)

    # ---- transverse ribs + piers at every bay line
    RIB = Profile([(-0.16, 0.0), (-0.16, 0.10), (-0.08, 0.22), (0.08, 0.22), (0.16, 0.10), (0.16, 0.0)],
                  [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}],
                  smooth=[False, False, False, False])
    PIER = [(0.26, 0.0), (0.26, 0.12), (0.19, 0.2), (0.15, 0.24), (0.15, SPRING - 0.5), (0.19, SPRING - 0.44), (0.25, SPRING - 0.3), (0.25, SPRING - 0.06), (0.21, SPRING)]
    PIER_S = [{"band": "steel"}, {"band": "rib_steel"}, {"band": "brass"}, {"band": "pipe_iron"}, {"band": "brass"}, {"band": "rib_brass"}, {"band": "rib_brass"}, {"band": "brass"}]
    for i in range(NB + 1):
        z = -i * BAY
        z = min(max(z, -LEN + 0.16), -0.16)
        path = np.array([(x, SPRING + y, z) for (x, y) in arc])
        k.sweep(path, RIB, B=(0, 0, 1), toward=(0, SPRING, z))
        for sx in (-1, 1):
            k.lathe((sx * (HW - 0.02), 0, z), PIER, PIER_S, smooth=[False, False, False, False, False, False, False], n=12,
                    arc=(math.pi / 2 if sx > 0 else -math.pi / 2, math.pi * 1.5 if sx > 0 else math.pi / 2), ref=(1, 0, 0))

    # ---- ridge rib and a pendant lantern in every bay
    ridge = Profile([(-0.07, 0.0), (-0.05, 0.1), (0.05, 0.1), (0.07, 0.0)], [{"band": "brass"}, {"band": "rib_brass"}, {"band": "brass"}], smooth=[False, False])
    k.sweep(np.array([(0, SPRING + RISE - 0.02, 0), (0, SPRING + RISE - 0.02, -LEN)]), ridge, B=(1, 0, 0), toward=room_c)
    ly = 3.55
    for i in range(NB):
        z = -(i + 0.5) * BAY
        top = SPRING + RISE - 0.1
        k.pipe([(0, top, z), (0, ly + 0.55, z)], r=0.018, band="brass", n=6, caps=None)
        # lantern: brass cap, glowing glass body, brass foot. In the alarm the mains are down: the glass is a dull ember.
        k.lathe((0, ly, z), [(0.02, 0.55), (0.16, 0.42), (0.19, 0.36)], [{"band": "brass"}, {"band": "rib_brass"}], smooth=[False], n=8)
        k.circuit(bus)
        k.lathe((0, ly, z), [(0.17, 0.36), (0.2, 0.18), (0.15, 0.0)], {"mat": "glow_ff5a30_0.5" if alarm else "glow_ffc070_1.9", "vs": 1.0}, smooth=True, n=8)
        k.circuit(False)
        k.lathe((0, ly, z), [(0.16, 0.0), (0.1, -0.06), (0.02, -0.16)], [{"band": "rib_brass"}, {"band": "brass"}], smooth=[False], n=8)
        if bus:
            k.light((0, ly + 0.15, z), color=(1.0, 0.72, 0.42), energy=190.0, size=0.25, layer="bus")
            k.anchor("lamp", (0, ly + 0.18, z), color=WARM, energy=1.6, range=7.0, zone=i)
            k.anchor("halo", (0, ly + 0.18, z), color=WARM, size=1.5, zone=i)
        elif alarm:
            k.light((0, ly + 0.15, z), color=(1.0, 0.35, 0.18), energy=16.0, size=0.25)
            k.anchor("lamp", (0, ly + 0.18, z), color=[1.0, 0.35, 0.18], energy=0.3, range=5.0, flicker=0.5)
            k.anchor("halo", (0, ly + 0.18, z), color=[1.0, 0.35, 0.18], size=0.8, energy=0.45)
        else:
            k.light((0, ly + 0.15, z), color=(1.0, 0.72, 0.42), energy=190.0, size=0.25)
            k.anchor("lamp", (0, ly + 0.18, z), color=WARM, energy=1.6, range=7.0)
            k.anchor("halo", (0, ly + 0.18, z), color=WARM, size=1.5)

    # ---- service pipes above the right cornice, one dropping down a pier
    py = SPRING + 0.14
    k.pipe([(HW - 0.13, py, 0), (HW - 0.13, py, -LEN)], r=0.075, band="pipe_iron")
    k.pipe([(HW - 0.30, py - 0.02, 0), (HW - 0.30, py - 0.02, -7.2), (HW - 0.30, py - 0.5, -7.2), (HW - 0.22, 0.0, -7.2)], r=0.045, band="pipe_brass", bend=0.12)
    k.pipe([(-HW + 0.13, py, 0), (-HW + 0.13, py, -LEN)], r=0.06, band="pipe_ivory")
    for i in range(NB):   # sagging hose between piers on the left
        z0, z1 = -i * BAY - 0.3, -(i + 1) * BAY + 0.3
        pts = [(-HW + 0.2, SPRING - 0.55 - 0.25 * math.sin(math.pi * t), z0 + (z1 - z0) * t) for t in np.linspace(0, 1, 7)]
        k.pipe(pts, r=0.03, band="hose", n=6, bend=0.0, caps=None)

    # ---- far wall: a lancet window of cold glass
    def wall_fill(z, facing, inner=None):
        """End wall under the vault; inner = an opening's outline (same point count as the outer one)."""
        n = v3(0, 0, facing)
        outer = [(-HW, 0, z), (-HW, SPRING, z)] + [(x, SPRING + y, z) for (x, y) in arc[1:-1]] + [(HW, SPRING, z), (HW, 0, z)]
        if inner is None:
            P = np.array(outer)
            cen = P.mean(0)
            k.emit(np.vstack([P, cen]), k.tile_uv(np.vstack([P, cen]), n), [(i, (i + 1) % len(P), len(P)) for i in range(len(P))], "steel", face_to=cen + n)
            return
        P = np.array(list(inner) + outer)
        m = len(outer)
        faces = []
        for i in range(m - 1):
            faces += [(i, i + 1, m + i + 1), (i, m + i + 1, m + i)]
        k.emit(P, k.tile_uv(P, n), faces, "steel", face_to=v3(0, 4.9, z) + n * 3.0)

    z = -LEN
    wall_fill(z, 1.0)
    w_arc = arch_pts(1.6, 1.5, 8)
    zz = z + 0.05
    base, spr = 1.1, 3.0
    wp = [(-0.8, base, zz), (0.8, base, zz), (0.8, spr, zz)] + [(x, spr + y, zz) for (x, y) in reversed(w_arc[1:-1])] + [(-0.8, spr, zz)]
    WP = np.array(wp)
    wc = WP.mean(0)
    k.emit(np.vstack([WP, wc]), np.zeros((len(WP) + 1, 2)), [(i, (i + 1) % len(WP), len(WP)) for i in range(len(WP))], "glow_9fc8ff_1.5", face_to=wc + v3(0, 0, 1))
    frame = Profile([(0.0, -0.1), (0.12, -0.1), (0.16, 0.0), (0.12, 0.1), (0.0, 0.1)], [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "steel"}], smooth=False)
    loop = [(-0.8, base, zz), (-0.8, spr, zz)] + [(x, spr + y, zz) for (x, y) in w_arc[1:-1]] + [(0.8, spr, zz), (0.8, base, zz)]
    k.sweep(np.array(loop), frame, B=(0, 0, -1), closed=True, toward=(0, 2.4, zz))
    for mx in (-0.27, 0.27):
        k.box((mx, (base + spr + 0.9) / 2, zz + 0.03), (0.06, spr + 0.9 - base, 0.08), "brass")
    k.light((0, 2.6, z + 0.6), color=(0.5, 0.7, 1.0), energy=110.0, kind="area", size=1.6, direction=(0, -0.15, 1))
    # the window's light in the air: a shaft slanting down the nave, and the dust it shows
    sdir = unit(v3(0.0, -0.30, 1.0))
    k.anchor("shaft", (0, 2.85, z + 0.12), sdir, length=7.6, w0=1.5, w1=2.6, h0=3.0, h1=3.4, color=COLD, strength=0.10)
    k.anchor("halo", (0, 2.9, z + 0.1), (0, 0, 1), color=COLD, size=3.4, energy=0.5, cone=0.8)
    k.anchor("dust", (0, 1.9, -9.2), size=[1.6, 2.4, 4.6], color=[0.75, 0.86, 1.0], count=46)
    k.anchor("dust", (0, 2.6, -4.5), size=[2.6, 1.8, 2.6], color=[1.0, 0.82, 0.6], count=26, energy=0.8)

    # ---- near wall: the mouth. Pointed opening, deep steel-and-brass frame, air field across it.
    m_arc = arch_pts(M_SPAN, M_RISE, 10)
    hw = M_SPAN / 2
    inner = [(-hw, 0, 0), (-hw, M_SPRING, 0)] + [(x, M_SPRING + y, 0) for (x, y) in m_arc[1:-1]] + [(hw, M_SPRING, 0), (hw, 0, 0)]
    wall_fill(0.0, -1.0, inner)
    portal = Profile([(0.0, -0.2), (0.2, -0.2), (0.27, -0.06), (0.27, 0.06), (0.2, 0.2), (0.0, 0.2)],
                     [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "rib_steel"}, {"band": "steel"}], smooth=False)
    k.sweep(np.array(inner), portal, B=(0, 0, 1), closed=False, toward=(0, 2.0, 0))
    k.plane([(-hw, 0, 0.2), (hw, 0, 0.2), (hw, 0, 0), (-hw, 0, 0)], "deck", face_to=v3(0, 1, 0.1))
    k.light((0, 2.4, 1.2), color=(0.4, 0.55, 1.0), energy=55.0, kind="area", size=2.6, direction=(0, -0.1, -1))
    k.anchor("airfield", (0, 2.35, 0.06), (0, 0, -1), w=M_SPAN + 0.4, h=4.7, arch_span=M_SPAN, arch_spring=M_SPRING, arch_rise=M_RISE, color=[0.42, 0.72, 1.0])

    # ---- right wall, bay 1: a vent with a fan turning in it
    fz, fy, fr = -1.5, 1.9, 0.42
    k.lathe((HW - 0.075, fy, fz), [(fr + 0.1, 0.0), (fr + 0.1, 0.09), (fr + 0.03, 0.12), (fr, 0.03)],
            [{"band": "steel"}, {"band": "rib_brass"}, {"band": "steel_dark"}], smooth=[False, False], n=20, axis=(-1, 0, 0))
    k.lathe((HW - 0.075, fy, fz), [(0.0, 0.03), (fr, 0.03)], [{"band": "night"}], n=20, axis=(-1, 0, 0))
    k.anchor("fan", (HW - 0.155, fy, fz), (-1, 0, 0), radius=fr - 0.02, rpm=40 if alarm else 150)

    # ---- right wall, bay 2: a relay box with indicator lamps; steam from the brass pipe above it
    bz = -4.5
    k.box((HW - 0.09, 1.5, bz), (0.14, 0.62, 0.8), "steel", bevel=0.02)
    k.box((HW - 0.17, 1.5, bz), (0.02, 0.46, 0.64), "steel_dark")
    cols = [[1.0, 0.6, 0.15], [0.45, 0.9, 0.6], [0.6, 0.8, 1.0], [1.0, 0.6, 0.15], [0.45, 0.9, 0.6], [1.0, 0.16, 0.08]]
    for i in range(6):
        px, pyy = bz - 0.2 + 0.2 * (i % 3), 1.62 - 0.22 * (i // 3)
        if alarm:
            k.anchor("blink", (HW - 0.19, pyy, px), (-1, 0, 0), color=RED, size=0.14, period=0.5, duty=0.5, phase=(i % 3) * 0.33)
        else:
            k.anchor("blink", (HW - 0.19, pyy, px), (-1, 0, 0), color=cols[i], size=0.13, period=[1.2, 0.7, 2.6, 1.9, 3.3, 0.9][i], duty=[0.5, 0.3, 0.8, 0.6, 0.9, 0.15][i])
    k.anchor("steam", (HW - 0.30, py - 0.07, -5.3), unit(v3(-0.75, -0.5, 0.2)), length=1.3, period=0 if alarm else 5.0)
    k.anchor("steam", (HW - 0.26, 0.28, -7.2), unit(v3(-0.6, 0.7, 0.25)), length=0.7, opacity=0.2)

    # ---- left wall, bay 2: a console with two screens
    cz = -4.5
    k.box((-HW + 0.08, 1.45, cz), (0.14, 0.7, 1.5), "steel", bevel=0.02)
    k.anchor("screen", (-HW + 0.16, 1.5, cz - 0.3), (1, 0, 0), w=0.7, h=0.48, mode="text", color=[1.0, 0.62, 0.22])
    k.anchor("screen", (-HW + 0.16, 1.58, cz + 0.42), (1, 0, 0), w=0.42, h=0.3, mode="wave", color=[0.5, 0.85, 1.0])
    k.anchor("screen", (-HW + 0.16, 1.26, cz + 0.42), (1, 0, 0), w=0.42, h=0.22, mode="bars", color=[1.0, 0.62, 0.22])

    # ---- left wall, bay 3: a junction box with a torn cable that arcs; a drip from the rib above
    jz = -7.6
    k.box((-HW + 0.08, 2.0, jz), (0.14, 0.36, 0.3), "steel", bevel=0.02)
    k.pipe([(-HW + 0.16, 1.9, jz), (-HW + 0.3, 1.8, jz + 0.05), (-HW + 0.34, 1.55, jz + 0.12)], r=0.022, band="hose", n=6, bend=0.05, caps=None)
    k.anchor("sparks", (-HW + 0.34, 1.53, jz + 0.12), unit(v3(0.6, -0.2, 0.1)), period=2.2 if alarm else 3.6, light=True)
    dx, dz = 1.25, -3.0
    k.anchor("drip", (dx, vault_y(dx) - 0.26, dz + 0.16), fall=vault_y(dx) - 0.26, period=4.0)

    if alarm:
        # emergency state: beacons on two piers, a fire under the torn cable, smoke rolling up the wall
        for bx, bzz in ((HW - 0.3, -3.0), (-HW + 0.3, -9.0)):
            sx = 1.0 if bx > 0 else -1.0
            k.box((bx + sx * 0.06, 2.42, bzz), (0.12, 0.12, 0.12), "steel_dark", bevel=0.02)
            k.lathe((bx, 2.42, bzz), [(0.07, 0.0), (0.07, 0.1), (0.0, 0.14)], [{"mat": "glow_ff2a10_2.2", "vs": 1.0}, {"mat": "glow_ff2a10_2.2", "vs": 1.0}], n=8, axis=(-sx, 0, 0))
            k.light((bx - sx * 0.25, 2.42, bzz), color=(1.0, 0.1, 0.04), energy=70.0, size=0.2)
            k.anchor("beacon", (bx - sx * 0.07, 2.42, bzz), (-sx, 0, 0), color=RED, period=1.5, length=3.2, light=True)
        fpos = (-HW + 0.55, 0.0, jz + 0.1)
        k.light((fpos[0] + 0.1, 0.6, fpos[2]), color=(1.0, 0.42, 0.12), energy=120.0, size=0.5)
        k.anchor("fire", fpos, size=0.9, light=True)
        k.anchor("fire", (fpos[0] + 0.25, 0.0, fpos[2] - 0.75), size=0.5)
        k.anchor("smoke", (fpos[0], 1.1, fpos[2]), size=1.0, glow=0.8, rise=0.75)
    return k


def write_fx(k, name):
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "art2", "rooms", name + ".json")
    d = json.load(open(p))
    d["fx"] = k.fx
    json.dump(d, open(p, "w"), indent=1)
    print("fx ->", name, len(k.fx))


if __name__ == "__main__":
    for name, alarm in (("proof", False), ("proof_alarm", True), ("proof_bus", False)):
        if ONLY and ONLY != name:
            continue
        bus = name == "proof_bus"
        k = make(alarm, bus)
        print(name, k.stats()["main_tris"], "tris", len(k.fx), "anchors")
        if "--fx" in args:
            write_fx(k, name)
        elif "--nobake" not in args:
            from bake import build
            cir = {"axis": (0, 0, -1), "from": 0.0, "to": LEN, "zones": [(i + 0.5) * BAY for i in range(NB)]} if bus else None
            build(k, name, size=SIZE, samples=SAMPLES, world=(0.004, 0.007, 0.016), circuit=cir)
