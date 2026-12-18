extends Node3D
## A drop from an enemy or a crate: energy (10, sometimes 20) or missile ammo.
## It drifts where it fell, is drawn in while the beam is charging (as the
## Charge Beam does in Prime), is collected on touch, and blinks out after
## LIFE seconds so drops never pile up. Lives in the loose layer:
##   Ent.loose("orb", pos, {"amount": 10})
##   Ent.loose("orb", pos, {"kind": "missile", "amount": 2})

const Kit := preload("res://engine/entities/kit.gd")
const LIFE := 6.0            # [TOM]
const PULL_SPEED := 16.0
const TOUCH := 0.9

var amount := 10             # energy points, or missiles
var kind := "energy"         # "energy" | "missile"
var vel := Vector3.ZERO
var t := 0.0

static var _meshes := {}     # radius -> SphereMesh
static var _mats := {}       # kind -> material

static func _mesh_of(r: float) -> SphereMesh:
	if not _meshes.has(r):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		_meshes[r] = sm
	return _meshes[r]

static func _mat_of(k: String) -> Material:
	if not _mats.has(k):
		_mats[k] = Util.glow(Color(1.0, 0.35, 0.2) if k == "missile" else Color(1.0, 0.8, 0.3), 3.0)
	return _mats[k]

func _ready() -> void:
	add_to_group("orbs")
	Kit.mesh(self, _mesh_of(0.24 if kind == "energy" and amount >= 20 else 0.16), _mat_of(kind))

func _physics_process(delta: float) -> void:
	t += delta
	if t > LIFE:
		queue_free()
		return
	if t > LIFE - 2.0:
		visible = fmod(t, 0.2) < 0.12
	var p := Kit.player()
	if p == null or p.dead:
		return
	var to := p.body_center() - global_position
	var d := to.length()
	if d < TOUCH:
		if kind == "missile":
			p.refill_missiles(amount)
		else:
			p.heal(amount)
		Perf.note("orb")
		queue_free()
		return
	if p.charging and p.charge > 0.15 and d < T.charge_pull_range:
		vel = vel.move_toward(to / d * PULL_SPEED, 40.0 * delta)
		global_position += vel * delta
	else:
		vel = vel.move_toward(Vector3.ZERO, 8.0 * delta)
		global_position += vel * delta
		global_position.y += sin(t * 3.0) * 0.004
