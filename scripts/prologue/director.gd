extends Node
## THE PROLOGUE'S DIRECTOR (v3, SILENT; CLAUDE PROPOSAL on Tom's canon).
## Started by the engine from Game.boot (scripts/prologue/boot.gd). It owns
## everything that is not a room: the opening shots, the tutorial prompts,
## the little scene that lights the hatch locks, the boss's entrance, the
## escape and its clock, the scenes outside the ship, and the waking.
##
## TOM'S RULES (playtest of v29, 2026-12-18), which this file exists to keep:
##  * NOBODY TALKS TO THE PLAYER. No radio, no voice, no dialogue box, no
##    narration. Every scene is silent. You are not told why you are here.
##  * THE TUTORIAL IS PROMPTS: one short line in the visor's prompt box, one
##    idea at a time, the button first. A prompt goes the moment the thing is
##    done. The game SHOWS what to do (it lights up, the camera looks at it).
##  * The story is in the logbook entries only (lore.gd).
## Every word this file can show is in scripts/prologue/script.gd.
##
## Flags it sets (the rooms read them, see pro_rooms.gd): lv_escape,
## prologue_done. In game.taken: "lv_bay:shown" (the locks have lit up).
##
## How it is built:
##  * It looks nodes up afresh every time (rooms are rebuilt on a death and
##    when the story changes them) and never keeps one across a frame.
##  * It reads the story from the flags every frame and never from what it
##    remembers having done, so it can be started in the middle (a loaded
##    save) and it survives the engine putting the player back after a death.
##  * A scene is a coroutine between _begin() and _end(): the player has no
##    control, `scene` names it, and holding the jump button skips to its end
##    state. Everything a scene changes for good is done after its last wait,
##    so a skipped scene leaves the same world behind.
##  * NO LOCKOUTS: nothing here locks a door. It only ever sets flags that
##    open doors.

const P := preload("res://scripts/prologue/pro_rooms.gd")
const S := preload("res://scripts/prologue/script.gd")
const Boot := preload("res://scripts/prologue/boot.gd")
const Screen := preload("res://scripts/prologue/screen.gd")

const ESCAPE_T := 240.0            # seconds on the clock
const ORBIT_ROOM := "pro_orbit"
const WAKE_STAND_IN := "pro_wake"  # until the world design's dc_wake exists
const SKIP_HOLD := 0.7
const STUCK_T := 7.0               # the escape has no prompts unless you stand this long at an obstacle
const MOVE_ENOUGH := 2.5           # metres walked before the first prompt gives way to the next
const BOSS_LINE := -89.2           # this far into the reactor and the boss wakes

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
var _ended := false
var _moved := 0.0                  # metres walked in the hangar so far
var _last_p := Vector3.INF
var _zone := ""                    # the escape obstacle the player is standing at
var _zone_t := 0.0
var _was_dead := false
var _end_t := 0.0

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
	game.restored.connect(_on_restored)
	_room = game.world.current
	if game.flag("prologue_done"):
		_ended = true                    # a save from after the end: nothing left to direct
		game.retire_director.call_deferred()
		return
	if game.flag("lv_escape"):
		_start_clock()                   # started in the middle of the escape: a full clock
	if _room == ORBIT_ROOM:
		if quick:
			_to_hangar.call_deferred()
		else:
			_scene_intro.call_deferred()

# ================================================================ helpers
func wake_room() -> String:
	return "dc_wake" if RoomDB.has("dc_wake") else WAKE_STAND_IN

## The player's position in the current room's own frame.
func _lp() -> Vector3:
	return game.player.global_position - P.origin(game.world.current)

func _node(room_id: String, n: String) -> Node:
	var r: Node = game.world.room_root(room_id)
	return r.get_node_or_null(n) if r != null and is_instance_valid(r) else null

func _door(id: String) -> Node:
	var d: Node = game.world.doors.get(id)
	return d if d != null and is_instance_valid(d) else null

func _set_tip(id: String) -> void:
	_tip = id
	game.hud.tip = S.tip(id, Controls.using_pad) if id != "" else ""

func _since(flag: String) -> float:
	return _flag_t.get(flag, INF)

## A silent restore point: a death from here on comes back to this moment
## (the engine's card says "Returning to the checkpoint"). The save station
## in the armory is the one the player is shown; these are the safety net
## under it, so that dying never costs more than the room you died in.
func _mark() -> void:
	game.mark_checkpoint("")

