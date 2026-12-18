class_name RoomBuilder
extends RefCounted
## What a room file talks to while it is built. It records the room's static
## shell (boxes merged into one mesh per material and one collision body, so a
## whole room is a handful of draw calls), places entities, and can do all of
## it a little per frame so rooms load in the background without a hitch.
##
##   b.box(center, size, b.m.rock)            solid block (on the map)
##   b.wall(center, size, b.m.rock)           like box, with door holes cut out
##   b.trim(center, size, b.m.edge)           visual only, no collision
##   b.section("nave")                        names the part of the room the next boxes belong to
##   b.spawn("pickup", {"key": "ledge", "pos": Vector3(...)})   any entity (see Ent)
##   b.light(pos, color, energy, range)
##   b.add(node) / b.mesh(mesh, material, xform, solid)   your own nodes
##   b.flag("ev_sandstorm") / b.count("kindling")         story state, for variants
##   b.defer(func(): ...)                                 runs once everything is in the tree

var id := ""
var root: Node3D
var m := {}                       # shared looks: rock, floor, metal, dark, edge, warm
var deco: Props.Batch
var dry := false                  # export only: record the spec, nothing enters the tree
var spec := {"boxes": [], "lights": [], "spawns": [], "holes": [], "doors": []}
var map_boxes: Array = []         # [center, size, room id]
var done := false

var _def: RoomDef
var _section := "main"
var _boxes := {}                  # [section, Material] -> [[Transform3D, size], ...]
var _groups: Array = []           # the keys of _boxes, in the order they first came up
var _shapes: Array = []           # [Transform3D, size] of solid boxes
var _pending: Array[Node] = []    # nodes waiting to enter the tree
var _discard: Array[Node] = []    # made for a key that is already used up
var _defers: Array[Callable] = []
var _phase := 0
var _i := 0
var _holes: Array = []

static var _looks := {}

static func looks() -> Dictionary:
	if _looks.is_empty():
		_looks = {
			"rock": Looks.room("rock"), "floor": Looks.room("floor"), "metal": Looks.room("metal"),
			"sandstone": Looks.room("sandstone"), "sand": Looks.room("sand"),
			"dark": Props.dark_mat(), "edge": Util.mat(Color(0.2, 0.75, 0.8), 1.2, false),
			"warm": Util.mat(Color(0.55, 0.42, 0.32)), "grid": Util.mat(Color(0.5, 0.52, 0.55)),
		}
	return _looks

func _init(room_id: String, room_root: Node3D, dry_run := false) -> void:
	id = room_id
	root = room_root
	dry = dry_run
	m = looks()
	deco = Props.Batch.new()
	_def = RoomDB.def(room_id)
	for did in RoomDB.doors_of(room_id):
		_holes.append(RoomDB.door_hole(RoomDB.doors[did]))
		spec.doors.append(RoomDB.doors[did])
	spec.holes = _holes

# ---------------------------------------------------------------- story state
func flag(name: String) -> bool:
	return State.flag(name)

func count(name: String) -> int:
	return State.count(name)

func taken(key: String) -> bool:
	return State.is_taken(id + ":" + key)

# ---------------------------------------------------------------- static shell
## Name the part of the room that the boxes after this call belong to (until
## the next call; "main" before the first). Each section and material becomes
## its own mesh, and the renderer lights one mesh with at most 8 lights: cut a
## big room into sections of 12 to 15 m. The name is also the art export's
## "section" tag. A name may come up again later in the file.
func section(name: String) -> void:
	_section = name if name != "" else "main"

func box(c: Vector3, s: Vector3, mat: Material, on_map := true, rot_deg := Vector3.ZERO, solid := true) -> void:
	spec.boxes.append({"c": c, "s": s, "rot": rot_deg, "mat": _mat_name(mat), "solid": solid, "section": _section})
	if on_map and solid:
		map_boxes.append([c, s, id])
	if dry:
		return
	var xf := Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c)
	var key := [_section, mat]
	if not _boxes.has(key):
		_boxes[key] = []
		_groups.append(key)
	_boxes[key].append([xf, s])
	if solid:
		_shapes.append([xf, s])

