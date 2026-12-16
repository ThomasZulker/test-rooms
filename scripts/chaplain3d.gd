extends CharacterBody3D
## Iconoclast chaplain guard (Claude proposal). Robed, carries a censer-staff
## that throws fire bolts. Idle until it sees you, then faces you, sidesteps
## around its post and fires after a visible wind-up (the staff head flares).

const SEE_RANGE := 22.0
const FIRE_EVERY := 1.9
const WINDUP := 0.55
const SHOT_SPEED := 13.0
const SHOT_DMG := 8
const STEP_SPEED := 2.6
const GRAVITY := 35.0

var home := Vector3.ZERO
var max_hp := 7
var hp := 7
var drop_chance := 0.9
var scannable := true
var scan_name := "ICONOCLAST CHAPLAIN"
var scan_text := "Chaplain of the Order, posted aboard as a spiritual adviser to the Crusader crew. Armed with a censer-staff that hurls burning bolts. The staff flares before each throw: strafe aside when it does. Robes reinforced with plate: seven beam hits, or fewer missiles."
var log_cat := "Iconoclast Logs"
var vel := Vector3.ZERO
var alert := false
var reload := 1.2
var side := 1.0
var side_t := 0.0
var hit_t := 0.0
var frozen_t := 0.0
var model: Node3D
var robe_m: StandardMaterial3D
var flare_m: StandardMaterial3D
var _flare: MeshInstance3D

static var _robe_mesh: ArrayMesh

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	position = home
	hp = max_hp
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.45
	sh.height = 2.0
	cs.shape = sh
	cs.position.y = 1.0
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	robe_m = Util.mat(Color(0.5, 0.12, 0.1), 0.0, false)
	robe_m.roughness = 0.9
	if _robe_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.42, 0.6), Vector2(0.3, 1.25), Vector2(0.36, 1.45),
			Vector2(0.24, 1.6), Vector2(0.21, 1.85), Vector2(0.08, 2.0), Vector2(0.0, 2.02)], 10)
		_robe_mesh = st.commit()
	var robe := MeshInstance3D.new()
	robe.mesh = _robe_mesh
	robe.material_override = robe_m
	model.add_child(robe)
	Util.part(model, Vector3(0, 1.72, -0.19), Vector3(0.24, 0.26, 0.06), Props.dark_mat())
	Util.part(model, Vector3(0, 1.2, -0.1), Vector3(0.6, 0.5, 0.5), Shrine.bronze())        # breastplate
	Util.part(model, Vector3(0.42, 1.1, -0.15), Vector3(0.06, 2.0, 0.06), Shrine.bronze())   # staff
	flare_m = Util.glow(Color(1.0, 0.45, 0.15), 1.5)
	_flare = Util.part(model, Vector3(0.42, 2.15, -0.15), Vector3.ONE, flare_m, 0.14)

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.3, 0)

func is_lockable() -> bool:
	return hp > 0

func hit(d: int, kind: String) -> void:
	if hp <= 0:
		return
	if kind == "frost":
		frozen_t = 2.0
	alert = true
	hp -= d
	hit_t = 0.12
	reload = maxf(reload, 0.4)     # a hit interrupts the wind-up a little
	if hp <= 0:
		Util.flash(get_parent(), aim_pos(), Color(1.0, 0.5, 0.2), 2.5, 0.4)
		Util.drop_orb(get_parent(), position + Vector3(0, 0.6, 0), drop_chance)
		queue_free()

func _sees(p: Node3D) -> bool:
	var to: Vector3 = p.body_center() - aim_pos()
	if to.length() > SEE_RANGE:
		return false
	var q := PhysicsRayQueryParameters3D.create(aim_pos(), p.body_center())
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty() or r.collider == p

func _physics_process(delta: float) -> void:
	velocity.y = maxf(velocity.y - GRAVITY * delta, -30.0) if not is_on_floor() else -0.5
	hit_t -= delta
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var want := Vector3.ZERO
	if frozen_t > 0.0:
		frozen_t -= delta
		robe_m.albedo_color = Color(0.6, 0.85, 1.0)
	elif p:
		var sees := _sees(p)
		if sees:
			alert = true
		if alert:
			var to: Vector3 = p.global_position - global_position
			to.y = 0.0
			model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-8.0 * delta))
			# Sidestep around the post, turning back at +/-3 m or after a while.
			side_t -= delta
			var perp := Vector3(-to.z, 0, to.x).normalized()
			var off := global_position - home
			if side_t <= 0.0 or (off + perp * side).length() > 3.0:
				side = -side
				side_t = randf_range(1.2, 2.4)
			want = perp * side * STEP_SPEED
			if sees:
				reload -= delta
			var k := clampf(1.0 - reload / WINDUP, 0.0, 1.0)
			flare_m.emission_energy_multiplier = 1.5 + 7.0 * k
			_flare.scale = Vector3.ONE * (1.0 + 1.2 * k)
			if reload <= 0.0:
				reload = FIRE_EVERY + randf() * 0.4
				_fire(p)
	velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
	move_and_slide()
	vel = velocity
	if frozen_t <= 0.0:
		robe_m.albedo_color = Color(1, 1, 1) if hit_t > 0.0 else Color(0.5, 0.12, 0.1)

func _fire(p: Node3D) -> void:
	var from: Vector3 = _flare.global_position
	var to: Vector3 = p.body_center() - from
	var s := Node3D.new()
	s.set_script(preload("res://scripts/enemy_shot3d.gd"))
	s.dir = to.normalized()
	s.speed = SHOT_SPEED
	s.dmg = SHOT_DMG
	s.exclude = [get_rid()]
	get_parent().add_child(s)
	s.global_position = from + to.normalized() * 0.4
