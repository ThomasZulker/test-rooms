"""Dresses a greybox room (exported by tools/export_room.tscn) as a Crusader ship
interior, bakes its light, exports assets/rooms/<room>.glb + lightmaps.
    python3 tools/dress_blender.py <normal.json> [<alarm.json>] [--samples 48]
Every box is dressed by its role (wall, ceiling, deck, gantry, machinery, cargo,
light strip); its collision stays the game's own box. Coordinates: the JSON is
in Godot space (Y up); Blender is Z up (b = (x, -z, y)).
Claude proposal palette: ivory enamel panels, navy structure, brass trim,
cool white light strips (red in the alarm bake).
"""
import json, math, os, random, sys, time
import bpy, bmesh
from mathutils import Vector, Matrix

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "rooms")
args = [a for a in sys.argv[1:]]
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 48
jsons = [a for a in args if a.endswith(".json")]
normal = json.load(open(jsons[0]))
alarm = json.load(open(jsons[1])) if len(jsons) > 1 else None
ROOM = normal["room"]
R = random.Random(hash(ROOM) & 0xFFFF)

def G2B(p):
    return Vector((p[0], -p[2], p[1]))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.color.new("Col")
        self.mats = []

    def face(self, pts, mat, tint=(1, 1, 1), uv_scale=0.5, uv_off=(0.0, 0.0)):
        """pts in Godot space."""
        if mat not in self.mats:
            self.mats.append(mat)
        try:
            f = self.bm.faces.new([self.bm.verts.new(G2B(p)) for p in pts])
        except ValueError:
            return None
        f.material_index = self.mats.index(mat)
        a, b, c = Vector(pts[0]), Vector(pts[1]), Vector(pts[2])
        n = (b - a).cross(c - a)
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop, p in zip(f.loops, pts):
            u, v = ((p[0], p[2]) if ax == 1 else (p[2], p[1]) if ax == 0 else (p[0], p[1]))
            loop[self.uv].uv = (u * uv_scale + uv_off[0], v * uv_scale + uv_off[1])
            loop[self.col] = (tint[0], tint[1], tint[2], 1.0)
        return f

    def box(self, c, s, mat, cham=0.0, skip=(), tint=(1, 1, 1), uv_scale=0.5, basis=None):
        """Axis-aligned (or basis-rotated) box in Godot space, optional chamfer."""
        c = Vector(c)
        m = basis or Matrix.Identity(3)
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        F = {
            "+x": ((1, 0, 0), [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)]),
            "-x": ((-1, 0, 0), [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)]),
            "+y": ((0, 1, 0), [(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)]),
            "-y": ((0, -1, 0), [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]),
            "+z": ((0, 0, 1), [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
            "-z": ((0, 0, -1), [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)]),
        }
        uo = (R.random(), R.random())
        for k, (nrm, q) in F.items():
            if k in skip:
                continue
            nrm = Vector(nrm)
            if cham > 0:
                cen = sum((Vector(p) for p in q), Vector()) / 4
                inner = []
                for p in q:
                    d = Vector(p) - cen
                    sh = Vector([0 if abs(nrm[i]) > 0.5 else (min(cham, abs(d[i]) * 0.45) * (1 if d[i] > 0 else -1)) for i in range(3)])
                    inner.append(Vector(p) - sh)
                ai = max(range(3), key=lambda i: abs(nrm[i]))
                outer = [Vector(p) - nrm * min(cham, s[ai] * 0.45) for p in q]
                self.face([c + m @ p for p in inner], mat, tint, uv_scale, uo)
                for i in range(4):
                    j = (i + 1) % 4
                    self.face([c + m @ outer[i], c + m @ outer[j], c + m @ inner[j], c + m @ inner[i]], mat, tint, uv_scale, uo)
            else:
                self.face([c + m @ Vector(p) for p in q], mat, tint, uv_scale, uo)

    def cyl(self, a, b, r, mat, seg=8, tint=(1, 1, 1)):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        up = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
        x = d.cross(up).normalized()
        y = d.cross(x)
        ring = [x * math.cos(2 * math.pi * i / seg) * r + y * math.sin(2 * math.pi * i / seg) * r for i in range(seg)]
        L = (b - a).length
        for i in range(seg):
            j = (i + 1) % seg
            # Wound so the normals face outward (checked by cross product).
            f = self.face([a + ring[j], b + ring[j], b + ring[i], a + ring[i]], mat, tint)
            if f:
                for k, loop in enumerate(f.loops):
                    loop[self.uv].uv = (((i + (1 if k < 2 else 0)) / seg), (L if k in (1, 2) else 0.0) * 0.5)

