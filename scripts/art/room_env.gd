extends Node
## Per-room look: while this node is in the tree, the game's shared
## WorldEnvironment and sun take this room's sky, light and fog; the previous
## settings come back when the room is unloaded. Baked meshes sit on
## baked_layer, which the sun skips (their sunlight is already in the lightmap),
## so the sun only lights moving things: the arm cannon, enemies, pickups.

@export var sky_top := Color(0.3, 0.5, 0.8)
@export var sky_horizon := Color(0.8, 0.75, 0.65)
@export var ground := Color(0.4, 0.3, 0.2)
@export var sun_color := Color.WHITE
@export var sun_energy := 1.0
@export var sun_dir := Vector3(0, -1, 0)   # direction the light travels
@export var ambient := Color(0.5, 0.5, 0.5)
@export var ambient_energy := 0.5
@export var fog_color := Color(0.8, 0.7, 0.6)
@export var fog_density := 0.01
@export var glow_threshold := 1.3
@export var baked_layer := 2

var _env: Environment
var _sun: DirectionalLight3D
var _saved := {}
static var _sky: Sky

func _enter_tree() -> void:
	var world := get_tree().get_first_node_in_group("game")
	if world == null or world.get("world") == null:
		return
	for c in world.world.get_children():
		if c is WorldEnvironment and _env == null:
			_env = c.environment
		elif c is DirectionalLight3D and _sun == null:
			_sun = c
	if _env:
		for p in ["background_mode", "sky", "ambient_light_source", "ambient_light_color", "ambient_light_energy",
				"reflected_light_source", "fog_light_color", "fog_density", "fog_sky_affect", "glow_hdr_threshold"]:
			_saved[p] = _env.get(p)
		if _sky == null:
			_sky = Sky.new()
			_sky.radiance_size = Sky.RADIANCE_SIZE_32
			var sm := ProceduralSkyMaterial.new()
			_sky.sky_material = sm
		var s: ProceduralSkyMaterial = _sky.sky_material
		s.sky_top_color = sky_top
		s.sky_horizon_color = sky_horizon
		s.ground_horizon_color = sky_horizon.darkened(0.2)
		s.ground_bottom_color = ground
		s.sun_angle_max = 20.0
		_env.background_mode = Environment.BG_SKY
		_env.sky = _sky
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = ambient
		_env.ambient_light_energy = ambient_energy
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_env.fog_light_color = fog_color
		_env.fog_density = fog_density
		_env.fog_sky_affect = 0.25
		_env.glow_hdr_threshold = glow_threshold
	if _sun:
		for p in ["light_color", "light_energy", "transform", "light_cull_mask"]:
			_saved["sun_" + p] = _sun.get(p)
		_sun.light_color = sun_color
		_sun.light_energy = sun_energy
		var d := sun_dir.normalized()
		_sun.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD), _sun.global_transform.origin)
		_sun.light_cull_mask = _sun.light_cull_mask & ~(1 << (baked_layer - 1))

func _exit_tree() -> void:
	if _env:
		for p in _saved:
			if not p.begins_with("sun_"):
				_env.set(p, _saved[p])
	if _sun:
		for p in ["light_color", "light_energy", "transform", "light_cull_mask"]:
			_sun.set(p, _saved["sun_" + p])
