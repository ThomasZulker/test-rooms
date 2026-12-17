extends "res://tests/pro_base.gd"
## The Crossing (lv_reactor) and its boss, the Thurible.
##  run 1  the room: the ring walked all the way round on both lanes, the
##         well cannot be entered, the scan spot, the arms locker; then the
##         boss's rules by direct calls: wake, the door, shell, vents, phase
##         2, the core, death.
##  run 2  a bot fights it with REAL input only (stick, lock, fire, missile,
##         jump) and reports how it went.
##  run 3  the alarm state: no Thurible, the ring walkable both ways round to
##         DL7, DL7 opens to a shot.
const Room := preload("res://scripts/prologue/rooms/lv_reactor.gd")
const Thurible := preload("res://scripts/prologue/thurible.gd")

var o: Vector3 = P.SHIP
var died_seen := [false]

func at(r: float, deg: float, y := 0.1) -> Vector3:
	return o + Room.pol(r, deg, y)

func radius() -> float:
	var d: Vector3 = pl.global_position - (o + Room.C)
	return Vector2(d.x, d.z).length()

## Waypoints round the ring from angle a to angle b (degrees, either way) on
## the middle of the floor (radius 10), going inside each pier (radius 7.7).
func round_ring(a: float, b: float) -> Array:
	var pts := []
	var n := int(absf(b - a) / 22.5)
	for i in n + 1:
		var deg := a + (b - a) * float(i) / n
		var near_pier := absf(wrapf(deg - 45.0, -45.0, 45.0)) < 12.0
		pts.append(at(7.7 if near_pier else 10.0, deg))
	return pts

func outer_lane(a: float, b: float) -> Array:
	var pts := []
	var n := int(absf(b - a) / 15.0)
	for i in n + 1:
		pts.append(at(12.4, a + (b - a) * float(i) / n))
	return pts

func keep_alive() -> void:
	pl.energy = pl.max_energy

func _ready() -> void:
	max_frames = 90000
	wall_limit = 900.0
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	if only in ["", "rules"]:
		await run_room_and_rules()
	if only in ["", "bot"]:
		await run_bot()
	if only in ["", "alarm"]:
		await run_alarm()
	finish()

