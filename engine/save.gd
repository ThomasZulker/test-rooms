class_name SaveGame
## One save slot: where you are, what the suit has, and everything the world
## remembers (State), and which director was running (so a save made inside a
## scripted act continues it). Version 2; a version 1 file (before the engine
## rework) still loads.

static var path := "user://save1.json"   # tests point this elsewhere
const VERSION := 2

static func exists() -> bool:
	return FileAccess.file_exists(path)

static func v(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

static func to_v(a) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() >= 3 else Vector3.ZERO

static func write(game: Game) -> bool:
	var p := game.player
	var d := {
		"version": VERSION, "room": game.world.current, "pos": v(p.global_position), "yaw": p.yaw,
		"player": p.to_save(), "state": State.to_dict(), "director": game.director_path(),
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	return true

## The save as a dictionary ({} if none or unreadable). Version 1 files are
## reshaped to the current layout.
static func read() -> Dictionary:
	if not exists():
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return {}
	if int(d.get("version", 1)) < 2:
		var state := {}
		for k in ["flags", "taken", "scanned", "logbook", "visited", "boxes", "time"]:
			if d.has(k):
				state[k] = d[k]
		var pl := {}
		for k in ["energy", "max_energy", "missiles", "max_missiles", "powers"]:
			if d.has(k):
				pl[k] = d[k]
		d = {"version": VERSION, "room": d.get("room", ""), "pos": d.get("pos", [0, 0, 0]), "yaw": d.get("yaw", 0.0), "player": pl, "state": state}
	return d

static func erase() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
