extends Node3D
## THURIBLE (Claude proposal): an Iconoclast war construct shaped like a
## giant censer, woken by the chaplains to guard the reactor while their
## charges are set. The tutorial's final exam:
##  phase 1: its shell turns beam fire; shoot out the three glowing vents
##           (lock on, strafe, fire). It throws bolt fans and slams the floor
##           with a fire ring you must JUMP over.
##  phase 2: the shell cracks open; the core takes beam fire, charged shots
##           and missiles hit hardest. Faster, wider fans.
## Placed at the arena centre; it circles the reactor column.

signal died

const R := 9.0           # orbit radius
const H := 5.2           # height above the arena floor
const CORE_HP := 36
const VENT_HP := 5
const SLAM_EVERY := 8.0

var scannable := true
var scan_name := "THURIBLE"
var scan_text := "Iconoclast war construct. A censer the size of a gunship, built to carry the Order's fire to the unbelieving. Its bronze shell turns beam fire. Three vents feed its burner: destroy them and the shell will crack open. Slams the deck to send out a ring of fire: jump it."
var log_cat := "Iconoclast Logs"
var active := false
var phase := 1
var hp := CORE_HP
var ang := 0.0
var t := 0.0
var volley := 2.5
var slam := SLAM_EVERY
var slam_state := 0      # 0 idle, 1 wind-up (sinking), 2 ring out
var slam_t := 0.0
var hit_t := 0.0
var dead := false

var body: StaticBody3D
var shell: Node3D
var core_m: StandardMaterial3D
var shell_m: StandardMaterial3D
var vents: Array = []
var ring: MeshInstance3D
var ring_m: StandardMaterial3D
var ring_r := 0.0
var ring_hit := false
var vel := Vector3.ZERO

class Vent extends StaticBody3D:
	var boss: Node
	var hp := 5
	var m: StandardMaterial3D
	var scannable := false
	var scan_name := "BURNER VENT"
	var scan_text := "Feeds the Thurible's burner. Vulnerable."
	func _ready() -> void:
		add_to_group("lockable")
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.55
		cs.shape = sh
		add_child(cs)
		m = Util.glow(Color(1.0, 0.5, 0.15), 3.0)
		Util.part(self, Vector3.ZERO, Vector3(1, 1, 0.5), m, 0.5)
	func is_lockable() -> bool:
		return hp > 0 and boss.active
	func aim_pos() -> Vector3:
		return global_position
	func hit(d: int, _k: String) -> void:
		if hp <= 0 or not boss.active:
			return
		hp -= d
		m.albedo_color = Color.WHITE
		get_tree().create_timer(0.1).timeout.connect(func(): if is_instance_valid(self): m.albedo_color = Color(1.0, 0.5, 0.15))
		if hp <= 0:
			boss.vent_lost(self)

## The censer body: what you lock on to and scan once the shell is open;
## hits go to the boss (deflected while the vents still burn).
class Core extends StaticBody3D:
	var boss: Node
	var scannable := true
	var scan_name := ""
	var scan_text := ""
	var log_cat := "Iconoclast Logs"
	func _ready() -> void:
		add_to_group("lockable")
		add_to_group("scannable")
	func is_lockable() -> bool:
		if not boss.active:
			return false
		var p := get_tree().get_first_node_in_group("player")
		return boss.phase == 2 or (p != null and p.visor == "scan")
	func aim_pos() -> Vector3:
		return global_position
	func hit(d: int, k: String) -> void:
		boss.core_hit(d, k)

func _ready() -> void:
	var core := Core.new()
	core.boss = self
	core.scan_name = scan_name
	core.scan_text = scan_text
	body = core
	body.collision_layer = 4
	body.collision_mask = 0
	add_child(body)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.6
	cs.shape = sh
	body.add_child(cs)
	shell = Node3D.new()
	body.add_child(shell)
	shell_m = Shrine.bronze().duplicate()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Censer: a lidded bowl with a pierced crown, on chains.
	MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -1.6, 0)), [Vector2(0.0, 0.0), Vector2(0.7, 0.0), Vector2(1.5, 0.6),
		Vector2(1.7, 1.4), Vector2(1.55, 1.75), Vector2(1.2, 2.2), Vector2(0.6, 2.9), Vector2(0.35, 3.3), Vector2(0.0, 3.4)], 14)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = shell_m
	shell.add_child(mi)
	for k in 4:
		var a := k * TAU / 4.0
		Util.part(shell, Vector3(cos(a) * 0.5, 4.0, sin(a) * 0.5), Vector3(0.12, 4.0, 0.12), Props.dark_mat())   # chains up into the dark
	core_m = Util.glow(Color(1.0, 0.3, 0.1), 2.0)
	Util.part(body, Vector3.ZERO, Vector3.ONE, core_m, 1.1)
	for k in 3:
		var v := Vent.new()
		v.boss = self
		v.hp = VENT_HP
		var a := k * TAU / 3.0
		v.position = Vector3(cos(a) * 1.6, 0.05, sin(a) * 1.6)
		shell.add_child(v)
		vents.append(v)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	ring_m = Util.glow(Color(1.0, 0.45, 0.12), 4.0)
	ring.material_override = ring_m
	ring.visible = false
	add_child(ring)
	body.position = Vector3(R, H, 0)