B = Builder()

# ---------------------------------------------------------------- dressing rules
sp_pos, sp_size = Vector(normal["space"][0]), Vector(normal["space"][1])
SC = sp_pos + sp_size / 2

def wall(o, s, axis):
    """axis: index (0 = x, 2 = z) of the wall's thin dimension."""
    B.box(o, s, "navy", skip=())
    n = 1.0 if SC[axis] > o[axis] else -1.0
    u_ax = 2 if axis == 0 else 0
    L, H = s[u_ax], s[1]
    y0, y1 = o[1] - H / 2, o[1] + H / 2
    face = o[axis] + n * s[axis] / 2
    def P(u, out, y):
        p = [0.0, y, 0.0]
        p[axis] = face + n * out
        p[u_ax] = o[u_ax] + u
        return p
    def slab(u0, u1, ya, yb, depth, mat, cham=0.03, tint=(1, 1, 1)):
        if u1 - u0 < 0.05 or yb - ya < 0.05:
            return
        c = P((u0 + u1) / 2, depth / 2, (ya + yb) / 2)
        sz = [0, yb - ya, 0]
        sz[axis] = depth
        sz[u_ax] = u1 - u0
        B.box(c, sz, mat, cham=cham, tint=tint, skip=("-x" if n > 0 else "+x",) if axis == 0 else ("-z" if n > 0 else "+z",))
    if L < 0.8 or H < 1.2:
        return
    kick = min(0.9, H * 0.3)
    slab(-L / 2, L / 2, y0, y0 + kick, 0.14, "navy")
    top_band = 1.0 if H > 3.5 else 0.0
    bays = max(1, round(L / 2.0))
    bw = L / bays
    pan_top = y1 - top_band
    for i in range(bays):
        u0 = -L / 2 + i * bw
        # Two stacked enamel panels per bay, with a recessed light channel between when tall.
        if H > 4.2:
            mid = y0 + 3.0
            slab(u0 + 0.04, u0 + bw - 0.04, y0 + kick + 0.04, mid - 0.14, 0.09, "panel", tint=(1, 1, 1))
            slab(u0 + 0.04, u0 + bw - 0.04, mid - 0.12, mid + 0.12, 0.03, "navy", cham=0.0)
            slab(u0 + 0.2, u0 + bw - 0.2, mid - 0.05, mid + 0.05, 0.05, "glow_light", cham=0.0)
            slab(u0 + 0.04, u0 + bw - 0.04, mid + 0.14, pan_top - 0.04, 0.09, "panel", tint=(0.96, 0.96, 0.95))
        else:
            slab(u0 + 0.04, u0 + bw - 0.04, y0 + kick + 0.04, pan_top - 0.04, 0.09, "panel")
    for i in range(bays + 1):
        if i % 2 == 0 and bays > 1:
            uu = -L / 2 + i * bw
            uu = min(max(uu, -L / 2 + 0.25), L / 2 - 0.25)
            slab(uu - 0.22, uu + 0.22, y0, y1, 0.32, "navy", cham=0.06)
            slab(uu - 0.25, uu + 0.25, y0 + 2.0, y0 + 2.18, 0.36, "brass", cham=0.02)
    if top_band:
        slab(-L / 2, L / 2, pan_top, y1, 0.16, "navy")
        for k, yy in enumerate((pan_top + 0.35, pan_top + 0.62)):
            if yy < y1 - 0.05:
                B.cyl(P(-L / 2, 0.3 + 0.08 * k, yy), P(L / 2, 0.3 + 0.08 * k, yy), 0.07 + 0.02 * k, "brass" if k == 0 else "navy")

def ceiling(o, s):
    B.box(o, s, "navy")
    yb = o[1] - s[1] / 2
    long_ax = 0 if s[0] >= s[2] else 2
    short_ax = 2 - long_ax
    L = s[long_ax]
    n = max(1, round(L / 3.0))
    step = L / n
    for i in range(n + 1):
        p = list(o)
        p[1] = yb - 0.25
        p[long_ax] = o[long_ax] - L / 2 + i * step
        p[long_ax] = min(max(p[long_ax], o[long_ax] - L / 2 + 0.2), o[long_ax] + L / 2 - 0.2)
        sz = [0, 0.5, 0]
        sz[long_ax] = 0.4
        sz[short_ax] = s[short_ax]
        B.box(p, sz, "navy", cham=0.04)
        if i < n and i % 2 == 0:
            q = list(o)
            q[1] = yb - 0.03
            q[long_ax] = o[long_ax] - L / 2 + (i + 0.5) * step
            lz = [0, 0.06, 0]
            lz[long_ax] = min(1.2, step * 0.5)
            lz[short_ax] = min(s[short_ax] * 0.5, 4.0)
            B.box(q, lz, "glow_light")
    for i in range(n):
        q = list(o)
        q[1] = yb - 0.04
        q[long_ax] = o[long_ax] - L / 2 + (i + 0.5) * step
        sz = [0, 0.04, 0]
        sz[long_ax] = step - 0.45
        sz[short_ax] = s[short_ax] - 0.1
        B.box(q, sz, "panel", tint=(0.8, 0.8, 0.8), skip=("+y",))

