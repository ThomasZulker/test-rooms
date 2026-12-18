class_name Game
extends Node
## The running game: owns the world loader, the player and the screens, and is
## the one place other code asks for game-wide things (Game.inst).
##
## Starting it: set Game.boot, then change to res://game.tscn.
##   Game.boot = {}                                  test hub, full kit
##   Game.boot = {"load": true}                      continue from the save (its director starts again)
##   Game.boot = {"room": "lv_bay", "pos": ..., "yaw": ..., "powers": {...},
##                "director": "res://scripts/prologue/director.gd"}
## A director is a plain Node script added under the game; it gets `game` set
## (if it has that variable) and runs the scripted parts of an act.

static var inst: Game
static var boot := {}

const START_ROOM := "hall"

var world: WorldLoader
var player: Player
var hud: Control
var map_view: Control
var pause_view: Control
var layer: CanvasLayer
var director: Node
var scan_open := false
var check := {}             # where a fall puts you back: {room, pos, yaw} (set on every room entry)
var restore := {}           # where dying puts you back: a full snapshot {room, pos, yaw, player, state, kind, label}
var _death: Control         # the card shown over the black while you are down
var _fade: ColorRect
var _busy := false          # travelling or respawning: no pause, no input

# The old names other scripts still use.
var current: String:
	get: return world.current if world else ""
var taken: Dictionary:
	get: return State.taken
var flags: Dictionary:
	get: return State.flags
var scanned: Dictionary:
	get: return State.scanned
var logbook: Dictionary:
	get: return State.logbook
var visited: Dictionary:
	get: return State.visited
var boxes: Array:
	get: return State.map_boxes
var play_time: float:
	get: return State.play_time
signal flag_changed(name: String, value: bool)
## After a death, once State, the suit and the rooms are back at the restore
## point and before the picture returns. Directors put their own scene state
## back here (what is in State needs nothing: it is already restored).
signal restored(point: Dictionary)

func _enter_tree() -> void:
	inst = self

func _exit_tree() -> void:
	if inst == self:
		inst = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game")
	var b := boot
	boot = {}
	State.reset()
	State.flag_changed.connect(func(n, v): flag_changed.emit(n, v))
	var save: Dictionary = SaveGame.read() if b.get("load", false) else {}
	var room: String = b.get("room", START_ROOM)
	if not save.is_empty():
		State.from_dict(save.get("state", save))
		room = save.get("room", room)
	if not RoomDB.has(room):
		push_error("Game: unknown start room '%s'" % room)
		room = START_ROOM
	var sp: Dictionary = RoomDB.meta(room).get("spawn", {})
	var pos: Vector3 = b.get("pos", sp.get("pos", Vector3(0, 0.1, 0)))
	var yaw: float = b.get("yaw", sp.get("yaw", 0.0))
	if not save.is_empty() and save.has("pos"):
		pos = SaveGame.to_v(save.pos)
		yaw = save.get("yaw", 0.0)

	world = WorldLoader.new()
	world.name = "World"
	world.game = self
	add_child(world)
	player = Player.new()
	player.name = "Player"
	player.position = pos
	player.yaw = yaw
	world.add_child(player)
	if b.has("powers"):
		for k in b.powers:
			player.powers[k] = b.powers[k]
	if not save.is_empty():
		player.from_save(save.get("player", save))
	world.room_entered.connect(_on_room_entered)

	layer = CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(load("res://engine/ui/hud.gd"))
	hud.player = player
	layer.add_child(hud)
	player.hud = hud
	_touch()
	map_view = Control.new()
	map_view.set_script(load("res://engine/ui/map.gd"))
	map_view.visible = false
	layer.add_child(map_view)
	pause_view = Control.new()
	pause_view.set_script(load("res://engine/ui/pause.gd"))
	layer.add_child(pause_view)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)

	world.start(room)
	check = {"room": room, "pos": pos, "yaw": yaw}
	_prewarm()
	if not save.is_empty():
		hud.message("PROGRESS LOADED")
	# The act's director: the one asked for, or the one that was running when
	# the save was made (so Continue picks a scripted act up again).
	if b.has("director"):
		start_director(b.director)
	elif str(save.get("director", "")) != "":
		start_director(save.director)
	restore = snapshot("start" if save.is_empty() else "save")

## Run a director (a script or its path) under the game; it replaces the one
## running. A director must cope with starting in the middle of its act: after
## a load it has only State to go by.
func start_director(what) -> void:
	retire_director()
	var scr = what if what is Script else (load(what) if ResourceLoader.exists(str(what)) else null)
	if scr == null:
		push_error("Game: no director script at '%s'" % str(what))
		return
	director = Node.new()
	director.set_script(scr)
	if "game" in director:
		director.game = self
	director.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(director)

## The act is over: the director goes, and saves made from now on carry none.
func retire_director() -> void:
	if director != null and is_instance_valid(director):
		director.queue_free()
	director = null

## The running director's script path ("" = none): saves and restore points keep it.
func director_path() -> String:
	if director == null or not is_instance_valid(director) or director.is_queued_for_deletion():
		return ""
	var scr: Script = director.get_script()
	return scr.resource_path if scr else ""

