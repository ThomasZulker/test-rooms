extends "res://tests/pro_base.gd"
## The Flue (ba_flue): walk and drop the whole way from the vent landing to
## the furnace door with real input, timed; the grapple swing; the way down
## from three other places (the damper, the feed gallery, the porch roof);
## the scans; the door.
const M := preload("res://scripts/prologue/ba_parts.gd")
const C := Vector3(0, 0, -11)
const RW := 7.15          # where the bot walks on the wall walk

func at(deg: float, y := 0.0, r := RW) -> Vector3:
	return P.BASTION + M.pol(C, deg, r, y)

func arc(from: float, to: float, step := 11.0) -> Array:
	var out := []
	var d := from
	while d < to - 0.01:
		out.append(at(d))
		d += step
	out.append(at(to))
	return out

func py() -> float:
	return pl.global_position.y - P.BASTION.y

## The plain way down from an angle on the route (90 = the start, rising to
## 580 at the foot of the last stair) to the floor in front of the door.
func way_down(from: float) -> Array:
	var pts := []
	var d := from
	for stop: float in [132.0, 180.0, 212.0, 230.0, 285.0, 303.0, 352.0, 404.0, 470.0, 512.0, 534.0, 540.0, 580.0]:
		if stop > d:
			pts.append_array(arc(d, stop))
			d = stop
	pts.append(P.BASTION + Vector3(-5.6, 0, -13.6))
	pts.append(P.BASTION + Vector3(0, 0, -14.0))
	pts.append(P.BASTION + Vector3(0, 0, -18.6))
	return pts

func at_door() -> bool:
	var p: Vector3 = pl.global_position - P.BASTION
	return absf(p.y + 30.0) < 0.4 and absf(p.x) < 2.5 and p.z < -17.5

