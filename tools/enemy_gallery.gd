extends TestBase
## Look at the enemy models: one picture of each kind from two sides, at rest
## or at the height of its tell. Not a test (it needs a real renderer), which
## is why it lives in tools/.
##   pgrep Xvfb || (Xvfb :99 -screen 0 1280x720x24 &)
##   DISPLAY=:99 godot --rendering-driver opengl3 res://tools/enemy_gallery.tscn -- [rest|tell|hurt] [out_dir]
## hurt: the white hit flash (drone, skyray), the frozen look (scuttler,
## warden, lurker) and the bulwark's cracked shell.
## Writes <out_dir>/<mode>_<kind>_a.png (front three-quarter), _b.png (side)
## and <mode>_all.png; out_dir defaults to /tmp/eshots.

const TYPES := ["drone", "scuttler", "skyray", "bulwark", "warden", "lurker", "swarm"]
const HEIGHT := [1.4, 0.45, 1.6, 0.0, 0.0, 0.0, 2.0]       # where each origin is placed
const LOOK_UP := [0.0, 0.0, 0.0, 0.8, 1.0, 0.5, 0.0]       # camera target above the origin

var cam: Camera3D
var out_dir := "/tmp/eshots"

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
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name_])
	print("SHOT ", name_, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func run() -> void:
	if DisplayServer.get_name() == "headless":
		note("the gallery needs a renderer: run it with DISPLAY set and --rendering-driver opengl3 (see the top of tools/enemy_gallery.gd)")
		return
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "rest"
	if args.size() > 1:
		out_dir = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	await start({"room": "ta"}, "res://tests/rooms")
	var root := game.world.room_root("ta")
	game.hud.visible = false
	var made := {}
	put(Vector3(0, 0.1, 9.4))                      # behind every camera
	for i in TYPES.size():
		var e := Ent.make(TYPES[i])
		e.position = Vector3(-7.5 + 2.5 * i, HEIGHT[i], -4)
		root.add_child(e)
		made[TYPES[i]] = e
	await seconds(0.2)
	game.player.cutscene = true
	await frames(3)
	for t in made:
		if t != "swarm" and t != "lurker":
			made[t].model.rotation.y = PI          # face the camera (+z)
	if mode == "tell":
		for t in made:
			var e: Enemy = made[t]
			e.tell(1.0)
		made.lurker.goto(&"emerge")
		made.lurker.global_position = made.lurker._rest
		made.lurker._aim_head(Vector3(0, 0, 1))
		made.lurker._draw_stalk()
		made.skyray._sweep(1.0)
		made.scuttler.model.rotation.x = made.scuttler.REAR_ANGLE
		made.scuttler._pose(Vector3.ZERO, made.scuttler.REAR_ANGLE, 0.0)
		# Two flock members at the end of their tell: swollen, hot, turned to the camera.
		var flock: Enemy = made.swarm
		for i in 2:
			var at: Vector3 = flock._pos[i]
			var fwd := (Vector3(0, -1.0, 8) - at).normalized()
			var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
			flock._mm.set_instance_transform(i, Transform3D(right * 1.6, right.cross(fwd) * 1.6, fwd * -1.6, at))
			flock._mm.set_instance_color(i, flock.HOT)
		made.bulwark._glow(1.0)
		made.drone._ring.rotation = Vector3(0.9, 0.0, 0.5)
	if mode == "hurt":
		# Hit flash, frozen, and the bulwark's cracked shell.
		made.drone.hit_t = 99.0
		made.drone._tint()
		made.skyray.hit_t = 99.0
		made.skyray._tint()
		for t in ["scuttler", "warden"]:
			made[t].frozen_t = 99.0
			made[t]._tint()
		made.bulwark.hp = 3
		made.bulwark._hurt(3, "missile")
		made.lurker.goto(&"emerge")
		made.lurker.global_position = made.lurker._rest
		made.lurker._aim_head(Vector3(0, 0, 1))
		made.lurker._draw_stalk()
		made.lurker.frozen_t = 99.0
		made.lurker._tint()
	for i in TYPES.size():
		for t in made:
			made[t].visible = t == TYPES[i]        # one at a time, so no neighbour is in the picture
		var c := Vector3(-7.5 + 2.5 * i, HEIGHT[i] + LOOK_UP[i], -4)
		var d := 3.2 if TYPES[i] != "swarm" else 6.0
		await shot("%s_%s_a" % [mode, TYPES[i]], c + Vector3(d * 0.5, d * 0.25, d), c)
		await shot("%s_%s_b" % [mode, TYPES[i]], c + Vector3(-d, d * 0.1, d * 0.2), c)
	if mode == "tell":
		# The warden's other tell: the caster arm drawn back for a shove.
		made.swarm.visible = false
		made.warden.visible = true
		made.warden._pose(1.0)
		var c := Vector3(2.5, 1.0, -4)
		await shot("tell_warden_shove_a", c + Vector3(1.6, 0.8, 3.2), c)
		await shot("tell_warden_shove_b", c + Vector3(-3.2, 0.32, 0.64), c)
	for t in made:
		made[t].visible = true
	await shot(mode + "_all", Vector3(0, 2.2, 7.5), Vector3(0, 1, -4))
