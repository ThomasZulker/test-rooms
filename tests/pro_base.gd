extends Node
## Base for the prologue's tests: starts the real game in one room, drives the
## player with real input and physics, and counts failed checks.
##   extends "res://tests/pro_base.gd"
##   func _ready() -> void:
##       await start("lv_nave")                      # or start("lv_bay", {"lv_escape": true})
##       put(P.SHIP + Vector3(0, 0.1, -3), PI)       # world position, yaw (0 = facing -z)
##       check(await walk_to(P.SHIP + Vector3(0, 0, -20)), "can walk up the aisle")
##       finish()
## Run: godot --headless --path . res://tests/pro_<name>.tscn
## Prints "PASS <name>" or "FAIL <name> (n)" and quits. A .tscn is three lines:
##   [gd_scene format=3]
##   [ext_resource type="Script" path="res://tests/pro_<name>.gd" id="1"]
##   [node name="T" type="Node"]  +  script = ExtResource("1")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jump", "fire", "missile", "morph", "lock", "free_aim", "visor_scan", "visor_combat"]

var g: Node            # the game (room3d.gd)
var pl: Node           # the player
var fails := 0
var checks := 0
var max_frames := 20000
var wall_limit := 420.0     # seconds: a test that breaks before finish() still ends
var boot_extra := {}        # merged into Game.boot by start()
var start_at := Vector3.INF # where start() puts the player (world); default: the middle of the room's box

## Start the game in a room. flags: story flags already set. No director runs:
## the player has every power (set pl.powers yourself to test without one).
func start(room_id: String, flags := {}) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if g == null:
		get_tree().create_timer(wall_limit, true, false, true).timeout.connect(func():
			print("FAIL  watchdog: the test did not finish in %d s (a script error stops a test dead)" % int(wall_limit))
			fails += 1
			finish())
	Controls.using_pad = true
	ArtDress.enabled = false
	SaveGame.path = "user://test_save.json"      # never touch the real save
	if g:
		g.queue_free()
		await frames(3)
	RoomDB.roots.assign(["res://world"])
	RoomDB.rescan()
	var box: AABB = P.info(room_id).space[0] if P.has(room_id) else AABB()
	var first: Vector3 = start_at if start_at != Vector3.INF else box.get_center()
	Game.boot = {"room": room_id, "pos": first}
	Game.boot.merge(boot_extra, true)            # e.g. {"director": ..., "powers": ...}: the test plays with the story running
	g = load("res://game.tscn").instantiate()
	add_child(g)
	pl = g.player
	var any := false
	for f in flags:
		if flags[f]:
			State.flags[f] = true
			any = true
	if any:
		g.world.start(room_id)                   # build it again, now in that state
	put(first)
	await frames(3)

## The root node of a loaded room (null if it is not loaded).
func room(room_id: String) -> Node3D:
	return g.world.room_root(room_id)

func door(id: String) -> Node:
	return g.world.doors.get(id)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		max_frames -= 1
		if max_frames <= 0:
			print("TIMEOUT")
			fails += 1
			finish()

func secs(t: float) -> void:
	await frames(int(t * 60.0))

## Teleport (world position). yaw 0 faces -z, PI faces +z, PI/2 faces -x.
func put(p: Vector3, yaw := INF) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	pl.spawn = p
	g.check = {"room": g.world.current, "pos": p, "yaw": pl.yaw}
	if yaw != INF:
		pl.yaw = yaw
		pl.pitch = 0.0

func face(p: Vector3) -> void:
	var d: Vector3 = p - pl.global_position
	pl.yaw = atan2(-d.x, -d.z)

func press(a: String) -> void:
	Input.action_press(a)

func release(a: String) -> void:
	Input.action_release(a)

func release_all() -> void:
	for a in ACTIONS:
		Input.action_release(a)

func tap(a: String, hold_frames := 3) -> void:
	Input.action_press(a)
	await frames(hold_frames)
	Input.action_release(a)
	await frames(2)