func vent_lost(v: Node) -> void:
	Util.flash(get_parent(), v.global_position, Color(1.0, 0.6, 0.2), 2.5, 0.4)
	v.queue_free()
	vents.erase(v)
	hit_t = 0.3
	if vents.is_empty():
		phase = 2
		volley = 1.5
		Perf.note("boss phase 2")
		shell_m.albedo_color = Color(0.45, 0.25, 0.18)
		core_m.emission_energy_multiplier = 5.0
		var tw := create_tween()
		tw.tween_property(shell, "scale", Vector3(1.15, 0.8, 1.15), 0.4)
		var pl := get_tree().get_first_node_in_group("player")
		if pl and pl.hud:
			pl.hud.message("SHELL BREACHED: CORE EXPOSED")

func core_hit(d: int, kind: String) -> void:
	if phase < 2 or dead or not active:
		Util.flash(get_parent(), body.global_position, Color(0.7, 0.7, 0.7), 0.6, 0.15)   # deflected
		return
	if kind == "missile":
		d = maxi(d, 4)
	hp -= d
	hit_t = 0.12
	if hp <= 0:
		_die()

func _die() -> void:
	dead = true
	active = false
	ring.visible = false
	Perf.note("boss dead")
	for i in 6:
		var off := Vector3(randf_range(-1.5, 1.5), randf_range(-1.0, 1.5), randf_range(-1.5, 1.5))
		Util.flash(get_parent(), body.global_position + off, Color(1.0, 0.55, 0.2), 2.0 + i * 0.5, 0.5)
		await get_tree().create_timer(0.25).timeout
	Util.flash(get_parent(), body.global_position, Color(1.0, 0.8, 0.5), 6.0, 0.8)
	died.emit()
	queue_free()

func _physics_process(delta: float) -> void:
	if dead:
		return
	t += delta
	hit_t -= delta
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var spd := 0.32 if phase == 1 else 0.5
	if slam_state == 0:
		ang += spd * delta
	var y := H + sin(t * 1.3) * 0.4
	if slam_state == 1:
		y = lerpf(H, 2.2, clampf(slam_t / 0.9, 0.0, 1.0))
	body.position = Vector3(cos(ang) * R, y, sin(ang) * R)
	shell.rotation.y += delta * (0.6 if phase == 1 else 1.4)
	core_m.albedo_color = Color.WHITE if hit_t > 0.0 else Color(1.0, 0.3, 0.1)
	if not active or p == null:
		return
	# Volleys of bolts.
	volley -= delta
	if volley <= 0.0 and slam_state == 0:
		volley = 3.0 if phase == 1 else 2.0
		_fan(p, 3 if phase == 1 else 5)
	# Floor slam: sink (tell), then a fire ring runs out along the floor.
	slam -= delta
	if slam <= 0.0 and slam_state == 0:
		slam_state = 1
		slam_t = 0.0
	if slam_state == 1:
		slam_t += delta
		core_m.emission_energy_multiplier = 3.0 + 6.0 * clampf(slam_t / 0.9, 0.0, 1.0)
		if slam_t > 1.1:
			slam_state = 2
			ring_r = 0.5
			ring_hit = false
			ring.visible = true
			ring.position = Vector3(body.position.x, 0.25, body.position.z)
			Util.flash(get_parent(), global_position + ring.position, Color(1.0, 0.5, 0.15), 3.0, 0.4)
	elif slam_state == 2:
		ring_r += 11.0 * delta
		ring.scale = Vector3(ring_r, 1.0, ring_r)
		ring_m.albedo_color.a = clampf(1.4 - ring_r / 22.0, 0.0, 1.0)
		var flat := Vector2(p.global_position.x - global_position.x - ring.position.x, p.global_position.z - global_position.z - ring.position.z)
		if not ring_hit and absf(flat.length() - ring_r) < 0.7 and p.global_position.y < global_position.y + 0.7:
			ring_hit = true
			p.hurt(14, global_position + ring.position)
		if ring_r > 24.0:
			ring.visible = false
			slam_state = 0
			slam = SLAM_EVERY * (1.0 if phase == 1 else 0.75)
			core_m.emission_energy_multiplier = 2.0 if phase == 1 else 5.0
	if Util.touching(p, body.global_position, 1.5):
		p.hurt(15, body.global_position)

func _fan(p: Node3D, n: int) -> void:
	var from := body.global_position
	var to: Vector3 = (p.body_center() - from).normalized()
	for i in n:
		var a := (i - (n - 1) / 2.0) * 0.22
		var s := Node3D.new()
		s.set_script(preload("res://scripts/enemy_shot3d.gd"))
		s.dir = to.rotated(Vector3.UP, a)
		s.speed = 12.0
		s.dmg = 8
		s.exclude = [body.get_rid()]
		get_parent().add_child(s)
		s.global_position = from + s.dir * 2.0
