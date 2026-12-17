extends RefCounted
## Gameplay objects for the prologue rooms: one call each, positions relative
## to the room origin like the kit's (k = the room's kit).

const ArtHook := preload("res://scripts/prologue/art_hook.gd")
const Seal := preload("res://scripts/prologue/order_seal.gd")
const Console := preload("res://scripts/prologue/console.gd")
const Spot := preload("res://scripts/prologue/scan_spot.gd")
const Checkpoint := preload("res://scripts/prologue/checkpoint.gd")
const Space := preload("res://scripts/prologue/space.gd")
const Kit := preload("res://scripts/prologue/kit.gd")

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
	s.set_script(load("res://scripts/art/space2.gd") if ResourceLoader.exists("res://scripts/art/space2.gd") else Space)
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

# ---------------- stations, actors ----------------
const Station := preload("res://scripts/prologue/station.gd")
const Actor := preload("res://scripts/prologue/actor.gd")

## Wall locker you stand at: kind "arms" (missiles), "aid" (energy), "muster"
## (both). p = floor point at the wall, yaw = the way it faces (0 = +z).
static func station(k, p: Vector3, yaw: float, kind := "arms") -> Node:
	var s := Area3D.new()
	s.set_script(Station)
	s.kind = kind
	s.position = k.o + p
	s.rotation.y = yaw
	k.root.add_child(s)
	return s

## A robed figure for scenes (scripts/prologue/actor.gd). yaw 0 = faces -z.
## Scannable if it has a scan_name + scan_text, or a lore_id (scripts/prologue/lore.gd).
## The node has face(p), walk_to(p) -> Tween, put(p, look_at_p), kneel(on).
static func actor(k, p: Vector3, yaw: float, look: String, node_name: String, scan_name := "", scan_text := "", lore_id := "") -> Node3D:
	var a := Node3D.new()
	a.set_script(Actor)
	a.look = look
	a.name = node_name
	a.scan_name = scan_name
	a.scan_text = scan_text
	a.lore_id = lore_id
	a.position = k.o + p
	a.rotation.y = yaw
	k.root.add_child(a)
	return a

# ---------------- enemies (the existing ones, under their prologue names) ----------------
## RULE: keep every enemy's home and beat at least 8 m from any door.
## Each returns the enemy node; give it meta or a group if the room counts kills.

## Ash mite: ground vermin, patrols home +/- dir * dist, charges when close.
static func mite(k, home: Vector3, dir: Vector3, dist: float) -> Node:
	var e := CharacterBody3D.new()
	e.set_script(preload("res://scripts/crawler3d.gd"))
	e.home = k.o + home
	e.position = k.o + home
	e.patrol_dir = dir.normalized()
	e.patrol_dist = dist
	e.scan_name = "ASH MITE"
	e.scan_text = "Kiln vermin from the planet below, carried aboard in the Order's sealed crates. It eats ash and is drawn to heat. It keeps to a short beat, charges anything warm that comes near, and will not leave solid ground. Soft-bodied: any beam will do."
	k.root.add_child(e)
	return e

## Thurifer: the Order's censer engine. Circles c at radius r, rams.
static func thurifer(k, c: Vector3, r: float, speed: float, phase := 0.0) -> Node:
	var t := StaticBody3D.new()
	t.set_script(preload("res://scripts/target3d.gd"))
	t.center = k.o + c
	t.radius = r
	t.speed = speed
	t.phase = phase
	t.position = k.o + c
	t.scan_name = "THURIFER"
	t.scan_text = "Censer engine of the Order: a brass vessel on a gimbal drive, sent ahead of the Readers to cleanse the air. It swings a fixed circuit and rams whatever enters it. Thin shell: three beam hits will break it."
	k.root.add_child(t)
	return t

## Sentry gun: armoured, only missiles hurt it (two).
static func sentry(k, p: Vector3) -> Node:
	var e := StaticBody3D.new()
	e.set_script(preload("res://scripts/turret3d.gd"))
	e.position = k.o + p
	e.scan_name = "DECK SENTRY"
	e.scan_text = "Crusader deck sentry gun. Its friend-or-foe table was rewritten from the chapel terminal eleven hours ago: it now fires on anything that is not the Order. The armoured shutter turns beam fire. Two missiles will break it."
	k.root.add_child(e)
	return e

