extends Node3D
## NavePower: the main bus of the Sleepers' Nave (CLAUDE PROPOSAL). Node name
## "NavePower", a child of the lv_nave room, built by rooms/lv_nave.gd.
## It owns everything that is dark on berth power and comes up when the WARD
## CONSOLE is scanned: the nave's main lamps (real lights, made with energy 0)
## and the glow of the lamp fittings, floor strips and berth windows (meshes,
## one material per bay so each bay can come up on its own).
##   on                  true once the bus is up
##   power_on(animated)  bring it up; animated = bay by bay, aft to forward
## Everything is grouped by bay (0 = the bay inside DL1 ... 10 = the bulkhead).
## On berth power it also turns the shared ambient light and sun down while
## the player is inside the nave (see DIM_ENV) and puts them back afterwards.

const STEP := 0.25              # seconds between one bay and the next
const RISE_T := 0.8             # seconds one bay takes to come up
const DIM_ENV := true           # false: leave the shared environment alone
const DARK_AMBIENT := 0.2       # ambient light on berth power, as a share of normal
const DARK_SUN := 0.08          # the same for the game's fill sun
const COLORS := {"warm": Color(1.0, 0.82, 0.58), "strip": Color(0.5, 0.85, 1.0), "pod": Color(0.09, 0.16, 0.3), "bar": Color(0.62, 0.82, 1.0)}
const RED := Color(1.0, 0.22, 0.14)
const GROUPS := 11
const ArtHook := preload("res://scripts/prologue/art_hook.gd")

var on := false
var alarm := false
var game: Node
var _lamps: Array = []          # [light, full energy, group]
var _st := {}                   # "group|kind" -> SurfaceTool
var _glows: Array = []          # [material, lit colour, group]
var _env: Environment
var _sun: DirectionalLight3D
var _base_ambient := 0.0
var _base_sun := 0.0
var _dim := 0.0
var _art := -1                  # 1: the art pass draws this room (its baked bus light follows our levels)

## With the art thread's nave in place the lamp glass, strips and berth windows
## are its own, and so is the light on the walls: a second baked layer whose
## level per bay we set (ArtHook.zone). Our lamps then light only what moves.
func _has_art() -> bool:
	if _art < 0:
		_art = 1 if ArtHook.room_art("lv_nave") else 0
	return _art == 1

func _ready() -> void:
	if not DIM_ENV or game == null or game.get("world") == null:
		return
	for c in game.world.get_children():
		if c is WorldEnvironment and _env == null:
			_env = c.environment
		elif c is DirectionalLight3D and _sun == null:
			_sun = c
	if _env:
		_base_ambient = _env.ambient_light_energy
	if _sun:
		_base_sun = _sun.light_energy

func _exit_tree() -> void:
	_dim = 0.0
	_apply_env()

## A main lamp for one bay (position local to the room origin). Dark until the bus is up.
func lamp(group: int, p: Vector3, energy: float, rng: float, kind := "warm") -> OmniLight3D:
	var l := Util.light(self, p, _color(kind), 0.0, rng)
	if _has_art():
		l.light_cull_mask &= ~2      # not the baked surfaces (visual layer 2)
	_lamps.append([l, energy, group])
	return l

## A glowing box for one bay: a lamp face, a floor strip, a berth window.
func glow(group: int, kind: String, c: Vector3, size: Vector3, basis := Basis()) -> void:
	if _has_art():
		return
	var key := "%d|%s" % [group, kind]
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	MeshGen.box(_st[key], Transform3D(basis, c), size)

## Call once, after the last lamp() and glow(): builds the meshes and shows
## the state the room starts in.
func commit(start_on: bool) -> void:
	for key: String in _st:
		var group := int(key.get_slice("|", 0))
		var kind := key.get_slice("|", 1)
		var st: SurfaceTool = _st[key]
		var mi := MeshInstance3D.new()
		mi.name = "glow_%d_%s" % [group, kind]
		mi.mesh = st.commit()
		var m := Util.mat(Color.BLACK, 2.2 if kind != "pod" else 0.9, false)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_glows.append([m, _color(kind), group])
	_st.clear()
	on = start_on
	for i in GROUPS:
		_set_group(1.0 if on else 0.0, i)
	set_process(DIM_ENV and not on)

func _color(kind: String) -> Color:
	return RED if alarm and kind != "pod" else COLORS.get(kind, COLORS.warm)

## Bring the bus up. animated: one bay after another from the hangar end to
## the bulkhead, each with a starter flicker; otherwise at once.
func power_on(animated := true) -> void:
	if on:
		return
	on = true
	if not animated or not is_inside_tree():
		for i in GROUPS:
			_set_group(1.0, i)
		_dim = 0.0
		_apply_env()
		set_process(false)
		return
	var tw := create_tween().set_parallel(true)
	for i in GROUPS:
		tw.tween_method(_set_group.bind(i), 0.0, 1.0, RISE_T).set_delay(0.5 + i * STEP)
	tw.tween_callback(_announce).set_delay(0.5 + GROUPS * STEP + RISE_T)

func _announce() -> void:
	if game and game.get("hud") != null:
		game.hud.message("MAIN BUS RESTORED")

## Level of a bay t (0..1) through its rise: a starter flicker, then the swell.
func _set_group(t: float, i: int) -> void:
	var v := t
	if t > 0.0 and t < 1.0:
		v = t / 0.1 * 0.55 if t < 0.1 else (0.12 if t < 0.22 else lerpf(0.12, 1.0, smoothstep(0.22, 1.0, t)))
	for l in _lamps:
		if l[2] == i:
			l[0].light_energy = l[1] * v
	for m in _glows:
		if m[2] == i:
			var c: Color = m[1]
			var k := lerpf(0.03, 1.0, v)
			var mat: StandardMaterial3D = m[0]
			mat.albedo_color = Color(c.r * k, c.g * k, c.b * k)
			mat.emission = mat.albedo_color
	if _has_art():
		ArtHook.zone(get_parent(), i, v)

## Berth power: the nave is dark for as long as the player is in it.
func _process(delta: float) -> void:
	var want := 0.0
	var pl: Node3D = game.player if game else null
	if not on and pl != null:
		var p := pl.global_position - global_position
		if absf(p.x) < 9.5 and p.z > -60.5:
			want = clampf((1.0 - p.z) / 4.0, 0.0, 1.0)
	if pl != null and pl.get("cutscene") == true:
		_dim = want
	else:
		_dim = move_toward(_dim, want, delta * (0.35 if on else 1.5))
	_apply_env()
	if on and _dim <= 0.0:
		set_process(false)

func _apply_env() -> void:
	if _env:
		_env.ambient_light_energy = _base_ambient * lerpf(1.0, DARK_AMBIENT, _dim)
	if _sun:
		_sun.light_energy = _base_sun * lerpf(1.0, DARK_SUN, _dim)
