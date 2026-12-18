extends TestBase
## The UI: the HUD API of docs/ENGINE.md in both looks, switching looks while
## the game runs, the pause screen, the map and the title menu. State is
## checked, not pixels (tests/ui_shots.gd renders the pictures).

const Dummy := preload("res://tests/lib/dummy_target.gd")
const ROOMS := "res://tests/rooms"
const OWN_SAVE := "user://save1.json"
const LONG_RADIO := "Hunter, the lower decks are sealed and the pumps are failing one after another. Take the service shaft past the chapel, keep to the left wall where the plating still holds, and do not stop for anything that calls your name. We will keep the dock lit as long as the reactor lets us, which will not be long. If the lamps go out before you are back, follow the cold air: it comes from the dock."
const LONG_MSG := "MAINTENANCE ACCESS GRANTED: THE LOWER SERVICE SHAFT IS OPEN FROM THE CHAPEL SIDE UNTIL THE PUMPS FAIL"
const LONG_TIP := "Hold LT to lock on to what is in front of you, then push the stick left or right to step round it while you fire. Let go of LT to look around again."

var fired := 0
var tag := ""

func pframes(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## A button press as the screens poll it: down in one drawn frame, up in a later one.
func ptap(action: String) -> void:
	await get_tree().process_frame      # a press between frames would be missed
	Input.action_press(action)
	await pframes(2)
	Input.action_release(action)
	await pframes(2)

## A press that goes through the viewport as an input event (the title's buttons).
func ui_key(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await pframes(2)

func cfg_value(path: String, section: String, key: String, default: Variant = null) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or not cfg.has_section_key(section, key):
		return default
	return cfg.get_value(section, key)

func stamp(path: String) -> int:
	return int(FileAccess.get_modified_time(path)) if FileAccess.file_exists(path) else -1

func same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true

func target(pos: Vector3, scan_name: String, scan_text: String) -> Node3D:
	var t := StaticBody3D.new()
	t.set_script(Dummy)
	t.hp = 50
	t.as_enemy = false
	t.scan_name = scan_name
	t.scan_text = scan_text
	t.position = pos
	game.world.room_root(game.world.current).add_child(t)
	return t

func run() -> void:
	var own := [stamp(Controls.SETTINGS), stamp(T.FILE), stamp(OWN_SAVE)]
	check(Controls.settings_file != Controls.SETTINGS and T.file != T.FILE and SaveGame.path != OWN_SAVE,
		"the test has its own options, tuning and save files")
	if UiKit.art() != null:
		await hud_api("visor")
	else:
		note("the art files are missing: only the plain look can be tested")
	await hud_api("plain")
	await looks()
	await pause()
	await map()
	await title()
	check(same(own, [stamp(Controls.SETTINGS), stamp(T.FILE), stamp(OWN_SAVE)]), "the player's own options, tuning and save were left alone")
	for f: String in [T.file, Controls.settings_file, SaveGame.path, "user://test_build.txt"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

# ---------------------------------------------------------------- the HUD API, in one look
func hud_api(look: String) -> void:
	tag = "  [%s]" % look
	var visor := look == "visor"
	UiKit.set_hud_plain(not visor)
	await start({"room": "ta"}, ROOMS)
	var hud: Hud = game.hud
	var p := game.player
	var vis = hud.visor
	check(hud.look == look, "a new game starts in the look that was chosen" + tag)
	if visor:
		check(vis != null and vis.visible and vis.glass.visible and vis.frame.visible and hud.material == vis.element, "the helmet layer, its glass and its rim are up" + tag)
	else:
		check(vis == null and hud.material == null, "the helmet layer is not even built" + tag)
	await pframes(3)
	check(hud.frames_drawn > 0, "the HUD draws" + tag)

	# ---- message(): the room name on entry, lines queue, each expires
	check(hud.msg == "ROOM A" and hud.msg_shown == "ROOM A", "entering the first room posts its name" + tag)
	if visor:
		check(vis._msg_seen == "ROOM A" and vis._msg_area, "which the visor sets as an area name" + tag)
	else:
		check(hud._msg_seen == "ROOM A" and hud._msg_b == "", "which the plain look lays out as one line" + tag)
	for s: String in ["ONE", "TWO", "TWO", "THREE", "FOUR"]:
		hud.message(s)
	check(hud.msg == "FOUR", "msg is the line posted last" + tag)
	check(hud.msg_shown == "ROOM A", "the line on screen stays while others wait" + tag)
	check(same(hud.msg_queue, ["TWO", "THREE", "FOUR"]), "at most %d lines wait, the oldest is dropped, a repeat is not queued twice" % hud.MSG_WAITING + tag)
	check(await until(func(): return hud.msg_shown == "TWO", 120), "the next line takes over" + tag)
	var s0 := hud.spin
	check(await until(func(): return hud.msg_shown == "THREE", 120), "then the one after it" + tag)
	near(hud.spin - s0, hud.MSG_MIN, 0.12, "a line with others waiting is up for MSG_MIN seconds" + tag)
	check(await until(func(): return hud.msg_shown == "FOUR", 120) and hud.msg_queue.is_empty(), "the last line of the queue shows" + tag)
	await pframes(2)
	if visor:
		check(vis._msg_seen == "FOUR" and not vis._msg_area and vis._msg_b == "", "the visor lays it out as a plain message" + tag)
	await seconds(1.2)
	hud.message("FOUR")
	check(hud.msg_queue.is_empty() and hud.msg_shown == "FOUR" and hud.msg_t >= hud.MSG_TIME - 0.31, "the same line again just stays up longer" + tag)
	hud.message("")
	check(hud.msg == "" and hud.msg_shown == "FOUR", "an empty message changes nothing on screen" + tag)
	s0 = hud.spin
	check(await until(func(): return hud.msg_shown == "", 300), "the line expires" + tag)
	near(hud.spin - s0, hud.MSG_TIME - 0.3, 0.15, "after its time" + tag)
	hud.msg = "WRITTEN DIRECTLY"
	hud.msg_t = 0.4
	await pframes(3)
	check(hud.msg_shown == "WRITTEN DIRECTLY", "a script that writes msg and msg_t itself still gets its line" + tag)
	check(await until(func(): return hud.msg_shown == "", 60), "for the time it set" + tag)

	# ---- nothing going on: the visor keeps its picture
	if visor:
		await pframes(4)
		var n0 := [vis.energy.drawn, vis.weapons.drawn, vis.fixtures.drawn, vis.panels.drawn]
		var f0 := hud.frames_drawn
		await pframes(30)
		check(same(n0, [vis.energy.drawn, vis.weapons.drawn, vis.fixtures.drawn, vis.panels.drawn]) and hud.frames_drawn > f0,
			"a quiet visor paints none of its parts again (%d frames went by)" % (hud.frames_drawn - f0) + tag)

	# ---- tip: stays until cleared
	var fx0: int = vis.fixtures.drawn if visor else 0
	hud.tip = "Hold LT to lock on."
	await pframes(4)
	var one_line := 0.0
	if visor:
		check(vis._tip_seen == hud.tip and vis._tip_b == "" and vis.fixtures.drawn == fx0 + 1, "the lesson line is laid out and painted once" + tag)
	else:
		one_line = hud._tip_h
		check(not hud._tip_dirty and one_line > 0.0, "the lesson box is measured once" + tag)
	await seconds(0.5)
	check(hud.tip == "Hold LT to lock on.", "and stays" + tag)
	if visor:
		check(vis.fixtures.drawn == fx0 + 1, "without being painted again" + tag)
	hud.tip = LONG_TIP
	await pframes(4)
	if visor:
		if not check(vis._tip_b != "" and (vis._tip_a + " " + vis._tip_b).split(" ", false) == LONG_TIP.split(" ", false), "a long lesson takes two lines and loses no word" + tag):
			note("[%s] [%s] %.0f" % [vis._tip_a, vis._tip_b, vis._tip_w])
		check(vis._tip_w <= hud.size.x * 0.8 + 1.0, "both of them inside the screen" + tag)
	else:
		check(hud._tip_h > one_line * 1.5, "a long lesson makes the box taller" + tag)
	hud.tip = ""
	await pframes(4)
	check(hud.tip == "" and (not visor or vis._tip_key == ""), "cleared with an empty string" + tag)

	# ---- radio(): lines queue, each with its speaker and its own time
	hud.radio("COMMAND", "First line.", 0.6)
	hud.radio("PILOT", "Second line.", 0.6)
	check(hud.radio_queue.size() == 2 and hud.radio_text == "", "comms lines wait for the HUD's next frame" + tag)
	await pframes(4)
	check(hud.radio_speaker == "COMMAND" and hud.radio_text == "First line." and hud.radio_queue.size() == 1, "the first shows with its speaker" + tag)
	check(hud.radio_pages.size() == 1 and hud.radio_waiting() == 1, "one page, and one more line marked as waiting" + tag)
	var rev := hud.radio_rev
	s0 = hud.spin
	check(await until(func(): return hud.radio_speaker == "PILOT", 90), "the second speaker follows" + tag)
	near(hud.spin - s0, 0.6, 0.1, "after the first line's seconds" + tag)
	check(hud.radio_text == "Second line." and hud.radio_rev == rev + 1 and hud.radio_queue.is_empty(), "with its own text" + tag)
	check(await until(func(): return hud.radio_text == "", 90) and hud.radio_speaker == "", "the comms box empties after the last line" + tag)
	hud.radio("COMMAND", LONG_RADIO, 1.6)
	await pframes(4)
	var pages := hud.radio_pages.size()
	check(pages >= 2, "a long line is cut into pages (%d)" % pages + tag)
	check(" ".join(hud.radio_pages).split(" ", false) == LONG_RADIO.split(" ", false), "that together hold every word once" + tag)
	check(hud.radio_page_i == 0 and hud.radio_waiting() == pages - 1 and hud.radio_page_lines() >= 1, "it starts on the first page, the rest marked as waiting" + tag)
	check(await until(func(): return hud.radio_page_i == pages - 1, 150) and hud.radio_waiting() == 0, "and turns the pages by itself" + tag)
	hud.radio("PILOT", "Never shown.", 5.0)
	hud.clear_radio()
	await pframes(3)
	check(hud.radio_text == "" and hud.radio_speaker == "" and hud.radio_queue.is_empty() and hud.radio_t <= 0.0, "clear_radio() drops the line showing and the lines waiting" + tag)

	# ---- the countdown
	fired = 0
	hud.start_timer(0.6, "CORE BREACH", func(): fired += 1)
	check(hud.timer_running and is_equal_approx(hud.timer, 0.6) and hud.timer_label == "CORE BREACH", "start_timer() shows the countdown with its label" + tag)
	await seconds(0.3)
	check(hud.timer > 0.1 and hud.timer < 0.45 and fired == 0, "it counts down (%.2f left)" % hud.timer + tag)
	check(await until(func(): return fired > 0, 60), "at zero the callback is called" + tag)
	check(hud.timer == 0.0 and not hud.timer_running, "and the countdown stays on screen at zero" + tag)
	await seconds(0.3)
	check(fired == 1, "the callback is called once" + tag)
	hud.stop_timer()
	check(hud.timer < 0.0, "stop_timer() hides it" + tag)
	hud.start_timer(0.2, "", func(): fired += 1)
	check(hud.timer_label == "CORE BREACH", "no label given: the last one stays" + tag)
	hud.stop_timer()
	await seconds(0.4)
	check(fired == 1 and hud.timer < 0.0, "a stopped countdown calls nothing" + tag)
	hud.timer = 42.0
	await seconds(0.2)
	check(hud.timer == 42.0, "a script with its own clock may write timer: the HUD shows it and does not run it down" + tag)
	hud.timer = -1.0

	# ---- boss bar [TOM, playtest v29: bosses need a health bar]
	var boss_src := GDScript.new()
	boss_src.source_code = "extends Node\nvar hp := 20\nvar max_hp := 20\n"
	boss_src.reload()
	var boss := Node.new()
	boss.set_script(boss_src)
	add_child(boss)
	hud.show_boss("TEST WARDEN", boss)
	await pframes(3)
	check(hud.boss_name == "TEST WARDEN" and hud.boss_frac == 1.0, "show_boss(title, who): the bar is up and full" + tag)
	boss.hp = 10
	var drawn0: int = hud.frames_drawn
	await pframes(4)
	check(is_equal_approx(hud.boss_frac, 0.5) and hud.boss_trail > 0.5 and hud.boss_trail < 1.0, "it follows who.hp, with a pale trail running down behind it (%.2f)" % hud.boss_trail + tag)
	check(hud.frames_drawn > drawn0, "and is drawn" + tag)
	await seconds(2.0)
	check(is_equal_approx(hud.boss_trail, 0.5), "the trail catches up" + tag)
	boss.hp = 0
	await seconds(0.5)
	check(hud.boss_name != "" and hud.boss_frac == 0.0, "at zero the empty bar stays a moment" + tag)
	await seconds(1.5)
	check(hud.boss_name == "", "then takes itself away" + tag)
	boss.hp = 20
	hud.show_boss("TEST WARDEN", boss)
	boss.free()
	await seconds(1.8)
	check(hud.boss_name == "", "a boss that is freed takes the bar with it" + tag)
	hud.show_boss("BY HAND")
	hud.set_boss(0.25)
	await seconds(1.8)
	check(hud.boss_name == "BY HAND" and is_equal_approx(hud.boss_frac, 0.25), "show_boss(title) + set_boss(fraction): driven by hand, it stays" + tag)
	hud.start_timer(30.0, "CORE BREACH")
	await pframes(4)
	hud.stop_timer()
	hud.hide_boss()
	check(hud.boss_name == "", "hide_boss() removes it" + tag)

	# ---- warn(): while called
	for i in 12:
		hud.warn("HEAT DAMAGE")
		await get_tree().physics_frame
	check(hud.warn_text == "HEAT DAMAGE" and hud.warn_alpha() == 1.0, "a warning is at full strength while it is called every frame" + tag)
	s0 = hud.spin
	check(await until(func(): return hud.warn_alpha() <= 0.0, 90), "and goes when the calls stop" + tag)
	near(hud.spin - s0, hud.WARN_HOLD + hud.WARN_FADE, 0.08, "after a short hold and fade" + tag)

	# ---- hurt(), drain(), alarm
	hud.hurt()
	check(hud.hurt_flash == hud.HURT_TIME, "hurt() starts the hit flash" + tag)
	await pframes(3)
	if visor:
		check(float(vis._gmat.get_shader_parameter("damage")) > 0.3 and not hud._hurt_fx.visible, "on the visor's glass" + tag)
	else:
		check(hud._hurt_fx.visible, "at the screen edge" + tag)
	check(await until(func(): return hud.hurt_flash <= 0.0, 60), "which fades" + tag)
	await pframes(3)
	check(not hud._hurt_fx.visible and (not visor or float(vis._gmat.get_shader_parameter("damage")) == 0.0), "to nothing" + tag)
	hud.drain()
	await pframes(3)
	check(hud._drain_fx.visible, "drain() pulses the screen edge" + tag)
	check(await until(func(): return not hud._drain_fx.visible, 90), "for half a second" + tag)
	if visor:
		hud.alarm = true
		await seconds(0.3)
		check(vis._alarm_k > 0.3, "alarm: the rim sweeps amber" + tag)
		hud.alarm = false
		check(await until(func(): return vis._alarm_k <= 0.0, 90), "and stops" + tag)

	# ---- energy, missiles and beam follow the player
	var e0: int = vis.energy.drawn if visor else 0
	p.energy = 57
	await pframes(4)
	check(hud.e_cur == 57 and hud.e_full == 0 and hud.e_total == p.tanks, "energy read-out follows the player" + tag)
	if visor:
		check(vis.energy.drawn > e0 and vis._e_cur == 57, "and the gauge is painted again" + tag)
	p.add_energy_tank()
	await pframes(4)
	check(hud.e_total == 1 and hud.e_full == 1 and hud.e_cur == p.energy - T.tank_energy, "an energy tank shows as a full reserve" + tag)
	p.energy = 20
	await pframes(4)
	check(hud.energy_low() and hud.e_full == 0 and hud.e_cur == 20, "under %d with no reserve: energy is low" % T.low_energy + tag)
	if visor:
		e0 = vis.energy.drawn
		await pframes(6)
		check(vis._e_low and vis.energy.drawn > e0, "the low gauge keeps pulsing" + tag)
	p.energy = p.max_energy
	await pframes(4)
	check(not hud.energy_low() and hud.e_full == 1, "refilled: no longer low" + tag)
	var w0: int = vis.weapons.drawn if visor else 0
	p.missiles = 3
	await pframes(4)
	check(hud.m_cur == 3 and hud.m_max == p.max_missiles, "missile counter follows the player" + tag)
	var cap := p.max_missiles
	p.add_missiles(5)
	await pframes(4)
	check(hud.m_max == cap + 5 and hud.m_cur == cap + 5, "an expansion raises both numbers" + tag)
	check(hud.msg.begins_with("MISSILE EXPANSION"), "and is announced" + tag)
	if visor:
		check(vis.weapons.drawn >= w0 + 2, "the counter is painted again for each change" + tag)
	check(hud.beam_i == 0 and p.beam == 0, "the dial starts on the first beam" + tag)
	await tap("beam_right")
	await pframes(4)
	check(p.beam == 1 and hud.beam_i == 1, "the beam dial follows a switch made on the right stick" + tag)
	if visor:
		check(vis._g_beam == 1, "and the charge glow takes the beam's colour" + tag)
	await tap("beam_up")
	await pframes(4)
	check(p.beam == 0 and hud.beam_i == 0, "and back" + tag)

	# ---- the scan result: opened by a real scan, closed by letting go
	put(Vector3(3, 0.05, 6), 0.0)
	var box := target(Vector3(3, 1.65, 0), "TEST CRATE", "A crate. It is full of smaller crates.")
	await frames(4)
	await tap("visor_scan")
	await seconds(0.4)
	check(p.visor == "scan" and hud.scan_markers >= 1 and hud.reticle.begins_with("scan"), "scan visor: the scan point is marked" + tag)
	if visor:
		check(vis._scan_k > 0.9 and float(vis._gmat.get_shader_parameter("scan")) > 0.9, "and the glass turns to its scan tint" + tag)
	press("lock")
	check(await until(func(): return game.scan_open, 300), "holding LT on it reads it" + tag)
	await pframes(4)
	check(hud.scan_title == "TEST CRATE" and hud.scan_body == "A crate. It is full of smaller crates.", "the result shows its title and text" + tag)
	check(hud.scan_cat == "Creatures" and hud.scan_new, "with its logbook heading, marked as a new entry" + tag)
	check(get_tree().paused, "the game holds while the result is up" + tag)
	check(await until(func(): return hud._scan_k >= 1.0, 60), "the panel still opens (the HUD keeps drawing)" + tag)
	await pframes(3)
	if visor:
		check(vis._scan_key == "TEST CRATE" and vis._scan_seen_t == "TEST CRATE" and vis._scan_b != "", "the visor has laid the panel out" + tag)
		var pn: int = vis.panels.drawn
		await pframes(10)
		check(vis.panels.drawn == pn, "and leaves it alone once it is open" + tag)
	else:
		check(not hud._scan_dirty and hud._scan_h > 0.0, "the plain look has measured the panel" + tag)
	release("lock")
	check(await until(func(): return not game.scan_open, 120), "letting go of LT closes it" + tag)
	check(hud.scan_title == "" and not get_tree().paused, "and the game goes on" + tag)
	hud.show_scan("A TITLE", "A body.", "Research", true)
	check(hud.scan_title == "A TITLE" and hud.scan_body == "A body." and hud.scan_cat == "Research" and hud.scan_new, "show_scan() sets the panel directly" + tag)
	await pframes(3)
	hud.hide_scan()
	await pframes(3)
	check(hud.scan_title == "" and hud._scan_k == 0.0, "hide_scan() closes it" + tag)
	await tap("visor_combat")
	box.queue_free()
	await frames(3)
	check(p.visor == "combat" and not hud.reticle.begins_with("scan"), "back in the combat visor" + tag)

	# ---- the next room's name; a line too long for one row
	put(Vector3(0, 0.1, -6), 0.0)
	game.world.doors["TAB"].hit(1, "pulse")
	await seconds(0.2)
	put(Vector3(0, 0.1, -20))
	check(await until(func(): return game.current == "tb", 180), "through the door into the next room" + tag)
	check(hud.msg == "ROOM B", "entering a room posts its name" + tag)
	check(await until(func(): return hud.msg_shown == "ROOM B", 400), "and it gets its turn on screen" + tag)
	hud.message(LONG_MSG)
	check(await until(func(): return hud.msg_shown == LONG_MSG, 120), "a long line waits its turn too" + tag)
	await pframes(4)
	var a: String = vis._msg_a if visor else hud._msg_a
	var b: String = vis._msg_b if visor else hud._msg_b
	if not check(a != "" and b != "" and (a + " " + b).split(" ", false) == LONG_MSG.split(" ", false), "and is set in two lines, every word kept" + tag):
		note("[%s] [%s]" % [a, b])
	check(hud.frames_drawn > 0 and is_instance_valid(p), "the look drew all of it" + tag)

# ---------------------------------------------------------------- switching looks while the game runs
func looks() -> void:
	tag = ""
	if UiKit.art() == null:
		return
	UiKit.set_hud_plain(false)
	await start({"room": "ta"}, ROOMS)
	var hud: Hud = game.hud
	hud.set_look("plain")
	await pframes(3)
	hud.set_look("visor")
	await pframes(3)
	var nodes := hud.find_children("*", "", true, false).size()
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var kids := hud.get_child_count()
	var layer_kids := hud.visor.get_child_count()
	var ok := true
	for i in 8:
		var want := "plain" if i % 2 == 0 else "visor"
		if i < 4:
			hud.set_look(want)
		else:
			UiKit.choose_hud_plain(want == "plain")     # what the Options row and the title do
		var f0 := hud.frames_drawn
		await pframes(4)
		var v := want == "visor"
		ok = ok and hud.look == want and hud.visor.visible == v and hud.visor.glass.visible == v and hud.visor.frame.visible == v \
			and (hud.material != null) == v and hud.frames_drawn > f0 and (i < 4 or UiKit.hud_plain() == (not v))
	check(ok, "eight switches: each time the right layers are up and the HUD draws")
	check(hud.look == "visor" and not UiKit.hud_plain(), "ending in the visor look")
	check(hud.find_children("*", "", true, false).size() == nodes and hud.get_child_count() == kids and hud.visor.get_child_count() == layer_kids,
		"no node of the HUD is made or lost by switching (%d nodes)" % nodes)
	check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == orphans, "and none is left outside the tree")
	# What the HUD is showing belongs to the HUD, not to a look.
	hud.tip = "A lesson."
	hud.radio("COMMAND", "A line.", 30.0)
	hud.start_timer(30.0, "A CLOCK")
	hud.message("A MESSAGE")
	await pframes(4)
	hud.set_look("plain")
	await pframes(4)
	check(hud.tip == "A lesson." and hud.radio_text == "A line." and hud.timer > 29.0 and hud.msg_shown != "", "tip, comms, countdown and message carry over to the other look")
	hud.set_look("visor")
	await pframes(4)
	check(hud.visor._tip_seen == "A lesson." and hud.radio_speaker == "COMMAND" and hud.timer_running, "and back")
	hud.tip = ""
	hud.clear_radio()
	hud.stop_timer()
	# Without the art files "visor" means plain.
	UiKit.set_art_off(true)
	hud.set_look("visor")
	check(hud.look == "plain" and not hud.visor.visible and UiKit.hud_look_name() == "PLAIN", "with the art files missing the visor look falls back to plain")
	await pframes(3)
	UiKit.set_art_off(false)
	hud.set_look("visor")
	await pframes(3)
	check(hud.look == "visor" and hud.visor.visible, "and comes back with them")

# ---------------------------------------------------------------- the pause screen
func pause() -> void:
	tag = ""
	var art := UiKit.art() != null
	UiKit.set_hud_plain(false)
	await start({"room": "ta"}, ROOMS)
	var hud: Hud = game.hud
	var p := game.player
	var pv = game.pause_view
	State.logbook["a"] = LoreDB.entry("journal_believer_1")
	State.logbook["b"] = LoreDB.entry("icon_orders_1")
	State.logbook["d"] = {"cat": "Crusader Records", "title": "Long Entry", "text": " ".join(range(40).map(func(i): return "Line %d of a long report that has to scroll, because nobody on this ship could keep a log short." % (i + 1)))}
	hud.start_timer(30.0, "TEST CLOCK")
	await frames(5)
	check(not pv.visible and not get_tree().paused and hud.visible, "the game starts unpaused")

	await ptap("menu")
	check(pv.visible and get_tree().paused and pv.page == "main" and pv.sel == 0, "Start opens the pause screen on Resume and holds the game")
	check(not hud.visible, "the HUD is hidden under it")
	var was := [p.global_position, State.play_time, hud.timer, hud.spin]
	press("move_left")
	await seconds(0.4)
	release("move_left")
	await pframes(2)
	check(p.global_position == was[0] and State.play_time == was[1] and hud.timer == was[2] and hud.spin == was[3],
		"meanwhile the player, the play time, the countdown and the HUD's clock stand still")
	check(same(pv._rows.map(func(r): return r[1]), ["resume", "map", "book", "tuning", "options", "quit"]), "the first page lists Resume, Map, Logbook, Tuning, Options, Quit")

	# ---- map page
	await ptap("move_back")
	check(pv.sel == 1, "down moves the selection")
	await ptap("fire")
	check(pv.page == "map" and pv.map.visible and same(pv.map.room_ids(), ["ta"]), "A opens the Map page, which shows the room visited")
	await ptap("jump")
	check(pv.page == "main" and pv.sel == 1 and not pv.map.visible, "B goes back to the row it came from")

	# ---- logbook and its reading page
	await ptap("move_back")
	await ptap("fire")
	check(pv.page == "book" and pv._rows[pv.sel][1] == "entry", "Logbook opens on its first entry, not on a heading")
	check(pv._rows.filter(func(r): return r[1] == "header").size() == 3 and pv._rows.filter(func(r): return r[1] == "entry").size() == 3, "three entries under their three headings")
	check(pv._entry.get("title", "") == pv._rows[pv.sel][0] and pv._para != null, "the selected entry is laid out beside the list")
	var seen := [pv._rows[pv.sel][0]]
	for i in 6:
		if pv._rows[pv.sel][0] == "Long Entry":
			break
		await ptap("move_back")
		seen.append(pv._rows[pv.sel][0])
	check(pv._rows[pv.sel][0] == "Long Entry" and pv._rows[pv.sel][1] == "entry" and pv._entry.get("title", "") == "Long Entry", "down steps from entry to entry over the headings (%s)" % ", ".join(seen))
	await ptap("fire")
	await pframes(3)
	check(pv.page == "entry" and pv._line0 == 0 and pv._para.get_line_count() > pv._lines_fit, "A opens the reading page of an entry longer than the page")
	await ptap("move_back")
	check(pv._line0 == 1, "down scrolls it by a line")
	press("move_back")
	await seconds(1.0)
	release("move_back")
	await pframes(2)
	check(pv._line0 > 5 and pv._line0 <= pv._para.get_line_count() - pv._lines_fit, "holding down keeps scrolling, never past the end (line %d)" % pv._line0)
	await ptap("move_forward")
	await ptap("jump")
	check(pv.page == "book", "B leaves the reading page")
	await ptap("jump")
	check(pv.page == "main" and pv.sel == 2, "and B again the logbook")

	# ---- tuning
	await ptap("move_back")
	await ptap("fire")
	check(pv.page == "tuning" and pv.sel == 0 and pv._rows[0][2][0] == "walk_speed" and pv._rows.size() == T.TUNABLE.size() + 1, "Tuning lists every tunable value and a reset row")
	var def := T.default_of("walk_speed")
	check(T.walk_speed == def and pv.changed_count() == 0 and not pv._rows[0][4], "tests start on the defaults")
	await ptap("move_right")
	near(T.walk_speed, def + 0.5, 0.001, "right raises the value by its step, at once")
	check(pv.changed_count() == 1 and pv._rows[0][4] and pv._rows[0][3] == "%.1f" % (def + 0.5), "the row shows the new value and is marked as changed")
	near(float(cfg_value(T.file, "tweaks", "walk_speed", -1.0)), def + 0.5, 0.001, "and it is kept in the tuning file (the test's)")
	await ptap("move_left")
	await ptap("move_left")
	near(T.walk_speed, def - 0.5, 0.001, "left lowers it")
	press("move_left")
	await seconds(1.6)
	release("move_left")
	await pframes(2)
	near(T.walk_speed, 4.0, 0.001, "held, it repeats and stops at the lowest value allowed")
	await ptap("move_back")
	await ptap("move_right")
	near(T.turn_speed, T.default_of("turn_speed") + 0.1, 0.001, "a second value changed")
	check(pv.changed_count() == 2, "two values are off their defaults")
	await ptap("move_forward")
	await ptap("move_forward")
	check(pv._rows[pv.sel][1] == "reset", "up from the first row wraps to Reset")
	await ptap("fire")
	check(T.walk_speed == def and T.turn_speed == T.default_of("turn_speed") and pv.changed_count() == 0, "Reset puts every value back to its default")
	check(cfg_value(T.file, "tweaks", "walk_speed") == null and cfg_value(T.file, "tweaks", "turn_speed") == null, "and the tuning file holds no override")
	await ptap("jump")
	check(pv.page == "main" and pv.sel == 3, "B leaves Tuning")

	# ---- options
	await ptap("move_back")
	await ptap("fire")
	check(pv.page == "options" and pv._rows[0][1] == "invert" and pv._rows.size() == (2 if art else 1), "Options: free look, and the visor look when there is one to choose")
	var inv: bool = Controls.invert_y
	await ptap("fire")
	check(Controls.invert_y == (not inv) and pv._rows[0][3] == ("INVERTED" if not inv else "NORMAL"), "A flips free look and the row says so")
	check(cfg_value(Controls.settings_file, "controls", "invert_y", inv) == (not inv), "the options file (the test's) has it")
	Controls.invert_y = inv
	Controls.load_settings()
	check(Controls.invert_y == (not inv), "and it is read back from there")
	await ptap("move_right")
	check(Controls.invert_y == inv and cfg_value(Controls.settings_file, "controls", "invert_y", not inv) == inv, "right flips it back, in the file too")
	if art:
		await ptap("move_back")
		check(pv._rows[pv.sel][1] == "visor" and pv._rows[1][3] == "FULL", "the Visor row says Full")
		await ptap("fire")
		check(UiKit.hud_plain() and hud.look == "plain" and pv._rows[1][3] == "PLAIN", "A makes it Plain and the running HUD switches")
		check(cfg_value(Controls.settings_file, "video", "hud_plain", false) == true, "the options file has it")
		UiKit.reload_settings()
		check(UiKit.hud_plain(), "and it is read back from there")
		await ptap("move_left")
		check(not UiKit.hud_plain() and hud.look == "visor" and cfg_value(Controls.settings_file, "video", "hud_plain", true) == false, "left makes it Full again, in the file too")
	await ptap("jump")
	check(pv.page == "main" and pv.sel == 4, "B leaves Options")

	# ---- quit asks first
	await ptap("move_back")
	await ptap("fire")
	check(pv.page == "quit" and pv.sel == 0 and pv._rows[0][1] == "cancel" and pv._rows[1][1] == "quit_yes", "Quit to title asks first, with Stay selected")
	await ptap("fire")
	check(pv.page == "main" and pv.sel == 5 and get_tree().paused and is_instance_valid(game), "Stay goes back to the pause screen")
	await ptap("move_back")
	check(pv.sel == 0, "down from the last row wraps to the first")

	# ---- closing
	await ptap("jump")
	check(await until(func(): return not get_tree().paused, 30), "B on the first page resumes the game")
	check(not pv.visible and hud.visible, "the pause screen is gone and the HUD is back")
	var t1: float = hud.timer
	await seconds(0.3)
	check(hud.timer < t1 - 0.2, "the countdown runs again")
	await ptap("menu")
	check(pv.visible and get_tree().paused and pv.page == "main" and pv.sel == 0, "Start opens it again, on its first page")
	await ptap("move_back")
	await ptap("move_back")
	await ptap("fire")
	check(pv.page == "book", "into a page")
	await ptap("menu")
	check(not pv.visible and not get_tree().paused and hud.visible, "Start closes it from any page")
	hud.stop_timer()

# ---------------------------------------------------------------- the map
func map() -> void:
	tag = ""
	UiKit.set_hud_plain(false)
	await start({"room": "ta"}, ROOMS)
	var hud: Hud = game.hud
	var mv = game.map_view
	await frames(5)
	check(not mv.visible, "the map is closed while playing")
	await ptap("map")
	check(mv.visible and get_tree().paused and not hud.visible, "RB opens the map, holds the game and hides the HUD")
	check(same(mv.room_ids(), ["ta"]), "only the room that was visited is on it")
	check(same(mv.door_ids(), ["TAB"]), "with its door, and no door of rooms not seen")
	near(mv.zoom, mv.fit_zoom, 0.0001, "it opens fitted to the area")
	await ptap("jump")
	check(not mv.visible and not get_tree().paused and hud.visible, "B closes it")

	# ---- a second room
	put(Vector3(0, 0.1, -6), 0.0)
	game.world.doors["TAB"].hit(1, "pulse")
	await seconds(0.2)
	put(Vector3(0, 0.1, -20))
	check(await until(func(): return game.current == "tb", 180), "into the second room")
	put(Vector3(3, 0.1, -17), 0.6)
	await frames(3)
	await ptap("map")
	var rooms: Array = mv.room_ids()
	rooms.sort()
	var doors: Array = mv.door_ids()
	doors.sort()
	check(same(rooms, ["ta", "tb"]), "now both visited rooms are on the map, and not the third")
	check(same(doors, ["TAB", "TBC"]), "and the door on to the room not yet seen")
	var all_seen: bool = not mv._boxes.is_empty()
	for box: Array in mv._boxes:
		all_seen = all_seen and State.visited.has(box[2])
	check(all_seen, "every wall drawn belongs to a visited room (%d boxes)" % mv._boxes.size())
	check(mv.area == "gym", "the map is of the area the player is in")

	# ---- doors: colour by what opens them, a mark when a story flag holds them shut
	var tab: Dictionary = RoomDB.doors["TAB"]
	var tbc: Dictionary = RoomDB.doors["TBC"]
	check(mv.door_color(tab) == mv.skin.door_beam and mv.door_color(tbc) == mv.skin.door_missile and mv.skin.door_beam != mv.skin.door_missile,
		"a beam door and a missile door have their own colours")
	check(not mv.door_locked(tab) and not mv.door_locked(tbc), "neither is locked")
	tbc.lock = "t_never"
	check(mv.door_locked(tbc) and not mv.door_locked(tab), "a door behind a story flag gets the locked mark")
	var f0: int = mv.frames_drawn
	await pframes(4)
	check(mv.frames_drawn > f0, "and the map draws it")
	State.set_flag("t_never")
	check(not mv.door_locked(tbc), "until the flag is set")
	State.set_flag("t_never", false)
	tbc.lock = ""

	# ---- zoom and pan stay inside their limits
	var fit: float = mv.fit_zoom
	press("free_aim")
	await seconds(0.3)
	check(mv.zoom > fit * 1.3, "RT zooms in (%.1f x)" % (mv.zoom / fit))
	mv.zoom = fit * 7.5
	await seconds(0.3)
	release("free_aim")
	near(mv.zoom, fit * 8.0, 0.0001, "and stops at eight times the fitted view")
	press("lock")
	await seconds(0.3)
	check(mv.zoom < fit * 6.5, "LT zooms out")
	mv.zoom = fit * 0.55
	await seconds(0.3)
	release("lock")
	near(mv.zoom, fit * 0.5, 0.0001, "and stops at half the fitted view")
	var mid: Vector2 = (mv._lo + mv._hi) * 0.5
	check(mv.pan.is_equal_approx(mid), "the view starts on the middle of the area")
	press("move_right")
	press("move_back")
	await seconds(1.2)
	release("move_right")
	release("move_back")
	check(mv.pan.is_equal_approx(mv._hi), "the stick pans it, no further than the area's far corner")
	press("move_left")
	press("move_forward")
	await seconds(1.5)
	release("move_left")
	release("move_forward")
	check(mv.pan.is_equal_approx(mv._lo), "nor past the near one")
	await ptap("map")
	check(not mv.visible and not get_tree().paused, "RB closes the map")
	await ptap("map")
	check(is_equal_approx(mv.zoom, mv.fit_zoom) and mv.pan.is_equal_approx(mid), "opened again it is fitted and centred again")
	await ptap("map")

	# ---- the pause screen's Map page is the same map
	await ptap("menu")
	await ptap("move_back")
	await ptap("fire")
	var prooms: Array = game.pause_view.map.room_ids()
	prooms.sort()
	check(game.pause_view.page == "map" and same(prooms, ["ta", "tb"]), "the pause screen's Map page shows the same rooms")
	await ptap("menu")
	check(not get_tree().paused, "and Start leaves it")

# ---------------------------------------------------------------- the title menu
func open_menu() -> Control:
	var m: Control = load("res://menu.tscn").instantiate()
	m.go_to_game = false          # Game.boot is set, the scene stays
	add_child(m)
	await pframes(4)
	return m

## Move the focus to an entry with the pad and press A.
func choose(m: Control, id: String) -> bool:
	for i in m.buttons.size() + 1:
		if get_viewport().gui_get_focus_owner() == m.button(id):
			await ui_key("ui_accept")
			return true
		await ui_key("ui_down")
	return false

func title() -> void:
	tag = ""
	UiKit.set_hud_plain(false)
	check(game.save_game() and SaveGame.exists(), "a save was written (to the test's file)")
	game.queue_free()
	game = null
	await frames(3)
	get_tree().paused = false
	var art := UiKit.art() != null
	var has_new := ResourceLoader.exists("res://scripts/prologue/boot.gd")
	var tail: Array = ["hub", "invert"]
	if art:
		tail.append("visor")
	if has_new:
		tail.push_front("new")

	# ---- with a save
	var m: Control = await open_menu()
	check(m.get_script().resource_path == "res://engine/ui/menu.gd", "menu.tscn runs engine/ui/menu.gd")
	check(same(m.ids, ["continue"] + tail), "with a save: Continue first, then %s" % ", ".join(tail))
	check(not m.ids.has("showcase") and m.buttons.all(func(b: Button): return not b.text.to_lower().contains("showcase")), "no art showcase entry")
	check(get_viewport().gui_get_focus_owner() == m.button("continue"), "the first entry has the focus")
	Game.boot = {"stale": true}
	check(await choose(m, "continue") and same([Game.boot], [{"load": true}]), "Continue sets Game.boot to load the save")
	check(await choose(m, "hub") and Game.boot.is_empty(), "Test hub sets an empty Game.boot")
	check(is_instance_valid(m) and m.is_inside_tree(), "(the test keeps the menu from changing scene)")
	if has_new:
		Game.boot = {"stale": true}
		check(await choose(m, "new") and same([Game.boot], [load(m.PROLOGUE).boot()]), "New Game sets the prologue's boot")
	else:
		check(m.button("new") == null, "no New Game while the prologue is not in the build")

	# ---- the two options flip, say so and are kept
	var inv: bool = Controls.invert_y
	check(m.button("invert").text == "FREE LOOK:  " + ("INVERTED" if inv else "NORMAL"), "the free look entry says how it is set")
	check(await choose(m, "invert") and Controls.invert_y == (not inv), "choosing it flips free look")
	check(m.button("invert").text == "FREE LOOK:  " + ("INVERTED" if not inv else "NORMAL"), "its label follows")
	check(cfg_value(Controls.settings_file, "controls", "invert_y", inv) == (not inv), "and the options file (the test's) has it")
	check(await choose(m, "invert") and Controls.invert_y == inv and cfg_value(Controls.settings_file, "controls", "invert_y", not inv) == inv, "again: back, in the file too")
	if art:
		check(m.button("visor").text == "VISOR:  FULL", "the visor entry says Full")
		check(await choose(m, "visor") and UiKit.hud_plain() and m.button("visor").text == "VISOR:  PLAIN", "choosing it makes it Plain")
		check(cfg_value(Controls.settings_file, "video", "hud_plain", false) == true, "and the options file has it")
		UiKit.reload_settings()
		check(UiKit.hud_plain(), "which is what the next game reads")
		check(await choose(m, "visor") and not UiKit.hud_plain() and m.button("visor").text == "VISOR:  FULL"
			and cfg_value(Controls.settings_file, "video", "hud_plain", true) == false, "again: Full, in the file too")
	else:
		check(m.button("visor") == null, "no visor entry without the art files")

	# ---- the list wraps
	m.buttons[0].grab_focus()
	await pframes(2)
	await ui_key("ui_up")
	check(get_viewport().gui_get_focus_owner() == m.buttons[m.buttons.size() - 1], "up from the first entry goes to the last")
	await ui_key("ui_down")
	check(get_viewport().gui_get_focus_owner() == m.buttons[0], "and down from the last to the first")

	# ---- the build tag
	check(m.build_tag == m.read_build_tag(m.BUILD_FILE), "the build tag is what build.txt says (\"%s\")" % m.build_tag)
	var f := FileAccess.open("user://test_build.txt", FileAccess.WRITE)
	f.store_string("  build 0412  a1b2c3d  \nsecond line\n")
	f.close()
	check(m.read_build_tag("user://test_build.txt") == "build 0412  a1b2c3d", "read_build_tag(): the first line, trimmed")
	check(m.read_build_tag("user://no_such_file.txt") == "", "and nothing when the file is not there")
	check(m.frames_drawn > 0, "the title draws")
	m.queue_free()
	await frames(3)

	# ---- without a save
	SaveGame.erase()
	m = await open_menu()
	check(not SaveGame.exists() and m.button("continue") == null and same(m.ids, tail), "without a save there is no Continue")
	check(get_viewport().gui_get_focus_owner() == m.buttons[0], "and the first entry left has the focus")
	m.queue_free()
	await frames(3)
