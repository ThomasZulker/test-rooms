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

static func crate(k, p: Vector3) -> Node:
	return ent(k, "crate", {"pos": k.o + p})

## An engine entity (an Ent type name or a script path), placed the way the
## kit places everything: in the tree at once, so the room can go on wiring it
## up. props as for RoomBuilder.spawn, positions in WORLD space; "key" makes
## it stay used up ("<room>:<key>"). Returns null if it is already used up.
static func ent(k, type, props := {}) -> Node:
	var n := Ent.make(type)
	if n == null:
		return null
	if props.has("key"):
		var pk: String = k.room_id + ":" + str(props.key)
		if "persist_key" in n:
			n.persist_key = pk
		if State.is_taken(pk) and n.get("ONCE") == true:
			n.free()
			return null
	for key: String in props:
		match key:
			"key":
				pass
			"pos":
				n.position = props[key]
			"yaw":
				n.rotation.y = props[key]
			_:
				n.set(key, props[key])
	if "room_id" in n:
		n.room_id = k.room_id
	k.root.add_child(n)
	return n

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

# ---------------- enemies (the engine's kinds, under their prologue names) ----------------
## RULE: keep every enemy's home and beat at least 8 m from any door.
## Each returns the enemy node (engine/enemies/enemy.gd: hp, dead, home, ...).

## Ash mite (engine kind "scuttler"): ground vermin, patrols home +/- dir * dist, charges when close.
static func mite(k, home: Vector3, dir: Vector3, dist: float) -> Node:
	return ent(k, "scuttler", {"pos": k.o + home, "home": k.o + home, "patrol_dir": dir.normalized(), "patrol_dist": dist, "scan_name": "ASH MITE",
		"scan_text": "Kiln vermin from the planet below, carried aboard in the Order's sealed crates. It eats ash and is drawn to heat. It keeps to a short beat, charges anything warm that comes near, and will not leave solid ground. Soft-bodied: any beam will do."})

## Thurifer (engine kind "drone"): the Order's censer engine. Circles c at
## radius r (speed in radians a second, phase = where on the circle it starts), rams.
static func thurifer(k, c: Vector3, r: float, speed: float, phase := 0.0) -> Node:
	return ent(k, "drone", {"pos": k.o + c + Vector3(cos(phase), 0, sin(phase)) * r, "center": k.o + c, "radius": r, "speed": speed, "phase": phase, "scan_name": "THURIFER",
		"scan_text": "Censer engine of the Order: a brass vessel on a gimbal drive, sent ahead of the Readers to cleanse the air. It swings a fixed circuit and rams whatever enters it. Thin shell: three beam hits will break it."})

## Sentry gun (engine kind "bulwark"): armoured, only missiles hurt it (two).
static func sentry(k, p: Vector3) -> Node:
	return ent(k, "bulwark", {"pos": k.o + p, "scan_name": "DECK SENTRY",
		"scan_text": "Crusader deck sentry gun. Its friend-or-foe table was rewritten from the chapel terminal eleven hours ago: it now fires on anything that is not the Order. The armoured shutter turns beam fire. Two missiles will break it."})

## Reader (engine kind "warden"): a soldier-chaplain of the Order. Fires bursts, sidesteps, shoves.
static func reader(k, home: Vector3) -> Node:
	return ent(k, "warden", {"pos": k.o + home, "home": k.o + home, "scan_name": "READER",
		"scan_text": "Reader of the Order of the Plain Word, serving aboard as ship's chaplain, in the Order's plain copy of a hunter's armour. The bolt-caster glows before each burst of three. Readers step aside while you hold a lock: strafe, and answer between bursts."})

# ---------------- hazards, anchors, breakables ----------------
## Superheated air (harmless with thermal plating, power "varia").
static func heat(k, c: Vector3, size: Vector3, dps := 5.0) -> Node:
	return ent(k, "hazard", {"pos": k.o + c, "size": size, "kind": "heat", "dps": dps})

## Grapple anchor: lock on (LT) in mid-air within 16 m to swing from it.
static func grapple(k, p: Vector3) -> Node:
	var gp := ent(k, "grapple", {"pos": k.o + p})
	gp.scan_name = "CARGO ANCHOR"
	gp.scan_text = "Magnetic cargo anchor. Lock on in mid-air to latch the grapple line and swing."
	return gp

## A panel that only a bomb ("bomb") or a missile ("missile") breaks; it stays
## broken ("<room>:<key>" in State). c = centre, s = size. null once broken.
static func breakable(k, key: String, need: String, c: Vector3, s: Vector3, name := "", text := "") -> Node:
	var b := ent(k, "breakable", {"key": key, "need": need, "pos": k.o + c, "size": s,
		"color": Color(0.36, 0.4, 0.44) if need == "bomb" else Color(0.5, 0.2, 0.16)})
	if b == null:
		return null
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
