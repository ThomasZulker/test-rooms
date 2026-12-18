extends Node
## How long each room takes to build, step by step, to find what freezes the
## game when a door opens. Each call of RoomBuilder.step that takes longer
## than a frame is a hitch the player sees, however the loader spreads the
## rest. Prints one BUILD line per room:
##   godot --headless res://tools/build_times.tscn [-- --rooms=a,b]
##   BUILD lv_hold total 412.0 ms | worst step 280.1 ms (phase 0, run the room file) | file 280 mesh 21 collision 9 enter 60 art 42 | nodes 713
## Phases: file = the room's build(), mesh = merged shell meshes, collision =
## shell body + set dressing, enter = entities entering the tree, art = defers
## and ArtDress.

const PHASES := ["file", "mesh", "collision", "enter", "art"]

func _ready() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rooms="):
			only = a.substr(8).split(",")
	RoomDB.roots.assign(["res://world"])
	RoomDB.rescan()
	Game.boot = {"room": "hall"} if RoomDB.has("hall") else {}
	var game: Node = load("res://game.tscn").instantiate()
	add_child(game)
	for i in 30:
		await get_tree().process_frame
	var ids: Array = RoomDB.rooms.keys()
	ids.sort()
	var grand := 0.0
	for id: String in ids:
		if not only.is_empty() and not only.has(id):
			continue
		var root := Node3D.new()
		root.name = "bt_" + id
		root.visible = false
		root.process_mode = Node.PROCESS_MODE_DISABLED
		game.world.add_child(root)
		var b := RoomBuilder.new(id, root)
		var per := [0.0, 0.0, 0.0, 0.0, 0.0]
		var worst := 0.0
		var worst_ph := 0
		var total := 0.0
		var guard := 0
		while not b.done and guard < 100000:
			guard += 1
			var ph: int = b._phase
			var t0 := Time.get_ticks_usec()
			b.step(1)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			per[mini(ph, 4)] += ms
			total += ms
			if ms > worst:
				worst = ms
				worst_ph = mini(ph, 4)
		var n := 0
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var x: Node = stack.pop_back()
			n += 1
			for c in x.get_children():
				stack.append(c)
		grand += total
		print("BUILD %-12s total %7.1f ms | worst step %7.1f ms (%s) | file %.0f mesh %.0f collision %.0f enter %.0f art %.0f | nodes %d" % [id, total, worst, PHASES[worst_ph], per[0], per[1], per[2], per[3], per[4], n])
		root.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("BUILD all rooms %.0f ms" % grand)
	get_tree().quit()
