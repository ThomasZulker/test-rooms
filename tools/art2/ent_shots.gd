extends Node
## Pictures of the game's scripted objects wearing their models (ArtEnts), in
## the real game, and of what happens when one breaks.
##   godot --path . --rendering-driver opengl3 res://tools/art2/ent_shots.tscn -- \
##       --out=/tmp/ents --room=lv_hold[:flag,flag] [--hit=crate|breakable] "x,y,z,yaw_deg,pitch_deg" ...
## Each view is shot once. With --hit, after the LAST view the nearest object of
## that kind in front of the camera is broken (crate: any shot; breakable: its
## own weapon) and three more pictures follow, 0.1 s, 0.3 s and 1.2 s later.
func _ready() -> void:
	var out := "/tmp/ents"
	var room := ""
	var hit := ""
	var flags: PackedStringArray = []
	var views: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--room="):
			var parts := a.substr(7).split(":")
			room = parts[0]
			if parts.size() > 1:
				flags = parts[1].split(",")
		elif a.begins_with("--hit="):
			hit = a.substr(6)
		else:
			views.append(a)
	SaveGame.path = "user://test_save.json"
	Controls.using_pad = true
	Game.boot = {"room": room}
	var g: Game = load("res://game.tscn").instantiate()
	add_child(g)
	if not flags.is_empty():
		for f in flags:
			State.flags[f] = true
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
		await _shot(out, i)
		i += 1
	if hit != "":
		var cam: Camera3D = g.player.cam
		var best: Node3D = null
		var bd := 1e9
		var want := "res://engine/entities/%s.gd" % hit
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			var s: Script = n.get_script()
			if s == null or s.resource_path != want or not (n as Node3D).is_visible_in_tree():
				continue
			var to: Vector3 = (n as Node3D).global_position - cam.global_position
			if to.normalized().dot(-cam.global_transform.basis.z) < 0.7:
				continue
			if to.length() < bd:
				bd = to.length()
				best = n
		if best == null:
			print("HIT nothing found")
		else:
			print("HIT ", best.name, " art=", best.get_meta("art_ent", "none"), " at ", best.global_position)
			var kind: String = str(best.get("need")) if hit == "breakable" else "pulse"
			best.call("hit", 10, kind)
			var p0: Vector3 = g.player.global_position
			for t: float in [0.1, 0.2, 0.9]:
				var until := Time.get_ticks_msec() + int(t * 1000.0)
				while Time.get_ticks_msec() < until:
					g.player.global_position = p0
					g.player.velocity = Vector3.ZERO
					await get_tree().process_frame
				await _shot(out, i)
				i += 1
	get_tree().quit()

func _shot(out: String, i: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("shot_%d.png" % i))
	print("SHOT ", i, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
