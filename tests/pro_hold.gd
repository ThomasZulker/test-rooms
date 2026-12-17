extends "res://tests/pro_base.gd"
## Reliquary Hold (lv_hold): the way down by the container steps and back up
## (containers, stairs); the ambush: trigger, lockdown that only holds while
## you are in the pit, three waves, the sentry and its missiles, the exit;
## starting the room again half-way and after the fight; the alarm state.

const HOLD := "lv_hold"
const PIT := -6.0

var o: Vector3
var dl2: Vector3
var dl3: Vector3
var fight: Node
# Watched every physics frame while a fight node is set:
var seen := {}
var spawn_door := INF        # nearest any foe has started to a door
var spawn_player := INF      # nearest any foe has started to the player
var ever_door := INF         # nearest any living foe has come to a door

func _physics_process(_d: float) -> void:
	if not is_instance_valid(fight) or not is_instance_valid(pl):
		return
	for f in fight.foes():
		var p: Vector3 = f.global_position
		var dd := minf(p.distance_to(dl2), p.distance_to(dl3))
		ever_door = minf(ever_door, dd)
		if not seen.has(f.get_instance_id()):
			seen[f.get_instance_id()] = true
			spawn_door = minf(spawn_door, dd)
			spawn_player = minf(spawn_player, p.distance_to(pl.global_position))

