extends TestBase
## The real world (res://world). The room data is sound, every room builds
## alone without an error, and the old test loop still plays the way the old
## tests/doors.gd, tests/scan.gd, tests/tomb.gd and tests/systems.gd walked it:
## through every door of the gym loop, the chasm's pit and platforms, the
## orange door, the tomb's sunlight trial, the lift to the second area.
## The proving rooms have their own test (tests/proving.gd).

const DOOR_THICK := 1.0       # rooms may share at most this much of their bounds
const LOOP := ["hall", "passage", "shaft", "chasm", "descent"]

## Collects engine and script errors while rooms are built.
class ErrLog extends Logger:
	var errors: Array[String] = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s: %s %s" % [file.get_file(), line, function, code, rationale])

var p: Player
var w: WorldLoader
var errs := ErrLog.new()

func run() -> void:
	OS.add_logger(errs)
	await start({})
	SaveGame.erase()
	data()
	await build_each()
	await tour()
	await tomb_trial()
	await second_area()
	OS.remove_logger(errs)
	SaveGame.erase()

# ---------------------------------------------------------------- helpers
func ents(room: String, type: String) -> Array:
	var scr := Ent.script_of(type)
	var out := []
	var root := w.room_root(room)
	if root:
		for c in root.get_children():
			if c.get_script() == scr and not c.is_queued_for_deletion():
				out.append(c)
	return out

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

func loaded() -> String:
	var ids := w.rooms.keys()
	ids.sort()
	return str(ids)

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
	var clash := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			for a: AABB in RoomDB.meta(ids[i]).bounds:
				for bb: AABB in RoomDB.meta(ids[j]).bounds:
					var deep := overlap(a, bb)
					if deep > DOOR_THICK:
						clash.append("%s/%s by %.1f m" % [ids[i], ids[j], deep])
	check(clash.is_empty(), "no two rooms' bounds overlap by more than a door's thickness " + (str(clash) if not clash.is_empty() else ""))
	# The old loop's doors, as scripts/rooms3d.gd had them.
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
func tour() -> void:
	await start({})
	p = game.player
	w = game.world
	await seconds(0.4)
	check(w.current == "hall" and p.is_on_floor() and p.global_position.distance_to(Vector3(0, 0, 14)) < 0.5, "the test hub starts in the hall, on its floor")
	check(await until(func(): return w.is_ready("passage") and w.is_ready("tomb") and w.is_ready("descent") and w.is_ready("vault"), 600),
		"the hall's four neighbours build in the background " + loaded())
	check(not w.is_active("passage") and not w.rooms.has("shaft"), "hidden until a door opens; the shaft (two doors away) is not loaded")
	for id: String in ["D1", "D5", "D6", "D7"]:
		if not w.doors.has(id):
			check(false, "door %s exists" % id)
	# Hall -> West Passage.
	put(Vector3(-20, 0.1, 12), PI / 2)
	check(await open("D1"), "D1 opens to a shot")
	check(w.is_active("passage"), "the passage is shown")
	check(await walk_in("passage", Vector3(-40, 0.2, 12)), "walking in makes it the current room")
	await seconds(2.4)
	check(not w.doors["D1"].is_open and w.rooms.has("hall") and not w.is_active("hall"), "D1 shuts behind you; the hall is kept, hidden")
	check(await until(func(): return w.is_ready("shaft"), 300), "the shaft is ready behind D2")
	# -> Shaft.
	put(Vector3(-47, 0.2, -16), 0.0)
	check(await open("D2"), "D2 opens")
	check(await walk_in("shaft", Vector3(-47, 0.2, -26)), "in the shaft")
	await seconds(2.4)
	check(not w.rooms.has("hall") and not w.rooms.has("tomb"), "the hall and the tomb (two doors back) are freed " + loaded())
	check(not w.doors.has("D6") and w.doors.has("D2"), "and so is a door with no loaded room beside it")
	# -> Chasm, by the exit ledge at the top.
	put(Vector3(-43, 21.2, -28), -PI / 2)
	await seconds(0.3)
	check(p.is_on_floor(), "the shaft's exit ledge is where it was")
	check(await open("D3"), "D3 opens")
	check(await walk_in("chasm", Vector3(-38, 21.2, -30)), "in the chasm")
	# A hatch stays open while you stand within 5 m of it: step to the far corner of the ledge.
	put(Vector3(-36, 21.2, -34))
	await seconds(2.4)
	check(not w.doors["D3"].is_open, "D3 shuts once you are 5 m away")
	check(not w.rooms.has("passage"), "the passage is freed " + loaded())
	# The pit returns you to where you came in.
	put(Vector3(-5, 16, -30))
	await seconds(1.0)
	check(w.current == "chasm" and p.global_position.distance_to(Vector3(-38, 21.2, -30)) < 1.5, "falling into the pit puts you back at the chasm's entry")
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
	put(Vector3(27, 21.2, -30), -PI / 2)
	check(await open("D4"), "D4 opens")
	check(await walk_in("descent", Vector3(38, 21.2, -32)), "in the descent")
	put(Vector3(38, 0.2, 15))
	await seconds(0.4)
	check(p.is_on_floor() and w.current == "descent", "the far side of the bomb tunnel is the same room")
	# The orange door.
	put(Vector3(26, 0.2, 16), PI / 2)
	await seconds(2.0)
	check(await until(func(): return w.is_ready("hall"), 600), "the hall is ready again behind D5")
	var d5: Node = w.doors["D5"]
	check(d5.kind == "missile", "D5 is the orange door")
	d5.hit(1, "pulse")
	d5.hit(4, "ember")
	await frames(5)
	check(not d5.is_open and not d5.pending, "it refuses beams")
	check(await open("D5", "missile"), "and opens to a missile")
	check(await walk_in("hall", Vector3(15, 0.2, 16)), "back in the hall")
	await seconds(2.4)
	check(not w.rooms.has("chasm") and not w.rooms.has("shaft"), "the far side of the loop is freed " + loaded())
	var seen := LOOP.filter(func(id): return State.visited.has(id))
	check(seen.size() == LOOP.size() and State.map_boxes.size() > 60, "all five rooms are on the map (%d boxes)" % State.map_boxes.size())
	check(game.hud.msg == "LANDING HALL", "the HUD names the room you walk into")

