extends Node3D
## Stand-alone viewer for v2 art rooms (no game code).
## godot --path . res://tools/art2/view.tscn -- --room=proof [--variant=alarm] [--out=/tmp/v] "x,y,z,yaw,pitch[,fov]" ...
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var room := "proof"
	var variant := ""
	var out := "/tmp/view"
	var views: Array[String] = []
	var fog := 0.012
	for a in args:
		if a.begins_with("--room="):
			room = a.substr(7)
		elif a.begins_with("--variant="):
			variant = a.substr(10)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--fog="):
			fog = float(a.substr(6))
		else:
			views.append(a)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.006, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.42, 0.5)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = fog > 0.0
	env.fog_light_color = Color(0.05, 0.09, 0.13)
	env.fog_density = fog
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var art := Art2.load_room(room, variant)
	add_child(art)
	var side := Art2.sidecar(room)
	for fx in side.get("fx", []):
		if fx.kind == "lamp":
			var l := OmniLight3D.new()
			l.position = Vector3(fx.pos[0], fx.pos[1], fx.pos[2])
			l.light_color = Color(fx.color[0], fx.color[1], fx.color[2])
			l.light_energy = fx.energy
			l.omni_range = fx.range
			l.light_cull_mask = 1     # dynamic things only; the room is baked
			add_child(l)
	var cam := Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 400.0
	add_child(cam)
	cam.make_current()
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().create_timer(0.5).timeout
	var i := 0
	for v in views:
		var f := v.split(",")
		cam.position = Vector3(float(f[0]), float(f[1]), float(f[2]))
		cam.rotation = Vector3(deg_to_rad(float(f[4])), deg_to_rad(float(f[3])), 0)
		if f.size() > 5:
			cam.fov = float(f[5])
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [out, room, i])
		print("VIEW ", i, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()
