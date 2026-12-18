extends "res://tests/pro_base.gd"
## The prologue's director (scripts/prologue/director.gd), v3, stage by stage:
## the silent opening, the hangar's lesson (move, scan mode, scan, the scene
## that lights the locks, lock on and fire), one prompt a room, the armory's
## checkpoint and save, the boss's entrance, a death in the fight (back to
## the save, not into the fight), the escape and its clock, the clock running
## out, the ending (the kit lost), the waking. The rooms' own routes are
## tested by the room tests; here the player is put where each stage begins.
## TOM'S RULE checked all the way through: nobody ever talks to the player.
const Director := preload("res://scripts/prologue/director.gd")
const Boot := preload("res://scripts/prologue/boot.gd")
const S := preload("res://scripts/prologue/script.gd")

var d: Node
var said := []          # every line the HUD's message box was given while the director ran
var comms := []         # every line the HUD's comms (radio) box was given: must stay empty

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
		if g != null and is_instance_valid(g) and g.hud.msg_shown != "" and not (g.hud.msg_shown in said):
			said.append(g.hud.msg_shown)
		if g != null and is_instance_valid(g) and g.hud.radio_text != "" and not (g.hud.radio_text in comms):
			comms.append(g.hud.radio_text)
		await frames(1)
		n -= 1
	return false

func wait(t: float) -> void:
	await until(func(): return false, t)

func go(room_id: String, x: float, y: float, z: float, yaw := 0.0) -> void:
	d._goto(room_id, L(room_id, x, y, z), yaw)
	await wait(0.4)

