extends "res://tests/pro_base.gd"
## Reactor (lv_reactor), v3: the prologue's boss, the Core Leech, built to
## Tom's notes on the v29 boss ("way too difficult for the first boss
## battle", "no idea what's going on", "no health bar", "Why is it narrating").
##  1 the room and the rules: asleep until you are on the ring, a health bar
##    from the moment it wakes, the eye always a target, beams hurt it,
##    missiles count double, nothing is ever said
##  2 the fight by a player who circles: never hit
##  3 the fight by a player who stands still and only taps fire: still wins
##  4 the alarm state: the way to the spine
const Room := preload("res://scripts/prologue/rooms/lv_reactor.gd")

var o: Vector3 = P.SHIP

func at(r: float, deg: float, y := 0.1) -> Vector3:
	return o + Room.pol(r, deg, y)

func radius() -> float:
	var d: Vector3 = pl.global_position - (o + Room.C)
	return Vector2(d.x, d.z).length()

func round_ring(a: float, b: float) -> Array:
	var pts := []
	var n := int(absf(b - a) / 22.5)
	for i in n + 1:
		var deg := a + (b - a) * float(i) / n
		var near_pier := absf(wrapf(deg - 45.0, -45.0, 45.0)) < 12.0
		pts.append(at(7.7 if near_pier else 10.0, deg))
	return pts

func leech() -> Node:
	var n: Node = node("lv_reactor", "Leech")
	return n if n != null and is_instance_valid(n) and not n.dead else null

func _ready() -> void:
	max_frames = 60000
	start_at = o + P.PT.reactor_entry        # not the middle of the room: that is where the boss sits
	await rules()
	await fight(true)
	await fight(false)
	await alarm()
	finish()

# ---------------------------------------------------------------- 1
func rules() -> void:
	print("-- the room and the rules")
	await start("lv_reactor")
	standard_checks("lv_reactor")
	var boss := leech()
	check(boss != null and boss.global_position.distance_to(o + Room.C) < 0.1, "the Core Leech sits on the core in the middle of the well")
	check(same_names(scan_names("lv_reactor"), ["CORE LEECH"]), "one thing to scan: the boss (found %s)" % str(scan_names("lv_reactor")))
	put(o + P.PT.reactor_entry, 0.0)
	await frames(20)
	check(pl.is_on_floor(), "standing inside DL6")
	check(boss != null and sees(boss), "the boss is in sight from the hatch")
	var e0: int = pl.energy
	await secs(4.0)
	check(not boss.awake and boss.shots == 0 and pl.energy == e0, "four seconds in the hatchway: it has not woken and nothing was fired")
	check(g.hud.boss_name == "", "no health bar before the fight")
	check(door("DL7").is_locked(), "the hatch to the spine (DL7) is locked until the escape")
	check(await walk_to(at(10.5, 90.0), 0.6, 5.0), "walk out onto the ring")
	await secs(0.4)
	check(boss.awake, "on the ring it wakes")
	check(g.hud.boss_name == "CORE LEECH" and absf(g.hud.boss_frac - 1.0) < 0.01, "the health bar is up, full, with its name (%s)" % g.hud.boss_name)
	check(g.hud.tip == "" and g.hud.msg_shown == "" and g.hud.msg_queue.is_empty(), "nothing is said: no prompt, no message (tip '%s', message '%s')" % [g.hud.tip, g.hud.msg_shown])
	var t0: int = boss.shots
	await secs(1.2)
	check(boss.shots == t0, "its first bolt is not fired for over a second after it wakes")
	# ---- what hurts it ----
	pl.energy = pl.max_energy
	var hp0: float = boss.hp
	check(await shoot(boss, "fire", 1), "lock on to it from the ring")
	check(boss.hp == hp0 - 1, "one beam shot on the eye: 1 of %d (%s -> %s)" % [boss.max_hp, str(hp0), str(boss.hp)])
	check(g.hud.boss_frac < 1.0, "the bar shows it (%.3f)" % g.hud.boss_frac)
	hp0 = boss.hp
	await charge_shoot(boss)
	check(boss.hp == hp0 - 5, "press and hold fire: the shot that leaves on the press, 1, and the charged shot, 4 (%s -> %s)" % [str(hp0), str(boss.hp)])
	hp0 = boss.hp
	await shoot(boss, "missile", 1)
	await frames(20)
	check(boss.hp == hp0 - 6, "a missile: 6 (%s -> %s)" % [str(hp0), str(boss.hp)])
	# ---- the tell ----
	pl.energy = pl.max_energy
	var saw_tell := 0.0
	var s0: int = boss.shots
	for i in 400:
		await frames(1)
		if boss.state == &"charge":
			saw_tell += 1.0 / 60.0
		if boss.shots > s0:
			break
	check(saw_tell > 0.8, "the eye swells for %.1f s before each bolt" % saw_tell)
	g.queue_free()
	await frames(5)

