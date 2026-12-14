extends Node
## Headless check of the Scan Visor and the Chasm power panel, plus RT keeping
## jump momentum in mid-air.
var room: Node
var frame := 0
var step := 0
var wait_until := 0
var mv: Node3D
var mv_x := 0.0
var shots := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _press(a: String) -> void:
	Input.action_press(a)

func _rel(a: String) -> void:
	Input.action_release(a)

func _count_shots() -> int:
	var n := 0
	for c in room.world.get_children():
		if c.get_script() == preload("res://scripts/projectile3d.gd"):
			n += 1
	return n

func _physics_process(_d: float) -> void:
	frame += 1
	if frame < wait_until:
		return
	step += 1
	var w := 1
	var p = room.player
	match step:
		1:
			# Momentum: run forward, jump, hold RT in the air.
			p.global_position = Vector3(0, 0.1, 18)
			p.yaw = 0.0
			_press("move_forward"); w = 40
		2: _press("jump"); w = 4
		3: _press("free_aim"); w = 12
		4:
			print("RT mid-air: horizontal speed %.1f m/s (want ~7, not 0), on_floor=%s" % [Vector2(p.velocity.x, p.velocity.z).length(), p.is_on_floor()])
			_rel("jump"); w = 60
		5:
			print("RT on the ground: horizontal speed %.1f m/s (want ~0)" % Vector2(p.velocity.x, p.velocity.z).length())
			_rel("free_aim"); _rel("move_forward")
			# Go to the Chasm entry ledge, facing the panel.
			room.load_room("chasm")
			p.global_position = Vector3(-37, 21.1, -31)
			p.yaw = 0.0   # facing -z (the panel is at z -34.8)
			p.pitch = 0.0
			for c in room.rooms["chasm"].get_children():
				if c is AnimatableBody3D and c.a.y == c.b.y:
					mv = c
			w = 30
		6:
			mv_x = mv.global_position.x
			print("before scan: movers powered=%s" % mv.powered)
			_press("visor_scan"); w = 2
		7: _rel("visor_scan"); print("visor=", p.visor); _press("fire"); w = 2
		8:
			_rel("fire")
			print("A in scan visor: visor=%s shots=%d (A leaves the scan visor, no shot)" % [p.visor, _count_shots()])
			_press("visor_scan"); w = 2
		9: _rel("visor_scan"); _press("lock"); w = 20
		10: print("LT held: target=%s progress=%.2f" % [p.lock_target.scan_name if p.lock_target else "none", p.scan_progress()]); w = 60
		11:
			print("after 1.3 s: paused=%s scan_open=%s title=%s" % [get_tree().paused, room.scan_open, room.hud.scan_title])
			print("movers powered=%s  taken=%s" % [mv.powered, room.taken.keys()])
			_rel("lock"); w = 2
		12:
			print("LT released: paused=%s scan_open=%s visor=%s (want false false scan)" % [get_tree().paused, room.scan_open, p.visor]); w = 120
		13:
			print("mover moved %.2f m in 2 s after power-on" % absf(mv.global_position.x - mv_x))
			print("SCAN TEST DONE"); get_tree().quit()
	wait_until = frame + w
