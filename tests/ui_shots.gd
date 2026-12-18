extends TestBase
## Puts the HUD and every menu screen into each of their states and, when a
## real display is there, saves a picture of each so the look can be checked
## by eye:
##   pgrep Xvfb || (Xvfb :99 -screen 0 1280x720x24 &)
##   DISPLAY=:99 godot --rendering-driver opengl3 res://tests/ui_shots.tscn
## Headless it only checks that each state draws.
##
## Passes (each starts its own game):
##   visor   the art team's helmet, every screen       -> /tmp/ui_shots/
##   plain   "Visor: Plain", the HUD states only        -> /tmp/ui_shots/plain/
##   noart   as if the art files were missing, every screen (only when asked
##           for)                                       -> /tmp/ui_shots/noart/
## Arguments after "--" pick passes and parts, e.g. `-- visor panels scan`:
##   passes: visor plain noart
##   parts:  combat status panels scan ball cost pause map title
## With a real display the visor pass prints `HUD COST` lines: what the HUD
## costs a frame and how many draw calls it adds (see cost()).

const Dummy := preload("res://tests/lib/dummy_target.gd")
const OUT := "/tmp/ui_shots"
const PASSES := ["visor", "plain", "noart"]
const PARTS := ["combat", "status", "panels", "scan", "ball", "cost", "pause", "map", "title"]
const COST_FRAMES := 300
const LONG_TEXT := "A box put here to be read. It takes hits, holds a lock and says nothing useful, which is everything a test asks of it. The crew stencilled a number on one side and a warning on the other; neither has anything to do with what is inside."

## A scan point that does something when read (the HUD marks those red).
class Critical extends "res://tests/lib/dummy_target.gd":
	func scan_done() -> void:
		pass

var saving := false
var dir := OUT
var tag := ""                 # added to check names: which pass
var parts: Array = []
var made: Array = []          # targets put into the room, freed by clear_targets()

func clear_targets() -> void:
	for t in made:
		if is_instance_valid(t):
			t.queue_free()
	made.clear()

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
	made.append(t)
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
	if each.is_valid():
		each.call()                     # once more for the frame that is saved
	if saving:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	check(v.frames_drawn > n0, name + tag)

func want(part: String) -> bool:
	return parts.is_empty() or parts.has(part)

func run() -> void:
	saving = DisplayServer.get_name() != "headless"
	var passes: Array = []
	for a in OS.get_cmdline_user_args():
		if PASSES.has(a):
			passes.append(a)
		elif PARTS.has(a):
			parts.append(a)
	if passes.is_empty():
		passes = ["visor", "plain"]
	for pass_name: String in passes:
		dir = OUT if pass_name == "visor" else OUT + "/" + pass_name
		tag = "" if pass_name == "visor" else "  (%s)" % pass_name
		if saving:
			DirAccess.make_dir_recursive_absolute(dir)
		UiKit.set_art_off(pass_name == "noart")
		UiKit.set_hud_plain(pass_name == "plain")
		await start({"room": "ta"}, "res://tests/rooms")
		check(game.hud.look == ("visor" if pass_name == "visor" else "plain"), "the HUD starts in the %s look" % game.hud.look)
		await seconds(0.5)
		await hud_states()
		if pass_name == "visor" and saving and want("cost"):
			await cost()
		if pass_name != "plain":
			await menus()
		if game:
			game.queue_free()
			game = null
			await frames(3)
		get_tree().paused = false
	UiKit.set_art_off(false)
	UiKit.set_hud_plain(false)

