extends RefCounted
## The rooms of the test loop, built from boxes in world coordinates. Each room
## is built when its door is opened and freed when you leave (see room3d.gd).
## Loop: Landing Hall -> West Passage -> Shaft -> Chasm -> Descent -> (orange door) -> Landing Hall.
## Walls that face another room sit just inside the shared boundary; doors sit
## on the boundary and fill the hole the walls leave.

const DOORS := [
	{"id": "D1", "a": "hall", "b": "passage", "pos": Vector3(-23, 0, 12), "axis": "x", "kind": "beam"},
	{"id": "D2", "a": "passage", "b": "shaft", "pos": Vector3(-47, 0, -20), "axis": "z", "kind": "beam"},
	{"id": "D3", "a": "shaft", "b": "chasm", "pos": Vector3(-41, 21, -28), "axis": "x", "kind": "beam"},
	{"id": "D4", "a": "chasm", "b": "descent", "pos": Vector3(31, 21, -30), "axis": "x", "kind": "beam"},
	{"id": "D5", "a": "descent", "b": "hall", "pos": Vector3(23, 0, 16), "axis": "x", "kind": "missile"},
	{"id": "D6", "a": "hall", "b": "tomb", "pos": Vector3(7, 0, 23), "axis": "z", "kind": "beam"},
	{"id": "DP1", "a": "pro_yard", "b": "pro_ritual", "pos": Vector3(306, 0, -40), "axis": "z", "kind": "beam"},
]

## name, the boxes that make up the room's space (for "which room am I in"),
## and the height below which you have fallen out (pits).
static func info(id: String) -> Dictionary:
	match id:
		"hall": return {"name": "Landing Hall", "kill_y": -20.0, "space": [AABB(Vector3(-23, -1, -23), Vector3(46, 18, 46))]}
		"passage": return {"name": "West Passage", "kill_y": -20.0, "space": [AABB(Vector3(-50, -1, 9.5), Vector3(27, 7, 5)), AABB(Vector3(-50, -1, -20), Vector3(6, 7, 29.5))]}
		"shaft": return {"name": "Shaft", "kill_y": -20.0, "space": [AABB(Vector3(-53, -1, -32), Vector3(12, 32, 12))]}
		"chasm": return {"name": "Chasm", "kill_y": 12.0, "space": [AABB(Vector3(-41, -1, -36), Vector3(72, 36, 12))]}
		"descent": return {"name": "Descent", "kill_y": -20.0, "space": [AABB(Vector3(31, -1, -36), Vector3(14, 32, 56)), AABB(Vector3(23, -1, 12), Vector3(8, 7, 8))]}
		"tomb": return {"name": "Martyr's Tomb", "kill_y": -20.0, "space": [AABB(Vector3(-5, -1, 23), Vector3(24, 12, 22)), AABB(Vector3(5, -1, 45), Vector3(14, 9, 12))]}
		"lift_b": return {"name": "West Lift", "area": "Area B (placeholder)", "kill_y": -20.0, "space": [AABB(Vector3(-10, -1, 490), Vector3(20, 10, 20))]}
		"pro_yard": return {"name": "Cloister Yard", "area": "Prologue", "kill_y": -10.0, "space": [AABB(Vector3(280, -16, -20), Vector3(40, 36, 40)), AABB(Vector3(303, -1, -40), Vector3(6, 8, 20))]}
		"pro_ritual": return {"name": "Inner Sanctum", "area": "Prologue", "kill_y": -30.0, "space": [AABB(Vector3(286, -21, -82), Vector3(40, 40, 42))]}
	return {}

## Which area (biome) a room belongs to: the map shows one area at a time.
static func area(id: String) -> String:
	return info(id).get("area", "Test Ruins")

static func door_hole(d: Dictionary) -> Array:
	var size := Vector3(4, 6, 6) if d.axis == "x" else Vector3(6, 6, 4)
	return [d.pos + Vector3(0, 3, 0), size]

var g: Node          # the game (room3d.gd)
var root: Node3D     # room being built
var first := false   # first visit: add its boxes to the map
var room_id := ""
var m := {}
var deco: Props.Batch   # set dressing of the room being built (merged at the end)

func _init(game: Node) -> void:
	g = game
	m.rock = Looks.room("rock")
	m.floor = Looks.room("floor")
	m.metal = Looks.room("metal")
	m.dark = Util.mat(Color(0.12, 0.13, 0.16))
	m.edge = Util.mat(Color(0.2, 0.75, 0.8), 1.2, false)
	m.warm = Util.mat(Color(0.55, 0.42, 0.32))

func build(id: String, node: Node3D, first_visit: bool) -> void:
	root = node
	first = first_visit
	room_id = id
	deco = Props.Batch.new()
	call("_" + id)
	call("_" + id + "_deco")
	deco.commit(root)

# ---------------- helpers ----------------
## Set dressing (visual only): a boulder of rough size s (squashed a bit).
func boulder(p: Vector3, s: float, seed: int) -> void:
	Props.boulder(deco, p, Vector3(s, s * 0.75, s), seed, seed * 0.7)

func rib(base: Vector3, along: Vector3, out: Vector3, w := 4.0, h := 9.0) -> void:
	Props.rib(deco, base, along, out, w, h)

func pipe(a: Vector3, b: Vector3, r := 0.18) -> void:
	Props.pipe(deco, a, b, r)

func box(c: Vector3, s: Vector3, mat: Material, on_map := true) -> StaticBody3D:
	if first and on_map:
		g.boxes.append([c, s, room_id])
	return Util.box(root, c, s, mat)

