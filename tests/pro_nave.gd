extends "res://tests/pro_base.gd"
## Sleepers' Nave (lv_nave): in from the hangar on berth power, the ward
## console brings the bus up and releases the hold door, the route to the
## hold, the stairs and gallery, the scans; then the escape run back through
## it (gallery hatch -> broken bridge -> stairs -> hangar hatch), both ways.

var o: Vector3

func L(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

func by_lore(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("lore_id") == id and not n.is_queued_for_deletion():
			return n
	return null

func by_name(nm: String) -> Node:
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("scan_name") == nm and not n.is_queued_for_deletion():
			return n
	return null

func _ready() -> void:
	o = P.SHIP
	if "--escape" in OS.get_cmdline_user_args():
		await escape()
		finish()
		return
	await start("lv_nave", {"lv_bay_open": true})
	standard_checks("lv_nave")
	check(kids("lv_nave", "hp").is_empty(), "no enemies in the nave")
	var pw: Node = node("lv_nave", "NavePower")
	check(pw != null and not pw.on, "node 'NavePower' exists and the bus is down")
	# ---- in from the hangar ----
	put(L(0, 0.1, -3), 0.0)
	await frames(30)
	check(pl.is_on_floor() and absf(pl.global_position.y - o.y) < 0.2, "start: on the floor inside DL1")
	var d2: Node = g.doors["DL2"]
	var d8: Node = g.doors["DL8"]
	var pod: Node = by_lore("sleeper_pod")
	check(pod != null, "the sleeper berth scan exists")
	check(await walk_to(L(0, 0, -11.5), 0.5, 6.0), "walk up the aisle to the first berths")
	check(pod != null and sees(pod), "the sleeper berth scan is in sight from the aisle")
	var con: Node = by_name("WARD CONSOLE")
	check(con != null, "the ward console exists")
	check(await walk_to(L(0, 0, -22.4), 0.5, 6.0), "walk on up to the ward dais")
	check(pl.global_position.y - o.y > 0.3, "the dais can be walked onto (y %.2f)" % (pl.global_position.y - o.y))
	check(con != null and sees(con), "the ward console's screen is in sight from the dais")
	check(pl.spawn.distance_to(L(0, 0.5, -22.6)) < 0.6, "the dais checkpoint took")
	# the hold door is shut on berth power
	put(L(-5.5, 0.1, -30), PI / 2)
	await frames(10)
	d2.hit(1, "pulse")
	await frames(20)
	check(not d2.is_open, "DL2 (hold) stays shut on berth power")
	put(L(0, 0.5, -22.4), 0.0)
	await frames(10)
	if con:
		await scan(con)
	check(g.flag("lv_power"), "scanning the ward console sets lv_power")
	check(pw != null and pw.on, "NavePower comes up")
	await secs(4.5)
	# ---- the way to the hold: off the dais on the port side, through the wide arch ----
	check(await walk_path([L(-1.9, 0, -24.6), L(-2.2, 0, -28.5), L(-5.6, 0, -30)], 0.5, 6.0), "dais -> port side -> the wide arch toward the hold")
	var pd: Node = by_lore("painted_door")
	check(pd != null and sees(pd), "the painted-out emblem scan is in sight on the way")
	check(await shoot_door(d2), "DL2 opens to a shot once the bus is up")
	# ---- the bulkhead ----
	put(L(0, 0.1, -50), 0.0)
	await frames(10)
	var bh: Node = by_lore("nave_bulkhead")
	check(await walk_to(L(0, 0, -55.5), 0.5, 5.0), "walk to the sanctuary bulkhead")
	check(bh != null and sees(bh), "the bulkhead scan is in sight")
	# ---- stairs and gallery ----
	put(L(2.5, 0.1, -3), 0.0)
	await frames(10)
	check(await walk_path([L(6, 0, -3.2), L(6, 0, -6), L(6, 5, -14.6)], 0.5, 8.0), "aisle -> starboard bay -> up the stairs")
	check(absf(pl.global_position.y - (o.y + 5.0)) < 0.25, "the stairs end on the gallery (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(L(6, 5, -17.3), 0.5, 4.0), "along the gallery to the lockers")
	var icon: Node = by_lore("pocket_icon")
	check(icon != null and sees(icon), "the lockers' scan is in sight")
	check(await walk_to(L(6, 5, -22.6), 0.5, 4.0), "on to the captain's terminal")
	var cap: Node = by_lore("captain_log")
	check(cap != null and sees(cap), "the captain's log is in sight")
	check(await walk_to(L(6, 5, -34), 0.5, 6.0), "over the bridge to the gallery hatch")
	check(pl.spawn.distance_to(L(6.5, 5.1, -34)) < 0.6, "the gallery checkpoint took")
	face(d8.global_position)
	d8.hit(1, "pulse")
	await frames(20)
	check(not d8.is_open, "DL8 (spine) stays shut until the escape")
	var crates := 0
	for c in g.rooms["lv_nave"].get_children():
		if c.get("look") != null and c.has_method("hit"):
			crates += 1
	check(crates >= 3, "supply crates on the gallery (%d)" % crates)
	# nothing in the room can hold a door
	check(not d2.locked and not d8.locked and not g.doors["DL1"].locked, "no door is held by a script")
	finish()

## Shoot a door the way a player does: face it, free aim is not needed at door height.
func shoot_door(d: Node) -> bool:
	face(d.aim_pos())
	await frames(4)
	await tap("fire", 2)
	await frames(40)
	return d.is_open

func escape() -> void:
	await start("lv_nave", {"lv_bay_open": true, "lv_power": true, "lv_hold_trap": true, "lv_hold_clear": true, "lv_met": true, "lv_taken": true, "lv_boss_dead": true, "lv_escape": true})
	standard_checks("lv_nave")
	check(kids("lv_nave", "hp").is_empty(), "alarm: no enemies in the nave")
	var d1: Node = g.doors["DL1"]
	# ---- the short way: jump the broken bridge ----
	put(L(6.5, 5.1, -34), PI)
	await frames(30)
	check(absf(pl.global_position.y - (o.y + 5.0)) < 0.25, "alarm: start on the gallery inside DL8")
	check(await walk_to(L(6, 5, -30.0), 0.4, 4.0), "alarm: gallery to the broken end of the bridge")
	await jump_toward(L(6, 5, -22), 0.35, 0.12)
	check(absf(pl.global_position.y - (o.y + 5.0)) < 0.3 and pl.global_position.z - o.z > -26.2, "alarm: the 2.8 m gap can be jumped (landed at %s)" % str(pl.global_position - o))
	check(await walk_path([L(6, 5, -14.4), L(6, 0, -4.4), L(2.5, 0, -3.0), L(0, 0, -3.4)], 0.5, 8.0), "alarm: gallery -> stairs -> the hangar hatch")
	check(await shoot_door(d1), "alarm: DL1 opens to a shot")
	# ---- the other way: fall into the cold plant and walk round ----
	put(L(6.5, 5.1, -34), PI)
	await frames(10)
	check(await walk_to(L(6, 5, -29.4), 0.4, 4.0), "alarm: gallery to the gap again")
	face(L(6, 5, -22))
	press("move_forward")
	await secs(0.5)
	release("move_forward")
	await secs(1.2)
	check(pl.global_position.y - o.y < 1.5, "alarm: walking off the broken end drops into the cold plant (y %.2f)" % (pl.global_position.y - o.y))
	check(pl.energy > 0, "alarm: the drop does not kill")
	check(await walk_path([L(2.4, 0, -27.6), L(2.6, 0, -21.0), L(2.6, 0, -12.0), L(0, 0, -3.4)], 0.5, 8.0, true), "alarm: cold plant -> aisle -> round the fallen rib -> the hangar hatch")
	var sh: Node = by_name("BERTH SHUTTER")
	check(sh != null, "alarm: the berth shutters can be scanned")
	check(by_lore("sleeper_pod") == null, "alarm: the open-berth scan is gone")