# ---------------------------------------------------------------- run 1
func run_room_and_rules() -> void:
	print("-- the room")
	await start("lv_reactor", {"lv_taken": true})
	standard_checks("lv_reactor")
	var boss: Node = node("lv_reactor", "Thurible")
	check(boss != null, "the Thurible hangs in the well (node 'Thurible' under the room)")
	check(not boss.active and boss.phase == 1 and not boss.dead, "the Thurible is not active when the room is built")
	boss.auto_wake = false           # look round the room first
	put(o + P.PT.reactor_entry, 0.0)
	await frames(30)
	check(pl.is_on_floor() and absf(pl.global_position.y - o.y) < 0.2, "entry: standing on the ring inside DL6")
	check(pl.spawn.distance_to(o + P.PT.reactor_entry) < 0.5, "checkpoint at the entry")
	check(sees(boss.body), "the Thurible is in plain sight from the entry")
	check(boss.body.aim_pos().y - o.y > 1.2, "the Thurible's scan marker is on its body (%.1f m up)" % (boss.body.aim_pos().y - o.y))
	pl.visor = "scan"
	check(boss.body.is_lockable(), "asleep, it can be scanned")
	pl.visor = "combat"
	check(not boss.body.is_lockable(), "asleep, weapons do not lock on it")
	check(await walk_path(round_ring(90.0, -270.0), 0.7), "walk the ring all the way round, clockwise, past the rail side of every pier")
	check(await walk_path(outer_lane(90.0, 450.0), 0.7), "walk it the other way on the lane behind the piers")
	check(not boss.active, "it stayed asleep meanwhile (auto_wake off)")
	# The well.
	put(at(9.0, 90.0), 0.0)
	await frames(5)
	check(not await walk_to(o + Room.C, 0.6, 3.0), "cannot walk into the well")
	check(radius() > 6.3 and pl.global_position.y > o.y - 0.2, "stopped at the rail (radius %.2f)" % radius())
	put(at(9.5, 200.0), 0.0)
	await frames(5)
	await jump_toward(o + Room.C, 0.5, 0.25)
	await frames(40)
	check(radius() > 6.3 and pl.global_position.y > o.y - 0.2, "a running jump at the rail does not get you in either (radius %.2f, y %.2f)" % [radius(), pl.global_position.y - o.y])
	# Scan spot, arms locker, crates.
	var spots := kids("lv_reactor", "lore_id").filter(func(n): return n.lore_id == "reactor_core")
	check(spots.size() == 1, "one scan spot with lore id reactor_core")
	if spots.size() == 1:
		var ap: Vector3 = spots[0].aim_pos()
		check(ap.y - o.y > 1.2 and ap.y - o.y < 2.0, "reactor scan spot at eye level (%.2f m)" % (ap.y - o.y))
		put(o + P.PT.reactor_entry, 0.0)
		await frames(5)
		check(sees(spots[0]), "reactor scan spot seen from the entry")
		await scan(spots[0])
		check(g.logbook.has("reactor_core"), "scanning it files the Reactor Watch entry")
	await scan(boss.body)
	check(g.logbook.has("thurible"), "scanning the Thurible files its entry")
	var crates := kids("lv_reactor", "look")
	check(crates.size() >= 4 and crates.size() <= 6, "four to six supply crates (%d)" % crates.size())
	pl.missiles = 0
	check(await walk_path(round_ring(90.0, 270.0) + [o + Room.STATION + Vector3(0, 0, 1.6)], 0.6), "walk round the ring to the arms locker")
	await secs(0.6)
	check(pl.missiles == pl.max_missiles, "the arms locker refills missiles (%d)" % pl.missiles)

	print("-- the boss's rules")
	var door: Node = door("DL6")
	boss.died.connect(func(): died_seen[0] = true)
	put(at(12.0, 250.0), PI)
	await frames(10)
	check(not door.locked, "DL6 is not locked before the fight")
	boss.wake()
	check(boss.active, "wake() makes it active")
	await frames(3)
	check(door.locked, "DL6 is locked while the fight runs and the player stands on the ring")
	door.hit(1, "pulse")
	check(not door.is_open, "a shot does not open DL6 then")
	put(o + Vector3(0, 0.1, -80.0), 0.0)
	await frames(3)
	check(not door.locked, "DL6 unlocks within three frames of the player being put on the sanctuary side")
	check(not boss.active, "and the Thurible goes idle")
	# Wakes itself when the player comes back within 9 m.
	boss.auto_wake = true
	put(o + P.PT.reactor_entry, 0.0)
	await frames(20)
	check(not boss.active, "it stays asleep while the player stands at the entry (%.1f m from the centre)" % radius())
	check(not door.locked, "DL6 is free at the entry")
	check(await walk_to(at(8.6, 90.0), 0.4), "walk in toward the well")
	await frames(4)
	check(boss.active and boss.state == "wake", "it wakes by itself when the player comes within 9 m (state %s)" % boss.state)
	check(door.locked, "and DL6 locks again")
	# Back out, so that it goes idle and the next wake() starts the fight from its beginning.
	boss.auto_wake = false
	put(o + Vector3(0, 0.1, -80.0), 0.0)
	var idle := 0.0
	while (boss.active or boss.state != "rest") and idle < 12.0:
		await frames(1)
		idle += 1.0 / 60.0
	check(not boss.active and boss.state == "rest", "left alone, it swings back over the well and rests (%.1f s)" % idle)
	# Shell.
	put(at(13.9, 270.0), PI)          # the mouth of the arms bay: out of reach of the swing
	await frames(3)
	boss.wake()
	for i in 5:
		boss.body.hit(1, "pulse")
	boss.body.hit(4, "pulse")
	boss.body.hit(3, "missile")
	check(boss.hp == Thurible.CORE_HP and boss.vents.size() == 3 and boss.phase == 1, "shots on the shell do nothing in phase 1")
	# Vents.
	var v: Node = boss.vents[0]
	check(not v.is_open, "vents are shut during the wake-up tell")
	v.hit(4, "pulse")
	v.hit(3, "missile")
	check(v.hp == Thurible.VENT_HP, "a shut vent takes no damage")
	var first_tell := await wait_open(boss)
	check(v.is_open and boss.state == "breathe", "the vents open when it stops at the end of a swing (%.1f s after waking)" % first_tell)
	check(first_tell >= Thurible.WAKE_T, "no attack before the %.0f s wake-up tell is over" % Thurible.WAKE_T)
	v.hit(1, "pulse")
	check(v.hp == Thurible.VENT_HP - 1, "an open vent takes damage")
	var shots0 := shot_count()
	var shots_max := shots0
	var open_for := 0.0
	while v.is_open and open_for < 6.0:
		keep_alive()
		await frames(1)
		open_for += 1.0 / 60.0
		shots_max = maxi(shots_max, shot_count())
	check(open_for > 2.5 and open_for < 3.5, "the vents stay open about 3 s (%.2f s more after the first frame)" % open_for)
	check(shots_max > shots0, "it breathed out bolts while they were open (%d in the air at once)" % (shots_max - shots0))
	# Put back at the checkpoint: idle, damage kept.
	put(o + P.PT.reactor_entry, 0.0)
	await frames(3)
	check(not boss.active and not door.locked, "put back at the checkpoint: the Thurible goes idle and DL6 is free")
	check(v.hp == Thurible.VENT_HP - 1, "it keeps the damage done to it")
	put(at(13.9, 270.0), PI)
	await frames(3)
	boss.wake()
	# Phase 2.
	await wait_open(boss)
	for x in boss.vents.duplicate():
		x.hit(Thurible.VENT_HP, "pulse")
	check(boss.vents.is_empty() and boss.phase == 2, "three broken vents: phase 2")
	pl.visor = "combat"
	check(boss.body.is_lockable(), "the core can be locked in phase 2")
	boss.body.hit(4, "pulse")
	check(boss.hp == Thurible.CORE_HP - 4, "the core takes damage (%d left)" % boss.hp)
	await secs(1.5)
	check(door.locked, "DL6 still held in phase 2")
	boss.body.hit(Thurible.CORE_HP, "pulse")
	check(boss.dead and not boss.active, "the core destroyed: dead")
	await frames(2)
	check(not door.locked, "DL6 unlocks at once")
	check(not g.flag("lv_boss_dead"), "the flag waits for it to fall")
	var waited := 0.0
	while not died_seen[0] and waited < 8.0:
		await frames(1)
		waited += 1.0 / 60.0
	check(died_seen[0], "it emits died (%.1f s after the last hit)" % waited)
	check(g.flag("lv_boss_dead"), "it sets lv_boss_dead itself")
	await frames(3)
	check(node("lv_reactor", "Thurible") == null, "the node is gone")
	check(not door.locked, "DL6 stays unlocked")
	var orbs := 0
	for n in g.world.fx.get_children():
		if n.get("amount") != null and n.get("kind") != null:
			orbs += 1
	check(orbs >= 6, "a shower of orbs (%d)" % orbs)

