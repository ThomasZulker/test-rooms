"""Builds the Sandfall Ruins showcase room (Sunward Court) in Blender, bakes its
light into a lightmap, and exports assets/sunward/court.glb + lightmap.png.
Run (Blender as a Python module, `pip install bpy`):
    python3 tools/sunward_blender.py [--samples 96] [--size 1024]
Blender is Z-up; glTF export turns it into Godot's Y-up (Godot z = -Blender y).
Room: x -18..18, y -18..18 (Blender), floor at z 0. The player enters at the
south (y -14) looking north.
"""
import math, os, sys, random, time
import bpy, bmesh
from mathutils import Vector, Matrix, noise

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "sunward")
args = sys.argv
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 96
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 1024
R = random.Random(5)
HALF = 18.0
WALL_H = 12.0
WATERLINE = 6.0
# Sun: light travels toward the north-east and down (Godot dir (0.5,-0.75,-0.45)).
SUN_DIR = Vector((0.5, 0.45, -0.75)).normalized()   # Blender coords

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- mesh builder
class Builder:
    """Collects quads/tris per material with per-face UV1 and vertex colour."""
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.color.new("Col")
        self.mats = []

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def face(self, pts, mat, tint=(1, 1, 1), uv_scale=0.5, uv_off=(0.0, 0.0)):
        vs = [self.bm.verts.new(p) for p in pts]
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = self.mat(mat)
        n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[0]))
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            p = loop.vert.co
            if ax == 2:
                u, v = p.x, p.y
            elif ax == 1:
                u, v = p.x, p.z
            else:
                u, v = p.y, p.z
            loop[self.uv].uv = (u * uv_scale + uv_off[0], v * uv_scale + uv_off[1])
            loop[self.col] = (tint[0], tint[1], tint[2], 1.0)
        return f

    def box(self, c, size, mat, rot=None, tint=(1, 1, 1), chamfer=0.0, skip=(), uv_scale=0.5, uv_off=None, cham_faces=None):
        """Box centred at c. chamfer bevels the front (+local y... all) edges of
        the outward faces cheaply: each face is inset and pushed out."""
        if uv_off is None:
            uv_off = (R.random(), R.random())
        m = rot or Matrix.Identity(3)
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        c = Vector(c)
        def P(x, y, z):
            return c + m @ Vector((x, y, z))
        faces = {
            "+x": [(hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz)],
            "-x": [(-hx, hy, -hz), (-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz)],
            "+y": [(hx, hy, -hz), (-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz)],
            "-y": [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)],
            "+z": [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)],
            "-z": [(-hx, hy, -hz), (hx, hy, -hz), (hx, -hy, -hz), (-hx, -hy, -hz)],
        }
        for k, q in faces.items():
            if k in skip:
                continue
            if chamfer > 0 and (cham_faces is None or k in cham_faces):
                # Inset the face by `chamfer` and connect with a sloped band:
                # the bevel catches the light like real dressed stone.
                cen = Vector((0, 0, 0))
                for p in q:
                    cen += Vector(p)
                cen /= 4
                nrm = Vector({"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}[k])
                inner = []
                for p in q:
                    d = Vector(p) - cen
                    shrink = Vector([0 if abs(nrm[i]) > 0.5 else (chamfer if d[i] > 0 else -chamfer) for i in range(3)])
                    inner.append(Vector(p) - shrink)
                outer = [Vector(p) - nrm * chamfer for p in q]
                self.face([P(*p) for p in inner], mat, tint, uv_scale, uv_off)
                for i in range(4):
                    j = (i + 1) % 4
                    self.face([P(*outer[i]), P(*outer[j]), P(*inner[j]), P(*inner[i])], mat, tint, uv_scale, uv_off)
            else:
                self.face([P(*p) for p in q], mat, tint, uv_scale, uv_off)

    def grid(self, x0, y0, x1, y1, step, hfun, mat, uv_scale=0.25, tint=(1, 1, 1), keep=None):
        nx, ny = int((x1 - x0) / step), int((y1 - y0) / step)
        H = [[hfun(x0 + i * step, y0 + j * step) for j in range(ny + 1)] for i in range(nx + 1)]
        for i in range(nx):
            for j in range(ny):
                hs = [H[i][j], H[i + 1][j], H[i + 1][j + 1], H[i][j + 1]]
                if keep and not keep(hs):
                    continue
                xa, ya = x0 + i * step, y0 + j * step
                self.face([(xa, ya, hs[0]), (xa + step, ya, hs[1]), (xa + step, ya + step, hs[2]), (xa, ya + step, hs[3])],
                          mat, tint, uv_scale, (0, 0))

    def to_object(self, name, smooth=False):
        me = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0005)
        if smooth:
            for f in self.bm.faces:
                f.smooth = True
        self.bm.to_mesh(me)
        self.bm.free()
        for mn in self.mats:
            me.materials.append(MATS[mn])
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        return ob

# Materials: base colours only matter for the bake's bounce light.
MATS = {}
def make_mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.95
    MATS[name] = m
make_mat("stone", (0.62, 0.42, 0.25))
make_mat("paving", (0.52, 0.40, 0.29))
make_mat("sand", (0.75, 0.55, 0.33))
make_mat("bark", (0.16, 0.11, 0.07))
make_mat("leaf", (0.15, 0.30, 0.10))

B = Builder()

def stone_tint():
    v = 0.93 + R.random() * 0.1
    w = R.random() * 0.04
    return (v + w, v, v - w)

# ---------------------------------------------------------------- walls
def wall(a, b, h, inward, holes=(), ragged=0.0, thick=1.2, erode=0.02, frieze=True, pier_every=7.2):
    """Dressed-stone wall from a to b (ground points), facing `inward`:
    plinth course, regular ashlar courses, piers, a carved frieze of sun discs
    and wave crests (the flood), and a cornice. holes: (u0, u1, z0, z1)
    openings (u = metres from a). ragged: how much of the top has fallen."""
    a, b = Vector((a[0], a[1], 0.0)), Vector((b[0], b[1], 0.0))
    L = (b - a).length
    d = (b - a).normalized()
    n = Vector((inward[0], inward[1], 0.0)).normalized()
    rot = Matrix((d, n, Vector((0, 0, 1)))).transposed()
    seed = a.x * 0.13 + a.y * 0.07
    def top_at(u):
        if ragged <= 0:
            return h
        t = noise.noise(Vector((seed + u * 0.11, 1.7, 3.1))) * 0.6 + noise.noise(Vector((seed + u * 0.37, 4.2, 1.3))) * 0.4
        return h - ragged * min(1.0, max(0.0, 0.45 + t))
    def in_hole(u0, u1, z0, z1):
        for (hu0, hu1, hz0, hz1) in holes:
            if u1 > hu0 + 0.01 and u0 < hu1 - 0.01 and z1 > hz0 and z0 < hz1:
                return True
        return False
    def at(u, out, z):
        return a + d * u + n * out + Vector((0, 0, z))
    def block(u0, u1, z0, z1, depth, out, tint=None, cham=0.05):
        if u1 - u0 < 0.25 or z1 - z0 < 0.1:
            return
        if z1 > top_at((u0 + u1) / 2) + 0.02 or in_hole(u0, u1, z0, z1):
            return
        B.box(at((u0 + u1) / 2, out - depth / 2, (z0 + z1) / 2), (u1 - u0 - 0.03, depth, z1 - z0 - 0.03), "stone",
              rot=rot, tint=tint or stone_tint(), chamfer=cham, skip=("-y",), cham_faces=("+y", "+z"))
    def courses(u_a, u_b, z_a, z_b, ch, lmin, lmax, depth, out, cham=0.05):
        z = z_a
        row = 0
        while z < z_b - 0.05:
            z1 = min(z + ch, z_b)
            u = u_a - (R.uniform(0.4, 1.0) if row % 2 else 0.0)
            while u < u_b - 0.05:
                bl = R.uniform(lmin, lmax)
                u0, u1 = max(u, u_a), min(u + bl, u_b)
                if not (R.random() < erode * (z / h) ** 2 * 3):
                    block(u0, u1, z, z1, depth + R.uniform(-0.01, 0.015), out + R.uniform(-0.008, 0.012), cham=cham)
                u += bl
            z = z1
            row += 1
    PL, FZ0, FZ1, CO = 1.1, h - 2.4, h - 1.3, h - 0.6
    # Plinth course: deeper, taller stones.
    courses(0, L, 0, PL, PL, 2.4, 3.4, 0.7, 0.72, cham=0.08)
    # Body: regular courses between plinth and frieze.
    courses(0, L, PL, FZ0, 0.92, 1.5, 2.5, 0.5, 0.5)
    if frieze:
        # Frieze band: recessed panel, raised sun discs alternating with wave crests.
        courses(0, L, FZ0, FZ1, FZ1 - FZ0, 3.0, 3.6, 0.38, 0.38, cham=0.02)
        k = 0
        u = 0.9
        while u < L - 0.6:
            z = (FZ0 + FZ1) / 2
            if z + 0.5 < top_at(u) and not in_hole(u - 0.5, u + 0.5, FZ0, FZ1):
                if k % 2 == 0:
                    seg = 10
                    c = at(u, 0.38, z)
                    r = 0.38
                    ring = [c + d * math.cos(2 * math.pi * i / seg) * r + Vector((0, 0, math.sin(2 * math.pi * i / seg) * r)) for i in range(seg)]
                    front = [p + n * 0.09 for p in ring]
                    inner = [c + n * 0.12 + (p - c) * 0.55 for p in ring]
                    for i in range(seg):
                        j = (i + 1) % seg
                        B.face([ring[j], ring[i], front[i], front[j]], "stone", (1.05, 1.02, 0.98))
                        B.face([front[j], front[i], inner[i], inner[j]], "stone", (1.05, 1.02, 0.98))
                    B.face(list(reversed(inner)), "stone", (1.08, 1.05, 1.0))
                else:
                    # wave crest: a raised arc band
                    seg = 8
                    for i in range(seg):
                        t0, t1 = math.pi * i / seg, math.pi * (i + 1) / seg
                        p0 = at(u - math.cos(t0) * 0.45, 0.38, z - 0.25 + math.sin(t0) * 0.42)
                        p1 = at(u - math.cos(t1) * 0.45, 0.38, z - 0.25 + math.sin(t1) * 0.42)
                        q0 = at(u - math.cos(t0) * 0.3, 0.38, z - 0.25 + math.sin(t0) * 0.28)
                        q1 = at(u - math.cos(t1) * 0.3, 0.38, z - 0.25 + math.sin(t1) * 0.28)
                        o = n * 0.08
                        B.face([p0 + o, p1 + o, q1 + o, q0 + o], "stone", (1.05, 1.02, 0.98))
                        B.face([p0, p1, p1 + o, p0 + o], "stone", (1.0, 0.97, 0.94))
                        B.face([q1, q0, q0 + o, q1 + o], "stone", (1.0, 0.97, 0.94))
            u += 1.6
            k += 1
        courses(0, L, FZ1, CO, CO - FZ1, 1.8, 2.6, 0.5, 0.5)
        # Cornice: a projecting top course.
        courses(0, L, CO, h, h - CO, 2.0, 3.0, 0.85, 0.85, cham=0.07)
    else:
        courses(0, L, FZ0, h, 0.92, 1.5, 2.5, 0.5, 0.5)
    # Piers.
    if pier_every:
        u = pier_every / 2
        while u < L - 1.0:
            if not in_hole(u - 0.8, u + 0.8, 0, h):
                z = PL
                while z < FZ0 - 0.05:
                    z1 = min(z + 0.92 * 2, FZ0)
                    block(u - 0.6, u + 0.6, z, z1, 0.8, 0.8, cham=0.06)
                    z = z1
            u += pier_every
    # Core behind everything, following the broken top in 1 m steps.
    u = 0.0
    while u < L - 0.01:
        u1 = min(u + 1.0, L)
        ztop = min(top_at(u), top_at(u1), top_at((u + u1) / 2)) - 0.3
        spans = [(0.0, ztop)]
        for (hu0, hu1, hz0, hz1) in holes:
            if u1 > hu0 and u < hu1:
                spans = [(z0, min(z1, hz0)) for (z0, z1) in spans] + [(max(hz1, 0.0), ztop)]
        for (z0, z1) in spans:
            if z1 - z0 > 0.05:
                B.box(at((u + u1) / 2, 0.15 - thick / 2, (z0 + z1) / 2), (u1 - u, thick, z1 - z0), "stone", rot=rot,
                      tint=(0.82, 0.8, 0.78), skip=("-y",))
        u = u1

ARCH = (15.5, 20.5, 0.0, 8.0)   # south gateway: u along the south wall
NICHE = (16.6, 19.4, 0.4, 3.6)  # shrine niche in the west wall
wall((-HALF, -HALF), (HALF, -HALF), WALL_H, (0, 1), holes=[ARCH], ragged=2.5)       # south
wall((HALF, HALF), (-HALF, HALF), WALL_H + 1.0, (0, -1), ragged=1.5)                 # north
wall((-HALF, HALF), (-HALF, -HALF), WALL_H, (1, 0), holes=[NICHE], ragged=0.0)  # west (under the roof)
wall((HALF, -HALF), (HALF, HALF), WALL_H, (-1, 0), ragged=4.0, erode=0.05)         # east (the tree side)

# Shrine niche: a recess in the west wall with a stepped sill and a lintel.
nx = -HALF + 0.2
B.box((nx - 0.45, 0, 2.0), (0.9, 2.9, 4.0), "stone", tint=(0.7, 0.66, 0.6), skip=("-x",))        # back of the recess
B.box((nx + 0.2, 0, 0.2), (1.2, 3.4, 0.4), "stone", tint=stone_tint(), chamfer=0.04)            # sill
B.box((nx + 0.25, 0, 3.85), (1.0, 3.6, 0.5), "stone", tint=stone_tint(), chamfer=0.05)          # lintel
for s in (-1, 1):
    B.box((nx + 0.25, s * 1.6, 2.0), (0.9, 0.45, 3.6), "stone", tint=stone_tint(), chamfer=0.05)  # jambs
# South gateway arch: voussoirs around a round arch, keystone on top.
ax0, ax1 = -HALF + ARCH[0], -HALF + ARCH[1]
acx, ar = (ax0 + ax1) / 2, (ax1 - ax0) / 2
spring = 4.5
for k in range(9):
    t0, t1 = math.pi * k / 9, math.pi * (k + 1) / 9
    tm = (t0 + t1) / 2
    c = Vector((acx + math.cos(tm) * (ar + 0.45), -HALF + 0.35, spring + math.sin(tm) * (ar + 0.45)))
    rot = Matrix.Rotation(tm - math.pi / 2, 3, "Y").transposed()
    w = 2 * (ar + 0.45) * math.sin((t1 - t0) / 2) - 0.04
    big = 1.15 if k == 4 else 1.0
    B.box(c, (w, 0.8 * big, 0.9 * big), "stone", rot=Matrix.Rotation(-(tm - math.pi / 2), 3, "Y"), tint=stone_tint(), chamfer=0.05)
for s in (ax0 - 0.4, ax1 + 0.4):
    B.box((s, -HALF + 0.35, spring / 2), (0.8, 0.8, spring), "stone", tint=stone_tint(), chamfer=0.05)
# ---------------------------------------------------------------- tower (NE)
def tower(x0, y0, x1, y1, h):
    wall((x0, y0), (x1, y0), h, (0, -1), holes=[(2.6, 4.2, 14.0, 17.0), (2.6, 4.2, 6.0, 8.5)], ragged=4.0, frieze=False, pier_every=0)
    wall((x0, y0), (x0, y1), h, (-1, 0), holes=[(2.8, 4.0, 10.0, 12.5)], ragged=3.0, frieze=False, pier_every=0)
    # Dark interior behind the windows.
    B.box(((x0 + x1) / 2 + 0.6, (y0 + y1) / 2 + 0.6, h / 2), (x1 - x0 - 1.2, y1 - y0 - 1.2, h - 1), "stone", tint=(0.35, 0.3, 0.27))
tower(11.0, 11.0, HALF, HALF, 26.0)

# ---------------------------------------------------------------- floor
def sand_h(x, y):
    """Dune height above the paving: drifts against the north and east walls,
    a slope into the south gateway, cones under the two sandfalls."""
    h = -0.35
    h += max(0.0, (y - 4.0) / 14.0) ** 1.6 * 5.0                        # north drift
    h += max(0.0, (x - 9.0) / 9.0) ** 2.0 * 2.2 * (0.5 + 0.5 * math.sin(y * 0.25))   # east
    dx = x - acx
    if y < -12.0 and abs(dx) < 4.0:
        h += ((-12.0 - y) / 6.0) ** 1.4 * 6.5 * (1 - (abs(dx) / 4.0) ** 3)  # gateway drift
    for (cx, cy, r, ht) in ((-13.5, -4.0, 3.6, 2.4), (-13.5, 7.0, 3.0, 1.8)):
        dd = math.hypot(x - cx, y - cy)
        if dd < r:
            h = max(h, -0.35 + ht * (1 - dd / r) ** 1.5)
    h += max(0.0, 1.6 - math.hypot(x - 4.0, y - 3.0) * 0.25) * 0.5                      # a low dune mid-court
    for (wx, wy) in ((-17.0, None), (17.0, None), (None, -17.0)):                        # drifts at wall feet
        dd = abs(x - wx) if wx is not None else abs(y - wy)
        h += max(0.0, 1.0 - dd / 2.5) ** 2 * 0.9
    h += 0.3 * noise.noise(Vector((x * 0.16, y * 0.16, 0.5))) + 0.08 * noise.noise(Vector((x * 0.6, y * 0.6, 1.5)))
    return h

B.grid(-HALF + 0.05, -HALF - 6.0, HALF - 0.05, HALF - 0.05, 0.6, sand_h, "sand", uv_scale=0.3,
       keep=lambda hs: max(hs) > -0.22)
# Paving: running-bond slabs of mixed length; some tilted, sunk, cracked or missing.
yy = -HALF + 0.1
row = 0
while yy < HALF - 0.1:
    depth = R.choice((1.1, 1.3, 1.5))
    xx = -HALF + 0.1 - (R.uniform(0.3, 0.9) if row % 2 else 0.0)
    while xx < HALF - 0.1:
        ln = R.uniform(1.2, 2.2)
        x0, x1 = max(xx, -HALF + 0.1), min(xx + ln, HALF - 0.1)
        cx, cy = (x0 + x1) / 2, yy + depth / 2
        xx += ln
        if x1 - x0 < 0.3 or sand_h(cx, cy) > -0.08 or R.random() < 0.04:
            continue
        tilt = Matrix.Rotation(R.uniform(-0.035, 0.035), 3, "X") @ Matrix.Rotation(R.uniform(-0.035, 0.035), 3, "Y")
        sink = R.uniform(-0.07, 0.02)
        tt = 0.88 + R.random() * 0.16
        if R.random() < 0.12:   # cracked in two
            B.box((cx - (x1 - x0) / 4, cy, -0.13 + sink), ((x1 - x0) / 2 - 0.05, depth - 0.05, 0.3), "paving", rot=tilt, tint=(tt,) * 3, chamfer=0.035, skip=("-z",), cham_faces=("+z",))
            B.box((cx + (x1 - x0) / 4, cy, -0.16 + sink), ((x1 - x0) / 2 - 0.05, depth - 0.05, 0.3), "paving", rot=Matrix.Rotation(0.05, 3, "Y"), tint=(tt,) * 3, chamfer=0.035, skip=("-z",))
        else:
            B.box((cx, cy, -0.13 + sink), (x1 - x0 - 0.05, depth - 0.05, 0.3), "paving", rot=tilt, tint=(tt,) * 3, chamfer=0.035, skip=("-z",), cham_faces=("+z",))
    yy += depth
    row += 1
# Ground beneath everything (catches holes).
B.box((0, 0, -0.45), (2 * HALF, 2 * HALF, 0.3), "sand", skip=("-z",))

# ---------------------------------------------------------------- colonnade + roof (west)
CX = -10.0
def column(x, y, h, broken=False):
    seg = 16
    r = 0.55
    # Base plinth and torus-ish ring.
    B.box((x, y, 0.25), (1.6, 1.6, 0.5), "stone", tint=stone_tint(), chamfer=0.06)
    zs = [0.5]
    while zs[-1] < h - 0.1:
        zs.append(min(h, zs[-1] + R.uniform(1.3, 1.9)))
    for k in range(len(zs) - 1):
        z0, z1 = zs[k] + 0.02, zs[k + 1]
        off = R.uniform(-0.03, 0.03)
        tint = stone_tint()
        uo = (R.random(), R.random())
        top_cut = broken and k == len(zs) - 2
        for s in range(seg):
            a0, a1 = 2 * math.pi * s / seg, 2 * math.pi * (s + 1) / seg
            fl = lambda a: r * (1.0 - 0.06 * (0.5 + 0.5 * math.cos(a * seg)))   # fluting
            za1 = z1 - (R.uniform(0.0, 0.9) if top_cut else 0.0)
            p = [(x + off + math.cos(a0) * fl(a0), y + math.sin(a0) * fl(a0), z0),
                 (x + off + math.cos(a1) * fl(a1), y + math.sin(a1) * fl(a1), z0),
                 (x + off + math.cos(a1) * fl(a1), y + math.sin(a1) * fl(a1), za1),
                 (x + off + math.cos(a0) * fl(a0), y + math.sin(a0) * fl(a0), za1)]
            f = B.face(p, "stone", tint, 0.5, uo)
        if top_cut:
            B.face([(x + off + math.cos(2 * math.pi * s / seg) * r * 0.95, y + math.sin(2 * math.pi * s / seg) * r * 0.95, z1 - 0.5) for s in range(seg)], "stone", tint)
    if not broken:
        B.box((x, y, h + 0.3), (1.5, 1.5, 0.6), "stone", tint=stone_tint(), chamfer=0.08)   # capital
cols_y = [-14.0, -8.4, -2.8, 2.8, 8.4, 14.0]
for k, y in enumerate(cols_y):
    column(CX, y, 9.4, broken=(k == 4))
# Fallen drums of the broken column, lying in the sand.
for k, (dx, dy, yaw) in enumerate(((2.0, 9.6, 0.4), (3.7, 10.5, 0.9), (5.2, 9.2, 1.4))):
    rot = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(math.pi / 2, 3, "Y")
    c = Vector((CX + dx, dy, 0.5))
    seg = 12
    for s in range(seg):
        a0, a1 = 2 * math.pi * s / seg, 2 * math.pi * (s + 1) / seg
        q = [Vector((-0.8, math.cos(a0) * 0.55, math.sin(a0) * 0.55)), Vector((-0.8, math.cos(a1) * 0.55, math.sin(a1) * 0.55)),
             Vector((0.8, math.cos(a1) * 0.55, math.sin(a1) * 0.55)), Vector((0.8, math.cos(a0) * 0.55, math.sin(a0) * 0.55))]
        B.face([c + Matrix.Rotation(yaw, 3, "Z") @ Vector((p.z, p.y, p.x)) for p in q], "stone", stone_tint())
    for sgn in (-1, 1):
        B.face([c + Matrix.Rotation(yaw, 3, "Z") @ Vector((math.sin(2 * math.pi * s / seg) * 0.55, math.cos(2 * math.pi * s / seg) * 0.55, sgn * 0.8)).zyx for s in (range(seg) if sgn > 0 else reversed(range(seg)))], "stone", stone_tint())
# Architrave over the columns, broken where the column fell.
for k in range(len(cols_y) - 1):
    if k in (3, 4):
        continue
    y0, y1 = cols_y[k], cols_y[k + 1]
    B.box((CX, (y0 + y1) / 2, 10.3), (1.3, y1 - y0 + 1.4, 1.2), "stone", tint=stone_tint(), chamfer=0.06)
B.box((CX, (cols_y[3] + 8.4) / 2 - 1.2, 10.3), (1.3, 3.2, 1.2), "stone", tint=stone_tint(), chamfer=0.06)
# Roof: beams + slabs between the wall and the architrave, two holes.
ROOF_HOLES = [(-4.0, 1.8), (7.0, 1.5)]
for k in range(16):
    y0 = -HALF + k * 2.25
    yc = y0 + 1.125
    if any(abs(yc - hy) < hr for hy, hr in ROOF_HOLES) or (k in (13,) ):
        # Broken slab edge: a short stub on the wall side only.
        B.box(((-HALF + CX) / 2 - 2.2, yc, 11.1), ((CX + HALF) / 2 - 1.5 - 2.2, 2.2, 0.5), "stone", tint=stone_tint(), chamfer=0.05)
        continue
    B.box(((-HALF + CX) / 2, yc, 11.1), (CX + HALF, 2.2, 0.5), "stone", tint=stone_tint(), chamfer=0.05)
for k in range(9):
    yb = -HALF + 0.5 + k * 4.4
    if any(abs(yb - hy) < hr + 0.3 for hy, hr in ROOF_HOLES):
        continue
    B.box(((-HALF + CX) / 2, yb, 10.6), (CX + HALF, 0.45, 0.6), "stone", tint=stone_tint(), chamfer=0.04)

# Rubble: broken stones heaped at the foot of fallen wall sections.
def rock(c, size, tint):
    """An irregular broken stone: a box with jittered corners."""
    bm2 = bmesh.new()
    bmesh.ops.create_cube(bm2, size=1.0)
    for v in bm2.verts:
        v.co = Vector((v.co.x * size[0] * R.uniform(0.75, 1.15), v.co.y * size[1] * R.uniform(0.75, 1.15), v.co.z * size[2] * R.uniform(0.7, 1.1)))
    bmesh.ops.bevel(bm2, geom=list(bm2.edges), offset=min(size) * 0.12, segments=1, affect="EDGES")
    rot = Matrix.Rotation(R.uniform(0, 6.28), 3, "Z") @ Matrix.Rotation(R.uniform(-0.5, 0.5), 3, "X")
    uo = (R.random(), R.random())
    for f in bm2.faces:
        B.face([c + rot @ v.co for v in f.verts], "stone", tint, 0.5, uo)
    bm2.free()
for (cx, cy, spread, n) in ((15.5, -6.0, 2.5, 9), (15.6, 9.0, 2.0, 7), (-3.0, -16.4, 3.0, 6), (6.0, 16.0, 3.0, 6), (CX + 3.5, 8.2, 1.6, 6), (1.0, -1.5, 1.0, 2)):
    for k in range(n):
        x, y = cx + R.uniform(-spread, spread), cy + R.uniform(-spread * 0.6, spread * 0.6)
        sz = R.uniform(0.25, 0.7)
        rock(Vector((x, y, max(sand_h(x, y), 0.0) + sz * 0.35)), (sz * 1.6, sz * 1.1, sz), stone_tint())
# A few whole blocks that fell from the cornice.
for (x, y, yaw) in ((13.0, -3.0, 0.3), (12.0, 12.0, 1.1), (-4.0, 14.5, 0.7)):
    rot = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(R.uniform(-0.25, 0.25), 3, "Y")
    B.box((x, y, max(sand_h(x, y), 0.0) + 0.3), (2.3, 0.85, 0.75), "stone", rot=rot, tint=stone_tint(), chamfer=0.06)

court = B.to_object("court-col")

# ---------------------------------------------------------------- nature: tree, roots, succulents
N = Builder()
def tube(path, r0, r1, mat, seg=7, uv_scale=0.6):
    """Tapered tube along a polyline (path = list of Vectors)."""
    rings = []
    for i, p in enumerate(path):
        t = i / (len(path) - 1)
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        a = d.cross(up).normalized()
        b = d.cross(a).normalized()
        r = r0 + (r1 - r0) * t
        rings.append([p + (a * math.cos(2 * math.pi * s / seg) + b * math.sin(2 * math.pi * s / seg)) * r * (1 + 0.12 * noise.noise(p * 2 + Vector((s, 0, 0)))) for s in range(seg)])
    for i in range(len(rings) - 1):
        for s in range(seg):
            q = [rings[i][s], rings[i][(s + 1) % seg], rings[i + 1][(s + 1) % seg], rings[i + 1][s]]
            f = N.face(q, mat, (1, 1, 1), uv_scale)
            if f:   # bark UVs run along the tube
                for k, loop in enumerate(f.loops):
                    ii = i + (1 if k >= 2 else 0)
                    ss = s + (1 if k in (1, 2) else 0)
                    loop[N.uv].uv = (ss / seg * 2.0, ii * 0.5)

def curve(p0, p1, p2, n=10):
    return [p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t for t in (k / n for k in range(n + 1))]

# The tree stands just outside the east wall; its trunk leans over the wall.
base = Vector((HALF + 3.0, 2.0, 7.0))
trunk = curve(base, Vector((HALF + 1.5, 1.5, 14.0)), Vector((HALF - 2.5, 0.0, 17.5)), 8)
tube(trunk, 1.35, 0.55, "bark", seg=10)
for (dx, dy, dz) in ((-5, 4, 2.5), (-4, -5, 3.0), (-1, 4, 4.0), (1, -3, 3.5)):
    p0 = trunk[6]
    tube(curve(p0, p0 + Vector((dx * 0.5, dy * 0.5, dz)), p0 + Vector((dx, dy, dz + 1.0)), 5), 0.35, 0.12, "bark", seg=6)
# Roots: from the trunk over the wall top and down the inner face to the floor.
root_x = HALF - 0.3
for (y, spread, ln) in ((2.5, 1.5, 1.3), (0.5, -1.0, 1.1), (3.6, 3.0, 0.9), (-1.2, -2.5, 1.0), (1.6, 0.3, 1.25), (-3.0, -4.0, 0.7), (5.5, 4.0, 0.7), (0.0, -0.2, 0.6)):
    top_z = 9.0
    p = [Vector((HALF + 2.0, y * 0.7, 9.5)), Vector((HALF - 0.1, y, top_z + 0.4))]
    z = top_z
    yy = y
    while z > 0.2:
        z -= 0.7
        yy += spread * 0.1 + 0.35 * math.sin(z * 0.9 + y * 2.0)
        p.append(Vector((root_x - 0.25 - 0.25 * math.sin(z * 0.8 + y), yy, z)))
    p.append(Vector((root_x - 1.6, yy + spread * 0.4, -0.1)))
    tube(p, 0.42 * ln, 0.1, "bark", seg=7)
# Canopy: lumpy leaf clusters (modelled, not cards).
def blob(c, rad, mat):
    ico = bmesh.new()
    bmesh.ops.create_icosphere(ico, subdivisions=2, radius=1.0)
    for v in ico.verts:
        d = v.co.normalized()
        k = 1.0 + 0.32 * noise.noise(c * 0.3 + d * 2.2) + 0.12 * noise.noise(d * 6.0 + c)
        v.co = c + Vector((d.x * rad * k, d.y * rad * k, d.z * rad * k * 0.7))
    for f in ico.faces:
        pts = [v.co.copy() for v in f.verts]
        shade = 0.8 + 0.25 * max(0.0, (pts[0] - c).normalized().z)
        N.face(pts, mat, (shade * 0.95, shade, shade * 0.9), 0.7, (R.random(), R.random()))
    ico.free()
top = trunk[-1]
for k in range(34):
    a = k * 2.399
    rr = 0.8 + math.sqrt(k / 34.0) * 4.6
    c = top + Vector((math.cos(a) * rr - 1.2, math.sin(a) * rr, 1.6 + (1.0 - rr / 5.4) * 2.2 + R.uniform(-0.6, 0.6)))
    blob(c, R.uniform(0.9, 1.5), "leaf")
# Succulents: agave-like rosettes along wall bases and between slabs.
def rosette(c, size):
    leaves = 11
    for k in range(leaves):
        a = k * 2.399 + R.random() * 0.2
        lift = 0.35 + 0.5 * (k / leaves)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        tip = c + d * size * (1.0 - 0.3 * k / leaves) + Vector((0, 0, size * lift * 1.2))
        b0 = c + side * size * 0.14
        b1 = c - side * size * 0.14
        mid = c + d * size * 0.45 + Vector((0, 0, size * lift * 0.4))
        m0, m1 = mid + side * size * 0.16, mid - side * size * 0.16
        up = Vector((0, 0, size * 0.05))
        for q in ([b0, b1, m1, m0], [m0, m1, tip]):
            N.face(q, "leaf", (0.75, 0.95, 0.85), 1.0)
            N.face(list(reversed(q)), "leaf", (0.6, 0.75, 0.7), 1.0)
for (x, y, s) in ((-17.0, -12.0, 0.8), (-16.6, 13.0, 0.7), (16.5, -9.0, 0.9), (15.0, 6.5, 0.6), (-6.0, -16.7, 0.7),
                  (4.0, -16.6, 0.55), (-2.0, -5.0, 0.5), (6.0, 4.0, 0.45), (-8.6, -10.0, 0.6), (12.0, -15.5, 0.8)):
    rosette(Vector((x, y, max(sand_h(x, y), 0.02))), s)
nature = N.to_object("nature", smooth=True)

# ---------------------------------------------------------------- UV2 + bake
def add_lightmap_uv(ob):
    me = ob.data
    me.uv_layers.new(name="UV2")
    me.uv_layers.active = me.uv_layers["UV2"]
    bpy.context.view_layer.objects.active = ob
    for o in scene.objects:
        o.select_set(o == ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0, area_weight=0.0, scale_to_bounds=True)
    bpy.ops.uv.pack_islands(margin=0.0015, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")

def bake(ob, name, size):
    img = bpy.data.images.new(name, size, size, float_buffer=True)
    for m in ob.data.materials:
        nt = m.node_tree
        for n in list(nt.nodes):
            if n.type == "TEX_IMAGE":
                nt.nodes.remove(n)
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        nt.nodes.active = t
    for o in scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    ob.data.uv_layers.active = ob.data.uv_layers["UV2"]
    t0 = time.time()
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=6, use_clear=True)
    print("bake", name, "%.1fs" % (time.time() - t0))
    return img

for ob in (court, nature):
    add_lightmap_uv(ob)
    ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    for i, uvl in enumerate(ob.data.uv_layers):
        uvl.active_render = (uvl.name == "UVMap")

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 3
scene.render.bake.margin = 6
sun = bpy.data.lights.new("sun", "SUN")
sun.energy = 5.5
sun.color = (1.0, 0.86, 0.68)
sun.angle = math.radians(1.2)
so = bpy.data.objects.new("sun", sun)
scene.collection.objects.link(so)
so.rotation_euler = SUN_DIR.to_track_quat("-Z", "Y").to_euler()
world = bpy.data.worlds.new("sky")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.36, 0.55, 0.95, 1)
bg.inputs[1].default_value = 0.75
# Candle glow in the shrine niche (baked: warm light in the shade).
cl = bpy.data.lights.new("candles", "POINT")
cl.energy = 40
cl.color = (1.0, 0.62, 0.3)
cl.shadow_soft_size = 0.3
co = bpy.data.objects.new("candles", cl)
co.location = (-HALF + 1.0, 0.0, 1.4)
scene.collection.objects.link(co)

