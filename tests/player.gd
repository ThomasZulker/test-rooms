extends TestBase
## The hunter: jump heights, turning, Prime-style free look, lock-on rules,
## shooting, scanning with retention, the ball, damage and dying.

const Dummy := preload("res://tests/lib/dummy_target.gd")

func target(p: Vector3, hp := 3, enemy := true, name_ := "TEST TARGET") -> Node3D:
	var t := StaticBody3D.new()
	t.set_script(Dummy)
	t.hp = hp
	t.as_enemy = enemy
	t.scan_name = name_
	t.position = p
	game.world.room_root("ta").add_child(t)
	return t

func apex(hold_frames: int) -> float:
	put(Vector3(0, 0.05, 0), 0.0)
	await seconds(0.3)
	var y0 := game.player.global_position.y
	press("jump")
	var top := 0.0
	for i in 90:
		if i == hold_frames:
			release("jump")
		await get_tree().physics_frame
		top = maxf(top, game.player.global_position.y - y0)
	release("jump")
	return top

func run() -> void:
	await start({"room": "ta"}, "res://tests/rooms")
	var p := game.player
	await seconds(0.4)

	# ---- jump: height follows how long B is held [TOM]
	var tap_h := await apex(2)
	var full_h := await apex(60)
	check(tap_h > 0.6 and tap_h < 1.0, "tap jump is a short hop (%.2f m)" % tap_h)
	check(full_h > 3.1 and full_h < 3.7, "held jump is the full height (%.2f m)" % full_h)

	# ---- B never moves the view [TOM, playtest v29: held B panned down, release snapped back]
	put(Vector3(0, 0.05, 0), 0.0)
	await seconds(0.3)
	var worst := 0.0
	for n in 3:
		press("jump")
		for i in 25:
			await get_tree().physics_frame
			worst = maxf(worst, absf(asin(clampf(-p.cam.global_basis.z.y, -1.0, 1.0))))
		release("jump")
		for i in 12:
			await get_tree().physics_frame
			worst = maxf(worst, absf(asin(clampf(-p.cam.global_basis.z.y, -1.0, 1.0))))
	check(worst < 0.01, "holding, releasing and spamming B never tilts the view (%.3f rad at most)" % worst)
	await until(func(): return p.is_on_floor(), 240)
	await seconds(0.3)

	# ---- walking: a slight turn does not slow you down [TOM, playtest v29]
	put(Vector3(8, 0.05, 9), 0.0)
	await seconds(0.3)
	press("move_forward", 0.85)
	press("move_left", 0.5)
	await seconds(0.8)
	var turn_walk := Vector2(p.velocity.x, p.velocity.z).length()
	release("move_forward")
	release("move_left")
	check(turn_walk > T.walk_speed - 0.3, "stick up and a little to the side still walks at full speed (%.1f of %.1f m/s)" % [turn_walk, T.walk_speed])
	check(absf(p.yaw) > 0.2, "and turns while it walks (%.2f rad)" % absf(p.yaw))
	await seconds(0.4)
	put(Vector3(8, 0.05, 9), 0.0)
	await seconds(0.2)
	press("move_forward", 0.5)
	await seconds(0.8)
	var slow_walk := Vector2(p.velocity.x, p.velocity.z).length()
	release("move_forward")
	check(slow_walk > 1.5 and slow_walk < T.walk_speed - 1.5, "half a push still walks slowly (%.1f m/s)" % slow_walk)
	await seconds(0.4)

	# ---- RT in mid-air keeps the jump's momentum; on the ground it stops you (as in Prime)
	put(Vector3(-8, 0.05, 8), 0.0)
	await seconds(0.2)
	press("move_forward")
	await seconds(0.5)
	press("jump")
	await frames(8)
	release("move_forward")
	press("free_aim")
	await frames(10)
	var air_v := Vector2(p.velocity.x, p.velocity.z).length()
	check(not p.is_on_floor() and air_v > T.walk_speed - 1.0, "RT in mid-air keeps the jump's momentum (%.1f m/s)" % air_v)
	release("jump")
	await until(func(): return p.is_on_floor(), 120)
	await seconds(0.4)
	check(Vector2(p.velocity.x, p.velocity.z).length() < 0.5, "on the ground RT stops you")
	release("free_aim")
	await seconds(0.5)

	# ---- turning: eases up to T.turn_speed
	put(Vector3(0, 0.05, 0), 0.0)
	await seconds(0.2)
	press("move_right")
	await seconds(1.0)
	release("move_right")
	near(-p.yaw, T.turn_speed, 0.3, "one second of full stick turns about turn_speed radians")
	await seconds(0.3)

	# ---- free look (hold RT): the stick sets an angle, relaxing returns to the horizon [P1]
	put(Vector3(0, 0.05, 0), 0.0)
	press("free_aim")
	press("move_back")              # inverted Y (default): pull back = look up
	await seconds(0.5)
	var up_half: float = p.pitch
	await seconds(1.5)
	var up_full: float = p.pitch
	check(up_half > 0.35, "free look rises quickly at first (%.0f deg in 0.5 s)" % rad_to_deg(up_half))
	check(up_full <= deg_to_rad(T.look_max_deg) + 0.001 and up_full > deg_to_rad(55), "and eases toward the look limit (%.0f deg)" % rad_to_deg(up_full))
	check(p.global_position.distance_to(Vector3(0, 0.05, 0)) < 0.2, "free look does not walk")
	release("move_back")
	await seconds(0.4)
	check(p.pitch < up_full - 0.5, "stick relaxed: the view heads back to level (%.0f deg after 0.4 s)" % rad_to_deg(p.pitch))
	await seconds(3.0)
	check(absf(p.pitch) < deg_to_rad(4), "and settles on the horizon (%.1f deg)" % rad_to_deg(p.pitch))
	# view lock: LT during free look holds the view [TOM]
	press("move_back")
	await seconds(0.6)
	release("move_back")
	press("lock")
	await frames(2)
	var held: float = p.pitch
	release("free_aim")
	await seconds(0.5)
	near(p.pitch, held, 0.01, "LT during free look holds the view, even after RT is let go")
	check(p.view_lock and p.lock_target == null, "and does not lock on to anything")
	release("lock")
	await seconds(0.5)
	check(absf(p.pitch) < 0.05, "releasing LT levels the view")

	# ---- LT during free look locks what is in the zone [TOM, playtest v29: could not lock things high up]
	put(Vector3(0, 0.05, 6), 0.0)
	var high_t := target(Vector3(0, 6.5, 0), 3)      # 6 m ahead, 39 degrees above the eye
	await frames(3)
	check(p.hover_target == null, "a target 39 degrees up is outside the lock zone of a level view")
	press("free_aim")
	press("move_back")
	await until(func(): return p.pitch > 0.6, 120)
	press("lock")
	await frames(3)
	check(p.lock_target == high_t and not p.view_lock, "look up at it with RT, press LT: it locks (before v30 this only held the view)")
	release("move_back")
	release("free_aim")
	await seconds(0.4)
	var hi_to := p.tpos(high_t) - p.eye_pos()
	near(p.pitch, asin(hi_to.y / hi_to.length()), 0.03, "and the lock holds after RT is let go")
	release("lock")
	high_t.queue_free()
	await seconds(0.6)
	# LT held with nothing there keeps looking for a target
	put(Vector3(0, 0.05, 6), 0.0)
	await frames(2)
	press("lock")
	await frames(6)
	check(p.lock_target == null and p.locking, "LT with nothing in the zone locks nothing")
	var late_t := target(Vector3(0, 1.5, 0), 3)
	await seconds(0.3)
	check(p.lock_target == late_t, "a target that comes into the zone while LT is held is picked up")
	release("lock")
	late_t.queue_free()
	await seconds(0.3)

	# ---- lock-on [P1 rules]
	put(Vector3(0, 0.05, 6), 0.0)
	var near_t := target(Vector3(2.5, 1.5, -1), 3)        # 7.4 m, off to the right
	var far_t := target(Vector3(0, 1.5, -8), 3)           # 14 m, dead ahead
	await frames(3)
	check(p.hover_target == near_t, "the nearest target in the zone is the candidate, not the centred one")
	press("lock")
	await frames(2)
	check(p.lock_target == near_t, "LT locks it")
	await seconds(0.3)
	var to := p.tpos(near_t) - p.eye_pos()
	near(wrapf(p.yaw - atan2(-to.x, -to.z), -PI, PI), 0.0, 0.01, "the view swings on and holds rigidly")
	var r0 := Vector2(to.x, to.z).length()
	press("move_right")
	await seconds(1.5)
	release("move_right")
	to = p.tpos(near_t) - p.eye_pos()
	near(Vector2(to.x, to.z).length(), r0, 0.35, "strafing circles the target at the same distance")
	check(p.global_position.distance_to(Vector3(0, 0.05, 6)) > 3.0, "and really moved")
	# fire: shots lead to the locked target
	for i in 3:
		await tap("fire")
		await seconds(0.25)
	await seconds(0.3)
	check(not is_instance_valid(near_t), "three locked shots destroy a 3 hp target")
	check(p.orbit_on and p.lock_target == null and p.locking, "the lock stays on the spot where it died (carcass orbit)")
	release("lock")
	await frames(3)
	check(not p.orbit_on, "until LT is released")
	# near tie: reticle decides
	put(Vector3(0, 0.05, 6), 0.0)
	var side_t := target(Vector3(3.0, 1.5, -7.5), 3)      # about as far as far_t, off-centre
	await frames(3)
	check(p.hover_target == far_t, "two targets about equally near: the one at the reticle wins")
	# lock again right after release cycles to the other one
	press("lock")
	await frames(2)
	release("lock")
	await frames(2)
	press("lock")
	await frames(2)
	check(p.lock_target == side_t, "pressing lock again moves to the next target")
	release("lock")
	side_t.queue_free()
	await frames(2)

	# ---- unlocked shot + aim assist, charged shot
	put(Vector3(0.4, 0.05, 6), 0.0)      # target slightly off the reticle
	await frames(2)
	await tap("fire")
	await seconds(0.5)
	check(far_t.hits.size() == 1 and far_t.hits[0][1] == "pulse", "an unlocked shot a few degrees off still lands (aim assist)")
	press("fire")
	await seconds(T.charge_time + 0.15)
	release("fire")
	await seconds(0.6)
	check(not is_instance_valid(far_t) or far_t.hits.size() == 2 and far_t.hits[1][2], "a charged shot lands as charged")

	# ---- missiles
	var m0: int = p.missiles
	var mt := target(Vector3(0, 1.5, -6), 50)
	put(Vector3(0, 0.05, 6), 0.0)
	await frames(2)
	await tap("missile")
	await seconds(0.7)
	check(p.missiles == m0 - 1 and mt.hits.size() >= 1 and mt.hits[0][1] == "missile", "a missile is spent and hits as a missile")
	# D-pad picks the beam
	await tap("beam_right")
	check(p.beam == 1, "D-pad right: the second beam (%s)" % p.BEAMS[1].name)
	await tap("beam_up")
	check(p.beam == 0, "D-pad up: back to the first")
	mt.queue_free()

	# ---- scan visor with retention [P1]
	var st := target(Vector3(0, 1.5, -2), 3, false, "SCAN THING")
	put(Vector3(0, 0.05, 6), 0.0)
	await frames(2)
	await tap("visor_scan")
	check(p.visor == "scan", "D-pad left: scan visor")
	press("lock")
	await seconds(T.scan_time * 0.5)
	release("lock")
	await frames(2)
	var kept: float = State.scan_progress.get("SCAN THING", 0.0)
	check(kept > 0.35 and kept < 0.65, "half a scan is remembered when you let go (%.2f)" % kept)
	press("lock")
	await seconds(T.scan_time * 0.5 + 0.2)
	check(game.scan_open and get_tree().paused, "the rest of the scan completes it and pauses the game")
	check(State.scanned.has("SCAN THING") and game.hud.scan_title == "SCAN THING", "the result is shown and logged")
	release("lock")
	await frames(3)
	check(not game.scan_open and not get_tree().paused, "letting go of LT closes it")
	await seconds(0.35)
	await tap("fire")
	var shots := game.world.fx.get_children().filter(func(n): return n.get_script() == Player.ShotScript)
	check(p.visor == "combat" and shots.is_empty(), "A leaves the scan visor without firing")
	st.queue_free()
	await seconds(0.3)

	# ---- scan zone: a thing well above the reticle is still picked up [TOM, playtest v29]
	var hi := target(Vector3(-8, 3.7, -2), 3, false, "HIGH THING")     # 15 degrees above a level view, away from the door
	put(Vector3(-8, 0.05, 6), 0.0)
	await frames(2)
	await tap("visor_scan")
	await frames(3)
	check(p.visor == "scan" and p.hover_target == hi, "scan visor: a thing 15 degrees above the reticle is in the scan zone")
	press("lock")
	await seconds(0.3)
	check(p.lock_target == hi, "and LT starts scanning it")
	release("lock")
	await seconds(0.35)
	await tap("fire")
	hi.queue_free()
	await seconds(0.3)

	# ---- morph ball
	put(Vector3(8, 0.05, 6), 0.0)
	await tap("morph")
	check(p.morphed and not p.ball_shape.disabled and p.stand_shape.disabled, "Y: morph ball")
	press("move_forward")
	await seconds(1.0)
	release("move_forward")
	check(p.global_position.z < 1.5, "the ball rolls forward (%.1f m in 1 s)" % (6.0 - p.global_position.z))
	await seconds(1.0)
	var bz: float = p.global_position.z
	press("move_back")
	await seconds(1.2)
	release("move_back")
	check(p.global_position.z > bz + 2.0, "pulling back rolls it toward the camera")
	check(absf(wrapf(p.ball_yaw, -PI, PI)) < 0.3, "and the camera did not flip round (ball_yaw %.2f)" % p.ball_yaw)
	await seconds(0.5)
	# A held side direction keeps the ball turning, on a wide floor put above the room for it.
	var plate := StaticBody3D.new()
	var plate_cs := CollisionShape3D.new()
	var plate_box := BoxShape3D.new()
	plate_box.size = Vector3(300, 1, 300)
	plate_cs.shape = plate_box
	plate.add_child(plate_cs)
	plate.position = Vector3(0, 39.5, 0)
	game.world.fx.add_child(plate)
	put(Vector3(8, 40.05, 6))
	await seconds(0.3)
	press("move_forward")
	await seconds(1.0)
	release("move_forward")
	press("move_left")
	var turned := [0.0, 0.0]
	var last := atan2(-p.velocity.x, -p.velocity.z)
	for i in 180:
		await get_tree().physics_frame
		var h := atan2(-p.velocity.x, -p.velocity.z)
		turned[0 if i < 60 else 1] += angle_difference(last, h)
		last = h
	release("move_left")
	check(turned[0] > 0.5 and turned[1] > 1.0, "stick held left: the ball turns left and keeps turning (%.0f deg in the first second, %.0f in the next two)" % [rad_to_deg(turned[0]), rad_to_deg(turned[1])])
	await seconds(0.5)
	put(Vector3(8, 0.05, 6))
	plate.queue_free()
	await seconds(0.5)
	# bomb jump
	var y0: float = p.global_position.y
	await tap("fire")
	var top := 0.0
	for i in 100:
		await get_tree().physics_frame
		top = maxf(top, p.global_position.y - y0)
	check(top > 0.8, "a bomb under the ball launches it (%.2f m)" % top)
	await tap("morph")
	check(not p.morphed, "Y again: stand up")

	# ---- damage [TOM]: beat, knockback, invincibility
	put(Vector3(0, 0.05, 0), 0.0)
	await seconds(0.3)
	p.hurt(10, p.global_position + Vector3(0, 0, -1))
	check(p.energy == T.base_energy - 10, "a hit costs energy")
	await frames(1)
	near(Vector2(p.velocity.x, p.velocity.z).length(), T.knockback, 1.0, "and knocks you back")
	p.hurt(10, p.global_position + Vector3(0, 0, -1))
	check(p.energy == T.base_energy - 10, "no second hit inside the invincibility window")
	await seconds(T.hurt_invuln + 0.1)
	p.hurt(10, p.global_position + Vector3(0, 0, -1))
	check(p.energy == T.base_energy - 20, "after it, hits land again")
	p.drain(30.0, 0.5)
	check(p.energy == T.base_energy - 35, "heat drains without a beat")
	# dying [TOM, playtest v29]: back to the last restore point, not the door of the room you died in
	check(game.restore.kind == "start" and game.restore.room == "ta", "a new game starts with a restore point")
	put(Vector3(4, 0.05, 4), 0.0)
	await seconds(1.0)
	game.set_flag("before_mark")
	p.missiles = 2
	p.energy = 30
	game.mark_checkpoint()
	check(game.restore.kind == "checkpoint" and game.hud.msg == "CHECKPOINT", "mark_checkpoint: a clear checkpoint, named on the HUD")
	game.set_flag("after_mark")
	p.missiles = 0
	put(Vector3(-6, 0.05, -6), 0.0)
	await seconds(0.3)
	p.hurt(500, p.global_position + Vector3(0, 0, -1))
	check(p.dead, "energy gone: down")
	check(await until(func(): return not p.dead and not p.cutscene, 600), "and put back")
	check(p.global_position.distance_to(Vector3(4, 0.05, 4)) < 1.0 and game.world.current == "ta", "at the checkpoint, not where you died")
	check(p.energy == p.max_energy and p.missiles == 2, "a checkpoint gives full energy and the missiles you had")
	check(game.flag("before_mark") and not game.flag("after_mark"), "the world is as it was at the checkpoint")
	check(game.hud.msg == "RETURNED TO CHECKPOINT", "and the HUD says so")
