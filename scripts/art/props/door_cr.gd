extends Node3D
## Look of a Crusader ship door (CLAUDE PROPOSAL): a recessed cathedral portal,
## two oxblood leaves that slide into the jambs, a brass lock boss split across
## them, and a ring of votive lamps round the arch on each face.
## Model: tools/art2/props/door_cr.py. Attached by Art2.load_prop("door_cr").
## Origin = the doorway's floor centre in the wall's mid-plane; the wall runs along x.
##
## It is only the look. Collision, locks, opening rules and room loading stay in
## the engine's door (engine/entities/door.gd), which tells this script:
##
##   kind = "beam" | "missile"      which weapon opens it: the lamps and the lock
##                                  glow blue or orange (set before or after _ready)
##   sync(locked, pending, open)    the engine door's three states, every tick
##   deny()                         it was shot while locked: the lamps bark red
##   refuse()                       wrong weapon: the lock dims for a moment
##   snap()                         jump to the current state without animating
##
## What the player reads from it:
##   shut      lamps and lock steady in the door colour, breathing slowly
##   pending   (shot, the next room is still loading) bands of light climb the
##             lamp ring from both feet to the apex, the lock strobes
##   open      the leaves are in the jambs; the lamps stay on, dimmer
##   locked    lamps red and every second one dark, the lock dull red, and the
##             two bolts thrown across the lens

const BEAM := Color(0.25, 0.6, 1.0)
const MISSILE := Color(1.0, 0.45, 0.12)
const LOCKED := Color(1.0, 0.13, 0.08)
const T_OPEN := 0.3          # the engine's own door times
const T_CLOSE := 0.25
const T_BOLT := 0.16
const LENS_E := 2.6          # lock ring and lens, shut
const LAMP_E := 1.35         # lamp ring, shut
const WARM := Color(1.0, 0.86, 0.66)
const LAMP_LIGHT := 0.9      # the bulkhead lamp's light
const GLOW_LIGHT := 0.5      # the lock's light, shut

var kind := "beam":
	set(v):
		kind = v
		_retarget()
var locked := false
var pending := false
var opened := false
## 0 = shut .. 1 = fully open. Driven by sync(); set it directly only in tools.
var open_t := 0.0:
	set(v):
		open_t = clampf(v, 0.0, 1.0)
		_pose()

var _slide := 1.53
var _throw := 0.42
var _leaf_l: Node3D
var _leaf_r: Node3D
var _lock_l: Node3D
var _lock_r: Node3D
var _lock_l0 := Vector3.ZERO
var _lock_r0 := Vector3.ZERO
var _lens: ShaderMaterial        # own copy: lock ring and lens on both leaves
var _lamps: ShaderMaterial       # own copy: the lamp ring
var _glow_l: Array[OmniLight3D] = []    # per face (-z, +z): the lock's light, in the door colour
var _lamp_l: Array[OmniLight3D] = []    # per face: the bulkhead lamp over the door, warm
var _tick := 0
var _bolt_t := 0.0
var _col := BEAM
var _lens_e := LENS_E
var _lamp_e := LAMP_E
var _tcol := BEAM
var _tlens := LENS_E
var _tlamp := LAMP_E
var _bark := 0.0                 # seconds left of the "locked" bark
var _dim := 0.0                  # seconds left of the "wrong weapon" dim
var _kick := 0.0                 # seconds left of the flash as the leaves part or meet
var _fresh := true

