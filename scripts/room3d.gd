extends Node
## The 3D game: player, HUD, map, and the room loader. Rooms (scripts/rooms3d.gd)
## are built when you open a door into them and freed once that door shuts
## behind you, Prime-style, so only the room you are in (plus one through an
## open door) is ever drawn.

var world: Node3D
var player: CharacterBody3D
var hud: Control
var map_view: Control
var boxes: Array = []    # [center, size] of every wall/platform in rooms seen so far, for the map
var rooms := {}          # room id -> its Node3D, for rooms that are loaded
var doors := {}          # door id -> door node, for doors next to a loaded room
var current := "hall"    # room the player is in
var visited := {}        # rooms already added to the map
var taken := {}          # pickups taken, blocks broken, panels used: they stay that way
var scanned := {}        # scan names already in the log (rescans are quicker)
var scan_open := false   # a finished scan is on screen; the game is paused
var builder: RefCounted
const Rooms := preload("res://scripts/rooms3d.gd")
static var start_prologue := false   # set by the menu's Prologue button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game")
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	_environment()
	builder = Rooms.new(self)
	var pro := start_prologue
	start_prologue = false
	if pro:
		current = "pro_yard"
	load_room(current)
	player = CharacterBody3D.new()
	player.set_script(preload("res://scripts/player3d.gd"))
	player.position = Vector3(300, 0.1, 15) if pro else Vector3(0, 0.1, 14)
	world.add_child(player)
	_prewarm()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(preload("res://scripts/hud3d.gd"))
	hud.player = player
	layer.add_child(hud)
	player.hud = hud
	var touch := Control.new()
	touch.set_script(preload("res://scripts/touch.gd"))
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
	map_view = Control.new()
	map_view.set_script(preload("res://scripts/map3d.gd"))
	map_view.room = self
	map_view.visible = false
	layer.add_child(map_view)
	if pro:
		var dir := Node.new()
		dir.set_script(preload("res://scripts/prologue3d.gd"))
		dir.game = self
		dir.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(dir)
	if not pro:
		hud.message("Hold LT to lock on. Find the walkway, the orange door and the low tunnel.")

# Draw the glow material and a point light once, tiny and just in front of the
# camera, so their shaders compile during loading instead of on the first shot
# or bomb (a first-use compile is a classic one-off frame spike).
func _prewarm() -> void:
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = player.global_position + Vector3(0, 1.6, -1.0)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.005
	sm.height = 0.01
	mi.mesh = sm
	mi.material_override = Util.glow(Color(1, 0.7, 0.3), 3.0)
	root.add_child(mi)
	# Every textured look and both door colour sets, on a mesh with tangents
	# (as the real ones have), lit by the light below: each shader variant
	# compiles now, not when a door or new room first comes into view.
	var mats: Array = []
	for k in ["beam", "missile"]:
		mats.append_array(preload("res://scripts/door3d.gd").mats(k).values())
	for k in ["rock", "floor", "metal", "boulder", "sandstone", "sand", "icon_a", "icon_b", "banner"]:
		mats.append(Looks.icon(k) if k.begins_with("icon") or k == "banner" else Looks.room(k))
	mats.append(Props.dark_mat())
	mats.append_array(player.gun.mats)
	mats.append_array(player.ball_mesh.mats)
	# Beam sprites, streaks and spark particles for every beam colour.
	for b in preload("res://scripts/player3d.gd").BEAMS:
		BeamFX.mat(b.color)
		BeamFX.mat(b.color, "streak")
	BeamFX.mat(Color.WHITE, "spark")
	mats.append_array([Shrine.bronze(), Shrine.gold(), Shrine.wax()])
	BeamFX.mat(Color(1.0, 0.82, 0.5, 0.35), "beam")
	BeamFX.mat(Color(1.0, 0.82, 0.5).lerp(Color.WHITE, 0.5), "beam")
	BeamFX.mat(Color.WHITE, "smoke")
	mats.append_array(BeamFX.all_mats())
	BeamFX.emitter(root, Vector3.ZERO, PackedVector3Array([Vector3.ZERO]), "smoke", 2, 0.2, Vector3.UP * 0.01, Vector2(0.001, 0.002), PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
	BeamFX.impact(root, root.global_position, Vector3.UP, Color.WHITE, 0.05)   # particle variant
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.004
	var i := 0
	for mt in mats:
		var w := MeshInstance3D.new()
		w.mesh = bm
		w.material_override = mt
		w.position = Vector3((i % 8 - 4) * 0.005, (i / 8) * 0.005, 0)
		root.add_child(w)
		i += 1
	var l := OmniLight3D.new()
	l.light_energy = 0.01
	l.omni_range = 0.5
	root.add_child(l)
	get_tree().create_timer(0.3).timeout.connect(root.queue_free)

# Polled (not event-based) so on-screen touch buttons work too.
func _process(_d: float) -> void:
	if scan_open:
		# Letting go of LT closes the result and goes back to scanning.
		if not Input.is_action_pressed("lock"):
			scan_open = false
			hud.hide_scan()
			get_tree().paused = false
			player.fire_block_t = 0.25
		return
	if Input.is_action_just_pressed("menu"):
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://menu.tscn")
	elif Input.is_action_just_pressed("map") or (map_view.visible and Input.is_action_just_pressed("jump")):
		map_view.visible = not map_view.visible
		get_tree().paused = map_view.visible

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.025, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.42, 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.13, 0.16)
	env.fog_density = 0.025
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 35, 0)
	sun.light_color = Color(0.65, 0.8, 0.95)
	sun.light_energy = 0.45
	# No sun shadow: in the Compatibility renderer a shadowed light draws the
	# scene again for its shadow map and adds a lighting pass per object.
	sun.shadow_enabled = false
	world.add_child(sun)

