extends "res://tests/pro_base.gd"
## Hull Breach (lv_breach), v3: out of the crawlway onto deck A, the third
## logbook entry, a span of catwalk over to island B (v29 had a first grapple
## swing here), then the ONE grapple swing to porch C, the vestibule and DL5.
## No heat anywhere (the plasma conduit is gone). A fall costs nothing: you
## are put back on the deck you fell from. Then the alarm state.
const R := preload("res://scripts/prologue/rooms/lv_breach.gd")

var o: Vector3

func L(v: Vector3) -> Vector3:
	return o + v

func on(y: float, tol := 0.35) -> bool:
	return pl.is_on_floor() and absf(pl.global_position.y - (o.y + y)) < tol

func _ready() -> void:
	o = P.SHIP
	max_frames = 60000
	await start("lv_breach")
	standard_checks("lv_breach")
	check(get_tree().get_nodes_in_group("enemies").is_empty(), "no enemies in the hull breach")
	check(same_names(scan_names("lv_breach"), ["DAMAGE REPORT: FRAME NINE"]), "one thing to scan: the damage report (found %s)" % str(scan_names("lv_breach")))
	check(get_tree().get_nodes_in_group("hazards").filter(func(n): return room("lv_breach").is_ancestor_of(n)).is_empty() and node("lv_breach", "Vent") == null, "no heat and no vent in the room")
	# ---- deck A ----
	put(L(Vector3(-24, 0.1, -64.2)), 0.0)
	await frames(30)
	check(on(0.0), "start: on deck A inside DL4")
	var log: Node = node("lv_breach", "DamageLog")
	check(log != null and sees(log), "the damage report is in sight as you come out of DL4")
	if log:
		await scan(log)
	check(State.logbook.has("log_damage"), "the damage report goes in the logbook")
	check(pl.spawn.distance_to(L(R.CP_A)) < 0.5, "deck A checkpoint took")
	var anchors := get_tree().get_nodes_in_group("grapple_points")
	check(anchors.size() == 1 and anchors[0].global_position.distance_to(L(R.G2)) < 0.5, "one cargo anchor, over the second gap (%d)" % anchors.size())
	check(not anchors.is_empty() and not anchors[0].is_in_group("scannable"), "the anchor carries no scan")
	# ---- the bridge: A -> B on foot ----
	var e0: int = pl.energy
	check(await walk_path([L(R.LIP_A - R.DIR1 * 1.2), L(R.LIP_B + R.DIR1 * 1.2)], 0.5, 8.0), "walk the span of catwalk from A over to island B")
	check(on(0.0, 0.4), "the bridge is level with both decks (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(L(R.CP_B), 0.7, 4.0), "walk to B's landing pad")
	check(pl.spawn.distance_to(L(R.CP_B)) < 0.5, "island B checkpoint took")
	# ---- where the plasma conduit was: nothing burns, plating or not ----
	pl.powers["varia"] = false
	check(await walk_path([L(Vector3(-37.0, 0, -82.0)), L(Vector3(-37.0, 0, -85.0)), L(Vector3(-37.0, 0, -88.5)), L(Vector3(-34.4, 0, -88.5)), L(R.CP_B2)], 0.6, 8.0), "walk between the pump housings and up onto B's catwalk stub")
	check(pl.energy == e0, "nothing on the way costs energy, with or without thermal plating")
	pl.powers["varia"] = true
	check(on(R.STAGE_H), "the stub stands %.1f m above the deck" % R.STAGE_H)
	check(pl.spawn.distance_to(L(R.CP_B2)) < 0.5, "launch stub checkpoint took")
	face(L(R.LIP_C))
	await frames(3)
	check(not anchors.is_empty() and sees(anchors[0]), "the anchor is in sight from the stub")
	# ---- a fall costs nothing ----
	put(L(R.LAUNCH_B + Vector3(-2.0, 0.1, 0)))
	face(L(R.LIP_C))
	press("move_forward")
	await secs(3.5)
	release("move_forward")
	await frames(30)
	check(pl.global_position.distance_to(L(R.CP_B2)) < 1.5, "walking off the end of the stub puts you back on it (at %s)" % str(pl.global_position - o))
	check(pl.energy == e0, "the fall costs no energy")
	# ---- the swing: B -> C (whenever the lock comes: before the jump, just after, late) ----
	var r: Dictionary = {}
	for lock_at: float in [0.4, 0.0, 0.1]:
		r = await swing(L(R.LAUNCH_B + Vector3(-2.2, 0.1, 0)), L(R.LIP_C), 1.0, 9.0, lock_at)
		check(r.latched, "the swing, lock at %.1f s: the grapple line latches on the anchor" % lock_at)
		check(not r.fell and on(0.0) and pl.global_position.x - o.x > R.LIP_C.x + 0.3, "the swing, lock at %.1f s: landed on porch C (at %s after %.1f s)" % [lock_at, str(pl.global_position - o), r.t])
	check(await walk_to(L(R.CP_C), 0.7, 4.0), "walk onto the porch")
	check(pl.spawn.distance_to(L(R.CP_C)) < 0.5, "porch C checkpoint took")
	# ---- the vestibule and DL5 ----
	var d5: Node = door("DL5")
	check(await walk_path([L(Vector3(-13.0, 0, -78.0)), L(Vector3(-11.6, 0, -74.0))], 0.6, 6.0, true), "porch -> vestibule -> in front of DL5")
	check(await shoot_door(d5), "DL5 opens to a shot")
	check(not d5.locked and not door("DL4").locked, "no door is held by a script")
	# ---- alarm ----
	await start("lv_breach", {"lv_escape": true})
	standard_checks("lv_breach")
	put(L(R.CP_B2))
	await frames(30)
	check(on(R.STAGE_H), "alarm: the room builds and the catwalk stub holds")
	finish()
