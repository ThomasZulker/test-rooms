extends "res://tests/pro_base.gd"
## Starboard Spine (lv_spine): the escape run, with real input. Lobby (muster
## station, bridge channel log), the seized shutter (beam does nothing, one
## missile breaks it), the burning run (ash mites, heat that the plating
## holds), the swing across the Tear from the catwalk stub (a fall puts you
## back on it), ball form under the jammed door, up the three fallen slabs,
## the starboard port, DL8. Then the whole run in one go against the clock.
const R := preload("res://scripts/prologue/rooms/lv_spine.gd")

var o: Vector3

func L(v: Vector3) -> Vector3:
	return o + v

func rel() -> Vector3:
	return (pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))

func by_lore(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("scannable"):
		if n.get("lore_id") == id and not n.is_queued_for_deletion():
			return n
	return null

func on(y: float, tol := 0.35) -> bool:
	return pl.is_on_floor() and absf(pl.global_position.y - (o.y + y)) < tol

func shutter() -> Node:
	for n in get_tree().get_nodes_in_group("breakables"):
		if room("lv_spine").is_ancestor_of(n) and not n.is_queued_for_deletion() and not n.broken:
			return n
	return null

func mites() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(n): return room("lv_spine").is_ancestor_of(n) and not n.dead)

## Fight one enemy the way a player does: hold the lock on it and tap fire
## fast until it is dead (or max_s is up).
func fight(m: Node, max_s := 6.0) -> void:
	var n := int(max_s * 60.0)
	press("lock")
	while n > 0 and is_instance_valid(m) and not m.dead:
		face(m.aim_pos() if m.has_method("aim_pos") else m.global_position)
		if n % 7 == 0:
			Input.action_press("fire")
		elif n % 7 == 4:
			Input.action_release("fire")
		n -= 1
		await frames(1)
	release("fire")
	release("lock")
	await frames(4)

## Both mites, nearest first.
func clear_mites() -> void:
	var guard := 0
	while not mites().is_empty() and guard < 6:
		guard += 1
		var ms := mites()
		ms.sort_custom(func(a, b): return a.global_position.distance_to(pl.global_position) < b.global_position.distance_to(pl.global_position))
		await fight(ms[0])

## Up the three slabs from the floor behind the jam to the upper deck.
func climb() -> bool:
	for step in [[R.SLAB1, -52.6], [R.SLAB2, -49.0], [R.TOP, -44.5]]:
		var target: Vector3 = L(Vector3(R.CX, step[0], step[1]))
		var tries := 0
		while tries < 3 and not (pl.is_on_floor() and pl.global_position.y > target.y - 0.3):
			tries += 1
			await jump_toward(target, 0.3, 0.2)
			await frames(6)
		if not on(step[0]):
			return false
		await walk_to(target, 0.5, 3.0)
	return true

## The whole run with real input from where you stand in the lobby. Returns
## the seconds it took, or -1 if it got stuck (with a note where).
func run() -> float:
	var f0 := Engine.get_physics_frames()
	if not await walk_to(L(Vector3(R.CX, 0, -96.5)), 0.6, 6.0):
		return -1.0
	var sh := shutter()
	if sh:
		await shoot(sh, "missile", 1)
		await frames(20)
	if shutter() != null:
		print("    (the shutter did not break)")
		return -1.0
	# The burning run: clear the mites from the doorway, then through.
	if not await walk_to(L(Vector3(R.CX, 0, -94.6)), 0.5, 4.0):
		return -1.0
	await clear_mites()
	if not await walk_path([L(Vector3(R.CX, 0, -90.0)), L(Vector3(R.CX, 0, -82.6))], 0.6, 8.0):
		return -1.0
	if not await walk_path([L(R.STUB_FOOT + Vector3(0, 0, -0.5)), L(R.STUB_TOP + Vector3(0, 0, 0.4))], 0.5, 6.0):
		return -1.0
	var r: Dictionary = await swing(pl.global_position, L(R.LIP_FAR))
	if r.fell or not on(0.0):
		print("    (the swing did not land: %s)" % str(rel()))
		return -1.0
	if not await walk_to(L(Vector3(R.CX, 0, R.JAM_Z0 - 1.6)), 0.5, 6.0):
		return -1.0
	await morph(true)
	if not await roll_path([L(Vector3(R.CX, 0, R.JAM_Z0 - 0.2)), L(Vector3(R.CX, 0, R.JAM_Z1 + 1.4))], 0.4, 8.0):
		return -1.0
	await ball_stop()
	await morph(false)
	if pl.morphed:
		print("    (could not stand up behind the jam)")
		return -1.0
	if not await climb():
		print("    (the climb stopped at %s)" % str(rel()))
		return -1.0
	if not await walk_path([L(Vector3(R.CX, R.TOP, -36.0)), L(Vector3(13.6, R.TOP, -34.0))], 0.6, 8.0):
		return -1.0
	if not await shoot_door(door("DL8")):
		print("    (DL8 did not open)")
		return -1.0
	return float(Engine.get_physics_frames() - f0) / 60.0

