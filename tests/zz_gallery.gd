extends TestBase
## TEMP: screenshots of the generated enemy looks (deleted before commit).

var cam: Camera3D

func shot(name_: String, pos: Vector3, target: Vector3) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 50
		add_child(cam)
		cam.make_current()
	cam.global_position = pos
	cam.look_at(target)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/eshots/%s.png" % name_)
	print("SHOT ", name_, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func run() -> void:
	await start({"room": "ta"}, "res://tests/rooms")
	var root := game.world.room_root("ta")
	game.hud.visible = false
	var types := ["drone", "scuttler", "skyray", "bulwark", "warden", "lurker", "swarm"]
	var ys := [1.4, 0.45, 1.6, 0.0, 0.0, 0.0, 2.0]
	var made := {}
	put(Vector3(0, 0.1, 30))
	for i in types.size():
		var e := Ent.make(types[i])
		e.position = Vector3(-7.5 + 2.5 * i, ys[i], -4)
		root.add_child(e)
		made[types[i]] = e
	await seconds(0.2)
	game.player.cutscene = true
	await frames(3)
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "rest"
	for t in made:
		if t != "swarm" and t != "lurker":
			made[t].model.rotation.y = PI
	if mode == "tell":
		for t in made:
			var e: Enemy = made[t]
			e.tell(1.0)
		made.lurker.goto(&"emerge")
		made.lurker.global_position = made.lurker._rest
		made.lurker._aim_head(Vector3(0, 0, 1))
		made.lurker._draw_stalk()
		made.skyray._sweep(1.0)
		made.scuttler.model.rotation.x = 0.45
		made.warden._pose(1.0)
		made.bulwark._glow(1.0)
		made.bulwark._head.rotation.y = PI
	for i in types.size():
		var c := Vector3(-7.5 + 2.5 * i, ys[i] + [0.0, 0.0, 0.0, 0.8, 1.0, 0.5, 0.0][i], -4)
		var d := 3.2 if types[i] != "swarm" else 6.0
		await shot("%s_%s_a" % [mode, types[i]], c + Vector3(d * 0.5, d * 0.25, d), c)
		await shot("%s_%s_b" % [mode, types[i]], c + Vector3(-d, d * 0.1, d * 0.2), c)
	await shot(mode + "_all", Vector3(0, 2.0, 5), Vector3(0, 1, -4))
