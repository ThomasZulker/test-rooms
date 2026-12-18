extends Node
## The prologue's busy moments, played unattended and timed, for the handheld.
## tests/bench.gd stands in each room and turns; this plays what happens there:
## the hold ambush wave by wave, the sanctuary scene, the Thurible's entrance
## and fight, the first seconds of the alarm, three alarm rooms (a standing
## turn), the scene in orbit, the ritual and the fall. Vsync and the fps cap
## are off while it runs. The art pass is on unless --greybox is given.
##   godot res://tools/pro_bench.tscn [-- --only=hold,ritual] [--greybox]
##   moments: hold, chapel, boss, escape, alarm, orbit, ritual
## Output: BENCH lines on stdout and in user://pro_bench.log, in the columns of
## tests/bench.gd, then the seconds measured and how many frames ran over
## 16.7 ms and over 33.3 ms:
##   BENCH moment | avg_fps p95_ms worst_ms | cpu_ms gpu_ms | draws_max prims_max | objects_max | secs over16 over33
## Headless it runs but the numbers mean nothing.
const Director := preload("res://scripts/prologue/director.gd")
const Boot := preload("res://scripts/prologue/boot.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

const READY_S := 20.0      # longest wait for a room and its neighbours to finish building
const SETTLE_S := 1.0      # then this long before the moment starts (shader compiles, the room's look blending in)
const ALARM := {"lv_boss_dead": true, "lv_escape": true, "lv_taken": true}

var g: Game
var log_f: FileAccess
var rows := 0
var _began := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	SaveGame.path = "user://bench_save.json"     # never touch the real save
	Controls.using_pad = true
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",", false)
		elif a == "--greybox":
			ArtDress.enabled = false
	log_f = FileAccess.open("user://pro_bench.log", FileAccess.WRITE)
	_out("# Prologue moments benchmark %s" % Time.get_datetime_string_from_system())
	_out("# GPU: %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	_out("# window %s  render %s  art=%s" % [DisplayServer.window_get_size(), get_viewport().get_visible_rect().size, ArtDress.enabled])
	_out("# columns: moment | avg_fps p95_ms worst_ms | cpu_ms gpu_ms | draws_max prims_max | objects_max | secs over16 over33")
	var moments := {"hold": _m_hold, "chapel": _m_chapel, "boss": _m_boss, "escape": _m_escape, "alarm": _m_alarm,
		"orbit": _m_orbit, "ritual": _m_ritual}
	for n: String in moments:
		if only.is_empty() or n in only:
			await moments[n].call()
	SaveGame.erase()
	_out("BENCH DONE: %d rows" % rows)
	get_tree().quit()

func _out(s: String) -> void:
	print(s)
	if log_f:
		log_f.store_line(s)
		log_f.flush()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

# ---------------------------------------------------------------- setting a moment up
## A new game in `room` with the story at `flags`, the player at `pos`
## (world). The director is held still until _go(), so that nothing of the
## moment starts while the room is still being built.
func _boot(room: String, flags: Dictionary, pos: Vector3, yaw: float) -> void:
	if g:
		g.queue_free()
		await _frames(3)
	Director.quick = true
	var boot: Dictionary = Boot.boot()
	boot.room = room
	boot.pos = pos
	boot.yaw = yaw
	Game.boot = boot
	g = load("res://game.tscn").instantiate()
	add_child(g)
	g.director.set_physics_process(false)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for f: String in flags:
		State.flags[f] = true
	if not flags.is_empty():
		g.world.start(room)                      # build it again, now in that state
	_put(pos, yaw)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < READY_S * 1000.0:
		await get_tree().physics_frame
		if g.world.is_ready(room) and RoomDB.neighbours(room).all(func(n: String) -> bool: return g.world.is_ready(n)):
			break
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < SETTLE_S * 1000.0:
		await get_tree().process_frame

func _go() -> void:
	g.director.set_physics_process(true)

func _put(pos: Vector3, yaw: float) -> void:
	g.player.global_position = pos
	g.player.velocity = Vector3.ZERO
	g.player.yaw = yaw
	g.player.pitch = 0.0

func _spawn(room: String) -> Array:
	var s: Array = P.SPAWNS[room]
	return [(P.pt(room, s[0]) if s[0] is String else P.origin(room) + s[0]), s[1]]

func _node(room: String, n: String) -> Node:
	var root := g.world.room_root(room)
	return root.find_child(n, true, false) if root != null else null

## True until the director's scene `n` has begun and ended.
func _scene_running(n: String) -> bool:
	if g.director.scene == n:
		_began = true
	return not (_began and g.director.scene == "")

func _until(cond: Callable, max_s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_s * 1000.0 and not cond.call():
		await get_tree().physics_frame

# ---------------------------------------------------------------- measuring
## Frame times while `going` returns true, at most max_s seconds. The player
## is kept alive (nobody is at the controls). turn > 0: the view turns a full
## circle in that many seconds.
func _measure(moment: String, going: Callable, max_s: float, turn := 0.0) -> void:
	var rid := get_viewport().get_viewport_rid()
	var times: Array[float] = []
	var draws := 0
	var prims := 0
	var objs := 0
	var cpu := 0.0
	var gpu := 0.0
	var over16 := 0
	var over33 := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ft := (now - last) / 1000.0
		last = now
		times.append(ft)
		if ft > 16.7:
			over16 += 1
		if ft > 33.3:
			over33 += 1
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		objs = maxi(objs, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		var secs := (now - t0) / 1000000.0
		if not is_instance_valid(g):
			break
		if g.player.energy < g.player.max_energy:
			g.player.energy = g.player.max_energy
		if turn > 0.0:
			g.player.yaw = TAU * secs / turn
		if secs >= max_s or not going.call():
			break
	var n := times.size()
	var total := 0.0
	for t in times:
		total += t
	times.sort()
	var avg := maxf(total / n, 0.0001)
	rows += 1
	_out("BENCH %-14s | %6.1f %6.1f %6.1f | %5.2f %5.2f | %4d %7d | %4d | %5.1f %4d %4d" % [moment, 1000.0 / avg,
		times[int(n * 0.95)], times[-1], cpu / n, gpu / n, draws, prims, objs, total / 1000.0, over16, over33])

func _always() -> bool:
	return true

# ---------------------------------------------------------------- the moments
## The hold ambush: eight seconds of each wave with every foe of it alive,
## then the wave is shot dead by hand so that the next one comes.
func _m_hold() -> void:
	var s := _spawn("lv_hold")
	await _boot("lv_hold", {"lv_bay_open": true, "lv_power": true}, s[0], s[1])
	_go()
	var fight := _node("lv_hold", "HoldFight")
	if fight == null:
		_out("# hold: no HoldFight node, skipped")
		return
	_put(P.SHIP + Vector3(-20.7, -5.9, -31.0), PI / 2)       # in front of the opened crate: the trap
	for w in [1, 2, 3]:
		await _until(func() -> bool: return fight.wave == w and not fight.foes().is_empty(), 15.0)
		await _measure("hold_wave%d" % w, _always, 8.0)
		for f: Node in fight.foes():
			f.hit(99, "missile")

## The sanctuary scene, from walking up to Cade to the hunter coming round.
func _m_chapel() -> void:
	var s := _spawn("lv_chapel")
	await _boot("lv_chapel", {"lv_bay_open": true, "lv_power": true, "lv_hold_clear": true}, s[0], s[1])
	_go()
	_put(P.SHIP + Vector3(-2.8, 0.1, -76.0), -PI / 2)
	_began = false
	await _measure("chapel_scene", func() -> bool: return _scene_running("chapel"), 70.0)

## The Thurible: its entrance, then the fight with nobody shooting back.
func _m_boss() -> void:
	var s := _spawn("lv_reactor")
	await _boot("lv_reactor", {"lv_met": true, "lv_taken": true}, s[0], s[1])
	_go()
	_put(P.SHIP + Vector3(0, 0.1, -89.6), 0.0)
	_began = false
	await _measure("boss_entrance", func() -> bool: return _scene_running("boss"), 20.0)
	await _measure("boss_fight", _always, 20.0)

## The alarm: containment goes, the room is rebuilt burning around the player.
func _m_escape() -> void:
	await _boot("lv_reactor", {"lv_met": true, "lv_taken": true, "lv_boss_dead": true}, P.SHIP + Vector3(10.5, 0.1, -100.0), PI / 2)
	_go()
	await _measure("escape_start", _always, 12.0)

## Three rooms of the escape in their alarm state: a standing turn in each.
func _m_alarm() -> void:
	for spot: Array in [["lv_spine", Vector3(18.8, 0.1, -87.0)], ["lv_nave", Vector3(6.0, 5.1, -30.0)], ["lv_bay", P.PT.bay_start]]:
		var room: String = spot[0]
		await _boot(room, ALARM, P.SHIP + spot[1], 0.0)
		await _measure(room + "_alarm", _always, 4.0, 4.0)       # the director stays held: nothing may start

## The gunship leaves; the Palmer breaks up; down to Whitewall.
func _m_orbit() -> void:
	await _boot("lv_bay", ALARM, P.pt("lv_bay", "bay_board"), PI)
	_go()
	_began = false
	await _measure("orbit_scene", func() -> bool: return _scene_running("orbit"), 90.0)

## The ritual from the balcony until the prompt, then the shot and the fall.
func _m_ritual() -> void:
	await _boot("ba_sanctum", {"lv_escape": true}, P.pt("ba_sanctum", "sanctum_balcony") + Vector3(0, 0.1, -1.2), 0.0)
	_go()
	await _measure("ritual", func() -> bool: return not g.director._armed, 120.0)
	Input.action_press("fire")
	await _frames(2)
	Input.action_release("fire")
	_began = false
	await _measure("fall_and_wake", func() -> bool: return _scene_running("fall"), 60.0)
