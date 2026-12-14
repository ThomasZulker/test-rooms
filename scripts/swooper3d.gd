extends StaticBody3D
## Flying kamikaze. Hovers near its roost; when it sees you it glows up and
## pulls its wings back (the tell), then dives at where you were and explodes
## on impact: on you, or on whatever it hits if you sidestep (lock-on dash).

const SEE_RANGE := 16.0
const WINDUP := 0.7
const DIVE_SPEED := 15.0
const BLAST_R := 2.2        # explosion hurts the player within this distance
const REST := 1.5
const CONTACT_DMG := 15

var home := Vector3.ZERO
var max_hp := 2
var hp := 2
var drop_chance := 0.8
var scannable := true
var scan_name := "SKYRAY"
var scan_text := "Volatile airborne organism. Its body sac glows brightly and its wings fold back a moment before it dives at prey and ruptures explosively on impact. It cannot turn once committed: sidestep when it glows. Fragile: two beam hits."
var state := "idle"
var state_t := 0.0
var dive_to := Vector3.ZERO
var vel := Vector3.ZERO
var t := 0.0
var hit_t := 0.0
var frozen_t := 0.0
var body_mat: StandardMaterial3D
var wing_mat: StandardMaterial3D
var wings: Array[MeshInstance3D] = []
var model: Node3D

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	position = home
	hp = max_hp
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.6
	cs.shape = sh
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	body_mat = Util.mat(Color(0.3, 0.35, 0.42), 0.0, false)
	Util.part(model, Vector3.ZERO, Vector3(0.7, 0.5, 1.3), body_mat, 0.5)
	wing_mat = Util.glow(Color(0.4, 0.8, 1.0), 0.6)
	wings.append(Util.part(model, Vector3(-0.9, 0.05, 0.1), Vector3(1.4, 0.06, 0.8), wing_mat))
	wings.append(Util.part(model, Vector3(0.9, 0.05, 0.1), Vector3(1.4, 0.06, 0.8), wing_mat))

func is_lockable() -> bool:
	return hp > 0

func hit(d: int, kind: String) -> void:
	if hp <= 0:
		return
	if kind == "frost":
		frozen_t = 2.5
	hp -= d
	hit_t = 0.12
	if hp <= 0:
		Util.flash(get_parent(), global_position, Color(0.5, 0.8, 1.0), 2.5, 0.4)
		Util.drop_orb(get_parent(), position, drop_chance)
		queue_free()

func _sees(p: Node3D) -> bool:
	var target: Vector3 = p.body_center()
	if target.distance_to(global_position) > SEE_RANGE:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position, target)
	q.exclude = [get_rid()]
	var hit_r := get_world_3d().direct_space_state.intersect_ray(q)
	return hit_r.is_empty() or hit_r.collider == p

func _physics_process(delta: float) -> void:
	var before := global_position
	var p := get_tree().get_first_node_in_group("player") as Node3D
	t += delta
	hit_t -= delta
	if frozen_t > 0.0:
		frozen_t -= delta
		vel = Vector3.ZERO
		body_mat.albedo_color = Color(0.6, 0.85, 1.0)
		return
	body_mat.albedo_color = Color(1, 1, 1) if hit_t > 0.0 else Color(0.3, 0.35, 0.42)
	state_t += delta
	var flare := 0.6
	match state:
		"idle":
			global_position = home + Vector3(sin(t * 0.9) * 1.2, sin(t * 1.7) * 0.3, cos(t * 0.7) * 1.2)
			if p and state_t > REST and _sees(p):
				state = "windup"
				state_t = 0.0
		"windup":
			# Smooth tell: the glow ramps up and the wings sweep back.
			var k := clampf(state_t / WINDUP, 0.0, 1.0)
			flare = lerpf(0.6, 7.0, k)
			body_mat.emission_enabled = true
			body_mat.emission = Color(0.5, 0.85, 1.0)
			body_mat.emission_energy_multiplier = k * 2.0
			_sweep(k)
			if state_t >= WINDUP:
				# Commit to where the player is now; aim a little past it so it
				# sweeps through rather than stopping on them.
				var aim: Vector3 = p.body_center() if p else global_position
				dive_to = aim + (aim - global_position).normalized() * 2.0
				state = "dive"
				state_t = 0.0
		"dive":
			flare = 7.0
			var step := global_position.move_toward(dive_to, DIVE_SPEED * delta)
			var q := PhysicsRayQueryParameters3D.create(global_position, step + (step - global_position).normalized() * 0.6)
			q.exclude = [get_rid()]
			var r := get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty() or global_position.distance_to(dive_to) < 0.1 or state_t > 2.5:
				_explode(p)
				return
			global_position = step
	wing_mat.emission_energy_multiplier = flare
	vel = (global_position - before) / delta
	if vel.length() > 0.5:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-vel.x, -vel.z), 1.0 - exp(-8.0 * delta))
	elif p:
		var to := p.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-4.0 * delta))
	if p and p.has_method("hurt") and Util.touching(p, global_position, 0.6):
		_explode(p)

func _sweep(k: float) -> void:
	for i in wings.size():
		var w := wings[i]
		var sgn := -1.0 if i == 0 else 1.0
		w.position.x = sgn * lerpf(0.9, 0.6, k)
		w.position.z = lerpf(0.1, 0.45, k)
		w.rotation.y = -sgn * lerpf(0.0, 0.6, k)

## Ruptures: a burst that hurts the player if close, then it is gone (no orb).
func _explode(p: Node3D) -> void:
	Util.flash(get_parent(), global_position, Color(0.6, 0.9, 1.0), 3.0, 0.4)
	if p and p.has_method("hurt") and p.body_center().distance_to(global_position) < BLAST_R:
		p.hurt(CONTACT_DMG, global_position)
	hp = 0
	queue_free()