func _touch() -> void:
	var touch := Control.new()
	touch.set_script(load("res://scripts/touch.gd"))
	touch.stick_actions = ["move_left", "move_right", "move_forward", "move_back"]
	touch.buttons = [
		{"label": "FIRE", "action": "fire", "pos": Vector2(0.88, 0.72), "r": 52.0},
		{"label": "JUMP", "action": "jump", "pos": Vector2(0.77, 0.85), "r": 44.0},
		{"label": "LOCK", "action": "lock", "pos": Vector2(0.08, 0.35), "r": 44.0},
		{"label": "MSL", "action": "missile", "pos": Vector2(0.92, 0.5), "r": 36.0},
		{"label": "BALL", "action": "morph", "pos": Vector2(0.78, 0.6), "r": 36.0},
		{"label": "MENU", "action": "menu", "pos": Vector2(0.95, 0.08), "r": 30.0},
		{"label": "MAP", "action": "map", "pos": Vector2(0.86, 0.08), "r": 30.0},
	]
	touch.look_cb = func(rel: Vector2): player.touch_look += Vector2(rel.x, rel.y) * 0.25
	layer.add_child(touch)

## Compile the shaders of things that appear mid-play (shots, sparks, doors,
## the arm, the ball) during loading, not on first use.
func _prewarm() -> void:
	var mats: Array = []
	for k in ["beam", "missile"]:
		mats.append_array(WorldLoader.DoorScript.mats(k).values())
	mats.append_array(RoomBuilder.looks().values())
	mats.append(Looks.room("boulder"))
	mats.append_array(player.warm_mats())
	mats.append_array([Shrine.bronze(), Shrine.gold(), Shrine.wax()])
	BeamFX.mat(Color.WHITE, "spark")
	BeamFX.mat(Color.WHITE, "smoke")
	mats.append_array(BeamFX.all_mats())
	mats.append(Util.glow(Color(1, 0.7, 0.3), 3.0))
	world.warm(mats)
	BeamFX.impact(world.fx, player.global_position + Vector3(0, 1.6, -1.0), Vector3.UP, Color.WHITE, 0.05)

# ---------------------------------------------------------------- frame
# Polled (not event-based) so on-screen touch buttons work too.
func _process(delta: float) -> void:
	if scan_open:
		# Letting go of LT closes the result and goes back to scanning.
		if not Input.is_action_pressed("lock"):
			close_scan()
		return
	if pause_view.visible:
		if Input.is_action_just_pressed("menu"):
			close_pause()
		return
	if not get_tree().paused:
		State.play_time += delta
	if Input.is_action_just_pressed("menu") and not _busy and not player.cutscene:
		map_view.visible = false
		get_tree().paused = true
		pause_view.open()
	elif not _busy and (Input.is_action_just_pressed("map") or (map_view.visible and Input.is_action_just_pressed("jump"))):
		map_view.visible = not map_view.visible
		get_tree().paused = map_view.visible

func close_pause() -> void:
	pause_view.close()
	get_tree().paused = false
	player.fire_block_t = 0.25

func close_scan() -> void:
	scan_open = false
	hud.hide_scan()
	get_tree().paused = false
	player.fire_block_t = 0.25

func quit_to_title() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://menu.tscn")

# ---------------------------------------------------------------- story state
func flag(name: String) -> bool:
	return State.flag(name)

func set_flag(name: String, value := true) -> void:
	State.set_flag(name, value)

func count(name: String) -> int:
	return State.count(name)

func set_count(name: String, value: int) -> void:
	State.set_count(name, value)

func room_name() -> String:
	return world.room_name()

func in_room(id: String, p: Vector3) -> bool:
	return RoomDB.in_room(id, p)

# ---------------------------------------------------------------- rooms, travel, dying
func _on_room_entered(id: String, _first: bool) -> void:
	checkpoint()
	if hud:
		hud.message(world.room_name(id).to_upper())

## Remember this spot: falling in a pit or running out of energy brings you back here.
func checkpoint() -> void:
	check = {"room": world.current, "pos": player.global_position, "yaw": player.yaw}
	player.spawn = player.global_position

## Fell below the room's kill height.
func fell_out() -> void:
	player.global_position = check.get("pos", player.spawn)
	player.velocity = Vector3.ZERO

## Screen shake for explosions, bosses, the ship breaking up. strength ~0.1 small, 0.5 violent.
func shake(strength: float, seconds: float) -> void:
	player.add_shake(strength, seconds)

