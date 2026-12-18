extends Node
## Screenshots of the prologue's scenes as the director plays them.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/pro_scene_shots.tscn -- \
##       --out=/tmp/sc --scene=intro|chapel|boss|escape|orbit|ritual|wake [--art] [--times=1,3,5,8]
## A frame is saved at each of --times (seconds after the scene's trigger).
## "ritual" fires at the fire when the prompt comes up, so late times show the fall.
const Director := preload("res://scripts/prologue/director.gd")
const Boot := preload("res://scripts/prologue/boot.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

func _ready() -> void:
	var out := "/tmp/sc"
	var scene := "intro"
	var times: Array[float] = [1.0, 3.0, 5.0, 8.0]
	ArtDress.enabled = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--times="):
			times.clear()
			for t in a.substr(8).split(","):
				times.append(float(t))
		elif a == "--art":
			ArtDress.enabled = true
	SaveGame.path = "user://test_save.json"
	Controls.using_pad = true
	var setup := {
		"intro": ["lv_bay", {}, P.pt("lv_bay", "bay_start"), PI],
		"chapel": ["lv_chapel", {"lv_bay_open": true, "lv_power": true, "lv_hold_clear": true}, P.SHIP + Vector3(-2.8, 0.1, -76.0), -PI / 2],
		"boss": ["lv_reactor", {"lv_met": true, "lv_taken": true}, P.SHIP + Vector3(0, 0.1, -89.6), 0.0],
		"escape": ["lv_reactor", {"lv_met": true, "lv_taken": true, "lv_boss_dead": true}, P.SHIP + Vector3(10.5, 0.1, -100.0), PI / 2],
		"orbit": ["lv_bay", {"lv_boss_dead": true, "lv_escape": true, "lv_taken": true}, P.pt("lv_bay", "bay_board"), PI],
		"ritual": ["ba_sanctum", {"lv_escape": true}, P.pt("ba_sanctum", "sanctum_balcony") + Vector3(0, 0.1, -1.2), 0.0],
		"wake": ["pro_wake", {"prologue_done": true}, P.pt("pro_wake", "wake_start"), 0.0],
	}
	var s: Array = setup[scene]
	Director.quick = scene != "intro"
	var boot: Dictionary = Boot.boot()
	boot.room = s[0]
	boot.pos = s[2]
	boot.yaw = s[3]
	Game.boot = boot
	var g: Game = load("res://game.tscn").instantiate()
	add_child(g)
	for f: String in s[1]:
		State.flags[f] = true
	if not (s[1] as Dictionary).is_empty():
		g.world.start(s[0])
		g.player.global_position = s[2]
	if scene == "wake":
		for k: String in g.player.powers.keys():
			if not (k in Boot.KEPT):
				g.player.powers[k] = false
	DirAccess.make_dir_recursive_absolute(out)
	var t := 0.0
	var i := 0
	var fired := false
	while i < times.size():
		await get_tree().process_frame
		t += get_process_delta_time()
		if scene == "ritual" and g.director._armed and not fired:
			fired = true
			Input.action_press("fire")
			await get_tree().physics_frame
			await get_tree().physics_frame
			Input.action_release("fire")
		if t >= times[i]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("shot_%d.png" % i))
			print("SHOT %d t=%.1f scene=%s room=%s draws=%d prims=%d" % [i, t, g.director.scene, g.world.current,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
			i += 1
	get_tree().quit()