## A wall: any door hole (and extra holes) that cuts it is left open.
func wall(c: Vector3, s: Vector3, mat: Material, extra := []) -> void:
	var holes := []
	for d in DOORS:
		holes.append(door_hole(d))
	holes.append_array(extra)
	var parts := [[c, s]]
	for h in holes:
		var next := []
		for p in parts:
			next.append_array(Util.subtract(p, h))
		parts = next
	for p in parts:
		box(p[0], p[1], mat)

## A scannable control panel; scanning it sets game.taken[power] and powers
## every mover in this room that waits on that key.
func panel(p: Vector3, facing_deg: float, power: String, scan := true) -> void:
	var pn := StaticBody3D.new()
	pn.set_script(preload("res://scripts/panel3d.gd"))
	pn.position = p
	pn.rotation_degrees.y = facing_deg
	pn.key = power
	pn.scannable = scan
	pn.used = g.taken.has(power)
	var room := root
	var game := g
	pn.on_scanned = func():
		game.taken[power] = true
		for c in room.get_children():
			if c.has_method("set_powered"):
				c.set_powered(true)
	root.add_child(pn)

## Scannable lore (journal stone, Iconoclast log console): text from LoreDB.
func lore(id: String, p: Vector3, yaw := 0.0, look := "stone") -> void:
	var n := StaticBody3D.new()
	n.set_script(preload("res://scripts/lore3d.gd"))
	n.lore_id = id
	n.look = look
	n.size = Vector3(0.9, 1.3, 0.3) if look == "stone" else Vector3(0.8, 1.5, 0.4)
	n.position = p
	n.rotation.y = yaw
	root.add_child(n)

func savepoint(p: Vector3) -> void:
	var n := Area3D.new()
	n.set_script(preload("res://scripts/savepoint3d.gd"))
	n.position = p
	root.add_child(n)

## A barrier held shut until a story flag is set (or, with open_when false, until it is cleared).
func gate(p: Vector3, size: Vector3, flag: String, open_when := true) -> void:
	var n := StaticBody3D.new()
	n.set_script(preload("res://scripts/gate3d.gd"))
	n.flag = flag
	n.open_when = open_when
	n.size = size
	n.position = p
	root.add_child(n)

## Lift to another area.
func elevator(p: Vector3, dest_room: String, dest_pos: Vector3, dest_yaw: float, label: String) -> void:
	var n := Area3D.new()
	n.set_script(preload("res://scripts/elevator3d.gd"))
	n.dest_room = dest_room
	n.dest_pos = dest_pos
	n.dest_yaw = dest_yaw
	n.label = label
	n.position = p
	root.add_child(n)

func light(p: Vector3, col: Color, e: float, r: float) -> void:
	Util.light(root, p, col, e, r)

## Every builder takes scan (default on): false leaves that object unscannable.
func drone(c: Vector3, r: float, speed: float, phase: float, scan := true) -> void:
	var t := StaticBody3D.new()
	t.set_script(preload("res://scripts/target3d.gd"))
	t.scannable = scan
	t.center = c
	t.radius = r
	t.speed = speed
	t.phase = phase
	t.position = c
	root.add_child(t)

## Ground enemy: patrols home +/- dir * dist, charges when you come close.
func crawler(home: Vector3, dir: Vector3, dist: float, scan := true) -> void:
	var e := CharacterBody3D.new()
	e.set_script(preload("res://scripts/crawler3d.gd"))
	e.home = home
	e.position = home
	e.patrol_dir = dir.normalized()
	e.patrol_dist = dist
	e.scannable = scan
	root.add_child(e)

## Flier: roosts at home, flares, then dives at you.
func swooper(home: Vector3, scan := true) -> void:
	var e := StaticBody3D.new()
	e.set_script(preload("res://scripts/swooper3d.gd"))
	e.home = home
	e.scannable = scan
	root.add_child(e)

## Armored turret on the floor at p: only missiles hurt it.
func turret(p: Vector3, scan := true) -> void:
	var e := StaticBody3D.new()
	e.set_script(preload("res://scripts/turret3d.gd"))
	e.position = p
	e.scannable = scan
	root.add_child(e)

func pickup(key: String, p: Vector3, scan := true, kind := "missile") -> void:
	key = room_id + ":" + key
	if g.taken.has(key):
		return
	var n := Area3D.new()
	n.set_script(preload("res://scripts/pickup3d.gd"))
	n.position = p
	n.scannable = scan
	n.kind = kind
	if kind == "relic":
		n.flag = "relic_1"
		n.scan_name = "MARTYR'S RELIC"
		n.scan_text = "Kept here for one who would come. Whoever laid it down did not leave this place again."
	n.on_gone = func(): g.taken[key] = true
	root.add_child(n)

func breakable(key: String, need: String, p: Vector3, s: Vector3, col: Color, scan := true) -> void:
	key = room_id + ":" + key
	if g.taken.has(key):
		return
	var b := StaticBody3D.new()
	b.set_script(preload("res://scripts/breakable3d.gd"))
	b.need = need
	b.scannable = scan
	b.position = p
	b.on_gone = func(): g.taken[key] = true
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = Util.mat(col, 0.4)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	b.add_child(cs)
	root.add_child(b)

## power: a key in game.taken; until it is set (by a panel) the platform sits still and dark.
func mover(a: Vector3, b: Vector3, s: Vector3, period: float, power := "", scan := true) -> void:
	var mv := AnimatableBody3D.new()
	mv.set_script(preload("res://scripts/mover3d.gd"))
	mv.a = a
	mv.b = b
	mv.period = period
	mv.scannable = scan
	mv.powered = power == "" or g.taken.has(power)
	var lit := Util.mat(Color(0.55, 0.42, 0.32), 0.0)
	lit.emission = Color(1.0, 0.55, 0.2)
	lit.emission_energy_multiplier = 0.5
	mv.lit = lit
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = lit
	mv.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	mv.add_child(cs)
	root.add_child(mv)
	if first:
		g.boxes.append([(a + b) / 2.0, s + (b - a).abs(), room_id])

