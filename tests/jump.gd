extends Node3D
## Headless check of the standing jump: apex height, time to apex, air time.
## Prime 1 reference (60 fps, speedrun wiki numbers): ~3.3 u apex at ~0.57 s, ~1.1 s in the air.
var frame := 0
var p
var t0 := -1
var y0 := 0.0
var apex := 0.0
var apex_f := 0
var left := false
var hold_until := 31   # 1 frame = tap; second run holds 30 frames
var run := 0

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

func _physics_process(_d: float) -> void:
	frame += 1
	var hz := Engine.physics_ticks_per_second
	if frame == 30:
		y0 = p.global_position.y
		Input.action_press("jump")
		t0 = frame
	if frame == hold_until:
		Input.action_release("jump")
	if t0 > 0 and frame > t0:
		var h: float = p.global_position.y - y0
		if h > apex:
			apex = h
			apex_f = frame - t0
		if h > 0.05:
			left = true
		if left and p.is_on_floor():
			print("JUMP (%s): apex %.2f m at %.2f s, air time %.2f s" % ["tap" if run == 0 else "hold", apex, apex_f / float(hz), (frame - t0) / float(hz)])
			run += 1
			if run == 2:
				print("JUMP TEST DONE")
				get_tree().quit()
			frame = 0; t0 = -1; apex = 0.0; left = false; hold_until = 60
	if frame > 900:
		print("JUMP TEST TIMEOUT")
		get_tree().quit()
