"""Kit proof: a pointed-vault nave corridor (5 m wide, 4 bays of 3 m).
    python3 tools/art2/rooms/proof.py [--samples 48] [--size 1024]
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, Profile, arch_pts, v3, UP, unit

args = sys.argv[1:]
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 48
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 1024

k = Kit()
HW, LEN, BAY = 2.5, 12.0, 3.0
SPRING, RISE = 2.75, 2.6
NB = int(LEN / BAY)
room_c = v3(0, 1.5, -LEN / 2)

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
for i in range(NB):
    z = -(i + 0.5) * BAY
    top = SPRING + RISE - 0.1
    ly = 3.55
    k.pipe([(0, top, z), (0, ly + 0.55, z)], r=0.018, band="brass", n=6, caps=None)
    # lantern: brass cap, glowing glass body, brass foot
    k.lathe((0, ly, z), [(0.02, 0.55), (0.16, 0.42), (0.19, 0.36)], [{"band": "brass"}, {"band": "rib_brass"}], smooth=[False], n=8)
    k.lathe((0, ly, z), [(0.17, 0.36), (0.2, 0.18), (0.15, 0.0)], {"mat": "glow_ffc070_1.9", "vs": 1.0}, smooth=True, n=8)
    k.lathe((0, ly, z), [(0.16, 0.0), (0.1, -0.06), (0.02, -0.16)], [{"band": "rib_brass"}, {"band": "brass"}], smooth=[False], n=8)
    k.light((0, ly + 0.15, z), color=(1.0, 0.72, 0.42), energy=190.0, size=0.25)
    k.anchor("lamp", (0, ly + 0.18, z), color=[1.0, 0.72, 0.42], energy=1.6, range=7.0)

# ---- service pipes above the right cornice, one dropping down a pier
py = SPRING + 0.14
k.pipe([(HW - 0.13, py, 0), (HW - 0.13, py, -LEN)], r=0.075, band="pipe_iron")
k.pipe([(HW - 0.30, py - 0.02, 0), (HW - 0.30, py - 0.02, -7.2), (HW - 0.30, py - 0.5, -7.2), (HW - 0.22, 0.0, -7.2)], r=0.045, band="pipe_brass", bend=0.12)
k.pipe([(-HW + 0.13, py, 0), (-HW + 0.13, py, -LEN)], r=0.06, band="pipe_ivory")
for i in range(NB):   # sagging hose between piers on the left
    z0, z1 = -i * BAY - 0.3, -(i + 1) * BAY + 0.3
    pts = [(-HW + 0.2, SPRING - 0.55 - 0.25 * math.sin(math.pi * t), z0 + (z1 - z0) * t) for t in np.linspace(0, 1, 7)]
    k.pipe(pts, r=0.03, band="hose", n=6, bend=0.0, caps=None)

# ---- end walls: far = lancet window of cold glass, near = plain steel
def end_wall(z, facing, window):
    n = v3(0, 0, facing)
    pts = [(-HW, 0, z), (HW, 0, z), (HW, SPRING, z)] + [(x, SPRING + y, z) for (x, y) in reversed(arc[1:-1])] + [(-HW, SPRING, z)]
    P = np.array(pts)
    cen = P.mean(0)
    k.emit(np.vstack([P, cen]), k.tile_uv(np.vstack([P, cen]), n), [(i, (i + 1) % len(P), len(P)) for i in range(len(P))], "steel", face_to=cen + n)
    if window:
        w_arc = arch_pts(1.6, 1.5, 8)
        zz = z + facing * 0.05
        base, spr = 1.1, 3.0
        wp = [(-0.8, base, zz), (0.8, base, zz), (0.8, spr, zz)] + [(x, spr + y, zz) for (x, y) in reversed(w_arc[1:-1])] + [(-0.8, spr, zz)]
        WP = np.array(wp)
        wc = WP.mean(0)
        k.emit(np.vstack([WP, wc]), np.zeros((len(WP) + 1, 2)), [(i, (i + 1) % len(WP), len(WP)) for i in range(len(WP))], "glow_9fc8ff_1.5", face_to=wc + n)
        frame = Profile([(0.0, -0.1), (0.12, -0.1), (0.16, 0.0), (0.12, 0.1), (0.0, 0.1)], [{"band": "steel"}, {"band": "rib_steel"}, {"band": "rib_brass"}, {"band": "steel"}], smooth=False)
        loop = [(-0.8, base, zz), (-0.8, spr, zz)] + [(x, spr + y, zz) for (x, y) in w_arc[1:-1]] + [(0.8, spr, zz), (0.8, base, zz)]
        k.sweep(np.array(loop), frame, B=(0, 0, -facing), closed=True, toward=(0, 2.4, zz))
        for mx in (-0.27, 0.27):
            k.box((mx, (base + spr + 0.9) / 2, zz + facing * 0.03), (0.06, spr + 0.9 - base, 0.08), "brass")
        k.light((0, 2.6, z + facing * 0.6), color=(0.5, 0.7, 1.0), energy=110.0, kind="area", size=1.6, direction=(0, -0.15, facing))

end_wall(-LEN, 1.0, True)
end_wall(0.0, -1.0, False)

if __name__ == "__main__":
    print(k.stats())
    if "--nobake" not in args:
        from bake import build
        build(k, "proof", size=SIZE, samples=SAMPLES, world=(0.004, 0.007, 0.016))