# ---------------- rooms ----------------
## The original test chamber: pillars, ramp, steps to a walkway, missile block,
## morph tunnel with a bomb block. Doors: west (blue) and east (orange).
func _hall() -> void:
	box(Vector3(0, -0.5, 0), Vector3(46, 1, 46), m.floor)
	box(Vector3(0, 16.5, 0), Vector3(46, 1, 46), m.rock, false)
	wall(Vector3(0, 8, -22.5), Vector3(46, 16, 1), m.rock)
	wall(Vector3(0, 8, 22.5), Vector3(46, 16, 1), m.rock)
	wall(Vector3(-22.5, 8, 0), Vector3(1, 16, 46), m.rock)
	wall(Vector3(22.5, 8, 0), Vector3(1, 16, 46), m.rock)
	box(Vector3(-7, 3, 4), Vector3(2, 6, 2), m.metal)
	box(Vector3(7, 2, 6), Vector3(2.5, 4, 2.5), m.metal)
	var ramp := box(Vector3(-4, 0.9, 16), Vector3(4, 0.4, 8), m.metal)
	ramp.rotation_degrees.x = 13
	box(Vector3(-4, 1.0, 10.5), Vector3(4, 2.0, 3), m.metal)
	box(Vector3(-16, 0.75, -6), Vector3(3, 1.5, 3), m.metal)
	box(Vector3(-13, 1.5, -10), Vector3(3, 3.0, 3), m.metal)
	box(Vector3(-17, 2.25, -13.5), Vector3(3, 4.5, 3), m.metal)
	box(Vector3(-9, 5.5, -19.5), Vector3(22, 1, 5), m.metal)
	box(Vector3(13, 5.5, -19.5), Vector3(14, 1, 5), m.metal)
	box(Vector3(-9, 6.05, -17.05), Vector3(22, 0.1, 0.1), m.edge, false)
	box(Vector3(13, 6.05, -17.05), Vector3(14, 0.1, 0.1), m.edge, false)
	box(Vector3(18, 9.5, -19.5), Vector3(8, 1, 5), m.metal)
	box(Vector3(18, 8, -16.75), Vector3(8, 4, 0.5), m.metal)
	breakable("missile_block", "missile", Vector3(14.25, 7.5, -19.5), Vector3(0.5, 3, 5), Color(1.0, 0.45, 0.12))
	box(Vector3(17, 3.5, 2), Vector3(10, 1, 16), m.rock)
	box(Vector3(16, 2, 2), Vector3(8, 2, 16), m.rock)
	box(Vector3(16, 0.5, -3.3), Vector3(8, 1, 5.4), m.rock)
	box(Vector3(16, 0.5, 5.3), Vector3(8, 1, 9.4), m.rock)
	box(Vector3(21, 1.5, -4.5), Vector3(2, 3, 3), m.rock)
	box(Vector3(21, 1.5, 6.5), Vector3(2, 3, 7), m.rock)
	box(Vector3(11.95, 1.02, 0), Vector3(0.1, 0.06, 1.4), m.edge, false)
	breakable("bomb_block", "bomb", Vector3(17, 0.5, 0), Vector3(1, 1, 1.2), Color(0.9, 0.8, 0.25))
	light(Vector3(0, 12, 0), Color(0.5, 0.8, 1.0), 1.2, 30)
	light(Vector3(-16, 5, -10), Color(0.3, 0.9, 0.85), 1.5, 14)
	light(Vector3(14, 9, -19), Color(1.0, 0.6, 0.3), 1.5, 10)
	light(Vector3(21, 2, 0), Color(1.0, 0.7, 0.3), 1.5, 6)
	light(Vector3(10, 2, 0), Color(0.3, 0.9, 0.85), 1.0, 6)
	light(Vector3(0, 3, 18), Color(0.4, 0.6, 1.0), 1.0, 14)
	drone(Vector3(0, 3.5, 2), 6.0, 0.6, 0.0)
	drone(Vector3(-9, 8, -6), 2.5, 1.1, 2.0)
	drone(Vector3(8, 10, -14), 4.0, 0.8, 4.0)
	drone(Vector3(-7, 7.2, 4), 0.0, 0.0, 0.0)
	crawler(Vector3(2, 0.4, -6), Vector3(1, 0, 0), 5.0)
	swooper(Vector3(8, 9, 12))
	turret(Vector3(-14, 6, -20))
	pickup("walkway", Vector3(18, 7, -19.5))
	savepoint(Vector3(-16, 0, 17))
	elevator(Vector3(-17, 0, -2), "lift_b", Vector3(0, 0.2, 496), PI, "AREA B (PLACEHOLDER)")
	lore("journal_believer_1", Vector3(-20.5, 0, 6), PI / 2)
	pickup("tunnel", Vector3(21, 0.8, 0))

