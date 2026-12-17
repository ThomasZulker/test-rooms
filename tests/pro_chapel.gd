extends "res://tests/pro_base.gd"
## Sanctuary (lv_chapel): in from DL5 to the meeting point, Cade and the
## burned tablet in sight, the clear aisle, the muster station, the terminal;
## then the room after the Readers have taken him, and the alarm state.

var o: Vector3

func L(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

func by_lore(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("lore_id") == id and not n.is_queued_for_deletion():
			return n
	return null

func _ready() -> void:
	await start("lv_chapel")
	o = P.SHIP
	standard_checks("lv_chapel", ["QUARRY: BROTHER CADE"])
	# ---- in from the wound ----
	put(L(-6.3, 0.1, -74), -PI / 2)
	await frames(40)
	check(pl.is_on_floor() and absf(pl.global_position.y - o.y) < 0.2, "start: on the floor inside DL5")
	var cade: Node = node("lv_chapel", "Cade")
	check(cade != null, "node 'Cade' exists")
	check(cade != null and cade.is_in_group("scannable") and cade.scan_name != "" and cade.scan_text != "", "Cade can be scanned ('%s')" % (cade.scan_name if cade else ""))
	check(cade != null and cade.global_position.distance_to(o + P.PT.chapel_cade) < 0.05 and absf(cade.rotation.y) < 0.01, "Cade is at PT chapel_cade, facing the niche wall")
	check(cade != null and sees(cade), "Cade is in sight from the door (DL5)")
	var candle: Node = node("lv_chapel", "Candle")
	check(candle != null and sees(candle), "the candle is in sight from the door")
	check(await walk_to(o + P.PT.chapel_meet, 0.4, 6.0), "walk from inside DL5 to PT chapel_meet")
	check(pl.spawn.distance_to(L(-6.0, 0.1, -74)) < 0.5, "the DL5 checkpoint took")
	face(o + P.PT.chapel_cade)
	await frames(3)
	check(cade != null and sees(cade), "Cade is in sight from chapel_meet")
	var brand: Node = node("lv_chapel", "Brand")
	var bspot: Node = by_lore("brand_tablet")
	check(brand != null, "node 'Brand' exists")
	check(bspot != null and brand != null and brand.is_ancestor_of(bspot), "the tablet's scan spot belongs to node 'Brand'")
	check(bspot != null and sees(bspot), "the tablet's scan spot is in sight from chapel_meet")
	if bspot:
		check(bspot.global_position.distance_to(L(0, 1.1, -78.4)) < 0.4, "the tablet is on the stand at about (0, 1.1, -78.4)")
	# ---- the aisle the scene is played in ----
	put(L(0, 0.1, -82.5), PI)
	await frames(10)
	check(await walk_to(L(0, 0, -78.5), 0.6, 4.0), "clear straight walk from (0,0,-82.5) to (0,0,-78.5)")
	var clear := true
	for z in range(-83, -69):
		for x: float in [-1.3, 0.0, 1.3]:
			if absf(x) < 0.01 and z == -78:
				continue        # the stand (its post is 0.15 m in radius)
			if absf(floor_y(L(x, 0.6, z)) - o.y) > 0.05 or not clear_line(L(x, 0.6, z - 0.4), L(x, 0.6, z + 0.4)):
				clear = false
				print("    (aisle blocked at x %.1f z %d)" % [x, z])
	check(clear, "central aisle clear and level, 3 m wide, z -83 to -70 (but for the stand)")
	check(pl.spawn.distance_to(L(0, 0.1, -80)) < 0.5, "the checkpoint in front of DL6 took")
	var door: Node = g.doors["DL6"]
	door.hit(1, "pulse")
	await frames(20)
	check(not door.is_open, "DL6 stays shut until lv_taken")
	# ---- the muster station ----
	var st: Node = null
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("kind") == "muster":
			st = n
	check(st != null and st.global_position.distance_to(o + P.PT.chapel_station) < 0.05, "muster station at PT chapel_station")
	put(L(0, 0.1, -66.3), -PI / 2)
	pl.energy = 10
	pl.missiles = 0
	await frames(10)
	check(await walk_to(L(4.9, 0, -66.3), 0.5, 5.0), "walk from the aisle between the rails to the station")
	await secs(0.6)
	check(pl.energy == pl.max_energy and pl.missiles == pl.max_missiles, "station restores energy (%d) and missiles (%d)" % [pl.energy, pl.missiles])
	# ---- the rails can be jumped ----
	put(L(-3.2, 0.1, -64.5), 0.0)
	await frames(10)
	await jump_toward(L(-3.2, 0, -67.0), 0.2, 0.05)
	await frames(20)
	check(pl.global_position.z < o.z - 65.6 and absf(pl.global_position.y - o.y) < 0.2, "a kneeling rail can be jumped (landed at z %.1f)" % (pl.global_position.z - o.z))
	# ---- the terminal, the niche wall ----
	var term: Node = by_lore("cade_testimony")
	put(L(6.0, 0.1, -77.6), PI)
	await frames(10)
	check(term != null and sees(term), "the chapel terminal (Cade's recording) is there and in sight")
	var strip: Node = by_lore("chapel_stripped")
	put(L(2.0, 0.1, -79.5), 0.0)
	await frames(10)
	check(strip != null and sees(strip), "the niche wall scan spot is there and in sight")
	if strip:
		check(strip.global_position.y - o.y > 1.2 and strip.global_position.y - o.y < 2.0, "niche wall scan spot at eye level (y %.2f)" % (strip.global_position.y - o.y))
	check(await walk_path([L(4.5, 0, -79.0), L(4.5, 0, -81.6)], 0.5, 5.0), "walk up the steps onto the starboard platform")
	check(absf(pl.global_position.y - o.y - 0.6) < 0.1, "platform is 0.6 m up (y %.2f)" % (pl.global_position.y - o.y))
	g.queue_free()
	await frames(5)

	# ---- after the scene: lv_taken ----
	await start("lv_chapel", {"lv_taken": true})
	standard_checks("lv_chapel")
	check(node("lv_chapel", "Cade") == null, "taken: no 'Cade' node")
	check(node("lv_chapel", "Brand") == null and by_lore("brand_tablet") == null, "taken: no 'Brand' node, no tablet scan")
	check(node("lv_chapel", "Candle") != null, "taken: 'Candle' still there")
	put(o + P.PT.chapel_meet + Vector3(0, 0.1, 0), 0.0)
	await frames(10)
	check(await walk_to(L(0, 0, -82.3), 0.6, 6.0), "taken: clear straight walk from chapel_meet to DL6")
	door = g.doors["DL6"]
	door.hit(1, "pulse")
	await frames(30)
	check(door.is_open, "taken: DL6 opens to a shot")
	g.queue_free()
	await frames(5)

	# ---- alarm state ----
	await start("lv_chapel", {"lv_escape": true, "lv_taken": true})
	standard_checks("lv_chapel")
	check(node("lv_chapel", "Fire") != null, "alarm: fire in the sanctuary")
	check(node("lv_chapel", "Cade") == null and node("lv_chapel", "Candle") != null, "alarm: Cade gone, candle still there")
	put(L(0, 0.1, -81.6), PI)
	await frames(10)
	check(await walk_path([L(-1.3, 0, -79.5), L(-1.5, 0, -75), L(-6.2, 0, -74)], 0.5, 8.0), "alarm: walk from DL6 to DL5")
	check(await walk_path([L(-1.5, 0, -74), L(-1.2, 0, -79.5), L(0, 0, -82.3)], 0.5, 8.0), "alarm: and back to DL6")
	put(L(0, 0.1, -66.3), -PI / 2)
	await frames(10)
	check(await walk_to(L(4.9, 0, -66.3), 0.5, 5.0), "alarm: the station can still be reached")
	finish()
