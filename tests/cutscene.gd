extends TestBase
## Cutscenes (engine/cutscene.gd): a short scene plays its steps in order with
## the player frozen and the HUD hidden, both come back after, and holding B
## skips the rest but still runs every "call" that was left.

var seen := {"done": 0, "calls": []}

func run() -> void:
	await start({"room": "ta"}, "res://tests/rooms")
	var p := game.player
	await seconds(0.4)
	put(Vector3(-8, 0.05, 8), 0.0)
	await seconds(0.3)
	var at := p.global_position

	# ---- a scene played to its end
	var cs := Cutscene.new()
	game.add_child(cs)
	cs.finished.connect(func(): seen.done += 1)
	check(not cs.running and not p.cutscene and p.cam.current and game.hud.visible, "before: the player has the camera and the HUD")
	var t0 := Time.get_ticks_msec()
	cs.play([
		{"cam": [at + Vector3(4, 3, 4), at]},
		{"say": "Test line.", "who": "VOICE", "t": 0.5},
		{"move": [at + Vector3(-4, 2, 4), at], "t": 0.5},
		{"call": func(): seen.calls.append("a")},
		{"wait": 0.3},
	])
	await frames(10)
	check(cs.running and p.cutscene, "playing: player.cutscene is set")
	check(cs.cam.current and not p.cam.current, "the scene's camera is the one drawing")
	check(cs.cam.global_position.distance_to(at + Vector3(4, 3, 4)) < 0.01, "cam: it cut to the first shot")
	check(cs.line == "Test line." and cs.who == "VOICE", "say: the line and its speaker are up")
	check(not game.hud.visible, "the HUD is hidden")
	press("move_forward")
	await tap("fire")
	await tap("morph")
	await frames(20)
	release("move_forward")
	check(p.global_position.distance_to(at) < 0.05 and not p.morphed and game.world.fx.get_child_count() == 0, "the player is frozen: stick, A and Y do nothing")
	check(seen.calls.is_empty(), "the call waits its turn")
	await frames(24)
	check(cs.line == "" and cs.cam.global_position.distance_to(at + Vector3(4, 3, 4)) > 0.2, "move: after the line the camera glides")
	check(await until(func(): return seen.done == 1, 240), "the scene ends by itself")
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	check(took > 1.2 and took < 2.2, "after its 1.3 s of steps (%.2f s)" % took)
	check(seen.calls == ["a"], "call: ran once")
	check(not cs.running and not cs.skipped and not p.cutscene and p.cam.current and not cs.cam.current and game.hud.visible, "after: controls, camera and HUD are back")
	press("move_forward")
	await seconds(0.5)
	release("move_forward")
	check(p.global_position.distance_to(at) > 1.0, "and the player walks again")
	await seconds(0.4)

	# ---- hold B to skip
	at = p.global_position
	seen.calls.clear()
	t0 = Time.get_ticks_msec()
	cs.play([
		{"cam": [at + Vector3(4, 3, 4), at]},
		{"call": func(): seen.calls.append("first")},
		{"say": "A long line nobody will read to the end.", "t": 6.0},
		{"call": func(): seen.calls.append("middle")},
		{"move": [at + Vector3(-4, 2, 4), at], "t": 6.0},
		{"say": "Another.", "who": "VOICE", "t": 6.0},
		{"call": func(): seen.calls.append("last")},
	])
	await frames(20)
	await tap("jump", 12)
	await frames(30)
	check(cs.running and cs.line != "", "a tap of B does not skip")
	press("jump")
	check(await until(func(): return seen.done == 2, 120), "holding B ends the scene")
	took = (Time.get_ticks_msec() - t0) / 1000.0
	check(took < 3.0 and cs.skipped, "long before its 18 s are up (%.2f s)" % took)
	check(seen.calls == ["first", "middle", "last"], "every call still ran, in order %s" % str(seen.calls))
	check(not p.cutscene and p.cam.current and game.hud.visible and cs.line == "", "controls, camera and HUD are back")
	await frames(20)
	release("jump")
	check(p.is_on_floor() and absf(p.global_position.y - at.y) < 0.05, "the held B did not turn into a jump")

	# ---- the one-line form, and a scene cut short by its node being freed
	seen.calls.clear()
	await Cutscene.run([{"call": func(): seen.calls.append("run")}, {"wait": 0.2}])
	check(seen.calls == ["run"] and not p.cutscene and p.cam.current, "Cutscene.run plays a scene and waits for it")
	cs.play([{"say": "Cut short.", "t": 6.0}])
	await frames(10)
	check(p.cutscene, "a third scene is playing")
	cs.queue_free()
	await frames(3)
	check(not p.cutscene and p.cam.current and game.hud.visible, "freeing the node in mid-scene hands the controls back")
