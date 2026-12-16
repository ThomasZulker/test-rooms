class_name SunwardCourt
## Sandfall Ruins showcase room ("Sunward Court"): the art vertical slice.
## Geometry and its baked light come from Blender (tools/sunward_blender.py ->
## assets/sunward/court.glb + lightmaps); this script dresses it in Godot:
## baked-light materials, the room's sky/sun/fog, falling sand, dust, the
## shrine niche. Room origin is ORIGIN; Blender (x, y, z) = Godot (x, z, -y).

const ORIGIN := Vector3(700, 0, 0)
const SPAWN := Vector3(700, 0.3, 13.5)
const SUN_DIR := Vector3(0.5, -0.75, -0.45)   # must match tools/sunward_blender.py
const WATERLINE := 6.0
const BAKED_LAYER := 2   # visual layer of baked meshes (the sun skips them)

const TEX := {
	"stone": ["sandstone", 0.5],
	"paving": ["paving", 0.5],
	"sand": ["sand", 0.5],
	"bark": ["bark", 1.0],
	"leaf": ["leaf", 1.0],
}

static var _mats := {}

static func _tex(name: String) -> Texture2D:
	return load("res://assets/sunward/tex_%s.png" % name)

## One material per surface kind and lightmap (cached: shared by every visit).
static func mat(kind: String, lightmap: String) -> ShaderMaterial:
	var key := kind + ":" + lightmap
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/sunward/baked.gdshader")
	m.set_shader_parameter("albedo_tex", _tex(TEX[kind][0] + "_albedo"))
	m.set_shader_parameter("normal_tex", _tex(TEX[kind][0] + "_normal"))
	m.set_shader_parameter("light_tex", load("res://assets/sunward/lightmap_%s.png" % lightmap))
	m.set_shader_parameter("grime_tex", _tex("grime"))
	m.set_shader_parameter("sun_dir", SUN_DIR.normalized())
	if kind == "stone":
		m.set_shader_parameter("waterline", WATERLINE)
	if kind == "leaf":
		m.set_shader_parameter("sway", 0.06)
		m.set_shader_parameter("roughness", 0.7)
	_mats[key] = m
	Looks.made.append(m)
	return m

static func sand_mat() -> ShaderMaterial:
	if _mats.has("fall"):
		return _mats.fall
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/sunward/sandfall.gdshader")
	m.set_shader_parameter("streaks", _tex("sandfall"))
	_mats.fall = m
	Looks.made.append(m)
	return m

## Every material this room uses (for the loading prewarm).
static func all_mats() -> Array:
	var out: Array = []
	for k in TEX:
		out.append(mat(k, "court" if k in ["stone", "paving", "sand"] else "nature"))
	out.append(sand_mat())
	return out

static func build(root: Node3D) -> void:
	var court: Node3D = load("res://assets/sunward/court.glb").instantiate()
	court.position = ORIGIN
	root.add_child(court)
	_dress(court)
	var envn := Node.new()
	envn.set_script(preload("res://scripts/art/room_env.gd"))
	envn.sky_top = Color(0.22, 0.42, 0.72)
	envn.sky_horizon = Color(0.86, 0.74, 0.58)
	envn.ground = Color(0.45, 0.33, 0.22)
	envn.sun_color = Color(1.0, 0.86, 0.68)
	envn.sun_energy = 1.25
	envn.sun_dir = SUN_DIR
	envn.ambient = Color(0.62, 0.55, 0.5)
	envn.ambient_energy = 0.55
	envn.fog_color = Color(0.85, 0.7, 0.5)
	envn.fog_density = 0.0025
	envn.baked_layer = BAKED_LAYER
	root.add_child(envn)
	# Sand pouring through the two holes in the colonnade roof.
	_sandfall(root, ORIGIN + Vector3(-13.5, 10.9, 4.0), 8.6, 1.3)
	_sandfall(root, ORIGIN + Vector3(-13.5, 10.9, -7.0), 9.2, 1.0)
	# Shrine niche in the west wall, under the roof: icon, candles, incense.
	Shrine.icon_shrine(root, ORIGIN + Vector3(-17.2, 0.4, 0.0), PI / 2, "icon_a")
	Shrine.incense(root, ORIGIN + Vector3(-16.2, 0.0, 1.9))
	var cl := OmniLight3D.new()
	cl.position = ORIGIN + Vector3(-16.6, 1.5, 0)
	cl.light_color = Color(1.0, 0.62, 0.3)
	cl.light_energy = 0.5
	cl.omni_range = 3.5
	cl.set_script(preload("res://scripts/art/flicker.gd"))
	root.add_child(cl)
	_dust(root)
	if root.is_inside_tree():
		ArtDress.prewarm(root.get_tree(), warm_mats())

## Everything this room draws, for the loading prewarm.
static func warm_mats() -> Array:
	var mats := all_mats()
	mats.append_array([BeamFX.mat(Color(0.92, 0.78, 0.58, 0.22), "smoke"), BeamFX.mat(Color(1.0, 0.9, 0.7, 0.5), "sprite"), Shrine.bronze(), Shrine.gold(), Shrine.wax()])
	return mats

## Swap the glb's placeholder materials for the baked-light ones.
static func _dress(n: Node) -> void:
	for c in n.get_children():
		_dress(c)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var lm := "nature" if mi.name.begins_with("nature") else "court"
		mi.layers = 1 << (BAKED_LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var kind := src.resource_name if src else "stone"
			if TEX.has(kind):
				mi.set_surface_override_material(i, mat(kind, lm))

static func _sandfall(root: Node3D, top: Vector3, height: float, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two crossed ribbons that widen a little as they fall.
	for ang in [0.35, 0.35 + PI / 2]:
		var side := Vector3(cos(ang), 0, sin(ang))
		var steps := 6
		for i in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var w0 := width * (0.5 + 0.35 * t0)
			var w1 := width * (0.5 + 0.35 * t1)
			var y0 := -height * t0
			var y1 := -height * t1
			var q := [Vector3(0, y0, 0) - side * w0, Vector3(0, y0, 0) + side * w0, Vector3(0, y1, 0) + side * w1, Vector3(0, y1, 0) - side * w1]
			var uv := [Vector2(0, t0), Vector2(1, t0), Vector2(1, t1), Vector2(0, t1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv[k])
				st.add_vertex(q[k])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = sand_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = top
	root.add_child(mi)
	# Dust kicked up where it lands.
	var p := CPUParticles3D.new()
	p.position = top + Vector3(0, -height + 0.3, 0)
	p.amount = 14
	p.lifetime = 2.2
	p.mesh = BeamFX.quad()
	p.material_override = BeamFX.mat(Color(0.92, 0.78, 0.58, 0.22), "smoke")
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.25, 0.05, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.4
	root.add_child(p)

## Motes drifting in the sunlit air of the court.
static func _dust(root: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.position = ORIGIN + Vector3(2, 4, 0)
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.mesh = BeamFX.quad()
	p.material_override = BeamFX.mat(Color(1.0, 0.9, 0.7, 0.5), "sprite")
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 4, 14)
	p.gravity = Vector3(0.12, -0.02, 0.05)
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.15
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.06
	root.add_child(p)
