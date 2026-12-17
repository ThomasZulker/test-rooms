extends TestBase
## Puts the HUD and every menu screen into each of their states and, when a
## real display is there, saves a picture of each to /tmp/ui_shots so the look
## can be checked by eye:
##   pgrep Xvfb || (Xvfb :99 -screen 0 1280x720x24 &)
##   DISPLAY=:99 godot --rendering-driver opengl3 res://tests/ui_shots.tscn
## Headless it only checks that each state draws.

const Dummy := preload("res://tests/lib/dummy_target.gd")
const OUT := "/tmp/ui_shots"

## A scan point that does something when read (the HUD marks those red).
class Critical extends "res://tests/lib/dummy_target.gd":
	func scan_done() -> void:
		pass

var saving := false

func target(p: Vector3, enemy := true, name_ := "TEST TARGET", critical := false) -> Node3D:
	var t: StaticBody3D = Critical.new() if critical else StaticBody3D.new()
	if not critical:
		t.set_script(Dummy)
	t.hp = 50
	t.as_enemy = enemy
	t.scan_name = name_
	t.position = p
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.8, 0.8)
	mi.mesh = bm
	mi.material_override = Util.mat(Color(0.8, 0.35, 0.3) if enemy else Color(0.5, 0.6, 0.7))
	t.add_child(mi)
	game.world.room_root(game.world.current).add_child(t)
	return t

func pframes(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## A press that the screens (which poll in _process) are sure to see, however
## slowly the pictures are drawn.
func ptap(action: String) -> void:
	await get_tree().process_frame      # a press between frames would be missed
	Input.action_press(action)
	await pframes(2)
	Input.action_release(action)
	await pframes(2)

## Let the state settle, check it drew, save the picture. each: called every
## frame meanwhile (for things that must keep being called).
func shot(name: String, view: Control = null, each := Callable()) -> void:
	var v: Control = view if view else game.hud
	var n0: int = v.frames_drawn
	for i in 4:
		if each.is_valid():
			each.call()
		await get_tree().process_frame
	if saving:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, name])
	check(v.frames_drawn > n0, name)

