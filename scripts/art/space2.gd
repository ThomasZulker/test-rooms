class_name Space2
extends Node3D
## Art v2: everything seen out of a window. Stars, the star-cloud band, the sun, the planet, re-entry fire.
## Drop-in for scripts/prologue/space.gd: same members (planet_dir, planet_dist, planet_r, burn), plus sun_dir
## and spin. Set them before add_child or later; every one of them is live.
## All looks are CLAUDE PROPOSALS. Textures: tools/art2/tex_space.py. Stars: tools/art2/space_bake.gd.
##
## Cost: 5 draw calls (6 while burning), no lights, no screen reads, no per-pixel noise.
## Texture reads per pixel: sky 1, stars 0, planet 3, air 0, sun 1, fire 2.

const TEX := "res://assets/art2/space/"
const SHD := "res://assets/art2/shaders/"
const SKY_R := 3000.0             # all inside the game camera's far plane (4000)
const SUN_R := 2800.0
const FIRE_R := 300.0             # past any room wall, short of the planet
const AIR := 1.035                # atmosphere shell radius / planet radius
# The sun the face map's relief light was painted for (mirrors tools/art2/tex_space.py): 80 degrees off the
# line from the planet to the viewer, 25 degrees left of screen-up. From 0.67 radii up that leaves about two
# thirds of the visible disc in daylight, the dark part bottom right.
const SUN_PSI := 1.39626
const SUN_AZ := -0.43633
const SPIN_AXIS := Vector3(0.25, -0.15, -1.0)      # in the ball's own frame (x screen right, y to viewer, z screen down)
const SPIN_MAX := 0.5                              # radians: the face map covers the facing hemisphere only
const BURN_ANGLE := 1.01          # at burn 1 the planet's disc has this angular radius (58 degrees): huge and close
const BURN_DIST := 2400.0

## From the room toward the planet.
var planet_dir := Vector3(0.25, -0.38, 1.0): set = set_planet_dir
var planet_dist := 1500.0
var planet_r := 900.0
## From the room toward the sun. ZERO (the default) = the sun the planet was painted for: up and to the left
## of the planet as seen from the room. After _ready it holds the direction in use.
var sun_dir := Vector3.ZERO: set = set_sun_dir
## The planet's slow turn, radians per second (0.0005 is plenty). It stops after SPIN_MAX.
var spin := 0.0
## Re-entry, 0..1. 0.85 = alarm state: fire across the view, stars still faint behind it. 1 = plasma.
var burn := 0.0: set = set_burn
## Where the fire comes from (the way the ship is falling). ZERO = planet_dir.
var fall_dir := Vector3.ZERO: set = set_fall_dir

var _sky: MeshInstance3D
var _stars: MeshInstance3D
var _ball: MeshInstance3D
var _air: MeshInstance3D
var _sun: MeshInstance3D
var _fire: MeshInstance3D
var _mats: Array[ShaderMaterial] = []
var _t := 0.0
var _warm := 3          # the fire is drawn (at burn 0: black) for the first frames so its shader compiles at load

## Screen right, screen up, toward the viewer: the frame the planet's face map is drawn in.
static func face_basis(p_dir: Vector3) -> Basis:
	var p := p_dir.normalized()
	var up := Vector3.UP if absf(p.y) < 0.98 else Vector3.BACK
	var right := p.cross(up).normalized()
	return Basis(right, right.cross(p), -p)

## The sun direction the planet was painted for, for a room that sees the planet toward p_dir.
static func auto_sun(p_dir: Vector3) -> Vector3:
	var f := face_basis(p_dir)
	return (f.x * (sin(SUN_PSI) * sin(SUN_AZ)) + f.y * (sin(SUN_PSI) * cos(SUN_AZ)) + f.z * cos(SUN_PSI)).normalized()

