extends "res://tests/pro_base.gd"
## Armory (lv_chapel), v3: the missile's lesson and the save station, the
## last room before the boss (Tom, playtest of v29: "There's no missile
## tutorial", "That's what the save rooms are for").
##  - nobody is in the room; one logbook entry; the gun's own scan
##  - the deck sentry does not fire at the door you come in by, nor at the
##    save station; beams and charged shots do nothing to it; two missiles do
##  - the hatch to the reactor (DL6) is locked while the gun stands
##  - the save station restores energy and missiles and saves; a death after
##    that comes back to it
##  - the alarm state

var o: Vector3

func L(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

func _ready() -> void:
	await start("lv_chapel")
	o = P.SHIP
	standard_checks("lv_chapel", [], [], ["DECK SENTRY"])      # the gun guards the reactor hatch, which is locked while it stands
	check(same_names(scan_names("lv_chapel"), ["DECK SENTRY", "LAST ENTRY"]), "two things to scan: the gun and one logbook terminal (found %s)" % str(scan_names("lv_chapel")))
	check(node("lv_chapel", "Cade") == null and get_tree().get_nodes_in_group("actors").is_empty(), "nobody is in the room")
	# ---- in from the hull breach ----
	put(L(-6.3, 0.1, -74), -PI / 2)
	await frames(40)
	check(pl.is_on_floor() and absf(pl.global_position.y - o.y) < 0.2, "start: on the floor inside DL5")
	var gun: Node = node("lv_chapel", "Sentry")
	var st: Node = node("lv_chapel", "SaveStation")
	check(gun != null and sees(gun), "the deck sentry is in sight from the door")
	var e0: int = pl.energy
	await secs(4.0)
	check(gun != null and not gun.seen and pl.energy == e0, "four seconds in the doorway: the gun has not woken and nothing was fired")
	var d6: Node = door("DL6")
	check(d6.is_locked(), "the reactor hatch (DL6) is locked while the gun stands")
	# ---- to the save station without waking the gun ----
	pl.energy = 30
	pl.missiles = 1
	check(await walk_path([L(-1.2, 0, -70.8), L(-1.0, 0, -65.5), L(0, 0, -63.6)], 0.5, 9.0), "walk from the door to the save station, round the benches")
	await secs(0.6)
	check(not gun.seen, "... and the gun still has not woken")
	check(st.saves == 1 and pl.energy == pl.max_energy and pl.missiles == pl.max_missiles, "the station restores energy (%d) and missiles (%d) and saves" % [pl.energy, pl.missiles])
	check(g.restore.get("kind", "") == "save" and g.restore.get("room", "") == "lv_chapel", "a death from here on comes back to the save station (restore point: %s in %s)" % [g.restore.get("kind", "?"), g.restore.get("room", "?")])
	var log: Node = node("lv_chapel", "LastLog")
	put(L(-4.6, 0.1, -68.2), PI / 2)
	await frames(10)
	check(log != null and sees(log), "the last logbook entry's terminal is on the wall by the door, in sight")
	# ---- the gun: beams do nothing, missiles do ----
	put(L(0, 0.1, -73.5), 0.0)
	await frames(10)
	check(sees(gun) and gun.aim_pos().distance_to(pl.eye_pos()) < 8.5, "walk up the hall: the gun is %.1f m off, in sight" % gun.aim_pos().distance_to(pl.eye_pos()))
	check(sees(st), "... and the save station's light is in sight behind you, down the hall")
	await secs(0.5)
	check(gun.seen, "... and it wakes")
	var hp0: float = gun.hp
	check(await shoot(gun, "fire", 3), "lock on to the gun and fire the beam")
	check(is_instance_valid(gun) and gun.hp == hp0, "three beam shots do nothing to it")
	await charge_shoot(gun)
	check(is_instance_valid(gun) and gun.hp == hp0, "a charged shot does nothing to it")
	check(pl.energy > 0, "still standing")
	pl.energy = pl.max_energy
	await shoot(gun, "missile", 1)
	check(is_instance_valid(gun) and not gun.dead and gun.hp < hp0, "one missile hurts it (hp %s of %s)" % [str(gun.hp) if is_instance_valid(gun) else "-", str(hp0)])
	await shoot(gun, "missile", 1)
	await secs(0.6)
	check(not is_instance_valid(gun) or gun.dead, "the second missile breaks it")
	check(g.flag("lv_gun_dead"), "the gun's death sets lv_gun_dead")
	check(not d6.is_locked(), "the reactor hatch is unlocked")
	put(L(0, 0.1, -80.4), 0.0)
	await frames(10)
	check(await shoot_door(d6), "... and opens to a shot")
	# ---- the room rebuilt after the gun is gone ----
	g.world.reload("lv_chapel")
	await frames(10)
	check(node("lv_chapel", "Sentry") == null, "rebuilt with lv_gun_dead: no gun")
	check(node("lv_chapel", "SaveStation") != null, "rebuilt: the save station is still there")
	# ---- running dry: the station gives missiles back, as often as you like ----
	pl.missiles = 0
	put(L(0, 0.1, -67.5), PI)
	await frames(10)
	check(await walk_to(L(0, 0, -63.6), 0.4, 5.0), "walk into the light again")
	await secs(0.4)
	check(pl.missiles == pl.max_missiles, "out of missiles: the station gives them back (%d)" % pl.missiles)
	g.queue_free()
	await frames(5)

	# ---- alarm state: the way back through on the clock ----
	await start("lv_chapel", {"lv_escape": true, "lv_gun_dead": true, "lv_boss_dead": true})
	standard_checks("lv_chapel")
	check(node("lv_chapel", "Sentry") == null, "alarm: no gun")
	check(node("lv_chapel", "Fire") != null, "alarm: fire in the hall")
	put(L(0, 0.1, -81.6), PI)
	await frames(10)
	check(await walk_path([L(-1.3, 0, -79.5), L(-1.5, 0, -75), L(-6.2, 0, -74)], 0.5, 8.0), "alarm: walk from the reactor hatch to DL5")
	finish()