# ---------------------------------------------------------------- the sunlight trial
func tomb_trial() -> void:
	put(Vector3(7, 0.2, 19), PI)
	check(await open("D6"), "D6 opens")
	check(await walk_in("tomb", Vector3(7, 0.2, 27)), "in the Martyr's Tomb")
	await seconds(0.5)
	var mirrors := ents("tomb", "mirror")
	var seals := ents("tomb", "seal")
	var suns := ents("tomb", "sunbeam")
	if not check(mirrors.size() == 3 and seals.size() == 1 and suns.size() == 1, "the tomb has three mirrors, a seal and a sunbeam"):
		return
	var seal: Node3D = seals[0]
	var sun: Node3D = suns[0]
	var y0 := seal.position.y
	check(sun.points.size() == 2 and sun.points[1].distance_to(Vector3(2, 1.6, 39)) < 0.8, "the light comes in by the slit and dies on the back of the first mirror")
	check(not seal.opened and ray(Vector3(13, 1.6, 42), Vector3(13, 1.6, 47)) == seal, "the seal shuts the burial chamber")
	check(ents("tomb", "pickup").size() == 1 and not State.flag("relic_1"), "the relic waits behind it")
	# One real shot turns the first mirror; the rest are turned as shots would.
	put(Vector3(2, 0.1, 43), 0.0)
	await frames(4)
	await tap("fire")
	await seconds(0.4)
	check(mirrors[0].step == 2, "a shot turns a mirror an eighth of a turn (step %d)" % mirrors[0].step)
	put(Vector3(7, 0.1, 34), 0.0)
	var need := [5, 1, 7]
	for i in 3:
		while mirrors[i].step != need[i]:
			mirrors[i].hit(1, "pulse")
	await seconds(1.4)
	check(sun.points.size() == 5 and sun.points[4].distance_to(seal.aim_pos()) < 0.3, "at steps 5 / 1 / 7 the beam runs mirror to mirror to the seal (%d points)" % sun.points.size())
	check(await until(func(): return seal.opened, 300), "the seal warms and opens")
	check(State.is_taken("tomb:seal"), "that is remembered")
	await seconds(4.2)
	check(seal.position.y < y0 - 4.0 and ray(Vector3(13, 1.6, 42), Vector3(13, 1.6, 47)) == null, "the slab has sunk out of the way")
	put(Vector3(13, 0.2, 47))
	await seconds(0.3)
	check(w.current == "tomb" and p.is_on_floor(), "the burial chamber is part of the tomb")
	var m0: int = p.max_missiles
	put(Vector3(12, 1.3, 55.3))
	await seconds(0.3)
	check(State.flag("relic_1") and State.is_taken("tomb:relic") and ents("tomb", "pickup").is_empty(), "taking the relic sets flag relic_1")
	check(game.hud.msg == "MARTYR'S RELIC RECOVERED" and p.max_missiles == m0, "and says so (it is not a missile expansion)")
	var shrine := w.room_root("tomb").get_node_or_null("Shrine")
	check(shrine != null and shrine.get_child_count() == 5 and shrine.get_script() == null, "the sarcophagus, icons and incense are plain dressing")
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