func _ready() -> void:
	if sun_dir == Vector3.ZERO:
		sun_dir = auto_sun(planet_dir)
	var sky := SphereMesh.new()
	sky.radius = SKY_R
	sky.height = SKY_R * 2.0
	sky.radial_segments = 64
	sky.rings = 32
	# Draw order. Everything but the planet is in the transparent pass (the sky too: it writes no depth, so it
	# is shaded only where no wall covers it), and all of it sorts before anything transparent in the room.
	_sky = _part("Sky", sky, "space_sky", {"sky_map": load(TEX + "sky.png")}, -128)
	_stars = _part("Stars", load(TEX + "stars.res"), "space_stars", {}, -127)
	var ball := SphereMesh.new()      # the facing hemisphere only: +Y is the pole that looks at the room
	ball.radius = 1.0
	ball.height = 1.0
	ball.is_hemisphere = true
	ball.radial_segments = 128
	ball.rings = 28
	_ball = _part("Planet", ball, "space_planet", {"face_map": load(TEX + "planet_face.png"), "cloud_map": load(TEX + "planet_clouds.png")}, 0)
	var shell := SphereMesh.new()
	shell.radius = 1.0
	shell.height = 2.0
	shell.radial_segments = 64
	shell.rings = 24
	_air = _part("Air", shell, "space_air", {"inner": 1.0 / AIR}, -125)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_sun = _part("Sun", quad, "space_sun", {"flare": load(TEX + "sun.png"), "dist": SUN_R}, -126)
	var fire := SphereMesh.new()
	fire.radius = FIRE_R
	fire.height = FIRE_R * 2.0
	fire.radial_segments = 48
	fire.rings = 24
	_fire = _part("Fire", fire, "space_burn", {"fire_map": load(TEX + "fire.png")}, -124)
	_apply()
	_place()

func _part(n: String, mesh: Mesh, shader: String, params: Dictionary, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load(SHD + shader + ".gdshader")
	m.render_priority = priority
	for k in params:
		m.set_shader_parameter(k, params[k])
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16000.0
	mi.top_level = true
	_mats.append(m)
	add_child(mi)
	return mi

func set_planet_dir(v: Vector3) -> void:
	planet_dir = v
	_apply()

func set_sun_dir(v: Vector3) -> void:
	sun_dir = v
	_apply()

func set_fall_dir(v: Vector3) -> void:
	fall_dir = v
	_apply()

func set_burn(v: float) -> void:
	burn = clampf(v, 0.0, 1.0)
	_apply()

func _apply() -> void:
	if _fire == null:
		return
	var s := (sun_dir if sun_dir != Vector3.ZERO else auto_sun(planet_dir)).normalized()
	for m in _mats:
		m.set_shader_parameter("burn", burn)
		m.set_shader_parameter("sun_dir", s)
	_fire.visible = burn > 0.004 or _warm > 0
	var f := (fall_dir if fall_dir != Vector3.ZERO else planet_dir).normalized()
	var fx := f.cross(Vector3.UP if absf(f.y) < 0.98 else Vector3.BACK).normalized()
	_fire.global_basis = Basis(fx, f, fx.cross(f))

func _process(delta: float) -> void:
	_t += delta
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			_fire.visible = burn > 0.004
	_place()

func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	var at := cam.global_position if cam else global_position
	for mi: MeshInstance3D in [_sky, _stars, _sun, _fire]:      # drawn round the camera by their shaders; kept there for culling
		mi.global_position = at
	# The planet follows the camera at 90%, so it slides a little against the stars as you walk.
	var a0 := asin(clampf(planet_r / maxf(planet_dist, 1.0), 0.02, 0.99))
	var e := pow(burn, 5.0)                                     # falling: at the end the limb comes up huge and close
	var a := lerpf(a0, maxf(a0, BURN_ANGLE), e)
	var d := lerpf(planet_dist, maxf(planet_dist, BURN_DIST), e)
	var r := d * sin(a)
	var p := planet_dir.normalized()
	var c := global_position + (at - global_position) * 0.9 + p * d
	var f := face_basis(p)
	var turn := Basis(SPIN_AXIS.normalized(), clampf(spin * _t, -SPIN_MAX, SPIN_MAX))
	_ball.global_transform = Transform3D((Basis(f.x, f.z, -f.y) * turn).scaled(Vector3(r, r, r)), c)
	_air.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * (r * AIR)), c)
