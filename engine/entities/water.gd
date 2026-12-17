extends Node3D
## A box of water; its top is the surface. While the player's body centre is
## under the surface the player is "in water" (player.water = this volume: the
## player script does the slow walk, the floaty jump and the push of
## `current`). While the camera is under, the world's fog turns to water.
##   size                    the box; pos is its middle
##   current                 push in m/s^2 along x and z
##   fog_color, fog_density  the look under water (default: about 10 m of sight)

const Kit := preload("res://engine/entities/kit.gd")

var size := Vector3(8, 3, 8)
var current := Vector3.ZERO
var fog_color := Color(0.03, 0.17, 0.22)
var fog_density := 0.25
var player_in := false         # the body centre is under
var cam_in := false            # the camera is under (the fog is ours)
var _inv := Transform3D.IDENTITY
var _half := Vector3.ZERO
var _look := {}

static var _mats := {}         # fog colour -> surface material
static var _quads := {}        # size -> QuadMesh lying flat

## Translucent, drawn from both sides so it shows from above and from below.
static func surface_mat(c: Color) -> Material:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		var tint := c.lerp(Color(0.35, 0.75, 0.85), 0.55)
		m.albedo_color = Color(tint.r, tint.g, tint.b, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.12
		m.metallic = 0.2
		m.emission_enabled = true          # a little of its own light: it reads in dark rooms too
		m.emission = tint
		m.emission_energy_multiplier = 0.35
		_mats[key] = m
	return _mats[key]

func _ready() -> void:
	_inv = global_transform.affine_inverse()
	_half = size / 2.0
	_look = {"fog_color": fog_color, "fog_density": fog_density}
	var qs := Vector2(size.x, size.z)
	if not _quads.has(qs):
		var qm := QuadMesh.new()
		qm.size = qs
		qm.orientation = PlaneMesh.FACE_Y
		_quads[qs] = qm
	Kit.mesh(self, _quads[qs], surface_mat(fog_color), Vector3(0, _half.y - 0.02, 0))

func surface_y() -> float:
	return global_position.y + _half.y

func _physics_process(_delta: float) -> void:
	var p := Kit.player()
	if p == null:
		return
	player_in = Kit.in_box(_inv, _half, p.body_center())
	if player_in:
		if not p.in_water():
			p.water = self
			Perf.note("water in")
	elif p.water == self:
		p.water = null
	var under := Kit.in_box(_inv, _half, p.cam.global_position)
	if under != cam_in:
		cam_in = under
		if under:
			Kit.env_take(self, _look)
		else:
			Kit.env_release(self)

func on_room_active(on: bool) -> void:
	if not on:
		_let_go()

func _exit_tree() -> void:
	_let_go()

func _let_go() -> void:
	var p := Kit.player()
	if p and p.water == self:
		p.water = null
	player_in = false
	if cam_in:
		cam_in = false
		Kit.env_release(self)