## Walk (real physics) straight at a world point until within r of it in the
## horizontal plane. Returns false if it takes longer than `timeout` seconds
## (blocked, fell, pushed away). jump_at: press jump whenever blocked.
func walk_to(p: Vector3, r := 0.6, timeout := 12.0, hop := false) -> bool:
	var n := int(timeout * 60.0)
	var last: Vector3 = pl.global_position
	var stuck := 0
	while n > 0:
		n -= 1
		var d: Vector3 = p - pl.global_position
		if Vector2(d.x, d.z).length() < r:
			release("move_forward")
			release("jump")
			await frames(2)
			return true
		face(p)
		press("move_forward")
		await frames(1)
		if hop:
			if pl.global_position.distance_to(last) < 0.02:
				stuck += 1
			else:
				stuck = 0
			if stuck > 6:
				press("jump")
			elif stuck == 0 and pl.is_on_floor():
				release("jump")
		last = pl.global_position
	release("move_forward")
	release("jump")
	return false

## Walk through a list of world points in turn (see walk_to).
func walk_path(pts: Array, r := 0.6, timeout := 12.0, hop := false) -> bool:
	for p: Vector3 in pts:
		if not await walk_to(p, r, timeout, hop):
			print("    (stopped at %s on the way to %s)" % [str(pl.global_position), str(p)])
			return false
	return true

## Running jump toward a world point: walk, press jump for hold_s, keep walking until landed.
func jump_toward(p: Vector3, hold_s := 0.3, run_s := 0.25) -> void:
	face(p)
	press("move_forward")
	await secs(run_s)
	press("jump")
	await secs(hold_s)
	release("jump")
	var n := 240
	while n > 0 and not pl.is_on_floor():
		n -= 1
		face(p)
		await frames(1)
	release("move_forward")
	await frames(2)

## A grapple swing with real input, the way a player does it: run from `from`
## at `far` (the middle of the far edge, world), jump where the floor ends,
## lock on (LT) in the air, hold until `past` metres beyond the far edge and
## still moving that way, let go, land. Returns {latched, fell, pos, t}.
## lock_at < 0: LT is held from the start, on the ground, before walking.
## jump false: no jump at all, the player just walks off the end.
func swing(from: Vector3, far: Vector3, past := 1.0, timeout := 9.0, lock_at := 0.1, jump := true) -> Dictionary:
	put(from)
	face(far)
	await frames(12)
	var dirh: Vector3 = far - from
	dirh.y = 0.0
	dirh = dirh.normalized()
	if lock_at < 0.0:
		press("lock")
		await frames(12)
	press("move_forward")
	var n := 300
	while n > 0 and floor_y(pl.global_position + dirh * 0.5 + Vector3(0, 0.5, 0)) > pl.global_position.y - 1.0:
		n -= 1
		if lock_at >= 0.0:
			face(far)
		await frames(1)
	if jump:
		press("jump")
	var t := 0.0
	var latched := false
	var let_go := false
	var fell := false
	var last: Vector3 = pl.global_position
	while t < timeout:
		await frames(1)
		t += 1.0 / 60.0
		if t >= 0.3:
			release("jump")
		if t >= lock_at and not let_go:
			press("lock")
		if pl.grappling:
			latched = true
		var p: Vector3 = pl.global_position
		if p.distance_to(last) > 4.0:          # put back after a fall
			fell = true
			break
		var moving: float = (p - last).dot(dirh)
		last = p
		if latched and not let_go and (p - far).dot(dirh) > past and moving > 0.0:
			release("lock")
			let_go = true
		if t > 0.25 and pl.is_on_floor():
			break
	release_all()
	await frames(20)
	return {"latched": latched, "fell": fell, "pos": pl.global_position, "t": t}

## Ball form on / off (Y). Needs head room to stand up again.
func morph(on := true) -> void:
	if pl.morphed != on:
		await tap("morph", 2)
		await frames(20)

## In ball form: roll (real physics) at a world point until within r of it.
func roll_to(p: Vector3, r := 0.5, timeout := 10.0) -> bool:
	var n := int(timeout * 60.0)
	while n > 0:
		n -= 1
		var d: Vector3 = p - pl.global_position
		if Vector2(d.x, d.z).length() < r:
			release("move_forward")
			await frames(2)
			return true
		pl.ball_yaw = atan2(-d.x, -d.z)
		press("move_forward")
		await frames(1)
	release("move_forward")
	return false