func fade(to_alpha: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", to_alpha, seconds)
	await tw.finished

## Elevators and story jumps: fade out, drop every room, build the
## destination, place the player, fade in.
func travel(room_id: String, pos: Vector3, yaw: float, label := "", keep_cutscene := false) -> void:
	if _busy:
		return
	_busy = true
	Perf.note("travel " + room_id)
	player.cutscene = true
	await fade(1.0, 0.6)
	place(room_id, pos, yaw)
	await get_tree().create_timer(0.4).timeout
	# A scene that travels in its middle keeps the controls (keep_cutscene) and
	# gets no area name unless it gives one.
	if not keep_cutscene:
		player.cutscene = false
	if label != "" or not keep_cutscene:
		hud.message(RoomDB.area_name(RoomDB.area(room_id)).to_upper() if label == "" else label)
	_busy = false
	await fade(0.0, 0.8)

## Instant room change with no fade: drop every room, build `room_id`, put the
## player there. For scenes that cut under their own black; travel() is this
## plus the fades.
func place(room_id: String, pos: Vector3, yaw: float) -> void:
	player.clear_targets()
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.yaw = yaw
	player.pitch = 0.0
	player.reset_camera()
	world.start(room_id)
	check = {"room": room_id, "pos": pos, "yaw": yaw}
	player.spawn = pos

## Everything dying must put back: where you are, the suit, and all of State.
## kind: "start" (the game began here), "save" (a save station) or
## "checkpoint" (mark_checkpoint).
func snapshot(kind: String, label := "") -> Dictionary:
	return {"room": world.current, "pos": player.global_position, "yaw": player.yaw,
		"player": player.to_save().duplicate(true), "state": State.to_dict().duplicate(true),
		"director": director_path(), "kind": kind, "label": label}

## A clear checkpoint: dying brings you back to this spot with the world as it
## is now. Nothing is written to disk (save stations do that). The label goes
## up on the HUD so the player knows ("" = silent). For scripted acts; put it
## BEFORE a fight, never inside one [TOM, playtest v29].
func mark_checkpoint(label := "CHECKPOINT") -> void:
	restore = snapshot("checkpoint", label)
	Perf.note("checkpoint")
	if label != "" and hud:
		hud.message(label)

## Energy ran out: back to the last restore point, which is the last save
## station used, the last mark_checkpoint(), or where the game started,
## whichever came last. Everything since then is undone, as when Prime reloads
## the last save [SAVE: metroidwiki.org/wiki/Save_Room, a save station is "an
## area to restart from if she is killed"]. Before v30 you came back at the
## door of the room you died in; Tom's playtest of v29 rejected that (dying
## in a boss fight put you straight back in it).
func player_died() -> void:
	if _busy:
		return
	_busy = true
	Perf.note("died")
	player.cutscene = true
	var r := restore
	await fade(1.0, 0.9)
	_show_death(r)
	hud.hide_boss()
	await get_tree().create_timer(T.death_hold).timeout
	State.from_dict(r.state.duplicate(true))
	player.revive()
	player.from_save(r.player.duplicate(true))
	if r.kind == "checkpoint":
		player.energy = player.max_energy     # a checkpoint never hands you back a near-empty tank [PICK]
	place(r.room, r.pos, r.yaw)
	# The director lives through a death. One that retired after the restore
	# point was taken is started again, since its act is unfinished once more.
	if str(r.get("director", "")) != "" and director_path() != r.director:
		start_director(r.director)
	restored.emit(r)
	await get_tree().create_timer(0.5).timeout
	_death.visible = false
	player.cutscene = false
	_busy = false
	hud.message("RETURNED TO LAST SAVE" if r.kind == "save" else ("RETURNED TO CHECKPOINT" if r.kind == "checkpoint" else "RETURNED TO THE START"))
	await fade(0.0, 0.8)

func _show_death(r: Dictionary) -> void:
	if _death == null:
		_death = VBoxContainer.new()
		_death.set_anchors_preset(Control.PRESET_FULL_RECT)
		_death.alignment = BoxContainer.ALIGNMENT_CENTER
		_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 2:
			var l := Label.new()
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 44 if i == 0 else 22)
			l.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25) if i == 0 else Color(0.8, 0.85, 0.9))
			_death.add_child(l)
		layer.add_child(_death)          # above the black
	_death.get_child(0).text = "ENERGY DEPLETED"
	_death.get_child(1).text = "Returning to your last save" if r.kind == "save" else ("Returning to the checkpoint" if r.kind == "checkpoint" else "Returning to the start")
	_death.visible = true

## Write the save. This spot also becomes the restore point.
func save_game() -> bool:
	var ok := SaveGame.write(self)
	restore = snapshot("save")
	return ok

# ---------------------------------------------------------------- scanning
## A scan finished: pause and show what was learned (Prime pauses on scan results).
func scan_complete(obj: Node) -> void:
	Perf.note("scan")
	var sname: String = obj.scan_name
	State.scanned[sname] = true
	State.scan_progress.erase(sname)
	var lid: String = obj.get("lore_id") if obj.get("lore_id") else ""
	var title := sname
	var text: String = obj.scan_text
	if LoreDB.has(lid):
		var e := LoreDB.entry(lid)
		State.logbook[lid] = e
		title = e.get("title", title)
		text = e.get("text", text)
	elif obj.get("log_cat") != null or obj.is_in_group("lockable"):
		State.logbook["scan:" + sname] = {"cat": obj.get("log_cat") if obj.get("log_cat") else "Creatures", "title": sname, "text": text}
	if obj.has_method("scan_done"):
		obj.scan_done()
	hud.show_scan(title, text)
	scan_open = true
	get_tree().paused = true
