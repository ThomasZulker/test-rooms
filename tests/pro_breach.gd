extends "res://tests/pro_base.gd"
## The Wound (lv_breach): out of the crawlway onto ledge A, the first grapple
## swing to island B, the superheated stretch, the second swing to porch C,
## the vestibule and DL5. A fall costs nothing: you are put back on the ledge
## you fell from. Then the alarm state.
const R := preload("res://scripts/prologue/rooms/lv_breach.gd")

var o: Vector3

func L(v: Vector3) -> Vector3:
	return o + v

func by_lore(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("lore_id") == id and not n.is_queued_for_deletion():
			return n
	return null

func on(y: float, tol := 0.35) -> bool:
	return pl.is_on_floor() and absf(pl.global_position.y - (o.y + y)) < tol

func _ready() -> void:
	o = P.SHIP
	max_frames = 60000
	await start("lv_breach")
	standard_checks("lv_breach")
	check(get_tree().get_nodes_in_group("enemies").is_empty(), "no enemies in the Wound")
	# ---- ledge A ----
	put(L(Vector3(-24, 0.1, -64.2)), 0.0)
	await frames(30)
	check(on(0.0), "start: on ledge A inside DL4")
	var sc := by_lore("breach_charge")
	check(sc != null and sees(sc), "scan 'breach_charge' is in sight as you come out of DL4")
	check(await walk_path([L(R.LIP_A - R.DIR1 * 4.3), L(R.CP_A)], 0.6, 6.0), "walk out and up the stairs of the catwalk stub")
	check(on(R.STAGE_H), "the stub stands %.1f m above the deck" % R.STAGE_H)
	check(pl.spawn.distance_to(L(R.CP_A)) < 0.5, "ledge A checkpoint took")
	var anchors := get_tree().get_nodes_in_group("grapple_points")
	check(anchors.size() == 2, "two cargo anchors (%d)" % anchors.size())
	var g1: Node = null
	var g2: Node = null
	for a in anchors:
		if a.global_position.distance_to(L(R.G1)) < 0.5:
			g1 = a
		if a.global_position.distance_to(L(R.G2)) < 0.5:
			g2 = a
	check(g1 != null and g2 != null, "anchors at G1 and G2")
	face(L(R.LIP_B))
	await frames(3)
	check(g1 != null and sees(g1), "the first anchor is in sight from ledge A")
	var sv := by_lore("breach_view")
	check(sv != null and sees(sv), "scan 'breach_view' is in sight from the catwalk stub")
	# ---- a fall costs nothing ----
	var e0: int = pl.energy
	put(L(R.LAUNCH_A - R.DIR1 * 2.0 + Vector3(0, 0.1, 0)))
	face(L(R.LIP_B))
	press("move_forward")
	await secs(3.5)
	release("move_forward")
	await frames(30)
	check(pl.global_position.distance_to(L(R.CP_A)) < 1.5, "walking off the end of the stub puts you back on it (at %s)" % str(pl.global_position - o))
	check(pl.energy == e0, "the fall costs no energy")
	# ---- swing 1: A -> B (whenever the lock comes: before the jump, just after, late) ----
	var r: Dictionary = {}
	for lock_at: float in [0.4, 0.0, 0.1]:
		r = await swing(L(R.LAUNCH_A - R.DIR1 * 2.2 + Vector3(0, 0.1, 0)), L(R.LIP_B), 1.0, 9.0, lock_at)
		check(r.latched, "swing 1, lock at %.1f s: the grapple line latches on the first anchor" % lock_at)
		check(not r.fell and on(0.0) and (pl.global_position - L(R.LIP_B)).dot(R.DIR1) > 0.3, "swing 1, lock at %.1f s: landed on island B (at %s after %.1f s)" % [lock_at, str(pl.global_position - o), r.t])
	check(await walk_to(L(R.CP_B), 0.7, 4.0), "walk to B's landing pad")
	check(pl.spawn.distance_to(L(R.CP_B)) < 0.5, "island B checkpoint took")
	# ---- the superheated stretch ----
	e0 = pl.energy
	check(await walk_path([L(Vector3(-37.0, 0, -82.0)), L(R.HEAT_C * Vector3(1, 0, 1)), L(Vector3(-37.0, 0, -88.5)), L(Vector3(-34.4, 0, -88.5)), L(R.CP_B2)], 0.6, 8.0), "walk the venting conduit and up onto B's catwalk stub")
	check(pl.energy == e0, "with thermal plating the heat costs nothing")
	check(pl.spawn.distance_to(L(R.CP_B2)) < 0.5, "launch pad checkpoint took")
	pl.powers["varia"] = false
	put(L(R.HEAT_C * Vector3(1, 0, 1) + Vector3(0, 0.1, 0)))
	await secs(1.5)
	check(pl.energy < e0, "without the plating it burns (%d -> %d)" % [e0, pl.energy])
	pl.powers["varia"] = true
	pl.energy = pl.max_energy
	# ---- swing 2: B -> C ----
	face(L(R.LIP_C))
	check(g2 != null, "second anchor present")
	for lock_at: float in [0.4, 0.0, 0.1]:
		r = await swing(L(R.LAUNCH_B + Vector3(-2.2, 0.1, 0)), L(R.LIP_C), 1.0, 9.0, lock_at)
		check(r.latched, "swing 2, lock at %.1f s: the grapple line latches on the second anchor" % lock_at)
		check(not r.fell and on(0.0) and pl.global_position.x - o.x > R.LIP_C.x + 0.3, "swing 2, lock at %.1f s: landed on porch C (at %s after %.1f s)" % [lock_at, str(pl.global_position - o), r.t])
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
	put(L(R.CP_A))
	await frames(30)
	check(on(R.STAGE_H), "alarm: the room builds and the catwalk stub holds")
	finish()