func shot_count() -> int:
	var n := 0
	for c in g.world.fx.get_children():
		if c.get("dmg") != null and c.get("dir") != null:
			n += 1
	return n

## Wait (player kept alive) until the vents stand open. Returns the seconds waited.
func wait_open(boss: Node, limit := 30.0) -> float:
	var w := 0.0
	while w < limit and is_instance_valid(boss) and not (boss.vents.size() > 0 and boss.vents[0].is_open):
		keep_alive()
		await frames(1)
		w += 1.0 / 60.0
	return w

# ---------------------------------------------------------------- run 2
func axis(neg: String, pos: String, v: float) -> void:
	if v > 0.05:
		Input.action_press(pos, minf(v, 1.0))
		Input.action_release(neg)
	elif v < -0.05:
		Input.action_press(neg, minf(-v, 1.0))
		Input.action_release(pos)
	else:
		Input.action_release(neg)
		Input.action_release(pos)

## How squarely a vent faces the player (1 = straight at them).
func facing(v: Node3D, boss: Node) -> float:
	var out: Vector3 = (v.global_position - boss.bob.global_position).normalized()
	return out.dot((pl.eye_pos() - v.global_position).normalized())

func run_bot() -> void:
	print("-- the fight, real input only")
	await start("lv_reactor", {"lv_taken": true})
	var boss: Node = node("lv_reactor", "Thurible")
	boss.died.connect(func(): died_seen[0] = true)
	died_seen[0] = false
	put(o + P.PT.reactor_entry, 0.0)
	await frames(20)
	var c: Vector3 = o + Room.C
	var dir := 1.0
	var flip_cd := 0.0
	var lock_on := false
	var held := 0
	var jump_hold := 0
	var frame := 0
	var t := 0.0
	var fight_t := 0.0
	var lost := 0
	var kos := 0
	var by := {"bolt": 0, "slam": 0, "swing": 0}
	var last_e: int = pl.energy
	var last_pos: Vector3 = pl.global_position
	var phase2_at := -1.0
	var vents_at := []
	var limit := 300.0
	while t < limit and is_instance_valid(boss) and not boss.dead:
		frame += 1
		t += 1.0 / 60.0
		if boss.active:
			fight_t += 1.0 / 60.0
		# -- the tally --
		if pl.global_position.distance_to(last_pos) > 3.0:
			kos += 1
		elif pl.energy < last_e:
			var d: int = last_e - pl.energy
			lost += d
			by["slam" if d == Thurible.SLAM_DMG else ("swing" if d == Thurible.SWING_DMG else "bolt")] += 1
		last_e = pl.energy
		last_pos = pl.global_position
		if boss.phase == 2 and phase2_at < 0.0:
			phase2_at = fight_t
		if vents_at.size() < 3 - boss.vents.size():
			vents_at.append(snappedf(fight_t, 0.1))
		# -- where am I, where is it --
		var rel: Vector3 = pl.global_position - c
		var r := Vector2(rel.x, rel.z).length()
		var ang := atan2(rel.z, rel.x)
		var radial := Vector3(cos(ang), 0, sin(ang))
		var tangent := Vector3(-sin(ang), 0, cos(ang))
		var bp: Vector3 = boss.bob.global_position - c
		var br := Vector2(bp.x, bp.z).length()
		# -- what to shoot --
		var tgt: Node3D = boss.body
		if boss.phase == 1:
			var best := -2.0
			for v in boss.vents:
				var f := facing(v, boss)
				if f > best:
					best = f
					tgt = v
		# -- where to go: round the ring on the outer side, away from the censer --
		var want_r := 12.2
		if not boss.active:
			want_r = 8.2                                     # walk in to wake it
		elif pl.missiles == 0 and absf(wrapf(ang + PI / 2.0, -PI, PI)) < 0.45:
			want_r = 14.1                                    # touch the arms locker on the way past
		flip_cd -= 1.0 / 60.0
		if br > 5.0 and flip_cd <= 0.0:
			var ahead := wrapf(atan2(bp.z, bp.x) - ang, -PI, PI) * dir
			if ahead > 0.0 and ahead < 0.75:
				dir = -dir
				flip_cd = 1.5
		var wish: Vector3 = (tangent * dir + radial * clampf((want_r - r) * 0.9, -1.0, 1.0)).normalized()
		if not boss.active:
			wish = (radial * clampf((want_r - r), -1.0, 1.0) + tangent * 0.01).normalized()
		var local: Vector3 = Basis(Vector3.UP, pl.yaw).inverse() * wish
		var strafe := local.x
		var fwd := -local.z
		# -- lock: turn to the target with the stick, then hold LT --
		var lt: Node3D = pl.lock_target
		if lock_on:
			held += 1
			if lt == null and held > 30:
				lock_on = false                              # nothing took: let go, line up again
			elif lt != null and lt != tgt and lt in boss.vents and facing(lt, boss) < 0.25 and facing(tgt, boss) > 0.5:
				lock_on = false                              # locked on a vent that has turned away
		if lock_on:
			press("lock")
		else:
			release("lock")
			var to: Vector3 = tgt.aim_pos() - pl.eye_pos()
			var err := wrapf(atan2(-to.x, -to.z) - pl.yaw, -PI, PI)
			strafe = -signf(err) * clampf(absf(err) / 0.6, 0.45, 1.0) if absf(err) > 0.12 else 0.0     # unlocked, the stick turns
			if absf(err) < 0.2:
				lock_on = true
				held = 0
		# -- the ring of fire: jump it --
		if jump_hold > 0:
			jump_hold -= 1
			press("jump")
			if jump_hold > 11:
				strafe = 0.0                                 # a real jump, not a lock-on dash
		else:
			release("jump")
			if boss.ring_on and r > boss.ring_r and pl.is_on_floor():
				var eta: float = (r - boss.ring_r) / Thurible.RING_SPEED[boss.phase - 1]
				if eta < 0.17:
					jump_hold = 14
					strafe = 0.0
		axis("move_left", "move_right", strafe)
		axis("move_back", "move_forward", fwd)
		# -- fire --
		var can_hit: bool = lt != null and (lt == boss.body or (lt in boss.vents and lt.is_open) or lt.get("look") != null)
		if can_hit and frame % 10 < 3:
			press("fire")
		else:
			release("fire")
		if can_hit and lt.get("look") == null and pl.missiles > 0 and frame % 30 >= 15 and frame % 30 < 18:
			press("missile")
		else:
			release("missile")
		await frames(1)
	release_all()
	var won: bool = not is_instance_valid(boss) or boss.dead
	var per_min := lost * 60.0 / maxf(fight_t, 1.0)
	print("  bot: %s after %.0f s of fighting (%.0f s in all). Vents broken at %s s, phase 2 at %.0f s." % ["WON" if won else "did NOT win", fight_t, t, str(vents_at), phase2_at])
	print("  bot: energy lost %d (%.0f a minute): %d bolts, %d slams, %d swings. Put back at the checkpoint %d times. Missiles left %d." % [lost, per_min, by.bolt, by.slam, by.swing, kos, pl.missiles])
	if not won:
		print("  bot: Thurible left with %d vents, core %d of %d" % [boss.vents.size(), boss.hp, Thurible.CORE_HP])
	check(won, "the bot wins the fight with real input")
	check(kos == 0, "without once running out of energy")
	check(fight_t > 40.0 and fight_t < 240.0, "the fight takes a sensible time (%.0f s)" % fight_t)
	var waited := 0.0
	while not died_seen[0] and waited < 8.0:
		await frames(1)
		waited += 1.0 / 60.0
	check(g.flag("lv_boss_dead") and died_seen[0], "won: lv_boss_dead set and died emitted")
	check(not door("DL6").locked, "won: DL6 is free")
	put(o + P.PT.reactor_entry + Vector3(0, 0, 0.6), PI)
	await frames(10)
	door("DL6").hit(1, "pulse")
	await frames(20)
	check(door("DL6").is_open, "won: DL6 opens to a shot (the way back is never shut)")

