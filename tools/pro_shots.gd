extends Node
## Screenshots of a room in the real game (new engine), for looking at layouts.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/pro_shots.tscn -- \
##       --out=/tmp/shots --room=lv_nave[:flag,flag] [--art] "x,y,z,yaw_deg,pitch_deg" ...
## Positions are WORLD coordinates of the player's feet; yaw 0 looks toward -z.
## --art keeps the art pass on (default: greybox, as the tests see it).
func _ready() -> void:
	var out := "/tmp/shots"
	var room := ""
	var flags: PackedStringArray = []
	var views: Array[String] = []
	var takes: PackedStringArray = []      # --take=key,key: State.taken keys set before the room is built (e.g. lv_bay:shown)
	ArtDress.enabled = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--room="):
			var parts := a.substr(7).split(":")
			room = parts[0]
			if parts.size() > 1:
				flags = parts[1].split(",")
		elif a.begins_with("--take="):
			takes = a.substr(7).split(",")
		elif a == "--art":
			ArtDress.enabled = true
		else:
			views.append(a)
	SaveGame.path = "user://test_save.json"
	Controls.using_pad = true
	Game.boot = {"room": room}
	var g: Game = load("res://game.tscn").instantiate()
	add_child(g)
	if not flags.is_empty() or not takes.is_empty():
		for f in flags:
			State.flags[f] = true
		for t in takes:
			State.taken[t] = true
		g.world.start(room)
	await get_tree().create_timer(1.0).timeout
	g.player.cutscene = true
	g.hud.visible = false
	DirAccess.make_dir_recursive_absolute(out)
	var i := 0
	for v in views:
		var f := v.split(",")
		var p := Vector3(float(f[0]), float(f[1]), float(f[2]))
		g.player.yaw = deg_to_rad(float(f[3]))
		g.player.pitch = deg_to_rad(float(f[4]))
		for k in 25:
			g.player.global_position = p
			g.player.velocity = Vector3.ZERO
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("shot_%d.png" % i))
		print("SHOT ", i, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()