def deck(o, s, trim=False):
    B.box(o, s, "navy", skip=("+y",))
    yt = o[1] + s[1] / 2
    nx, nz = max(1, round(s[0] / 2.0)), max(1, round(s[2] / 2.0))
    tx, tz = s[0] / nx, s[2] / nz
    for i in range(nx):
        for j in range(nz):
            c = (o[0] - s[0] / 2 + (i + 0.5) * tx, yt + 0.01, o[2] - s[2] / 2 + (j + 0.5) * tz)
            B.box(c, (tx - 0.05, 0.04, tz - 0.05), "grate", cham=0.015, skip=("-y",), uv_scale=1.0 / max(tx, tz))
    B.box((o[0], yt - 0.01, o[2]), (s[0], 0.02, s[2]), "navy", skip=("-y",))
    if trim:
        for sx in (-1, 1):
            B.box((o[0] + sx * (s[0] / 2 - 0.05), yt + 0.02, o[2]), (0.12, 0.06, s[2]), "brass", cham=0.01)
        for sz in (-1, 1):
            B.box((o[0], yt + 0.02, o[2] + sz * (s[2] / 2 - 0.05)), (s[0], 0.06, 0.12), "brass", cham=0.01)

def machinery(o, s):
    B.box(o, s, "navy", cham=min(0.06, min(s) * 0.2))
    # Ivory access panels on the big vertical faces.
    for ax in (0, 2):
        other = 2 - ax
        if s[other] > 0.8 and s[1] > 0.8:
            for sg in (-1, 1):
                c = list(o)
                c[ax] = o[ax] + sg * (s[ax] / 2 + 0.02)
                sz = [0, s[1] * 0.7, 0]
                sz[ax] = 0.04
                sz[other] = s[other] * 0.75
                B.box(c, sz, "panel", cham=0.015, tint=(0.92, 0.92, 0.9))

CARGO = [(0.20, 0.27, 0.40), (0.62, 0.34, 0.18), (0.80, 0.78, 0.72), (0.38, 0.42, 0.30)]
def cargo(o, s):
    """A stack of shipping containers filling the box (corrugated sides)."""
    levels = max(1, round(s[1] / 2.5))
    h = s[1] / levels
    long_ax = 0 if s[0] >= s[2] else 2
    short_ax = 2 - long_ax
    for k in range(levels):
        tint = R.choice(CARGO)
        c = [o[0], o[1] - s[1] / 2 + (k + 0.5) * h, o[2]]
        jit = [R.uniform(-0.12, 0.12), 0, R.uniform(-0.12, 0.12)]
        cc = [c[i] + (jit[i] if k > 0 else 0) for i in range(3)]
        sz = [s[0] - 0.1, h - 0.04, s[2] - 0.1]
        B.box(cc, sz, "paint", cham=0.05, tint=tint)
        # Corrugation ribs on the long sides.
        nrib = int(sz[long_ax] / 0.32)
        for r in range(nrib):
            for sg in (-1, 1):
                p = list(cc)
                p[long_ax] = cc[long_ax] - sz[long_ax] / 2 + (r + 0.5) * sz[long_ax] / nrib
                p[short_ax] = cc[short_ax] + sg * (sz[short_ax] / 2 + 0.02)
                rz = [0, sz[1] - 0.25, 0]
                rz[long_ax] = 0.12
                rz[short_ax] = 0.05
                B.box(p, rz, "paint", tint=tuple(t * 0.92 for t in tint), skip=("+y", "-y"))
        # Corner posts.
        for sx in (-1, 1):
            for sz2 in (-1, 1):
                p = [cc[0] + sx * (sz[0] / 2 - 0.08), cc[1], cc[2] + sz2 * (sz[2] / 2 - 0.08)]
                B.box(p, (0.2, sz[1] + 0.02, 0.2), "navy", cham=0.02)

def emissive(o, s, tag):
    B.box(o, s, tag)

