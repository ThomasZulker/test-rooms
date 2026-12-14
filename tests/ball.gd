extends Node
## Headless check for the Morph Ball towed camera, steering, bomb jumps and free look.
var frame := 0
var room: Node
var p
var y0 := 0.0
var h0 := 0.0
var pos0 := Vector3.ZERO
var spawn := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	room = load("res://room3d.tscn").instantiate()
	get_tree().root.add_child.call_deferred(room)

func _bomb(offset: Vector3) -> void:
	var b := Node3D.new()
	b.set_script(preload("res://scripts/bomb3d.gd"))
	b.player = p
	b.fuse = 0.05
	room.add_child(b)
	b.global_position = p.global_position + offset

func _heading() -> float:
	return atan2(-p.velocity.x, -p.velocity.z)

func _stick(x: float, y: float) -> void:
	# y < 0 is up on the stick, like the real axis.
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
	if x > 0: Input.action_press("move_right", x)
	if x < 0: Input.action_press("move_left", -x)
	if y < 0: Input.action_press("move_forward", -y)
	if y > 0: Input.action_press("move_back", y)

func _physics_process(_d: float) -> void:
	frame += 1
	match frame:
		5: p = room.player; spawn = p.global_position; Input.action_press("morph")
		6: Input.action_release("morph")
		40:
			y0 = p.ball_yaw; pos0 = p.global_position
			_stick(0.35, 0)
		130:
			print("GENTLE RIGHT from stop: camera turned ", rad_to_deg(angle_difference(y0, p.ball_yaw)), " deg, moved ", (p.global_position - pos0).length(), " m")
			_stick(0, 0)
		131:
			p.global_position = spawn; p.velocity = Vector3.ZERO; p.ball_yaw = 0.0
			p.ball_cam = spawn + Vector3(0, 0.7, 0) + Vector3(0, 1.5, 4.0)
			_stick(0, -1)
		300: _stick(0, 0)
		302:
			# Back to the spawn point, at rest, for a clean test.
			p.global_position = spawn; p.velocity = Vector3.ZERO; p.ball_yaw = PI
			p.ball_cam = spawn + Vector3(0, 0.7, 0) + Basis(Vector3.UP, p.ball_yaw) * Vector3(0, 1.5, 4.0)
		305: y0 = p.ball_yaw; _stick(0, 1)
		325: h0 = _heading()
		400:
			print("HOLD BACK from stop: camera turned ", rad_to_deg(angle_difference(y0, p.ball_yaw)), " deg (want ~0), ball vs camera ", rad_to_deg(angle_difference(p.ball_yaw, _heading())), " deg (want ~180), heading drift ", rad_to_deg(angle_difference(h0, _heading())))
			_stick(0, 0)
		430: _bomb(Vector3(0, 1.1, 0))
		450: print("BOMB ABOVE: vel.y=", p.velocity.y, " on_floor=", p.is_on_floor())
		460: _bomb(Vector3(0.2, 0.25, 0))
		466: print("BOMB BELOW: vel.y=", p.velocity.y)
		480: Input.action_press("morph")
		481: Input.action_release("morph")
		520: y0 = p.pitch; Input.action_press("free_aim"); _stick(0, 1)
		550:
			print("FREE LOOK stick DOWN: pitch change ", rad_to_deg(p.pitch - y0), " deg (positive = looks up), invert_y=", Controls.invert_y, " morphed=", p.morphed)
			Input.action_release("free_aim"); _stick(0, 0)
		560: print("BALL TEST DONE"); get_tree().quit()
