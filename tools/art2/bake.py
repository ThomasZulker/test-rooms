"""Lightmap unwrap (xatlas), Cycles light bake and glb export for a kit.Kit.

    from bake import build
    build(kit, "lv_bay", size=2048, samples=96)
writes assets/art2/rooms/<name>.glb, <name>_lm.webp (sqrt(light / 8)) and
<name>.json (fx anchors, extra colliders, stats). Variants (e.g. an alarm
lighting state) are baked with build(..., variants={"alarm": fn}) where
fn(kit) returns the light list to use.
"""
import json, math, os, sys, time
import numpy as np
import bpy
import xatlas
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
THEMES = {"cr": "crusader", "hn": "hunter", "od": "order", "bio": "creature"}     # material prefix -> texture folder
LIGHT_SCALE = 8.0


def g2b(P):
    P = np.asarray(P, np.float64)
    return np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1)


def _unwrap(meshes, size, padding=3):
    """One shared lightmap atlas for all meshes, at most size x size texels."""
    t0 = time.time()
    tpu = 0.0
    for attempt in range(4):
        atlas = xatlas.Atlas()
        for a in meshes:
            atlas.add_mesh(a["P"].astype(np.float32), a["F"].astype(np.uint32), a["N"].astype(np.float32), a["UV"].astype(np.float32))
        co = xatlas.ChartOptions()
        po = xatlas.PackOptions()
        po.padding = padding
        po.bilinear = True
        po.blockAlign = True
        po.rotate_charts = True
        if tpu > 0:
            po.texels_per_unit = tpu
            po.resolution = 0
        else:
            po.resolution = size
        atlas.generate(chart_options=co, pack_options=po)
        big = max(atlas.width, atlas.height)
        if big <= size and atlas.atlas_count == 1:
            break
        tpu = atlas.texels_per_unit * size / big * 0.96
    print("xatlas %.1fs  atlas %dx%d charts %d utilization %.2f texels/m %.1f" % (time.time() - t0, atlas.width, atlas.height, atlas.chart_count, atlas.utilization[0] if hasattr(atlas.utilization, "__len__") else atlas.utilization, atlas.texels_per_unit))
    out = []
    for i, a in enumerate(meshes):
        vmap, idx, uv2 = atlas[i]
        out.append(dict(P=a["P"][vmap], N=a["N"][vmap], UV=a["UV"][vmap], COL=a["COL"][vmap], UV2=uv2.astype(np.float64),
                        F=idx.astype(np.int64).reshape(-1, 3), MID=a["MID"], mats=a["mats"]))
    return out, (atlas.width, atlas.height)


def _split(a, pred):
    """Split mesh arrays by material predicate -> (matching, rest); either may be None."""
    out = []
    for want in (True, False):
        mats = [m for m in a["mats"] if pred(m) == want]
        if not mats:
            out.append(None)
            continue
        ids = [a["mats"].index(m) for m in mats]
        sel = np.isin(a["MID"], ids)
        F = a["F"][sel]
        used = np.unique(F)
        remap = np.full(len(a["P"]), -1, np.int64)
        remap[used] = np.arange(len(used))
        mid = np.searchsorted(ids, a["MID"][sel]) if ids == sorted(ids) else np.array([ids.index(i) for i in a["MID"][sel]])
        out.append(dict(P=a["P"][used], N=a["N"][used], UV=a["UV"][used], COL=a["COL"][used], F=remap[F], MID=mid.astype(np.int32), mats=mats))
    return out


_MATS = {}