## A player who learns nothing: walks round and round the middle of the ring
## and never shoots, jumps or dodges. Returns energy lost per minute.
func run_naive(secs_: float) -> float:
	return 0.0

# ---------------------------------------------------------------- run 3
func run_alarm() -> void:
	print("-- the alarm state")
	await start("lv_reactor", {"lv_escape": true, "lv_boss_dead": true, "lv_taken": true})
	standard_checks("lv_reactor")
	check(node("lv_reactor", "Thurible") == null, "alarm: no Thurible")
	check(node("lv_reactor", "WellFire") != null and node("lv_reactor", "BrokenChain0") != null, "alarm: the well burns, the chains hang broken")
	check(not door("DL6").locked, "alarm: DL6 is not held")
	put(o + P.PT.reactor_entry, 0.0)
	await frames(20)
	check(pl.is_on_floor(), "alarm: standing at the entry")
	check(await walk_path(round_ring(90.0, 0.0) + [at(12.2, 0.0)], 0.7, 12.0, true), "alarm: entry to DL7 the short way (starboard-aft)")
	var door: Node = door("DL7")
	check(sees(door), "alarm: DL7 in sight from in front of it")
	await shoot_door(door)
	check(door.is_open, "alarm: DL7 opens to a shot")
	put(o + P.PT.reactor_entry, 0.0)
	await frames(10)
	check(await walk_path(round_ring(90.0, 360.0) + [at(12.2, 0.0)], 0.7, 12.0, true), "alarm: entry to DL7 the long way round (port, forward, starboard)")
	check(not await walk_to(o + Room.C, 0.6, 3.0), "alarm: still no way into the well")
	check(radius() > 6.3 and pl.global_position.y > o.y - 0.2, "alarm: stopped at the rail (radius %.2f)" % radius())
	pl.missiles = 0
	put(o + Room.STATION + Vector3(0, 0.1, 1.5), PI)
	await secs(0.6)
	check(pl.missiles == pl.max_missiles, "alarm: the arms locker still works")