## Low corridor with a bend. Feature: a barrier you can only pass in the Morph
## Ball, a low step (tap jump) and a tall step (full jump).
func _passage() -> void:
	box(Vector3(-36.5, -0.5, 12), Vector3(27, 1, 5), m.floor)
	box(Vector3(-47, -0.5, -5.25), Vector3(6, 1, 29.5), m.floor)
	box(Vector3(-36.5, 5.5, 12), Vector3(27, 1, 5), m.rock, false)
	box(Vector3(-47, 5.5, -5.25), Vector3(6, 1, 29.5), m.rock, false)
	wall(Vector3(-33.5, 2.5, 9.75), Vector3(21, 5, 0.5), m.rock)
	wall(Vector3(-36.5, 2.5, 14.25), Vector3(27, 5, 0.5), m.rock)
	wall(Vector3(-23.25, 2.5, 12), Vector3(0.5, 5, 5), m.rock)
	wall(Vector3(-49.75, 2.5, -2.75), Vector3(0.5, 5, 34.5), m.rock)
	wall(Vector3(-44.25, 2.5, -5.25), Vector3(0.5, 5, 29.5), m.rock)
	wall(Vector3(-47, 2.5, -19.75), Vector3(6, 5, 0.5), m.rock)
	box(Vector3(-29, 0.3, 11), Vector3(1.2, 0.6, 2.5), m.metal)          # low step
	box(Vector3(-36, 3, 12), Vector3(1, 4, 5), m.metal)                  # barrier: 1 m gap under it
	box(Vector3(-36, 1.02, 12), Vector3(1.02, 0.06, 5), m.edge, false)
	box(Vector3(-47, 0.75, -3), Vector3(5.5, 1.5, 1.2), m.metal)         # tall step
	light(Vector3(-30, 4, 12), Color(0.3, 0.9, 0.85), 1.2, 10)
	light(Vector3(-42, 4, 12), Color(0.4, 0.6, 1.0), 1.0, 9)
	light(Vector3(-47, 4, -3), Color(0.3, 0.9, 0.85), 1.0, 10)
	light(Vector3(-47, 4, -15), Color(1.0, 0.6, 0.3), 1.0, 9)
	drone(Vector3(-47, 3, -11), 1.2, 1.0, 1.0)

## Tall square shaft. Feature: climbing a spiral of ledges with full jumps.
func _shaft() -> void:
	box(Vector3(-47, -0.5, -26), Vector3(12, 1, 12), m.floor)
	box(Vector3(-47, 30.5, -26), Vector3(12, 1, 12), m.rock, false)
	wall(Vector3(-47, 15, -20.25), Vector3(12, 30, 0.5), m.rock)
	wall(Vector3(-47, 15, -31.75), Vector3(12, 30, 0.5), m.rock)
	wall(Vector3(-52.75, 15, -26), Vector3(0.5, 30, 12), m.rock)
	wall(Vector3(-41.25, 15, -26), Vector3(0.5, 30, 12), m.rock)
	var ledges := [
		[Vector3(-50.5, 0, -22), 2.6], [Vector3(-50.5, 0, -26), 5.2], [Vector3(-50.5, 0, -30), 7.8],
		[Vector3(-46.5, 0, -30), 10.4], [Vector3(-43, 0, -30), 13.0], [Vector3(-43, 0, -24.5), 15.6],
		[Vector3(-47, 0, -22.5), 18.2],
	]
	for l in ledges:
		var c: Vector3 = l[0]
		box(Vector3(c.x, l[1] - 0.5, c.z), Vector3(3, 1, 3), m.metal)
	box(Vector3(-42.75, 20.5, -28), Vector3(2.5, 1, 5), m.metal)         # exit ledge, top 21
	light(Vector3(-47, 3, -26), Color(0.3, 0.9, 0.85), 1.2, 12)
	light(Vector3(-47, 14, -26), Color(0.4, 0.6, 1.0), 1.2, 12)
	light(Vector3(-47, 26, -26), Color(1.0, 0.7, 0.4), 1.2, 12)
	drone(Vector3(-47, 12, -26), 2.0, 0.7, 0.5)
	pickup("ledge", Vector3(-46.5, 11.2, -30))

## Long room over a bottomless pit. Feature: moving platforms (sideways and up),
## then a row of pillars. Falling in puts you back at the door you came in by.
func _chasm() -> void:
	box(Vector3(-5, -0.5, -30), Vector3(72, 1, 12), m.dark)
	box(Vector3(-5, 34.5, -30), Vector3(72, 1, 12), m.rock, false)
	wall(Vector3(-5, 17, -24.25), Vector3(72, 34, 0.5), m.rock)
	wall(Vector3(-5, 17, -35.75), Vector3(72, 34, 0.5), m.rock)
	wall(Vector3(-40.75, 17, -30), Vector3(0.5, 34, 12), m.rock)
	wall(Vector3(30.75, 17, -30), Vector3(0.5, 34, 12), m.rock)
	box(Vector3(-38, 20.5, -30), Vector3(6, 1, 12), m.metal)             # entry ledge
	box(Vector3(-29, 20.5, -30), Vector3(4, 1, 4), m.metal)
	panel(Vector3(-37, 21, -34.8), 0.0, "chasm:power")                  # powers the two platforms
	mover(Vector3(-23, 20.5, -30), Vector3(-13, 20.5, -30), Vector3(4, 1, 4), 6.0, "chasm:power")
	box(Vector3(-8, 20.5, -30), Vector3(6, 1, 8), m.metal)               # island
	mover(Vector3(-2, 20.5, -30), Vector3(-2, 24.5, -30), Vector3(3, 1, 3), 5.0, "chasm:power")
	box(Vector3(4, 23.5, -30), Vector3(6, 1, 6), m.metal)                # high ledge
	box(Vector3(11, 12, -30), Vector3(2, 24, 2), m.metal)                # pillars
	box(Vector3(15, 11.5, -30), Vector3(2, 23, 2), m.metal)
	box(Vector3(19, 11, -30), Vector3(2, 22, 2), m.metal)
	box(Vector3(27, 20.5, -30), Vector3(8, 1, 12), m.metal)              # exit ledge
	light(Vector3(-38, 26, -30), Color(0.4, 0.6, 1.0), 1.2, 14)
	light(Vector3(-8, 27, -30), Color(0.3, 0.9, 0.85), 1.2, 16)
	light(Vector3(15, 28, -30), Color(0.4, 0.6, 1.0), 1.2, 16)
	light(Vector3(27, 26, -30), Color(1.0, 0.7, 0.4), 1.2, 14)
	light(Vector3(-5, 3, -30), Color(1.0, 0.25, 0.15), 2.0, 30)
	drone(Vector3(-8, 25, -30), 3.0, 0.7, 0.0)
	drone(Vector3(20, 27, -30), 2.0, 1.0, 2.0)
	swooper(Vector3(4, 28.5, -30))

