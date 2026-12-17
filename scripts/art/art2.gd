class_name Art2
## Loader for v2 art (tools/art2).
##   Rooms: assets/art2/rooms/<name>.glb + <name>_lm.webp (baked light) + <name>.json
##   Props: assets/art2/props/<name>.glb + <name>.json (real-time lit, AO in vertex colour)
## Surfaces are matched to shader materials by material NAME:
##   <theme>_<texture>   textured surface (albedo/normal/mask from the theme folder)
##   glow_<hex>[_energy] emissive lamp glass / window / thruster
##   decal               the Crusader decal atlas (assets/art2/crusader/cr_decal.png)
##   lamps_<theme>_<texture>   lamp glass over a textured strip, colour owned by a script
const DIR := "res://assets/art2/"
const THEMES := {"cr": "crusader", "hn": "hunter", "od": "order"}
const BAKED_LAYER := 2
## Scripted nodes in a room that take a prop model when one exists.
const PROP_NODES := {"Gunship": "gunship", "OrderShuttle": "order_courier"}

static var _mats := {}
static var made: Array = []      # every material created, for shader prewarm

## The door model that stands between two rooms ("" = none yet: the engine's
## generated door stays). Ship rooms (lv_*) take the Crusader portal.
static func door_prop(a: String, b: String) -> String:
	if (a.begins_with("lv_") or b.begins_with("lv_")) and has_prop("door_cr"):
		return "door_cr"
	return ""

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
static func load_room(name: String) -> Node3D:
	var root: Node3D = load(DIR + "rooms/%s.glb" % name).instantiate()
	root.name = "Art2"
	root.set_meta("room", name)
	_apply(root, load(DIR + "rooms/%s_lm.webp" % name), BAKED_LAYER)
	return root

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

static func _apply(n: Node, lm: Texture2D, layer: int) -> void:
	for c in n.get_children():
		_apply(c, lm, layer)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.layers = 1 << (layer - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mname: String = src.resource_name if src else "cr_steel"
			mi.set_surface_override_material(i, material(mname, lm))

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
static func material(mname: String, lm: Texture2D) -> Material:
	var key := mname + "|" + (lm.resource_path if lm else "prop")
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var tdir := theme_dir(mname)
	if mname.begins_with("glow"):
		m.shader = preload("res://assets/art2/shaders/glow.gdshader")
		var parts := mname.split("_")
		m.set_shader_parameter("color", Color.from_string(parts[1] if parts.size() > 1 else "ffd9a0", Color.WHITE))
		m.set_shader_parameter("energy", float(parts[2]) if parts.size() > 2 else 3.0)
	elif mname.begins_with("lamps_"):
		# lamp glass a script recolours: lamps_<theme>_<texture> uses that texture's emission mask
		var tex := mname.trim_prefix("lamps_")
		m.shader = preload("res://assets/art2/shaders/lamps.gdshader")
		m.set_shader_parameter("mask_tex", load(theme_dir(tex) + tex + "_mask.png"))
	elif mname.begins_with("decal"):
		m.shader = preload("res://assets/art2/shaders/decal.gdshader")
		m.set_shader_parameter("albedo_tex", load(DIR + "crusader/cr_decal.png"))
		m.set_shader_parameter("light_tex", lm)
		m.render_priority = 1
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
		if m.shader and m.shader.resource_path.ends_with("world.gdshader") or m.shader.resource_path.ends_with("decal.gdshader"):
			m.set_shader_parameter("alarm_tint", Vector3(c.r, c.g, c.b))
