extends Node3D
## Headless check of v16: scan visor on D-pad left, scannable switch,
## circle-strafe radius, and the three new enemies.
var frame := 0
var step := 0
var wait_until := 0
var p
var e: Node3D
var e2: Node3D
var rmin := INF
var rmax := 0.0
var d0 := 0.0
var e0 := 0
var states := {}

func _ready() -> void:
	Controls.using_pad = true
	_floor(Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	p = CharacterBody3D.new()
	p.set_script(preload("res://scripts/player3d.gd"))
	p.position = Vector3(0, 0.1, 0)
	add_child(p)

func _floor(c: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = s
	cs.shape = bx
	b.add_child(cs)
	b.position = c
	add_child(b)

func _drone(c: Vector3, scan := true) -> Node3D:
	var d := StaticBody3D.new()
	d.set_script(preload("res://scripts/target3d.gd"))
	d.center = c
	d.position = c
	d.bob = 0.0
	d.scannable = scan
	add_child(d)
	return d

func _hdist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _physics_process(_d: float) -> void:
	frame += 1
	if step >= 3 and step <= 4 and e and is_instance_valid(e):
		var r := _hdist(p.global_position, e.global_position)
		rmin = minf(rmin, r)
		rmax = maxf(rmax, r)
	if step == 10 and e and is_instance_valid(e):
		states[e.state] = true
	if frame < wait_until:
		return
	step += 1
	var w := 1
	match step:
		1:
			var left := false
			for ev in InputMap.action_get_events("visor_scan"):
				if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_DPAD_LEFT:
					left = true
			print("scan visor on D-pad left: %s" % left)
			e = _drone(Vector3(0, 1.5, -6), true)
			e2 = _drone(Vector3(3, 1.5, -6), false)
			w = 5
		2:
			var g: Array = get_tree().get_nodes_in_group("scannable")
			print("scannable switch: on -> in scan list %s, off -> in scan list %s (want true false); off still lockable %s" % [g.has(e), g.has(e2), get_tree().get_nodes_in_group("lockable").has(e2)])
			e.queue_free(); e2.queue_free()
			# Circle strafe around a still drone 8 m away.
			p.global_position = Vector3(0, 0.1, 0)
			p.yaw = 0.0
			e = _drone(Vector3(0, 1.5, -8))
			e.max_hp = 999; e.hp = 999
			w = 5
		3:
			Input.action_press("lock"); w = 10
		4:
			print("locked on: %s" % (p.lock_target == e))
			rmin = INF; rmax = 0.0
			Input.action_press("move_right"); w = 240
		5:
			Input.action_release("move_right"); Input.action_release("lock")
			print("circle strafe 4 s: distance %.2f..%.2f m (started 8.0; want it to stay close)" % [rmin, rmax])
			e.queue_free()
			# Crawler: on the floor 7 m ahead, patrolling sideways; should chase.
			p.global_position = Vector3(0, 0.1, 0); p.velocity = Vector3.ZERO
			p.energy = 99
			e = CharacterBody3D.new()
			e.set_script(preload("res://scripts/crawler3d.gd"))
			e.home = Vector3(0, 0.5, -7)
			add_child(e)
			w = 20
		6:
			d0 = _hdist(e.global_position, p.global_position)
			w = 60
		7:
			print("crawler chase: %.1f m -> %.1f m away after 1 s; player energy %d" % [d0, _hdist(e.global_position, p.global_position), p.energy])
			w = 60
		8:
			print("crawler contact: player energy %d (want < 99)" % p.energy)
			e.queue_free()
			# Crawler on a 4x4 block 1 m high with a long patrol: must not walk off.
			p.global_position = Vector3(60, 0.1, 0)
			_floor(Vector3(40, 0.5, 0), Vector3(4, 1, 4))
			e = CharacterBody3D.new()
			e.set_script(preload("res://scripts/crawler3d.gd"))
			e.home = Vector3(40, 1.5, 0)
			e.patrol_dist = 10.0
			add_child(e)
			w = 300
		9:
			print("crawler on ledge after 5 s: y %.2f, x %.2f (want y ~1.4, x within 38..42)" % [e.global_position.y, e.global_position.x])
			print("crawler hit by beam x4 then missile: ", "")
			for i in 4:
				e.hit(1, "pulse")
			print("  hp after 4 beam hits: %d" % e.hp)
			e.hit(3, "missile")
			w = 2
		10:
			print("  crawler gone after missile: %s" % (not is_instance_valid(e)))
			# Swooper roosting 8 m away, 4 m up; player stands still.
			p.global_position = Vector3(0, 0.1, 0); p.velocity = Vector3.ZERO
			p.energy = 99
			p.hurt_t = 0.0
			e = StaticBody3D.new()
			e.set_script(preload("res://scripts/swooper3d.gd"))
			e.home = Vector3(0, 4, -8)
			add_child(e)
			states = {}
			w = 240
		11:
			print("swooper states seen: %s; player energy %d; exploded (gone) %s (want windup+dive, < 99, true)" % [states.keys(), p.energy, not is_instance_valid(e)])
			if is_instance_valid(e):
				e.queue_free()
			# Turret 10 m away.
			p.global_position = Vector3(0, 0.1, 0); p.velocity = Vector3.ZERO
			p.energy = 99
			p.hurt_t = 0.0
			e = StaticBody3D.new()
			e.set_script(preload("res://scripts/turret3d.gd"))
			e.position = Vector3(0, 0, -10)
			add_child(e)
			w = 240
		12:
			print("turret after 4 s: player energy %d (want < 99)" % p.energy)
			for i in 5:
				e.hit(4, "ember")
			print("turret hp after 5 charged beam hits: %d (want 6, beams deflected)" % e.hp)
			e.hit(3, "missile")
			print("turret hp after 1 missile: %d" % e.hp)
			e.hit(3, "missile")
			w = 2
		13:
			print("turret gone after 2 missiles: %s" % (not is_instance_valid(e)))
			print("COMBAT TEST DONE")
			get_tree().quit()
	wait_until = frame + w