func _ready() -> void:
	await start("ba_flue")
	var o: Vector3 = P.BASTION
	standard_checks("ba_flue")
	var room: Node = g.rooms["ba_flue"]
	check(room.get_node_or_null("Hearer1") != null and room.get_node_or_null("Hearer2") != null, "two Hearers at the feed gallery")
	check(get_tree().get_nodes_in_group("lockable").filter(func(n): return n.has_method("grapple_point")).size() == 1, "exactly one grapple anchor")

	# ---- the whole descent, on foot ----
	put(o + P.PT.flue_start, 0.0)
	await frames(30)
	check(pl.is_on_floor() and absf(py()) < 0.3, "start: standing on the top landing (y %.2f)" % py())
	var spots := {}
	for s in kids("ba_flue", "lore_id"):
		spots[s.lore_id] = s
	check(spots.has("flue_whitewall") and spots.has("flue_feed") and spots.has("flue_cast"), "three scan spots: slit, hopper, founder's slate")
	if spots.has("flue_whitewall"):
		put(o + Vector3(1.8, 0.1, -4.6), 0.0)
		await frames(10)
		check(sees(spots.flue_whitewall), "the slit can be seen from the landing")
		var h: float = spots.flue_whitewall.global_position.y - floor_y(pl.global_position + Vector3(0, 1, 0))
		check(h > 1.2 and h < 2.0, "slit scan spot at eye level (%.2f m)" % h)
		await scan(spots.flue_whitewall)
		check(g.logbook.has("flue_whitewall"), "scanning the slit logs Whitewall")
	put(o + P.PT.flue_start, 0.0)
	await frames(20)
	var f0 := max_frames
	var path := way_down(90.0)
	var ok := await walk_path(path, 0.7, 8.0, true)
	var took := float(f0 - max_frames) / 60.0
	check(ok and at_door(), "walk and drop from the vent landing to the door (at %s)" % str((pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))))
	print("  time: top landing to the door on foot, %.1f s" % took)
	check(took < 60.0, "the plain descent takes under a minute for a bot that never stops (%.1f s)" % took)
	var door: Node = g.doors["DB1"]
	face(door.aim_pos())
	await frames(5)
	await tap("fire", 2)
	await frames(40)
	check(door.is_open, "DB1 opens to a shot from the porch")

	# ---- scans on the way ----
	if spots.has("flue_feed"):
		put(at(318, -14.9), 0.0)
		await frames(20)
		check(absf(py() + 15.0) < 0.3, "feed gallery floor at y -15 (%.2f)" % py())
		face(spots.flue_feed.global_position)
		await frames(3)
		check(sees(spots.flue_feed), "the hopper's scan spot can be seen from the gallery")
		var h2: float = spots.flue_feed.global_position.y - (o.y - 15.0)
		check(h2 > 1.2 and h2 < 2.0, "hopper scan spot at eye level (%.2f m)" % h2)
		check(sees(room.get_node("Hearer1")) and sees(room.get_node("Hearer2")), "both Hearers in plain sight from the gallery")
	if spots.has("flue_cast"):
		put(at(450, -20.9, 6.6), PI)
		await frames(20)
		check(absf(py() + 21.0) < 0.3, "swing ledge at y -21 (%.2f)" % py())
		check(sees(spots.flue_cast), "the founder's slate can be seen from the swing ledge")
		var h3: float = spots.flue_cast.global_position.y - (o.y - 21.0)
		check(h3 > 1.2 and h3 < 2.0, "slate scan spot at eye level (%.2f m)" % h3)

	# ---- the grapple swing: south tongue to the porch roof ----
	var gp: Node = get_tree().get_nodes_in_group("lockable").filter(func(n): return n.has_method("grapple_point"))[0]
	put(at(450, -20.9, 6.4), 0.0)
	await frames(20)
	check(sees(gp), "the anchor is in sight from the tongue")
	check(gp.global_position.distance_to(pl.eye_pos()) < 16.0, "anchor within 16 m of the tongue (%.1f m)" % gp.global_position.distance_to(pl.eye_pos()))
	var f1 := max_frames
	face(gp.global_position)
	press("move_forward")
	await secs(0.22)
	press("jump")
	await secs(0.25)
	press("lock")
	await frames(3)
	release("jump")
	var latched := false
	var n := 300
	while n > 0:
		n -= 1
		await frames(1)
		latched = latched or pl.grappling
		var p: Vector3 = pl.global_position - o
		# let go at the far end of the swing, over the porch roof
		if latched and p.z < -16.2 and pl.velocity.z > -2.5:
			break
		if pl.is_on_floor() and n < 280:
			break
	release("lock")
	var m := 180
	while m > 0 and not pl.is_on_floor():
		m -= 1
		await frames(1)
	release("move_forward")
	await frames(10)
	check(latched, "the grapple line latches in mid-air")
	var lp: Vector3 = pl.global_position - o
	check(absf(lp.y + 23.2) < 0.4 and lp.z < -15.4, "the swing lands on the porch roof (at %s)" % str(lp.snapped(Vector3(0.1, 0.1, 0.1))))
	print("  time: the swing, tongue to porch roof, %.1f s" % (float(f1 - max_frames) / 60.0))
	# from the porch roof: buttress step, floor, door
	put(o + Vector3(0, -23.1, -17.0), 0.0)
	await frames(10)
	ok = await walk_path([o + Vector3(4.2, 0, -17.2), o + Vector3(5.6, 0, -17.2), o + Vector3(5.6, 0, -14.6), o + Vector3(0, 0, -14.4), o + Vector3(0, 0, -18.6)], 0.6, 8.0, true)
	check(ok and at_door(), "from the porch roof: buttress step, floor, door (at %s)" % str((pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))))

	# ---- no traps: three other places, all the way down ----
	put(at(215, -6.9), 0.0)
	await frames(15)
	ok = await walk_path(way_down(215.0), 0.7, 8.0, true)
	check(ok and at_door(), "from ledge C (y -7): down to the door (at %s)" % str((pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))))
	put(at(322, -14.9), 0.0)
	await frames(15)
	ok = await walk_path(way_down(322.0), 0.7, 8.0, true)
	check(ok and at_door(), "from the feed gallery: down to the door (at %s)" % str((pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))))
	# off the top landing into the shaft: you land on the damper, walk off its low side, and go on
	put(o + P.PT.flue_start, 0.0)
	await frames(10)
	await walk_to(o + Vector3(0, 0, -8.6), 0.5, 4.0)
	await secs(1.6)
	check(py() < -10.0 and py() > -16.0 and pl.is_on_floor(), "stepping off the landing drops you on the damper (y %.1f)" % py())
	await walk_to(o + Vector3(0, 0, -5.6), 0.4, 5.0)
	await secs(1.2)
	check(pl.is_on_floor() and absf(py() + 21.0) < 0.4, "off the damper's low edge onto the swing ledge (y %.1f)" % py())
	ok = await walk_path(way_down(456.0), 0.7, 8.0, true)
	check(ok and at_door(), "from the damper: down to the door (at %s)" % str((pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))))
	finish()