def disc(c, r, y, mat, seg, up=True):
    pts = [(c[0] + r * math.cos(2 * math.pi * i / seg), y, c[2] + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    B.face(pts if not up else pts[::-1], mat)

def reactor(o, s, tag):
    """A tall glow box = reactor column: glowing core inside a caged containment shell."""
    r = min(s[0], s[2]) / 2
    y0, y1 = o[1] - s[1] / 2, o[1] + s[1] / 2
    seg = 12
    B.cyl((o[0], y0, o[2]), (o[0], y1, o[2]), r * 0.55, tag, seg=seg)
    # Heavy base and crown housings.
    for ya, yb, up in ((y0, y0 + 1.6, True), (y1 - 1.8, y1, False)):
        B.cyl((o[0], ya, o[2]), (o[0], yb, o[2]), r * 1.05, "navy", seg=seg)
        disc(o, r * 1.05, yb if up else ya, "navy", seg, up)
        B.cyl((o[0], (yb if up else ya) - 0.15, o[2]), (o[0], (yb if up else ya) + 0.15, o[2]), r * 1.12, "brass", seg=seg)
    # Containment struts and rings.
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        x, z = o[0] + math.cos(a) * r * 0.85, o[2] + math.sin(a) * r * 0.85
        B.box((x, o[1], z), (0.28, s[1] - 3.2, 0.28), "navy", cham=0.04)
    yy = y0 + 1.6 + 2.2
    while yy < y1 - 2.6:
        B.cyl((o[0], yy - 0.18, o[2]), (o[0], yy + 0.18, o[2]), r * 0.92, "brass", seg=16)
        B.cyl((o[0], yy - 0.18, o[2]), (o[0], yy + 0.18, o[2]), r * 0.62, "navy", seg=16)
        yy += 2.6

for m in normal["meshes"]:
    tag = m["tag"]
    if not m["box"]:
        t = m["tris"]
        mat = "glow_" + tag[5:] if tag.startswith("glow_") else ("paint" if tag.startswith("color_") else "navy")
        tint = tuple(int(tag[6 + 2 * i: 8 + 2 * i], 16) / 255 for i in range(3)) if tag.startswith("color_") else (1, 1, 1)
        for i in range(0, len(t), 9):
            B.face([t[i:i + 3], t[i + 3:i + 6], t[i + 6:i + 9]], mat, tint)
        continue
    o, s = Vector(m["origin"]), Vector(m["size"])
    bas = Matrix([m["basis"][0], m["basis"][1], m["basis"][2]]).transposed()
    if any(abs(bas[i][j] - (1 if i == j else 0)) > 1e-3 for i in range(3) for j in range(3)):
        mat = "glow_" + tag[5:] if tag.startswith("glow_") else ("paint" if tag.startswith("color_") else "navy")
        B.box(o, s, mat, basis=bas)
        continue
    if tag == "edge":
        emissive(o, s, "glow_light")
    elif tag.startswith("glow_") and s[1] >= 6 and min(s[0], s[2]) >= 2.5:
        reactor(o, s, tag)
    elif tag.startswith("glow_"):
        emissive(o, s, tag)
    elif tag.startswith("color_"):
        tint = tuple(int(tag[6 + 2 * i: 8 + 2 * i], 16) / 255 for i in range(3))
        B.box(o, s, "paint", cham=0.04, tint=tint)
    elif tag == "dark" and min(s[0], s[1], s[2]) >= 2.0:
        cargo(o, s)
    elif tag == "dark":
        machinery(o, s)
    elif tag == "floor":
        deck(o, s)
    else:   # metal / rock / anything structural
        thin = min(s[0], s[2])
        if s[1] <= 1.2 and s[0] * s[2] >= 30 and o[1] > SC[1]:
            ceiling(o, s)
        elif s[1] <= 1.2:
            deck(o, s, trim=s[0] * s[2] < 120)
        elif thin <= 1.25 and s[1] >= 1.5:
            wall(o, s, 0 if s[0] <= s[2] else 2)
        else:
            machinery(o, s)

# ---------------------------------------------------------------- materials, bake, export
MATS = {}
def material(name):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    base = {"panel": (0.72, 0.69, 0.62), "navy": (0.06, 0.08, 0.13), "brass": (0.5, 0.38, 0.17), "grate": (0.14, 0.15, 0.17), "paint": (0.5, 0.5, 0.5)}
    if name.startswith("glow_"):
        hexs = name[5:]
        col = (0.75, 0.92, 1.0) if hexs == "light" else tuple(int(hexs[2 * i: 2 * i + 2], 16) / 255 for i in range(3))
        bsdf.inputs["Base Color"].default_value = (*col, 1)
        bsdf.inputs["Emission Color"].default_value = (*col, 1)
        bsdf.inputs["Emission Strength"].default_value = 5.0
    else:
        bsdf.inputs["Base Color"].default_value = (*base.get(name, (0.5, 0.5, 0.5)), 1)
        bsdf.inputs["Roughness"].default_value = 0.6
    MATS[name] = m
    return m

me = bpy.data.meshes.new(ROOM)
bmesh.ops.remove_doubles(B.bm, verts=B.bm.verts, dist=0.0005)
B.bm.to_mesh(me)
B.bm.free()
for mn in B.mats:
    me.materials.append(material(mn))
ob = bpy.data.objects.new(ROOM, me)
scene.collection.objects.link(ob)
tris = sum(len(p.vertices) - 2 for p in me.polygons)
area = sum(p.area for p in me.polygons)
SIZE = 2048 if area > 12000 else 1024
print(ROOM, "tris", tris, "area %.0f" % area, "lightmap", SIZE, "mats", B.mats)

me.uv_layers.new(name="UV2")
me.uv_layers.active = me.uv_layers["UV2"]
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0, area_weight=0.0, scale_to_bounds=True)
bpy.ops.uv.pack_islands(margin=0.002, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")
for uvl in me.uv_layers:
    uvl.active_render = (uvl.name == "UVMap")

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 3
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.03, 0.045, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0

import numpy as np
from PIL import Image

def denoise(raw, sigma=1.4):
    """Normalized-convolution blur: smooths Monte Carlo noise without bleeding
    empty (unbaked) texels into the islands."""
    from scipy import ndimage
    rgb, a = raw[..., :3], (raw[..., 3] > 0.5).astype(np.float32)
    num = np.stack([ndimage.gaussian_filter(rgb[..., c] * a, sigma) for c in range(3)], -1)
    den = ndimage.gaussian_filter(a, sigma)[..., None]
    out = np.where(den > 1e-4, num / np.maximum(den, 1e-4), rgb)
    return np.where(a[..., None] > 0, out, rgb)

def bake(data, name, strip_col):
    for o in list(scene.objects):
        if o.type == "LIGHT":
            bpy.data.objects.remove(o)
    for l in data["lights"]:
        ld = bpy.data.lights.new("l", "POINT")
        ld.color = l["color"]
        ld.energy = 90.0 * l["energy"] * (l["range"] / 10.0) ** 1.5
        ld.shadow_soft_size = 0.4
        lo = bpy.data.objects.new("l", ld)
        lo.location = G2B(l["pos"])
        scene.collection.objects.link(lo)
    if "glow_light" in MATS:
        b = MATS["glow_light"].node_tree.nodes["Principled BSDF"]
        b.inputs["Emission Color"].default_value = (*strip_col, 1)
        b.inputs["Base Color"].default_value = (*strip_col, 1)
    img = bpy.data.images.new(name, SIZE, SIZE, alpha=True, float_buffer=True)
    img.pixels.foreach_set(np.zeros(SIZE * SIZE * 4, dtype=np.float32))
    for m in me.materials:
        nt = m.node_tree
        for n in list(nt.nodes):
            if n.type == "TEX_IMAGE":
                nt.nodes.remove(n)
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        nt.nodes.active = t
    me.uv_layers.active = me.uv_layers["UV2"]
    t0 = time.time()
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=6, use_clear=False)
    print("bake", name, "%.1fs" % (time.time() - t0))
    w, h = img.size
    raw = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    px = denoise(raw)
    print(name, "max %.2f mean %.3f p99 %.2f" % (px.max(), px.mean(), np.percentile(px, 99)))
    Image.fromarray((np.sqrt(np.clip(px / 8.0, 0, 1)) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))

bake(normal, ROOM + "_lm", (0.75, 0.92, 1.0))
if alarm:
    bake(alarm, ROOM + "_alarm_lm", (1.0, 0.18, 0.12))
for o in list(scene.objects):
    if o.type == "LIGHT":
        bpy.data.objects.remove(o)
for m in me.materials:
    for n in list(m.node_tree.nodes):
        if n.type == "TEX_IMAGE":
            m.node_tree.nodes.remove(n)
me.uv_layers.active = me.uv_layers["UVMap"]
me.color_attributes.active_color = me.color_attributes["Col"]
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, ROOM + ".glb"), export_format="GLB", export_vertex_color="ACTIVE",
                          export_materials="EXPORT", export_texcoords=True, export_normals=True, export_lights=False, export_cameras=False)
print("EXPORTED", ROOM)
