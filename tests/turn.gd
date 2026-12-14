extends Node3D
## Headless check on a big empty floor: does holding a side direction keep the
## Morph Ball turning, and does holding back keep it coming toward the camera?
var frame := 0
var p
var h0 := 0.0
var total := 0.0
var last := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(400, 1, 400)
	cs.shape = bx
	floor.add_child(cs)
	floor.position.y = -0.5
	add_child(floor)
	p = CharacterBody3D.new()
	p.set_script(preload("res://scripts/player3d.gd"))
	p.position = Vector3(0, 0.1, 0)
	add_child(p)

func _heading() -> float:
	return atan2(-p.velocity.x, -p.velocity.z)

func _stick(x: float, y: float) -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
	if x > 0: Input.action_press("move_right", x)
	if x < 0: Input.action_press("move_left", -x)
	if y < 0: Input.action_press("move_forward", -y)
	if y > 0: Input.action_press("move_back", y)

func _physics_process(_d: float) -> void:
	frame += 1
	if frame > 100 and frame <= 400:
		total += angle_difference(last, _heading())
		last = _heading()
	match frame:
		5: Input.action_press("morph")
		6: Input.action_release("morph")
		10: _stick(0, -1)
		100: last = _heading(); _stick(-1, 0)
		160: print("FULL LEFT while rolling, 1 s: turned ", rad_to_deg(total), " deg"); total = 0.0
		280: print("FULL LEFT, next 2 s: turned ", rad_to_deg(total), " deg (want still turning)"); total = 0.0; _stick(-0.7, -0.7)
		400: print("DIAG up-left, 2 s: turned ", rad_to_deg(total), " deg (want still turning)"); _stick(0, 0)
		460:
			p.velocity = Vector3.ZERO
			h0 = p.ball_yaw
			_stick(0, 1)
		580:
			print("HOLD BACK from rest 2 s: camera turned ", rad_to_deg(angle_difference(h0, p.ball_yaw)), " deg (want ~0), ball vs camera ", rad_to_deg(angle_difference(p.ball_yaw, _heading())), " deg (want ~180)")
			_stick(0, 0)
		590: print("TURN TEST DONE"); get_tree().quit()