func roll_path(pts: Array, r := 0.5, timeout := 10.0) -> bool:
	for p: Vector3 in pts:
		if not await roll_to(p, r, timeout):
			print("    (ball stopped at %s on the way to %s)" % [str(pl.global_position), str(p)])
			return false
	return true

## In ball form: lay a bomb where the ball is and wait for it to go off
## (stay still on it and it throws the ball up about 1.2 m: a bomb jump).
func bomb(wait_s := 1.6) -> void:
	await ball_stop()
	await tap("fire", 2)
	await secs(wait_s)

## Wait until the ball has rolled to a stop (it coasts a couple of metres).
func ball_stop() -> void:
	release_all()
	var n := 180
	while n > 0 and Vector2(pl.velocity.x, pl.velocity.z).length() > 0.1:
		n -= 1
		await frames(1)

## Lock on to a target (LT) and fire at it, the way a player does. Face it
## first. Returns false if the lock did not take (out of sight or range).
func shoot(obj: Node, action := "fire", shots := 1) -> bool:
	if not is_instance_valid(obj):
		return false
	var ap: Vector3 = obj.aim_pos() if obj.has_method("aim_pos") else obj.global_position
	face(ap)
	await frames(3)
	press("lock")
	await frames(12)
	var locked: bool = pl.lock_target == obj
	for i in shots:
		if not is_instance_valid(obj):
			break
		await tap(action, 2)
		await frames(16)
	release("lock")
	await frames(20)
	return locked

## Lock on to a target and give it one CHARGED shot: hold fire until the beam
## is full, then let go. Face it first. Returns false if the lock did not take.
func charge_shoot(obj: Node) -> bool:
	if not is_instance_valid(obj):
		return false
	var ap: Vector3 = obj.aim_pos() if obj.has_method("aim_pos") else obj.global_position
	face(ap)
	await frames(3)
	press("lock")
	await frames(12)
	var locked: bool = pl.lock_target == obj
	press("fire")
	await secs(T.charge_time + 0.35)
	release("fire")
	await frames(30)
	release("lock")
	await frames(20)
	return locked

## Shoot a door the way a player does (doors are not lock targets): face it
## from in front, at its own level, and fire. True if it opened.
func shoot_door(d: Node, action := "fire") -> bool:
	face(d.aim_pos())
	await frames(4)
	await tap(action, 2)
	await frames(40)
	return d.is_open

## True if the player has a clear line of sight to an object's aim point.
func sees(obj: Node) -> bool:
	var ap: Vector3 = obj.aim_pos() if obj.has_method("aim_pos") else obj.global_position
	var q := PhysicsRayQueryParameters3D.create(pl.eye_pos(), ap)
	q.exclude = [pl.get_rid()]
	var hit: Dictionary = g.world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == obj

## Finish the scan of an object at once, as if the player had held LT on it.
func scan(obj: Node) -> void:
	g.scan_complete(obj)
	await frames(2)
	g.scan_open = false
	g.hud.hide_scan()
	get_tree().paused = false
	await frames(2)

## Nodes directly under a loaded room that have a property (e.g. "hp", "lore_id").
func kids(room_id: String, prop: String) -> Array:
	var out := []
	if room(room_id):
		for c in room(room_id).get_children():
			if c.get(prop) != null:
				out.append(c)
	return out

func node(room_id: String, node_name: String) -> Node:
	return room(room_id).get_node_or_null(node_name) if room(room_id) else null

## The name on every scan marker in a loaded room, sorted (a door belongs to
## the world, not to a room, so doors are not in the list). Tom's playtest
## rule: far fewer scans, so each room's test states exactly what it has.
func scan_names(room_id: String) -> Array:
	var out := []
	var root: Node = room(room_id)
	for n in get_tree().get_nodes_in_group("scannable"):
		if root != null and root.is_ancestor_of(n):
			out.append(str(n.get("scan_name")))
	out.sort()
	return out

