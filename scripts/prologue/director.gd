extends Node
## THE PROLOGUE'S DIRECTOR (CLAUDE PROPOSAL on Tom's canon). Started by the
## engine from Game.boot (scripts/prologue/boot.gd). It owns everything that is
## not a room: the opening card, the tutorial tips, Warden Oss on the radio,
## the sanctuary scene, the boss's entrance, the escape and its clock, the
## scene outside the ship, the ritual, the fall and the waking. Every word it
## shows is in scripts/prologue/script.gd.
##
## Flags it sets (the rooms read them, see pro_rooms.gd): lv_met, lv_taken,
## lv_escape, ba_seen, prologue_done.
##
## How it is built:
##  * It looks nodes up afresh every time (rooms are rebuilt on a death and
##    when the story changes them) and never keeps one across a frame.
##  * A scene is a coroutine between _begin() and _end(): the player has no
##    control, `scene` names it, and holding the jump button skips to its end
##    state. Everything a scene changes for good is done after its last wait,
##    so a skipped scene leaves the same world behind.
##  * Things that happen while the player has control (the ritual in the
##    furnace sanctum) are small state machines stepped from _physics_process,
##    so a rebuilt room or a walk back out of the door cannot strand them.
##  * NO LOCKOUTS: nothing here locks a door. The scenes only ever set flags
##    that open doors.

const P := preload("res://scripts/prologue/pro_rooms.gd")
const S := preload("res://scripts/prologue/script.gd")
const Boot := preload("res://scripts/prologue/boot.gd")
const Screen := preload("res://scripts/prologue/screen.gd")
const Th := preload("res://scripts/prologue/things.gd")

const ESCAPE_T := 240.0            # seconds on the clock
const ORBIT_ROOM := "pro_orbit"
const WAKE_STAND_IN := "pro_wake"  # until the world design's dc_wake exists
const CHAPEL_NEAR := 3.6           # this close to Cade and the scene begins
const SKIP_HOLD := 0.7

## Tests: no opening scene, and every wait in a scene is this many times shorter.
static var quick := false
static var haste := 1.0

var game: Node
var ui: Control
var cam: Camera3D
var scene := ""                    # the scene that is running ("" = the player has control)
var skip := false
var timer := -1.0                  # the escape clock (< 0: not running)

var _can_skip := false
var _hold := 0.0
var _said := {}
var _room := ""
var _room_t := 0.0
var _flag_t := {}                  # flag -> seconds since it was set (while this director has been running)
var _tip := ""
var _boss_seen := false
var _dead_t := 0.0
var _quake_t := 9.0
var _cam_look := Vector3.ZERO
var _track: Node3D
var _tw: Tween
var _rit: Array = []
var _rit_i := -1
var _rit_t := 0.0
var _rit_form := 0.0
var _armed := false
var _armed_t := 0.0
var _ended := false

class Stub:
	var o := Vector3.ZERO
	var root: Node
	var room_id := ""

func _ready() -> void:
	if game == null:
		game = Game.inst
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = Control.new()
	ui.set_script(Screen)
	layer.add_child(ui)
	cam = Camera3D.new()
	cam.near = 0.2
	cam.far = 9000.0
	add_child(cam)
	State.flag_changed.connect(_on_flag)
	game.world.room_entered.connect(_on_room)
	State.logbook["ledger_7781"] = S.ledger_entry(S.LEDGER_OPEN)
	_room = game.world.current
	_rit = _ritual_steps()
	if _room == "lv_bay" and not quick:
		_scene_intro.call_deferred()
	elif _room == "lv_bay":
		_radio("bay_start")

# ================================================================ helpers
func wake_room() -> String:
	return "dc_wake" if RoomDB.has("dc_wake") else WAKE_STAND_IN

## The player's position in the current room's own frame.
func _lp() -> Vector3:
	return game.player.global_position - P.origin(game.world.current)

func _node(room_id: String, n: String) -> Node:
	var r: Node = game.world.room_root(room_id)
	return r.get_node_or_null(n) if r != null and is_instance_valid(r) else null

func _radio(key: String) -> void:
	if _said.has(key):
		return
	_said[key] = true
	for l: String in S.RADIO.get(key, []):
		_say(S.OSS, l)

## A spoken line. In play it goes on the visor's own comms box. In a scene with
## the bars up the HUD is hidden, so it goes on the director's screen instead.
func _say(who: String, text: String) -> void:
	if game.hud.visible:
		game.hud.radio(who, text, Screen.line_time(text))
	else:
		ui.say(who, text)

func _talking() -> bool:
	return ui.talking() or game.hud.radio_text != "" or not game.hud.radio_queue.is_empty()

## Every line showing or waiting is dropped.
func _hush() -> void:
	ui.clear_lines()
	game.hud.clear_radio()

