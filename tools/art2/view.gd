extends Node3D
## Stand-alone viewer for v2 art (no game code).
##   godot --path . --rendering-driver opengl3 res://tools/art2/view.tscn -- [options] "x,y,z,yaw,pitch[,fov]" ...
## Options:
##   --room=NAME            a baked room (assets/art2/rooms)
##   --prop=NAME[@x,y,z[,yaw_deg]]   a prop (assets/art2/props); repeatable
##   --studio               neutral floor + three lights (for props without a room)
##   --out=DIR  --tag=NAME  images are DIR/NAME_<i>.png (default /tmp/view, room or prop name)
##   --fog=DENSITY  --ambient=r,g,b,energy  --bg=r,g,b  --time=SECONDS (run that long before the shots)
##   --script=res://path.gd   attach a script to a Node3D child (custom setups: fx tests, space, visor)
##   --zones=L | --zones=l0,l1,...   level(s) of the room's switched light circuit (default 0: dead)
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var room := ""
	var out := "/tmp/view"
	var tag := ""
	var views: Array[String] = []
	var props: Array[String] = []
	var scripts: Array[String] = []
	var fog := 0.012
	var studio := false
	var wait := 0.5
	var amb := Color(0.3, 0.42, 0.5)
	var amb_e := 0.3
	var bg := Color(0.004, 0.006, 0.012)
	var zones := PackedStringArray()
	for a in args:
		if a.begins_with("--room="):
			room = a.substr(7)
		elif a.begins_with("--prop="):
			props.append(a.substr(7))
		elif a.begins_with("--script="):
			scripts.append(a.substr(9))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--fog="):
			fog = float(a.substr(6))
		elif a.begins_with("--time="):
			wait = float(a.substr(7))
		elif a.begins_with("--ambient="):
			var f := a.substr(10).split(",")
			amb = Color(float(f[0]), float(f[1]), float(f[2]))
			amb_e = float(f[3])
		elif a.begins_with("--bg="):
			var f := a.substr(5).split(",")
			bg = Color(float(f[0]), float(f[1]), float(f[2]))
		elif a.begins_with("--zones="):
			zones = a.substr(8).split(",")
		elif a == "--studio":
			studio = true
		else:
			views.append(a)
	if tag == "":
		tag = room if room != "" else (props[0].get_slice("@", 0) if not props.is_empty() else "view")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb
	env.ambient_light_energy = amb_e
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
	if room != "":
		var art := Art2.load_room(room)
		add_child(art)
		var fx := Fx2.spawn(self, Art2.sidecar(room), room.ends_with("_alarm"))
		for i in zones.size():
			var zi := -1 if zones.size() == 1 else i
			Art2.set_zone(art, zi, float(zones[i]))
			Fx2.set_zone(fx, zi, float(zones[i]))
		if zones.is_empty():
			Fx2.set_zone(fx, -1, 0.0)
	if studio:
		var floor_mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 60)
		floor_mi.mesh = pm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.16, 0.17, 0.19)
		fm.roughness = 0.9
		floor_mi.material_override = fm
		add_child(floor_mi)
		for l in [[Vector3(6, 7, 6), Color(1.0, 0.86, 0.7), 2.2, 26.0], [Vector3(-7, 4, -3), Color(0.55, 0.7, 1.0), 1.4, 24.0], [Vector3(0, 5, -9), Color(1.0, 1.0, 1.0), 0.9, 22.0]]:
			var o := OmniLight3D.new()
			o.position = l[0]
			o.light_color = l[1]
			o.light_energy = l[2]
			o.omni_range = l[3]
			add_child(o)
	for p in props:
		var nm := p.get_slice("@", 0)
		var n := Art2.load_prop(nm)
		if p.contains("@"):
			var f := p.get_slice("@", 1).split(",")
			n.position = Vector3(float(f[0]), float(f[1]), float(f[2]))
			if f.size() > 3:
				n.rotation.y = deg_to_rad(float(f[3]))
		add_child(n)
	for s in scripts:
		var n := Node3D.new()
		n.set_script(load(s))
		add_child(n)
	var cam := Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 8000.0
	add_child(cam)
	cam.make_current()
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().create_timer(wait).timeout
	var i := 0
	for v in views:
		var f := v.split(",")
		cam.position = Vector3(float(f[0]), float(f[1]), float(f[2]))
		cam.rotation = Vector3(deg_to_rad(float(f[4])), deg_to_rad(float(f[3])), 0)
		cam.fov = float(f[5]) if f.size() > 5 else 78.0
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [out, tag, i])
		print("VIEW ", i, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()
