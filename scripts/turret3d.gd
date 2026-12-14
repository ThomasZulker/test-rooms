extends StaticBody3D
## Armored turret. Fires slow energy bolts at you when it can see you. Its
## shell shrugs off beam fire; only missiles damage it (the scan says so).

const RANGE := 25.0
const FIRE_EVERY := 2.2
const SHOT_SPEED := 12.0
const SHOT_DMG := 8

var max_hp := 6          # missiles do 3: two missiles
var hp := 6
var drop_chance := 0.8
var scannable := true
var scan_name := "BULWARK TURRET"
var scan_text := "Automated emplacement. Its armored shell deflects beam fire completely. Weak point: the shell cracks under concussive force. Two missile impacts will destroy it. Fires slow energy bolts that can be dodged."
var vel := Vector3.ZERO
var reload := 1.0
var hit_t := 0.0
var shell_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var head: Node3D

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	hp = max_hp
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.4, 1.6, 1.4)
	cs.shape = sh
	cs.position = Vector3(0, 0.8, 0)
	add_child(cs)
	Util.part(self, Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 1.4), Util.mat(Color(0.3, 0.32, 0.36)))
	head = Node3D.new()
	head.position = Vector3(0, 1.1, 0)
	add_child(head)
	shell_mat = Util.mat(Color(0.55, 0.5, 0.42), 0.0, false)
	shell_mat.metallic = 0.7
	shell_mat.roughness = 0.3
	Util.part(head, Vector3.ZERO, Vector3(1.2, 0.9, 1.2), shell_mat, 0.5)
	eye_mat = Util.glow(Color(1.0, 0.3, 0.2), 2.0)
	Util.part(head, Vector3(0, 0, -0.55), Vector3(0.3, 0.3, 0.2), eye_mat)

## Lock-on and scan aim at the head, not the base.
func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)

func is_lockable() -> bool:
	return hp > 0

func hit(d: int, kind: String) -> void:
	if hp <= 0:
		return
	if kind != "missile":
		Util.flash(get_parent(), aim_pos(), Color(0.7, 0.7, 0.7), 0.5, 0.15)   # deflected
		return
	hp -= d
	hit_t = 0.15
	if hp <= 0:
		Util.flash(get_parent(), aim_pos(), Color(1.0, 0.55, 0.2), 3.0, 0.5)
		Util.drop_orb(get_parent(), position + Vector3(0, 1.0, 0), drop_chance)
		queue_free()

func _physics_process(delta: float) -> void:
	hit_t -= delta
	shell_mat.albedo_color = Color(1, 1, 1) if hit_t > 0.0 else (Color(0.75, 0.4, 0.3) if hp <= 3 else Color(0.55, 0.5, 0.42))
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var target: Vector3 = p.body_center()
	var from := aim_pos()
	if target.distance_to(from) > RANGE:
		reload = maxf(reload, 0.5)
		return
	var q := PhysicsRayQueryParameters3D.create(from, target)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() and r.collider != p:
		return
	var to := target - from
	head.rotation.y = lerp_angle(head.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * delta))
	reload -= delta
	eye_mat.emission_energy_multiplier = 2.0 + (6.0 if reload < 0.4 else 0.0)
	if reload <= 0.0:
		reload = FIRE_EVERY
		var s := Node3D.new()
		s.set_script(preload("res://scripts/enemy_shot3d.gd"))
		s.dir = to.normalized()
		s.speed = SHOT_SPEED
		s.dmg = SHOT_DMG
		s.exclude = [get_rid()]
		get_parent().add_child(s)
		s.global_position = from + to.normalized() * 0.8