func _ready() -> void:
	var sc := Art2.sidecar(String(name), "props")
	if sc.is_empty():
		sc = Art2.sidecar("door_cr", "props")
	_slide = float(sc.get("slide_m", _slide))
	_throw = float(sc.get("bolt_throw_m", _throw))
	_leaf_l = get_node_or_null("LeafL")
	_leaf_r = get_node_or_null("LeafR")
	_lock_l = get_node_or_null("LeafL/LockL")
	_lock_r = get_node_or_null("LeafR/LockR")
	if _lock_l:
		_lock_l0 = _lock_l.position
	if _lock_r:
		_lock_r0 = _lock_r.position
	for nm: String in ["LeafL/LeafL_decals", "LeafR/LeafR_decals"]:
		var mi := get_node_or_null(nm) as MeshInstance3D
		if mi and mi.mesh and mi.mesh.get_surface_count() > 0:
			if _lens == null:
				var src := mi.get_surface_override_material(0) as ShaderMaterial
				if src:
					_lens = src.duplicate()
			if _lens:
				mi.set_surface_override_material(0, _lens)
	var ring := get_node_or_null("Frame/Frame_decals") as MeshInstance3D
	if ring and ring.mesh and ring.mesh.get_surface_count() > 0:
		var src := ring.get_surface_override_material(0) as ShaderMaterial
		if src:
			_lamps = src.duplicate()
			ring.set_surface_override_material(0, _lamps)
	# Two small lights a face, no shadows. The bulkhead lamp over the door is
	# what shows the leaves as oxblood (the ship's air is dim and blue); the
	# lock's light, in the door colour, washes the porch and whatever stands in
	# front of the door, the hunter's arm included. Only the faces the camera
	# can see are lit (see _faces).
	var aim: Array = sc.get("aim", [0.0, 1.52, 0.0])
	var lamp: Array = sc.get("lamp", [0.0, 4.245, 0.49])
	for sz: float in [-1.0, 1.0]:
		var g := OmniLight3D.new()
		g.position = Vector3(float(aim[0]), float(aim[1]) + 0.2, sz * 1.2)
		g.omni_range = 4.0
		g.omni_attenuation = 1.4
		g.light_specular = 0.4
		var w := OmniLight3D.new()
		w.position = Vector3(float(lamp[0]), float(lamp[1]) - 0.25, sz * (float(lamp[2]) + 0.5))
		w.omni_range = 5.0
		w.omni_attenuation = 1.2
		w.light_color = WARM
		w.light_energy = LAMP_LIGHT
		w.light_specular = 0.3
		for l: OmniLight3D in [g, w]:
			l.shadow_enabled = false
			l.light_cull_mask = 1        # scripted things only: the rooms carry baked light
			add_child(l)
		_glow_l.append(g)
		_lamp_l.append(w)
	_retarget()
	snap()

## The engine door's state. Cheap when nothing changed.
func sync(p_locked: bool, p_pending: bool, p_open: bool) -> void:
	_tick += 1
	if _tick % 20 == 0:
		_faces()
	if p_locked == locked and p_pending == pending and p_open == opened and not _fresh:
		return
	var was_open := opened
	locked = p_locked
	pending = p_pending
	opened = p_open
	_retarget()
	if _fresh:
		_fresh = false
		snap()
		_faces()
	elif was_open != opened:
		_kick = 0.14
		_faces()

func deny() -> void:
	_bark = 0.5
	set_process(true)

func refuse() -> void:
	_dim = 0.35
	set_process(true)

func snap() -> void:
	open_t = 1.0 if opened else 0.0
	_bolt_t = 1.0 if (locked and not opened) else 0.0
	_col = _tcol
	_lens_e = _tlens
	_lamp_e = _tlamp
	_bark = 0.0
	_dim = 0.0
	_kick = 0.0
	_pose()
	_paint()
	set_process(false)

func _retarget() -> void:
	var shut_locked := locked and not opened
	_tcol = LOCKED if shut_locked else (MISSILE if kind == "missile" else BEAM)
	_tlens = LENS_E * (0.42 if shut_locked else 1.0)
	_tlamp = LAMP_E * (0.62 if shut_locked else (0.55 if opened else 1.0))
	if _lamps:
		_lamps.set_shader_parameter("gap", 1.0 if shut_locked else 0.0)
		_lamps.set_shader_parameter("chase", 1.0 if (pending and not opened) else 0.0)
		_lamps.set_shader_parameter("breathe", 0.0 if (shut_locked or opened) else 0.12)
	if _lens:
		_lens.set_shader_parameter("strobe", 1.0 if (pending and not opened) else 0.0)
		_lens.set_shader_parameter("breathe", 0.0 if (shut_locked or opened) else 0.1)
	if is_inside_tree():
		set_process(true)

