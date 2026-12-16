extends Node
## Graphics benchmark. Visits every room, stands in it and turns a full circle,
## and logs frame time, fps, draw calls and triangles per room, once per
## settings variant. Vsync and the fps cap are off while it runs, so the
## numbers show real headroom above 60 fps, not the 60 fps cap.
## Output: stdout + user://bench.log (on the Flip:
## ~/.local/share/godot/app_userdata/Test Rooms/bench.log).
## Run from the menu ("Benchmark") or: godot --path . res://tests/bench.tscn
## (add "-- --quick" to measure only the current settings).

var ROOMS := ["hall", "passage", "shaft", "chasm", "descent", "tomb", "lift_b", "pro_yard", "pro_ritual", "sunward"]
const TURN_FRAMES := 180   # frames to turn 360 degrees (measured)
const SETTLE_FRAMES := 30  # frames after loading a room before measuring (shader compiles, physics settle)
## Variants: name -> settings. Applied to the root viewport and the Environment.
const VARIANTS := [
	{"name": "current", "scale": 1.0, "msaa": -1, "glow": -1, "fog": -1},
	{"name": "msaa_off", "scale": 1.0, "msaa": 0, "glow": -1, "fog": -1},
	{"name": "glow_off", "scale": 1.0, "msaa": -1, "glow": 0, "fog": -1},
	{"name": "scale_075", "scale": 0.75, "msaa": -1, "glow": -1, "fog": -1},
	{"name": "lean", "scale": 0.75, "msaa": 0, "glow": 0, "fog": -1},
]

const Rooms := preload("res://scripts/rooms3d.gd")
var game: Node
var log_f: FileAccess
var lines: Array[String] = []
var env: Environment
var base := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game = load("res://room3d.tscn").instantiate()
	add_child(game)
	game.hud.visible = false
	game.player.cutscene = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for c in game.world.get_children():
		if c is WorldEnvironment:
			env = c.environment
	var vp := get_viewport()
	base = {"msaa": vp.msaa_3d, "glow": env.glow_enabled if env else false, "fog": env.fog_enabled if env else false}
	log_f = FileAccess.open("user://bench.log", FileAccess.WRITE)
	_out("# Test Rooms benchmark %s" % Time.get_datetime_string_from_system())
	_out("# GPU: %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	_out("# window %s  render %s  msaa_3d=%d  glow=%s fog=%s" % [DisplayServer.window_get_size(), vp.get_visible_rect().size, vp.msaa_3d, base.glow, base.fog])
	_out("# columns: variant room | avg_fps p95_ms worst_ms | cpu_ms gpu_ms | draws_max prims_max | objects_max")
	_run()

func _out(s: String) -> void:
	print(s)
	if log_f:
		log_f.store_line(s)
		log_f.flush()

func _apply(v: Dictionary) -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = v.scale
	vp.msaa_3d = base.msaa if v.msaa < 0 else v.msaa
	if env:
		env.glow_enabled = base.glow if v.glow < 0 else v.glow == 1
		env.fog_enabled = base.fog if v.fog < 0 else v.fog == 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## A standing spot in the room: the middle of its first space box, dropped onto the floor.
func _spot(id: String) -> Vector3:
	var info: Dictionary = Rooms.info(id)
	if info.has("bench"):
		return info.bench
	var b: AABB = info.space[0]
	var top := b.get_center() + Vector3(0, b.size.y * 0.5 - 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * b.size.y)
	var hit: Dictionary = game.world.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position + Vector3.UP * 0.2) if hit else b.get_center()

func _run() -> void:
	await _frames(10)
	var variants: Array = VARIANTS
	var args := OS.get_cmdline_user_args()
	if "--quick" in args:
		variants = [VARIANTS[0]]
	for a in args:
		if a.begins_with("--rooms="):
			ROOMS = Array(a.substr(8).split(","))
	var rooms: Array = []
	for id in ROOMS:
		if not Rooms.info(id).is_empty():
			rooms.append(id)
	for v in variants:
		_apply(v)
		for id in rooms:
			for r in game.rooms.keys():
				game.unload_room(r)
			await _frames(2)
			game.current = id
			game.load_room(id)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var p: Vector3 = _spot(id)
			game.player.global_position = p
			game.player.velocity = Vector3.ZERO
			await _frames(SETTLE_FRAMES)
			var times: Array[float] = []
			var spikes: Array[String] = []
			var draws := 0
			var prims := 0
			var objs := 0
			var cpu := 0.0
			var gpu := 0.0
			var last := Time.get_ticks_usec()
			for i in TURN_FRAMES:
				game.player.yaw = TAU * i / TURN_FRAMES
				game.player.global_position = p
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
				var rid := get_viewport().get_viewport_rid()
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			times.sort()
			var total := 0.0
			for t in times:
				total += t
			var avg := total / times.size()
			_out("%-9s %-10s | %5.1f %6.1f %6.1f | %5.2f %5.2f | %4d %7d | %4d" % [v.name, id, 1000.0 / avg,
				times[int(times.size() * 0.95)], times[-1], cpu / TURN_FRAMES, gpu / TURN_FRAMES, draws, prims, objs] + ("  spikes: " + " ".join(spikes) if spikes else ""))
	_out("BENCH DONE")
	get_tree().quit()
