extends StaticBody3D
## A floating drone you can lock onto and shoot. Touching it hurts. Destroyed
## drones stay gone until their room is loaded again, and may drop an energy orb.

var center := Vector3.ZERO
var radius := 0.0
var speed := 0.0
var bob := 0.4
var phase := 0.0
var max_hp := 3
const CONTACT_DMG := 10
var drop_chance := 0.8
var scannable := true    # off: no scan marker, cannot be scanned
var scan_name := "SENTRY DRONE"
var scan_text := "Autonomous security unit. It circles a fixed post and rams anything that comes close. Thin armor plating: any beam damages it. Three solid hits will disable it."
var hp := 3
var dead_t := 0.0
var hit_t := 0.0
var t := 0.0
var vel := Vector3.ZERO
var frozen_t := 0.0
var body_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var ring: MeshInstance3D

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.7
	cs.shape = sh
	add_child(cs)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	sm.radial_segments = 16
	sm.rings = 8
	core.mesh = sm
	body_mat = Util.mat(Color(0.35, 0.33, 0.38), 0.0, false)
	body_mat.metallic = 0.6
	body_mat.roughness = 0.35
	core.material_override = body_mat
	add_child(core)
	var eye := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.22
	em.height = 0.44
	em.radial_segments = 10
	em.rings = 5
	eye.mesh = em
	eye.position = Vector3(0, 0, 0.45)
	eye_mat = Util.glow(Color(1.0, 0.25, 0.15), 3.0)
	eye.material_override = eye_mat
	core.add_child(eye)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.9
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = Util.glow(Color(1.0, 0.45, 0.1), 1.5)
	add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.35, 0.15)
	l.light_energy = 0.8
	l.omni_range = 4.0
	add_child(l)
	t = phase

## Contact damage: the drone's sphere against the player's capsule (or ball).
func _touch(p: Node3D) -> void:
	var close: Vector3
	if p.morphed:
		close = p.global_position + Vector3(0, 0.4, 0)
	else:
		var y := clampf(global_position.y, p.global_position.y + 0.4, p.global_position.y + 1.4)
		close = Vector3(p.global_position.x, y, p.global_position.z)
	if close.distance_to(global_position) < 0.7 + 0.4 + 0.15:
		p.hurt(CONTACT_DMG, global_position)

func is_lockable() -> bool:
	return dead_t <= 0.0

func hit(d: int, kind: String) -> void:
	if dead_t > 0.0:
		return
	if kind == "frost":
		frozen_t = 2.5
	hp -= d
	hit_t = 0.12
	if hp <= 0:
		Util.flash(get_parent(), global_position, Color(1.0, 0.5, 0.2), 3.0, 0.45)
		dead_t = 1.0
		if randf() < drop_chance:
			var orb := Node3D.new()
			orb.set_script(preload("res://scripts/orb3d.gd"))
			orb.amount = 20 if randf() < 0.25 else 10
			orb.position = position
			get_parent().add_child(orb)
		queue_free()

func _physics_process(delta: float) -> void:
	if dead_t > 0.0:
		return
	var before := global_position
	if frozen_t > 0.0:
		frozen_t -= delta
		vel = Vector3.ZERO
		body_mat.albedo_color = Color(0.6, 0.85, 1.0)
		return
	t += delta
	global_position = center + Vector3(cos(t * speed) * radius, sin(t * 1.7) * bob, sin(t * speed) * radius)
	vel = (global_position - before) / delta
	ring.rotation.x = t * 2.0
	ring.rotation.z = t * 1.3
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("hurt"):
		_touch(p)
	if p:
		var look: Vector3 = p.global_position + Vector3(0, 1.4, 0)
		if look.distance_to(global_position) > 0.1:
			get_child(1).look_at(look, Vector3.UP, true)
	hit_t -= delta
	body_mat.albedo_color = Color(1, 1, 1) if hit_t > 0.0 else Color(0.35, 0.33, 0.38)
