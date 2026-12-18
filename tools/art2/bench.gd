extends Node3D
## Frame-rate benchmark for v2 art rooms. Needs no game code: it loads the baked room,
## its effects, the space vista and the ship props, then stands at a few eye points and
## turns once round at each, with vsync off.
##
##   godot --path . res://tools/art2/bench.tscn -- [--rooms=lv_bay,lv_bay_alarm] [--quick]
##
## For every room and variant it prints (and appends to user://bench_art2.log):
##   BENCH room variant  avg_fps  p95_ms  worst_ms  draws  prims
## Variants: base (MSAA 2x, glow, full scale), msaa_off, scale_075, glow_off, fx_off.

const POINTS := {
	"lv_bay": [Vector3(-400, 1.7, 31.3), Vector3(-400, 1.7, 8.0), Vector3(-392, -3.4, 22.0), Vector3(-400, 1.7, 16.0)],
}
const PROPS := {
	"lv_bay": [["gunship", Vector3(-400, 0, 26), 0.0], ["order_courier", Vector3(-407.2, 7.3, 28.5), 0.12], ["door_cr", Vector3(-400, 0, 0), 0.0]],
}
const VARIANTS := ["base", "msaa_off", "scale_075", "glow_off", "fx_off"]

var _log: FileAccess
var _env: Environment

func _ready() -> void:
	var rooms := ["lv_bay", "lv_bay_alarm"]
	var quick := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rooms="):
			rooms = Array(a.substr(8).split(","))
		elif a == "--quick":
			quick = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_log = FileAccess.open("user://bench_art2.log", FileAccess.WRITE)
	_out("# art2 bench  %s  gpu=%s  window=%s" % [Time.get_datetime_string_from_system(), RenderingServer.get_video_adapter_name(), str(get_window().size)])
	_env = Environment.new()
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 4000.0
	add_child(cam)
	cam.make_current()
	for room: String in rooms:
		if not Art2.has_room(room):
			_out("SKIP %s (no art)" % room)
			continue
		var base := room.trim_suffix("_alarm")
		var alarm := room.ends_with("_alarm")
		var holder := Node3D.new()
		add_child(holder)
		holder.add_child(Art2.load_room(room))
		var fx := Fx2.spawn(holder, Art2.sidecar(room), alarm)
		var space := Space2.new()
		space.burn = 0.85 if alarm else 0.0
		space.position = Vector3(-400, 0, 0)
		holder.add_child(space)
		for p: Array in PROPS.get(base, []):
			if Art2.has_prop(p[0]) and not (alarm and p[0] == "order_courier"):
				var n := Art2.load_prop(p[0])
				n.position = p[1]
				n.rotation.y = p[2]
				holder.add_child(n)
				if n.has_method("sync"):       # a door: shut, lit on the camera's side as in the game
					n.sync(false, false, false)
		ArtEnv.apply(_env, null, base, alarm)
		var pts: Array = POINTS.get(base, [Vector3(0, 1.7, 0)])
		for v: String in VARIANTS:
			_variant(v, fx)
			await _measure(room, v, cam, pts, 1.5 if quick else 4.0)
		_variant("base", fx)
		holder.queue_free()
		await get_tree().process_frame
	_out("# done")
	_log.close()
	get_tree().quit()

func _variant(v: String, fx: Node3D) -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED if v == "msaa_off" else Viewport.MSAA_2X
	vp.scaling_3d_scale = 0.75 if v == "scale_075" else 1.0
	_env.glow_enabled = v != "glow_off"
	if is_instance_valid(fx):
		fx.visible = v != "fx_off"

func _measure(room: String, v: String, cam: Camera3D, pts: Array, secs: float) -> void:
	var times: PackedFloat32Array = []
	var draws := 0.0
	var prims := 0.0
	for p: Vector3 in pts:
		cam.position = p
		for i in 20:                       # settle: shaders, streaming
			cam.rotation.y = 0.0
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var last := t0
		while true:
			var now := Time.get_ticks_usec()
			var el := (now - t0) / 1000000.0
			if el >= secs:
				break
			cam.rotation = Vector3(deg_to_rad(-4.0), TAU * el / secs, 0.0)
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			times.append((t - last) / 1000.0)
			last = t
			draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			prims = maxf(prims, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if times.is_empty():
		return
	var sum := 0.0
	for t in times:
		sum += t
	var sorted := Array(times)
	sorted.sort()
	var p95: float = sorted[int(sorted.size() * 0.95)]
	_out("BENCH %-13s %-10s avg %6.1f fps  p95 %5.1f ms  worst %6.1f ms  draws %3d  prims %6d  frames %d" % [room, v, 1000.0 * times.size() / sum, p95, sorted[-1], int(draws), int(prims), times.size()])

func _out(s: String) -> void:
	print(s)
	if _log:
		_log.store_line(s)
		_log.flush()