# ---------------------------------------------------------------- the HUD
func hud_states() -> void:
	var p := game.player
	var hud: Hud = game.hud
	if want("combat"):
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

	if want("status"):
		put(Vector3(0, 0.05, 6), 0.0)
		await seconds(0.3)
		p.tanks = 3
		p.max_energy = T.base_energy + 3 * T.tank_energy
		p.energy = 262
		await shot("08_tanks")
		p.hurt(25, p.global_position + Vector3(0, 0, -1), 0.0)
		# (However slowly the pictures are drawn, the flash and the lost energy are caught early.)
		await shot("09_hurt", null, func():
			hud.hurt_flash = hud.HURT_TIME * 0.8 + get_process_delta_time()
			hud._e_trail = 0.62)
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
		await seconds(0.3)

	if want("panels"):
		put(Vector3(0, 0.05, 6), 0.0)
		await seconds(0.3)
		p.tanks = 3
		p.max_energy = T.base_energy + 3 * T.tank_energy
		p.energy = p.max_energy
		# Message, lesson, comms, countdown and warning, all at once.
		hud.message("MISSILE EXPANSION  (capacity +5)")
		hud.tip = "Hold LT to lock on to the target, then press A to fire."
		hud.radio("TRANSPORT CONTROL", "Hunter, the reactor is past saving. You have five minutes to reach the docking bay.", 30.0)
		hud.radio("TRANSPORT CONTROL", "Second line.", 2.0)
		hud.timer = 272.4
		hud.timer_label = "REACTOR CRITICAL"
		var heat := func():
			hud.warn("HEAT DAMAGE")
			hud._warn_t += get_process_delta_time()
			hud.drain()
		for i in 30:
			heat.call()
			await get_tree().physics_frame
		await shot("11_message_tip_radio_timer_warn", null, heat)
		hud.timer = 17.3
		await seconds(0.2)
		await shot("12_timer_last_seconds")
		hud.show_boss("ICONOCLAST WARDEN")
		hud.set_boss(0.58)
		hud.boss_trail = 0.74
		await shot("27_boss_bar_with_timer", null, func(): hud.boss_trail = 0.74)
		hud.timer = -1.0
		hud.tip = ""
		hud.clear_radio()
		await seconds(0.3)
		await shot("28_boss_bar", null, func(): hud.boss_trail = 0.74)
		hud.hide_boss()
		game._fade.color.a = 1.0
		game._show_death({"kind": "save"})
		await shot("29_death_card")
		game._death.visible = false
		game._fade.color.a = 0.0
		hud.tip = ""
		hud.clear_radio()
		await seconds(0.6)
		# The name of the room you walk into.
		hud.message(game.world.room_name().to_upper())
		await seconds(0.5)
		await shot("18_room_name")
		await seconds(3.0)
		# Text too long for one line, in every box, with a target locked behind it.
		var foe := target(Vector3(0, 1.6, 0))
		await frames(4)
		press("lock")
		hud.message("ENERGY AND MISSILES RESTORED   PROGRESS SAVED AT THE FIELD STATION ON THE LOWER DECK")
		hud.tip = "Hold LT to lock on, then keep A held to charge the beam. Let go of A to fire the charged shot at whatever the lock is holding."
		hud.radio("CHAPLAIN-ENGINEER CADDOC", "They sealed the lower decks before I could reach the shrine. If you can hear this, the lift behind the reactor still answers to the old codes. Do not trust the lamps: follow the cold air instead, it comes from outside.", 60.0)
		hud.radio("TRANSPORT CONTROL", "Waiting.", 2.0)
		hud.radio("TRANSPORT CONTROL", "Still waiting.", 2.0)
		await seconds(0.8)
		await shot("19_long_texts")
		release("lock")
		foe.queue_free()
		hud.tip = ""
		hud.clear_radio()
		await seconds(3.0)

	if want("scan"):
		put(Vector3(3, 0.05, 6), 0.0)
		target(Vector3(-0.5, 1.2, -3), false, "PLAIN THING")
		target(Vector3(7.5, 2.6, -4), false, "KNOWN THING")
		State.scanned["KNOWN THING"] = true
		target(Vector3(8.2, 1.0, 1.5), false, "WALL PANEL", true)
		var st := target(Vector3(3, 1.65, 0), false, "SUPPLY CRATE, CRUSADER PATTERN")
		st.scan_text = LONG_TEXT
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
		clear_targets()                 # (the ball must not end up under one of them)
		await frames(4)

	if want("ball"):
		put(Vector3(8, 0.05, 6), 0.0)
		await tap("morph")
		await seconds(0.8)
		await tap("fire")
		press("jump")
		await seconds(0.5)
		hud.tip = "Hold B to charge the boost, let go to dash."
		await shot("17_ball_form")
		hud.tip = ""
		release("jump")
		await seconds(0.4)
		await tap("morph")
		await seconds(0.6)
		check(not p.morphed, "back on foot" + tag)

# ---------------------------------------------------------------- pause, map, title
func menus() -> void:
	if want("pause"):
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

	if want("map"):
		# Two rooms, a missile door, a locked door.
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

	if want("title"):
		game.queue_free()
		game = null
		await frames(3)
		get_tree().paused = false
		var menu: Control = load("res://menu.tscn").instantiate()
		add_child(menu)
		menu.build_tag = "build 0412  2026-12-17  a1b2c3d"      # as build.txt would give it
		await frames(4)
		if saving:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/40_title.png" % dir)
		check(menu.buttons.size() >= 2 and get_viewport().gui_get_focus_owner() == menu.buttons[0], "40_title" + tag)
		menu.queue_free()
		await frames(2)

