extends Node
## Writes a room's greybox layout to <out_dir>/<room_id>.json for the art
## tools: every box of its shell, its doors, lights and what is placed in it.
##   godot --headless res://tools/export_room.tscn -- <out_dir> <room_id>[,<room_id>...] [flag=true ...] [counter=3 ...]
## `all` as the room id exports every room. Flags and counters are set before
## the room is laid out, for rooms that have variants (b.flag / b.count).
##
## The file (metres, world space, y up; rot = Euler degrees, as b.box takes it):
##   room, name, area, flags, bounds [{pos (min corner), size}], spawn {pos, yaw}
##   boxes    [{pos (centre), size, rot, material, section, solid}]
##   doors    [{id, pos (middle of the doorway, on the floor), axis ("x": the wall is x = const), kind, from, to, lock}]
##   holes    [{pos, size}]      what each door cuts out of the walls
##   lights   [{pos, color [r, g, b], energy, range}]
##   spawns   [{type, pos, props}]
## Nothing is built and no game runs: it reads RoomBuilder.export_spec.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: godot --headless res://tools/export_room.tscn -- <out_dir> <room_id>[,<room_id>...] [flag=true ...]")
		get_tree().quit(2)
		return
	var out_dir: String = args[0]
	var flags := {}
	for a in args.slice(2):
		var kv := a.split("=")
		var val: String = kv[1] if kv.size() > 1 else "true"
		if val.is_valid_int():
			State.set_count(kv[0], int(val))
			flags[kv[0]] = int(val)
		else:
			State.set_flag(kv[0], val == "true")
			flags[kv[0]] = val == "true"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var ids: Array = Array(args[1].split(",", false))
	if ids == ["all"]:
		RoomDB.ensure()
		ids = RoomDB.rooms.keys()
		ids.sort()
	var bad := 0
	for id: String in ids:
		var data := room_data(id, flags)
		if data.is_empty():
			printerr("EXPORT FAILED ", id, ": no such room")
			bad += 1
			continue
		var path := out_dir.path_join(id + ".json")
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			printerr("EXPORT FAILED ", id, ": cannot write ", path)
			bad += 1
			continue
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
		print("EXPORTED %s -> %s  boxes=%d doors=%d lights=%d spawns=%d" % [id, path, data.boxes.size(), data.doors.size(), data.lights.size(), data.spawns.size()])
	get_tree().quit(1 if bad > 0 else 0)

## The export of one room as JSON-ready data ({} if there is no such room).
static func room_data(id: String, flags := {}) -> Dictionary:
	if not RoomDB.has(id):
		return {}
	var spec := RoomBuilder.export_spec(id)
	var meta: Dictionary = spec.meta
	var out := {"room": id, "name": meta.get("name", id), "area": meta.get("area", ""), "flags": flags,
		"bounds": [], "boxes": [], "doors": [], "holes": [], "lights": [], "spawns": []}
	for b: AABB in meta.get("bounds", []):
		out.bounds.append({"pos": _v(b.position), "size": _v(b.size)})
	if meta.has("spawn"):
		out["spawn"] = {"pos": _v(meta.spawn.get("pos", Vector3.ZERO)), "yaw": meta.spawn.get("yaw", 0.0)}
	for b: Dictionary in spec.boxes:
		out.boxes.append({"pos": _v(b.c), "size": _v(b.s), "rot": _v(b.rot), "material": b.mat, "section": b.section, "solid": b.solid})
	for d: Dictionary in spec.doors:
		out.doors.append({"id": d.id, "pos": _v(d.pos), "axis": d.axis, "kind": d.kind, "from": d.a, "to": d.b, "lock": d.lock})
	for h: Array in spec.holes:
		out.holes.append({"pos": _v(h[0]), "size": _v(h[1])})
	for l: Dictionary in spec.lights:
		out.lights.append({"pos": _v(l.pos), "color": [_r(l.color.r), _r(l.color.g), _r(l.color.b)], "energy": l.energy, "range": l.range})
	for s: Dictionary in spec.spawns:
		var props := {}
		for k: String in s.props:
			if k != "pos":
				props[k] = _plain(s.props[k])
		out.spawns.append({"type": s.type, "pos": _v(s.props.get("pos", Vector3.ZERO)), "props": props})
	return out

static func _r(x: float) -> float:
	return snappedf(x, 0.001)

static func _v(v: Vector3) -> Array:
	return [_r(v.x), _r(v.y), _r(v.z)]

## Any prop value as something JSON can hold.
static func _plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_VECTOR3:
			return _v(v)
		TYPE_COLOR:
			return [_r(v.r), _r(v.g), _r(v.b), _r(v.a)]
		TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return v
		TYPE_FLOAT:
			return snappedf(v, 0.0001)
		TYPE_ARRAY:
			return v.map(func(e): return _plain(e))
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = _plain(v[k])
			return d
	return str(v)