import numpy as np
from PIL import Image
lm_court = bake(court, "lm_court", SIZE * 2)
lm_nat = bake(nature, "lm_nature", SIZE // 2)

def save_lm(img, path, scale=4.0):
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3]
    print(path, "max %.2f mean %.3f p99 %.2f" % (px.max(), px.mean(), np.percentile(px, 99)))
    enc = np.sqrt(np.clip(px / scale, 0, 1))      # sqrt encoding: more precision in the shadows
    Image.fromarray((enc * 255 + 0.5).astype(np.uint8)).save(path)

save_lm(lm_court, os.path.join(OUT, "lightmap_court.png"))
save_lm(lm_nat, os.path.join(OUT, "lightmap_nature.png"))
for ob in (court, nature):
    print(ob.name, "tris", sum(len(p.vertices) - 2 for p in ob.data.polygons), "mats", [m.name for m in ob.data.materials])
for o in list(scene.objects):
    if o.type == "LIGHT":
        bpy.data.objects.remove(o)
for m in MATS.values():
    for n in list(m.node_tree.nodes):
        if n.type == "TEX_IMAGE":
            m.node_tree.nodes.remove(n)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "court.glb"), export_format="GLB", export_vertex_color="ACTIVE",
                          export_all_vertex_colors=False, export_materials="EXPORT", export_texcoords=True,
                          export_normals=True, export_lights=False, export_cameras=False)
print("EXPORTED")
