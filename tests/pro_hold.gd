extends "res://tests/pro_base.gd"
## Cargo Hold (lv_hold), v3: the first things that fight back and the charged
## shot. Three hull mites on the pit floor, in view from the gantry you come
## in on. No ambush, no waves, no lockdown: no door is ever held here. One
## log on the gantry. Wreckage across the forward door that a plain shot only
## scorches and a charged shot (or a missile) blows apart, for good. The way
## down by the container steps and back up (containers, stairs). The alarm state.

const HOLD := "lv_hold"
const PIT := -6.0
const Hold := preload("res://scripts/prologue/rooms/lv_hold.gd")

var o: Vector3
var dl2: Vector3
var dl3: Vector3

func at(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

func y_is(y: float, tol := 0.35) -> bool:
	return absf(pl.global_position.y - (o.y + y)) < tol

func mites() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(n): return room(HOLD).is_ancestor_of(n) and not n.dead)

func _ready() -> void:
	o = P.SHIP
	for d in P.DOORS:
		if d.id == "DL2":
			dl2 = d.pos
		elif d.id == "DL3":
			dl3 = d.pos
	max_frames = 60000
	await start(HOLD, {"lv_power": true})
	standard_checks(HOLD, [], ["DL3"])       # the wreckage stands in front of DL3 on purpose
	check(node(HOLD, "HoldFight") == null, "the ambush of v29 is gone")
	check(same_names(scan_names(HOLD), ["CARGO LOG: HOLD TWO", "HULL MITE", "HULL MITE", "HULL MITE"]), "to scan: one log and the three mites (found %s)" % str(scan_names(HOLD)))
	check(mites().size() == 3, "three hull mites (%d)" % mites().size())
	check(mites().all(func(m): return m.global_position.y < o.y - 4.0), "all of them down on the pit floor")
	check(not door("DL2").locked and not door("DL3").locked and not door("DL3").is_locked(), "no door is held or locked in this room")

	# ---- in by DL2: the log, then the view ----
	put(o + P.PT.hold_gantry + Vector3(0.5, 0.1, 0), PI / 2)
	await frames(20)
	check(pl.is_on_floor() and y_is(0.0), "inside DL2: standing on the gantry")
	check(pl.spawn.distance_to(o + P.PT.hold_gantry) < 0.5, "gantry checkpoint taken")
	var log: Node = node(HOLD, "CargoLog")
	check(log != null and sees(log), "the cargo log is in sight from the door")
	if log:
		await scan(log)
	check(State.logbook.has("log_cargo"), "the cargo log goes in the logbook")
	check(await walk_to(at(-13.2, 0, -30), 0.3, 4.0), "walk to the gantry rail")
	var e0: int = pl.energy
	await secs(3.0)
	check(pl.energy == e0, "nothing can reach you on the gantry")
	var in_view := mites().filter(func(m): return sees(m))
	check(in_view.size() >= 1, "a mite is in plain sight from the gantry rail (%d of 3)" % in_view.size())

	# ---- down the container steps ----
	check(await walk_path([at(-12.6, 0, -36.3), at(-17.2, 0, -36.3)], 0.6, 8.0, true) and y_is(-0.8), "hop down from the gantry onto the 2-stack (y %.2f)" % (pl.global_position.y - o.y))
	var went: bool = await walk_to(at(-22.4, 0, -36.3), 0.6, 8.0, true)
	await frames(40)
	check(went and y_is(-3.4), "drop to the 1-stack (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(at(-21.2, 0, -34.3), 0.6, 8.0, true), "walk off the 1-stack")
	await frames(40)
	check(y_is(PIT), "down on the pit floor (y %.2f)" % (pl.global_position.y - o.y))
	check(pl.spawn.y < o.y - 5.0, "pit checkpoint taken")
	# ---- the first fight: on the pit floor, at your own level, with the view held level ----
	put(at(-12.0, PIT + 0.1, -30.0), PI / 2)
	await frames(10)
	var near := mites()
	near.sort_custom(func(a, b): return a.global_position.distance_to(pl.global_position) < b.global_position.distance_to(pl.global_position))
	var first: Node = near[0]
	var hp0: int = first.hp
	check(sees(first), "from the foot of the gantry the nearest mite is in sight (%.1f m)" % first.global_position.distance_to(pl.global_position))
	check(await shoot(first, "fire", 4), "target it (LT) with the view level, and fire")
	check(not is_instance_valid(first) or first.dead or first.hp < hp0, "beam fire hurts it")
	for m in mites():                        # the rest of the walk is about the room, not the mites
		m.hit(99, "missile")
	await frames(5)
	check(mites().is_empty(), "a missile kills a mite")
	put(at(-21.2, PIT + 0.1, -34.3), 0.0)
	await frames(10)

	# ---- back up by the containers: held jumps of 2.6 m ----
	await jump_toward(at(-21.2, 0, -37.3), 0.5, 0.1)
	check(y_is(-3.4) and pl.global_position.z < o.z - 35.6, "held jump from the floor onto the 1-stack (y %.2f)" % (pl.global_position.y - o.y))
	await walk_to(at(-21.8, 0, -36.3), 0.4, 4.0)
	await jump_toward(at(-18.0, 0, -36.3), 0.5, 0.1)
	check(y_is(-0.8), "held jump onto the 2-stack (y %.2f)" % (pl.global_position.y - o.y))
	await walk_to(at(-16.0, 0, -36.3), 0.4, 4.0)
	await jump_toward(at(-12.4, 0, -36.3), 0.3, 0.1)
	check(y_is(0.0), "hop back onto the gantry (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(at(-12, 0, -30), 0.8, 8.0), "walk back to DL2 along the gantry")

	# ---- back up by the stairs ----
	put(at(-17, PIT + 0.1, -34.5), 0.0)
	await frames(10)
	check(await walk_path([at(-13.6, 0, -34), at(-12.4, 0, -34), at(-12.4, 0, -20.2), at(-16, 0, -20.0), at(-26.6, 0, -19.8), at(-26.6, 0, -16.5)], 0.6, 10.0), "pit floor: through the arcade and the aft lane to the foot of the stairs")
	check(await walk_to(at(-12.6, 0, -16.5), 0.8, 14.0) and y_is(0.0, 0.4), "climb the stairs to the gantry (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(at(-12, 0, -30), 0.8, 10.0), "and along the gantry to DL2")

	# ---- the wreckage across the forward door ----
	var deb: Node = node(HOLD, "Debris")
	check(deb != null and deb.is_lockable() and not deb.is_in_group("scannable"), "the wreckage is there, a target, with no scan")
	put(at(-21, PIT + 0.1, -41.5), 0.0)
	await frames(10)
	check(deb != null and sees(deb), "it is in sight from the middle of the forecourt")
	for x: float in [-21.0, -24.6, -17.4]:
		put(at(x, PIT + 0.1, -44.4), 0.0)
		await frames(5)
		await walk_to(at(-21, 0, -47.6), 0.3, 2.0)
		check(pl.global_position.z - o.z > -46.0, "no way past the wreckage from x %.1f (stopped at z %.2f)" % [x, pl.global_position.z - o.z])
	put(at(-21, PIT + 0.1, -41.5), 0.0)
	await frames(10)
	check(await shoot(deb, "fire", 4), "target the wreckage and fire")
	check(is_instance_valid(deb) and not deb.broken, "plain shots only scorch it")
	check(await charge_shoot(deb), "target it and let a charged shot go")
	await frames(10)
	check(not is_instance_valid(deb) or deb.broken, "a charged shot blows it apart")
	check(g.taken.has("lv_hold:debris"), "and it stays gone (lv_hold:debris)")
	check(await walk_to(at(-21, 0, -45.6), 0.5, 5.0), "the way to DL3 is open")
	check(await shoot_door(door("DL3")), "DL3 opens to a shot (it has no story lock)")
	g.world.reload(HOLD)
	await frames(10)
	check(node(HOLD, "Debris") == null, "room built again: the wreckage does not come back")
	g.queue_free()
	await frames(5)

	# ---- a missile does it too ----
	await start(HOLD, {"lv_power": true})
	for m in mites():
		m.hit(99, "missile")
	deb = node(HOLD, "Debris")
	put(at(-21, PIT + 0.1, -41.5), 0.0)
	await frames(10)
	check(await shoot(deb, "missile", 1), "target the wreckage with a missile")
	await frames(20)
	check(not is_instance_valid(deb) or deb.broken, "a missile blows it apart too")
	g.queue_free()
	await frames(5)

	# ---- the alarm state ----
	await start(HOLD, {"lv_power": true, "lv_gun_dead": true, "lv_boss_dead": true, "lv_escape": true})
	standard_checks(HOLD)
	check(mites().is_empty(), "alarm: no mites")
	put(o + P.PT.hold_gantry + Vector3(0, 0.1, 0), PI)
	await frames(10)
	check(await walk_path([at(-12.4, 0, -16.5), at(-26.6, 0, -16.5), at(-26.6, 0, -19.8), at(-16, 0, -20.0), at(-12.4, 0, -20.2), at(-12.4, 0, -41.0), at(-14.5, 0, -44.2), at(-21, 0, -44.2)], 0.7, 14.0), "alarm: walk from DL2 down the stairs and through the arcade to DL3")
	check(y_is(PIT) and pl.global_position.distance_to(dl3) < 5.0, "alarm: standing in front of DL3")
	check(not door("DL2").locked and not door("DL3").locked, "alarm: no door is held")
	finish()