## Reader: a chaplain of the Order with a censer-staff. Shoots, sidesteps.
static func reader(k, home: Vector3) -> Node:
	var e := CharacterBody3D.new()
	e.set_script(preload("res://scripts/chaplain3d.gd"))
	e.home = k.o + home
	e.scan_name = "READER"
	e.scan_text = "Reader of the Order of the Plain Word, serving aboard as ship's chaplain. The censer-staff throws burning bolts and flares before each one. Readers step aside between shots: lock on and strafe."
	k.root.add_child(e)
	return e

# ---------------- hazards, anchors, breakables ----------------
## Superheated air (harmless with thermal plating, power "varia").
static func heat(k, c: Vector3, size: Vector3) -> Node:
	var h := Area3D.new()
	h.set_script(preload("res://scripts/prologue/heat.gd"))
	h.size = size
	h.position = k.o + c
	k.root.add_child(h)
	return h

## Grapple anchor: lock on (LT) in mid-air within 16 m to swing from it.
static func grapple(k, p: Vector3) -> Node:
	var gp := StaticBody3D.new()
	gp.set_script(preload("res://scripts/grapple3d.gd"))
	gp.position = k.o + p
	gp.scan_text = "Magnetic cargo anchor. Lock on in mid-air to latch the grapple line and swing."
	k.root.add_child(gp)
	return gp

## A panel that only a bomb ("bomb") or a missile ("missile") breaks; it stays
## broken (g.taken["<room>:<key>"]). c = centre, s = size.
static func breakable(k, key: String, need: String, c: Vector3, s: Vector3, name := "", text := "") -> Node:
	var full: String = k.room_id + ":" + key
	if k.g.taken.has(full):
		return null
	var b := StaticBody3D.new()
	b.set_script(preload("res://scripts/breakable3d.gd"))
	b.need = need
	b.position = k.o + c
	b.on_gone = func(): k.g.taken[full] = true
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = Kit.mat("grate" if need == "bomb" else "cargo_red")
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	b.add_child(cs)
	k.root.add_child(b)
	b.scan_name = name if name != "" else ("DUCT GRATE" if need == "bomb" else "SEIZED SHUTTER")
	b.scan_text = text if text != "" else ("Light service grate, bolted from the far side. Beam fire passes through the mesh. A ball bomb set against it will blow the bolts." if need == "bomb"
		else "Blast shutter, drive seized. Beam fire will not move it. The concussion of a missile will break it out of its track.")
	return b

# ---------------- set pieces that move, effects ----------------
const Dyn := preload("res://scripts/prologue/dyn.gd")

## A scripted Node3D at p (local) named `node_name`: parent for anything that
## moves, appears, disappears or glows on its own (the art pass leaves it be).
## Add meshes to it with Util.part(), MeshGen + SurfaceTool, or BeamFX.
static func dyn(k, node_name: String, p := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.set_script(Dyn)
	n.name = node_name
	n.position = k.o + p
	k.root.add_child(n)
	return n

## A fire burning on the floor at p, about w metres wide (alarm states,
## furnaces). light = also a small orange light (keep these few).
static func fire(k, p: Vector3, w := 1.0, light := false) -> Node3D:
	var n := dyn(k, "Fire", p)
	if ArtHook.has_room(k.room_id):      # an art room draws its own fire at this spot (Fx2 anchors in its sidecar)
		return n
	BeamFX.emitter(n, Vector3.ZERO, PackedVector3Array([Vector3(-0.5 * w, 0, 0), Vector3(0.5 * w, 0, 0.2 * w), Vector3(0, 0, -0.5 * w)]), "spark", 36, 0.9, Vector3(0, 2.6, 0), Vector2(0.4, 0.9) * w,
		PackedColorArray([Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.4, 0.08, 0.02, 0.0)]))
	if light:
		Util.light(n, Vector3(0, 1.2, 0), Color(1.0, 0.45, 0.15), 1.2, 7.0)
	return n

## A soft glowing point (candle flame, lamp, indicator) that stays visible.
static func glint(k, p: Vector3, color: Color, size := 0.2) -> Node3D:
	var n := dyn(k, "Glint", p)
	BeamFX.sprite(n, color, size)
	return n
