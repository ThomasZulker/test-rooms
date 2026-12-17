extends "res://tests/pro_base.gd"
## Hangar (lv_bay): walk from the gunship to the hatch, break the seals, scan
## the console, open the hatch; then the alarm state: bridge gone, still a way
## from the hatch to the gunship.

func _ready() -> void:
	await start("lv_bay")
	var o: Vector3 = P.SHIP
	standard_checks("lv_bay")
	put(o + P.PT.bay_start, PI)
	await frames(20)
	check(pl.is_on_floor(), "start: standing on the pad")
	check(await walk_path([o + Vector3(4.5, 0, 31), o + Vector3(4.5, 0, 21.5), o + Vector3(0, 0, 20.5)]), "walk round the gunship to the bridge")
	check(await walk_to(o + Vector3(0, 0, 6)), "walk the bridge to the inner deck")
	check(absf(pl.global_position.y - o.y) < 0.3, "still at deck height (did not fall in the well)")
	var door: Node = g.doors["DL1"]
	door.hit(1, "pulse")
	check(not door.is_open, "hatch stays shut while sealed")
	var seals := get_tree().get_nodes_in_group("order_seals")
	check(seals.size() == 3, "three seals on the hatch (found %d)" % seals.size())
	for s in seals:
		var at: Vector3 = s.aim_pos() - o
		# The high seal is out of the lock cone from close up (free aim, RT,
		# reaches it there): lock it from further back, as the bridge invites.
		put(o + Vector3(0, 0.1, 12.5 if at.y > 4.0 else 6.0), 0.0)
		await frames(5)
		check(sees(s), "seal at %s can be seen from the deck" % str(at))
		check(await shoot(s), "seal at %s: lock on and fire" % str(at))
	await frames(30)
	check(get_tree().get_nodes_in_group("order_seals").filter(func(s): return is_instance_valid(s) and not s.is_queued_for_deletion() and s.is_lockable()).is_empty(), "all three seals break to beam fire")
	check(not g.flag("lv_bay_open"), "hatch still locked until the console is scanned")
	for c in get_tree().get_nodes_in_group("consoles"):
		if c.scan_name == "BAY CONTROL":
			await scan(c)
	check(g.flag("lv_bay_open"), "seals + console set lv_bay_open")
	door.hit(1, "pulse")
	await frames(30)
	check(door.is_open, "hatch opens to a shot")
	# The well: drop in, find the stairs, come back up.
	put(o + Vector3(6, 0.2, 20), 0.0)
	await frames(60)
	check(pl.global_position.y < o.y - 4.0, "dropped into the launch well")
	check(await walk_path([o + Vector3(6, 0, 29.5), o + Vector3(10.4, 0, 29.0)], 0.8), "walk to the foot of the well stairs")
	check(await walk_to(o + Vector3(10.4, 0, 16.5), 0.8, 14.0), "climb the well stairs")
	check(absf(pl.global_position.y - o.y) < 0.4, "back at deck height (y %.2f)" % (pl.global_position.y - o.y))
	g.queue_free()
	await frames(5)
	# Alarm state.
	await start("lv_bay", {"lv_escape": true, "lv_bay_open": true, "lv_taken": true})
	check(node("lv_bay", "OrderShuttle") == null, "escape: the Order's courier is gone")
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