## Drop down three terraces, then a full-width wall with one Morph Ball tunnel
## on top of a 1 m block (bomb-jump up, or jump and morph), sealed by a bomb
## block. A short corridor leads to the orange door back into the Landing Hall.
func _descent() -> void:
	box(Vector3(38, -0.5, -8), Vector3(14, 1, 56), m.floor)
	box(Vector3(38, 30.5, -8), Vector3(14, 1, 56), m.rock, false)
	wall(Vector3(31.25, 15, -8), Vector3(0.5, 30, 56), m.rock, [[Vector3(31.25, 2.5, 16), Vector3(2, 5, 8)]])
	wall(Vector3(44.75, 15, -8), Vector3(0.5, 30, 56), m.rock)
	wall(Vector3(38, 15, -35.75), Vector3(14, 30, 0.5), m.rock)
	wall(Vector3(38, 15, 19.75), Vector3(14, 30, 0.5), m.rock)
	box(Vector3(38, 20.5, -32), Vector3(14, 1, 8), m.metal)              # entry ledge, top 21
	box(Vector3(38, 15.5, -24), Vector3(14, 1, 8), m.metal)              # terraces
	box(Vector3(38, 10.5, -16), Vector3(14, 1, 8), m.metal)
	box(Vector3(38, 5.5, -8), Vector3(14, 1, 8), m.metal)
	box(Vector3(38, 0.5, 8), Vector3(14, 1, 4), m.metal)                 # 1 m block
	wall(Vector3(38, 15, 10.5), Vector3(14, 30, 1), m.rock, [[Vector3(38, 1.5, 10.5), Vector3(2, 1, 2)]])
	box(Vector3(38, 2.02, 10), Vector3(2, 0.06, 0.1), m.edge, false)
	breakable("tunnel_block", "bomb", Vector3(38, 1.5, 10.5), Vector3(2, 1, 1), Color(0.9, 0.8, 0.25))
	# Corridor to the Landing Hall.
	box(Vector3(27, -0.5, 16), Vector3(8, 1, 8), m.floor)
	box(Vector3(27, 5.5, 16), Vector3(8, 1, 8), m.rock, false)
	wall(Vector3(27, 2.5, 12.25), Vector3(8, 5, 0.5), m.rock)
	wall(Vector3(27, 2.5, 19.75), Vector3(8, 5, 0.5), m.rock)
	wall(Vector3(23.25, 2.5, 16), Vector3(0.5, 5, 8), m.rock)
	light(Vector3(38, 25, -32), Color(0.4, 0.6, 1.0), 1.2, 14)
	light(Vector3(38, 14, -20), Color(0.3, 0.9, 0.85), 1.2, 14)
	light(Vector3(38, 6, 0), Color(1.0, 0.7, 0.4), 1.2, 14)
	light(Vector3(38, 3, 15), Color(0.3, 0.9, 0.85), 1.0, 10)
	light(Vector3(27, 3, 16), Color(1.0, 0.6, 0.3), 1.0, 8)
	drone(Vector3(38, 14, -16), 3.0, 0.8, 1.0)
	drone(Vector3(38, 5, 2), 4.0, 0.6, 3.0)
	crawler(Vector3(38, 11.4, -16), Vector3(1, 0, 0), 4.0)
	turret(Vector3(34, 0, 3))
	pickup("corner", Vector3(42, 0.8, 16))

# ---------------- set dressing ----------------
## Support ribs and pipes on the walls, boulders gathered in corners and along
## wall bases, so the rooms read as a carved-out facility.
func _hall_deco() -> void:
	for z in [-8.0, 2.0]:
		rib(Vector3(-22.0, 0, z), Vector3(0, 0, 1), Vector3(1, 0, 0), 4.0, 10.0)
	for x in [-12.0, 0.0, 16.0]:
		rib(Vector3(x, 0, 22.0), Vector3(1, 0, 0), Vector3(0, 0, -1), 4.0, 10.0)
	pipe(Vector3(-21.5, 11.5, 21.7), Vector3(21.5, 11.5, 21.7))
	pipe(Vector3(-21.5, 12.2, 21.4), Vector3(21.5, 12.2, 21.4), 0.12)
	pipe(Vector3(-21.7, 11.5, -21.5), Vector3(-21.7, 11.5, 21.5))
	boulder(Vector3(-20.6, 0.7, 20.6), 2.2, 1)
	boulder(Vector3(-18.4, 0.4, 21.3), 1.1, 2)
	boulder(Vector3(-21.3, 0.4, 18.2), 0.9, 3)
	boulder(Vector3(20.8, 0.6, 21.0), 1.6, 4)
	boulder(Vector3(-21.0, 0.6, -20.6), 1.8, 5)
	boulder(Vector3(-8.7, 0.3, 5.6), 0.6, 6)
	boulder(Vector3(8.9, 0.35, 7.9), 0.7, 7)
	boulder(Vector3(21.2, 0.5, -20.8), 1.3, 8)

