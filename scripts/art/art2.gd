class_name Art2
## Loader for v2 art rooms (tools/art2): assets/art2/rooms/<name>.glb with a
## baked lightmap <name>[_variant]_lm.webp and a sidecar <name>.json.
## Surfaces are matched to shader materials by material NAME:
##   <theme>_<texture>   world surface (albedo/normal/mask from the theme folder)
##   glow_<hex>[_energy] emissive lamp glass / window
##   decal               the theme's decal atlas
const DIR := "res://assets/art2/"
const THEMES := {"cr": "crusader"}
const BAKED_LAYER := 2

static var _mats := {}
static var made: Array = []      # every material created, for shader prewarm

static func has_room(name: String) -> bool:
	return ResourceLoader.exists(DIR + "rooms/%s.glb" % name)

static func lightmap(name: String, variant := "") -> Texture2D:
	var p := DIR + "rooms/%s_%s_lm.webp" % [name, variant]
	if variant == "" or not ResourceLoader.exists(p):
		p = DIR + "rooms/%s_lm.webp" % name
	return load(p)

static func sidecar(name: String) -> Dictionary:
	var f := FileAccess.open(DIR + "rooms/%s.json" % name, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

## Instance a room's art with its materials. variant picks the lightmap.
static func load_room(name: String, variant := "") -> Node3D:
	var root: Node3D = load(DIR + "rooms/%s.glb" % name).instantiate()
	root.name = "Art2"
	root.set_meta("room", name)
	apply(root, lightmap(name, variant))
	return root

static func apply(n: Node, lm: Texture2D) -> void:
	for c in n.get_children():
		apply(c, lm)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.layers = 1 << (BAKED_LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mname: String = src.resource_name if src else "cr_steel"
			mi.set_surface_override_material(i, material(mname, lm))

static func material(mname: String, lm: Texture2D) -> Material:
	var key := mname + "|" + (lm.resource_path if lm else "")
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var theme: String = THEMES.get(mname.get_slice("_", 0), "crusader")
	var tdir := DIR + theme + "/"
	if mname.begins_with("glow"):
		m.shader = preload("res://assets/art2/shaders/glow.gdshader")
		var parts := mname.split("_")
		m.set_shader_parameter("color", Color.from_string(parts[1] if parts.size() > 1 else "ffd9a0", Color.WHITE))
		m.set_shader_parameter("energy", float(parts[2]) if parts.size() > 2 else 3.0)
	elif mname.begins_with("decal"):
		m.shader = preload("res://assets/art2/shaders/decal.gdshader")
		m.set_shader_parameter("albedo_tex", load(tdir + "cr_decal.png"))
		m.set_shader_parameter("light_tex", lm)
		m.render_priority = 1
	else:
		m.shader = preload("res://assets/art2/shaders/world.gdshader")
		m.set_shader_parameter("albedo_tex", load(tdir + mname + "_albedo.png"))
		m.set_shader_parameter("normal_tex", load(tdir + mname + "_normal.png"))
		m.set_shader_parameter("mask_tex", load(tdir + mname + "_mask.png"))
		m.set_shader_parameter("env_tex", load(tdir + mname.get_slice("_", 0) + "_env.png"))
		m.set_shader_parameter("light_tex", lm)
	_mats[key] = m
	made.append(m)
	return m

## Alarm state: tint all baked light (call every frame for a pulse, or once).
static func set_light_tint(c: Color) -> void:
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("alarm_tint", Vector3(c.r, c.g, c.b))