func at(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

func y_is(y: float, tol := 0.35) -> bool:
	return absf(pl.global_position.y - (o.y + y)) < tol

func locked(id: String) -> bool:
	return g.doors[id].locked

func by_kind(script_name: String) -> Array:
	return fight.foes().filter(func(f): return str(f.get_script().resource_path).get_file() == script_name)

func kill(list: Array) -> void:
	for f in list:
		if is_instance_valid(f):
			f.hit(99, "missile")

func _ready() -> void:
	o = P.SHIP
	for d in P.DOORS:
		if d.id == "DL2":
			dl2 = d.pos
		elif d.id == "DL3":
			dl3 = d.pos
	max_frames = 60000
	await start(HOLD, {"lv_power": true})
	standard_checks(HOLD)
	fight = node(HOLD, "HoldFight")
	check(fight != null and fight.wave == 0 and not fight.fighting and fight.foes().is_empty(), "HoldFight node is there and idle")
	var lore := {}
	for n in get_tree().get_nodes_in_group("scannable"):
		var lid: Variant = n.get("lore_id")
		if g.rooms[HOLD].is_ancestor_of(n) and lid is String and lid != "":
			lore[lid] = n
	for id in ["hold_manifest", "hold_fauna", "hold_open_crate", "reliquary_crate"]:
		check(lore.has(id), "scan '%s' is in the room" % id)
	check(P.PT.hold_pit.distance_to(dl2 - o) >= 8.0 and P.PT.hold_pit.distance_to(dl3 - o) >= 8.0 and fight.TRIGGER.has_point(P.PT.hold_pit + Vector3(0, 0.1, 0)), "the trigger is at hold_pit, 8 m or more from both doors")

	# ---- in by DL2: the view, then down the container steps ----
	put(o + P.PT.hold_gantry + Vector3(0.5, 0.1, 0), PI / 2)
	await frames(20)
	check(pl.is_on_floor() and y_is(0.0), "inside DL2: standing on the gantry")
	check(pl.spawn.distance_to(o + P.PT.hold_gantry) < 0.5, "gantry checkpoint taken")
	check(await walk_to(at(-13.2, 0, -30), 0.3, 4.0), "walk to the gantry rail")
	check(sees(lore["hold_open_crate"]), "the opened crate is in plain sight from the gantry rail")
	put(at(-12.5, 0.1, -38.5), PI / 2)
	await frames(5)
	check(sees(lore["reliquary_crate"]), "the sealed crate's mark can be seen from the gantry")
	check(await walk_path([at(-12.6, 0, -36.3), at(-17.2, 0, -36.3)], 0.6, 8.0, true) and y_is(-0.8), "hop down from the gantry onto the 2-stack (y %.2f)" % (pl.global_position.y - o.y))
	var went: bool = await walk_to(at(-22.4, 0, -36.3), 0.6, 8.0, true)
	await frames(40)
	check(went and y_is(-3.4), "drop to the 1-stack (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(at(-21.2, 0, -34.3), 0.6, 8.0, true), "walk off the 1-stack")
	await frames(40)
	check(y_is(PIT), "down on the pit floor (y %.2f)" % (pl.global_position.y - o.y))
	check(pl.spawn.y < o.y - 5.0 and pl.spawn.distance_to(at(-21, PIT, -31)) > 6.0, "pit checkpoint taken at the foot of the steps (it puts you back under the gantry)")
	check(not g.flag("lv_hold_trap") and not fight.fighting, "no ambush yet: the trigger has not been stepped on")

	# ---- back up by the containers: held jumps of 2.6 m ----
	await jump_toward(at(-21.2, 0, -37.3), 0.5, 0.1)
	check(y_is(-3.4) and pl.global_position.z < o.z - 35.6, "held jump from the floor onto the 1-stack (y %.2f)" % (pl.global_position.y - o.y))
	await walk_to(at(-21.8, 0, -36.3), 0.4, 4.0)
	await jump_toward(at(-18.0, 0, -36.3), 0.5, 0.1)
	check(y_is(-0.8), "held jump onto the 2-stack (y %.2f)" % (pl.global_position.y - o.y))
	await walk_to(at(-16.0, 0, -36.3), 0.4, 4.0)
	await jump_toward(at(-12.4, 0, -36.3), 0.3, 0.1)
	check(y_is(0.0), "hop back onto the gantry (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(at(-12, 0, -30), 0.8, 8.0), "walk back to DL2 along the gantry")

	# ---- back up by the stairs ----
	put(at(-17, PIT + 0.1, -34.5), 0.0)
	await frames(10)
	check(await walk_path([at(-13.6, 0, -34), at(-12.4, 0, -34), at(-12.4, 0, -20.2), at(-16, 0, -20.0), at(-26.6, 0, -19.8), at(-26.6, 0, -16.5)], 0.6, 10.0), "pit floor: through the arcade and the aft lane to the foot of the stairs")
	check(await walk_to(at(-12.6, 0, -16.5), 0.8, 14.0) and y_is(0.0, 0.4), "climb the stairs to the gantry (y %.2f)" % (pl.global_position.y - o.y))
	check(await walk_to(at(-12, 0, -30), 0.8, 10.0), "and along the gantry to DL2")

	# ---- the arms locker ----
	put(at(-20.6, PIT + 0.1, -25.6), PI)
	pl.missiles = 3
	await secs(0.5)
	check(pl.missiles == pl.max_missiles, "arms locker on the pit floor reloads missiles")
	for pp: Vector3 in fight.plinths.map(func(q): return q.at):
		check(Vector2(pp.x + 20.6, pp.z + 24.4).length() < 12.0 and (o + pp).distance_to(dl2) >= 8.0 and (o + pp).distance_to(dl3) >= 8.0, "sentry plinth at %s: locker within 12 m, doors 8 m or more away" % str(pp))
	check(not g.flag("lv_hold_trap"), "still no ambush")

	# ---- the ambush ----
	put(at(-18.4, PIT + 0.1, -31), PI / 2)
	await frames(5)
	check(await walk_to(o + P.PT.hold_pit, 0.5, 5.0), "walk up to the opened crate (hold_pit)")
	await frames(3)
	check(g.flag("lv_hold_trap") and fight.fighting and fight.wave == 1, "stepping on the trigger sets lv_hold_trap and starts wave 1")
	check(sees(lore["hold_open_crate"]), "the opened crate's scan point is in sight from the trigger")
	check(locked("DL2") and locked("DL3"), "fighting, in the pit: both doors are held")
	g.doors["DL2"].hit(1, "pulse")
	g.doors["DL3"].hit(1, "pulse")
	await frames(5)
	check(not g.doors["DL2"].is_open and not g.doors["DL3"].is_open, "a shot opens neither door during the lockdown")
	check(fight.foes().is_empty(), "the mites are announced first (nothing alive in the first frames)")
	await secs(0.8)
	check(by_kind("crawler3d.gd").size() == 4, "wave 1: four ash mites (%d)" % by_kind("crawler3d.gd").size())
	check(spawn_player >= 6.0, "mites start 6 m or more from the player (nearest %.1f)" % spawn_player)
	# Out of the pit: free to go. Back in: held again.
	put(at(-12, 0.1, -30), PI / 2)
	await frames(3)
	check(not locked("DL2") and not locked("DL3") and fight.fighting, "on the gantry, fight still running: both doors unlocked within 3 frames")
	put(at(-21, -3.3, -36.9), 0.0)
	await frames(3)
	check(locked("DL2") and locked("DL3"), "on a 1-stack top (still down in the pit): held")
	put(at(-17, -0.7, -36.9), 0.0)
	await frames(3)
	check(not locked("DL2") and not locked("DL3"), "on a 2-stack top (out of the pit): unlocked")
	# Under the gantry, right below DL2: the mites come for you and must stop short.
	put(at(-12, PIT + 0.1, -30), PI / 2)
	await frames(3)
	check(locked("DL2") and locked("DL3"), "back on the pit floor: held again")
	var e0: int = pl.energy
	await secs(4.0)
	check(ever_door >= 8.0, "mites chasing you under DL2 keep 8 m from both doors (nearest %.2f)" % ever_door)
	check(pl.energy == e0, "and cannot reach you there")
	var mites := by_kind("crawler3d.gd")
	check(mites.all(func(m): return fight.in_pit(m.global_position - o) and m.global_position.y < o.y - 5.0), "all mites are still on the pit floor")
	kill(mites.slice(0, 2))
	await frames(10)
	check(fight.wave == 1, "two mites left: still wave 1")
	kill(mites.slice(2, 3))
	await frames(10)
	check(fight.wave == 2 and by_kind("target3d.gd").size() == 3, "one mite left: wave 2, three thurifers (%d)" % by_kind("target3d.gd").size())
	check(spawn_player >= 6.0, "thurifers start 6 m or more from the player (nearest %.1f)" % spawn_player)
	kill(mites)
	await secs(2.5)
	var cens := by_kind("target3d.gd")
	var low := cens.filter(func(t): return t.global_position.y < o.y - 4.0)
	check(cens.size() == 3 and low.size() == 2, "the thurifers have come down: two low circuits, one high (%d low)" % low.size())
	check(cens.all(func(t): return Vector2(t.global_position.x - o.x + 23.3, t.global_position.z - o.z + 30.0).length() < 5.0), "their circuits stay over the pit, round the opened crate")
	put(at(-16.2, PIT + 0.1, -31.5), PI / 2)
	await frames(5)
	# Real fire: lock on to whichever thurifer is in clear sight and shoot it down.
	var shot_down := false
	for attempt in 12:
		var vis := by_kind("target3d.gd").filter(func(t): return sees(t))
		if by_kind("target3d.gd").size() < 3:
			shot_down = true
			break
		if vis.is_empty():
			await frames(20)
			continue
		await shoot(vis[0], "fire", 4)
	check(shot_down, "lock on (LT) and beam fire bring a thurifer down (%d left)" % by_kind("target3d.gd").size())
	# Wave 3 with the player on the east side: the west sentry is the far one.
	put(at(-16.2, PIT + 0.1, -31.5), PI / 2)
	check(fight.wave == 2, "two thurifers left: still wave 2")
	kill(by_kind("target3d.gd").slice(0, by_kind("target3d.gd").size() - 1))
	await frames(5)
	check(fight.wave == 3 and by_kind("turret3d.gd").is_empty(), "one thurifer left: wave 3 is announced")
	await secs(0.8)
	kill(by_kind("target3d.gd"))
	var guns := by_kind("turret3d.gd")
	check(guns.size() == 1, "wave 3: one deck sentry")
	var gun: Node = guns[0] if guns.size() == 1 else null
	if gun != null:
		check(gun.global_position.distance_to(at(-30.2, PIT + 2.0, -30)) < 0.2, "it woke on the plinth further from the player (port alcove)")
		check(spawn_player >= 6.0, "the sentry wakes 6 m or more from the player (nearest any foe has started: %.1f)" % spawn_player)
		check(g.taken.get("lv_hold:sentry", -1) == 0 and node(HOLD, "SentryStandby0") == null and node(HOLD, "SentryStandby1") != null, "its standby shell is gone, the other sentry still sleeps")
		check(fight.fighting and not g.flag("lv_hold_clear"), "not clear while the sentry stands")
		put(at(-26.4, PIT + 0.1, -34.0), PI / 2)
		await frames(5)
		check(sees(gun), "the sentry can be seen from the lane by the crate")
		check(await shoot(gun, "fire", 3) and is_instance_valid(gun) and gun.hp == gun.max_hp, "beam fire does not hurt the sentry")
		put(at(-26.4, PIT + 0.1, -34.0), PI / 2)
		pl.missiles = 10
		check(await shoot(gun, "missile", 2), "lock on with missiles")
		await frames(20)
		check(not is_instance_valid(gun) or gun.hp <= 0, "two missiles break the sentry")
		check(pl.missiles == 8, "it took two missiles (%d left of 10)" % pl.missiles)
	await frames(10)
	check(g.flag("lv_hold_clear") and not fight.fighting and fight.foes().is_empty(), "every foe dead: lv_hold_clear, the fight is over")
	check(fight.in_pit(pl.global_position - o) and not locked("DL2") and not locked("DL3"), "doors released (player still in the pit)")
	check(spawn_door >= 8.0, "no foe started within 8 m of a door (nearest %.2f)" % spawn_door)
	check(ever_door >= 8.0, "no foe ever came within 8 m of a door (nearest %.2f)" % ever_door)
	put(at(-21, PIT + 0.1, -43.5), 0.0)
	await frames(10)
	face(g.doors["DL3"].aim_pos())
	await tap("fire", 2)
	await frames(30)
	check(g.doors["DL3"].is_open, "DL3 opens to a shot")
	fight = null
	g.queue_free()
	await frames(5)

	# ---- room built again half-way through: the fight starts over on the trigger ----
	seen.clear()
	await start(HOLD, {"lv_power": true, "lv_hold_trap": true})
	fight = node(HOLD, "HoldFight")
	put(at(-17, PIT + 0.1, -34.5), 0.0)
	await secs(1.0)
	check(fight.wave == 0 and not fight.fighting and fight.foes().is_empty(), "rebuilt with lv_hold_trap: nothing until the trigger")
	check(not locked("DL2") and not locked("DL3"), "and no door is held (player in the pit)")
	put(o + P.PT.hold_pit + Vector3(0, 0.1, 0), PI / 2)
	await secs(0.9)
	check(fight.fighting and fight.wave == 1 and by_kind("crawler3d.gd").size() == 4, "on the trigger: the fight starts again from wave 1, four mites")
	check(locked("DL2") and locked("DL3"), "and the lockdown holds again")
	var f2: Node = fight
	fight = null
	f2.get_parent().remove_child(f2)
	check(not locked("DL2") and not locked("DL3"), "the fight node leaving the tree releases both doors")
	f2.free()
	g.queue_free()
	await frames(5)

	# ---- room built again after the fight: nothing spawns ----
	await start(HOLD, {"lv_power": true, "lv_hold_trap": true, "lv_hold_clear": true})
	fight = node(HOLD, "HoldFight")
	put(o + P.PT.hold_pit + Vector3(0, 0.1, 0), PI / 2)
	await secs(1.5)
	check(not fight.fighting and fight.wave == 0 and fight.foes().is_empty(), "rebuilt after the fight: nothing spawns on the trigger")
	check(kids(HOLD, "hp").filter(func(n): return n.get("max_hp") != null).is_empty(), "no enemy anywhere in the room")
	check(not locked("DL2") and not locked("DL3"), "no door is held")
	fight = null
	g.queue_free()
	await frames(5)

	# ---- the alarm state ----
	await start(HOLD, {"lv_power": true, "lv_hold_trap": true, "lv_hold_clear": true, "lv_escape": true})
	standard_checks(HOLD)
	fight = node(HOLD, "HoldFight")
	check(not get_tree().get_nodes_in_group("scannable").filter(func(n): return g.rooms[HOLD].is_ancestor_of(n) and n.get("max_hp") != null).size() > 0, "alarm: no foes")
	put(o + P.PT.hold_gantry + Vector3(0, 0.1, 0), PI)
	await frames(10)
	check(await walk_path([at(-12.4, 0, -16.5), at(-26.6, 0, -16.5), at(-26.6, 0, -19.8), at(-16, 0, -20.0), at(-12.4, 0, -20.2), at(-12.4, 0, -41.0), at(-14.5, 0, -44.2), at(-21, 0, -44.2)], 0.7, 14.0), "alarm: walk from DL2 down the stairs and through the arcade to DL3")
	check(y_is(PIT) and pl.global_position.distance_to(dl3) < 5.0, "alarm: standing in front of DL3")
	check(await walk_path([at(-27.6, 0, -44.0), at(-27.6, 0, -33.5), at(-21.5, 0, -34.6)], 0.7, 10.0), "alarm: the lane behind the crate and the arena are walkable")
	put(o + P.PT.hold_pit + Vector3(0, 0.1, 0), PI / 2)
	await secs(1.0)
	check(not fight.fighting and fight.foes().is_empty() and not locked("DL2") and not locked("DL3"), "alarm: no ambush, no lockdown")
	finish()