func _ready() -> void:
	max_frames = 90000
	wall_limit = 600.0
	Director.haste = 0.12
	# ================= the opening: silent, then the hangar =================
	Director.quick = false
	start_at = P.pt("pro_orbit", "orbit_park")
	await story("pro_orbit")
	check(d != null and d.game == g, "the director is running")
	if d == null:
		finish()
		return
	await wait(0.3)
	check(d.scene == "intro" and pl.cutscene, "a new game opens on the silent scene outside the ship")
	check(g.hud.tip == "" and not g.hud.visible, "no prompt during it, and the visor is off")
	check(await until(func(): return d.scene == "" and g.world.current == "lv_bay", 30.0), "it ends in the hangar")
	check(pl.global_position.distance_to(P.pt("lv_bay", "bay_start")) < 0.6 and absf(wrapf(pl.yaw, -PI, PI)) < 0.1, "standing in front of the gunship, facing the hatch")
	check(not pl.cutscene and g.hud.visible, "you have control and the visor is back")
	check(g.restore.get("kind", "") == "checkpoint" and g.restore.get("room", "") == "lv_bay", "a death from here comes back to the hangar, not to the scene (restore: %s in %s)" % [g.restore.get("kind", "?"), g.restore.get("room", "?")])
	for k: String in ["pulse", "charge", "scan", "missile", "morph", "bomb", "grapple", "varia"]:
		check(pl.has_power(k), "start kit has '%s'" % k)
	check(State.logbook.is_empty(), "the logbook is empty: nothing tells you why you are here")
	# ---- the lesson, one idea at a time ----
	await wait(0.3)
	check(tip() == "bay_move" and g.hud.tip == "Left stick: move", "first prompt: move ('%s')" % g.hud.tip)
	check(await walk_to(L("lv_bay", 0, 0, 17.0), 0.5, 4.0), "walk a few steps")
	await wait(0.2)
	check(tip() == "bay_scan_mode" and g.hud.tip == "Press D-pad left for scan mode", "then: scan mode ('%s')" % g.hud.tip)
	await tap("visor_scan")
	await wait(0.2)
	check(pl.visor == "scan" and tip() == "bay_scan" and g.hud.tip == "Hold LT on the terminal to scan it", "in scan mode: scan the terminal ('%s')" % g.hud.tip)
	var term: Node = node("lv_bay", "HatchControl")
	await scan(term)
	check(await until(func(): return d.scene == "locks", 2.0), "the scan starts the scene of the locks")
	check(g.hud.tip == "", "no prompt during the scene")
	var lit_in_scene := 0
	var n := 0
	while d.scene == "locks" and n < 1200:
		n += 1
		lit_in_scene = maxi(lit_in_scene, get_tree().get_nodes_in_group("hatch_locks").filter(func(l): return l.lit).size())
		await frames(1)
	check(lit_in_scene == 4, "the scene lights all four locks while the camera is on them (%d)" % lit_in_scene)
	check(State.is_taken("lv_bay:shown") and pl.visor == "combat" and not pl.cutscene, "after it: combat visor, control back")
	var locks: Array = get_tree().get_nodes_in_group("hatch_locks")
	var hatch: Vector3 = L("lv_bay", 0, 2.3, 1.0)
	var to: Vector3 = hatch - pl.eye_pos()
	check(absf(wrapf(pl.yaw - atan2(-to.x, -to.z), -PI, PI)) < 0.15, "... and you are left looking at the hatch")
	await wait(0.2)
	check(tip() == "bay_locks" and g.hud.tip == "Hold LT to target a lock. Press A to fire", "the prompt names the buttons ('%s')" % g.hud.tip)
	check(await shoot(locks[0]), "LT takes a lit lock from where the scene leaves you")
	await wait(0.2)
	check(tip() == "bay_locks", "one down: the prompt stays until all four are gone")
	for l in get_tree().get_nodes_in_group("hatch_locks"):
		if is_instance_valid(l) and not l.broken:
			l.hit(1, "pulse")
	check(await until(func(): return g.flag("lv_bay_open"), 2.0), "four locks gone: lv_bay_open")
	var d1: Node = door("DL1")
	check(await until(func(): return d1.is_open, 4.0), "the hatch opens by itself: that is the lesson's answer")
	await wait(0.5)
	check(tip() == "", "and the prompt is gone (%s)" % tip())
	Controls.using_pad = false
	d._set_tip("bay_locks")
	check(g.hud.tip.contains("Right mouse") and not g.hud.tip.contains("{"), "prompts name keyboard keys when there is no pad ('%s')" % g.hud.tip)
	Controls.using_pad = true
	d._set_tip("")
	# ---- holding jump skips a scene and leaves the same world behind ----
	State.taken.erase("lv_bay:shown")
	g.world.reload("lv_bay")
	await frames(5)
	Director.haste = 1.0
	check(await until(func(): return d.scene == "locks", 2.0), "the scene of the locks again (full length)")
	press("jump")
	var t0 := Time.get_ticks_msec()
	check(await until(func(): return d.scene == "", 4.0), "holding B skips it")
	release("jump")
	Director.haste = 0.12
	check(State.is_taken("lv_bay:shown") and not pl.cutscene, "a skipped scene ends in the same state")
	# ================= one prompt a room =================
	Director.quick = true
	await go("lv_nave", 0, 0.1, -17, 0.0)
	check(tip() == "scan_mode", "cryo deck, near the power console: scan mode (%s)" % tip())
	await tap("visor_scan")
	await wait(0.2)
	check(tip() == "scan_hold", "in scan mode: hold to scan (%s)" % tip())
	await tap("visor_combat")
	g.set_flag("lv_power")
	await go("lv_nave", -6.5, 0.1, -30, PI / 2)
	check(tip() == "door", "power on, at the hatch to the hold: fire at a door (%s)" % tip())
	await go("lv_hold", -12, 0.1, -30, PI / 2)
	check(g.restore.get("room", "") == "lv_hold" and g.restore.get("kind", "") == "checkpoint", "first time into the hold: a silent checkpoint")
	check(tip() == "", "hold, on the gantry: no prompt (%s)" % tip())
	var deb: Node = node("lv_hold", "Debris")
	check(deb != null, "the wreckage is in the pit")
	if deb != null:
		var pit: Vector3 = P.pt("lv_hold", "hold_pit")
		var from: Vector3 = deb.global_position + (pit - deb.global_position).normalized() * 5.0
		d._goto("lv_hold", Vector3(from.x, pit.y + 0.2, from.z), 0.0)
		await wait(0.5)
		check(tip() == "charge" and g.hud.tip == "Hold A to charge a shot. Let go to fire", "at the wreckage: the charged shot ('%s')" % g.hud.tip)
	await go("lv_crawl", -24.6, -5.9, -51.7, PI / 2)
	check(tip() == "ball" and g.hud.tip == "Press Y for ball form", "crawlway mouth: ball form ('%s')" % g.hud.tip)
	await morph(true)
	put(L("lv_crawl", -27.6, -5.9, -52), PI / 2)
	await wait(0.3)
	check(tip() == "bomb", "at the grate: the bomb (%s)" % tip())
	State.take("lv_crawl:grate1")
	put(L("lv_crawl", -11, -4.9, -58.4), 0.0)
	await wait(0.3)
	check(tip() == "stand", "out of the far end: stand up (%s)" % tip())
	await morph(false)
	await wait(0.2)
	check(tip() == "", "standing: no prompt (%s)" % tip())
	await go("lv_breach", -25.4, 0.1, -66.6, PI / 2)
	check(tip() == "", "hull breach, deck A: no prompt (%s)" % tip())
	put(L("lv_breach", -32.0, 4.7, -88.5), -PI / 2)
	await wait(0.3)
	check(tip() == "grapple" and g.hud.tip == "Hold LT on the anchor and step off the edge", "on the catwalk: the grapple line ('%s')" % g.hud.tip)
	# ================= the armory: missile, checkpoint, save =================
	await go("lv_chapel", -6.3, 0.1, -74, -PI / 2)
	check(g.restore.get("room", "") == "lv_chapel" and g.restore.get("kind", "") == "checkpoint", "first time into the armory: a silent checkpoint")
	check(tip() == "missile" and g.hud.tip == "Press X to fire a missile", "the gun in sight: the missile ('%s')" % g.hud.tip)
	pl.missiles = 0
	await wait(0.2)
	check(tip() == "restock", "out of missiles: where to get them (%s)" % tip())
	pl.missiles = pl.max_missiles
	var gun: Node = node("lv_chapel", "Sentry")
	gun.hit(3, "missile")
	gun.hit(3, "missile")
	check(await until(func(): return g.flag("lv_gun_dead"), 3.0), "the gun dies: lv_gun_dead")
	await wait(0.3)
	check(g.restore.get("kind", "") == "checkpoint" and g.restore.get("state", {}).get("flags", {}).get("lv_gun_dead", false) or str(g.restore).contains("lv_gun_dead"), "a checkpoint with the gun dead: it stays dead if you die unsaved")
	check(tip() == "save" and g.hud.tip == "Step into the light to save", "gun gone: the save prompt, anywhere in the room ('%s')" % g.hud.tip)
	pl.energy = 40
	check(await walk_path([L("lv_chapel", -1.2, 0, -70.8), L("lv_chapel", -1.0, 0, -65.5), L("lv_chapel", 0, 0, -63.6)], 0.5, 9.0), "walk into the save station's light")
	await wait(0.5)
	check(g.restore.get("kind", "") == "save" and pl.energy == pl.max_energy, "saved: energy back, and this is where a death returns you")
	check(tip() == "", "saved: the prompt is gone (%s)" % tip())
	# ================= the boss =================
	await go("lv_reactor", 0, 0.1, -87.5, 0.0)
	var boss: Node = node("lv_reactor", "Leech")
	check(boss != null and not boss.awake and not boss.auto_wake, "the boss sleeps, held for its entrance")
	check(tip() == "" and g.hud.boss_name == "", "no prompt and no bar at the hatch")
	press("move_forward")
	check(await until(func(): return d.scene == "boss", 3.0), "step onto the ring: the entrance, a scene with no words")
	release("move_forward")
	check(await until(func(): return d.scene == "", 10.0), "it ends")
	boss = node("lv_reactor", "Leech")
	check(boss != null and boss.awake and g.hud.boss_name == "CORE LEECH", "the fight is on and the health bar is up")
	check(tip() == "" and g.hud.tip == "", "no prompt in the fight")
	# ---- a death in the fight ----
	boss.hit(10, "missile")
	pl.drain(99999.0, 1.0)
	check(await until(func(): return pl.dead, 2.0), "energy gone in the fight")
	check(await until(func(): return not pl.dead and g.world.current == "lv_chapel", 12.0), "you come back in the armory, at the save station, not inside the fight")
	await wait(0.5)
	check(pl.energy == pl.max_energy and pl.global_position.distance_to(L("lv_chapel", 0, 0, -63.6)) < 2.5, "standing at the save station with full energy (at %s, energy %d)" % [str(pl.global_position - P.SHIP), pl.energy])
	check(g.flag("lv_gun_dead") and not door("DL6").is_locked() and not g.flag("lv_boss_dead"), "the gun is still dead, the hatch still open, the boss whole again")
	check(d != null and is_instance_valid(d) and d.scene == "" and g.director == d, "the director lived through it")
	await go("lv_reactor", 0, 0.1, -87.5, 0.0)
	var again: Array = [false]
	press("move_forward")
	await until(func():
		if d.scene == "boss":
			again[0] = true
		var b: Node = node("lv_reactor", "Leech")
		return b != null and b.awake, 6.0)
	release("move_forward")
	boss = node("lv_reactor", "Leech")
	check(boss != null and boss.awake and not again[0], "second time in: it simply wakes, the entrance is not played twice")
	check(boss.hp == boss.max_hp, "at full health")
	# ---- the kill, the escape ----
	boss.die()
	check(await until(func(): return g.flag("lv_escape") and d.scene == "", 10.0), "the boss dies: the ship starts to break up (lv_escape)")
	check(d.timer > 235.0 and g.hud.timer > 235.0 and g.hud.timer_label == "HULL BREAKUP", "a four minute clock on the visor (%.0f s, '%s')" % [d.timer, g.hud.timer_label])
	check(not door("DL7").is_locked(), "the hatch to the spine is open")
	check(g.restore.get("kind", "") == "checkpoint" and g.restore.get("room", "") == "lv_reactor", "a death on the way out starts the escape again")
	check(pl.is_on_floor() or await until(func(): return pl.is_on_floor(), 2.0), "you are standing on the ring, not in wreckage")
	await go("lv_spine", 18.8, 0.1, -94.0, PI)
	await wait(2.0)
	check(tip() == "", "the escape gives no prompts (%s)" % tip())
	await wait(6.0)
	check(tip() == "missile", "unless you stand stuck at an obstacle for seven seconds: then its one prompt (%s)" % tip())
	# ---- the clock runs out ----
	d.timer = 0.4
	check(await until(func(): return pl.dead, 4.0), "the clock runs out: the ship is lost with you in it")
	check(await until(func(): return not pl.dead and d.timer > 230.0, 12.0), "and you start the escape again with a full clock (%.0f s)" % d.timer)
	check(g.world.current == "lv_reactor" and g.flag("lv_escape"), "in the reactor, the ship still breaking up")
	# ================= the ending =================
	var board: Vector3 = P.pt("lv_bay", "bay_board")
	d._goto("lv_bay", L("lv_bay", 4.5, 0.1, 22.0), PI)
	await wait(0.4)
	check(d.scene == "", "in the hangar on the clock, not yet at the gunship")
	var most := [0]
	check(await walk_to(L("lv_bay", 4.5, 0, 31.3), 0.6, 8.0), "walk round the gunship")
	check(d.scene == "", "4.5 m from the ramp: nothing yet")
	face(board)
	press("move_forward")
	check(await until(func(): return d.scene == "end", 3.0), "reach the foot of the ramp: the ending starts")
	release("move_forward")
	check(await until(func():
		most[0] = maxi(most[0], d.ui.losses())
		return g.flag("prologue_done") and d.scene == "", 60.0), "it plays through to the waking")
	check(most[0] >= 3, "the visor lists what the blast took (%d lines on screen at once)" % most[0])
	check(g.world.current == d.wake_room(), "you wake on the sea bed (%s)" % g.world.current)
	for k: String in ["pulse", "charge", "scan"]:
		check(pl.has_power(k), "kept: '%s'" % k)
	for k: String in ["missile", "morph", "bomb", "grapple", "varia"]:
		check(not pl.has_power(k), "lost: '%s'" % k)
	check(pl.missiles == 0 and pl.energy <= 12 and pl.energy > 0, "no missiles, the suit nearly spent (energy %d)" % pl.energy)
	check(d.timer < 0.0 and g.hud.timer < 0.0, "the clock is gone")
	check(g.restore.get("kind", "") == "save", "the game saved itself here")
	check(State.logbook.keys().filter(func(k): return not str(k).begins_with("scan:")).is_empty(), "nothing was written in the logbook that you did not scan yourself")
	var lamp: Node = null
	for s in get_tree().get_nodes_in_group("scannable"):
		if s.get("lore_id") == "seabed_lamp":
			lamp = s
	check(lamp != null, "the lamp on the sea bed can be scanned")
	if lamp != null:
		await scan(lamp)
		check(await until(func(): return g.director == null, 14.0), "the act is over: the director retires")
	# ================= nobody ever spoke =================
	# What the visor's message line may show: a room's name as you enter it, the
	# save station's own line, the engine's line after a death. Nothing else.
	var plain := ["ENERGY AND MISSILES RESTORED.  PROGRESS SAVED.", "RETURNED TO LAST SAVE", "RETURNED TO CHECKPOINT", "CHECKPOINT"]
	for id: String in P.IDS:
		plain.append(str(P.info(id).name).to_upper())
	plain.append(str(RoomDB.area_name(RoomDB.area("pro_orbit"))).to_upper())
	var words := said.filter(func(line): return not (line in plain))
	check(words.is_empty(), "nothing was said to the player from start to finish: only room names, the save station's line and the death card's (%s)" % str(words))
	check(comms.is_empty(), "the comms box never opened: no radio line, no voice, no speaker's name from start to finish (%s)" % str(comms))
	print("  note  every line the visor showed: %s" % str(said))
	finish()
