class_name WorldLoader
extends Node3D
## Keeps the right rooms in memory, the way Prime does. The room you are in is
## live. Every room behind one of its doors is built in the background, a
## little per frame, and kept hidden and frozen until its door opens. A door
## only opens once the room behind it is ready. Rooms two doors away are
## freed, which is also when their enemies come back.

signal room_entered(id: String, first_time: bool)

const BUDGET_USEC := 2500         # background building per frame
const URGENT_USEC := 9000         # when a door is waiting on a room
const DoorScript := preload("res://engine/entities/door.gd")

class Slot:
	var id := ""
	var root: Node3D
	var builder: RoomBuilder
	var ready := false
	var active := false
	var dirty := false      # a flag it depends on changed while it was in view

var game: Node
var env: Environment
var sun: DirectionalLight3D
var fx: Node3D                    # shots, orbs, flashes: things that belong to no room
var current := ""
var rooms := {}                   # id -> Slot
var doors := {}                   # id -> door node
var build_ms := {}                # id -> how long its build took in total (tests, tuning)
var _queue: Array[String] = []
var _waiting := 0                 # doors that were shot and wait for a room
var _env_from := {}
var _env_to := {}
var _env_t := 1.0
var _warm_seen := {}
var _env_over := {}               # temporary overrides on top of the room's look (under water, ...)
var _t0 := {}