func _on_flag(n: String, value: bool) -> void:
	if not value:
		return
	_flag_t[n] = 0.0
	if n == "lv_bay_open":
		# The fourth lock is off: the hatch opens by itself. That is the
		# lesson's answer (Prime 1's first gate does the same when the last
		# of its four lit dots is shot: reference notes, Omega Metroid ch. 1).
		game.shake(0.12, 0.5)
		var d := _door("DL1")
		if d != null:
			game.world.request_open(d)
	elif n == "lv_gun_dead" and scene == "" and not game.flag("lv_escape"):
		_mark()                          # the gun stays dead if you die in the boss fight without having saved

func _on_room(id: String, first: bool) -> void:
	_room = id
	_room_t = 0.0
	_zone = ""
	_zone_t = 0.0
	_last_p = Vector3.INF
	# First time into the rooms that can hurt you: a death there comes back
	# to the door, not to the start of the ship.
	if first and scene == "" and not game.flag("lv_escape") and id in ["lv_hold", "lv_breach", "lv_chapel"]:
		_mark()

## The engine has put the player back after a death: the story is whatever
## the flags now say (they went back to the restore point with everything else).
func _on_restored(_point = null) -> void:
	_was_dead = false
	_dead_t = 0.0
	_zone = ""
	_zone_t = 0.0
	_set_tip("")
	if game.flag("lv_escape") and not game.flag("prologue_done"):
		_start_clock()
	else:
		_stop_clock()

# ---------------------------------------------------------------- scenes: the frame
func _begin(n: String, bars := true, can_skip := true) -> void:
	scene = n
	skip = false
	_hold = 0.0
	_can_skip = can_skip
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

func _process(delta: float) -> void:
	if scene != "" and _can_skip and not skip:
		_hold = _hold + delta if Input.is_action_pressed("jump") else 0.0
		if _hold >= SKIP_HOLD:
			skip = true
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
	if secs <= 0.0:
		pl.yaw = to
		pl.pitch = pitch
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pl, "yaw", to, secs * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(pl, "pitch", pitch, secs * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _view_at(world: Vector3, secs: float) -> void:
	var d: Vector3 = world - game.player.eye_pos()
	_view(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()), secs)

## Put the player in another room at once (the screen is black when this is called).
func _goto(room_id: String, pos: Vector3, yaw: float) -> void:
	game.place(room_id, pos, yaw)        # instant: the scene is under its own black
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
	if pl.dead:
		_was_dead = true
		return
	if _was_dead:
		_on_restored()
	if pl.cutscene:
		return
	_room_t += delta
	for f: String in _flag_t:
		_flag_t[f] += delta
	var id: String = game.world.current
	var p := _lp()
	var esc: bool = game.flag("lv_escape")
	if id == ORBIT_ROOM:
		_to_hangar()                     # nobody walks in the orbit set: wherever this came from, the game starts in the hangar
		return
	# ---- the story's triggers ----
	if game.flag("lv_boss_dead") and not esc and id.begins_with("lv_"):
		_dead_t += delta
		if _dead_t > 2.6:
			_scene_escape()
			return
	match id:
		"lv_bay":
			if not esc:
				_moved += 0.0 if _last_p == Vector3.INF else Vector2(p.x - _last_p.x, p.z - _last_p.z).length()
				_last_p = p
				if State.is_taken("lv_bay:cycle") and not State.is_taken("lv_bay:shown"):
					_scene_locks()
					return
			else:
				var b: Vector3 = P.PT.bay_board
				if Vector2(p.x - b.x, p.z - b.z).length() < 2.2 and absf(p.y - b.y) < 2.0 and pl.is_on_floor():
					_scene_end()
					return
		"lv_chapel":
			var st: Node = _node("lv_chapel", "SaveStation")
			if st != null and st.saves > 0:
				State.taken["lv_chapel:saved"] = true
		"lv_reactor":
			var boss: Node = _node("lv_reactor", "Leech")
			if boss != null and not boss.dead and not boss.awake and not _boss_seen:
				boss.auto_wake = false       # held for the entrance shot
				if p.z < BOSS_LINE and pl.is_on_floor():
					_scene_boss()
					return
	if id == wake_room() and game.flag("prologue_done"):
		if not _ended and (_room_t > 45.0 or State.logbook.has("seabed_lamp")):
			_ended = true
			_end_t = 0.0
			ui.note(S.NOTES.end, 7.0)
		elif _ended:
			_end_t += delta
			if _end_t > 8.0:
				game.retire_director()       # the act is over: later saves carry no director
				return
	_escape_tick(delta)
	if scene != "":
		return                           # the clock just ran out
	var want := _want_tip(id, p, esc, delta)
	if want != _tip:
		_set_tip(want)

