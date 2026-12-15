extends Node
## Prologue run-through (cutscenes skipped by holding B): start kit, grapple
## swing across the yard chasm, bomb block, heat corridor with Varia, door to
## the sanctum, ritual, the fall (powers lost), wake in the Landing Hall.
var room: Node
var frame := 0
var step := 0
var wait_until := 0
var dir: Node
var gp: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	load("res://scripts/room3d.gd").start_prologue = true
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _put(p: Vector3) -> void:
	room.player.global_position = p
	room.player.velocity = Vector3.ZERO

func _physics_process(_d: float) -> void:
	frame += 1
	if frame > 12000:
		print("TIMEOUT state=", dir.state if dir else "?"); get_tree().quit()
	if frame < wait_until:
		return
	step += 1
	var w := 1
	var pl = room.player
	match step:
		1:
			for c in room.get_children():
				if c.get("state") != null: dir = c
			print("start: room=", room.current, " powers on=", pl.powers.keys().filter(func(k): return pl.powers[k]))
			Input.action_press("jump"); w = 120      # hold B: skip the intro
		2:
			Input.action_release("jump"); w = 10
		3:
			print("after intro: state=", dir.state, " cutscene=", pl.cutscene)
			gp = StaticBody3D.new()     # the yard has no grapple point now: test one here
			gp.set_script(load("res://scripts/grapple3d.gd"))
			gp.position = Vector3(300, 8, 0)
			room.rooms["pro_yard"].add_child(gp)
			_put(Vector3(300, 3.0, 6.0)); pl.velocity = Vector3(0, 6, -2)
			Input.action_press("lock"); w = 2
		4:
			pl.lock_target = gp; w = 90
		5:
			print("grapple: grappling=", pl.grappling, " len=%.1f pos=%s" % [pl.grapple_len, str(pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
			Input.action_release("lock"); w = 60
		6:
			print("after release: pos=", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " grappling=", pl.grappling)
			room.taken["pro_yard:pro_bomb"] = true
			_put(Vector3(306, 0.2, -30)); w = 90
		7:
			print("heat corridor (varia on): energy=", pl.energy)
			_put(Vector3(306, 0.2, -37)); room.doors["DP1"].hit(1, "pulse"); w = 10
		8: _put(Vector3(306, 0.2, -43)); w = 30
		9:
			print("sanctum: room=", room.current, " state=", dir.state)
			Input.action_press("jump"); w = 200
		10:
			Input.action_release("jump")
			print("after ritual: state=", dir.state)
			pl.recoil = 0.1; w = 1000
		11:
			print("end: state=", dir.state, " room=", room.current, " loaded=", room.rooms.keys(), " energy=", pl.energy)
			print("powers on=", pl.powers.keys().filter(func(k): return pl.powers[k]))
			print("PROLOGUE TEST DONE"); get_tree().quit()
	wait_until = frame + w