## A box you can see but not touch (edge strips, signs, thin dressing).
func trim(c: Vector3, s: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> void:
	box(c, s, mat, false, rot_deg, false)

## A wall: this room's door holes (and any extra [center, size] holes) are cut out.
func wall(c: Vector3, s: Vector3, mat: Material, extra := [], on_map := true) -> void:
	var parts := [[c, s]]
	for h in _holes + extra:
		var next := []
		for p in parts:
			next.append_array(Util.subtract(p, h))
		parts = next
	for p in parts:
		box(p[0], p[1], mat, on_map)

## A floor, ceiling, and four walls around an inside space, door holes cut.
## Saves the six lines every plain room starts with. t = wall thickness.
func shell(inside: AABB, floor_mat: Material, wall_mat: Material, ceil_mat: Material = null, t := 1.0) -> void:
	var c := inside.get_center()
	var s := inside.size
	box(Vector3(c.x, inside.position.y - t / 2.0, c.z), Vector3(s.x + 2 * t, t, s.z + 2 * t), floor_mat)
	if ceil_mat:
		box(Vector3(c.x, inside.end.y + t / 2.0, c.z), Vector3(s.x + 2 * t, t, s.z + 2 * t), ceil_mat, false)
	wall(Vector3(inside.position.x - t / 2.0, c.y, c.z), Vector3(t, s.y, s.z + 2 * t), wall_mat)
	wall(Vector3(inside.end.x + t / 2.0, c.y, c.z), Vector3(t, s.y, s.z + 2 * t), wall_mat)
	wall(Vector3(c.x, c.y, inside.position.z - t / 2.0), Vector3(s.x, s.y, t), wall_mat)
	wall(Vector3(c.x, c.y, inside.end.z + t / 2.0), Vector3(s.x, s.y, t), wall_mat)

func light(p: Vector3, col: Color, energy := 1.5, rng := 12.0) -> OmniLight3D:
	spec.lights.append({"pos": p, "color": col, "energy": energy, "range": rng})
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	_pending.append(l)
	return l

## Your own mesh: visual, plus exact (triangle) collision when solid.
func mesh(msh: Mesh, mat: Material, xf := Transform3D.IDENTITY, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = msh
	if mat:
		mi.material_override = mat
	mi.transform = xf
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = msh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	_pending.append(mi)
	return mi

## Any node of your own. It enters the tree when the room is assembled.
func add(n: Node) -> Node:
	_pending.append(n)
	return n

func defer(fn: Callable) -> void:
	_defers.append(fn)

# ---------------------------------------------------------------- entities
## Place an entity. props are set on it as given; the shorthands are
##   pos -> position, yaw -> rotation.y (radians), yaw_deg, key -> persist_key
## The node is returned right away (not yet in the tree) so the room can keep
## it or wire it up. A thing whose key is already used up, and whose script
## says ONCE, is not placed: you get a stand-in that is thrown away.
func spawn(type, props := {}) -> Node:
	spec.spawns.append({"type": str(type), "props": props})
	var n := Ent.make(type)
	if n == null:
		return null
	var gone := false
	for k: String in props:
		var v = props[k]
		match k:
			"pos":
				n.position = v
			"yaw":
				n.rotation.y = v
			"yaw_deg":
				n.rotation_degrees.y = v
			"key":
				var pk := id + ":" + str(v) if not str(v).contains(":") else str(v)
				if "persist_key" in n:
					n.persist_key = pk
				if State.is_taken(pk) and n.get("ONCE") == true:
					gone = true
			_:
				if k in n:
					n.set(k, v)
				else:
					push_error("Room %s: entity '%s' has no property '%s'" % [id, str(type), k])
	if "room_id" in n:
		n.room_id = id
	if gone:
		_discard.append(n)
	else:
		_pending.append(n)
	return n

# Short forms, same names the test rooms always used.
func pickup(key: String, p: Vector3, kind := "missile", scan := true) -> Node:
	return spawn("pickup", {"key": key, "pos": p, "kind": kind, "scannable": scan})

func breakable(key: String, need: String, p: Vector3, s: Vector3, col: Color, scan := true) -> Node:
	return spawn("breakable", {"key": key, "need": need, "pos": p, "size": s, "color": col, "scannable": scan})

func crate(p: Vector3, look := "crate", drop := "") -> Node:
	return spawn("crate", {"pos": p, "look": look, "drop": drop})

## power: a State key ("room:name"); until a panel sets it the platform is dark and still.
func mover(a: Vector3, bb: Vector3, s: Vector3, period: float, power := "", scan := true) -> Node:
	map_boxes.append([(a + bb) / 2.0, s + (bb - a).abs(), id])
	return spawn("mover", {"pos": a, "a": a, "b": bb, "size": s, "period": period, "power": power, "scannable": scan})

func panel(p: Vector3, facing_deg: float, power: String, scan := true) -> Node:
	return spawn("panel", {"pos": p, "yaw_deg": facing_deg, "power": power, "scannable": scan})

func lore(lore_id: String, p: Vector3, yaw := 0.0, look := "stone") -> Node:
	return spawn("lore", {"pos": p, "yaw": yaw, "lore_id": lore_id, "look": look})

func savepoint(p: Vector3) -> Node:
	return spawn("savepoint", {"pos": p})

func gate(p: Vector3, size: Vector3, flag_name: String, open_when := true) -> Node:
	return spawn("gate", {"pos": p, "size": size, "flag": flag_name, "open_when": open_when})

func elevator(p: Vector3, dest_room: String, dest_pos: Vector3, dest_yaw: float, label := "") -> Node:
	return spawn("elevator", {"pos": p, "dest_room": dest_room, "dest_pos": dest_pos, "dest_yaw": dest_yaw, "label": label})

## kind: "heat", "acid", "lava", "cold", "dark". dps = energy per second without the right suit.
func hazard(c: Vector3, s: Vector3, kind := "heat", dps := 5.0) -> Node:
	return spawn("hazard", {"pos": c, "size": s, "kind": kind, "dps": dps})

func water(c: Vector3, s: Vector3, current := Vector3.ZERO) -> Node:
	return spawn("water", {"pos": c, "size": s, "current": current})

func grapple(p: Vector3) -> Node:
	return spawn("grapple", {"pos": p})

func trigger(c: Vector3, s: Vector3, set_flag := "", once := true) -> Node:
	return spawn("trigger", {"pos": c, "size": s, "flag": set_flag, "once": once})

func drone(c: Vector3, r: float, speed: float, phase: float, scan := true) -> Node:
	return spawn("drone", {"pos": c, "center": c, "radius": r, "speed": speed, "phase": phase, "scannable": scan})

func crawler(home: Vector3, dir: Vector3, dist: float, scan := true) -> Node:
	return spawn("scuttler", {"pos": home, "home": home, "patrol_dir": dir.normalized(), "patrol_dist": dist, "scannable": scan})

func swooper(home: Vector3, scan := true) -> Node:
	return spawn("skyray", {"pos": home, "home": home, "scannable": scan})

func turret(p: Vector3, scan := true) -> Node:
	return spawn("bulwark", {"pos": p, "scannable": scan})

# Set dressing, merged into a few meshes at the end (visual only).
func boulder(p: Vector3, s: float, seed: int) -> void:
	if not dry:
		Props.boulder(deco, p, Vector3(s, s * 0.75, s), seed, seed * 0.7)

func rib(base: Vector3, along: Vector3, out: Vector3, w := 4.0, h := 9.0) -> void:
	if not dry:
		Props.rib(deco, base, along, out, w, h)

func pipe(a: Vector3, bb: Vector3, r := 0.18) -> void:
	if not dry:
		Props.pipe(deco, a, bb, r)

func block(key: String, c: Vector3, s: Vector3) -> void:
	if not dry:
		Props.block(deco, key, c, s)

# ---------------------------------------------------------------- assembling
## Do some of the work; returns true when the room is complete. Call until it
## is, with a deadline (Time.get_ticks_usec) or 0 for "finish now".
func step(deadline_usec := 0) -> bool:
	while not done:
		match _phase:
			0:   # run the room file
				_def.build(self)
				_phase = 1
			1:   # one merged mesh per section and material
				if _i < _groups.size():
					_commit_mat(_groups[_i])
					_i += 1
				else:
					_phase = 2
					_i = 0
			2:   # one collision body for the whole shell
				_commit_collision()
				deco.commit(root)
				_phase = 3
			3:   # entities and lights enter the tree
				if _i < _pending.size():
					var n := _pending[_i]
					_i += 1
					if is_instance_valid(n) and n.get_parent() == null:
						root.add_child(n)
				else:
					_phase = 4
			4:
				for n in _discard:
					if is_instance_valid(n):
						n.free()
				_discard.clear()
				for fn in _defers:
					fn.call()
				ArtDress.dress(id, root, State.flag(RoomDB.meta(id).get("alarm_flag", "")))
				_pending.clear()
				done = true
		if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
			break
	return done

## Stop a half-built room: free what never reached the tree.
func abandon() -> void:
	for n in _pending + _discard:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	_pending.clear()
	_discard.clear()
	done = true

const _FACES := [   # normal, u, v with u x v = normal
	[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
]

func _commit_mat(key: Array) -> void:
	var sec: String = key[0]
	var mat: Material = key[1]
	var list: Array = _boxes[key]
	var nb := list.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tans := PackedFloat32Array()
	var idx := PackedInt32Array()
	verts.resize(nb * 24)
	norms.resize(nb * 24)
	uvs.resize(nb * 24)
	tans.resize(nb * 96)
	idx.resize(nb * 36)
	var vi := 0
	var ii := 0
	for e in list:
		var xf: Transform3D = e[0]
		var h: Vector3 = e[1] * 0.5
		for f in _FACES:
			var n: Vector3 = f[0]
			var u: Vector3 = f[1]
			var v: Vector3 = f[2]
			var ctr := n * h
			var hu := u * h
			var hv := v * h
			var su := hu.length() * 2.0
			var sv := hv.length() * 2.0
			var wn := xf.basis * n
			var wt := xf.basis * u
			verts[vi] = xf * (ctr - hu - hv)
			verts[vi + 1] = xf * (ctr + hu - hv)
			verts[vi + 2] = xf * (ctr + hu + hv)
			verts[vi + 3] = xf * (ctr - hu + hv)
			uvs[vi] = Vector2(0, sv)
			uvs[vi + 1] = Vector2(su, sv)
			uvs[vi + 2] = Vector2(su, 0)
			uvs[vi + 3] = Vector2(0, 0)
			for k in 4:
				norms[vi + k] = wn
				var ti := (vi + k) * 4
				tans[ti] = wt.x
				tans[ti + 1] = wt.y
				tans[ti + 2] = wt.z
				tans[ti + 3] = 1.0
			# Godot's front face is clockwise seen from outside.
			idx[ii] = vi
			idx[ii + 1] = vi + 2
			idx[ii + 2] = vi + 1
			idx[ii + 3] = vi
			idx[ii + 4] = vi + 3
			idx[ii + 5] = vi + 2
			vi += 4
			ii += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Shell_" + ("" if sec == "main" else sec + "_") + _mat_name(mat)
	mi.set_meta("section", sec)
	mi.mesh = am
	mi.material_override = mat
	root.add_child(mi)

func _commit_collision() -> void:
	if _shapes.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "ShellBody"
	var cache := {}
	for e in _shapes:
		var cs := CollisionShape3D.new()
		var s: Vector3 = e[1]
		if not cache.has(s):
			var sh := BoxShape3D.new()
			sh.size = s
			cache[s] = sh
		cs.shape = cache[s]
		cs.transform = e[0]
		body.add_child(cs)
	root.add_child(body)

func _mat_name(mat: Material) -> String:
	for k in m:
		if m[k] == mat:
			return k
	if mat and mat.resource_name != "":
		return mat.resource_name
	return "custom"

## The room's layout as plain data (no nodes): for art export and tools.
##   {boxes: [{c, s, rot (degrees), mat (name), solid, section}], lights: [{pos, color, energy, range}],
##    spawns: [{type, props}], holes: [[c, s]], doors: [{id, a, b, pos, axis, kind, lock}], meta}
## It is the room as the story state (State) has it now: set flags first for a variant.
static func export_spec(room_id: String) -> Dictionary:
	var b := RoomBuilder.new(room_id, null, true)
	if b._def == null:
		return {}
	b._def.build(b)
	b.abandon()   # a dry run still makes the nodes (so room code can use them); none are kept
	b.spec["meta"] = RoomDB.meta(room_id)
	return b.spec
