extends Node3D
## Space outside the ship (CLAUDE PROPOSAL look): a star sphere that follows
## the camera, and the planet hanging in one direction. burn 0..1 turns the
## view to re-entry fire for the escape. Scripted, so the art pass leaves it
## visible; restyle freely.

var planet_dir := Vector3(0.25, -0.35, 1.0)   # from the room toward the planet
var planet_dist := 1500.0
var planet_r := 900.0
var burn := 0.0:
	set(v):
		burn = v
		if _stars:
			_stars.set_shader_parameter("burn", v)
			_planet.set_shader_parameter("burn", v)
var _stars: ShaderMaterial
var _planet: ShaderMaterial
var _dome: MeshInstance3D
var _ball: MeshInstance3D

func _ready() -> void:
	_stars = ShaderMaterial.new()
	_stars.shader = preload("res://scripts/prologue/space.gdshader")
	_planet = ShaderMaterial.new()
	_planet.shader = preload("res://scripts/prologue/planet.gdshader")
	_dome = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3000.0
	sm.height = 6000.0
	sm.radial_segments = 24
	sm.rings = 12
	_dome.mesh = sm
	_dome.material_override = _stars
	_dome.extra_cull_margin = 16000.0
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dome)
	_ball = MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = planet_r
	pm.height = planet_r * 2.0
	pm.radial_segments = 64
	pm.rings = 32
	_ball.mesh = pm
	_ball.material_override = _planet
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.rotation = Vector3(0.3, 0.8, 0.15)
	add_child(_ball)
	_dome.top_level = true
	_ball.top_level = true
	burn = burn
	_place()

func _place() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var at := cam.global_position if cam else global_position
	_dome.global_position = at
	# The planet sits far away: it moves with the camera at a tenth of the rate,
	# so it reads as huge and distant but still shifts a little as you walk.
	_ball.global_position = global_position + (at - global_position) * 0.9 + planet_dir.normalized() * planet_dist

func _process(_d: float) -> void:
	_place()
