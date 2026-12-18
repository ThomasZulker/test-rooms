extends "res://tests/pro_base.gd"
## Undercroft (lv_crawl): the pump room, conduit 3 in ball form (grate, bomb
## jump up the step, the hidden cable locker), the stair hall up to DL4, the
## way back, and the alarm state.

var o: Vector3

func L(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

## How many collision shapes a bomb's blast sphere touches at p (bomb3d.gd
## looks at 16 at most: the grate must be among them).
func blast_count(p: Vector3) -> int:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.6
	q.shape = sh
	q.transform = Transform3D(Basis(), p)
	return g.world.get_world_3d().direct_space_state.intersect_shape(q, 64).size()

func ball_y() -> float:
	return pl.global_position.y - o.y

## Against the step in ball form: lay a bomb, keep pushing forward.
func bomb_jump_to(p: Vector3) -> bool:
	await ball_stop()
	tap("fire", 2)
	return await roll_to(p, 0.4, 3.0)

func conduit_in(tag: String) -> void:
	await morph(true)
	check(pl.morphed, tag + "ball form on in the pump room")
	check(await roll_to(L(-28.2, 0, -52), 0.4, 5.0), tag + "roll into the conduit as far as grate 1")
	check(not await roll_to(L(-30, 0, -52), 0.4, 1.2), tag + "grate 1 stops the ball")
	var n1 := blast_count(pl.global_position + Vector3(0, 0.25, 0))
	check(n1 < 14, tag + "bomb at grate 1 touches few enough shapes (%d, limit 16)" % n1)
	await bomb()
	check(g.taken.has("lv_crawl:grate1"), tag + "a ball bomb breaks grate 1")
	check(await roll_path([L(-31, 0, -52), L(-31, 0, -56), L(-27.8, 0, -56)], 0.45, 6.0), tag + "roll on round two turns to the foot of the step")
	check(not await roll_to(L(-26, 0, -56), 0.4, 1.2), tag + "the step stops the ball")
	check(absf(ball_y() + 6.0) < 0.1, tag + "still on the low floor (y %.2f)" % ball_y())
	check(await bomb_jump_to(L(-25.4, 0, -56)), tag + "bomb jump: lay a bomb at the step, stay on it, push forward")
	await ball_stop()
	check(absf(ball_y() + 5.0) < 0.1, tag + "the ball is up the step (y %.2f, want -5.00)" % ball_y())

## Pictures of the conduit as it is played, in ball form (the screenshot tool
## cannot go in there). Needs a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/pro_crawl.tscn -- --shots=/tmp/dir
var shot_dir := ""
var shot_n := 0

func shot() -> void:
	await ball_stop()
	await frames(50)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join("ball_%d.png" % shot_n))
	print("SHOT ball_%d at %s" % [shot_n, str(pl.global_position - o)])
	shot_n += 1

func tour() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	g.hud.visible = false
	put(L(-24.6, -5.9, -51.7), PI / 2)
	await frames(20)
	await morph(true)
	await roll_to(L(-26.2, 0, -52), 0.3, 3.0)
	await shot()                                    # 0: the mouth, from the pump room
	await roll_to(L(-28.2, 0, -52), 0.4, 3.0)
	await shot()                                    # 1: at grate 1
	await bomb()
	await roll_path([L(-31, 0, -52), L(-31, 0, -54.6)], 0.4, 4.0)
	await shot()                                    # 2: round the first turn, the chase slot
	await roll_path([L(-31, 0, -56), L(-28.2, 0, -56)], 0.4, 4.0)
	await shot()                                    # 3: the foot of the step
	await roll_to(L(-27.4, 0, -56), 0.3, 2.0)
	await bomb_jump_to(L(-24.6, 0, -56))
	await shot()                                    # 4: up the step, the long run, a slot into the pump room
	await roll_to(L(-14.6, 0, -56), 0.4, 5.0)
	await shot()                                    # 5: the side grate
	await roll_to(L(-13.4, 0, -56), 0.3, 2.0)
	await bomb()
	await roll_to(L(-13, 0, -54.9), 0.3, 3.0)
	await shot()                                    # 6: into the cable locker
	await roll_path([L(-13, 0, -56), L(-11, 0, -56), L(-11, 0, -58.2)], 0.4, 5.0)
	await shot()                                    # 7: out into the stair hall
	get_tree().quit(0)