func _passage_deco() -> void:
	boulder(Vector3(-30.5, 0.3, 13.5), 0.6, 11)
	boulder(Vector3(-49.0, 0.45, 13.4), 1.1, 12)
	boulder(Vector3(-44.9, 0.3, -16.0), 0.7, 13)
	pipe(Vector3(-24.0, 4.6, 14.0), Vector3(-49.5, 4.6, 14.0), 0.12)

func _shaft_deco() -> void:
	boulder(Vector3(-51.8, 0.6, -23.5), 1.5, 21)
	boulder(Vector3(-42.4, 0.5, -30.6), 1.3, 22)
	boulder(Vector3(-42.6, 0.35, -21.6), 0.8, 23)
	for y in [8.0, 16.0, 24.0]:
		pipe(Vector3(-52.4, y, -31.4), Vector3(-52.4, y, -20.6), 0.14)

func _chasm_deco() -> void:
	# Big rocks down in the pit (seen from the platforms), a few on the ledges.
	boulder(Vector3(-25.0, 1.2, -29.0), 4.0, 31)
	boulder(Vector3(-12.0, 1.0, -33.0), 3.2, 32)
	boulder(Vector3(2.0, 1.4, -27.5), 4.5, 33)
	boulder(Vector3(16.0, 1.0, -33.5), 3.0, 34)
	boulder(Vector3(22.0, 1.2, -26.5), 3.6, 35)
	boulder(Vector3(-39.8, 21.4, -35.0), 0.9, 36)
	boulder(Vector3(30.0, 21.5, -25.0), 1.2, 37)
	for x in [-24.0, -6.0, 12.0]:
		rib(Vector3(x, 0.0, -35.5), Vector3(1, 0, 0), Vector3(0, 0, 1), 5.0, 33.8)

func _descent_deco() -> void:
	boulder(Vector3(32.4, 0.6, 4.0), 1.5, 41)
	boulder(Vector3(43.6, 0.5, 4.5), 1.2, 42)
	boulder(Vector3(43.5, 11.4, -12.6), 0.9, 43)
	boulder(Vector3(32.6, 16.4, -20.8), 1.0, 44)
	pipe(Vector3(44.4, 7.2, -35.0), Vector3(44.4, 7.2, 9.5), 0.16)
	pipe(Vector3(44.4, 7.8, -35.0), Vector3(44.4, 7.8, 9.5), 0.1)

## The first martyr's tomb (south of the Landing Hall). Trial hall: sunlight
## enters through a slit in the west wall; turn three bronze mirrors (shoot
## them) to carry it onto the sun seal in the south wall, which sinks and
## opens the burial chamber: sarcophagus, relic, icons with candles, incense.
func _tomb() -> void:
	var ss := Looks.room("sandstone")
	var sand := Looks.room("sand")
	box(Vector3(7, -0.5, 34), Vector3(24, 1, 22), sand)
	box(Vector3(7, 10.5, 34), Vector3(24, 1, 22), ss, false)
	wall(Vector3(7, 5, 23.5), Vector3(24, 10, 1), ss)
	wall(Vector3(-4.5, 5, 34), Vector3(1, 10, 22), ss, [[Vector3(-4.5, 1.6, 39), Vector3(1.2, 0.5, 0.35)]])
	wall(Vector3(18.5, 5, 34), Vector3(1, 10, 22), ss)
	wall(Vector3(7, 5, 44.5), Vector3(24, 10, 1), ss, [[Vector3(13, 2.1, 44.5), Vector3(4, 4.2, 1.2)]])
	# Daylight outside the slit, and the shaft of sun it lets in.
	box(Vector3(-5.3, 1.6, 39), Vector3(0.1, 1.0, 1.0), Util.glow(Color(1.0, 0.92, 0.75), 3.0), false)
	var sun := Node3D.new()
	sun.set_script(preload("res://scripts/sunbeam3d.gd"))
	sun.position = Vector3(-5.0, 1.6, 39)
	sun.dir = Vector3.RIGHT
	root.add_child(sun)
	light(Vector3(-3.4, 2.2, 39), Color(1.0, 0.85, 0.6), 1.4, 7)
	light(Vector3(7, 8, 32), Color(1.0, 0.72, 0.48), 0.55, 24)
	# Mirrors (start turned away; solution steps 5 / 1 / 7).
	for mm in [[Vector3(2, 0, 39), 1], [Vector3(2, 0, 29), 6], [Vector3(13, 0, 29), 4]]:
		box(mm[0] + Vector3(0, 0.15, 0), Vector3(1.1, 0.3, 1.1), ss)
		var mr := StaticBody3D.new()
		mr.set_script(preload("res://scripts/mirror3d.gd"))
		mr.position = mm[0] + Vector3(0, 0.3, 0)
		mr.step = mm[1]
		root.add_child(mr)
	var seal := StaticBody3D.new()
	seal.set_script(preload("res://scripts/seal3d.gd"))
	seal.position = Vector3(13, 2.1, 44.5)
	seal.opened = g.taken.has("tomb:seal")
	var game := g
	seal.on_opened = func(): game.taken["tomb:seal"] = true
	root.add_child(seal)
	var st := StaticBody3D.new()
	st.set_script(preload("res://scripts/lore3d.gd"))
	st.position = Vector3(10.5, 0, 26)
	st.scan_name = "WORN INSCRIPTION"
	st.scan_text = "...each morning the light came in by the narrow window, and we turned the bright bronze to carry it home. Turn it once more, you who come after, and the door will know you."
	root.add_child(st)
	# Burial chamber.
	box(Vector3(12, -0.5, 51), Vector3(14, 1, 12), sand)
	box(Vector3(12, 7.5, 51), Vector3(14, 1, 12), ss, false)
	wall(Vector3(5.5, 3.5, 51), Vector3(1, 7, 12), ss)
	wall(Vector3(18.5, 3.5, 51), Vector3(1, 7, 12), ss)
	wall(Vector3(12, 3.5, 56.5), Vector3(14, 7, 1), ss)
	Shrine.sarcophagus(root, Vector3(12, 0, 51.5))
	var plaque := StaticBody3D.new()
	plaque.set_script(preload("res://scripts/lore3d.gd"))
	plaque.size = Vector3(0.9, 0.45, 0.12)
	plaque.position = Vector3(12, 0.3, 50.65)
	plaque.scan_name = "TOMB OF A MARTYR"
	plaque.scan_text = "Here rests one who stayed behind to keep watch over the gift, and gave their life rather than surrender it."
	root.add_child(plaque)
	box(Vector3(12, 0.6, 55.3), Vector3(2.4, 1.2, 1.4), ss)
	pickup("relic", Vector3(12, 1.8, 55.3), true, "relic")
	lore("journal_naysayer_1", Vector3(-3.6, 0, 30), PI / 2)
	Shrine.icon_shrine(root, Vector3(8.6, 0, 55.4), PI, "icon_a")
	Shrine.icon_shrine(root, Vector3(15.4, 0, 55.4), PI, "icon_b")
	Shrine.incense(root, Vector3(6.8, 0, 53.2))
	Shrine.incense(root, Vector3(17.2, 0, 53.2))
	light(Vector3(12, 2.6, 53.6), Color(1.0, 0.62, 0.32), 1.6, 10)
	light(Vector3(12, 5.5, 47), Color(1.0, 0.75, 0.5), 0.4, 10)

