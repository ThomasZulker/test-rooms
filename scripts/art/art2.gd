class_name Art2
## Loader for v2 art (tools/art2).
##   Rooms: assets/art2/rooms/<name>.glb + <name>_lm.webp (baked light) + <name>.json
##   Props: assets/art2/props/<name>.glb + <name>.json (real-time lit, AO in vertex colour)
## Surfaces are matched to shader materials by material NAME:
##   <theme>_<texture>   textured surface (albedo/normal/mask from the theme folder)
##   glow_<hex>[_energy] emissive lamp glass / window / thruster
##   decal               the Crusader decal atlas (assets/art2/crusader/cr_decal.png)
##   decal_<prefix>_<set>  a room's own decal atlas (<prefix>_decal_<set>.png, tools/art2/roomtex.py)
##   lamps_<theme>_<texture>   lamp glass over a textured strip, colour owned by a script
##   <any of these>@bus  the same, with its lamps on the room's switched circuit (set_zone)
const DIR := "res://assets/art2/"
const THEMES := {"cr": "crusader", "hn": "hunter", "od": "order", "bio": "creature"}
const BAKED_LAYER := 2
## Scripted nodes in a room that take a prop model when one exists.
const PROP_NODES := {"Gunship": "gunship", "OrderShuttle": "order_courier"}

static var _mats := {}
static var made: Array = []      # every material created, for shader prewarm

## The door model that stands between two rooms ("" = none: the engine's
## generated door stays). Every door takes the Crusader portal for now, the
## test rooms included; rooms of another builder get their own model here
## when it exists (Whitewall, ba_*: the Order's door, still to be made).
static func door_prop(_a: String, _b: String) -> String:
	return "door_cr" if has_prop("door_cr") else ""

static func has_room(name: String) -> bool:
	return ResourceLoader.exists(DIR + "rooms/%s.glb" % name)

static func has_prop(name: String) -> bool:
	return ResourceLoader.exists(DIR + "props/%s.glb" % name)

