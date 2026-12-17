extends Node
## Whitewall's air (CLAUDE PROPOSAL): night, no sun, a little cold ambient
## light, smoke in the air. While the player is in this node's room the game's
## shared WorldEnvironment and sun are eased toward these values; when the last
## Whitewall room is unloaded they are put back as they were. Same idea as
## scripts/art/room_env.gd, but safe with two rooms loaded at once (a door open
## between them): the room the player is in decides.
## The rooms carry their own light: hot orange from the fires below, cold blue
## from the night above. Without this node the ship's flat grey-blue ambient
## and its sun would light the inside of a chimney.

var room_id := ""
var ambient := Color(0.16, 0.2, 0.3)
var ambient_energy := 0.3
var fog_color := Color(0.05, 0.03, 0.025)
var fog_density := 0.012
var background := Color(0.006, 0.008, 0.014)
var sun_energy := 0.0

var _env: Environment
var _sun: DirectionalLight3D
var _g: Node
const KEYS := ["ambient_light_color", "ambient_light_energy", "fog_light_color", "fog_density", "background_color"]

func _ready() -> void:
	add_to_group("ba_air")
	_g = get_tree().get_first_node_in_group("game")
	if _g == null or _g.get("world") == null:
		return
	for c in _g.world.get_children():
		if c is WorldEnvironment and _env == null:
			_env = c.environment
		elif c is DirectionalLight3D and _sun == null:
			_sun = c
	if _env and not _env.has_meta("ba_saved"):
		var saved := {}
		for p in KEYS:
			saved[p] = _env.get(p)
		saved["sun"] = _sun.light_energy if _sun else 0.0
		_env.set_meta("ba_saved", saved)
	_apply(1.0)

func _process(delta: float) -> void:
	if _g and _g.current == room_id:
		_apply(1.0 - exp(-3.0 * delta))

func _apply(k: float) -> void:
	if _env == null:
		return
	_env.ambient_light_color = _env.ambient_light_color.lerp(ambient, k)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, ambient_energy, k)
	_env.fog_light_color = _env.fog_light_color.lerp(fog_color, k)
	_env.fog_density = lerpf(_env.fog_density, fog_density, k)
	_env.background_color = _env.background_color.lerp(background, k)
	if _sun:
		_sun.light_energy = lerpf(_sun.light_energy, sun_energy, k)

func _exit_tree() -> void:
	if _env == null or not _env.has_meta("ba_saved"):
		return
	for n in get_tree().get_nodes_in_group("ba_air"):
		if n != self and not n.is_queued_for_deletion():
			return
	var saved: Dictionary = _env.get_meta("ba_saved")
	for p in KEYS:
		_env.set(p, saved[p])
	if _sun:
		_sun.light_energy = saved["sun"]
	_env.remove_meta("ba_saved")