func _locks_left() -> int:
	var n := 0
	for i in 4:
		if not State.is_taken("lv_bay:lock%d" % i):
			n += 1
	return n

## A door that would open if it were shot, that the player is standing near,
## and has not been through yet.
func _door_waits(id: String, beyond: String, p: Vector3, near := 8.0) -> bool:
	if State.visited.has(beyond):
		return false
	var d := _door(id)
	if d == null or d.is_open or d.pending or d.is_locked():
		return false
	return d.global_position.distance_to(P.origin(game.world.current) + p) < near

# ---------------------------------------------------------------- prompts
## The one prompt for where the player is and what is still to do ("" = none).
## On the way in: one idea a room. On the way out, on the clock: nothing,
## unless the player stands STUCK_T seconds at an obstacle.
func _want_tip(id: String, p: Vector3, esc: bool, delta: float) -> String:
	var pl: Node = game.player
	if esc:
		return _escape_tip(id, p, delta)
	match id:
		"lv_bay":
			if not State.is_taken("lv_bay:cycle"):
				if _moved < MOVE_ENOUGH and _room_t < 8.0:
					return "bay_move"
				return "bay_scan_mode" if pl.visor != "scan" else "bay_scan"
			if _locks_left() > 0:
				return "bay_locks"
			return "door" if _door_waits("DL1", "lv_nave", p, 14.0) else ""
		"lv_nave":
			if not game.flag("lv_power"):
				var d: Vector3 = P.PT.nave_ward
				if Vector2(p.x - d.x, p.z - d.z).length() < 10.0 and p.y < 3.0:
					return "scan_mode" if pl.visor != "scan" else "scan_hold"
				return ""
			return "door" if _door_waits("DL2", "lv_hold", p) else ""
		"lv_hold":
			var deb: Node = _node("lv_hold", "Debris")
			if deb != null and not deb.broken and p.y < -4.0 and deb.global_position.distance_to(pl.global_position) < 9.0:
				return "charge"
			return ""
		"lv_crawl":
			if not pl.morphed:
				return "ball" if p.y < -5.5 and p.z > -54.0 and p.x < -22.0 else ""       # at the mouth of the conduit
			if not State.is_taken("lv_crawl:grate1"):
				return "bomb" if p.x < -26.0 else ""                                      # at the bolted grate
			return "stand" if p.x > -12.4 and p.z < -57.0 else ""                         # out of the far end
		"lv_breach":
			if pl.grappling:
				return "grapple_drop"
			if p.y > 4.0 and p.x < -28.0 and p.x > -36.0 and p.z < -87.0:
				return "grapple"                                                          # on the catwalk that points at the anchor
			return ""
		"lv_chapel":
			var gun: Node = _node("lv_chapel", "Sentry")
			if gun != null and not gun.dead and (gun.seen or p.z < -70.0):
				return "missile" if pl.missiles > 0 else "restock"
			# The gun is gone (or you walked the other way first): the save
			# station. Once the gun is gone the prompt shows anywhere in the
			# room until you have saved, so nobody walks into the boss unsaved
			# without having been told (Tom: "That's what the save rooms are for").
			if not State.is_taken("lv_chapel:saved"):
				var st: Node = _node("lv_chapel", "SaveStation")
				if st != null and (game.flag("lv_gun_dead") or st.global_position.distance_to(pl.global_position) < 7.0):
					return "save"
			return ""
	return ""

func _escape_tip(id: String, p: Vector3, delta: float) -> String:
	var pl: Node = game.player
	var zone := ""
	var tip := ""
	if id == "lv_spine":
		if p.z < -92.4 and not State.is_taken("lv_spine:shutter"):
			zone = "shutter"
			tip = "missile" if pl.missiles > 0 else "locker"
		elif p.z > -82.5 and p.z < -74.0 and not pl.grappling:
			zone = "tear"
			tip = "grapple"
		elif p.z > -66.0 and p.z < -59.6 and not pl.morphed:
			zone = "jam"
			tip = "ball"
	if zone != _zone:
		_zone = zone
		_zone_t = 0.0
	_zone_t += delta
	return tip if zone != "" and _zone_t > STUCK_T else ""