func _set_tip(id: String) -> void:
	_tip = id
	game.hud.tip = S.tip(id, Controls.using_pad) if id != "" else ""

func _since(flag: String) -> float:
	return _flag_t.get(flag, INF)

func _on_flag(n: String, value: bool) -> void:
	if not value:
		return
	_flag_t[n] = 0.0
	match n:
		"lv_power": _radio("nave_power")
		"lv_hold_trap": _radio("hold_trap")
		"lv_hold_clear": _radio("hold_clear")

func _on_room(id: String, _first: bool) -> void:
	_room = id
	_room_t = 0.0
	if scene != "":
		return
	var esc: bool = game.flag("lv_escape")
	match id:
		"lv_nave":
			if not esc: _radio("nave_enter")
		"lv_hold":
			if not esc: _radio("hold_enter")
		"lv_crawl":
			if not esc: _radio("crawl_enter")
		"lv_breach":
			if not esc: _radio("breach_enter")
		"lv_reactor":
			if not esc and not game.flag("lv_boss_dead"): _radio("reactor_enter")
		"lv_bay":
			if esc: _radio("bay_escape")

# ---------------------------------------------------------------- scenes: the frame
func _begin(n: String, bars := true, can_skip := true, keep_lines := false) -> void:
	scene = n
	skip = false
	_hold = 0.0
	_can_skip = can_skip
	if not keep_lines:
		_hush()                          # a scene's own lines must not wait behind the radio
	elif bars:
		# The HUD is about to be hidden: carry its comms lines over to the screen.
		var h: Node = game.hud
		if h.radio_text != "":
			ui.say(h.radio_speaker, h.radio_text, maxf(h.radio_t, 1.6))
		for e: Array in h.radio_queue:
			ui.say(e[0], e[1], e[2])
		h.clear_radio()
	game.player.cutscene = true
	game.player.clear_targets()
	_set_tip("")
	if bars:
		game.hud.visible = false
		ui.bars(true)
	ui.hint(S.keyed("Hold {jump}: skip", Controls.using_pad) if can_skip else "")

func _end() -> void:
	ui.bars(false)
	ui.hint("")
	game.hud.visible = true
	_cam_off()
	if _tw and _tw.is_valid():
		_tw.kill()
	game.player.cutscene = false
	game.player.fire_block_t = 0.3
	scene = ""
	skip = false

## Wait t seconds of game time. Ends early when the scene is skipped.
func _wait(t: float, can_skip := true) -> void:
	var left := t * haste
	while left > 0.0:
		if can_skip and skip:
			return
		await get_tree().process_frame
		if not get_tree().paused:
			left -= get_process_delta_time()

func _line(who: String, text: String) -> void:
	if skip:
		return
	_say(who, text)
	await _wait(Screen.line_time(text) + 0.25)
	if skip:
		_hush()

func _process(delta: float) -> void:
	if scene != "" and _can_skip and not skip:
		_hold = _hold + delta if Input.is_action_pressed("jump") else 0.0
		if _hold >= SKIP_HOLD:
			skip = true
			_hush()
	if cam.current:
		if _track != null and is_instance_valid(_track):
			_cam_look = _track.global_position
		if cam.global_position.distance_to(_cam_look) > 0.01:
			cam.look_at(_cam_look)

# ---------------------------------------------------------------- scenes: camera
## Cut the director's camera to a shot (world coordinates).
func _shot(pos: Vector3, look: Vector3, fov := 55.0) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_track = null
	cam.global_position = pos
	_cam_look = look
	cam.fov = fov
	cam.look_at(look)
	cam.make_current()
	game.player.cam.visible = false          # hides the arm cannon, which hangs on the player's camera

