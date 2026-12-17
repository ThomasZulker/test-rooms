extends "res://tests/pro_base.gd"
## The prologue's director (scripts/prologue/director.gd), stage by stage: the
## start kit, the tips and radio lines of each room, the sanctuary scene (played
## and skipped), the boss's entrance, the escape and its clock, the scene
## outside, the ritual, the fall and the waking. The rooms' own routes are
## tested by the room tests; here the player is put where each stage begins.
const Director := preload("res://scripts/prologue/director.gd")
const Boot := preload("res://scripts/prologue/boot.gd")
const S := preload("res://scripts/prologue/script.gd")

var d: Node

func L(room_id: String, x: float, y: float, z: float) -> Vector3:
	return P.origin(room_id) + Vector3(x, y, z)

func tip() -> String:
	return d._tip

func story(room_id: String, flags := {}) -> void:
	boot_extra = {"powers": Boot.KIT.duplicate(), "director": "res://scripts/prologue/director.gd"}
	await start(room_id, flags)
	d = g.director
	await frames(5)

func until(cond: Callable, timeout := 20.0) -> bool:
	var n := int(timeout * 60.0)
	while n > 0:
		if cond.call():
			return true
		await frames(1)
		n -= 1
	return false

func said(key: String) -> bool:
	return d._said.has(key)