func _tomb_deco() -> void:
	# Broken columns along the trial hall (none in the sunbeam's path) and drifted sand.
	for c in [[Vector3(-2.6, 0, 27), 10.0], [Vector3(-2.6, 0, 33), 3.4], [Vector3(16.6, 0, 27), 10.0], [Vector3(16.6, 0, 33), 5.2], [Vector3(16.6, 0, 39), 10.0]]:
		box(c[0] + Vector3(0, c[1] / 2.0, 0), Vector3(1.2, c[1], 1.2), Looks.room("sandstone"))
	boulder(Vector3(-3.3, 0.3, 32.0), 1.0, 11)
	boulder(Vector3(-3.6, 0.2, 43.4), 1.6, 12)
	boulder(Vector3(17.4, 0.25, 43.6), 1.4, 13)
	boulder(Vector3(17.2, 0.2, 24.6), 1.2, 14)
	boulder(Vector3(15.6, 0.3, 34.2), 0.8, 15)

# ---------------- prologue (Iconoclast cloister, night) ----------------
## Arrival yard: a chasm you cross with the grapple, the sealed sanctum gate,
## a morph-ball crawlspace behind a bomb block, and a superheated vent
## corridor (Varia) leading to the door above the inner sanctum.
func _pro_yard() -> void:
	var ss := Looks.room("sandstone")
	var sand := Looks.room("sand")
	box(Vector3(300, -0.5, 0), Vector3(40, 1, 40), sand)
	wall(Vector3(300, 5, 19.5), Vector3(40, 12, 1), ss)
	wall(Vector3(280.5, 0, 0), Vector3(1, 32, 40), ss)
	wall(Vector3(319.5, 0, 0), Vector3(1, 32, 40), ss)
	wall(Vector3(300, 5, -19.5), Vector3(40, 12, 1), ss, [[Vector3(306, 0.5, -19.5), Vector3(1.2, 1.0, 1.2)]])
	box(Vector3(306, 1.1, -19.5), Vector3(1.4, 0.2, 1.4), ss, false)
	breakable("pro_bomb", "bomb", Vector3(306, 0.5, -19.0), Vector3(1, 1, 0.6), Color(0.6, 0.15, 0.12))
	# The sealed gate of the inner sanctum (not for guests).
	box(Vector3(294, 3.5, -19.2), Vector3(6, 7, 0.6), Props.dark_mat(), false)
	var sign := StaticBody3D.new()
	sign.set_script(preload("res://scripts/lore3d.gd"))
	sign.size = Vector3(1.6, 1.0, 0.2)
	sign.position = Vector3(290, 1.2, -18.6)
	sign.scan_name = "SANCTUM GATE"
	sign.scan_text = "Sealed. Carved above it: THE PURE NEED NO IMAGE. Fresh soot stains the threshold; something below burns day and night."
	root.add_child(sign)
	lore("icon_log_1", Vector3(316, 0, 12), -PI / 2, "terminal")
	for x in [286.0, 296.0, 310.0]:
		_banner(Vector3(x, 6, 18.9), PI)
	_banner(Vector3(301, 7, -18.9), 0.0)
	for p in [Vector3(285, 0, 8), Vector3(315, 0, 8), Vector3(286, 0, -8), Vector3(314, 0, -8)]:
		_brazier(p)
	# Superheated vent corridor behind the crawlspace.
	box(Vector3(306, -0.5, -30), Vector3(6, 1, 20), Looks.room("floor"))
	box(Vector3(306, 7, -30), Vector3(6, 1, 20), ss, false)
	wall(Vector3(302.5, 3.25, -30), Vector3(1, 6.5, 20), ss)
	wall(Vector3(309.5, 3.25, -30), Vector3(1, 6.5, 20), ss)
	wall(Vector3(306, 3.25, -39.5), Vector3(6, 6.5, 1), ss)
	for z in [-24.0, -29.0, -34.0]:
		box(Vector3(306, 0.02, z), Vector3(4, 0.06, 1.2), Util.mat(Color(1.0, 0.35, 0.08), 1.5, false), false)
		light(Vector3(306, 0.6, z), Color(1.0, 0.4, 0.12), 1.4, 5)
	var heat := Area3D.new()
	heat.set_script(preload("res://scripts/heat3d.gd"))
	heat.size = Vector3(6, 4, 19)
	heat.position = Vector3(306, 2, -30)
	root.add_child(heat)
	light(Vector3(300, 10, 6), Color(0.55, 0.65, 0.95), 1.4, 32)
	light(Vector3(290, 8, -10), Color(0.55, 0.65, 0.95), 1.0, 22)
	light(Vector3(312, 8, -10), Color(0.55, 0.65, 0.95), 1.0, 22)

