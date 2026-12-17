extends Node
## Screenshot tool: renders PNGs of a room from given views. Needs the real
## renderer (on a machine without a screen: Xvfb and --rendering-driver opengl3).
##   godot res://tools/shots.tscn -- --room=<id>[:flag] --views="c,dx,dz,yaw,pitch;x,y,z,yaw,pitch" --out=<dir>
## A view is "x,y,z,yaw_deg,pitch_deg" (where the feet stand), or "c,dx,dz,yaw_deg,pitch_deg":
## the middle of the room's first bounds box, moved by dx, dz and dropped onto
## the floor. `:flag` sets a story flag first (a room variant). Defaults: the
## hall, one view from its start point, /tmp/shots. Files: <dir>/<room>_<n>.png.

func _ready() -> void:
	var room := "hall"
	var flag := ""
	var views: Array = []
	var out := "/tmp/shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			var parts := a.substr(7).split(":")
			room = parts[0]
			flag = parts[1] if parts.size() > 1 else ""
		elif a.begins_with("--views="):
			views = Array(a.substr(8).split(";", false))
		elif a.begins_with("--out="):
			out = a.substr(6)
	if DisplayServer.get_name() == "headless":
		printerr("shots: this needs the real renderer, not --headless")
		get_tree().quit(2)
		return
	if not RoomDB.has(room):
		printerr("shots: no room '%s'" % room)
		get_tree().quit(2)
		return
	SaveGame.path = "user://shots_save.json"
	Game.boot = {"room": room}
	var g: Game = load("res://game.tscn").instantiate()
	add_child(g)
	if flag != "":
		State.set_flag(flag)
		g.world.start(room)
	g.player.cutscene = true
	g.hud.visible = false
	await get_tree().create_timer(1.0).timeout
	DirAccess.make_dir_recursive_absolute(out)
	if views.is_empty():
		var sp: Vector3 = g.player.global_position
		views = ["%f,%f,%f,%f,0" % [sp.x, sp.y, sp.z, rad_to_deg(g.player.yaw)]]
	var made := 0
	for i in views.size():
		var f: PackedStringArray = views[i].split(",")
		if f.size() < 5:
			printerr("shots: view '%s' needs 5 numbers" % views[i])
			continue
		var p := Vector3(float(f[0]), float(f[1]), float(f[2]))
		if f[0] == "c":
			var b: AABB = RoomDB.meta(room).bounds[0]
			var top := b.get_center() + Vector3(float(f[1]), b.size.y * 0.5 - 0.5, float(f[2]))
			var hit: Dictionary = g.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * b.size.y))
			p = hit.position + Vector3.UP * 0.1 if hit else b.get_center()
		for k in 25:
			g.player.global_position = p
			g.player.velocity = Vector3.ZERO
			g.player.yaw = deg_to_rad(float(f[3]))
			g.player.pitch = deg_to_rad(float(f[4]))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := out.path_join("%s_%d.png" % [room, i])
		img.save_png(path)
		made += 1
		print("SHOT %s  at %s  draws=%d prims=%d" % [path, str(p.snapped(Vector3.ONE * 0.01)), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	SaveGame.erase()
	get_tree().quit(0 if made == views.size() else 1)