## True if two lists of names hold the same names (order does not matter).
func same_names(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y

## Height of the floor under a world point (ray down from it), or -INF.
func floor_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 60.0)
	q.exclude = [pl.get_rid()]
	var hit: Dictionary = g.world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else -INF

## True if nothing solid lies between two world points.
func clear_line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [pl.get_rid()]
	return g.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		fails += 1
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	return ok

## Standard checks every prologue room must pass (call after start()).
##  - every scannable's marker is at a sensible height above the floor (Tom:
##    never at the base of a terminal) unless it is in `low_ok` (scan names);
##  - no enemy starts within 8 m of a door of this room;
##  - every door of the room has a clear 1.5 m of floor in front of it on this
##    room's side (you can stand there and shoot it).
## blocked_ok: doors of this room that something stands in front of on
## purpose (wreckage that a lesson has you blow apart): no clear-shot check.
## guard_ok: scan names of enemies that stand guard at a door on purpose (a
## gun in front of a hatch that is locked while the gun stands: nobody comes
## in by that door while it is there, which is what the 8 m rule is for).
func standard_checks(room_id: String, low_ok := [], blocked_ok := [], guard_ok := []) -> void:
	var root: Node = room(room_id)
	for n in get_tree().get_nodes_in_group("scannable"):
		if not root.is_ancestor_of(n) or n.get("scan_name") in low_ok:
			continue
		var ap: Vector3 = n.aim_pos() if n.has_method("aim_pos") else n.global_position
		var fy := floor_y(ap + Vector3(0, 0.05, 0))
		var consoles: bool = n.is_in_group("consoles")
		if consoles:
			check(ap.y - fy > 1.2 and ap.y - fy < 2.0, "console '%s' marker at eye level (%.2f m above floor)" % [n.scan_name, ap.y - fy])
		check(str(n.get("scan_name")) != "" and str(n.get("scan_text")) != "", "scannable '%s' has a name and text" % n.get("scan_name"))
	for d in P.DOORS:
		if d.a != room_id and d.b != room_id:
			continue
		for n in get_tree().get_nodes_in_group("enemies"):
			if root.is_ancestor_of(n) and not (n.get("scan_name") in guard_ok and str(d.get("lock", "")) != ""):
				check(n.global_position.distance_to(d.pos) >= 8.0, "enemy '%s' starts %.1f m from door %s (min 8)" % [n.get("scan_name"), n.global_position.distance_to(d.pos), d.id])
		var into := Vector3.ZERO      # unit vector from the door into this room
		var c: Vector3 = P.info(room_id).space[0].get_center()
		for b: AABB in P.info(room_id).space:
			if b.grow(0.5).has_point(d.pos + Vector3(0, 1, 0)):
				c = b.get_center()
		if d.axis == "z":
			into = Vector3(0, 0, signf(c.z - d.pos.z))
		else:
			into = Vector3(signf(c.x - d.pos.x), 0, 0)
		var stand: Vector3 = d.pos + into * 2.6 + Vector3(0, 1.0, 0)
		var fy2 := floor_y(stand)
		check(absf(fy2 - d.pos.y) < 0.3, "door %s: floor in front of it on the %s side (floor y %.2f, door y %.2f)" % [d.id, room_id, fy2, d.pos.y])
		if not (d.id in blocked_ok):
			check(clear_line(stand + Vector3(0, 0.6, 0), d.pos + into * 0.9 + Vector3(0, 1.6, 0)), "door %s: clear shot at it from 2.6 m inside %s" % [d.id, room_id])

func finish() -> void:
	release_all()
	var nm := str(get_script().resource_path).get_file().get_basename()
	print(("PASS %s (%d checks)" % [nm, checks]) if fails == 0 else ("FAIL %s (%d of %d checks failed)" % [nm, fails, checks]))
	print("%s TEST DONE: %d passed, %d failed" % [nm.to_upper(), checks - fails, fails])      # the line tools/run_tests.sh looks for
	get_tree().quit(1 if fails > 0 else 0)
