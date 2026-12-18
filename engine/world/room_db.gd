class_name RoomDB
## The index of every room and door in the game, built once by scanning the
## room folders. Rooms are loaded on demand from their own files.

const AREA_NAMES := {   # region key -> display name (world thread's names, Claude proposals)
	"gym": "Test Ruins", "salt": "Dry Harbor", "city": "Sunward Tiers", "garden": "Greenfall",
	"bastion": "Whitewall", "kiln": "Tithe Roads", "ridge": "Keelhorn", "cistern": "Drowned Crown",
	"embers": "Urnfield", "core": "Hearth",
}

static var roots: Array[String] = ["res://world"]   # folders scanned for rooms
static var rooms := {}      # id -> {id, area, path, meta}
static var doors := {}      # door id -> {id, a, b, pos, axis, kind, lock}
static var _by_room := {}   # room id -> [door ids]
static var _defs := {}      # room id -> RoomDef instance
static var _scanned := false

static func ensure() -> void:
	if not _scanned:
		rescan()

static func rescan() -> void:
	rooms = {}
	doors = {}
	_by_room = {}
	_defs = {}
	_scanned = true
	for r in roots:
		_scan_dir(r, "")
	for id in rooms:
		for d: Dictionary in rooms[id].meta.get("doors", []):
			var e := {"id": d.id, "a": id, "b": d.get("to", ""), "pos": d.pos, "axis": d.get("axis", "x"),
				"kind": d.get("kind", "beam"), "lock": d.get("lock", ""), "lock_text": d.get("lock_text", "")}
			if doors.has(e.id):
				push_error("RoomDB: door id '%s' declared twice (%s and %s)" % [e.id, doors[e.id].a, id])
				continue
			doors[e.id] = e
	for did in doors:
		for side: String in [doors[did].a, doors[did].b]:
			if not _by_room.has(side):
				_by_room[side] = []
			_by_room[side].append(did)

static func _scan_dir(path: String, area: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan_dir(path + "/" + sub, sub if area == "" else area)
	for f in dir.get_files():
		var file := f.trim_suffix(".remap")
		if not file.ends_with(".gd"):
			continue
		var full := path + "/" + file
		var scr: Script = load(full)
		if scr == null or not scr.can_instantiate():
			continue
		var inst = scr.new()
		if not (inst is RoomDef):
			continue
		var id := file.get_basename()
		if rooms.has(id):
			push_error("RoomDB: room id '%s' exists twice (%s and %s)" % [id, rooms[id].path, full])
			continue
		var m: Dictionary = inst.meta()
		if not m.has("area"):
			m["area"] = area
		if not m.has("name"):
			m["name"] = id.capitalize()
		if not m.has("kill_y"):
			m["kill_y"] = -20.0
		if not m.has("bounds"):
			m["bounds"] = []
		rooms[id] = {"id": id, "area": m.area, "path": full, "meta": m}
		_defs[id] = inst

static func has(id: String) -> bool:
	ensure()
	return rooms.has(id)

static func meta(id: String) -> Dictionary:
	ensure()
	return rooms[id].meta if rooms.has(id) else {}

static func def(id: String) -> RoomDef:
	ensure()
	return _defs.get(id)

static func area(id: String) -> String:
	return meta(id).get("area", "")

static func area_name(key: String) -> String:
	return AREA_NAMES.get(key, key.capitalize())

static func doors_of(id: String) -> Array:
	ensure()
	return _by_room.get(id, [])

static func neighbours(id: String) -> Array[String]:
	var out: Array[String] = []
	for did in doors_of(id):
		var d: Dictionary = doors[did]
		var other: String = d.b if d.a == id else d.a
		if other != "" and rooms.has(other) and not out.has(other):
			out.append(other)
	return out

static func in_room(id: String, p: Vector3) -> bool:
	for box: AABB in meta(id).get("bounds", []):
		if box.has_point(p):
			return true
	return false

## The hole a door needs in a wall: [center, size].
static func door_hole(d: Dictionary) -> Array:
	var size := Vector3(4, 6, 6) if d.axis == "x" else Vector3(6, 6, 4)
	return [d.pos + Vector3(0, 3, 0), size]

## Problems in the room data (empty = fine). Run by tests/world.tscn.
static func validate() -> Array[String]:
	ensure()
	var out: Array[String] = []
	for id in rooms:
		var m: Dictionary = rooms[id].meta
		if m.bounds.is_empty():
			out.append("%s: no bounds" % id)
		for b in m.bounds:
			if not (b is AABB):
				out.append("%s: bounds must be AABBs" % id)
	for did in doors:
		var d: Dictionary = doors[did]
		if not rooms.has(d.b):
			out.append("door %s (%s): leads to unknown room '%s'" % [did, d.a, d.b])
		if not d.axis in ["x", "z"]:
			out.append("door %s: axis must be x or z" % did)
		if not d.kind in ["beam", "missile"]:
			out.append("door %s: unknown kind '%s'" % [did, d.kind])
		for side: String in [d.a, d.b]:
			if not rooms.has(side):
				continue
			var near := false
			for box: AABB in rooms[side].meta.bounds:
				if box.grow(3.0).has_point(d.pos + Vector3(0, 1.5, 0)):
					near = true
			if not near:
				out.append("door %s: not on the edge of room %s" % [did, side])
	return out