func _ready() -> void:
	Director.quick = true
	Director.haste = 0.12
	# ================= the start =================
	await story("lv_bay")
	check(d != null and d.game == g, "the director is running")
	if d == null:
		finish()
		return
	for k: String in ["pulse", "charge", "scan", "missile", "morph", "bomb", "grapple", "varia"]:
		check(pl.has_power(k), "start kit has '%s'" % k)
	for k: String in ["arc", "frost", "ember", "boost", "double_jump", "deep"]:
		check(not pl.has_power(k), "start kit has no '%s'" % k)
	check(g.logbook.has("ledger_7781") and g.logbook["ledger_7781"].cat == "Bounty Ledger", "the contract is in the logbook under Bounty Ledger")
	put(P.pt("lv_bay", "bay_start"), PI)
	await frames(20)
	check(said("bay_start") and d.ui.talking(), "Oss opens on the radio")
	check(tip() == "bay_turn" and g.hud.tip.contains("Left stick"), "first tip: walk and turn ('%s')" % g.hud.tip)
	put(L("lv_bay", 0, 0.1, 14), 0.0)
	await frames(20)
	check(said("bay_seals"), "Oss remarks on the seals when you come up to them")
	check(tip() == "bay_lock", "tip: lock on and fire (%s)" % tip())
	State.take("lv_bay:seal0")
	State.take("lv_bay:seal1")
	await frames(10)
	check(tip() == "bay_look", "two seals down: tip is free look for the top seal (%s)" % tip())
	State.take("lv_bay:seal2")
	await frames(10)
	check(tip() == "bay_scan", "seals down: tip is the scan visor (%s)" % tip())
	State.take("lv_bay:cycle")
	g.set_flag("lv_bay_open")
	await frames(10)
	check(tip() == "bay_hatch", "hatch released: tip is shoot the hatch (%s)" % tip())
	Controls.using_pad = false
	d._set_tip("bay_lock")
	check(g.hud.tip.contains("Right mouse") and not g.hud.tip.contains("{"), "tips name keyboard keys when there is no pad ('%s')" % g.hud.tip)
	Controls.using_pad = true
	# ================= nave, hold, undercroft, wound =================
	d._goto("lv_nave", L("lv_nave", 0, 0.1, -3), 0.0)
	await frames(20)
	check(said("nave_enter"), "nave: Oss speaks on entering")
	check(tip() == "nave_dark", "nave: tip points at the ward console (%s)" % tip())
	g.set_flag("lv_power")
	await frames(10)
	check(said("nave_power") and tip() == "nave_port", "power restored: Oss gives the way round, tip names the port door (%s)" % tip())
	d._goto("lv_hold", L("lv_hold", -11.5, 0.1, -30), PI / 2)
	await frames(20)
	check(said("hold_enter") and tip() == "hold_crates", "hold: Oss speaks, tip is about the canisters (%s)" % tip())
	g.set_flag("lv_hold_trap")
	var fight: Node = node("lv_hold", "HoldFight")
	check(fight != null, "the hold fight node is there")
	if fight:
		fight.fighting = true
		await frames(10)
		check(tip() == "hold_wave%d" % clampi(fight.wave, 1, 3), "hold: the tip follows the wave (%s, wave %d)" % [tip(), fight.wave])
		fight.fighting = false
	g.set_flag("lv_hold_clear")
	await frames(10)
	check(said("hold_trap") and said("hold_clear") and tip() == "hold_out", "hold cleared: Oss and the tip say so (%s)" % tip())
	d._goto("lv_crawl", L("lv_crawl", -24.6, -5.9, -51.7), PI / 2)
	await frames(20)
	check(said("crawl_enter") and tip() == "crawl_ball", "undercroft: tip is ball form at the conduit mouth (%s)" % tip())
	await morph(true)
	put(L("lv_crawl", -27.6, -5.9, -52), PI / 2)
	await frames(15)
	check(tip() == "crawl_bomb", "in the conduit at the grate: tip is the ball bomb (%s)" % tip())
	State.take("lv_crawl:grate1")
	put(L("lv_crawl", -30.9, -5.9, -55.5), 0.0)
	await frames(15)
	check(tip() == "crawl_jump", "at the step: tip is the bomb jump (%s)" % tip())
	put(L("lv_crawl", -11, -4.9, -58.4), 0.0)
	await frames(15)
	check(tip() == "crawl_stand", "out of the conduit: tip is stand up (%s)" % tip())
	await morph(false)
	d._goto("lv_breach", L("lv_breach", -26.6, 1.7, -68.0), 0.0)
	await frames(20)
	check(said("breach_enter") and tip() == "breach_swing", "the wound: tip is the grapple swing (%s)" % tip())
	put(L("lv_breach", -36.0, 0.1, -79.4), 0.0)
	await frames(15)
	check(tip() == "breach_heat", "island B: tip is the heat (%s)" % tip())
	# ================= the sanctuary scene, played =================
	d._goto("lv_chapel", L("lv_chapel", -6, 0.1, -74), -PI / 2)
	await frames(20)
	check(node("lv_chapel", "Cade") != null and node("lv_chapel", "Brand") != null, "Cade and the tablet are in the sanctuary")
	check(d.scene == "" and not g.flag("lv_met"), "nothing starts at the door")
	check(door("DL6").is_locked(), "DL6 is locked before the scene")
	put(L("lv_chapel", -2.6, 0.1, -76.2), -PI / 2)
	await frames(10)
	check(d.scene == "chapel" and pl.cutscene, "walking up to Cade starts the scene")
	check(g.flag("lv_met"), "lv_met is set as it starts")
	var saw_readers := [false]
	var saw_open := [false]
	await until(func():
		if node("lv_chapel", "SceneReader0") != null:
			saw_readers[0] = true
		if door("DL6") != null and door("DL6").is_open:
			saw_open[0] = true
		return d.scene == "", 40.0)
	check(d.scene == "", "the scene ends")
	check(saw_readers[0] and saw_open[0], "the Readers came in by the hatch (readers %s, hatch open %s)" % [saw_readers[0], saw_open[0]])
	check(g.flag("lv_taken"), "lv_taken is set")
	check(node("lv_chapel", "Cade") == null and node("lv_chapel", "Brand") == null and node("lv_chapel", "SceneReader0") == null, "Cade, the tablet and the Readers are gone")
	check(node("lv_chapel", "Candle") != null, "the candle is still there")
	check(not pl.cutscene and g.hud.visible, "the player has control again")
	check(not door("DL6").is_locked() and not door("DL5").is_locked(), "DL6 is free and DL5 behind you is not locked")
	check(said("chapel_after"), "Oss speaks afterwards")
	check(str(g.logbook["ledger_7781"].text).contains("in Order custody"), "the ledger says: in Order custody")
	await frames(30)
	check(pl.is_on_floor() and absf(pl.pitch) < 0.2, "standing, looking level (pitch %.2f)" % pl.pitch)
	check(await shoot_door(door("DL6")), "DL6 opens to a shot")
	# ================= the sanctuary scene, skipped =================
	await story("lv_chapel")
	put(L("lv_chapel", -2.6, 0.1, -76.2), -PI / 2)
	await frames(10)
	check(d.scene == "chapel", "second run: the scene starts")
	press("jump")
	await secs(1.0)
	release("jump")
	check(d.skip, "holding jump skips")
	await until(func(): return d.scene == "", 20.0)
	check(d.scene == "" and g.flag("lv_taken") and node("lv_chapel", "Cade") == null and not pl.cutscene, "skipped: same end state")
	check(not door("DL6").is_locked() and not door("DL6").is_open, "skipped: DL6 free and shut")
	# ================= the Thurible =================
	d._goto("lv_reactor", P.pt("lv_reactor", "reactor_entry"), 0.0)
	await frames(20)
	var boss: Node = node("lv_reactor", "Thurible")
	check(boss != null and not boss.active, "the Thurible hangs asleep")
	check(said("reactor_enter"), "Oss speaks on entering the Crossing")
	press("move_forward")
	await until(func(): return d.scene == "boss", 5.0)
	release_all()
	check(d.scene == "boss", "walking in starts its entrance")
	await until(func(): return d.scene == "", 20.0)
	boss = node("lv_reactor", "Thurible")
	check(d.scene == "" and boss != null and boss.active, "after the entrance the fight is on")
	check(d.cam.current == false and pl.cam.current, "the view is the player's own again")
	await frames(20)
	check(tip() == "reactor_boss", "boss tip is up (%s)" % tip())
	# ---- it dies: the escape ----
	put(L("lv_reactor", 0, 0.1, -111.0), PI)
	boss._die()
	var ok := await until(func(): return g.flag("lv_boss_dead"), 30.0)
	check(ok, "the Thurible goes into the well (lv_boss_dead)")
	ok = await until(func(): return g.flag("lv_escape") and d.scene == "", 20.0)
	check(ok, "a moment later the ship is going down (lv_escape)")
	check(d.timer > Director.ESCAPE_T - 5.0 and g.hud.timer > 0.0, "the clock is running (%.0f s)" % d.timer)
	check(node("lv_reactor", "Thurible") == null and node("lv_reactor", "WellFire") != null, "the Crossing was rebuilt in its alarm state")
	check(not door("DL7").is_locked(), "DL7 to the spine is free")
	await frames(30)
	check(pl.is_on_floor() and not d._blocked(pl, pl.global_position), "the player stands free on the ring after the rebuild")
	check(said("escape"), "Oss calls the escape")
	# ---- the clock runs out ----
	d.timer = 0.3
	await until(func(): return d.scene == "lost", 3.0)
	check(d.scene == "lost", "clock at zero: the ship breaks up")
	await until(func(): return d.scene == "", 20.0)
	check(g.world.current == "lv_reactor" and d.timer > Director.ESCAPE_T - 5.0 and not pl.cutscene, "you are put back in the Crossing with a full clock")
	check((pl.global_position - L("lv_reactor", 10.5, 0.1, -100)).length() < 1.5 and pl.is_on_floor(), "at the spine hatch, on the floor")
	check(not door("DL7").is_locked(), "DL7 is still free")
	# ---- spine: the port ----
	d._goto("lv_spine", L("lv_spine", 15, 5.1, -34), 0.0)
	await frames(20)
	check(said("spine_window"), "Oss sees the sleeper hold fall when you reach the port")
	# ================= boarding, the scene outside =================
	d._goto("lv_bay", L("lv_bay", 0, 0.1, 24), PI)
	await frames(20)
	check(said("bay_escape"), "Oss: your ship is on its pad")
	put(P.pt("lv_bay", "bay_board"), PI)
	await until(func(): return d.scene == "orbit", 3.0)
	check(d.scene == "orbit", "reaching the gunship starts the scene outside")
	var saw_orbit := [false]
	await until(func():
		if g.world.current == "pro_orbit" and node("pro_orbit", "Palmer") != null and d.cam.current:
			saw_orbit[0] = true
		return d.scene == "", 60.0)
	check(saw_orbit[0], "the scene plays in the orbit set through the director's camera")
	check(d.scene == "" and g.world.current == "ba_flue", "it ends in the flue of Whitewall (%s)" % g.world.current)
	check(d.timer < 0.0 and g.hud.timer < 0.0, "the clock is off")
	check(pl.cam.current and not pl.cutscene, "the player has control")
	await frames(30)
	check(pl.is_on_floor() and (pl.global_position - P.pt("ba_flue", "flue_start")).length() < 1.5, "standing at the top of the flue")
	check(str(g.logbook["ledger_7781"].text).contains("Not accepted"), "the ledger has the gate instruction")
	# ================= the ritual and the fall =================
	d._goto("ba_sanctum", L("ba_sanctum", 0, -29.9, -22.8), 0.0)
	await frames(20)
	check(d._rit_i < 0, "the ritual waits for you to come out on the balcony")
	put(P.pt("ba_sanctum", "sanctum_balcony") + Vector3(0, 0.1, 0), 0.0)
	var rit: Node = node("ba_sanctum", "Ritual")
	ok = await until(func(): return d._armed, 60.0)
	check(ok, "the Circle's report runs to its end (%d steps)" % d._rit.size())
	check(rit.formed() > 0.9, "the shape is formed (%.2f)" % rit.formed())
	check(tip() == "sanctum_fire" or d._tip == "sanctum_fire", "tip: fire")
	check(d.scene == "" and not pl.cutscene, "the player still has control")
	await tap("fire", 4)
	await until(func(): return d.scene == "fall", 2.0)
	check(d.scene == "fall" and g.flag("ba_seen"), "firing starts the fall (ba_seen)")
	ok = await until(func(): return d.scene == "", 90.0)
	check(ok and g.flag("prologue_done"), "the fall ends (prologue_done)")
	check(g.world.current == d.wake_room(), "you wake in '%s'" % g.world.current)
	for k: String in pl.powers.keys():
		if k in Boot.KEPT:
			check(pl.has_power(k), "kept: %s" % k)
		else:
			check(not pl.has_power(k), "lost: %s" % k)
	check(pl.energy <= 12 and pl.energy > 0 and pl.missiles == 0, "nearly dead (energy %d, missiles %d)" % [pl.energy, pl.missiles])
	check(str(g.logbook["ledger_7781"].text).contains("deceased"), "the ledger says: deceased")
	await frames(40)
	check(pl.is_on_floor() and not pl.cutscene and pl.in_water(), "standing on the sea bed, under water, in control (floor %s, cutscene %s, water %s, dead %s, at %s)" % [pl.is_on_floor(), pl.cutscene, pl.in_water(), pl.dead, str((pl.global_position - P.SEABED).snapped(Vector3(0.1, 0.1, 0.1)))])
	check(SaveGame.exists(), "the game was saved at the waking")
	var z0: float = pl.global_position.z
	press("move_forward")
	await secs(2.0)
	release_all()
	var went: float = z0 - pl.global_position.z
	check(went > 2.0 and went < 9.0, "the walk under water is slow but it is a walk (%.1f m in 2 s)" % went)
	var lamp: Node = null
	for s in kids("pro_wake", "lore_id"):
		if s.lore_id == "seabed_lamp":
			lamp = s
	check(lamp != null, "the lamp is there")
	if lamp:
		put(P.pt("pro_wake", "wake_start"), 0.0)
		face(lamp.global_position)
		await frames(5)
		check(sees(lamp), "the lamp can be seen from where you wake")
		await scan(lamp)
		check(g.logbook.has("seabed_lamp"), "scanning the lamp logs it")
	await frames(20)
	check(d._ended, "the end-of-prologue notice is shown")
	Director.quick = false
	Director.haste = 1.0
	finish()