const ENV_DEFAULT := {
	"bg_color": Color(0.015, 0.025, 0.035), "ambient_color": Color(0.3, 0.42, 0.5), "ambient_energy": 0.55,
	"fog_color": Color(0.07, 0.13, 0.16), "fog_density": 0.025, "glow_intensity": 0.9, "glow_bloom": 0.1,
	"glow_threshold": 1.0, "exposure": 1.0, "sun_color": Color(0.65, 0.8, 0.95), "sun_energy": 0.45,
	"sun_dir": Vector3(-0.3, -0.87, -0.4),
}
## Named looks a room can ask for with meta "env": "<name>" (art can replace
## these per room through ArtEnv.preset(room_id)).
const ENV_PRESETS := {
	"default": {},
	"warm": {"ambient_color": Color(0.5, 0.4, 0.3), "fog_color": Color(0.16, 0.1, 0.06), "sun_color": Color(1.0, 0.8, 0.6)},
	"cold": {"ambient_color": Color(0.35, 0.45, 0.6), "fog_color": Color(0.1, 0.14, 0.2), "fog_density": 0.03},
	"dark": {"ambient_energy": 0.25, "fog_density": 0.04, "sun_energy": 0.0},
	"heat": {"ambient_color": Color(0.6, 0.3, 0.2), "fog_color": Color(0.25, 0.08, 0.03), "fog_density": 0.035, "sun_energy": 0.2},
	"night": {"bg_color": Color(0.02, 0.03, 0.06), "ambient_color": Color(0.35, 0.4, 0.55), "ambient_energy": 0.6, "fog_density": 0.012},
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	# No sun shadow: in the Compatibility renderer a shadowed light draws the
	# scene again for its shadow map and adds a lighting pass per object.
	sun.shadow_enabled = false
	# Baked room art sits on visual layer 2 and carries its own light: the sun skips it.
	sun.light_cull_mask = sun.light_cull_mask & ~(1 << (ArtDress.BAKED_LAYER - 1))
	add_child(sun)
	fx = Node3D.new()
	fx.name = "Loose"
	add_child(fx)
	_set_env(ENV_DEFAULT)
	_env_to = ENV_DEFAULT.duplicate()
	State.flag_changed.connect(_on_state_changed)
	State.count_changed.connect(_on_state_changed)

## The game is closed or replaced while a neighbour is still being built: the
## nodes its builder holds are in no tree yet and would leak.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for id in rooms:
			if not rooms[id].ready:
				rooms[id].builder.abandon()

# ---------------------------------------------------------------- public
## Throw everything away and begin in this room (new game, load, elevators).
## The room is built at once; its neighbours follow in the background.
func start(id: String) -> void:
	clear()
	if not RoomDB.has(id):
		push_error("WorldLoader: no room '%s'" % id)
		return
	current = id
	_refresh()
	var s: Slot = rooms[id]
	s.builder.step(0)
	_finish(s)
	_queue.erase(id)
	_set_active(s, true)
	_set_env(_env_of(id))
	_env_to = _env_of(id)
	_env_t = 1.0
	_enter(id)

func clear() -> void:
	for id in rooms.keys():
		_unload(id)
	for id in doors.keys():
		doors[id].queue_free()
	doors.clear()
	_queue.clear()
	_waiting = 0
	for c in fx.get_children():
		c.queue_free()
	current = ""

## Lay values over the room's look until cleared with {} (same keys as
## ENV_DEFAULT): a water volume tints the fog while the camera is under.
func set_env_override(e: Dictionary) -> void:
	_env_over = e
	_set_env(_env_now())

func is_ready(id: String) -> bool:
	return rooms.has(id) and rooms[id].ready

func is_active(id: String) -> bool:
	return rooms.has(id) and rooms[id].active

func room_root(id: String) -> Node3D:
	return rooms[id].root if rooms.has(id) else null

func room_name(id := "") -> String:
	return RoomDB.meta(current if id == "" else id).get("name", "")

## The room that contains a point, among the rooms in view ("" = none).
func room_at(p: Vector3) -> String:
	if rooms.has(current) and RoomDB.in_room(current, p):
		return current
	for id in rooms:
		if rooms[id].active and RoomDB.in_room(id, p):
			return id
	return ""

## Build a room again from its file (story changed it, or a retry after death).
func reload(id: String) -> void:
	if not rooms.has(id):
		return
	var was_active: bool = rooms[id].active
	_unload(id)
	_make_slot(id)
	if was_active or id == current:
		var s: Slot = rooms[id]
		s.builder.step(0)
		_finish(s)
		_queue.erase(id)
		_set_active(s, true)
	_sync_doors()

## Called by a door that was shot. Opens now, or as soon as the far room is built.
func request_open(door: Node) -> void:
	if door.is_open or door.pending:
		return
	var ok := true
	for side: String in [door.a, door.b]:
		if RoomDB.has(side) and not is_ready(side):
			ok = false
			if not rooms.has(side):
				_make_slot(side)
			_queue.erase(side)
			_queue.push_front(side)
	if ok:
		_open(door)
	else:
		door.pending = true
		_waiting += 1

func door_closed(_door: Node) -> void:
	_refresh()

## Every living thing in the rooms in view that scripts might want (lockdowns).
func enemies_in(id: String) -> Array:
	var out := []
	if not rooms.has(id):
		return out
	for n in get_tree().get_nodes_in_group("enemies"):
		if rooms[id].root.is_ancestor_of(n) and not n.get("dead"):
			out.append(n)
	return out

# ---------------------------------------------------------------- frame work
func _process(delta: float) -> void:
	if not _queue.is_empty():
		var t0 := Time.get_ticks_usec()
		var deadline := t0 + (URGENT_USEC if _waiting > 0 else BUDGET_USEC)
		while not _queue.is_empty() and Time.get_ticks_usec() < deadline:
			var id := _queue[0]
			var s: Slot = rooms.get(id)
			if s == null or s.ready:
				_queue.pop_front()
				continue
			if s.builder.step(deadline):
				_finish(s)
				_queue.pop_front()
		if _waiting > 0:
			for did in doors:
				var d = doors[did]
				if d.pending and (not RoomDB.has(d.a) or is_ready(d.a)) and (not RoomDB.has(d.b) or is_ready(d.b)):
					d.pending = false
					_waiting -= 1
					_open(d)
	if _env_t < 1.0:
		_env_t = minf(_env_t + delta / 0.7, 1.0)
		var e := {}
		for k in _env_to:
			var a = _env_from.get(k, _env_to[k])
			e[k] = a.lerp(_env_to[k], _env_t) if (a is Color or a is Vector3) else lerpf(a, _env_to[k], _env_t)
		_set_env(e)

func _physics_process(_d: float) -> void:
	var pl: Node3D = game.player if game else null
	if pl == null or current == "":
		return
	var p := pl.global_position + Vector3(0, 0.5, 0)
	if not RoomDB.in_room(current, p):
		for id in rooms:
			if id != current and rooms[id].active and RoomDB.in_room(id, p):
				current = id
				_refresh()
				_enter(id)
				break
	if pl.global_position.y < float(RoomDB.meta(current).get("kill_y", -20.0)):
		game.fell_out()

# ---------------------------------------------------------------- internals
func _enter(id: String) -> void:
	var first := not State.visited.has(id)
	if first:
		State.visited[id] = true
		State.map_boxes.append_array(rooms[id].builder.map_boxes)
	var e := _env_of(id)
	if e != _env_to:
		_env_from = _env_now()
		_env_to = e
		_env_t = 0.0
	Perf.note("enter " + id)
	room_entered.emit(id, first)

func _open(door: Node) -> void:
	door.open_now()
	_refresh()

## Work out which rooms are in view, which must exist, and fix the rest.
func _refresh() -> void:
	var active := {current: true}
	var stack: Array[String] = [current]
	while not stack.is_empty():
		var id: String = stack.pop_back()
		for did in RoomDB.doors_of(id):
			if doors.has(did) and doors[did].is_open:
				var d: Dictionary = RoomDB.doors[did]
				var other: String = d.b if d.a == id else d.a
				if RoomDB.has(other) and not active.has(other):
					active[other] = true
					stack.append(other)
	var wanted := active.duplicate()
	for id in active:
		for nb in RoomDB.neighbours(id):
			wanted[nb] = true
	for id in rooms.keys():
		if not wanted.has(id):
			_unload(id)
	# The player's room first, then rooms in view, then the rest.
	var order: Array = [current]
	for id in active:
		if id != current:
			order.append(id)
	for id in wanted:
		if not active.has(id):
			order.append(id)
	for id: String in order:
		if not rooms.has(id):
			_make_slot(id)
	for id in rooms:
		var s: Slot = rooms[id]
		if s.dirty and not active.has(id):
			reload.call_deferred(id)
		elif s.ready:
			_set_active(s, active.has(id))
	_sync_doors()

func _make_slot(id: String) -> void:
	var s := Slot.new()
	s.id = id
	s.root = Node3D.new()
	s.root.name = id
	s.root.visible = false
	s.root.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(s.root)
	s.builder = RoomBuilder.new(id, s.root)
	rooms[id] = s
	_queue.append(id)
	_t0[id] = Time.get_ticks_usec()
	Perf.note("load " + id)

func _finish(s: Slot) -> void:
	s.ready = true
	build_ms[s.id] = (Time.get_ticks_usec() - int(_t0.get(s.id, Time.get_ticks_usec()))) / 1000.0
	_warm(s.root)

func _unload(id: String) -> void:
	var s: Slot = rooms.get(id)
	if s == null:
		return
	if not s.ready:
		s.builder.abandon()
	s.root.queue_free()
	rooms.erase(id)
	_queue.erase(id)

func _set_active(s: Slot, on: bool) -> void:
	if s.active == on:
		return
	s.active = on
	s.root.visible = on
	s.root.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	s.root.propagate_call("on_room_active", [on])

## A door exists while a room on either side of it is loaded.
func _sync_doors() -> void:
	for did in RoomDB.doors:
		var d: Dictionary = RoomDB.doors[did]
		var need: bool = rooms.has(d.a) or rooms.has(d.b)
		if need and not doors.has(did):
			var door := StaticBody3D.new()
			door.set_script(DoorScript)
			door.id = did
			door.a = d.a
			door.b = d.b
			door.axis = d.axis
			door.kind = d.kind
			door.lock = d.lock
			door.lock_text = d.get("lock_text", "")
			door.position = d.pos
			add_child(door)
			doors[did] = door
		elif not need and doors.has(did):
			if doors[did].pending:
				_waiting -= 1
			doors[did].queue_free()
			doors.erase(did)

func _on_state_changed(name: String, _value) -> void:
	for id in rooms.keys():
		if name in RoomDB.meta(id).get("variants_on", []):
			if rooms[id].active:
				rooms[id].dirty = true    # swapped when out of view, or by an explicit reload()
			else:
				reload.call_deferred(id)

# ---- environment
func _env_of(id: String) -> Dictionary:
	var e := ENV_DEFAULT.duplicate()
	var want = RoomDB.meta(id).get("env", "default")
	if want is String:
		e.merge(ENV_PRESETS.get(want, {}), true)
	elif want is Dictionary:
		e.merge(want, true)
	if ResourceLoader.exists("res://scripts/art/art_env.gd"):
		var art = load("res://scripts/art/art_env.gd")
		if art and art.has_method("preset"):
			var over = art.preset(id)
			if over is Dictionary:
				e.merge(over, true)
	return e

func _env_now() -> Dictionary:
	if _env_t >= 1.0:
		return _env_to.duplicate()
	var e := {}
	for k in _env_to:
		var a = _env_from.get(k, _env_to[k])
		e[k] = a.lerp(_env_to[k], _env_t) if (a is Color or a is Vector3) else lerpf(a, _env_to[k], _env_t)
	return e

func _set_env(e: Dictionary) -> void:
	if not _env_over.is_empty():
		e = e.duplicate()
		e.merge(_env_over, true)
	if e.has("sky_top"):
		if env.sky == null:
			env.sky = Sky.new()
			env.sky.radiance_size = Sky.RADIANCE_SIZE_32
			env.sky.sky_material = ProceduralSkyMaterial.new()
		var sm: ProceduralSkyMaterial = env.sky.sky_material
		sm.sky_top_color = e.sky_top
		sm.sky_horizon_color = e.get("sky_horizon", e.sky_top)
		sm.ground_horizon_color = e.get("sky_horizon", e.sky_top).darkened(0.2)
		sm.ground_bottom_color = e.get("ground", Color(0.2, 0.2, 0.2))
		env.background_mode = Environment.BG_SKY
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.fog_sky_affect = 0.25
	else:
		env.background_mode = Environment.BG_COLOR
	env.background_color = e.bg_color
	env.ambient_light_color = e.ambient_color
	env.ambient_light_energy = e.ambient_energy
	env.fog_light_color = e.fog_color
	env.fog_density = e.fog_density
	env.glow_intensity = e.glow_intensity
	env.glow_bloom = e.glow_bloom
	env.glow_hdr_threshold = e.glow_threshold
	env.tonemap_exposure = e.exposure
	sun.light_color = e.sun_color
	sun.light_energy = e.sun_energy
	var d: Vector3 = e.sun_dir.normalized()
	sun.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD)

# ---- shader warm-up
## Draw every material of a freshly built room once, tiny and right in front
## of the camera, so its shader compiles now and not when the door opens.
func _warm(root: Node3D) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var mats: Array[Material] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var list: Array = [n.material_override]
			if n.mesh and n.material_override == null:
				for i in n.mesh.get_surface_count():
					list.append(n.get_active_material(i))
			for mt in list:
				if mt and not _warm_seen.has(mt.get_instance_id()):
					_warm_seen[mt.get_instance_id()] = true
					mats.append(mt)
	warm(mats)

func warm(mats: Array) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or mats.is_empty():
		return
	var holder := Node3D.new()
	cam.add_child(holder)
	holder.position = Vector3(0, 0, -0.6)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.003
	var i := 0
	for mt in mats:
		var w := MeshInstance3D.new()
		w.mesh = bm
		w.material_override = mt
		w.position = Vector3((i % 10 - 5) * 0.004, (i / 10) * 0.004 - 0.1, 0)
		holder.add_child(w)
		i += 1
	var l := OmniLight3D.new()
	l.light_energy = 0.01
	l.omni_range = 0.4
	holder.add_child(l)
	get_tree().create_timer(0.25).timeout.connect(holder.queue_free)