# ---------------------------------------------------------------- 2, 3
## circle true: hold the lock, strafe round the ring, tap fire (what the
## fight teaches). false: stand where you came in, hold the lock, tap fire.
func fight(circle: bool) -> void:
	print("-- the fight, real input only: %s" % ("circling" if circle else "standing still"))
	await start("lv_reactor")
	put(at(7.7, 90.0), 0.0)
	await frames(30)
	var boss := leech()
	var e0: int = pl.energy
	var m0: int = pl.missiles
	var t := 0.0
	var frame := 0
	press("lock")
	if circle:
		press("move_left")
	while t < 150.0 and leech() != null and not pl.dead:
		frame += 1
		t += 1.0 / 60.0
		if circle:
			var r := radius()      # keep to the lane by the rail, inside the piers
			if r > 8.0:
				Input.action_press("move_forward")
				Input.action_release("move_back")
			elif r < 7.2:
				Input.action_press("move_back")
				Input.action_release("move_forward")
			else:
				Input.action_release("move_forward")
				Input.action_release("move_back")
		if pl.lock_target == null and frame % 30 == 0:
			face(boss.aim_pos())
		if frame % 15 == 0:
			Input.action_press("fire")
		elif frame % 15 == 4:
			Input.action_release("fire")
		await frames(1)
	release_all()
	await frames(30)
	var won: bool = leech() == null and not pl.dead
	var who := "circling, beam only" if circle else "standing still, beam only"
	check(won, "%s: the boss dies (after %.0f s, %d bolts fired at you)" % [who, t, boss.shots if is_instance_valid(boss) else -1])
	check(pl.missiles == m0, "... without a single missile")
	if circle:
		check(pl.energy >= e0 - 8, "... and a player who keeps moving is hit once at most (energy %d -> %d)" % [e0, pl.energy])
		check(t < 60.0, "... in under a minute (%.0f s)" % t)
	else:
		check(pl.energy > 0, "... and even a player who never moves survives (energy %d -> %d)" % [e0, pl.energy])
	check(g.flag("lv_boss_dead"), "its death sets lv_boss_dead")
	await secs(2.0)
	check(g.hud.boss_name == "", "the health bar goes when it is dead")
	g.queue_free()
	await frames(5)

# ---------------------------------------------------------------- 4
func alarm() -> void:
	print("-- the alarm state")
	await start("lv_reactor", {"lv_escape": true, "lv_boss_dead": true, "lv_gun_dead": true})
	standard_checks("lv_reactor")
	check(node("lv_reactor", "Leech") == null, "alarm: the boss is gone")
	check(node("lv_reactor", "WellFire") != null, "alarm: the well burns")
	check(not door("DL6").is_locked() and not door("DL7").is_locked(), "alarm: both hatches are open to you")
	put(o + P.PT.reactor_entry, 0.0)
	await frames(20)
	check(pl.is_on_floor(), "alarm: standing at the entry")
	check(await walk_path(round_ring(90.0, 0.0) + [at(12.2, 0.0)], 0.7, 12.0, true), "alarm: entry to DL7 the short way (starboard-aft)")
	var d7: Node = door("DL7")
	check(sees(d7), "alarm: DL7 in sight from in front of it")
	await shoot_door(d7)
	check(d7.is_open, "alarm: DL7 opens to a shot")
	put(o + P.PT.reactor_entry, 0.0)
	await frames(10)
	check(await walk_path(round_ring(90.0, 360.0) + [at(12.2, 0.0)], 0.7, 14.0, true), "alarm: entry to DL7 the long way round (port, forward, starboard)")
	check(not await walk_to(o + Room.C, 0.6, 3.0), "alarm: no way into the well")
	check(radius() > 6.3 and pl.global_position.y > o.y - 0.2, "alarm: stopped at the rail (radius %.2f)" % radius())