func run() -> void:
	saving = DisplayServer.get_name() != "headless"
	if saving:
		DirAccess.make_dir_recursive_absolute(OUT)
	var keep_tweaks := FileAccess.get_file_as_bytes(T.FILE) if FileAccess.file_exists(T.FILE) else PackedByteArray()
	var had_tweaks := FileAccess.file_exists(T.FILE)
	await start({"room": "ta"}, "res://tests/rooms")
	var p := game.player
	var hud := game.hud
	await seconds(0.5)

	# ---- combat visor
	put(Vector3(0, 0.05, 6), 0.0)
	await seconds(3.2)                       # the room name line has gone
	await shot("01_combat_idle")
	var foe := target(Vector3(2.5, 1.5, -1))
	await frames(4)
	await shot("02_combat_candidate")
	press("lock")
	await frames(4)
	await shot("03_combat_locking")
	await seconds(0.5)
	await shot("04_combat_locked")
	press("fire")
	await seconds(0.5)
	await shot("05_charging")
	await seconds(0.6)
	await shot("06_charged")
	release("fire")
	release("lock")
	await seconds(0.3)
	foe.queue_free()
	press("free_aim")
	press("move_back")
	await seconds(0.4)
	await shot("07_free_look")
	release("move_back")
	release("free_aim")
	await seconds(0.8)

	# ---- energy and missiles
	p.tanks = 3
	p.max_energy = T.base_energy + 3 * T.tank_energy
	p.energy = 262
	await shot("08_tanks")
	p.hurt(25, p.global_position + Vector3(0, 0, -1), 0.0)
	await shot("09_hurt")
	await seconds(1.0)
	p.energy = 17
	p.missiles = 0
	await seconds(0.3)
	press("missile")
	await frames(2)
	await shot("10_low_energy_no_missiles", null, func(): p.denied_t = 0.3)
	release("missile")
	p.energy = p.max_energy
	p.missiles = p.max_missiles

	# ---- messages, lesson box, comms, countdown, warning
	hud.message("MISSILE EXPANSION  (capacity +5)")
	hud.tip = "Hold LT to lock on to the target, then press A to fire."
	hud.radio("TRANSPORT CONTROL", "Hunter, the reactor is past saving. You have five minutes to reach the docking bay.", 30.0)
	hud.radio("TRANSPORT CONTROL", "Second line.", 2.0)
	hud.timer = 272.4
	hud.timer_label = "REACTOR CRITICAL"
	var heat := func():
		hud.warn("HEAT DAMAGE")
		hud.drain()
	for i in 30:
		heat.call()
		await get_tree().physics_frame
	await shot("11_message_tip_radio_timer_warn", null, heat)
	hud.timer = 17.3
	await seconds(0.2)
	await shot("12_timer_last_seconds")
	hud.timer = -1.0
	hud.tip = ""
	hud.clear_radio()
	await seconds(0.5)

	# ---- scan visor
	put(Vector3(0, 0.05, 6), 0.0)
	target(Vector3(-3.5, 1.2, -3), false, "PLAIN THING")
	target(Vector3(4.5, 2.6, -4), false, "KNOWN THING")
	State.scanned["KNOWN THING"] = true
	target(Vector3(6.0, 1.0, 0), false, "WALL PANEL", true)
	var st := target(Vector3(0.4, 1.5, -2), false, "SCAN THING")
	st.scan_text = "A box put here to be read. It takes hits, holds a lock and says nothing useful, which is everything a test asks of it."
	await tap("visor_scan")
	await seconds(0.4)
	await shot("13_scan_visor")
	var range_was: float = T.scan_range
	T.scan_range = 3.0
	press("lock")
	await seconds(0.3)
	await shot("14_scan_out_of_range")
	T.scan_range = range_was
	await seconds(T.scan_time * 0.5)
	await shot("15_scanning")
	await until(func(): return game.scan_open, 240)
	await pframes(12)
	await shot("16_scan_result")
	release("lock")
	await until(func(): return not get_tree().paused, 240)
	await frames(4)
	await tap("visor_combat")
	await frames(4)

	# ---- morph ball
	put(Vector3(8, 0.05, 6), 0.0)
	await tap("morph")
	await seconds(0.8)
	await tap("fire")
	press("jump")
	await seconds(0.5)
	await shot("17_morph_ball")
	release("jump")
	await seconds(0.4)
	await tap("morph")
	await seconds(0.6)

	# ---- pause screen
	State.logbook["a"] = LoreDB.entry("journal_believer_1")
	State.logbook["b"] = LoreDB.entry("crusader_log_1")
	State.logbook["c"] = LoreDB.entry("icon_orders_1")
	State.logbook["d"] = {"cat": "Crusader Records", "title": "Long Entry", "text": " ".join(range(40).map(func(i): return "Line %d of a long report that has to scroll, because nobody on this ship could keep a log short." % (i + 1)))}
	var pv := game.pause_view
	await ptap("menu")
	await shot("20_pause", pv)
	await ptap("move_back")
	await ptap("move_back")
	await ptap("fire")
	await ptap("move_back")
	await shot("21_logbook", pv)
	await ptap("move_back")
	await ptap("move_back")
	await ptap("fire")
	await ptap("move_back")
	await ptap("move_back")
	await ptap("move_back")
	await shot("22_logbook_reading", pv)
	await ptap("jump")
	await ptap("jump")
	await ptap("move_back")
	await ptap("fire")
	await ptap("move_right")
	await ptap("move_back")
	await ptap("move_back")
	await ptap("move_left")
	await ptap("move_left")
	await shot("23_tuning", pv)
	T.reset_all()
	await ptap("jump")
	await ptap("move_back")
	await ptap("fire")
	await shot("24_options", pv)
	await ptap("jump")
	await ptap("move_back")
	await ptap("fire")
	await shot("25_quit", pv)
	await ptap("jump")
	await ptap("move_forward")
	await ptap("move_forward")
	await ptap("move_forward")
	await ptap("move_forward")
	await ptap("fire")
	await shot("26_pause_map", pv.map)      # the map inside the pause screen is what draws on this page
	await ptap("jump")
	await ptap("menu")
	await until(func(): return not get_tree().paused, 240)
	await frames(4)

	# ---- map: two rooms, a missile door, a locked door
	put(Vector3(0, 0.1, -6), 0.0)
	game.world.doors["TAB"].hit(1, "pulse")
	await seconds(0.2)
	put(Vector3(0, 0.1, -20))
	await seconds(0.3)
	put(Vector3(3, 0.1, -17), 0.6)
	await frames(3)
	RoomDB.doors["TBC"].lock = "t_never"
	await ptap("map")
	await shot("30_map", game.map_view)
	press("free_aim")
	press("move_left")
	await seconds(0.4)
	release("free_aim")
	release("move_left")
	await shot("31_map_zoomed", game.map_view)
	await ptap("map")
	RoomDB.doors["TBC"].lock = ""

	# ---- title
	game.queue_free()
	game = null
	await frames(3)
	get_tree().paused = false
	var menu: Control = load("res://menu.tscn").instantiate()
	add_child(menu)
	await frames(4)
	if saving:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/40_title.png" % OUT)
	check(menu.buttons.size() >= 2 and get_viewport().gui_get_focus_owner() == menu.buttons[0], "40_title")
	menu.queue_free()

	if had_tweaks:
		FileAccess.open(T.FILE, FileAccess.WRITE).store_buffer(keep_tweaks)
	elif FileAccess.file_exists(T.FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(T.FILE))