func _pro_yard_deco() -> void:
	boulder(Vector3(282.0, 0.4, 17.5), 1.6, 21)
	boulder(Vector3(318.0, 0.3, -17.6), 1.2, 22)
	boulder(Vector3(284.0, 0.3, -17.0), 1.0, 23)
	for c in [Vector3(290, 0, 14), Vector3(291.6, 0, 14.3), Vector3(312, 0, -14)]:
		box(c + Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.2), m.metal)

## The inner sanctum: balcony at the door, the ritual on the floor 10 m below.
func _pro_ritual() -> void:
	var ss := Looks.room("sandstone")
	box(Vector3(306, -10.5, -61), Vector3(40, 1, 42), Looks.room("floor"))
	box(Vector3(306, 14.5, -61), Vector3(40, 1, 42), ss, false)
	wall(Vector3(306, 2, -40.5), Vector3(40, 24, 1), ss)
	wall(Vector3(306, 2, -81.5), Vector3(40, 24, 1), ss)
	wall(Vector3(286.5, 2, -61), Vector3(1, 24, 42), ss)
	wall(Vector3(325.5, 2, -61), Vector3(1, 24, 42), ss)
	var bal := box(Vector3(306, -0.25, -44), Vector3(10, 0.5, 7), m.metal)
	bal.name = "Balcony"
	for r in [[Vector3(306, 0.5, -47.4), Vector3(10, 1, 0.2)], [Vector3(301.1, 0.5, -44), Vector3(0.2, 1, 7)], [Vector3(310.9, 0.5, -44), Vector3(0.2, 1, 7)]]:
		var rb := box(r[0], r[1], Props.dark_mat(), false)
		rb.reparent(bal)
	var rit := Node3D.new()
	rit.set_script(preload("res://scripts/ritual3d.gd"))
	rit.name = "Ritual"
	rit.position = Vector3(306, -10, -64)
	root.add_child(rit)
	for x in [292.0, 320.0]:
		for z in [-50.0, -64.0, -78.0]:
			box(Vector3(x, 2, z), Vector3(2, 24, 2), ss, false)
	for p in [Vector3(292, 4, -48.6), Vector3(320, 4, -48.6)]:
		_banner(p, PI)
	_banner(Vector3(306, 8, -80.9), 0.0)
	light(Vector3(306, 10, -60), Color(0.8, 0.35, 0.2), 1.4, 36)
	light(Vector3(306, 3, -46), Color(0.6, 0.6, 0.8), 0.8, 10)

func _pro_ritual_deco() -> void:
	pass

func _banner(p: Vector3, yaw: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 4.4)
	q.mesh = qm
	q.material_override = Looks.icon("banner")
	q.position = p
	q.rotation.y = yaw
	root.add_child(q)

func _brazier(p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	root.add_child(n)
	Shrine.incense(n, Vector3.ZERO)
	BeamFX.emitter(n, Vector3(0, 1.0, 0), PackedVector3Array([Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), Vector3(0, 0, 0.12)]), "spark", 24, 0.5, Vector3(0, 1.3, 0), Vector2(0.15, 0.3),
		PackedColorArray([Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.6, 0.1, 0.02, 0.0)]))
	light(p + Vector3(0, 1.6, 0), Color(1.0, 0.55, 0.25), 1.3, 8)

## Placeholder second area, to exercise area travel: a small lift hall with
## the return elevator, a save station, a lore console and a flag gate that
## opens once the first martyr's relic is taken.
func _lift_b() -> void:
	var ss := Looks.room("sandstone")
	box(Vector3(0, -0.5, 500), Vector3(20, 1, 20), Looks.room("sand"))
	box(Vector3(0, 9.5, 500), Vector3(20, 1, 20), ss, false)
	wall(Vector3(-9.5, 4.5, 500), Vector3(1, 9, 20), ss)
	wall(Vector3(9.5, 4.5, 500), Vector3(1, 9, 20), ss)
	wall(Vector3(0, 4.5, 509.5), Vector3(20, 9, 1), ss)
	wall(Vector3(0, 4.5, 490.5), Vector3(20, 9, 1), ss)
	elevator(Vector3(0, 0, 500), "hall", Vector3(-17, 0.2, 1.5), 0.0, "TEST RUINS")
	savepoint(Vector3(6, 0, 506))
	lore("journal_ignorant_1", Vector3(-6, 0, 506), PI)
	gate(Vector3(0, 2.5, 491.4), Vector3(4, 5, 0.6), "relic_1")
	box(Vector3(0, 2.5, 491.0), Vector3(4.2, 5.2, 0.2), Props.dark_mat(), false)
	light(Vector3(0, 6, 500), Color(1.0, 0.8, 0.55), 1.4, 18)

func _lift_b_deco() -> void:
	boulder(Vector3(-8.0, 0.4, 492.0), 1.4, 31)
	boulder(Vector3(8.2, 0.3, 508.0), 1.1, 32)
