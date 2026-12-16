extends Node
## Prologue run-through (cutscenes skipped by holding B). Ship: tutorial
## lessons in order, crates, hold lockdown, duct bomb jump, chaplains, grapple,
## heat, Thurible fight, escape (timeout restart, then gunship). Planet: yard,
## sanctum, ritual, the fall (powers lost), wake in the Landing Hall.
var room: Node
var frame := 0
var step := 0
var wait_until := 0
var dir: Node
var e0 := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	load("res://scripts/room3d.gd").start_prologue = true
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _put(p: Vector3) -> void:
	room.player.global_position = p
	room.player.velocity = Vector3.ZERO

func _kids(id: String, prop: String) -> Array:
	var out := []
	if room.rooms.has(id):
		for c in room.rooms[id].get_children():
			if c.get(prop) != null:
				out.append(c)
	return out

func _skip(w := 150) -> int:
	Input.action_press("jump")
	return w

func _physics_process(_d: float) -> void:
	frame += 1
	if frame > 30000:
		print("TIMEOUT state=", dir.state if dir else "?", " lesson=", dir.lesson if dir else "?"); get_tree().quit()
	if frame < wait_until:
		return
	step += 1
	var w := 1
	var pl = room.player
	match step:
		1:
			for c in room.get_children():
				if c.get("state") != null: dir = c
			print("start: room=", room.current, " missiles=", pl.missiles, " powers on=", pl.powers.keys().filter(func(k): return pl.powers[k]))
			w = _skip()
		2: Input.action_release("jump"); w = 10
		3:
			print("after intro: state=", dir.state, " lesson=", dir.lesson, " tip=", pl.hud.tip)
			_put(Vector3(-400, 0.1, -2)); w = 5
		4:
			print("moved: lesson=", dir.lesson)
			var crates := _kids("sh_dock", "look")
			print("dock crates=", crates.size())
			for c in crates: c.hit(1, "pulse")
			w = 5
		5:
			print("crates broken: lesson=", dir.lesson, " orbs=", _kids("sh_dock", "base_y").size())
			_put(Vector3(-400, 3.1, -7.5)); w = 5
		6:
			print("on gantry: lesson=", dir.lesson)
			for c in _kids("sh_dock", "on_scanned"): c.scan_done()
			w = 5
		7:
			print("scanned: hatch=", room.flag("sh_hatch"), " lesson=", dir.lesson)
			room.doors["DS1"].hit(1, "pulse"); w = 10
		8:
			print("DS1 open=", room.doors["DS1"].is_open)
			# Knocked straight back out of the door: it must not lock you out.
			_put(Vector3(-400, 3.1, -12)); w = 10
		9:
			_put(Vector3(-400, 3.1, -7)); w = 160
		10:
			print("knocked back out: DS1 locked=", room.doors["DS1"].locked, " open=", room.doors["DS1"].is_open)
			room.doors["DS1"].hit(1, "pulse")
			print("reopened=", room.doors["DS1"].is_open)
			_put(Vector3(-400, 3.1, -16)); w = 30
		11:
			print("hold: room=", room.current, " lesson=", dir.lesson, " DS1 locked=", room.doors["DS1"].locked, " foes=", dir._hold_foes().size())
			room.doors["DS2"].hit(1, "pulse")
			print("DS2 open while foes live=", room.doors["DS2"].is_open)
			e0 = pl.energy; w = 240
		12:
			print("hold fight 4 s: energy ", e0, " -> ", pl.energy)
			for f in dir._hold_foes():
				if f.scan_name != "BULWARK TURRET": f.hit(99, "missile")
			w = 10
		13:
			print("only turret: lesson=", dir.lesson, " tip=", pl.hud.tip)
			for f in dir._hold_foes(): f.hit(99, "missile")
			w = 30
		14:
			print("hold clear=", room.flag("sh_hold_clear"), " DS1 locked=", room.doors["DS1"].locked, " lesson=", dir.lesson)
			pl.energy = 99
			room.doors["DS2"].hit(1, "pulse"); w = 10
		15: _put(Vector3(-400, 3.1, -43)); w = 20
		16:
			print("duct: room=", room.current, " lesson=", dir.lesson)
			_put(Vector3(-400, 3.1, -47.5)); w = 5
		17:
			print("past debris: lesson=", dir.lesson)
			for c in room.rooms["sh_duct"].get_children():
				if c.get("need") == "bomb": c.hit(2, "bomb")
			w = 5
		18:
			print("grate: lesson=", dir.lesson)
			Input.action_press("morph"); w = 2
		19: Input.action_release("morph"); _put(Vector3(-400, 3.05, -52.4)); pl.ball_cam = Vector3(-400, 4.5, -48.4); w = 30
		20:
			print("morphed=", pl.morphed, " at ", pl.global_position.snapped(Vector3(0.01, 0.01, 0.01)))
			Input.action_press("fire"); w = 2
		21: Input.action_release("fire"); w = 52
		22: Input.action_press("move_forward"); w = 60
		23:
			Input.action_release("move_forward")
			print("bomb jump: pos=", pl.global_position.snapped(Vector3(0.01, 0.01, 0.01)), " lesson=", dir.lesson)
			_put(Vector3(-400, 4.0, -58.8)); w = 5
		24:
			Input.action_press("morph"); w = 2
		25: Input.action_release("morph"); w = 30
		26:
			print("stood up: morphed=", pl.morphed)
			room.doors["DS3"].hit(1, "pulse"); w = 10
		27: _put(Vector3(-400, 4.0, -63)); w = 20
		28:
			print("deck: room=", room.current, " lesson=", dir.lesson, " chaplains=", _kids("sh_deck", "alert").size())
			e0 = pl.energy; w = 300
		29:
			var ch := _kids("sh_deck", "alert")
			print("chaplains 5 s: alert=", ch.map(func(c): return c.alert), " energy ", e0, " -> ", pl.energy)
			for c in ch: c.hit(99, "pulse")
			pl.energy = 99
			w = 600
		30:
			print("logs: lesson=", dir.lesson)
			var gp = null
			for c in room.rooms["sh_deck"].get_children():
				if c.has_method("grapple_point"): gp = c
			_put(Vector3(-400, 4.0, -75.5)); pl.velocity = Vector3(0, 9, -4); pl.yaw = 0.0
			Input.action_press("lock"); w = 8
			set_meta("gp", gp)
		31:
			pl.lock_target = get_meta("gp")
			Input.action_press("move_forward"); w = 70
		32:
			# Release at the far end of the swing (as a player would).
			if not (pl.grappling and pl.global_position.z < -82.0 and pl.velocity.z > -0.8) and not has_meta("waited"):
				if frame - wait_until > 200:
					set_meta("waited", true)
				step -= 1
				return
			print("grapple: grappling=", pl.grappling, " pos=", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " vz=%.1f" % pl.velocity.z)
			Input.action_release("lock"); w = 60
		33:
			Input.action_release("move_forward")
			print("after swing: pos=", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " on floor=", pl.is_on_floor(), " lesson=", dir.lesson)
			_put(Vector3(-400, 4.0, -95)); w = 5
		34:
			room.doors["DS4"].hit(1, "pulse"); w = 10
		35: _put(Vector3(-400, 4.0, -110)); e0 = pl.energy; w = 120
		36:
			print("engine: room=", room.current, " lesson=", dir.lesson, " energy ", e0, " -> ", pl.energy, " (varia)")
			_put(Vector3(-400, 4.0, -127)); room.doors["DS5"].hit(1, "pulse"); w = 10
		37: _put(Vector3(-400, 4.0, -134.5)); w = 20
		38:
			print("core: state=", dir.state, " cutscene=", pl.cutscene)
			w = _skip(200)
		39:
			Input.action_release("jump")
			var b = dir._boss
			print("boss: active=", b.active, " vents=", b.vents.size(), " DS5 locked=", room.doors["DS5"].locked, " tip=", pl.hud.tip)
			e0 = pl.energy; w = 600
		40:
			var b = dir._boss
			print("boss 10 s: energy ", e0, " -> ", pl.energy, " slam_state=", b.slam_state)
			b.body.hit(5, "missile")
			print("core hit in phase 1: hp=", b.hp)
			for v in b.vents.duplicate(): v.hit(99, "pulse")
			w = 10
		41:
			var b = dir._boss
			print("phase=", b.phase, " tip=", pl.hud.tip)
			for i in 12: b.body.hit(4, "missile")
			print("core hp after 9+ missiles: ", b.hp)
			pl.energy = 99; w = 150
		42:
			print("boss dead: state=", dir.state, " flag=", room.flag("sh_boss_dead"))
			w = _skip(300)
		43:
			Input.action_release("jump")
			print("escape: state=", dir.state, " timer=%.1f" % dir.timer, " escape flag=", room.flag("sh_escape"), " DS5 locked=", room.doors["DS5"].locked)
			dir.timer = 0.3; w = 200
		44:
			print("after timeout: state=", dir.state, " room=", room.current, " timer=%.1f" % dir.timer, " boss rebuilt=", room.rooms["sh_core"].get_node_or_null("Boss") != null)
			room.travel("sh_dock", Vector3(-400, 0.1, 7), PI); w = 120
		45:
			print("dock: room=", room.current, " state=", dir.state)
			w = _skip(400)
		46:
			Input.action_release("jump"); w = 200
		47:
			print("planet: state=", dir.state, " room=", room.current, " loaded=", room.rooms.keys())
			w = _skip(300)
		48:
			Input.action_release("jump"); w = 30
		49:
			print("yard: state=", dir.state, " urns=", _kids("pro_yard", "look").size())
			room.taken["pro_yard:pro_bomb"] = true
			_put(Vector3(306, 0.2, -37)); room.doors["DP1"].hit(1, "pulse"); w = 10
		50: _put(Vector3(306, 0.2, -43)); w = 30
		51:
			print("sanctum: room=", room.current, " state=", dir.state)
			w = _skip(200)
		52:
			Input.action_release("jump")
			print("after ritual: state=", dir.state)
			pl.recoil = 0.1; w = 1000
		53:
			print("end: state=", dir.state, " room=", room.current, " loaded=", room.rooms.keys(), " energy=", pl.energy, " ev_sandstorm=", room.flag("ev_sandstorm"))
			print("powers on=", pl.powers.keys().filter(func(k): return pl.powers[k]))
			print("PROLOGUE TEST DONE"); get_tree().quit()
	wait_until = frame + w