## Move the shot over secs seconds.
func _dolly(pos: Vector3, look: Vector3, secs: float) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(cam, "global_position", pos, secs * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tw.tween_property(self, "_cam_look", look, secs * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _cam_off() -> void:
	_track = null
	var pl: Node = game.player
	if is_instance_valid(pl) and pl.cam != null:
		pl.cam.visible = true
		pl.cam.make_current()

## Turn the player's own view (first person scenes) to yaw / pitch over secs.
func _view(yaw: float, pitch: float, secs: float) -> void:
	var pl: Node = game.player
	var to: float = pl.yaw + wrapf(yaw - pl.yaw, -PI, PI)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pl, "yaw", to, secs * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(pl, "pitch", pitch, secs * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _view_at(world: Vector3, secs: float) -> void:
	var d: Vector3 = world - game.player.eye_pos()
	_view(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()), secs)

## Put the player in another room at once (the screen is black when this is called).
func _goto(room_id: String, pos: Vector3, yaw: float) -> void:
	var pl: Node = game.player
	pl.clear_targets()
	pl.global_position = pos
	pl.velocity = Vector3.ZERO
	pl.yaw = yaw
	pl.pitch = 0.0
	pl.reset_camera()
	game.world.start(room_id)
	game.check = {"room": room_id, "pos": pos, "yaw": yaw}
	pl.spawn = pos
	_room = room_id
	_room_t = 0.0

## After a room was rebuilt around the player: if something now stands where
## the player is, move to the nearest of `spots` (world) that is free.
func _unstick(spots: Array) -> void:
	var pl: CharacterBody3D = game.player
	if not _blocked(pl, pl.global_position):
		return
	var best := Vector3.INF
	for s: Vector3 in spots:
		if not _blocked(pl, s) and (best == Vector3.INF or s.distance_to(pl.global_position) < best.distance_to(pl.global_position)):
			best = s
	if best != Vector3.INF:
		pl.global_position = best
		pl.velocity = Vector3.ZERO

func _blocked(pl: CharacterBody3D, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = T.radius - 0.05
	cap.height = T.height - 0.2
	q.shape = cap
	q.transform = Transform3D(Basis(), at + Vector3(0, T.height / 2.0 + 0.1, 0))
	q.exclude = [pl.get_rid()]
	q.collision_mask = pl.collision_mask
	return not pl.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# ================================================================ frame
func _physics_process(delta: float) -> void:
	if scene != "" or game == null or not is_instance_valid(game.player):
		return
	var pl: Node = game.player
	if pl.dead or pl.cutscene:
		return
	_room_t += delta
	for f: String in _flag_t:
		_flag_t[f] += delta
	var id: String = game.world.current
	var p := _lp()
	var esc: bool = game.flag("lv_escape")
	# ---- the story's triggers ----
	if game.flag("lv_boss_dead") and not esc and id.begins_with("lv_"):
		_dead_t += delta
		if _dead_t > 2.6:
			_scene_escape()
			return
	match id:
		"lv_bay":
			if not esc:
				if p.z < 18.0 and _seals_left() > 0:
					_radio("bay_seals")
			else:
				var b: Vector3 = P.PT.bay_board
				if Vector2(p.x - b.x, p.z - b.z).length() < 2.2 and absf(p.y - b.y) < 2.0 and pl.is_on_floor():
					_scene_orbit()
					return
		"lv_chapel":
			if not esc and not game.flag("lv_taken") and _node("lv_chapel", "Cade") != null:
				var c: Vector3 = P.PT.chapel_cade
				if Vector2(p.x - c.x, p.z - c.z).length() < CHAPEL_NEAR and p.y < 1.0 and pl.is_on_floor() and not pl.morphed:
					_scene_chapel()
					return
		"lv_reactor":
			var boss: Node = _node("lv_reactor", "Thurible")
			if boss != null and not boss.dead and not _boss_seen:
				boss.auto_wake = false
				if p.z < -89.2 and pl.is_on_floor():
					_scene_boss()
					return
		"lv_spine":
			if esc and p.z > -41.0 and p.y > 4.0:
				_radio("spine_window")
		"ba_flue":
			if _room_t > 9.0:
				_radio("flue_enter")
		"ba_sanctum":
			_ritual(delta, p)
	if scene != "":
		return                           # a trigger above just began a scene
	if id == wake_room() and game.flag("prologue_done") and not _ended and (_room_t > 45.0 or State.logbook.has("seabed_lamp")):
		_ended = true
		ui.note(S.NOTES.end, 7.0)
	_escape_tick(delta)
	var want := _want_tip(id, p, esc)
	if want != _tip:
		_set_tip(want)

func _seals_left() -> int:
	var n := 0
	for i in 3:
		if not State.is_taken("lv_bay:seal%d" % i):
			n += 1
	return n

# ---------------------------------------------------------------- tips
## The tutorial prompt for where the player is and what is still to do.
func _want_tip(id: String, p: Vector3, esc: bool) -> String:
	var pl: Node = game.player
	match id:
		"lv_bay":
			if esc:
				return "escape_run" if _room_t < 6.0 else ""
			if game.flag("lv_bay_open"):
				var d: Node = game.world.doors.get("DL1")
				return "bay_hatch" if d != null and is_instance_valid(d) and not d.is_open else ""
			if p.z > 24.0 and _seals_left() == 3 and not State.is_taken("lv_bay:cycle"):
				return "bay_turn"
			if not State.is_taken("lv_bay:seal0") or not State.is_taken("lv_bay:seal1"):
				return "bay_lock"
			if not State.is_taken("lv_bay:seal2"):
				return "bay_look"
			return "bay_scan"
		"lv_nave":
			if esc:
				return ""
			if not game.flag("lv_power"):
				return "nave_dark"
			return "nave_port" if _since("lv_power") < 14.0 and not State.visited.has("lv_hold") else ""
		"lv_hold":
			if esc:
				return ""
			if game.flag("lv_hold_clear"):
				return "hold_out" if _since("lv_hold_clear") < 9.0 else ""
			var fight: Node = _node("lv_hold", "HoldFight")
			if fight != null and fight.fighting:
				return "hold_wave%d" % clampi(fight.wave, 1, 3)
			return "hold_crates" if _room_t < 12.0 else ""
		"lv_crawl":
			if not pl.morphed:
				if p.y < -5.5 and p.z > -54.0 and p.x < -22.0:
					return "crawl_ball"
				return ""
			if not State.is_taken("lv_crawl:grate1"):
				return "crawl_bomb" if p.x < -26.0 else ""
			if p.y < -5.55 and (p.x < -29.4 or p.z < -54.0):
				return "crawl_jump"
			if p.x > -12.4 and p.z < -57.0:
				return "crawl_stand"
			return ""
		"lv_breach":
			if esc or pl.grappling:
				return ""
			if p.x > -30.0 and p.z > -73.0:
				return "breach_swing"                       # deck A
			if p.x < -29.4 and p.z < -74.0:
				return "breach_heat" if p.z > -86.0 else "breach_swing"      # island B
			return ""
		"lv_reactor":
			var boss: Node = _node("lv_reactor", "Thurible")
			if boss != null and boss.active and boss.vents.size() == 3:
				return "reactor_boss"
			return "escape_run" if esc and _since("lv_escape") < 8.0 else ""
		"lv_spine":
			if not esc:
				return ""
			if p.z < -92.4:
				return "spine_shutter" if not State.is_taken("lv_spine:shutter") else ""
			if p.z > -82.5 and p.z < -75.0 and not pl.grappling:
				return "spine_swing"
			if p.z > -66.0 and p.z < -59.6 and not pl.morphed:
				return "spine_jam"
			return ""
		"ba_flue":
			return "flue_down" if _room_t < 10.0 else ""
		"ba_sanctum":
			if _armed:
				return "sanctum_fire"
			return "sanctum_watch" if _rit_i >= 1 and pl.visor != "scan" and not State.logbook.has("sanctum_fire") else ""
	if id == wake_room():
		return "wake_heavy" if _room_t < 10.0 else ""
	return ""

# ================================================================ the opening
func _scene_intro() -> void:
	_begin("intro")
	var o: Vector3 = P.SHIP
	ui.black(1.0)
	_shot(o + Vector3(7.5, 4.6, 10.5), o + Vector3(0, 2.4, 26.0), 50.0)
	await _wait(0.8)
	if not skip:
		ui.card(S.LEDGER_OPEN)
	await _wait(8.0)
	ui.card_hide()
	await _wait(0.5)
	# The hangar: the gunship on its pad, the bay mouth, the planet.
	ui.black(0.0, 2.2 * haste)
	_dolly(o + Vector3(4.6, 3.4, 15.0), o + Vector3(0, 2.2, 27.0), 8.0)
	await _wait(6.5)
	if not skip:
		ui.black(1.0, 0.5 * haste)
		await _wait(0.6)
	ui.reset()
	ui.black(1.0)
	ui.black(0.0, 0.9 * haste)
	_end()
	_radio("bay_start")

# ================================================================ the sanctuary
func _scene_chapel() -> void:
	_begin("chapel")
	var o: Vector3 = P.SHIP
	var pl: Node = game.player
	game.set_flag("lv_met")
	var cade: Node = _node("lv_chapel", "Cade")
	var brand: Node = _node("lv_chapel", "Brand")
	var cade_at: Vector3 = o + P.PT.chapel_cade
	var door_at: Vector3 = o + Vector3(0, 0, -84)
	var readers: Array = []
	# ---- the hunter stops; he gets up ----
	var meet: Vector3 = o + P.PT.chapel_meet + Vector3(0, 0.05, 0)
	if not skip:
		create_tween().tween_property(pl, "global_position", meet, 1.1 * haste).set_trans(Tween.TRANS_SINE)
		_view_at(cade_at + Vector3(0, 1.3, 0), 1.1)
	await _wait(1.3)
	if not skip and cade != null:
		cade.kneel(false)
		await _wait(0.9)
		cade.face(pl.global_position)
		_view_at(cade_at + Vector3(0, 1.6, 0), 0.8)
	await _wait(0.9)
	await _line(S.CHAPEL.cade_1[0], S.CHAPEL.cade_1[1])
	# ---- he lifts his seal to leave with the hunter; every hatch aboard lets go ----
	if not skip:
		ui.note(S.NOTES.seal_lifted, 3.2)
		game.shake(0.08, 0.5)
		if cade != null and brand != null:
			cade.face(o + Vector3(0, 0, -78.4))
		await _wait(0.9)
		if cade != null and brand != null:                     # he takes up the tablet
			brand.reparent(cade)
			create_tween().tween_property(brand, "position", Vector3(0.28, 1.12, -0.34), 0.5 * haste)
		await _wait(0.6)
	# ---- the hatch behind him opens: the Readers ----
	var d: Node = game.world.doors.get("DL6")
	if not skip and d != null and is_instance_valid(d):
		game.world.request_open(d)
		var root: Node = game.world.room_root("lv_chapel")
		var stub := Stub.new()
		stub.o = o
		stub.root = root
		stub.room_id = "lv_chapel"
		var from := [Vector3(0, 0, -87.6), Vector3(-1.1, 0, -89.2), Vector3(1.1, 0, -89.2)]
		var to := [Vector3(0, 0, -80.9), Vector3(-1.5, 0, -79.5), Vector3(1.5, 0, -79.5)]
		for i in 3:
			var r: Node3D = Th.actor(stub, from[i], PI, "reader", "SceneReader%d" % i)
			r.scannable = false
			readers.append(r)
		var t := 0.0
		while t < 3.0 and not d.is_open and not skip:           # the room beyond is still being built
			await _wait(0.1)
			t += 0.1
		_view_at(door_at + Vector3(0, 1.7, 0), 1.0)
		if cade != null:
			cade.face(door_at)
		for i in 3:
			readers[i].walk_to(o + to[i], 2.0 / haste)
		t = 0.0
		while t < 3.6 and not skip:
			if is_instance_valid(d):
				d.open_t = 0.0                                  # held open while they come through
			await _wait(0.1)
			t += 0.1
	if not readers.is_empty() and is_instance_valid(readers[0]) and readers[0].flare_m != null:
		readers[0].flare_m.emission_energy_multiplier = 4.0
	await _line(S.CHAPEL.reader[0], S.CHAPEL.reader[1])
	# ---- they take him; he turns back ----
	if not skip and readers.size() == 3 and cade != null:
		readers[1].walk_to(cade_at + Vector3(-0.85, 0, -0.5), 2.2 / haste)
		readers[2].walk_to(cade_at + Vector3(0.85, 0, -0.5), 2.2 / haste)
		await _wait(1.3)
		cade.face(pl.global_position)
		_view_at(cade_at + Vector3(0, 1.5, 0), 0.7)
		await _wait(0.5)
	await _line(S.CHAPEL.cade_2[0], S.CHAPEL.cade_2[1])
	# ---- the lead Reader's staff: the visor whites out ----
	if not skip and not readers.is_empty() and is_instance_valid(readers[0]):
		_view_at(readers[0].global_position + Vector3(0, 2.0, 0), 0.6)
		var fm: StandardMaterial3D = readers[0].flare_m
		if fm != null:
			create_tween().tween_property(fm, "emission_energy_multiplier", 30.0, 0.8 * haste)
		await _wait(0.8)
		ui.flash(Color(1.0, 0.9, 0.75, 1.0), 1.4)
		game.shake(0.35, 0.8)
	ui.black(1.0, 0.25 * haste)
	await _wait(0.5, false)
	# ---- end state (also after a skip): he is gone, the hatch is free ----
	for r in readers:
		if is_instance_valid(r):
			r.queue_free()
	game.set_flag("lv_taken")
	game.world.reload("lv_chapel")
	d = game.world.doors.get("DL6")
	if d != null and is_instance_valid(d) and d.is_open:
		d.close_now()
		game.world.door_closed(d)
	pl.global_position = meet
	pl.velocity = Vector3.ZERO
	pl.yaw = 0.0
	pl.pitch = 0.95
	State.logbook["ledger_7781"] = S.ledger_entry(S.LEDGER_OPEN + S.LEDGER_TAKEN.slice(1))
	ui.reset()
	await _wait(1.2)
	if not skip:
		ui.card(S.LEDGER_TAKEN)
	await _wait(4.6)
	ui.card_hide()
	ui.black(0.0, 2.2 * haste)
	_view(0.0, 0.0, 2.6)
	await _wait(2.7, false)
	_end()
	game.checkpoint()
	_radio("chapel_after")

# ================================================================ the Thurible
func _scene_boss() -> void:
	_begin("boss", true, true, true)
	_boss_seen = true
	var c: Vector3 = P.SHIP + P.PT.reactor_centre
	var pl: Node = game.player
	_view_at(c + Vector3(0, 4.6, 0), 0.6)
	await _wait(0.5)
	_shot(c + Vector3(3.5, 1.3, 11.0), c + Vector3(0, 5.2, 0), 62.0)
	_dolly(c + Vector3(-2.5, 2.2, 9.2), c + Vector3(0, 4.6, 0), 5.5)
	await _wait(1.0)
	var boss: Node = _node("lv_reactor", "Thurible")
	if boss != null:
		boss.wake()
	if not skip:
		ui.note("THE THURIBLE", 3.4)
	await _wait(3.6)
	boss = _node("lv_reactor", "Thurible")
	if boss != null:
		boss.auto_wake = true
		boss.wake()
	pl.pitch = 0.0
	_end()

# ================================================================ the escape
func _scene_escape() -> void:
	_begin("escape", false, false)
	game.shake(0.5, 3.2)
	ui.note(S.NOTES.contain, 4.5)
	await _wait(1.3, false)
	ui.flash(Color(1.0, 0.94, 0.86, 1.0), 1.3)
	game.set_flag("lv_escape")
	var id: String = game.world.current
	game.world.reload(id)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var o: Vector3 = P.SHIP
	_unstick([o + P.PT.reactor_entry, o + Vector3(11.0, 0.1, -100.0), o + Vector3(-11.0, 0.1, -100.0), o + Vector3(0, 0.1, -111.0), game.check.get("pos", game.player.global_position)])
	timer = ESCAPE_T
	game.hud.timer_label = S.NOTES.timer
	game.hud.timer = timer
	_quake_t = 7.0
	_end()
	game.checkpoint()
	_radio("escape")

func _escape_tick(delta: float) -> void:
	if timer < 0.0:
		return
	timer -= delta
	game.hud.timer = maxf(timer, 0.0)
	_quake_t -= delta
	if _quake_t <= 0.0:
		_quake_t = randf_range(7.0, 15.0) * (0.6 if timer < 60.0 else 1.0)
		game.shake(randf_range(0.1, 0.28), randf_range(0.6, 1.3))
	if timer <= 0.0:
		_scene_lost()

## The clock ran out: the ship breaks up with you in it. Back to the Crossing,
## at the spine hatch, with a full clock.
func _scene_lost() -> void:
	_begin("lost", false, false)
	timer = -1.0
	game.hud.timer = -1.0
	game.shake(0.5, 1.5)
	ui.flash(Color(1.0, 0.95, 0.9, 1.0), 0.8)
	ui.black(1.0, 0.5 * haste)
	await _wait(0.6, false)
	ui.note(S.NOTES.lost, 3.0)
	_goto("lv_reactor", P.SHIP + Vector3(10.5, 0.1, -100.0), -PI / 2.0)
	var pl: Node = game.player
	if pl.morphed:
		pl.revive()
	pl.heal(pl.max_energy)
	pl.refill_missiles(pl.max_missiles)
	await _wait(2.6, false)
	ui.black(0.0, 0.9 * haste)
	timer = ESCAPE_T
	game.hud.timer = timer
	_end()

# ================================================================ outside the ship
func _scene_orbit() -> void:
	_begin("orbit")
	timer = -1.0
	game.hud.timer = -1.0
	var o: Vector3 = P.ORBIT
	ui.flash(Color(1.0, 0.95, 0.9, 1.0), 0.5)
	ui.black(1.0, 0.5 * haste)
	await _wait(0.7, false)
	_goto(ORBIT_ROOM, o + P.PT.orbit_park, 0.0)
	await get_tree().physics_frame
	var ship: Node3D = _node(ORBIT_ROOM, "Palmer")
	var gs: Node3D = _node(ORBIT_ROOM, "Gunship")
	var fore: Node3D = ship.get_node("Fore") if ship != null else null
	var aft: Node3D = ship.get_node("Aft") if ship != null else null
	var hold: Node3D = ship.get_node("Hold") if ship != null else null
	var sp: Node = _node(ORBIT_ROOM, "Space")
	if ship != null and not skip:
		_orbit_fires(ship)
		# Shot 1: she is burning along the keel; the gunship comes away from the stern toward us.
		_shot(o + Vector3(250, 60, 520), o + Vector3(20, 0, 0), 40.0)
		_dolly(o + Vector3(210, 44, 470), o + Vector3(0, 0, 0), 8.0)
		create_tween().tween_property(gs, "position", o + Vector3(215, 34, 400), 7.5 * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		gs.look_at_from_position(gs.global_position, o + Vector3(215, 34, 400))
		ui.black(0.0, 1.2 * haste)
		await _wait(2.0)
		_boom(ship, Vector3(-60, -10, 20), 110.0)
		game.shake(0.12, 0.6)
		await _wait(1.6)
		await _line(S.OSS, S.RADIO.orbit_1[0])
		# Shot 2: she breaks; the sleeper hold comes away whole and falls north.
		_shot(o + Vector3(-190, 95, 380), o + Vector3(-30, 30, 0), 36.0)
		_boom(ship, Vector3(0, 0, 10), 170.0)
		game.shake(0.3, 1.2)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(fore, "position", Vector3(-46, -34, 0), 11.0 * haste).set_ease(Tween.EASE_IN)
		tw.tween_property(fore, "rotation", Vector3(0.1, 0.05, 0.42), 11.0 * haste).set_ease(Tween.EASE_IN)
		tw.tween_property(aft, "position", Vector3(34, -18, -10), 11.0 * haste).set_ease(Tween.EASE_IN)
		tw.tween_property(aft, "rotation", Vector3(-0.2, -0.06, -0.3), 11.0 * haste).set_ease(Tween.EASE_IN)
		tw.tween_property(hold, "position", hold.position + Vector3(-70, -240, -520), 11.0 * haste).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(hold, "rotation", Vector3(0.0, 0.5, -0.22), 11.0 * haste)
		for n: String in ["Glow", "Trail"]:
			var g: MeshInstance3D = hold.get_node_or_null(n)
			if g != null and g.material_override != null:
				tw.tween_property(g.material_override, "albedo_color:a", 0.95, 3.0 * haste)
		await _wait(1.4)
		_track = hold
		await _wait(2.4)
		_boom(ship, Vector3(70, -6, 16), 140.0)
		await _wait(3.4)
		# Shot 3: the gunship, the planet coming up; Oss and the gate.
		_track = null
		ship.visible = false                                   # nothing left to mark
		gs.position = o + Vector3(240, 20, 300)
		gs.rotation = Vector3(-0.3, 0.2, 0.0)
		_shot(gs.position + Vector3(4.5, 3.6, 15.0), gs.position + Vector3(-6.0, -6.0, -40.0), 58.0)
		_dolly(gs.position + Vector3(2.0, 3.0, 11.0), gs.position + Vector3(-6.0, -8.0, -40.0), 9.0)
		if sp != null:
			create_tween().tween_property(sp, "burn", 0.35, 8.0 * haste)
		await _line(S.OSS, S.RADIO.orbit_2[0])
		await _line(S.OSS, S.RADIO.orbit_2[1])
		if not skip:
			ui.card(S.LEDGER_GATE, true, "l")
		await _wait(4.4)
		ui.card_hide()
		await _wait(0.6)
	_said["orbit_1"] = true
	_said["orbit_2"] = true
	ui.reset()
	ui.black(1.0, 0.6 * haste)
	await _wait(0.8, false)
	State.logbook["ledger_7781"] = S.ledger_entry(S.LEDGER_OPEN + S.LEDGER_TAKEN.slice(1) + S.LEDGER_GATE.slice(1))
	_cam_off()
	_goto("ba_flue", P.pt("ba_flue", "flue_start"), 0.0)
	var pl: Node = game.player
	pl.heal(pl.max_energy)
	pl.refill_missiles(pl.max_missiles)
	await _wait(1.0, false)
	ui.note("WHITEWALL", 4.0)
	ui.black(0.0, 1.6 * haste)
	_end()

func _orbit_fires(ship: Node3D) -> void:
	for half: Node in [ship.get_node("Fore"), ship.get_node("Aft")]:
		for f: Node in half.get_children():
			if not f.has_meta("base"):
				continue
			var base: Vector3 = f.get_meta("base")
			var tw := f.create_tween().set_loops()
			var a := 0.35 + fmod(float(f.get_meta("phase")), 0.3)
			tw.tween_property(f, "scale", base * 1.35, a).set_trans(Tween.TRANS_SINE)
			tw.tween_property(f, "scale", base * 0.8, a * 1.3).set_trans(Tween.TRANS_SINE)

## An explosion seen from far off: an additive glow that swells and dies.
func _boom(ship: Node3D, at: Vector3, size: float) -> void:
	if skip:
		return
	for k in 2:
		var b: MeshInstance3D = BeamFX.sprite(ship, Color(1.0, 0.95, 0.8, 1.0) if k == 0 else Color(1.0, 0.5, 0.15, 0.8), size * (0.25 if k == 0 else 0.4), "sprite", true)
		b.position = at
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "scale", Vector3.ONE * size * (1.0 if k == 0 else 1.7), (0.5 + 0.9 * k) * haste).set_ease(Tween.EASE_OUT)
		tw.tween_property(b.material_override, "albedo_color:a", 0.0, (0.9 + 1.2 * k) * haste).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(b.queue_free)

# ================================================================ the furnace sanctum
## The Circle's report, as timed steps. t = seconds after the step before.
func _ritual_steps() -> Array:
	var out: Array = [{"t": 1.4, "form": 0.14, "ft": 5.0}]
	var wait := 2.6
	var f := 0.14
	for l: Array in S.RITUAL:
		var st := {"t": wait, "who": l[0], "text": l[1]}
		if l[0] == S.CIRCLE:
			f += 0.11
			st["surge"] = true
			st["form"] = f
			st["ft"] = 2.5
		out.append(st)
		wait = Screen.line_time(l[1]) + 0.5
	out.append({"t": wait + 0.8, "big": S.KING_MORE, "surge": true, "form": 0.74, "ft": 3.0, "toll": 0.45, "shake": 0.25})
	wait = 4.4
	var first := true
	for l: Array in S.RITUAL_BELL:
		var st := {"t": wait, "who": l[0], "text": l[1]}
		if first:
			st["toll"] = 1.0
			st["form"] = 1.0
			st["ft"] = 7.0
			first = false
		if l[0] == S.CIRCLE:
			st["surge"] = true
		out.append(st)
		wait = Screen.line_time(l[1]) + 0.5
	out.append({"t": wait, "arm": true})
	return out

func _ritual(delta: float, p: Vector3) -> void:
	if game.flag("ba_seen"):
		return
	var rit: Node = _node("ba_sanctum", "Ritual")
	if rit == null:
		return
	if _rit_i < 0:
		if p.z > -23.6 or p.y < -31.5:
			return                                           # not out on the balcony yet
		_rit_i = 0
		_rit_t = 0.0
	if absf(rit.formed() - _rit_form) > 0.3 and not rit.busy():   # the room was built again: catch its fire up
		rit.form(_rit_form, 0.8)
	if _armed:
		_armed_t += delta
		var pl: Node = game.player
		var fired: bool = (Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("missile")) and pl.visor == "combat" and not pl.morphed
		if (fired and p.z < -23.0) or _armed_t > 18.0:
			_scene_fall()
		return
	_rit_t += delta
	var st: Dictionary = _rit[_rit_i]
	if _rit_t < float(st.t) * haste:
		return
	_rit_t = 0.0
	_rit_i += 1
	if st.has("who"):
		_say(st.who, st.text)
	if st.has("big"):
		ui.big(st.big, 3.4)
	if st.has("surge"):
		rit.surge()
	if st.has("form"):
		_rit_form = st.form
		rit.form(st.form, st.ft * haste)
	if st.has("toll"):
		rit.toll(st.toll)
	if st.has("shake"):
		game.shake(st.shake, 1.6)
	if st.has("arm"):
		_armed = true
		_armed_t = 0.0
	if _rit_i >= _rit.size():
		_rit_i = _rit.size() - 1

# ================================================================ the fall
func _scene_fall() -> void:
	_begin("fall", false, false)
	_armed = false
	var pl: Node = game.player
	var rit: Node = _node("ba_sanctum", "Ritual")
	game.set_flag("ba_seen")
	_hush()
	game.shake(0.18, 2.6)
	if rit != null:
		rit.turn_to(pl.eye_pos())
		_view_at(rit.head_pos(), 1.3)
	await _wait(2.0, false)
	ui.big(S.KING_KNOWS, 3.8)
	await _wait(3.3, false)
	rit = _node("ba_sanctum", "Ritual")
	if rit != null:
		rit.blast_at(pl.global_position + Vector3(0, 0.9, 0))
	await _wait(0.8, false)
	ui.flash(Color(1.0, 0.82, 0.5, 1.0), 2.4)
	game.shake(0.5, 2.6)
	game.hud.hurt()
	_strip()
	rit = _node("ba_sanctum", "Ritual")
	if rit != null:
		rit.collapse_balcony()
	var hold: Node = _node("ba_sanctum", "BalconyHold")
	if hold != null:
		hold.enabled = false
	_view(pl.yaw, 1.1, 1.0)
	await _wait(1.05, false)
	ui.black(1.0, 0.4 * haste)
	await _wait(0.45, false)
	# ---- black: the sea ----
	var wr := wake_room()
	var at: Vector3 = RoomDB.meta(wr).get("spawn", {}).get("pos", P.pt(WAKE_STAND_IN, "wake_start"))
	var yaw: float = RoomDB.meta(wr).get("spawn", {}).get("yaw", 0.0)
	_goto(wr, at, yaw)
	pl.pitch = 1.05
	State.logbook["ledger_7781"] = S.ledger_entry(S.LEDGER_OPEN + S.LEDGER_TAKEN.slice(1) + [S.LEDGER_DEAD[3]])
	await _wait(2.2, false)
	ui.card(S.LEDGER_DEAD)
	await _wait(7.0, false)
	ui.card_hide()
	await _wait(1.6, false)
	game.set_flag("prologue_done")
	ui.black(0.0, 4.5 * haste)
	_view(yaw, 0.0, 5.0)
	await _wait(4.6, false)
	_end()
	game.checkpoint()
	game.save_game()

## The fire takes everything that was bolted on. What the believers made, the
## beam and the visor, is all that is left (Tom's canon).
func _strip() -> void:
	var pl: Node = game.player
	for k: String in pl.powers.keys():
		if not (k in Boot.KEPT) and pl.powers[k]:
			pl.set_power(k, false, false)
	pl.missiles = 0
	pl.energy = mini(pl.energy, 12)
	ui.loss(S.NOTES.stripped)
	for s: Array in S.STRIPPED:
		await _wait(0.4, false)
		ui.loss(s[1])
