class_name SaveGame
## One save slot (user://save1.json): where you are, your suit, and the
## world's state (taken items, story flags, logbook, map). Written by save
## stations, read by the menu's Continue.

const PATH := "user://save1.json"

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func _to_v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func write(game: Node) -> bool:
	var p: Node = game.player
	var boxes := []
	for b in game.boxes:
		boxes.append([_v(b[0]), _v(b[1]), b[2] if b.size() > 2 else ""])
	var d := {
		"version": 1, "room": game.current, "pos": _v(p.global_position), "yaw": p.yaw,
		"energy": p.energy, "max_energy": p.max_energy, "missiles": p.missiles, "max_missiles": p.max_missiles,
		"powers": p.powers, "taken": game.taken, "flags": game.flags, "scanned": game.scanned,
		"logbook": game.logbook, "visited": game.visited, "boxes": boxes, "time": game.play_time,
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	return true

static func read() -> Dictionary:
	if not exists():
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return d if d is Dictionary else {}

## Apply a save to a freshly started game (before rooms are built).
static func apply_world(game: Node, d: Dictionary) -> void:
	game.current = d.get("room", "hall")
	game.taken = d.get("taken", {})
	game.flags = d.get("flags", {})
	game.scanned = d.get("scanned", {})
	game.logbook = d.get("logbook", {})
	game.visited = d.get("visited", {})
	game.play_time = d.get("time", 0.0)
	game.boxes = []
	for b in d.get("boxes", []):
		game.boxes.append([_to_v(b[0]), _to_v(b[1]), b[2]])

static func apply_player(p: Node, d: Dictionary) -> void:
	p.global_position = _to_v(d.pos)
	p.yaw = d.get("yaw", 0.0)
	p.energy = int(d.get("energy", 99))
	p.max_energy = int(d.get("max_energy", 99))
	p.missiles = int(d.get("missiles", 5))
	p.max_missiles = int(d.get("max_missiles", 5))
	var pw: Dictionary = d.get("powers", {})
	for k in pw:
		p.powers[k] = pw[k]
	p.spawn = p.global_position