# ================================================================ the opening
## Silent. Outside: a ship hanging dark over a planet, one light blinking on
## her spire, and a small craft coming in astern. Inside: the gunship down on
## the pad. Then you are standing in front of it, facing the hatch.
func _scene_intro() -> void:
	_begin("intro")
	ui.black(1.0)
	var o: Vector3 = P.ORBIT
	if game.world.current != ORBIT_ROOM:
		_goto(ORBIT_ROOM, o + P.PT.orbit_park, 0.0)
	await get_tree().physics_frame
	var ship: Node3D = _node(ORBIT_ROOM, "Palmer")
	var gs: Node3D = _node(ORBIT_ROOM, "Gunship")
	if ship != null and gs != null and not skip:
		_orbit_dress(ship, false)
		gs.global_position = o + Vector3(345, 62, 470)
		gs.look_at(o + Vector3(160, 6, 66))
		create_tween().tween_property(gs, "global_position", o + Vector3(160, 6, 66), 9.0 * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_shot(o + Vector3(250, 60, 520), o + Vector3(20, 0, 0), 40.0)
		_dolly(o + Vector3(210, 44, 470), o + Vector3(0, 0, 0), 9.0)
		await _wait(0.6)
		ui.black(0.0, 2.2 * haste)
		await _wait(7.4)
		if not skip:
			ui.black(1.0, 0.8 * haste)
			await _wait(1.0)
	ui.black(1.0)
	_goto("lv_bay", P.pt("lv_bay", "bay_start"), 0.0)
	await get_tree().physics_frame
	if not skip:
		var s: Vector3 = P.SHIP
		_shot(s + Vector3(7.5, 4.6, 10.5), s + Vector3(0, 2.4, 26.0), 50.0)
		_dolly(s + Vector3(4.6, 3.4, 15.0), s + Vector3(0, 2.2, 27.0), 6.0)
		ui.black(0.0, 1.6 * haste)
		await _wait(4.4)
		if not skip:
			ui.black(1.0, 0.5 * haste)
			await _wait(0.6)
	ui.reset()
	ui.black(1.0)
	ui.black(0.0, 0.9 * haste)
	_end()
	_mark()                              # "the start" is here, in the hangar, not in the orbit set

## No opening (tests, or the player turned up in the orbit set some other way).
func _to_hangar() -> void:
	_goto("lv_bay", P.pt("lv_bay", "bay_start"), 0.0)
	_mark()

## The orbit set, before the fight (dark, the beacon blinking) or after it
## (burning, no beacon).
func _orbit_dress(ship: Node3D, burning: bool) -> void:
	for half: Node in [ship.get_node("Fore"), ship.get_node("Aft")]:
		for f: Node in half.get_children():
			if f.has_meta("base"):
				f.visible = burning
	var b: MeshInstance3D = ship.get_node_or_null("Aft/Beacon")
	if b != null:
		b.visible = not burning
		if not burning and b.material_override != null:
			var tw := b.create_tween().set_loops()
			tw.tween_property(b.material_override, "albedo_color:a", 1.0, 0.12)
			tw.tween_interval(0.25)
			tw.tween_property(b.material_override, "albedo_color:a", 0.0, 0.5)
			tw.tween_interval(1.1)
	if burning:
		_orbit_fires(ship)

# ================================================================ the hatch locks
## The hatch control has been scanned. The camera looks at the hatch and the
## four locks on its frame light up one after another. Then the prompt names
## the buttons. (Tom: "there's like a little cutscene, showing like oh, these
## things light up, and now it's saying ... left trigger to target on it and
## push A to fire".)
func _scene_locks() -> void:
	_begin("locks")
	var o: Vector3 = P.SHIP
	var pl: Node = game.player
	pl.visor = "combat"                      # you come out of it ready to shoot
	pl.clear_targets()
	var hatch := o + Vector3(0, 2.3, 1.0)
	_shot(o + Vector3(0, 2.5, 10.4), hatch, 62.0)
	_dolly(o + Vector3(0, 2.3, 8.2), hatch, 4.2)
	await _wait(0.9)
	for i in 4:
		if skip:
			break
		var l: Node = _node("lv_bay", "HatchLock%d" % i)
		if l != null:
			l.light_up()
			game.shake(0.05, 0.2)
		await _wait(0.5)
	await _wait(1.3)
	# ---- end state (also after a skip): every lock is lit, and you are looking at them ----
	State.taken["lv_bay:shown"] = true
	for i in 4:
		var l: Node = _node("lv_bay", "HatchLock%d" % i)
		if l != null:
			l.lit = true
	_view_at(hatch, 0.0)
	_end()

# ================================================================ the boss
## Silent: the camera finds the machine on the core, its eye comes up, and
## the fight is yours. Once only; after a death it simply wakes when it sees you.
func _scene_boss() -> void:
	_begin("boss")
	_boss_seen = true
	var c: Vector3 = P.SHIP + P.PT.reactor_centre
	var pl: Node = game.player
	var eye := c + Vector3(0, 2.1, 0)
	_view_at(eye, 0.6)
	await _wait(0.5)
	_shot(c + Vector3(3.6, 1.5, 10.6), eye, 55.0)
	_dolly(c + Vector3(-2.2, 2.3, 8.4), eye, 4.4)
	await _wait(1.1)
	var boss: Node = _node("lv_reactor", "Leech")
	if boss != null and not skip:
		boss.wake()
	await _wait(2.9)
	# ---- end state ----
	boss = _node("lv_reactor", "Leech")
	if boss != null:
		boss.auto_wake = true
		boss.wake()
	_view_at(eye, 0.0)
	_end()

# ================================================================ the escape
func _start_clock() -> void:
	timer = ESCAPE_T
	game.hud.timer_label = S.NOTES.timer
	game.hud.timer = timer
	_quake_t = 7.0

func _stop_clock() -> void:
	timer = -1.0
	game.hud.timer = -1.0

## The boss is dead and the core lets go: the ship is breaking up. Every room
## is rebuilt in its alarm state, the way out opens, the clock starts.
func _scene_escape() -> void:
	_begin("escape", false, false)
	_dead_t = 0.0
	game.shake(0.5, 3.2)
	await _wait(1.3, false)
	ui.flash(Color(1.0, 0.94, 0.86, 1.0), 1.3)
	game.set_flag("lv_escape")
	var id: String = game.world.current
	game.world.reload(id)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var o: Vector3 = P.SHIP
	_unstick([o + P.PT.reactor_entry, o + Vector3(11.0, 0.1, -100.0), o + Vector3(-11.0, 0.1, -100.0), o + Vector3(0, 0.1, -111.0), game.check.get("pos", game.player.global_position)])
	_start_clock()
	_end()
	game.checkpoint()
	_mark()                              # a death on the way out starts the escape again, with a full clock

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

## The clock ran out: the ship breaks up with you in it. That is a death like
## any other, and the engine puts you back (at the start of the escape).
func _scene_lost() -> void:
	_begin("lost", false, false)
	_stop_clock()
	game.shake(0.5, 1.5)
	ui.flash(Color(1.0, 0.95, 0.9, 1.0), 0.9)
	ui.note(S.NOTES.lost, 3.0)
	await _wait(0.5, false)
	_end()
	game.player.drain(99999.0, 1.0)

# ================================================================ the ending
## You reach the gunship as the ship lets go. The blast breaks the suit (the
## visor lists what it has lost), the ship breaks in two, the gunship is
## thrown down at the planet. Black. You wake on the sea bed.
func _scene_end() -> void:
	_begin("end", false)
	_stop_clock()
	var pl: Node = game.player
	# ---- the blast, as it happens to you ----
	ui.flash(Color(1.0, 0.92, 0.8, 1.0), 1.8)
	game.shake(0.6, 2.4)
	game.hud.hurt()
	_view(pl.yaw + 0.6, 0.75, 1.1)
	await _wait(0.7)
	ui.black(0.8, 2.6 * haste)
	if not skip:
		ui.loss(S.NOTES.stripped)
	for s: Array in S.STRIPPED:
		await _wait(0.45)
		if not skip:
			ui.loss(s[1])
	await _wait(2.4)
	ui.black(1.0, 0.6 * haste)
	await _wait(0.9, false)
	# ---- outside ----
	var o: Vector3 = P.ORBIT
	game.hud.visible = false
	ui.bars(true)
	_goto(ORBIT_ROOM, o + P.PT.orbit_park, 0.0)
	await get_tree().physics_frame
	var ship: Node3D = _node(ORBIT_ROOM, "Palmer")
	var gs: Node3D = _node(ORBIT_ROOM, "Gunship")
	var sp: Node = _node(ORBIT_ROOM, "Space")
	if ship != null and gs != null and not skip:
		ui.reset()
		_orbit_dress(ship, true)
		var fore: Node3D = ship.get_node("Fore")
		var aft: Node3D = ship.get_node("Aft")
		# Shot 1: she is burning along the keel; the gunship comes away from the stern toward us.
		_shot(o + Vector3(250, 60, 520), o + Vector3(20, 0, 0), 40.0)
		_dolly(o + Vector3(210, 44, 470), o + Vector3(0, 0, 0), 7.0)
		gs.look_at_from_position(gs.global_position, o + Vector3(215, 34, 400))
		create_tween().tween_property(gs, "global_position", o + Vector3(215, 34, 400), 6.5 * haste).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		ui.black(0.0, 1.0 * haste)
		await _wait(1.8)
		_boom(ship, Vector3(-60, -10, 20), 110.0)
		game.shake(0.12, 0.6)
		await _wait(2.4)
		# Shot 2: she breaks in two.
		if not skip:
			_shot(o + Vector3(-190, 95, 380), o + Vector3(-30, 30, 0), 36.0)
			_boom(ship, Vector3(0, 0, 10), 170.0)
			game.shake(0.3, 1.2)
			var tw := create_tween().set_parallel(true)
			tw.tween_property(fore, "position", Vector3(-46, -34, 0), 11.0 * haste).set_ease(Tween.EASE_IN)
			tw.tween_property(fore, "rotation", Vector3(0.1, 0.05, 0.42), 11.0 * haste).set_ease(Tween.EASE_IN)
			tw.tween_property(aft, "position", Vector3(34, -18, -10), 11.0 * haste).set_ease(Tween.EASE_IN)
			tw.tween_property(aft, "rotation", Vector3(-0.2, -0.06, -0.3), 11.0 * haste).set_ease(Tween.EASE_IN)
		await _wait(2.6)
		_boom(ship, Vector3(70, -6, 16), 240.0)
		await _wait(0.9)
		if not skip:
			ui.flash(Color(1.0, 0.95, 0.85, 1.0), 1.2)             # the blast that catches the gunship
			game.shake(0.4, 1.0)
		await _wait(0.5)
		# Shot 3: the gunship, hit and rolling, the planet coming up.
		if not skip:
			ship.visible = false
			gs.global_position = o + Vector3(240, 20, 300)
			gs.rotation = Vector3(-0.3, 0.2, 0.0)
			var fire: MeshInstance3D = BeamFX.sprite(gs, Color(1.0, 0.5, 0.15, 0.9), 5.0, "sprite", true)
			fire.position = Vector3(0.6, 2.2, 3.4)
			var roll := create_tween().set_parallel(true)
			roll.tween_property(gs, "rotation", Vector3(-0.75, 0.5, 5.2), 6.4 * haste).set_ease(Tween.EASE_IN)
			roll.tween_property(gs, "global_position", gs.global_position + Vector3(-10, -34, -70), 6.4 * haste).set_ease(Tween.EASE_IN)
			_shot(gs.global_position + Vector3(4.5, 3.6, 15.0), gs.global_position + Vector3(-6.0, -6.0, -40.0), 58.0)
			_track = gs
			if sp != null:
				create_tween().tween_property(sp, "burn", 0.5, 5.5 * haste)
		await _wait(4.6)
		if not skip:
			ui.flash(Color(1.0, 0.7, 0.4, 1.0), 0.8)
	ui.reset()
	ui.black(1.0, 0.5 * haste)
	await _wait(0.9, false)
	# ---- end state (also after a skip): the kit is gone, the sea bed ----
	_strip()
	var wr := wake_room()
	var at: Vector3 = RoomDB.meta(wr).get("spawn", {}).get("pos", P.pt(WAKE_STAND_IN, "wake_start"))
	var yaw: float = RoomDB.meta(wr).get("spawn", {}).get("yaw", 0.0)
	_cam_off()
	_goto(wr, at, yaw)
	pl.pitch = 1.05
	ui.bars(false)
	await _wait(2.4, false)
	game.set_flag("prologue_done")
	ui.black(0.0, 4.5 * haste)
	_view(yaw, 0.0, 5.0)
	await _wait(4.6, false)
	_end()
	game.checkpoint()
	game.save_game()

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

## What the blast leaves (Tom's canon): the beam and the scan lens. Everything
## else that was bolted on is gone, and the suit is nearly spent.
func _strip() -> void:
	var pl: Node = game.player
	for k: String in pl.powers.keys():
		if not (k in Boot.KEPT) and pl.powers[k]:
			pl.set_power(k, false, false)
	pl.missiles = 0
	pl.energy = mini(pl.energy, 12)
