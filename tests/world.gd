extends "res://tests/lib/walk_test.gd"
## The real world (res://world). The room data is sound, every room builds
## alone without an error, and the old test loop plays with the real controls:
## every hatch of the gym loop is shot open and walked through, the passage's
## barrier and the descent's bomb tunnel are taken in ball form, the shaft is
## climbed with full jumps, the tomb's mirrors are shot round until the seal
## opens, the relic is taken, and all of it survives a save and Continue.
## Then the lift to the second area. (What the old tests/doors.gd, ball.gd,
## scan.gd, tomb.gd and systems.gd printed is checked here.)

const DOOR_THICK := 1.0       # rooms may share at most this much of their bounds
const LOOP := ["hall", "passage", "shaft", "chasm", "descent"]

var p: Player
var w: WorldLoader

func run() -> void:
	watch_errors()
	await start({})
	SaveGame.erase()
	data()
	await build_each()
	await tour()
	await tomb_trial()
	await second_area()
	await furnace_swing()
	SaveGame.erase()

# ---------------------------------------------------------------- helpers
func ray(from: Vector3, to: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [p.get_rid()]
	var hit := game.get_viewport().world_3d.direct_space_state.intersect_ray(q)
	return hit.collider if hit else null

## Shoot a door (as a shot would) and wait for it to open.
func open(id: String, kind := "pulse") -> bool:
	if not w.doors.has(id):
		return false
	var d: Node = w.doors[id]
	d.hit(3 if kind == "missile" else 1, kind)
	return await until(func(): return d.is_open, 300)

## Stand somewhere and wait until that makes `room` the current one.
func walk_in(room: String, at: Vector3, yaw := INF) -> bool:
	put(at, yaw)
	return await until(func(): return w.current == room, 60)

## Mesh instances and lights under a room, entities included.
func census(root: Node) -> Dictionary:
	var out := {"mesh": 0, "light": 0, "node": 0}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.node += 1
		if n is MeshInstance3D or n is MultiMeshInstance3D:
			out.mesh += 1
		elif n is Light3D:
			out.light += 1
		for c in n.get_children():
			stack.append(c)
	return out

## How deep two boxes reach into each other: the smallest side of what they share.
static func overlap(a: AABB, b: AABB) -> float:
	if not a.intersects(b):
		return 0.0
	var s := a.intersection(b).size
	return minf(s.x, minf(s.y, s.z))

# ---------------------------------------------------------------- room data
func data() -> void:
	var bad := RoomDB.validate()
	check(bad.is_empty(), "RoomDB.validate() finds nothing wrong " + (str(bad) if not bad.is_empty() else ""))
	var ids: Array = RoomDB.rooms.keys()
	ids.sort()
	check(ids.size() >= 10, "%d rooms: %s" % [ids.size(), str(ids)])
	for id: String in ["hall", "passage", "shaft", "chasm", "descent", "tomb", "lift_b", "vault", "furnace", "arena"]:
		if not RoomDB.has(id):
			check(false, "room '%s' exists" % id)
	check(RoomDB.area("lift_b") == "salt" and RoomDB.area("hall") == "gym", "the loop is area gym, the lift hall area salt")
	check(overlap(AABB(Vector3.ZERO, Vector3.ONE * 4), AABB(Vector3(2, 0, 0), Vector3.ONE * 4)) == 2.0
		and overlap(AABB(Vector3.ZERO, Vector3.ONE * 4), AABB(Vector3(4, 0, 0), Vector3.ONE * 4)) == 0.0, "the overlap check itself measures right")
	# Rooms joined by a door can be in view together, and the loader keeps the
	# hunter in the room they are in until they leave its box: a box that
	# reaches into the next room delays the change of room. Rooms that share
	# no door only get a note (a loose box round a round room is harmless).
	var clash := []
	var apart := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			for a: AABB in RoomDB.meta(ids[i]).bounds:
				for bb: AABB in RoomDB.meta(ids[j]).bounds:
					var deep := overlap(a, bb)
					if deep > DOOR_THICK:
						var line := "%s/%s by %.1f m" % [ids[i], ids[j], deep]
						if ids[j] in RoomDB.neighbours(ids[i]):
							clash.append(line)
						else:
							apart.append(line)
	check(clash.is_empty(), "no two rooms joined by a door have bounds that overlap by more than a door's thickness " + (str(clash) if not clash.is_empty() else ""))
	if not apart.is_empty():
		note("bounds of rooms with no door between them overlap: " + str(apart))
	# The loop's doors, where the first version of the test rooms had them.
	var want := {"D1": ["hall", "passage", Vector3(-23, 0, 12), "x", "beam"], "D2": ["passage", "shaft", Vector3(-47, 0, -20), "z", "beam"],
		"D3": ["shaft", "chasm", Vector3(-41, 21, -28), "x", "beam"], "D4": ["chasm", "descent", Vector3(31, 21, -30), "x", "beam"],
		"D5": ["descent", "hall", Vector3(23, 0, 16), "x", "missile"], "D6": ["hall", "tomb", Vector3(7, 0, 23), "z", "beam"]}
	var wrong := []
	for id: String in want:
		var d: Dictionary = RoomDB.doors.get(id, {})
		var e: Array = want[id]
		if d.is_empty() or d.a != e[0] or d.b != e[1] or d.pos != e[2] or d.axis != e[3] or d.kind != e[4]:
			wrong.append(id)
	check(wrong.is_empty(), "doors D1..D6 are where the old loop had them " + (str(wrong) if not wrong.is_empty() else ""))
	var sp: Dictionary = RoomDB.meta("hall").get("spawn", {})
	check(sp.get("pos") == Vector3(0, 0.1, 14) and sp.get("yaw") == 0.0, "the hall's start point is the old one")
	# Every prop a room hands an entity exists on it.
	var loose := []
	for id: String in ids:
		for s: Dictionary in RoomBuilder.export_spec(id).spawns:
			var n := Ent.make(s.type)
			if n == null:
				loose.append("%s: no type %s" % [id, s.type])
				continue
			for k: String in s.props:
				if not (k in ["pos", "yaw", "yaw_deg", "key"]) and not (k in n):
					loose.append("%s: %s.%s" % [id, s.type, k])
			n.free()
	check(loose.is_empty(), "every prop the rooms give exists on its entity " + (str(loose) if not loose.is_empty() else ""))
	# The art export: every box with its place, size, turn, material name and section; every door.
	var Export: Script = load("res://tools/export_room.gd")
	var short := []
	var boxes := 0
	for id: String in ids:
		var d: Dictionary = JSON.parse_string(JSON.stringify(Export.room_data(id)))
		boxes += d.boxes.size()
		for bx: Dictionary in d.boxes:
			if not (bx.get("pos") is Array and bx.get("size") is Array and bx.get("rot") is Array and bx.get("material", "") != "" and bx.get("section", "") != ""):
				short.append("%s: box %s" % [id, str(bx)])
		for dr: Dictionary in d.doors:
			if not (dr.get("id", "") != "" and dr.get("pos") is Array and dr.get("axis") in ["x", "z"] and dr.get("kind") in ["beam", "missile"]):
				short.append("%s: door %s" % [id, str(dr)])
		if d.doors.size() != RoomDB.doors_of(id).size() or d.room != id:
			short.append("%s: %d doors exported" % [id, d.doors.size()])
	check(short.is_empty() and boxes > 150, "tools/export_room.gd gives every box (%d) and door what the art tools need %s" % [boxes, str(short.slice(0, 3)) if not short.is_empty() else ""])
	var tomb: Dictionary = Export.room_data("tomb")
	var secs := {}
	for bx: Dictionary in tomb.boxes:
		secs[bx.section] = secs.get(bx.section, 0) + 1
	check(secs.size() == 2 and secs.get("trial_hall", 0) > 10 and secs.get("burial_chamber", 0) >= 6, "the tomb's boxes carry their section: %s" % str(secs))
	var ramp: Array = Export.room_data("hall").boxes.filter(func(bx): return bx.rot != [0.0, 0.0, 0.0])
	check(ramp.size() == 1 and ramp[0].rot == [13.0, 0.0, 0.0] and ramp[0].material == "metal" and ramp[0].section == "main", "the hall's ramp is exported with its tilt; rooms without sections are all 'main'")

# ---------------------------------------------------------------- each room alone
func build_each() -> void:
	var ids: Array = RoomDB.rooms.keys()
	ids.sort()
	var rows: Array[String] = []
	for id: String in ids:
		errs.errors.clear()
		await start({"room": id})
		p = game.player
		w = game.world
		await seconds(0.5)
		var c := census(w.room_root(id))
		var ok: bool = w.current == id and w.is_ready(id) and w.is_active(id) and c.mesh > 0
		check(ok and errs.errors.is_empty(), "%s builds alone with no errors %s" % [id, str(errs.errors.slice(0, 4)) if not errs.errors.is_empty() else ""])
		check(p.is_on_floor() and RoomDB.in_room(id, p.global_position + Vector3(0, 0.5, 0)), "%s: its start point stands on a floor inside it" % id)
		rows.append("%-8s | %6.1f ms | %3d meshes | %2d lights | %4d nodes" % [id, w.build_ms.get(id, 0.0), c.mesh, c.light, c.node])
	note("room     |  build    | mesh instances | lights (entities included)")
	for r in rows:
		note(r)

# ---------------------------------------------------------------- the gym loop
## The tour is about rooms, doors and the ball, not about fighting: a drone's
## knock or a dive must not end it, so energy is topped up between legs.
func top_up() -> void:
	p.energy = p.max_energy

## Shoot a hatch open with real shots, then walk through it to `to`.
func through(id: String, to: Vector3, room: String) -> bool:
	top_up()
	if not await shoot_door(id):
		return false
	await walk_to(to, 0.6)
	return w.current == room

func said(text: String) -> bool:
	return game.hud.msg.to_lower().contains(text)

func tour() -> void:
	await start({})
	p = game.player
	w = game.world
	watch_errors()
	await seconds(0.4)
	check(w.current == "hall" and p.is_on_floor() and p.global_position.distance_to(Vector3(0, 0, 14)) < 0.5, "the test hub starts in the hall, on its floor")
	check(await until(func(): return w.is_ready("passage") and w.is_ready("tomb") and w.is_ready("descent") and w.is_ready("vault"), 600),
		"the hall's four neighbours build in the background " + loaded())
	check(not w.is_active("passage") and not w.rooms.has("shaft"), "hidden until a door opens; the shaft (two doors away) is not loaded")
	for id: String in ["D1", "D5", "D6", "D7"]:
		if not w.doors.has(id):
			check(false, "door %s exists" % id)
	# Hall -> West Passage: on foot round the ramp to the west hatch.
	check(await walk_to(Vector3(-1, 0, 7.5)) and await walk_to(Vector3(-10, 0, 7.5)) and await walk_to(Vector3(-17, 0, 12)), "walking from the start point to the west hatch")
	top_up()
	check(await shoot_door("D1"), "D1 opens to a shot")
	check(w.is_active("passage"), "the passage is shown")
	await walk_to(Vector3(-27, 0, 12))
	check(w.current == "passage", "walking through the hatch makes it the current room")
	check(await walk_to(Vector3(-33.5, 0, 12), 0.5, 600, 0.1), "the low step is taken with a tap of B")
	await seconds(2.4)
	check(not w.doors["D1"].is_open and w.rooms.has("hall") and not w.is_active("hall"), "D1 shuts behind you; the hall is kept, hidden")
	# The barrier: only the ball fits under it, and there it cannot stand up.
	await tap("morph")
	check(p.morphed, "Y: ball form")
	check(await roll_to(Vector3(-36, 0, 12)), "the ball rolls under the barrier")
	await tap("morph")
	await frames(3)
	check(p.morphed and said("no room"), "in the crawlspace the ball cannot stand up")
	check(await roll_to(Vector3(-39, 0, 12)), "it rolls out the far side")
	await tap("morph")
	await frames(3)
	check(not p.morphed, "and stands up there")
	top_up()
	check(await walk_to(Vector3(-47, 0, 11.5)) and await walk_to(Vector3(-47, 0, -9), 0.5, 900, 0.5), "round the bend and over the tall step with a full jump")
	check(await until(func(): return w.is_ready("shaft"), 300), "the shaft is ready behind D2")
	# -> Shaft.
	await walk_to(Vector3(-47, 0, -14.5))
	check(await through("D2", Vector3(-47, 0, -26), "shaft"), "D2 opens; walking through leads into the shaft")     # more than 5 m past the hatch, so it shuts
	await seconds(2.4)
	check(not w.rooms.has("hall") and not w.rooms.has("tomb"), "the hall and the tomb (two doors back) are freed " + loaded())
	check(not w.doors.has("D6") and w.doors.has("D2"), "and so is a door with no loaded room beside it")
	# Up the spiral of ledges with full jumps, to the exit ledge at the top.
	var climbed := 0
	for l: Vector3 in [Vector3(-50.5, 2.6, -22), Vector3(-50.5, 5.2, -26), Vector3(-50.5, 7.8, -30), Vector3(-46.5, 10.4, -30),
			Vector3(-43, 13.0, -30), Vector3(-43, 15.6, -24.5), Vector3(-47, 18.2, -22.5), Vector3(-43, 21.0, -27)]:
		top_up()
		if not await jump_to(l, 1.5):
			note("jump to %s ended at %s" % [str(l), str(p.global_position.snapped(Vector3.ONE * 0.1))])
			break
		climbed += 1
	if not check(climbed == 8, "the shaft is climbed with eight full jumps (%d made)" % climbed):
		put(Vector3(-43, 21.2, -27), -PI / 2)
		await seconds(0.3)
	check(p.is_on_floor() and absf(p.global_position.y - 21.0) < 0.2, "the shaft's exit ledge is where it was")
	check(State.is_taken("shaft:ledge"), "the missile expansion on the fourth ledge was picked up on the way")
	# -> Chasm.
	await walk_to(Vector3(-43, 21, -28), 0.3)
	check(await through("D3", Vector3(-37, 21, -28), "chasm"), "D3 opens; in the chasm")
	var entry: Vector3 = game.check.pos
	# A hatch stays open while you stand within 5 m of it: walk to the far corner of the ledge.
	await walk_to(Vector3(-36, 21, -33.5))
	await seconds(2.4)
	check(not w.doors["D3"].is_open, "D3 shuts once you are 5 m away")
	check(not w.rooms.has("passage"), "the passage is freed " + loaded())
	# The pit returns you to where you came in.
	put(Vector3(-5, 16, -30))
	await seconds(1.0)
	check(w.current == "chasm" and p.global_position.distance_to(entry) < 1.5 and p.global_position.x > -41.0, "falling into the pit puts you back where you came in, on the chasm's side of the hatch")
	await seconds(0.5)
	check(p.is_on_floor() and w.current == "chasm", "standing")
	# The platforms wait for the relay.
	var movers := ents("chasm", "mover")
	var panel: Node3D = ents("chasm", "panel")[0] if ents("chasm", "panel").size() == 1 else null
	check(movers.size() == 2 and panel != null, "the chasm has its two platforms and one relay")
	var side: Node3D = movers[0] if movers[0].a.y == movers[0].b.y else movers[1]
	var x0 := side.global_position.x
	await seconds(1.0)
	check(not side.powered and not movers[0].powered and not movers[1].powered and side.global_position.x == x0, "before the relay is scanned the platforms are dark and still")
	put(Vector3(-37, 21.1, -31), 0.0)
	await frames(3)
	await tap("visor_scan")
	press("lock")
	check(await until(func(): return game.scan_open, int((T.scan_time + 1.0) * 60)), "holding LT on the relay in the scan visor completes a scan")
	check(game.hud.scan_title == "POWER RELAY" and panel.used and State.is_taken("chasm:power"), "it was the relay, and it switched on")
	release("lock")
	await frames(3)
	await tap("visor_combat")
	check(side.powered and movers[0].powered and movers[1].powered, "both platforms have power")
	put(side.global_position + Vector3(0, 0.7, 0))
	await frames(6)
	var px := p.global_position.x
	x0 = side.global_position.x
	await seconds(2.0)
	var moved := side.global_position.x - x0
	check(absf(moved) > 2.0, "the platform moves (%.1f m in 2 s)" % moved)
	check(p.is_on_floor() and absf((p.global_position.x - px) - moved) < 0.5, "and carries the player (%.1f m)" % (p.global_position.x - px))
	# -> Descent.
	put(Vector3(25, 21.2, -30), -PI / 2)
	await frames(5)
	check(await through("D4", Vector3(37, 21, -30), "descent"), "D4 opens; in the descent")
	for e: Node in w.enemies_in("descent"):
		e.queue_free()                 # the ball rules below are measured in peace
	top_up()
	check(await walk_to(Vector3(38, 0, 3), 0.6, 1500) and await until(func(): return p.is_on_floor(), 60) and p.global_position.y < 0.3, "down the three terraces on foot")
	# The 1 m block under the tunnel: a bomb jump takes the ball up it.
	await turn_to(Vector3(38, 0, 9))
	await tap("morph")
	await roll_to(Vector3(38, 0, 5.4), 0.25)
	await frames(20)
	var y0 := p.global_position.y
	var top := y0
	await tap("fire")
	check(get_tree().get_nodes_in_group("bombs").size() == 1, "A in ball form lays a bomb")
	for i in 170:
		roll_step(Vector3(38, 0, 9))
		top = maxf(top, p.global_position.y)
		await get_tree().physics_frame
	stick(0, 0)
	near(top - y0, T.bomb_jump_v * T.bomb_jump_v / (2.0 * T.ball_gravity), 0.25, "a bomb under the ball throws it up (bomb_jump_v squared over 2 g)")
	check(p.is_on_floor() and absf(p.global_position.y - 1.0) < 0.1 and p.global_position.z > 6.0, "which is just enough to get onto the 1 m block (y %.2f, z %.2f)" % [p.global_position.y, p.global_position.z])
	if p.global_position.y < 0.9:
		put(Vector3(38, 1.05, 8))
		await frames(10)
	# The tunnel is sealed by a bomb block.
	check(ents("descent", "breakable").size() == 1, "the tunnel is sealed by a bomb block")
	await roll_to(Vector3(38, 1, 9.45), 0.2)
	await tap("fire")
	await seconds(1.7)
	check(ents("descent", "breakable").is_empty() and State.is_taken("descent:tunnel_block"), "a ball bomb laid against it breaks it")
	check(await roll_to(Vector3(38, 1, 10.5), 0.3), "the ball rolls into the tunnel")
	await tap("morph")
	await frames(3)
	check(p.morphed and said("no room"), "in the tunnel the ball cannot stand up")
	await roll_to(Vector3(38, 0, 13.5), 0.5)
	await until(func(): return p.is_on_floor(), 120)
	await tap("morph")
	await frames(3)
	check(not p.morphed and p.is_on_floor() and w.current == "descent" and p.global_position.z > 11.5, "out the far side it stands up: still the descent")
	# The orange door.
	top_up()
	check(await walk_to(Vector3(28.5, 0, 16)), "along the corridor to the orange hatch")
	check(await until(func(): return w.is_ready("hall"), 600), "the hall is ready again behind D5")
	var d5: Node = w.doors["D5"]
	check(d5.kind == "missile", "D5 is the orange door")
	aim(d5.aim_pos())
	await frames(3)
	await tap("fire")
	await seconds(0.5)
	d5.hit(4, "ember")
	await frames(5)
	check(not d5.is_open and not d5.pending, "it refuses beams")
	var m0: int = p.missiles
	check(await through("D5", Vector3(16, 0, 16), "hall"), "and opens to a missile; back in the hall")
	check(p.missiles < m0, "the missile was spent")
	check(game.hud.msg == "LANDING HALL", "the HUD names the room you walk into")
	await seconds(2.4)
	check(not w.doors["D5"].is_open and not w.rooms.has("chasm") and not w.rooms.has("shaft"), "D5 shuts; the far side of the loop is freed " + loaded())
	var seen := LOOP.filter(func(id): return State.visited.has(id))
	check(seen.size() == LOOP.size() and State.map_boxes.size() > 60, "all five rooms are on the map (%d boxes)" % State.map_boxes.size())
	check(errs.script_errors == 0, "no script error on the way round " + (str(errs.errors.slice(0, 4)) if errs.script_errors > 0 else ""))

# ---------------------------------------------------------------- the sunlight trial
func tomb_trial() -> void:
	top_up()
	check(await walk_to(Vector3(7, 0, 17)), "across the hall to the south hatch")
	check(await through("D6", Vector3(7, 0, 30), "tomb"), "D6 opens; in the Martyr's Tomb")
	await seconds(0.5)
	var mirrors := ents("tomb", "mirror")
	var seals := ents("tomb", "seal")
	var suns := ents("tomb", "sunbeam")
	if not check(mirrors.size() == 3 and seals.size() == 1 and suns.size() == 1, "the tomb has three mirrors, a seal and a sunbeam"):
		return
	var seal: Node3D = seals[0]
	var sun: Node3D = suns[0]
	var shells := w.room_root("tomb").get_children().filter(func(n): return n is MeshInstance3D and str(n.name).begins_with("Shell_")).map(func(n): return str(n.name))
	check(shells.has("Shell_trial_hall_sandstone") and shells.has("Shell_burial_chamber_sandstone") and not shells.has("Shell_sandstone"), "each section of the tomb is its own mesh per material %s" % str(shells))
	var y0 := seal.position.y
	check(sun.points.size() == 2 and sun.points[1].distance_to(Vector3(2, 1.6, 39)) < 0.8, "the light comes in by the slit and dies on the back of the first mirror")
	check(not seal.opened and ray(Vector3(13, 1.6, 42), Vector3(13, 1.6, 47)) == seal, "the seal shuts the burial chamber")
	check(ents("tomb", "pickup").size() == 1 and not State.flag("relic_1"), "the relic waits behind it")
	# From the middle of the trial hall, shoot the mirrors round to steps 5 / 1 / 7.
	await walk_to(Vector3(7, 0, 34))
	var need := [5, 1, 7]
	var fired := 0
	for i in 3:
		var m: Node3D = mirrors[i]
		for k in 10:
			if m.step == need[i]:
				break
			var was: int = m.step
			aim(m.aim_pos())
			await frames(2)
			await tap("fire")
			fired += 1
			await until(func(): return m.step != was, 40)
			if fired == 1:
				check(m.step == 2, "a shot turns a mirror an eighth of a turn (step %d)" % m.step)
	check(mirrors[0].step == 5 and mirrors[1].step == 1 and mirrors[2].step == 7 and fired == 10, "ten shots turn the mirrors to steps 5 / 1 / 7 (%d fired)" % fired)
	await seconds(1.4)
	check(sun.points.size() == 5 and sun.points[4].distance_to(seal.aim_pos()) < 0.3, "the beam now runs mirror to mirror to the seal (%d points)" % sun.points.size())
	check(await until(func(): return seal.opened, 300), "the seal warms and opens")
	check(State.is_taken("tomb:seal"), "that is remembered")
	await seconds(4.2)
	check(seal.position.y < y0 - 4.0 and ray(Vector3(13, 1.6, 42), Vector3(13, 1.6, 47)) == null, "the slab has sunk out of the way")
	# On foot through the opened seal, round the sarcophagus, up to the relic.
	check(await walk_to(Vector3(13, 0, 41)) and await walk_to(Vector3(13, 0, 48)) and w.current == "tomb" and p.is_on_floor(), "the burial chamber is part of the tomb, and you can walk in")
	var m0: int = p.max_missiles
	await walk_to(Vector3(15, 0, 50))
	await walk_to(Vector3(15, 0, 53.6))
	await walk_to(Vector3(12, 0, 53.6), 0.4)
	await walk_to(Vector3(12, 1.2, 55.3), 0.4, 240, 0.25)
	check(await until(func(): return State.flag("relic_1"), 60) and State.is_taken("tomb:relic") and ents("tomb", "pickup").is_empty(), "taking the relic sets flag relic_1")
	check(game.hud.msg == "MARTYR'S RELIC RECOVERED" and p.max_missiles == m0, "and says so (it is not a missile expansion)")
	var shrine := w.room_root("tomb").get_node_or_null("Shrine")
	check(shrine != null and shrine.get_child_count() == 5 and shrine.get_script() == null, "the sarcophagus, icons and incense are plain dressing")
	check(errs.script_errors == 0, "no script error in the trial " + (str(errs.errors.slice(0, 4)) if errs.script_errors > 0 else ""))
	# Save, quit, Continue: the solved trial is still solved.
	await until(func(): return p.is_on_floor(), 120)
	var at := p.global_position
	check(game.save_game(), "the game saves in the burial chamber")
	await start({"load": true})
	p = game.player
	w = game.world
	await seconds(0.6)
	check(w.current == "tomb" and p.global_position.distance_to(at) < 1.0, "Continue starts where it was saved (%s, %s from %s)" % [w.current, str(p.global_position.snapped(Vector3.ONE * 0.1)), str(at.snapped(Vector3.ONE * 0.1))])
	check(State.flag("relic_1") and State.is_taken("tomb:relic") and State.is_taken("tomb:seal") and State.is_taken("descent:tunnel_block") and State.is_taken("chasm:power"),
		"the save remembers the relic, the seal, the bomb block and the relay")
	seal = ents("tomb", "seal")[0] if ents("tomb", "seal").size() == 1 else null
	check(seal != null and seal.opened and seal.position.y < y0 - 4.0 and ray(Vector3(13, 1.6, 42), Vector3(13, 1.6, 47)) == null, "the seal is open in the loaded game")
	check(ents("tomb", "pickup").is_empty(), "and the relic is gone from its plinth")
	check(LOOP.all(func(id): return State.visited.has(id)) and State.visited.has("tomb"), "the map still has all six rooms")
	# Leave far enough for the tomb to be freed, and come back.
	put(Vector3(7, 0.2, 26), 0.0)
	check(await open("D6"), "D6 opens from inside")
	check(await walk_in("hall", Vector3(7, 0.2, 15)), "back in the hall")
	put(Vector3(-20, 0.1, 12), PI / 2)
	check(await open("D1"), "D1 again")
	check(await walk_in("passage", Vector3(-40, 0.2, 12)), "into the passage")
	put(Vector3(-47, 0.2, -16), 0.0)
	check(await open("D2"), "D2 again")
	check(await walk_in("shaft", Vector3(-47, 0.2, -26)), "into the shaft")
	await seconds(2.4)
	check(not w.rooms.has("tomb"), "the tomb is freed " + loaded())
	put(Vector3(-47, 0.2, -23), PI)
	check(await open("D2"), "D2 back")
	check(await walk_in("passage", Vector3(-47, 0.2, -16)), "passage")
	put(Vector3(-26, 0.2, 12), -PI / 2)
	check(await open("D1"), "D1 back")
	check(await walk_in("hall", Vector3(-20, 0.2, 12)), "hall")
	put(Vector3(7, 0.2, 19), PI)
	check(await open("D6"), "D6 back")
	check(await walk_in("tomb", Vector3(7, 0.2, 27)), "in the tomb again, built afresh")
	await seconds(0.5)
	var again: Node3D = ents("tomb", "seal")[0]
	check(again != seal and again.opened and again.position.y < y0 - 4.0, "the seal is still open")
	check(ents("tomb", "pickup").is_empty() and State.flag("relic_1"), "the relic is still taken")
	check(ents("tomb", "mirror")[0].step == 1, "while the mirrors are back where they started")
	put(Vector3(7, 0.2, 26), 0.0)
	await open("D6")
	await walk_in("hall", Vector3(7, 0.2, 15))
	await seconds(2.4)

# ---------------------------------------------------------------- the lift to the second area
func second_area() -> void:
	check(w.current == "hall" and ents("hall", "elevator").size() == 1 and ents("hall", "savepoint").size() == 1, "the hall has its lift and its save station")
	put(Vector3(-17, 0.2, -2))
	check(await until(func(): return w.current == "lift_b", 400), "standing on the hall's lift travels to the West Lift")
	await seconds(1.5)
	check(p.is_on_floor() and p.global_position.distance_to(Vector3(0, 0, 496)) < 0.6 and not w.rooms.has("hall"), "you arrive beside its pad; the gym is dropped " + loaded())
	var gates := ents("lift_b", "gate")
	check(gates.size() == 1 and gates[0].flag == "relic_1" and gates[0].is_open, "the relic's gate is open, because relic_1 is set")
	State.set_flag("relic_1", false)
	await frames(3)
	check(gates[0].is_closed(), "and shut without the flag")
	State.set_flag("relic_1")
	put(Vector3(6, 0.2, 506))
	await seconds(0.3)
	check(SaveGame.exists() and game.hud.msg.begins_with("ENERGY AND MISSILES RESTORED"), "its save station saves")
	put(Vector3(0, 0.2, 500))
	check(await until(func(): return w.current == "hall", 400), "its lift goes back to the hall")
	await seconds(1.5)
	check(p.is_on_floor() and p.global_position.distance_to(Vector3(-17, 0, 1.5)) < 0.6, "beside the hall's pad")

# ---------------------------------------------------------------- the grapple swing in a real room
## Furnace Walk: over the 9 m pit of molten rock on the grapple point, the way
## a player does it since v31: walk to the edge, hold LT, let go at the far
## end. No jump [TOM, playtest v29].
func furnace_swing() -> void:
	await start({"room": "furnace", "pos": Vector3(-40.5, 0.1, 5.0), "yaw": 0.0})
	p = game.player
	w = game.world
	await seconds(0.5)
	p.energy = p.max_energy
	check(await walk_to(Vector3(-40.5, 0, -3.2), 0.4), "walk to the edge of the pit")
	var gp: Node3D = get_tree().get_nodes_in_group("grapple_points")[0]
	check(p.is_on_floor() and p.hovered() == gp, "at the edge the point over the pit is the lock candidate")
	press("lock")
	await frames(4)
	check(p.grappling, "LT: the line latches, standing")
	var low := 99.0
	var ok := await until(func():
		low = minf(low, p.global_position.y)
		return p.grapple_swing() > 0.85 or not p.grappling, 240)
	check(ok and p.grappling and p.global_position.z < -12.5, "the swing carries over the pit to its far side (z %.1f, far edge at -13)" % p.global_position.z)
	check(low > -1.2, "clear of the molten rock all the way (feet %.1f m at the lowest, rock at -1.5)" % low)
	release("lock")
	check(await until(func(): return p.is_on_floor(), 300), "let go: down")
	check(p.global_position.z < -13.2 and absf(p.global_position.y) < 0.3, "on the far landing (z %.1f)" % p.global_position.z)
	check(not p.dead and p.energy > p.max_energy - 20, "and not burned (%d energy)" % p.energy)
	release_all()