def _material(name, theme_dir, emit_strength):
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.7
    base = name.split("@")[0]            # "cr_trim@bus": same textures, lamps on the switched circuit
    pre = base.split("_")[0]
    if pre in THEMES:                    # a material of another theme in this room (the Order's crates)
        theme_dir = os.path.join(ROOT, "assets", "art2", THEMES[pre])
    alb = os.path.join(theme_dir, base + "_albedo.png")
    if name.startswith("glow"):
        parts = base.split("_")
        hx = parts[1] if len(parts) > 1 else "ffd9a0"
        col = tuple(int(hx[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
        col = tuple(c ** 2.2 for c in col)
        e = float(parts[2]) if len(parts) > 2 else 4.0
        bsdf.inputs["Base Color"].default_value = (*col, 1)
        bsdf.inputs["Emission Color"].default_value = (*col, 1)
        bsdf.inputs["Emission Strength"].default_value = e * emit_strength
    elif os.path.exists(alb):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(alb)
        uvn = nt.nodes.new("ShaderNodeUVMap")
        uvn.uv_map = "UVMap"
        nt.links.new(uvn.outputs["UV"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
        msk = os.path.join(theme_dir, base + "_mask.png")
        if os.path.exists(msk) and emit_strength > 0:
            tm = nt.nodes.new("ShaderNodeTexImage")
            tm.image = bpy.data.images.load(msk)
            tm.image.colorspace_settings.name = "Non-Color"
            nt.links.new(uvn.outputs["UV"], tm.inputs["Vector"])
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(tm.outputs["Color"], sep.inputs["Color"])
            mul = nt.nodes.new("ShaderNodeMath")
            mul.operation = "MULTIPLY"
            mul.inputs[1].default_value = emit_strength * 6.0
            nt.links.new(sep.outputs["Green"], mul.inputs[0])
            nt.links.new(t.outputs["Color"], bsdf.inputs["Emission Color"])
            nt.links.new(mul.outputs["Value"], bsdf.inputs["Emission Strength"])
    else:
        bsdf.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1)
    _MATS[name] = m
    return m


def _object(name, a, theme_dir, emit_strength):
    me = bpy.data.meshes.new(name)
    me.from_pydata(g2b(a["P"]).tolist(), [], a["F"].tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    for mn in a["mats"]:
        me.materials.append(_material(mn, theme_dir, emit_strength))
    me.polygons.foreach_set("material_index", a["MID"].astype(np.int32).tolist())
    loops = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loops)
    uv = me.uv_layers.new(name="UVMap")
    uv1 = a["UV"].copy()
    uv1[:, 1] = 1.0 - uv1[:, 1]           # Blender V is up; Godot/glTF V is down
    uv.data.foreach_set("uv", uv1[loops].astype(np.float32).ravel())
    if "UV2" in a:
        uvb = me.uv_layers.new(name="UV2")
        uv2 = a["UV2"].copy()
        uv2[:, 1] = 1.0 - uv2[:, 1]
        uvb.data.foreach_set("uv", uv2[loops].astype(np.float32).ravel())
    ca = me.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    ca.data.foreach_set("color", a["COL"].astype(np.float32).ravel())
    me.update()
    me.normals_split_custom_set_from_vertices(g2b(a["N"]).tolist())
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _lights(lights):
    for o in list(bpy.context.scene.objects):
        if o.type == "LIGHT":
            bpy.data.objects.remove(o)
    for l in lights:
        kind = {"point": "POINT", "spot": "SPOT", "area": "AREA", "sun": "SUN"}[l["kind"]]
        ld = bpy.data.lights.new("l", kind)
        ld.color = [c ** 2.2 for c in l["color"]]
        ld.energy = l["energy"]
        if kind in ("POINT", "SPOT"):
            ld.shadow_soft_size = l["size"]
        if kind == "SPOT":
            ld.spot_size = math.radians(l["spot"])
            ld.spot_blend = l["blend"]
        if kind == "AREA":
            ld.size = l["size"]
            ld.spread = math.radians(l.get("spot", 120.0))
        if kind == "SUN":
            ld.angle = math.radians(l["size"])
        lo = bpy.data.objects.new("l", ld)
        lo.location = g2b(l["pos"])
        if l.get("dir") is not None:
            d = g2b(np.array(l["dir"], np.float64))
            from mathutils import Vector
            lo.rotation_euler = Vector(d).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(lo)


def _denoise(raw, sigma):
    rgb, a = raw[..., :3], (raw[..., 3] > 0.5).astype(np.float32)
    if sigma > 0:
        num = np.stack([ndi.gaussian_filter(rgb[..., c] * a, sigma) for c in range(3)], -1)
        den = ndi.gaussian_filter(a, sigma)[..., None]
        rgb = np.where(a[..., None] > 0, num / np.maximum(den, 1e-4), rgb)
    # dilate into empty texels so bilinear filtering never picks up black
    for _ in range(6):
        empty = a < 0.5
        if not empty.any():
            break
        num = np.stack([ndi.uniform_filter(rgb[..., c] * a, 3) for c in range(3)], -1)
        den = ndi.uniform_filter(a, 3)[..., None]
        fill = (den[..., 0] > 1e-4) & empty
        rgb = np.where(fill[..., None], num / np.maximum(den, 1e-4), rgb)
        a = np.where(fill, 1.0, a).astype(np.float32)
    return rgb


def _bake(objs, lm_size, samples, name, out_path, blur):
    scene = bpy.context.scene
    img = bpy.data.images.new(name, lm_size[0], lm_size[1], alpha=True, float_buffer=True)
    img.pixels.foreach_set(np.zeros(lm_size[0] * lm_size[1] * 4, dtype=np.float32))
    for m in _MATS.values():
        nt = m.node_tree
        for n in list(nt.nodes):
            if n.name == "BAKE_TARGET":
                nt.nodes.remove(n)
        t = nt.nodes.new("ShaderNodeTexImage")
        t.name = "BAKE_TARGET"
        t.image = img
        nt.nodes.active = t
    scene.cycles.samples = samples
    t0 = time.time()
    for ob in objs:
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        ob.data.uv_layers.active = ob.data.uv_layers["UV2"]
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=4, use_clear=False)
        ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    raw = px.reshape(h, w, 4)[::-1]
    out = _denoise(raw, blur)
    print("bake %s %.1fs  max %.2f mean %.3f p50 %.3f p99 %.2f" % (name, time.time() - t0, out.max(), out.mean(), np.percentile(out, 50), np.percentile(out, 99)))
    enc = (np.sqrt(np.clip(out / LIGHT_SCALE, 0, 1)) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(enc).save(out_path, lossless=True, method=4)
    bpy.data.images.remove(img)
    return out


def build(kit, name, out_dir=None, size=2048, samples=96, world=(0.012, 0.016, 0.03), world_strength=1.0,
          emit_strength=0.0, blur=1.1, variants=None, bounces=4, export=True, extra=None, casters=None, circuit=None):
    """circuit: a room with one switched light circuit (kit.circuit(), lights with
    layer="bus"). Pass {"axis": (x, y, z), "from": a, "to": b, "zones": [c0, c1, ...]}:
    the circuit's level is set per zone in the game (Art2.set_zone(root, i, level));
    zones are points along the axis (metres, world space: dot(position, axis)), and
    from..to is the stretch of the room the strip of levels covers. The room's own
    lightmap is baked without the "bus" lights; they go into <name>_bus_lm.webp alone
    (no sky light), and the game adds that layer times the level."""
    out_dir = out_dir or os.path.join(ROOT, "assets", "art2", "rooms")
    os.makedirs(out_dir, exist_ok=True)
    theme_dir = os.path.join(ROOT, "assets", "art2", kit.theme)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MATS.clear()
    scene = bpy.context.scene
    glow, solid = _split(kit.main.arrays(), lambda m: m.startswith(("glow", "glass", "fx")))
    meshes = [solid]
    dec = kit.decal.arrays()
    if dec is not None:
        meshes.append(dec)
    print(name, kit.stats())
    un, lm_size = _unwrap(meshes, size)
    objs = [_object(name, un[0], theme_dir, emit_strength)]
    extra_objs = []
    if dec is not None:
        d = _object(name + "_decals", un[1], theme_dir, emit_strength)
        objs.append(d)
    if glow is not None:
        # Lamp glass and windows: every lamp has an explicit light, so the
        # glowing mesh itself neither lights nor shadows the bake (no fireflies).
        extra_objs.append(_object(name + "_glow", glow, theme_dir, 0.0))
    for d in objs[1:] + extra_objs:
        d.visible_shadow = False
        d.visible_diffuse = False
        d.visible_glossy = False
        d.visible_transmission = False
    for i, (cp, cf) in enumerate(casters or []):
        # Stand-ins for scripted props (ships, doors): they shadow and bounce the
        # bake, but are neither baked nor exported. (P (n,3) Godot space, F (m,3)).
        me = bpy.data.meshes.new("caster%d" % i)
        me.from_pydata(g2b(np.asarray(cp, np.float64)).tolist(), [], np.asarray(cf, np.int64).tolist())
        cm = bpy.data.materials.new("caster")
        cm.diffuse_color = (0.12, 0.12, 0.13, 1.0)
        me.materials.append(cm)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("caster%d" % i, me))
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.max_bounces = bounces
    scene.cycles.diffuse_bounces = bounces
    scene.cycles.glossy_bounces = 1
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.sample_clamp_indirect = 6.0
    try:
        scene.cycles.use_denoising = False
    except Exception:
        pass
    scene.render.threads_mode = "AUTO"
    w = bpy.data.worlds.new("w")
    scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*world, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = world_strength
    bg = w.node_tree.nodes["Background"].inputs[1]
    _lights([l for l in kit.lights if not l.get("layer")] if circuit else kit.lights)
    _bake(objs, lm_size, samples, name + "_lm", os.path.join(out_dir, name + "_lm.webp"), blur)
    if circuit:
        bg.default_value = 0.0
        _lights([l for l in kit.lights if l.get("layer") == "bus"])
        _bake(objs, lm_size, samples, name + "_bus_lm", os.path.join(out_dir, name + "_bus_lm.webp"), blur)
        bg.default_value = world_strength
    for vname, fn in (variants or {}).items():
        res = fn(kit)
        _lights(res["lights"] if isinstance(res, dict) else res)
        if isinstance(res, dict) and "glow_scale" in res:
            for mn, m in _MATS.items():
                if mn.startswith("glow"):
                    m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value *= res["glow_scale"]
        _bake(objs, lm_size, samples, "%s_%s_lm" % (name, vname), os.path.join(out_dir, "%s_%s_lm.webp" % (name, vname)), blur)
    for m in _MATS.values():
        for n in list(m.node_tree.nodes):
            if n.type == "TEX_IMAGE":
                m.node_tree.nodes.remove(n)
    if export:
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objs + extra_objs:
            ob.select_set(True)
            ob.data.color_attributes.active_color = ob.data.color_attributes["Col"]
            ob.data.color_attributes.render_color_index = 0
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", use_selection=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT",
                                  export_image_format="NONE", export_texcoords=True, export_normals=True, export_tangents=False,
                                  export_lights=False, export_cameras=False, export_apply=False)
    side = dict(name=name, theme=kit.prefix, fx=kit.fx, colliders=[[list(map(float, c)), list(map(float, s))] for c, s in kit.colliders],
                stats=kit.stats(), lightmap=[lm_size[0], lm_size[1]], variants=list((variants or {}).keys()))
    if circuit:
        side["circuit"] = {"layer": "bus", "axis": [float(v) for v in circuit["axis"]], "from": float(circuit["from"]), "to": float(circuit["to"]),
                           "zones": [float(v) for v in circuit["zones"]]}
    if extra:
        side.update(extra)
    json.dump(side, open(os.path.join(out_dir, name + ".json"), "w"), indent=1)
    print("BUILT", name, "->", out_dir)