# ---------------------------------------------------------------- what the HUD costs
## Three states of the visor look, COST_FRAMES frames each: the time the HUD's
## scripts take a frame (_process and _draw of hud.gd and hud_visor.gd,
## Time.get_ticks_usec), and the draw calls of a frame with the HUD and
## without it. The canvas figure is the 2D draw calls of the window.
func cost() -> void:
	var p := game.player
	var hud: Hud = game.hud
	clear_targets()
	put(Vector3(0, 0.05, 6), 0.0)
	p.energy = p.max_energy
	await seconds(0.3)
	check(not p.morphed and p.visor == "combat", "cost: starts on foot in the combat visor")
	# In combat: a target locked, the beam charged.
	var foe := target(Vector3(2.5, 1.5, -1))
	await frames(4)
	press("lock")
	press("fire")
	await seconds(1.2)
	await measure("combat, locked and charged")
	release("fire")
	release("lock")
	await seconds(0.3)
	foe.queue_free()
	# The scan visor with its points.
	await tap("visor_scan")
	await seconds(0.4)
	await measure("scan visor")
	await tap("visor_combat")
	await seconds(0.3)
	# Every panel at once: countdown, warning, message, lesson, comms, a lock.
	foe = target(Vector3(0, 1.6, 0))
	await frames(4)
	press("lock")
	hud.tip = "Hold LT to lock on to the target, then press A to fire."
	hud.radio("TRANSPORT CONTROL", "Hunter, the reactor is past saving. You have five minutes to reach the docking bay.", 600.0)
	hud.start_timer(272.4, "REACTOR CRITICAL")
	await seconds(0.5)
	await measure("every panel", func():
		hud.warn("HEAT DAMAGE")
		hud.drain()
		if hud.msg_t < 1.0:
			hud.message("MISSILE EXPANSION  (capacity +5)"))
	var passes := _full_screen_shaders(hud, hud.size)
	print("HUD COST  full-screen shader passes: %d (the glass). The dim behind a scan result goes through the element shader: a second one while it is up." % passes)
	check(passes <= 1, "cost: one full-screen shader pass")
	release("lock")
	foe.queue_free()
	hud.stop_timer()
	hud.tip = ""
	hud.clear_radio()
	await seconds(3.2)

## Canvas items under n that run their own shader over (nearly) the whole screen.
func _full_screen_shaders(n: Node, screen: Vector2) -> int:
	var c := 0
	var ctl := n as Control
	if ctl and ctl.is_visible_in_tree() and ctl.material is ShaderMaterial and not ctl.use_parent_material \
			and (ctl is ColorRect or ctl is TextureRect) and ctl.size.x >= screen.x * 0.9 and ctl.size.y >= screen.y * 0.9:
		c += 1
	for k in n.get_children():
		c += _full_screen_shaders(k, screen)
	return c

func _draw_calls() -> Vector2i:
	await RenderingServer.frame_post_draw
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))

func measure(what: String, each := Callable()) -> void:
	var hud: Hud = game.hud
	var n0: int = hud.frames_drawn
	hud.cost_usec = 0
	hud.cost_frame_usec = 0
	hud.cost_world_usec = 0
	var parts_of: Array = [hud.visor.energy, hud.visor.weapons, hud.visor.fixtures, hud.visor.panels]
	var drawn0: Array = parts_of.map(func(q): return q.drawn)
	for q in parts_of:
		q.usec = 0
	hud.cost_on = true
	var t0 := Time.get_ticks_usec()
	for i in COST_FRAMES:
		if each.is_valid():
			each.call()
		await get_tree().process_frame
	var frame_ms := (Time.get_ticks_usec() - t0) / 1000.0 / COST_FRAMES
	hud.cost_on = false
	var drawn: int = maxi(hud.frames_drawn - n0, 1)
	var with: Vector2i = await _draw_calls()
	hud.visible = false
	await pframes(2)
	var without: Vector2i = await _draw_calls()
	var t1 := Time.get_ticks_usec()
	await pframes(30)
	var bare_ms := (Time.get_ticks_usec() - t1) / 1000.0 / 30.0
	hud.visible = true
	await pframes(2)
	note("state while measuring: reticle %s, form %s, charge %.2f" % [hud.reticle, "ball" if game.player.morphed else "foot", game.player.charge])
	print("HUD COST  %s: scripts %.0f usec a frame (%d frames);  draw calls %d with the HUD, %d without (canvas %d, %d);  frame %.1f ms with, %.1f ms without (this renderer)" % [
		what, float(hud.cost_usec) / drawn, drawn, with.x, without.x, with.y, without.y, frame_ms, bare_ms])
	var split := "process %.0f, world marks %.0f" % [float(hud.cost_frame_usec) / drawn, float(hud.cost_world_usec) / drawn]
	for i in parts_of.size():
		split += ", %s %.0f (painted %d times)" % [str(parts_of[i].name).to_lower(), float(parts_of[i].usec) / drawn, parts_of[i].drawn - drawn0[i]]
	print("HUD COST    of which, usec a frame: ", split)
	check(drawn >= COST_FRAMES - 2, "cost: " + what)