static func sidecar(name: String, kind := "rooms") -> Dictionary:
	var f := FileAccess.open(DIR + "%s/%s.json" % [kind, name], FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

## Instance a room's art with its baked-light materials.
## A room with a switched light circuit (sidecar "circuit", see tools/art2/bake.py)
## starts with the circuit dead: set_zone() brings it up.
static func load_room(name: String) -> Node3D:
	var root: Node3D = load(DIR + "rooms/%s.glb" % name).instantiate()
	root.name = "Art2"
	root.set_meta("room", name)
	var c = sidecar(name).get("circuit")
	var cir := {}
	if c is Dictionary and ResourceLoader.exists(DIR + "rooms/%s_bus_lm.webp" % name):
		# One circuit state per room name: the room's materials are cached and hold its strip texture.
		if not _circuits.has(name):
			_circuits[name] = _circuit(name, c)
		cir = _circuits[name]
		root.set_meta("circuit", cir)
		set_zone(root, -1, 0.0)
	_apply(root, load(DIR + "rooms/%s_lm.webp" % name), BAKED_LAYER, cir)
	return root

const ZONE_PX := 64
static var _circuits := {}

## The state of a room's switched circuit: the second lightmap, the strip of
## levels the shaders read, and the level of each zone.
static func _circuit(name: String, c: Dictionary) -> Dictionary:
	var axis := Vector3(c.axis[0], c.axis[1], c.axis[2]).normalized()
	var a := float(c.from)
	var b := float(c.to)
	var img := Image.create(ZONE_PX, 1, false, Image.FORMAT_R8)
	img.fill(Color(0, 0, 0))
	var levels := PackedFloat32Array()
	levels.resize((c.zones as Array).size())
	return {"lm": load(DIR + "rooms/%s_bus_lm.webp" % name), "img": img, "tex": ImageTexture.create_from_image(img),
		"map": Vector4(axis.x / (b - a), axis.y / (b - a), axis.z / (b - a), -a / (b - a)),
		"from": a, "to": b, "zones": c.zones, "levels": levels, "dirty": false}

## Level (0 dead .. 1 full) of zone i of the room's switched circuit; i = -1 sets
## every zone. root = what load_room returned. Light, lamp glass and lamp texels
## on the circuit follow; between two zones the level blends along the room.
static func set_zone(root: Node, i: int, level: float) -> void:
	if root == null or not root.has_meta("circuit"):
		return
	var cir: Dictionary = root.get_meta("circuit")
	var lv: PackedFloat32Array = cir.levels
	for k in lv.size():
		if i < 0 or k == i:
			lv[k] = clampf(level, 0.0, 1.0)
	cir.levels = lv
	if not cir.dirty:
		cir.dirty = true
		_flush_zone.call_deferred(root)

static func _flush_zone(root: Node) -> void:
	if not is_instance_valid(root):
		return
	var cir: Dictionary = root.get_meta("circuit")
	cir.dirty = false
	var lv: PackedFloat32Array = cir.levels
	var zs: Array = cir.zones
	var img: Image = cir.img
	var a: float = cir.from
	var b: float = cir.to
	var n := zs.size()
	var up: bool = n < 2 or float(zs[n - 1]) > float(zs[0])
	for px in ZONE_PX:
		var s := lerpf(a, b, (px + 0.5) / ZONE_PX)
		var v := 0.0
		if n == 1:
			v = lv[0]
		elif n > 1:
			# zones run along the axis in one direction: find the pair around s
			var j := 0
			while j < n - 2 and ((s > float(zs[j + 1])) if up else (s < float(zs[j + 1]))):
				j += 1
			var z0 := float(zs[j])
			var z1 := float(zs[j + 1])
			v = lerpf(lv[j], lv[j + 1], clampf((s - z0) / (z1 - z0), 0.0, 1.0))
		img.set_pixel(px, 0, Color(v, v, v))
	(cir.tex as ImageTexture).update(img)

## Instance a prop with real-time lit materials. If scripts/art/props/<name>.gd
## exists it is attached to the root (animation hooks: thrust, ramp, gear...).
static func load_prop(name: String) -> Node3D:
	var root: Node3D = load(DIR + "props/%s.glb" % name).instantiate()
	root.name = name
	_apply(root, null, 1)
	var sp := "res://scripts/art/props/%s.gd" % name
	if ResourceLoader.exists(sp):
		root.set_script(load(sp))
	return root

static func _apply(n: Node, lm: Texture2D, layer: int, cir := {}) -> void:
	for c in n.get_children():
		_apply(c, lm, layer, cir)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.layers = 1 << (layer - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mname: String = src.resource_name if src else "cr_steel"
			mi.set_surface_override_material(i, material(mname, lm, cir))

static var _params := {}

## Optional per-material shader parameters: assets/art2/<theme>/<prefix>_materials.json
##   {"hn_hull": {"metal": 0.6, "sheen": 0.8, "tint": [1, 0.9, 0.8, 1]}}
static func theme_params(mname: String) -> Dictionary:
	var tdir := theme_dir(mname)
	if not _params.has(tdir):
		var f := FileAccess.open(tdir + mname.get_slice("_", 0) + "_materials.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		_params[tdir] = d if d is Dictionary else {}
	return _params[tdir].get(mname, {})

static func theme_dir(mname: String) -> String:
	return DIR + String(THEMES.get(mname.get_slice("_", 0), "crusader")) + "/"

## lm = the room's lightmap (baked surface) or null (prop, real-time lit).
## cir = the room's switched circuit (load_room), if it has one. A name ending
## in "@bus" is the same material with its lamps on that circuit.
static func material(full_name: String, lm: Texture2D, cir := {}) -> Material:
	var key := full_name + "|" + (lm.resource_path if lm else "prop")
	if _mats.has(key):
		return _mats[key]
	var mname := full_name.get_slice("@", 0)
	var bus := full_name.contains("@") and not cir.is_empty()
	var m := ShaderMaterial.new()
	var tdir := theme_dir(mname)
	if mname.begins_with("glow"):
		m.shader = preload("res://assets/art2/shaders/glow_b.gdshader") if bus else preload("res://assets/art2/shaders/glow.gdshader")
		var parts := mname.split("_")
		m.set_shader_parameter("color", Color.from_string(parts[1] if parts.size() > 1 else "ffd9a0", Color.WHITE))
		m.set_shader_parameter("energy", float(parts[2]) if parts.size() > 2 else 3.0)
		if bus:
			m.set_shader_parameter("zone_tex", cir.tex)
			m.set_shader_parameter("zone_map", cir.map)
	elif mname.begins_with("lamps_"):
		# lamp glass a script recolours: lamps_<theme>_<texture> uses that texture's emission mask
		var tex := mname.trim_prefix("lamps_")
		m.shader = preload("res://assets/art2/shaders/lamps.gdshader")
		m.set_shader_parameter("mask_tex", load(theme_dir(tex) + tex + "_mask.png"))
	elif mname.begins_with("decal"):
		m.shader = preload("res://assets/art2/shaders/decal.gdshader") if cir.is_empty() else preload("res://assets/art2/shaders/decal_b.gdshader")
		var atlas := DIR + "crusader/cr_decal.png"
		if mname.begins_with("decal_"):     # decal_<prefix>_<set>: a room's own atlas, <prefix>_decal_<set>.png
			var rest := mname.trim_prefix("decal_")
			var pre := rest.get_slice("_", 0)
			atlas = theme_dir(rest) + pre + "_decal_" + rest.substr(pre.length() + 1) + ".png"
		m.set_shader_parameter("albedo_tex", load(atlas))
		m.set_shader_parameter("light_tex", lm)
		if not cir.is_empty():
			m.set_shader_parameter("light_tex_b", cir.lm)
			m.set_shader_parameter("zone_tex", cir.tex)
			m.set_shader_parameter("zone_map", cir.map)
		m.render_priority = 1
	else:
		if lm and not cir.is_empty():
			m.shader = preload("res://assets/art2/shaders/world_b.gdshader")
			m.set_shader_parameter("light_tex_b", cir.lm)
			m.set_shader_parameter("zone_tex", cir.tex)
			m.set_shader_parameter("zone_map", cir.map)
			m.set_shader_parameter("emit_zone", 1.0 if bus else 0.0)
		else:
			m.shader = preload("res://assets/art2/shaders/world.gdshader") if lm else preload("res://assets/art2/shaders/prop.gdshader")
		m.set_shader_parameter("albedo_tex", load(tdir + mname + "_albedo.png"))
		m.set_shader_parameter("normal_tex", load(tdir + mname + "_normal.png"))
		m.set_shader_parameter("mask_tex", load(tdir + mname + "_mask.png"))
		m.set_shader_parameter("env_tex", load(tdir + mname.get_slice("_", 0) + "_env.png"))
		if lm:
			m.set_shader_parameter("light_tex", lm)
		var extra := theme_params(mname)
		for k: String in extra:
			var v = extra[k]
			if v is Array:
				v = Color(v[0], v[1], v[2], v[3] if v.size() > 3 else 1.0)
			m.set_shader_parameter(k, v)
	_mats[key] = m
	made.append(m)
	return m

## Tint all baked light of the loaded rooms (alarm pulse, power cut...).
static func set_light_tint(c: Color) -> void:
	for m: ShaderMaterial in _mats.values():
		var sp: String = m.shader.resource_path if m.shader else ""
		if sp.ends_with("world.gdshader") or sp.ends_with("world_b.gdshader") or sp.ends_with("decal.gdshader") or sp.ends_with("decal_b.gdshader"):
			m.set_shader_parameter("alarm_tint", Vector3(c.r, c.g, c.b))
