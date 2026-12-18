"""Export a prop (ship, crate, console, enemy...) built with kit.Kit: named
nodes with pivots, no lightmap; ambient occlusion is baked into vertex colour.

    from prop import export_prop
    export_prop("gunship", [
        {"name": "Hull", "kit": hull},                                  # geometry in prop space (Godot coords, metres)
        {"name": "Ramp", "kit": ramp, "pivot": (0, 0.9, 3.6)},           # node origin = hinge point
        {"name": "Gear", "kit": gear, "parent": "Hull"},
        {"name": "Glow", "kit": glass, "parent": "Hull", "ao": False},   # unshaded lamp glass: skip the AO bake
    ], fx=[{"kind": "engine", "pos": [...], ...}])
writes assets/art2/props/<name>.glb and <name>.json. Godot: Art2.load_prop(name).
Material names follow the room rules (<theme>_<texture>, glow_<hex>_<energy>).
"""
import json, os, time
import numpy as np
import bpy
from bake import g2b, _split, ROOT


def _mesh_object(name, a, pivot):
    me = bpy.data.meshes.new(name)
    P = a["P"] - np.asarray(pivot, np.float64)
    me.from_pydata(g2b(P).tolist(), [], a["F"].tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    for mn in a["mats"]:
        m = bpy.data.materials.get(mn) or bpy.data.materials.new(mn)
        me.materials.append(m)
    me.polygons.foreach_set("material_index", a["MID"].astype(np.int32).tolist())
    loops = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loops)
    uv = me.uv_layers.new(name="UVMap")
    uv1 = a["UV"].copy()
    uv1[:, 1] = 1.0 - uv1[:, 1]
    uv.data.foreach_set("uv", uv1[loops].astype(np.float32).ravel())
    ao = me.color_attributes.new(name="AO", type="FLOAT_COLOR", domain="POINT")
    ao.data.foreach_set("color", np.ones(len(P) * 4, np.float32))
    col = me.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    col.data.foreach_set("color", a["COL"].astype(np.float32).ravel())
    me.update()
    me.normals_split_custom_set_from_vertices(g2b(a["N"]).tolist())
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def export_prop(name, parts, out_dir=None, ao=True, ao_samples=48, ao_strength=0.85, ao_distance=1.2,
                ground=True, fx=None, extra=None):
    out_dir = out_dir or os.path.join(ROOT, "assets", "art2", "props")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    objs, pivots = {}, {}
    stats = {}
    for p in parts:
        k = p["kit"]
        arr = k.main.arrays()
        dec = k.decal.arrays()
        pivot = np.asarray(p.get("pivot", (0, 0, 0)), np.float64)
        pivots[p["name"]] = pivot
        ob = _mesh_object(p["name"], arr, pivot)
        objs[p["name"]] = ob
        stats[p["name"]] = k.stats()
        if dec is not None:
            d = _mesh_object(p["name"] + "_decals", dec, pivot)
            d.parent = ob
            d.visible_shadow = False
            objs[p["name"] + "_decals"] = d
    for p in parts:
        ob = objs[p["name"]]
        par = p.get("parent")
        rel = pivots[p["name"]] - (pivots[par] if par else 0.0)
        ob.location = g2b(rel)
        if par:
            ob.parent = objs[par]
    if ao:
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = ao_samples
        w = bpy.data.worlds.new("w")
        scene.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
        w.light_settings.distance = ao_distance
        gp = None
        if ground:
            gm = bpy.data.meshes.new("ground")
            gm.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
            gp = bpy.data.objects.new("ground", gm)
            scene.collection.objects.link(gp)
        scene.render.bake.target = "VERTEX_COLORS"
        t0 = time.time()
        no_ao = {p["name"] for p in parts if p.get("ao") is False}     # unshaded parts (lamp glass): no AO in their colour
        for nm, ob in objs.items():
            if nm.endswith("_decals") or nm in no_ao:
                continue
            me = ob.data
            for m in me.materials:
                m.use_nodes = True
            me.color_attributes.active_color = me.color_attributes["AO"]
            bpy.ops.object.select_all(action="DESELECT")
            ob.select_set(True)
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.bake(type="AO")
            n = len(me.vertices)
            aoc = np.empty(n * 4, np.float32)
            me.color_attributes["AO"].data.foreach_get("color", aoc)
            col = np.empty(n * 4, np.float32)
            me.color_attributes["Col"].data.foreach_get("color", col)
            aoc, col = aoc.reshape(n, 4), col.reshape(n, 4)
            occ = 1.0 - ao_strength * (1.0 - np.clip(aoc[:, :1], 0, 1))
            col[:, :3] *= occ
            me.color_attributes["Col"].data.foreach_set("color", col.ravel())
        print("AO bake %.1fs" % (time.time() - t0))
        if gp is not None:
            bpy.data.objects.remove(gp)
    for ob in objs.values():
        me = ob.data
        if "AO" in me.color_attributes:
            me.color_attributes.remove(me.color_attributes["AO"])
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = 0
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", use_selection=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT",
                              export_image_format="NONE", export_texcoords=True, export_normals=True, export_tangents=False,
                              export_lights=False, export_cameras=False, export_apply=False)
    side = dict(name=name, fx=fx or [], stats=stats, nodes=[p["name"] for p in parts])
    if extra:
        side.update(extra)
    json.dump(side, open(os.path.join(out_dir, name + ".json"), "w"), indent=1)
    print("PROP", name, {k: v["main_tris"] for k, v in stats.items()})