func _process(delta: float) -> void:
	var busy := false
	# leaves: they gather speed into the jambs, and land softly when they shut
	var goal := 1.0 if opened else 0.0
	if open_t != goal:
		open_t = move_toward(open_t, goal, delta / (T_OPEN if opened else T_CLOSE))
		busy = true
		if open_t == goal and not opened:
			_kick = 0.14                      # the leaves meet: the lock flares once
	# bolts
	var bgoal := 1.0 if (locked and not opened) else 0.0
	if _bolt_t != bgoal:
		_bolt_t = move_toward(_bolt_t, bgoal, delta / T_BOLT)
		busy = true
		_pose()
	# colour and brightness ease to the state's values
	var k := minf(1.0, delta * 9.0)
	if not _col.is_equal_approx(_tcol) or absf(_lens_e - _tlens) > 0.005 or absf(_lamp_e - _tlamp) > 0.005:
		_col = _col.lerp(_tcol, k)
		_lens_e = lerpf(_lens_e, _tlens, k)
		_lamp_e = lerpf(_lamp_e, _tlamp, k)
		busy = true
	else:
		_col = _tcol
		_lens_e = _tlens
		_lamp_e = _tlamp
	if _bark > 0.0 or _dim > 0.0 or _kick > 0.0:
		_bark = maxf(0.0, _bark - delta)
		_dim = maxf(0.0, _dim - delta)
		_kick = maxf(0.0, _kick - delta)
		busy = true
	_paint()
	if not busy:
		set_process(false)

## Leaves and bolts.
func _pose() -> void:
	# open_t runs 0 -> 1 on opening and 1 -> 0 on closing, evenly in time. Its
	# cube makes the leaves gather speed into the jambs on the way out and land
	# softly on the way back (the engine's own cubic ease-in / ease-out).
	var e := open_t * open_t * open_t
	if _leaf_l:
		_leaf_l.position.x = -_slide * e
	if _leaf_r:
		_leaf_r.position.x = _slide * e
	var b := _bolt_t * _bolt_t * (3.0 - 2.0 * _bolt_t)
	if _lock_l:
		_lock_l.position.x = _lock_l0.x + _throw * b
	if _lock_r:
		_lock_r.position.x = _lock_r0.x - _throw * b

## Colours and brightness, with the short one-off pulses on top.
func _paint() -> void:
	var col := _col
	var lens := _lens_e
	var lamp := _lamp_e
	if _bark > 0.0:
		# two red barks in half a second
		var on := 1.0 if fmod(_bark, 0.25) > 0.1 else 0.15
		col = LOCKED
		lamp = LAMP_E * 1.7 * on
		lens = LENS_E * 1.2 * on
	if _dim > 0.0:
		lens *= 1.0 - 0.7 * (_dim / 0.35)
		lamp *= 1.0 - 0.5 * (_dim / 0.35)
	if _kick > 0.0:
		var f := _kick / 0.14
		lens *= 1.0 + 0.9 * f
		lamp *= 1.0 + 0.7 * f
		col = col.lerp(Color.WHITE, 0.35 * f)
	if _lens:
		_lens.set_shader_parameter("color", col)
		_lens.set_shader_parameter("energy", lens)
	if _lamps:
		_lamps.set_shader_parameter("color", col)
		_lamps.set_shader_parameter("energy", lamp)
	for l in _glow_l:
		l.light_color = col
		l.light_energy = GLOW_LIGHT * lamp / LAMP_E

## Lights only on the faces the camera can see: its own side, and the far side
## once the leaves have parted. Called a few times a second from sync().
func _faces() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var z := to_local(cam.global_position).z
	for i in 2:
		var on := (z < 0.0) == (i == 0) or open_t > 0.0
		_glow_l[i].visible = on
		_lamp_l[i].visible = on