func _ready() -> void:
	o = P.SHIP
	max_frames = 80000
	await start("lv_spine", {"lv_escape": true})
	standard_checks("lv_spine")
	var rm: Node = room("lv_spine")
	# ---- the lobby ----
	put(L(R.CP_LOBBY), -PI / 2)
	await frames(30)
	check(on(0.0), "start: in the lock lobby inside DL7")
	check(not door("DL7").is_locked() and not door("DL8").is_locked(), "DL7 and DL8 are open to the escape")
	check(pl.spawn.distance_to(L(R.CP_LOBBY)) < 0.6, "lobby checkpoint took")
	check(mites().size() == 2, "two ash mites, both in the burning run (%d)" % mites().size())
	var con := by_lore("spine_evac")
	check(con != null and sees(con), "the bridge channel terminal is in sight from the door")
	if con:
		await scan(con)
		check(g.logbook.has("spine_evac"), "scanning it logs the bridge channel")
	pl.missiles = 0
	pl.energy = 30
	check(await walk_to(L(R.STATION + Vector3(-1.3, 0, 0)), 0.5, 6.0), "walk to the muster station")
	await secs(0.6)
	check(pl.missiles == pl.max_missiles and pl.energy == pl.max_energy, "the muster station reloads missiles and energy (%d, %d)" % [pl.missiles, pl.energy])
	# ---- the shutter ----
	var sh := shutter()
	check(sh != null, "the seized shutter is in its frame")
	check(await walk_to(L(Vector3(R.CX, 0, -96.5)), 0.6, 6.0), "walk in front of the shutter")
	if sh:
		check(sees(sh), "the shutter is in sight")
		await shoot(sh, "fire", 4)
		check(shutter() != null, "beam fire does not move it")
		face(L(R.SHUTTER))
		press("move_forward")
		await secs(2.0)
		release("move_forward")
		check(pl.global_position.z - o.z < -92.9, "and there is no way round it (at %s)" % str(rel()))
		check(await walk_to(L(Vector3(R.CX, 0, -96.5)), 0.6, 6.0), "step back")
		var m0: int = pl.missiles
		await shoot(sh, "missile", 1)
		await frames(20)
		check(shutter() == null and pl.missiles == m0 - 1, "one missile breaks it (%d -> %d)" % [m0, pl.missiles])
		check(State.is_taken("lv_spine:shutter"), "and it stays broken")
	# ---- the burning run ----
	var seen := 0
	for m in mites():
		if m.state != "patrol":
			seen += 1
	check(seen == 0, "the mites have not seen you yet when the shutter goes (%d charging)" % seen)
	var e0: int = pl.energy
	check(await walk_to(L(Vector3(R.CX, 0, -94.6)), 0.5, 4.0), "up to the shutter's frame")
	await clear_mites()
	check(mites().is_empty(), "both mites can be shot as they charge (%d left)" % mites().size())
	check(pl.energy >= e0 - 20, "at the cost of two bites at most (%d -> %d)" % [e0, pl.energy])
	pl.energy = pl.max_energy
	e0 = pl.energy
	check(await walk_path([L(Vector3(R.CX, 0, -90.0)), L(R.HEAT_C * Vector3(1, 0, 1))], 0.6, 8.0), "walk into the superheated air")
	await secs(1.5)
	check(pl.energy == e0, "with thermal plating the heat costs nothing")
	pl.powers["varia"] = false
	await secs(1.5)
	check(pl.energy < e0, "without the plating it burns (%d -> %d)" % [e0, pl.energy])
	pl.powers["varia"] = true
	pl.energy = pl.max_energy
	# ---- the Tear ----
	check(await walk_path([L(Vector3(R.CX, 0, -82.6)), L(R.STUB_FOOT + Vector3(0, 0, -0.5)), L(R.CP_STUB)], 0.5, 8.0), "out of the run and up onto the catwalk stub")
	check(on(R.STAGE_H), "the stub stands %.1f m above the deck" % R.STAGE_H)
	check(pl.spawn.distance_to(L(R.CP_STUB)) < 0.6, "stub checkpoint took")
	var an: Node = null
	for a in get_tree().get_nodes_in_group("grapple_points"):
		if room("lv_spine").is_ancestor_of(a):
			an = a
	check(an != null and an.global_position.distance_to(L(R.G)) < 0.5, "one cargo anchor over the Tear")
	face(L(R.G))
	await frames(3)
	check(an != null and sees(an), "the anchor is in sight from the stub")
	e0 = pl.energy
	face(L(R.LIP_FAR))
	press("move_forward")
	await secs(3.5)
	release("move_forward")
	await frames(30)
	check(pl.global_position.distance_to(L(R.CP_STUB)) < 1.5, "walking off the end of the stub puts you back on it (at %s)" % str(rel()))
	check(pl.energy == e0, "the fall costs no energy")
	var r: Dictionary = {}
	for lock_at: float in [0.4, 0.0, 0.1]:
		r = await swing(L(R.LAUNCH + Vector3(0, 0.1, -2.2)), L(R.LIP_FAR), 1.0, 9.0, lock_at)
		check(r.latched, "swing, lock at %.1f s: the grapple line latches" % lock_at)
		check(not r.fell and on(0.0) and pl.global_position.z - o.z > R.LIP_FAR.z + 0.3, "swing, lock at %.1f s: landed on the far deck (at %s after %.1f s)" % [lock_at, str(rel()), r.t])
	check(await walk_to(L(R.CP_FAR), 0.6, 4.0), "walk up the far deck")
	check(pl.spawn.distance_to(L(R.CP_FAR)) < 0.6, "far deck checkpoint took")
	# ---- the jam ----
	check(await walk_to(L(Vector3(R.CX, 0, R.JAM_Z0 - 1.6)), 0.5, 6.0), "walk up to the jammed door")
	face(L(Vector3(R.CX, 0.5, R.JAM_Z1)))
	press("move_forward")
	press("jump")
	await secs(2.0)
	release_all()
	await frames(20)
	check(pl.global_position.z - o.z < R.JAM_Z0 + 0.1, "standing, there is no way past it (at %s)" % str(rel()))
	check(await walk_to(L(Vector3(R.CX, 0, R.JAM_Z0 - 1.6)), 0.5, 6.0), "step back")
	await morph(true)
	check(pl.morphed, "ball form")
	check(await roll_path([L(Vector3(R.CX, 0, R.JAM_Z0 - 0.2)), L(Vector3(R.CX, 0, R.JAM_Z1 + 1.4))], 0.4, 8.0), "roll under the door")
	await ball_stop()
	await morph(false)
	check(not pl.morphed and on(0.0), "stand up on the far side (at %s)" % str(rel()))
	# ---- the fall-in ----
	check(await climb(), "jump up the three slabs to the upper deck (at %s)" % str(rel()))
	put(L(Vector3(R.CX, R.SLAB1 + 0.1, -52.0)))            # from any slab you can always go on up
	await frames(20)
	check(await climb(), "from the first slab: on up (at %s)" % str(rel()))
	# ---- the top landing ----
	check(await walk_to(L(Vector3(R.CX, R.TOP, -36.0)), 0.6, 8.0), "along the upper deck to the port")
	var win := by_lore("spine_window")
	check(win != null and sees(win), "the starboard port's scan point is in sight")
	if win:
		var h: float = win.global_position.y - floor_y(pl.global_position + Vector3(0, 1, 0))
		check(h > 1.2 and h < 2.0, "port scan point at eye level (%.2f m)" % h)
		await scan(win)
		check(g.logbook.has("spine_window"), "scanning it logs the sleeper hold falling away")
	check(await walk_to(L(Vector3(13.6, R.TOP, -34.0)), 0.6, 8.0), "walk to DL8")
	check(pl.spawn.distance_to(L(R.CP_TOP)) < 0.6, "top landing checkpoint took")
	check(await shoot_door(door("DL8")), "DL8 opens to a shot")
	check(not door("DL7").locked and not door("DL8").locked, "no door is held by a script")
	# ---- the whole run in one go, fresh room ----
	await start("lv_spine", {"lv_escape": true})
	State.taken.erase("lv_spine:shutter")
	g.world.reload("lv_spine")
	await frames(30)
	put(L(R.CP_LOBBY), -PI / 2)
	await frames(30)
	pl.missiles = pl.max_missiles
	pl.energy = pl.max_energy
	check(shutter() != null, "fresh run: the shutter is back")
	var took := await run()
	check(took > 0.0, "the whole spine in one go with real input")
	check(took > 0.0 and took < 90.0, "a bot that never hesitates takes under 90 s (%.1f s)" % took)
	check(pl.energy > pl.max_energy / 2, "and keeps more than half its energy (%d of %d)" % [pl.energy, pl.max_energy])
	finish()
