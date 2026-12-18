extends TestBase
## The world loader: rooms build in the background, stay hidden until their
## door opens, and are dropped two doors away.

func run() -> void:
	await start({"room": "ta"}, "res://tests/rooms")
	var w := game.world
	check(RoomDB.validate().is_empty(), "room data is valid: " + str(RoomDB.validate()))
	check(w.current == "ta", "starts in room A")
	check(w.is_ready("ta") and w.is_active("ta"), "room A is built and live at once")
	check(await until(func(): return w.is_ready("tb"), 120), "room B builds in the background")
	check(not w.is_active("tb") and not w.room_root("tb").visible, "room B stays hidden")
	check(not w.rooms.has("tc"), "room C (two doors away) is not loaded")
	check(w.doors.has("TAB") and w.doors.has("TBC"), "doors exist for loaded rooms")
	await seconds(0.6)
	check(game.player.is_on_floor(), "player stands on the merged floor")
	var meshes := 0
	for c in w.room_root("ta").get_children():
		if c is MeshInstance3D:
			meshes += 1
	check(meshes <= 3, "room A shell is %d meshes (one per material)" % meshes)

	# Hidden rooms have no collision yet: a ray into room B hits only the door.
	var q := PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, -5), Vector3(0, 1.5, -25))
	var hit := game.get_viewport().world_3d.direct_space_state.intersect_ray(q)
	check(not hit.is_empty() and hit.collider == w.doors["TAB"], "the closed door blocks the way")

	# Walk up a low ledge, not a tall one.
	put(Vector3(5, 0.1, 3), 0.0)
	press("move_forward")
	await seconds(0.7)
	release("move_forward")
	check(game.player.global_position.y > 0.25, "walks up a 0.3 m ledge (y=%.2f)" % game.player.global_position.y)
	put(Vector3(-5, 0.1, 3), 0.0)
	press("move_forward")
	await seconds(0.7)
	release("move_forward")
	check(game.player.global_position.y < 0.2 and game.player.global_position.z > 0.9, "a 0.8 m block stops you (z=%.2f)" % game.player.global_position.z)

	# Open the door: room B goes live.
	put(Vector3(0, 0.1, -6), 0.0)
	w.doors["TAB"].hit(1, "pulse")
	await frames(3)
	check(w.doors["TAB"].is_open, "shooting the door opens it")
	check(w.is_active("tb") and w.room_root("tb").visible, "room B is shown")
	check(await until(func(): return w.is_ready("tc"), 120), "room C starts loading once B is in view")
	put(Vector3(0, 0.1, -20))
	await frames(5)
	check(w.current == "tb", "walking in makes B the current room")
	check(State.visited.has("tb") and State.map_boxes.size() > 6, "B is on the map")
	await seconds(2.4)
	check(not w.doors["TAB"].is_open, "the door shuts behind you")
	check(w.rooms.has("ta") and not w.is_active("ta"), "room A is kept, hidden")
	near(w.env.fog_light_color.r, 0.16, 0.02, "B's warm look has blended in")

	# Missile door.
	put(Vector3(0, 0.1, -26))
	w.doors["TBC"].hit(1, "pulse")
	await frames(2)
	check(not w.doors["TBC"].is_open, "a beam does not open the missile door")
	w.doors["TBC"].hit(3, "missile")
	await frames(3)
	check(w.doors["TBC"].is_open, "a missile does")
	put(Vector3(0, 0.1, -36.5))
	await seconds(2.5)
	check(w.current == "tc", "now in room C")
	check(not w.rooms.has("ta"), "room A (two doors back) is freed")
	check(not w.doors.has("TAB") or w.rooms.has("tb"), "door A-B lives while B is loaded")

	# The pit puts you back where you came in.
	put(Vector3(0, -3, -44))
	await seconds(1.0)
	check(game.player.global_position.y > -1.0 and w.current == "tc", "falling out returns you to the room entry")

	# A story flag rebuilds a hidden room that depends on it.
	var n0 := w.room_root("tb").get_child_count()
	State.set_flag("t_variant")
	await until(func(): return w.is_ready("tb") and w.room_root("tb").get_child_count() > 0, 120)
	await frames(5)
	var has_block := false
	for c in w.room_root("tb").get_children():
		if c is StaticBody3D and c.get_child_count() > 6:
			has_block = true
	check(has_block, "room B was rebuilt with its variant (%d -> %d nodes)" % [n0, w.room_root("tb").get_child_count()])

	# Travel wipes and restarts.
	game.travel("ta", Vector3(0, 0.1, 5), 0.0)
	await seconds(2.5)
	check(w.current == "ta" and w.is_active("ta") and not w.rooms.has("tc"), "travel lands in room A, C dropped")
	note("build times ms: " + str(w.build_ms))

	# Save and load.
	game.player.missiles = 3
	State.take("ta:thing")
	check(game.save_game(), "save written")
	await start({"load": true}, "res://tests/rooms")
	check(game.player.missiles == 3 and State.is_taken("ta:thing") and game.world.current == "ta", "save loads back")
	SaveGame.erase()

	# A save made while a director runs starts that director again on Continue.
	var dir_path := "res://tests/lib/test_director.gd"
	await start({"room": "ta", "director": dir_path}, "res://tests/rooms")
	check(game.director != null and game.director_path() == dir_path, "boot.director runs")
	game.save_game()
	check(SaveGame.read().get("director") == dir_path, "the save names the director")
	await start({"load": true}, "res://tests/rooms")
	check(game.director != null and game.director_path() == dir_path and game.director.game == game, "Continue starts it again")
	# A death that goes back to before the director retired starts it again.
	game.mark_checkpoint("")
	game.retire_director()
	await frames(2)
	check(game.director == null and game.director_path() == "", "retire_director(): gone")
	game.save_game()
	check(SaveGame.read().get("director") == "", "and saves made after that carry none")
	game.mark_checkpoint("")
	check(game.restore.director == "", "nor do restore points")
	SaveGame.erase()
	await start({"room": "ta", "director": dir_path}, "res://tests/rooms")
	await seconds(0.3)
	game.mark_checkpoint("")
	var first_dir := game.director
	game.player.hurt(999, game.player.global_position + Vector3(0, 0, -1))
	check(await until(func(): return not game.player.dead and not game.player.cutscene, 600), "a death and back")
	check(game.director == first_dir and first_dir.restores == 1, "the director lives through a death and hears Game.restored")
	game.retire_director()
	await frames(2)
	game.player.hurt_t = 0.0
	game.player.hurt(999, game.player.global_position + Vector3(0, 0, -1))
	check(await until(func(): return not game.player.dead and not game.player.cutscene, 600), "retired, then a death back to before that")
	check(game.director != null and game.director != first_dir and game.director_path() == dir_path, "starts the director again")
