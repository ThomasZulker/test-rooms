extends Node3D
## Energy orb dropped by enemies. Holding a charge on the beam pulls nearby orbs
## in, as the Charge Beam does with pickups in Prime. Blinks, then vanishes after
## LIFE seconds so drops never pile up.

const LIFE := 6.0
const PULL_RANGE := 14.0
const PULL_SPEED := 16.0
var amount := 10
var kind := "energy"   # "missile": refills missiles instead (from crates)
var t := 0.0
var vel := Vector3.ZERO
var base_y := 0.0

func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	var r := 0.16 if amount < 20 else 0.24
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	mi.material_override = Util.glow(Color(1.0, 0.8, 0.3) if kind == "energy" else Color(1.0, 0.35, 0.2), 3.0)
	add_child(mi)
	base_y = position.y

func _physics_process(delta: float) -> void:
	t += delta
	if t > LIFE:
		queue_free()
		return
	if t > LIFE - 2.0:
		visible = fmod(t, 0.2) < 0.12
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	var to: Vector3 = p.body_center() - global_position
	var d := to.length()
	if d < 0.9:
		if kind == "missile":
			p.refill_missiles(amount)
		else:
			p.heal(amount)
		Perf.note("orb")
		queue_free()
		return
	if p.charging and p.charge > 0.15 and d < PULL_RANGE:
		vel = vel.move_toward(to / d * PULL_SPEED, 40.0 * delta)
		global_position += vel * delta
	else:
		vel = vel.move_toward(Vector3.ZERO, 8.0 * delta)
		global_position += vel * delta
		global_position.y += sin(t * 3.0) * 0.004
