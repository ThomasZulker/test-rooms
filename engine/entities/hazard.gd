extends Node3D
## A box of bad air or bad ground. While the player's body centre is inside
## and the suit lacks the `immune` power, energy drains (no knockback) and the
## HUD shows a warning.
##   kind   "heat"  superheated air, embers rising      (immune defaults to "varia")
##          "cold"  freezing air, frost falling
##          "acid"  a pool: the top of the box is its surface
##          "lava"  a pool of molten rock, as acid
##          "dark"  no damage: the room goes black while the camera is inside
##   dps    energy per second;  immune   the power that cancels it ("" = none)
## Pools also count while the feet are in them, so a shallow one still burns.

const Kit := preload("res://engine/entities/kit.gd")
const WARN := {"heat": "HEAT DAMAGE", "cold": "COLD DAMAGE", "acid": "ACID DAMAGE", "lava": "MOLTEN ROCK"}
const DARK_LOOK := {"ambient_energy": 0.05, "sun_energy": 0.0, "fog_color": Color(0, 0, 0), "fog_density": 0.1}

var size := Vector3(6, 3, 6)
var kind := "heat"
var dps := 5.0
var immune := ""
var inside := false            # the player is in it now (it may still be harmless)
var hurting := false           # and it is costing energy
var _inv := Transform3D.IDENTITY
var _half := Vector3.ZERO
var _pool := false
var _warn := ""

static var _mats := {}
static var _quads := {}        # size -> QuadMesh lying flat

static func mat_of(k: String) -> Material:
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	match k:
		"acid":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.45, 0.95, 0.25, 0.6)
		"lava":
			m.albedo_color = Color(1.0, 0.42, 0.1)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.35, 0.05)
			m.emission_energy_multiplier = 1.6
		_:   # dark
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.0, 0.0, 0.01, 0.5)
	_mats[k] = m
	return m

func _ready() -> void:
	_inv = global_transform.affine_inverse()
	_half = size / 2.0
	_pool = kind in ["acid", "lava"]
	_warn = WARN.get(kind, "")
	if kind == "heat" and immune == "":
		immune = "varia"
	match kind:
		"heat":
			_motes(-1.0, Vector3(0, 1.4, 0), PackedColorArray([Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.5, 0.15, 1.0), Color(0.8, 0.2, 0.05, 0.0)]))
		"cold":
			_motes(1.0, Vector3(0, -0.7, 0), PackedColorArray([Color(0.8, 0.95, 1.0, 0.0), Color(0.75, 0.9, 1.0, 0.9), Color(0.6, 0.8, 1.0, 0.0)]))
		"acid", "lava":
			var qs := Vector2(size.x, size.z)
			if not _quads.has(qs):
				var qm := QuadMesh.new()
				qm.size = qs
				qm.orientation = PlaneMesh.FACE_Y
				_quads[qs] = qm
			Kit.mesh(self, _quads[qs], mat_of(kind), Vector3(0, _half.y - 0.02, 0))
		"dark":
			Kit.box(self, Vector3.ZERO, size, mat_of("dark"))
		_:
			push_error("hazard: unknown kind '%s'" % kind)

## Embers rising from the floor of the box (heat) or frost sinking from its
## top (cold): one small particle emitter, one draw call.
func _motes(from_y: float, vel: Vector3, ramp: PackedColorArray) -> void:
	var pts := PackedVector3Array()
	for i in 10:
		pts.append(Vector3((randf() - 0.5) * size.x, _half.y * from_y, (randf() - 0.5) * size.z))
	var life := clampf(size.y / maxf(vel.length(), 0.1), 1.0, 4.0)
	BeamFX.emitter(self, Vector3.ZERO, pts, "spark", clampi(int(size.x * size.z / 3.0), 8, 40), life, vel, Vector2(0.03, 0.06), ramp)

func blocked_by_suit(p: Player) -> bool:
	return immune != "" and p.has_power(immune)

func _physics_process(delta: float) -> void:
	var p := Kit.player()
	if p == null:
		return
	if kind == "dark":
		inside = Kit.in_box(_inv, _half, p.cam.global_position)
		var want := inside and not blocked_by_suit(p)
		if want != hurting:
			hurting = want
			if want:
				Kit.env_take(self, DARK_LOOK)
			else:
				Kit.env_release(self)
		return
	inside = Kit.in_box(_inv, _half, p.body_center()) or (_pool and Kit.in_box(_inv, _half, p.global_position + Vector3(0, 0.05, 0)))
	hurting = inside and dps > 0.0 and not blocked_by_suit(p)
	if not hurting:
		return
	p.drain(dps, delta)
	var hud := Game.inst.hud
	if hud and hud.has_method("warn"):
		hud.warn(_warn)

func on_room_active(on: bool) -> void:
	if not on:
		_let_go()

func _exit_tree() -> void:
	_let_go()

func _let_go() -> void:
	inside = false
	if kind == "dark" and hurting:
		Kit.env_release(self)
	hurting = false
