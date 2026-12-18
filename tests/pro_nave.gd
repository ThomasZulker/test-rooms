extends "res://tests/pro_base.gd"
## Cryo Deck (lv_nave), v3: in from the hangar in the dark, the one power
## console on the dais brings the lights up and releases the port door, the
## first logbook entry stands beside it, and that is everything there is to
## scan. The route to the hold, the stairs and gallery. Then the escape run
## back through it (gallery hatch -> broken bridge -> stairs -> hangar hatch),
## both ways. Run with -- --escape for the escape half only.

var o: Vector3

func L(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

func _ready() -> void:
	o = P.SHIP
	if "--escape" in OS.get_cmdline_user_args():
		await escape()
		finish()
		return
	await start("lv_nave", {"lv_bay_open": true})
	standard_checks("lv_nave")
	check(kids("lv_nave", "hp").is_empty(), "no enemies on the cryo deck")
	check(same_names(scan_names("lv_nave"), ["DECK POWER", "WATCH LOG: DAY 44"]), "two things to scan: the power console and the first log (found %s)" % str(scan_names("lv_nave")))
	var pw: Node = node("lv_nave", "NavePower")
	check(pw != null and not pw.on, "node 'NavePower' exists and the power is down")
	# ---- in from the hangar ----
	put(L(0, 0.1, -3), 0.0)
	await frames(30)
	check(pl.is_on_floor() and absf(pl.global_position.y - o.y) < 0.2, "start: on the floor inside DL1")
	var d2: Node = door("DL2")
	var d8: Node = door("DL8")
	var con: Node = node("lv_nave", "DeckPower")
	var log: Node = node("lv_nave", "WatchLog")
	check(con != null and log != null, "the power console and the log terminal exist")
	check(con != null and sees(con), "the power console's screen is in sight from the door, straight up the aisle")
	check(await walk_to(L(0, 0, -22.4), 0.5, 9.0), "walk up the aisle to the dais")
	check(pl.global_position.y - o.y > 0.3, "the dais can be walked onto (y %.2f)" % (pl.global_position.y - o.y))
	check(con != null and sees(con) and log != null and sees(log), "both screens are in sight from the dais")
	check(pl.spawn.distance_to(L(0, 0.5, -22.6)) < 0.6, "the dais checkpoint took")
	# the port door is shut until the power is up
	put(L(-5.5, 0.1, -30), PI / 2)
	await frames(10)
	d2.hit(1, "pulse")
	await frames(20)
	check(not d2.is_open and d2.is_locked(), "DL2 (hold) is locked while the power is down")
	put(L(0, 0.5, -22.4), 0.0)
	await frames(10)
	if log:
		await scan(log)
	check(State.logbook.has("log_watch"), "the first log goes in the logbook")
	check(not g.flag("lv_power"), "reading the log does not bring the power up")
	if con:
		await scan(con)
	check(g.flag("lv_power"), "scanning the power console sets lv_power")
	check(not State.logbook.has("scan:DECK POWER"), "the console's line is not kept as a logbook entry")
	check(pw != null and pw.on, "the lights come up")
	check(not d2.is_locked(), "DL2 is released")
	await secs(4.5)
	# ---- the way to the hold: off the dais on the port side, through the wide arch ----
	check(await walk_path([L(-1.9, 0, -24.6), L(-2.2, 0, -28.5), L(-5.6, 0, -30)], 0.5, 6.0), "dais -> port side -> the wide arch toward the hold")
	check(await shoot_door(d2), "DL2 opens to a shot once the power is up")
	# ---- stairs and gallery ----
	put(L(2.5, 0.1, -3), 0.0)
	await frames(10)
	check(await walk_path([L(6, 0, -3.2), L(6, 0, -6), L(6, 5, -14.6)], 0.5, 8.0), "aisle -> starboard bay -> up the stairs")
	check(absf(pl.global_position.y - (o.y + 5.0)) < 0.25, "the stairs end on the gallery (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(L(6, 5, -34), 0.5, 9.0), "along the gallery and over the bridge to the gallery hatch")
	check(pl.spawn.distance_to(L(6.5, 5.1, -34)) < 0.6, "the gallery checkpoint took")
	face(d8.global_position)
	d8.hit(1, "pulse")
	await frames(20)
	check(not d8.is_open, "DL8 (spine) stays shut until the escape")
	var crates := 0
	for c in room("lv_nave").get_children():
		if c.get("look") != null and c.has_method("hit"):
			crates += 1
	check(crates == 3, "three canisters on the gallery and none on the floor (%d)" % crates)
	# nothing in the room can hold a door
	check(not d2.locked and not d8.locked and not door("DL1").locked, "no door is held by a script")
	finish()

func escape() -> void:
	await start("lv_nave", {"lv_bay_open": true, "lv_power": true, "lv_gun_dead": true, "lv_boss_dead": true, "lv_escape": true})
	standard_checks("lv_nave")
	check(kids("lv_nave", "hp").is_empty(), "alarm: no enemies on the cryo deck")
	var d1: Node = door("DL1")
	# ---- the short way: jump the broken bridge ----
	put(L(6.5, 5.1, -34), PI)
	await frames(30)
	check(absf(pl.global_position.y - (o.y + 5.0)) < 0.25, "alarm: start on the gallery inside DL8")
	check(await walk_to(L(6, 5, -30.0), 0.4, 4.0), "alarm: gallery to the broken end of the bridge")
	await jump_toward(L(6, 5, -22), 0.35, 0.12)
	check(absf(pl.global_position.y - (o.y + 5.0)) < 0.3 and pl.global_position.z - o.z > -26.2, "alarm: the 2.8 m gap can be jumped (landed at %s)" % str(pl.global_position - o))
	check(await walk_path([L(6, 5, -14.4), L(6, 0, -4.4), L(2.5, 0, -3.0), L(0, 0, -3.4)], 0.5, 8.0), "alarm: gallery -> stairs -> the hangar hatch")
	check(await shoot_door(d1), "alarm: DL1 opens to a shot")
	# ---- the other way: fall off the broken end and walk round ----
	put(L(6.5, 5.1, -34), PI)
	await frames(10)
	check(await walk_to(L(6, 5, -29.4), 0.4, 4.0), "alarm: gallery to the gap again")
	face(L(6, 5, -22))
	press("move_forward")
	await secs(0.5)
	release("move_forward")
	await secs(1.2)
	check(pl.global_position.y - o.y < 1.5, "alarm: walking off the broken end drops to the deck (y %.2f)" % (pl.global_position.y - o.y))
	check(pl.energy > 0, "alarm: the drop does not kill")
	check(await walk_path([L(2.4, 0, -27.6), L(2.6, 0, -21.0), L(2.6, 0, -12.0), L(0, 0, -3.4)], 0.5, 8.0, true), "alarm: deck -> aisle -> round the fallen rib -> the hangar hatch")