func _ready() -> void:
	await start("lv_crawl")
	o = P.SHIP
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shot_dir = a.substr(8)
	if shot_dir != "":
		await tour()
		return
	standard_checks("lv_crawl")
	# ---- the pump room ----
	put(L(-21, -5.9, -50.2), 0.0)
	await frames(20)
	check(pl.is_on_floor() and absf(ball_y() + 6.0) < 0.2, "start: on the pump room floor inside DL3")
	var note: Node = null
	for c in get_tree().get_nodes_in_group("consoles"):
		if c.lore_id == "crawl_note":
			note = c
	check(note != null and sees(note), "the maintenance tag terminal can be seen from the door")
	check(await walk_to(L(-25.6, 0, -52), 0.5), "walk to the mouth of the conduit")
	check(not await walk_to(L(-28.2, 0, -52), 0.4, 2.0), "standing, the hunter cannot walk into the conduit")
	put(L(-25.4, -5.9, -52), PI / 2)
	await frames(10)
	await conduit_in("")
	# No room to stand anywhere in the conduit.
	check(await roll_to(L(-21, 0, -56), 0.4, 4.0), "roll on behind the pump room")
	await ball_stop()
	await tap("morph", 2)
	await frames(20)
	check(pl.morphed, "no room to stand up inside the conduit")
	# ---- the hidden cable locker ----
	check(await roll_to(L(-13.3, 0, -56), 0.4, 5.0), "roll to the side grate")
	check(not await roll_to(L(-13, 0, -54.5), 0.4, 1.2), "grate 2 closes the side branch")
	var n2 := blast_count(pl.global_position + Vector3(0, 0.25, 0))
	check(n2 < 14, "bomb at grate 2 touches few enough shapes (%d, limit 16)" % n2)
	await bomb()
	check(g.taken.has("lv_crawl:grate2"), "a ball bomb breaks grate 2")
	check(await roll_path([L(-13, 0, -54.6), L(-13.3, 0, -52.9)], 0.4, 5.0), "roll into the cable locker")
	await ball_stop()
	await morph(false)
	check(not pl.morphed, "room to stand up in the cable locker")
	var spot: Node = null
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("lore_id") == "crawl_niche":
			spot = n
	check(spot != null and sees(spot), "the niche scan spot is there and in sight")
	if spot:
		var h: float = spot.global_position.y - floor_y(pl.global_position + Vector3(0, 0.5, 0))
		check(h > 1.2 and h < 2.0, "niche scan spot at eye level (%.2f m above the floor)" % h)
	check(node("lv_crawl", "NicheCandle") != null, "the candle burns in the niche")
	check(kids("lv_crawl", "look").size() == 2, "two supply crates in the niche (found %d)" % kids("lv_crawl", "look").size())
	# ---- on to the stair hall ----
	await morph(true)
	check(await roll_path([L(-13, 0, -54.6), L(-13, 0, -56), L(-11, 0, -56), L(-11, 0, -58.6)], 0.4, 6.0), "roll out of the locker and on into the stair hall")
	await ball_stop()
	await morph(false)
	check(not pl.morphed, "stand up at the foot of the stair")
	check(absf(ball_y() + 5.0) < 0.2, "foot of the stair is at y -5 (y %.2f)" % ball_y())
	check(not await walk_to(L(-11, 0, -56.2), 0.4, 2.0), "standing, the hunter cannot walk back into the conduit")
	check(await walk_path([L(-12.5, 0, -59), L(-21.5, 0, -59), L(-24, 0, -59.6)], 0.6, 12.0), "walk up the stair to DL4")
	check(absf(ball_y()) < 0.3, "on the landing in front of DL4 (y %.2f)" % ball_y())
	check(pl.spawn.distance_to(L(-24, 0.1, -59.3)) < 0.5, "the landing checkpoint took")
	# ---- the way back ----
	check(await walk_path([L(-21.5, 0, -59), L(-12, 0, -59)], 0.6, 12.0), "walk back down the stair")
	await morph(true)
	check(await roll_path([L(-11, 0, -58), L(-11, 0, -56), L(-25, 0, -56), L(-30.6, 0, -56), L(-31, 0, -52), L(-28, 0, -52), L(-25, 0, -52)], 0.45, 8.0), "return trip in ball form: off the step, round the turns, out into the pump room")
	await ball_stop()
	check(absf(ball_y() + 6.0) < 0.1, "back on the pump room floor (y %.2f)" % ball_y())
	await morph(false)
	check(not pl.morphed, "stand up in the pump room")
	check(await walk_to(L(-21, 0, -50.4), 0.6), "walk back to DL3")
	check(pl.spawn.distance_to(L(-21, -5.9, -50.4)) < 0.5, "the pump room checkpoint took")
	g.queue_free()
	await frames(5)
	# ---- alarm state ----
	await start("lv_crawl", {"lv_escape": true, "lv_hold_clear": true})
	standard_checks("lv_crawl")
	check(node("lv_crawl", "Fire") != null, "alarm: a fire in the undercroft")
	put(L(-21, -5.9, -50.2), 0.0)
	await frames(20)
	check(await walk_to(L(-25.4, 0, -52), 0.5), "alarm: walk from DL3 to the mouth of the conduit")
	await conduit_in("alarm: ")
	check(await roll_path([L(-11, 0, -56), L(-11, 0, -58.6)], 0.4, 8.0), "alarm: roll on into the stair hall")
	await ball_stop()
	await morph(false)
	check(not pl.morphed, "alarm: stand up at the foot of the stair")
	check(await walk_path([L(-12.5, 0, -59), L(-21.5, 0, -59), L(-24, 0, -59.6)], 0.6, 12.0), "alarm: walk up the stair to DL4")
	finish()
