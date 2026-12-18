extends "res://tests/pro_base.gd"
## Hangar Bay (lv_bay), v3. You start at the gunship's nose facing the hatch.
## ONE terminal: scanning it releases the four hatch locks. The locks are dark
## and cannot be targeted or broken until they are lit (the director's scene
## lights them: tests/pro_director.gd). Lit, each breaks to one beam shot from
## the deck, and the fourth opens the hatch. Then the well and its stairs
## (Tom: the stair rail must not be walked through), and the alarm state.

const Bay := preload("res://scripts/prologue/rooms/lv_bay.gd")

func _locks() -> Array:
	return get_tree().get_nodes_in_group("hatch_locks").filter(func(l): return is_instance_valid(l) and not l.is_queued_for_deletion())

func _ready() -> void:
	await start("lv_bay")
	var o: Vector3 = P.SHIP
	standard_checks("lv_bay")
	put(o + P.PT.bay_start, 0.0)
	await frames(30)
	check(pl.is_on_floor() and pl.global_position.distance_to(o + P.PT.bay_start) < 0.3, "start: standing on the pad in front of the gunship (nothing pushes you off the spot)")
	check(same_names(scan_names("lv_bay"), ["GUNSHIP", "HATCH CONTROL"]), "two things to scan in the hangar, the control and your own ship (found %s)" % str(scan_names("lv_bay")))
	check(get_tree().get_nodes_in_group("crates").filter(func(c): return room("lv_bay").is_ancestor_of(c)).is_empty(), "no canisters in the hangar")
	# Tom, 2026-12-18 (twice): the terminal under the well stairs "should not be
	# there". One console in the whole hangar, and nothing to scan down in the well.
	var bay: Node = room("lv_bay")
	var consoles := get_tree().get_nodes_in_group("consoles").filter(func(c): return bay.is_ancestor_of(c))
	check(consoles.size() == 1, "one console in the hangar, the hatch control (found %d)" % consoles.size())
	var low := get_tree().get_nodes_in_group("scannable").filter(func(c): return bay.is_ancestor_of(c) and c.global_position.y < o.y - 1.0)
	check(low.is_empty(), "nothing to scan and no terminal down in the launch well or under its stairs (found %s)" % str(low.map(func(c): return c.get("scan_name"))))
	var term: Node = node("lv_bay", "HatchControl")
	check(term != null and sees(term), "the hatch control is in plain sight from where you start")
	check(term.aim_pos().distance_to(pl.eye_pos()) < T.scan_range, "... and in scan range from there (%.1f of %.0f m)" % [term.aim_pos().distance_to(pl.eye_pos()), T.scan_range])
	var d: Vector3 = term.aim_pos() - pl.eye_pos()
	check(absf(rad_to_deg(atan2(-d.x, -d.z))) < 25.0, "... and nearly straight ahead (%.0f degrees off)" % absf(rad_to_deg(atan2(-d.x, -d.z))))
	var door: Node = door("DL1")
	door.hit(1, "pulse")
	await frames(20)
	check(not door.is_open, "the hatch stays shut while its locks are on")
	# ---- dark locks are not targets ----
	var locks := _locks()
	check(locks.size() == 4, "four locks on the hatch frame (found %d)" % locks.size())
	check(locks.all(func(l): return not l.lit and not l.is_lockable()), "the locks are dark and cannot be targeted before the control is scanned")
	locks[0].hit(1, "pulse")
	await frames(5)
	check(_locks().size() == 4, "a dark lock does not break")
	# ---- scan the control ----
	await scan(term)
	check(g.taken.has("lv_bay:cycle"), "scanning the control releases the locks (lv_bay:cycle)")
	check(not State.logbook.has("scan:HATCH CONTROL"), "the control's line is not kept as a logbook entry")
	for l in _locks():
		l.light_up()                         # the director's scene does this
	g.taken["lv_bay:shown"] = true
	await frames(5)
	check(_locks().all(func(l): return l.lit and l.is_lockable()), "lit, every lock is a target")
	# ---- every lock from one place, without looking up ----
	put(o + Vector3(0, 0.1, 8.2), 0.0)
	await frames(10)
	for l in _locks():
		var to: Vector3 = l.aim_pos() - pl.eye_pos()
		var up := rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))
		check(sees(l) and absf(up) < 20.0, "lock at %s: in view from the deck, %.0f degrees up" % [str(l.aim_pos() - o), up])
	# Two from where the scene leaves you, two from back at the gunship.
	locks = _locks()
	for i in 2:
		check(await shoot(locks[i]), "lock %d: target it and fire, from the deck" % i)
	check(not g.flag("lv_bay_open"), "two locks left: the hatch is still locked")
	put(o + P.PT.bay_start, 0.0)
	await frames(10)
	for i in [2, 3]:
		check(await shoot(locks[i]), "lock %d: target it and fire, from the gunship (%.0f m)" % [i, 19.5])
	await frames(20)
	check(_locks().is_empty(), "all four locks break to one beam shot each")
	check(g.flag("lv_bay_open"), "the fourth lock sets lv_bay_open")
	door.hit(1, "pulse")
	await frames(40)
	check(door.is_open, "the hatch opens to a shot")
	# ---- the room built again half way: broken locks stay broken, the rest stay lit ----
	State.flags.erase("lv_bay_open")
	g.taken.erase("lv_bay:lock2")
	g.taken.erase("lv_bay:lock3")
	g.world.reload("lv_bay")
	await frames(10)
	check(_locks().size() == 2 and _locks().all(func(l): return l.lit), "rebuilt with two locks broken: two are left, and they are lit")
	check(node("lv_bay", "HatchControl").used, "rebuilt: the control shows that it has been used")
	# ---- the gunship's own scan ----
	put(o + Vector3(-5.0, 0.1, 21.5), 0.0)
	await frames(5)
	var ship_scan: Node = null
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("scan_name") == "GUNSHIP":
			ship_scan = n
	check(ship_scan != null and sees(ship_scan), "the gunship's scan mark is on the hull, in sight from the pad")
	if ship_scan != null:
		await scan(ship_scan)
		check(State.logbook.has("gunship"), "scanning the gunship says it is your ship")
	# ---- the well: drop in, find the stairs, come back up; the rail holds ----
	put(o + Vector3(6, 0.2, 20), 0.0)
	await frames(60)
	check(pl.global_position.y < o.y - 4.0, "dropped into the launch well")
	check(await walk_path([o + Vector3(6, 0, 29.5), o + Vector3(10.4, 0, 29.0)], 0.8), "walk to the foot of the well stairs")
	check(await walk_to(o + Vector3(10.4, 0, 22.5), 0.5, 10.0), "half way up the well stairs")
	var before: Vector3 = pl.global_position
	await walk_to(o + Vector3(5.0, 0, 22.5), 0.5, 2.0)
	check(pl.global_position.x - o.x > 9.0 and pl.global_position.y > before.y - 0.6, "the stair rail holds: you cannot walk off the side of the stairs (x %.2f)" % (pl.global_position.x - o.x))
	check(await walk_to(o + Vector3(10.4, 0, 16.5), 0.8, 14.0), "climb the rest of the well stairs")
	check(absf(pl.global_position.y - o.y) < 0.4, "back at deck height (y %.2f)" % (pl.global_position.y - o.y))
	g.queue_free()
	await frames(5)
	# ---- alarm state ----
	await start("lv_bay", {"lv_escape": true, "lv_bay_open": true})
	check(node("lv_bay", "Gunship") != null, "escape: the gunship is still there")
	put(o + Vector3(-2.5, 0.1, 3.5), PI)
	await frames(20)
	check(await walk_to(o + Vector3(-2.0, 0, 13.6), 0.6, 10.0, true), "escape: reach the broken end of the bridge")
	await jump_toward(o + Vector3(0, 0, 21.5), 0.4, 0.2)
	await frames(30)
	var made_it: bool = pl.global_position.y > o.y - 0.5 and pl.global_position.z > o.z + 18.5
	if not made_it:
		print("  note: missed the jump (landed at %s): taking the well stairs" % str(pl.global_position - o))
	check(pl.global_position.y > o.y - 5.5, "escape: jump or fall, you land somewhere solid")
	put(o + Vector3(4.5, 0.1, 22), PI)
	await frames(10)
	check(await walk_path([o + Vector3(4.5, 0, 31.3), o + P.PT.bay_board], 1.0), "escape: walk round to the gunship's ramp")
	finish()