# ---------------- room loading ----------------
func load_room(id: String) -> void:
	if rooms.has(id):
		return
	Perf.note("load " + id)
	var n := Node3D.new()
	n.name = id
	world.add_child(n)
	rooms[id] = n
	builder.build(id, n, not visited.has(id))
	visited[id] = true
	_sync_doors()

func unload_room(id: String) -> void:
	if not rooms.has(id):
		return
	rooms[id].queue_free()
	rooms.erase(id)
	_sync_doors()

## A door exists while a room on either side of it is loaded.
func _sync_doors() -> void:
	for d in Rooms.DOORS:
		var need: bool = rooms.has(d.a) or rooms.has(d.b)
		if need and not doors.has(d.id):
			var door := StaticBody3D.new()
			door.set_script(preload("res://scripts/door3d.gd"))
			door.game = self
			door.id = d.id
			door.a = d.a
			door.b = d.b
			door.axis = d.axis
			door.kind = d.kind
			door.position = d.pos
			world.add_child(door)
			doors[d.id] = door
		elif not need and doors.has(d.id):
			doors[d.id].queue_free()
			doors.erase(d.id)

func open_door(door: Node) -> void:
	load_room(door.a)
	load_room(door.b)
	door.open_now()

## Keep the player's room and anything behind an open door of it; free the rest.
func door_closed(_door: Node) -> void:
	var keep := {current: true}
	for id in doors:
		var d = doors[id]
		if d.is_open and (d.a == current or d.b == current):
			keep[d.a] = true
			keep[d.b] = true
	for id in rooms.keys():
		if not keep.has(id):
			unload_room(id)

func in_room(id: String, p: Vector3) -> bool:
	for box: AABB in Rooms.info(id).space:
		if box.has_point(p):
			return true
	return false

## A scan finished: pause and show what was learned (Prime pauses on scan results).
func scan_complete(obj: Node) -> void:
	Perf.note("scan")
	scanned[obj.scan_name] = true
	if obj.has_method("scan_done"):
		obj.scan_done()
	hud.show_scan(obj.scan_name, obj.scan_text)
	scan_open = true
	get_tree().paused = true

func room_name() -> String:
	return Rooms.info(current).name

func _physics_process(_d: float) -> void:
	if get_tree().paused or player == null:
		return
	var p := player.global_position + Vector3(0, 0.5, 0)
	if not in_room(current, p):
		for id in rooms:
			if id != current and in_room(id, p):
				current = id
				player.spawn = player.global_position   # falling in a pit puts you back here
				hud.message(room_name().to_upper())
				break
	if player.global_position.y < Rooms.info(current).kill_y:
		player.global_position = player.spawn
		player.velocity = Vector3.ZERO
