extends RefCounted
## Gameplay objects for the prologue rooms: one call each, positions relative
## to the room origin like the kit's (k = the room's kit).

const Seal := preload("res://scripts/prologue/order_seal.gd")
const Console := preload("res://scripts/prologue/console.gd")
const Spot := preload("res://scripts/prologue/scan_spot.gd")
const Checkpoint := preload("res://scripts/prologue/checkpoint.gd")
const Space := preload("res://scripts/prologue/space.gd")

## An Order seal on a wall, facing `out` (unit vector into the room).
static func seal(k, p: Vector3, out: Vector3, on_broken: Callable, need := "") -> Node:
	var s := StaticBody3D.new()
	s.set_script(Seal)
	s.need = need
	s.on_broken = on_broken
	s.position = k.o + p
	s.basis = Basis.looking_at(-out, Vector3.UP)
	k.root.add_child(s)
	return s

## A control terminal: scanning it runs on_scanned once. yaw: the way the
## screen faces (0 = +z, PI/2 = +x).
static func control(k, p: Vector3, yaw: float, name: String, text: String, on_scanned: Callable, used := false, wall := false) -> Node:
	var c := StaticBody3D.new()
	c.set_script(Console)
	c.scan_name = name
	c.scan_text = text
	c.on_scanned = on_scanned
	c.used = used
	c.wall = wall
	c.position = k.o + p
	c.rotation.y = yaw
	k.root.add_child(c)
	return c

## A log terminal (text from LoreDB, goes in the logbook).
static func log_terminal(k, p: Vector3, yaw: float, lore_id: String, wall := false, color := Color(0.45, 0.8, 1.0)) -> Node:
	var c := StaticBody3D.new()
	c.set_script(Console)
	c.lore_id = lore_id
	c.wall = wall
	c.color = color
	c.position = k.o + p
	c.rotation.y = yaw
	k.root.add_child(c)
	return c

## A scannable point with no model (put it just clear of the prop's surface).
static func spot(k, p: Vector3, lore_id: String, name := "", text := "", cat := "Research") -> Node:
	var s := StaticBody3D.new()
	s.set_script(Spot)
	s.lore_id = lore_id
	if name != "":
		s.scan_name = name
		s.scan_text = text
	s.log_cat = cat
	s.position = k.o + p
	k.root.add_child(s)
	return s

## Trigger box: entering it makes `at` the place you are put back after a fall.
static func checkpoint(k, c: Vector3, size: Vector3, at: Vector3, on_enter := Callable(), once := false) -> Node:
	var a := Area3D.new()
	a.set_script(Checkpoint)
	a.size = size
	a.at = k.o + at if at != Vector3.ZERO else Vector3.ZERO
	a.on_enter = on_enter
	a.once = once
	a.position = k.o + c
	k.root.add_child(a)
	return a

static func crate(k, p: Vector3) -> void:
	k.rb.crate(k.o + p)

## Space outside: stars, the planet toward planet_dir. Burns during the escape.
static func space(k, planet_dir: Vector3) -> Node3D:
	var s := Node3D.new()
	s.set_script(Space)
	s.name = "Space"
	s.planet_dir = planet_dir
	s.burn = 0.85 if k.alarm else 0.0
	s.position = k.o
	k.root.add_child(s)
	return s

## The hunter's gunship, landed: node "Gunship", origin on the floor under
## the hull, nose toward -z (the art pass supplies the model; collision here).
static func gunship(k, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Gunship"
	n.position = k.o + p
	k.root.add_child(n)
	var body := StaticBody3D.new()
	for b in [[Vector3(0, 1.9, -0.3), Vector3(3.4, 2.6, 8.6)], [Vector3(0, 1.5, 1.2), Vector3(7.6, 0.5, 3.2)]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		cs.shape = sh
		cs.position = b[0]
		body.add_child(cs)
	n.add_child(body)
	# Until the room has its art (which adds the model itself), show the model here.
	if not ResourceLoader.exists("res://assets/rooms/%s.glb" % k.room_id) and ResourceLoader.exists("res://assets/props/gunship.glb"):
		n.add_child(ArtDress.gunship())
	return n
