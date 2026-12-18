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
	# ---- nothing burns here any more (Tom: the plasma walk is scrapped) ----
	pl.powers["varia"] = false
	check(await walk_path([L(R.STAIR_FOOT + Vector3(0, 0, 0.8)), L(R.STAIR_TOP), L(Vector3(-37.0, R.STAGE_H, -88.5)), L(R.CP_B2)], 0.6, 9.0), "walk up the stair between the pump housings and onto the catwalk")
	check(pl.energy == e0, "nothing on the way costs energy, with or without thermal plating")
	pl.powers["varia"] = true
	check(on(R.STAGE_H), "the catwalk stands %.1f m above the deck" % R.STAGE_H)
	check(pl.spawn.distance_to(L(R.CP_B2)) < 0.5, "catwalk checkpoint took")
	# ---- Tom, 2026-12-18: the anchor must be in view and in reach from the edge ----
	var an: Node = anchors[0]
	for back: float in [7.0, 3.0, 0.5]:
		put(L(R.LAUNCH_B + Vector3(-back, 0.1, 0)))
		face(L(R.LIP_C))
		await frames(6)
		var to: Vector3 = an.global_position - pl.eye_pos()
		var up := rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))
		check(sees(an) and up < 30.0, "%.1f m from the catwalk's end: the anchor is in sight, %.0f degrees above eye line (the screen shows %.0f up)" % [back, up, T.fov / 2.0])
		check(to.length() < T.grapple_range, "... and %.1f m away, inside the line's reach (%.0f m)" % [to.length(), T.grapple_range])
	check((an.global_position - pl.eye_pos()).length() < 8.0, "from the end the anchor is under 8 m away")
	# ---- a fall costs nothing ----
	put(L(R.LAUNCH_B + Vector3(-2.0, 0.1, 0)))
	face(L(R.LIP_C))
	press("move_forward")
	var fell_off := false
	for i in 240:
		await frames(1)
		if pl.global_position.y - o.y < R.STAGE_H - 2.0:
			fell_off = true
			break
	release("move_forward")
	await secs(2.0)
	check(fell_off and on(R.STAGE_H) and pl.global_position.x - o.x < R.LAUNCH_B.x, "walking off the end of the catwalk puts you back on it (at %s)" % str(pl.global_position - o))
	check(pl.energy == e0, "the fall costs no energy")
	# ---- a running jump with no line does not cross: the line is the lesson ----
	put(L(R.LAUNCH_B + Vector3(-4.0, 0.1, 0)))
	face(L(R.LIP_C))
	await frames(6)
	press("move_forward")
	var far_x := -INF
	var n := 400
	var jumped := false
	while n > 0:
		n -= 1
		await frames(1)
		var px: float = pl.global_position.x - o.x
		if not jumped and px > R.LAUNCH_B.x - 0.35:
			press("jump")
			jumped = true
		if jumped and pl.global_position.y - o.y > -1.0:
			far_x = maxf(far_x, px)
		if jumped and (pl.is_on_floor() and px > R.LIP_C.x or pl.global_position.distance_to(L(R.CP_B2)) < 1.0):
			break
	release_all()
	await frames(30)
	check(pl.global_position.x - o.x < R.LIP_C.x, "a running jump from the end falls short of porch C (got to x %.1f above deck level, the edge is at %.1f)" % [far_x, R.LIP_C.x])
	# ---- the swing: B -> C ----
	# NO JUMP (Tom: "you had to jump while locking onto it, and it just didn't
	# work"): hold LT on the anchor while you stand on the catwalk, walk off
	# the end, let go over the far deck.
	var from: Vector3 = L(R.LAUNCH_B + Vector3(-2.2, 0.1, 0))
	var r: Dictionary = await swing(from, L(R.LIP_C), 1.0, 9.0, -1.0, false)
	check(r.latched, "no jump: hold the lock on the catwalk, walk off the end, and the line latches")
	check(not r.fell and on(0.0) and pl.global_position.x - o.x > R.LIP_C.x + 0.3, "no jump: landed on porch C (at %s after %.1f s)" % [str(pl.global_position - o), r.t])
	# With a jump, the lock held before it or pressed just after it.
	for lock_at: float in [-1.0, 0.0, 0.1]:
		r = await swing(from, L(R.LIP_C), 1.0, 9.0, lock_at)
		check(r.latched, "jump, lock at %.1f s: the grapple line latches on the anchor" % lock_at)
		check(not r.fell and on(0.0) and pl.global_position.x - o.x > R.LIP_C.x + 0.3, "jump, lock at %.1f s: landed on porch C (at %s after %.1f s)" % [lock_at, str(pl.global_position - o), r.t])
	# Letting go early or late still lands: 0.2 m past the edge, and 2 m past it.
	for past: float in [0.2, 2.0]:
		r = await swing(from, L(R.LIP_C), past, 9.0, -1.0, false)
		check(r.latched and not r.fell and on(0.0) and pl.global_position.x - o.x > R.LIP_C.x, "no jump, letting go %.1f m past the edge: landed on porch C (at %s)" % [past, str(pl.global_position - o)])
	# A lock that comes late in a jump (near its top, level with the anchor) used
	# to give a short line and a dead hang. Engine v31: one swing per anchor
	# however you latch, so this lands like the others.
	r = await swing(from, L(R.LIP_C), 1.0, 9.0, 0.4)
	check(r.latched and not r.fell and on(0.0) and pl.global_position.x - o.x > R.LIP_C.x + 0.3, "jump, lock 0.4 s late: still lands on porch C (at %s after %.1f s)" % [str(pl.global_position - o), r.t])
	# The landing itself takes the porch checkpoint (checked here, before put()
	# moves the spawn point for the next part of the test).
	await frames(10)
	check(pl.spawn.distance_to(L(R.CP_C)) < 0.5, "landing on porch C takes its checkpoint")
	put(L(R.LIP_C + Vector3(2.0, 0.1, 0)))
	await frames(20)
	check(await walk_to(L(R.CP_C), 0.7, 4.0), "walk onto the porch")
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
	check(on(R.STAGE_H), "alarm: the room builds and the catwalk holds")
	finish()
