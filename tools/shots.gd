extends Node
## Screenshot tool: starts the art showcase, then saves views to /tmp/shots.
## godot --path . res://tools/shots.tscn -- "x,y,z,yaw_deg,pitch_deg" ...
var game: Node
func _ready() -> void:
	var views := OS.get_cmdline_user_args()
	var out := "/tmp/shots"
	if views[0].begins_with("--out="):      # optional first argument: where the images go
		out = views[0].substr(6)
		views = views.slice(1)
	var g: Node
	if views[0].begins_with("--room="):
		g = load("res://room3d.tscn").instantiate()
		g.current = views[0].substr(7)
		var parts := views[0].substr(7).split(":")
		g.current = parts[0]
		if parts.size() > 1:
			g.flags[parts[1]] = true
		add_child(g)
		views = views.slice(1)
	else:
		game = load("res://showcase.tscn").instantiate()
		add_child(game)
		g = game.get_child(0)
	await get_tree().create_timer(1.0).timeout
	g.player.cutscene = true
	g.hud.visible = false
	DirAccess.make_dir_recursive_absolute(out)
	var i := 0
	for v in views:
		var f := v.split(",")
		if f[0] == "c":   # centre of the room's first space box, dropped to the floor, offset by f[1], f[2]
			var b: AABB = load("res://scripts/rooms3d.gd").info(g.current).space[0]
			var top := b.get_center() + Vector3(float(f[1]), 0.0, float(f[2]))
			var hit: Dictionary = g.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * b.size.y))
			var p: Vector3 = hit.position + Vector3.UP * 0.2 if hit else b.get_center()
			f = PackedStringArray([str(p.x), str(p.y), str(p.z), f[3], f[4]])
		g.player.global_position = Vector3(float(f[0]), float(f[1]), float(f[2]))
		g.player.velocity = Vector3.ZERO
		g.player.yaw = deg_to_rad(float(f[3]))
		g.player.pitch = deg_to_rad(float(f[4]))
		for k in 25:
			g.player.global_position = Vector3(float(f[0]), float(f[1]), float(f[2]))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("shot_%d.png" % i))
		print("SHOT ", i, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()
