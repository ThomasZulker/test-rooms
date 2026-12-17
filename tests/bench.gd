extends Node
## Graphics benchmark. Visits each room, stands in it and turns a full circle,
## and logs frame time, fps, draw calls and primitives per room, once per
## settings variant. Vsync and the fps cap are off while it runs, so the
## numbers show real headroom above 60 fps, not the 60 fps cap.
## Output: BENCH lines on stdout + user://bench.log (on the handheld:
## ~/.local/share/godot/app_userdata/Test Rooms/bench.log).
##   godot res://tests/bench.tscn [-- --quick] [--rooms=hall,tomb]
##   --quick     only the first variant (the settings as they are)
##   --rooms=    these rooms instead of every room
## Headless it runs (tools/run_tests.sh skips it) but the numbers mean nothing.

const TURN_FRAMES := 180   # frames to turn 360 degrees (measured)
const SETTLE_FRAMES := 30  # at least this many frames, and SETTLE_S seconds, after a room is up
const SETTLE_S := 1.0      # (shader compiles, physics settling, the 0.7 s blend of the room's look)
const READY_S := 20.0      # longest wait for a room and its neighbours to finish building
## Variants: name -> settings (-1 = as it is). Applied to the root viewport and the Environment.
const VARIANTS := [
	{"name": "current", "scale": 1.0, "msaa": -1, "glow": -1, "fog": -1},
	{"name": "msaa_off", "scale": 1.0, "msaa": 0, "glow": -1, "fog": -1},
	{"name": "glow_off", "scale": 1.0, "msaa": -1, "glow": 0, "fog": -1},
	{"name": "scale_075", "scale": 0.75, "msaa": -1, "glow": -1, "fog": -1},
	{"name": "lean", "scale": 0.75, "msaa": 0, "glow": 0, "fog": -1},
]

var game: Game
var log_f: FileAccess
var env: Environment
var base := {}
var rows := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	SaveGame.path = "user://bench_save.json"   # a save station under the spot must not touch the real save
	var variants: Array = VARIANTS
	var rooms: Array = []
	for a in OS.get_cmdline_user_args():
		if a == "--quick":
			variants = [VARIANTS[0]]
		elif a.begins_with("--rooms="):
			rooms = Array(a.substr(8).split(",", false))
	RoomDB.ensure()
	if rooms.is_empty():
		rooms = RoomDB.rooms.keys()
		rooms.sort()
	var known := rooms.filter(func(id): return RoomDB.has(id))
	log_f = FileAccess.open("user://bench.log", FileAccess.WRITE)
	_out("# Test Rooms benchmark %s" % Time.get_datetime_string_from_system())
	for id in rooms:
		if not known.has(id):
			_out("# no room '%s': skipped" % id)
	if known.is_empty():
		_out("BENCH DONE: 0 rows")
		get_tree().quit(1)
		return
	Game.boot = {"room": known[0]}
	game = load("res://game.tscn").instantiate()
	add_child(game)
	game.hud.visible = false
	game.player.cutscene = true
	env = game.world.env
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	base = {"msaa": vp.msaa_3d, "glow": env.glow_enabled, "fog": env.fog_enabled}
	_out("# GPU: %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	_out("# window %s  render %s  msaa_3d=%d  glow=%s fog=%s" % [DisplayServer.window_get_size(), vp.get_visible_rect().size, vp.msaa_3d, base.glow, base.fog])
	_out("# columns: variant room | avg_fps p95_ms worst_ms | cpu_ms gpu_ms | draws_max prims_max | objects_max")
	await _frames(10)
	for v: Dictionary in variants:
		for id: String in known:
			await _measure(v, id)
	_apply(VARIANTS[0])
	SaveGame.erase()
	_out("BENCH DONE: %d rows" % rows)
	get_tree().quit()

func _out(s: String) -> void:
	print(s)
	if log_f:
		log_f.store_line(s)
		log_f.flush()

func _apply(v: Dictionary) -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = v.scale
	vp.msaa_3d = base.msaa if v.msaa < 0 else v.msaa
	env.glow_enabled = base.glow if v.glow < 0 else v.glow == 1
	env.fog_enabled = base.fog if v.fog < 0 else v.fog == 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## A standing spot in the room: meta "bench" if the room names one, else its
## start point, else the middle of its first bounds box dropped onto the floor.
func _spot(id: String) -> Vector3:
	var meta := RoomDB.meta(id)
	if meta.has("bench"):
		return meta.bench
	if meta.get("spawn", {}).has("pos"):
		return meta.spawn.pos
	var b: AABB = meta.bounds[0]
	var top := b.get_center() + Vector3(0, b.size.y * 0.5 - 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * b.size.y)
	var hit: Dictionary = game.world.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position + Vector3.UP * 0.2) if hit else b.get_center()

func _hold(p: Vector3, yaw: float) -> void:
	game.player.global_position = p
	game.player.velocity = Vector3.ZERO
	game.player.yaw = yaw
	game.player.pitch = 0.0

func _measure(v: Dictionary, id: String) -> void:
	var w := game.world
	_apply(VARIANTS[0])
	# Drop every room and start in this one; wait for it and its neighbours, so
	# no background building lands in the measurement.
	var p: Vector3 = RoomDB.meta(id).get("spawn", {}).get("pos", RoomDB.meta(id).bounds[0].get_center())
	_hold(p, 0.0)
	w.start(id)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < READY_S * 1000.0:
		await get_tree().physics_frame
		if w.is_ready(id) and RoomDB.neighbours(id).all(func(n): return w.is_ready(n)):
			break
	p = _spot(id)
	t0 = Time.get_ticks_msec()
	var n := 0
	while n < SETTLE_FRAMES or Time.get_ticks_msec() - t0 < SETTLE_S * 1000.0:
		_hold(p, 0.0)
		await get_tree().process_frame
		n += 1
	_apply(v)
	await _frames(3)
	var rid := get_viewport().get_viewport_rid()
	var times: Array[float] = []
	var spikes: Array[String] = []
	var draws := 0
	var prims := 0
	var objs := 0
	var cpu := 0.0
	var gpu := 0.0
	var last := Time.get_ticks_usec()
	for i in TURN_FRAMES:
		_hold(p, TAU * i / TURN_FRAMES)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ft := (now - last) / 1000.0
		times.append(ft)
		if i > 0 and ft > 40.0 and ft > 3.0 * times[0] and spikes.size() < 4:
			spikes.append("%.0fms@%ddeg[%s]" % [ft, i * 360 / TURN_FRAMES, ",".join(Perf.last_notes + Perf.notes)])
		last = now
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		objs = maxi(objs, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	var avg := maxf(total / times.size(), 0.0001)
	rows += 1
	_out("BENCH %-9s %-10s | %6.1f %6.1f %6.1f | %5.2f %5.2f | %4d %7d | %4d" % [v.name, id, 1000.0 / avg,
		times[int(times.size() * 0.95)], times[-1], cpu / TURN_FRAMES, gpu / TURN_FRAMES, draws, prims, objs]
		+ ("  spikes: " + " ".join(spikes) if not spikes.is_empty() else ""))
