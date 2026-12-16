"""The hunter's gunship (Claude proposal, original design): a dart-shaped lifting
body with forward canards, swept wings with down-turned tips, twin engine pods
with glowing exhausts, a long cyan canopy and three landing struts.
Exports assets/props/gunship.glb (about 7.5 m long, nose toward -Z in Godot,
skids at y = 0). Run: python3 tools/gunship_blender.py
"""
import math, os
import bpy, bmesh
from mathutils import Vector

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "props")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def mat(name, rgb, metal=0.3, rough=0.4, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m
M = {"hull": mat("hull", (0.78, 0.42, 0.14), 0.5, 0.35), "dark": mat("dark", (0.08, 0.09, 0.11), 0.6, 0.45),
     "trim": mat("trim", (0.85, 0.7, 0.35), 0.8, 0.3), "glass": mat("glass", (0.25, 0.85, 1.0), 0.0, 0.1, 2.0),
     "glow": mat("glow", (0.3, 0.9, 1.0), 0.0, 0.5, 5.0)}
ORDER = list(M)
bm = bmesh.new()

def P(x, y, z):
    """Design space: x right, y forward (nose), z up -> Blender (x, y, z); glTF export
    turns Blender +Y into Godot -Z, so the nose points to Godot -Z."""
    return Vector((x, y, z))

def loft(sections, mat_name, seg=24, cap_front=True, cap_back=True):
    """sections: list of (y, z_center, half_w, half_h, superellipse_n)."""
    rings = []
    for (y, zc, hw, hh, n) in sections:
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            c, s = math.cos(a), math.sin(a)
            x = hw * math.copysign(abs(c) ** (2 / n), c)
            z = hh * math.copysign(abs(s) ** (2 / n), s)
            if z < 0:
                z *= 0.6   # flatter belly
            ring.append(bm.verts.new(P(x, y, zc + z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            f = bm.faces.new([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]])
            f.material_index = ORDER.index(mat_name)
            f.smooth = True
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        if (flip and cap_front) or (not flip and cap_back):
            f = bm.faces.new(list(reversed(ring)) if not flip else ring)
            f.material_index = ORDER.index(mat_name)

def plate(pts, thick, mat_name):
    """A flat wing/fin from an outline (list of (x, y, z)), given thickness."""
    top = [bm.verts.new(P(x, y, z + thick / 2)) for (x, y, z) in pts]
    bot = [bm.verts.new(P(x, y, z - thick / 2)) for (x, y, z) in pts]
    f = bm.faces.new(top)
    f.material_index = ORDER.index(mat_name)
    f = bm.faces.new(list(reversed(bot)))
    f.material_index = ORDER.index(mat_name)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new([top[j], top[i], bot[i], bot[j]])
        f.material_index = ORDER.index("trim" if mat_name == "hull" else mat_name)

# Fuselage: long dart, widest just behind the cockpit.
loft([(4.1, 1.55, 0.05, 0.05, 2.0), (3.6, 1.55, 0.45, 0.32, 2.2), (2.6, 1.6, 0.95, 0.55, 2.4), (1.2, 1.65, 1.35, 0.72, 2.6),
      (-0.4, 1.7, 1.55, 0.78, 2.8), (-2.0, 1.7, 1.4, 0.7, 2.8), (-3.2, 1.65, 1.0, 0.55, 2.6), (-3.6, 1.65, 0.8, 0.45, 2.4)], "hull")
# Canopy: a long glass blister on the spine.
loft([(3.0, 2.0, 0.05, 0.05, 2.0), (2.6, 2.05, 0.38, 0.22, 2.0), (1.6, 2.15, 0.55, 0.36, 2.0), (0.4, 2.15, 0.52, 0.34, 2.0),
      (-0.4, 2.1, 0.3, 0.2, 2.0), (-0.8, 2.05, 0.05, 0.05, 2.0)], "glass", seg=16)
# Dark belly keel and spine ridge.
loft([(3.0, 1.05, 0.05, 0.05, 2.0), (2.0, 1.05, 0.45, 0.18, 3.0), (-2.6, 1.05, 0.6, 0.2, 3.0), (-3.4, 1.1, 0.3, 0.12, 3.0)], "dark", seg=12)
# Swept wings with down-turned tips.
for sx in (-1, 1):
    plate([(sx * 1.3, 0.8, 1.55), (sx * 3.4, -1.4, 1.45), (sx * 3.6, -2.4, 1.4), (sx * 1.4, -2.6, 1.55)], 0.12, "hull")
    plate([(sx * 3.4, -1.4, 1.45), (sx * 3.75, -1.7, 0.95), (sx * 3.8, -2.5, 0.9), (sx * 3.6, -2.4, 1.4)], 0.1, "trim")
    # Canards.
    plate([(sx * 0.8, 2.9, 1.5), (sx * 1.7, 2.3, 1.55), (sx * 1.75, 1.95, 1.55), (sx * 0.9, 2.2, 1.5)], 0.08, "hull")
    # Engine pods with glowing exhaust discs.
    loft([(-0.6, 1.55, 0.05, 0.05, 2.0), (-1.0, 1.55, 0.42, 0.42, 2.0), (-3.3, 1.55, 0.5, 0.5, 2.0), (-3.9, 1.55, 0.44, 0.44, 2.0)],
         "dark", seg=14, cap_back=False)
    for v in bm.verts[-14 * 4:]:
        v.co.x += sx * 1.9
    ring = [bm.verts.new(P(sx * 1.9 + 0.36 * math.cos(2 * math.pi * i / 14), -3.92, 1.55 + 0.36 * math.sin(2 * math.pi * i / 14))) for i in range(14)]
    f = bm.faces.new(ring if sx > 0 else list(reversed(ring)))
    f.material_index = ORDER.index("glow")
    # Tail fins.
    plate([(sx * 0.55, -1.8, 2.1), (sx * 0.9, -3.0, 3.0), (sx * 1.0, -3.5, 3.05), (sx * 0.75, -3.5, 2.1)], 0.08, "hull")
# Landing struts and skids.
for (x, y) in ((0, 2.4), (-1.4, -1.8), (1.4, -1.8)):
    loft([(y + 0.12, 0.6, 0.09, 0.09, 2.0), (y - 0.12, 0.6, 0.09, 0.09, 2.0)], "dark", seg=8)
    for v in bm.verts[-16:]:
        v.co.x += x
    # vertical strut as a thin box
    for (a, b) in (((x - 0.07, y - 0.07), (x + 0.07, y + 0.07)),):
        vs = [bm.verts.new(P(px, py, pz)) for pz in (0.05, 1.2) for (px, py) in ((a[0], a[1]), (b[0], a[1]), (b[0], b[1]), (a[0], b[1]))]
        for i in range(4):
            j = (i + 1) % 4
            f = bm.faces.new([vs[i], vs[j], vs[4 + j], vs[4 + i]])
            f.material_index = ORDER.index("dark")
    skid = [bm.verts.new(P(x + dx, y + dy, 0.05 + dz)) for dz in (0.0, 0.08) for (dx, dy) in ((-0.15, -0.6), (0.15, -0.6), (0.15, 0.6), (-0.15, 0.6))]
    for q in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        f = bm.faces.new([skid[i] for i in q])
        f.material_index = ORDER.index("trim")

bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("gunship")
bm.to_mesh(me)
bm.free()
for k in ORDER:
    me.materials.append(M[k])
ob = bpy.data.objects.new("gunship", me)
scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
print("gunship tris", sum(len(p.vertices) - 2 for p in me.polygons))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "gunship.glb"), export_format="GLB", export_materials="EXPORT",
                          export_lights=False, export_cameras=False, export_apply=True)
print("EXPORTED")
