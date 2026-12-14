extends CharacterBody3D
## Ground enemy. Patrols back and forth; when you come close on its level it
## turns and charges. It never walks off a ledge. Touching it hurts.

const GRAVITY := 35.0
const PATROL_SPEED := 2.5
const CHASE_SPEED := 4.5
const SEE_RANGE := 10.0
const CONTACT_DMG := 10

var home := Vector3.ZERO
var patrol_dir := Vector3(1, 0, 0)   # walks home +/- patrol_dir * patrol_dist
var patrol_dist := 4.0
var max_hp := 5
var hp := 5
var drop_chance := 0.8
var scannable := true
var scan_name := "SCUTTLER"
var scan_text := "Ground-dwelling scavenger. It patrols a short beat and charges anything that enters its territory, but will not leave solid ground to give chase. Soft carapace: five beam hits, or a single missile."
var vel := Vector3.ZERO
var heading := 1.0
var hit_t := 0.0
var frozen_t := 0.0
var body_mat: StandardMaterial3D
var model: Node3D

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	position = home
	hp = max_hp
	# Own layer (3): shots and lock-on rays still hit it, but the player body
	# does not stand on it or get carried by it; touching it hurts and knocks back.
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.2, 0.8, 1.2)
	cs.shape = sh
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	body_mat = Util.mat(Color(0.45, 0.36, 0.3), 0.0, false)
	Util.part(model, Vector3(0, 0.05, 0), Vector3(1.1, 0.7, 1.3), body_mat, 0.5)
	var leg_m := Util.mat(Color(0.25, 0.22, 0.2), 0.0, false)
	for sx in [-1.0, 1.0]:
		for sz in [-0.4, 0.4]:
			Util.part(model, Vector3(sx * 0.6, -0.2, sz), Vector3(0.5, 0.12, 0.12), leg_m)
	Util.part(model, Vector3(0, 0.15, -0.6), Vector3(0.6, 0.12, 0.1), Util.glow(Color(1.0, 0.8, 0.2), 3.0))

func is_lockable() -> bool:
	return hp > 0

func hit(d: int, kind: String) -> void:
	if hp <= 0:
		return
	if kind == "frost":
		frozen_t = 2.5
	if kind == "missile":
		d = max_hp
	hp -= d
	hit_t = 0.12
	if hp <= 0:
		Util.flash(get_parent(), global_position, Color(1.0, 0.6, 0.2), 2.5, 0.4)
		Util.drop_orb(get_parent(), position + Vector3(0, 0.3, 0), drop_chance)
		queue_free()

func _floor_ahead(dir: Vector3) -> bool:
	var from := global_position + dir * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.0, 0))
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _physics_process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	velocity.y = maxf(velocity.y - GRAVITY * delta, -30.0) if not is_on_floor() else -0.5
	var want := Vector3.ZERO
	if frozen_t > 0.0:
		frozen_t -= delta
		body_mat.albedo_color = Color(0.6, 0.85, 1.0)
	else:
		var chase := false
		if p:
			var to := p.global_position - global_position
			chase = absf(to.y) < 2.0 and Vector2(to.x, to.z).length() < SEE_RANGE
			if chase:
				want = Vector3(to.x, 0, to.z).normalized() * CHASE_SPEED
		if not chase:
			var along := (global_position - home).dot(patrol_dir)
			if along > patrol_dist:
				heading = -1.0
			elif along < -patrol_dist:
				heading = 1.0
			want = patrol_dir * heading * PATROL_SPEED
		if want.length() > 0.01 and is_on_floor() and not _floor_ahead(want.normalized()):
			if not chase:
				heading = -heading
			want = Vector3.ZERO
	velocity.x = move_toward(velocity.x, want.x, 20.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 20.0 * delta)
	move_and_slide()
	vel = velocity
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.3:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-10.0 * delta))
	if p and p.has_method("hurt") and Util.touching(p, global_position, 0.75):
		p.hurt(CONTACT_DMG, global_position)
	hit_t -= delta
	if frozen_t <= 0.0:
		body_mat.albedo_color = Color(1, 1, 1) if hit_t > 0.0 else Color(0.45, 0.36, 0.3)
