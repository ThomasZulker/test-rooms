extends Node
## Frame-time logger. Writes to user://perf.log (the last session is kept as
## perf_prev.log). Once a second: worst frame and average FPS. Any frame over
## SPIKE_MS is written on its own line with what happened just before it.
## Frame times are wall clock, so a long stall shows at its true length.

const SPIKE_MS := 25.0
var f: FileAccess
var t := 0.0
var worst := 0.0
var frames := 0
var notes: Array[String] = []   # recent events, cleared each frame
var last_notes: Array[String] = []
var start_ms := 0
var _last_usec := 0             # wall clock at the previous frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	var dir := DirAccess.open("user://")
	if dir and dir.file_exists("perf.log"):
		dir.rename("perf.log", "perf_prev.log")
	f = FileAccess.open("user://perf.log", FileAccess.WRITE)
	start_ms = Time.get_ticks_msec()
	if f:
		f.store_line("# Test Rooms frame log  %s" % Time.get_datetime_string_from_system())
		f.store_line("# GPU: %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
		f.store_line("# size: %s  vsync: %d  max_fps: %d" % [get_viewport().get_visible_rect().size, DisplayServer.window_get_vsync_mode(), Engine.max_fps])
		f.flush()

## Call from game code when something happens that might cost a frame.
func note(what: String) -> void:
	if notes.size() < 8:
		notes.append(what)

func _process(_delta: float) -> void:
	if f == null:
		return
	# Wall clock, not the engine's delta: Godot caps delta at 8 physics steps
	# (133 ms), which hid stalls of a second or more in the v29 playtest log.
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	frames += 1
	t += ms / 1000.0
	worst = maxf(worst, ms)
	var s := (Time.get_ticks_msec() - start_ms) / 1000.0
	if ms > SPIKE_MS:
		var scene: String = str(get_tree().current_scene.name) if get_tree().current_scene else "?"
		var ctx := ", ".join(last_notes + notes)
		f.store_line("%8.2fs SPIKE %6.1f ms  scene=%s  objs=%d  draws=%d  events=[%s]" % [s, ms, scene,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), ctx])
	if t >= 1.0:
		f.store_line("%8.2fs fps=%3d worst=%5.1f ms draws=%d prims=%d nodes=%d" % [s, frames, worst,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		f.flush()
		t = 0.0
		worst = 0.0
		frames = 0
	last_notes = notes.duplicate()
	notes.clear()
