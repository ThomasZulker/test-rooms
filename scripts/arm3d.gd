class_name Arm3D
extends Node3D
## The arm cannon (an original design). A gunmetal core barrel wrapped in a
## spinning energy coil, under three bronze armour plates that open as the
## beam charges, snap out on each shot and twist a third of a turn on a beam
## switch. Gold muzzle crown, top sensor, under-slung heat sink.
## Static parts are merged per material: 3 static meshes + 3 plates + coil.

var tip_mat: StandardMaterial3D        # energy colour (beam), shared with player
var mats: Array[Material] = []          # for the shader prewarm
var muzzle: Node3D
var plates: Array[Node3D] = []
var plate_root: Node3D
var coil: Node3D
var gauge: Array[MeshInstance3D] = []
var _open := 0.0        # 0 closed .. 1 fully open
var _kick := 0.0        # shot / switch impulse, decays fast
var _twist := 0.0       # remaining beam-switch twist (radians)
var _t := 0.0

const PLATE_ARC := deg_to_rad(104.0)
# Outer profile of an armour plate: (radius, z), muzzle (-z) to rear.
const PLATE_PROF := [Vector2(0.074, -0.31), Vector2(0.1, -0.285), Vector2(0.119, -0.23), Vector2(0.13, -0.15),
	Vector2(0.133, -0.06), Vector2(0.127, 0.02), Vector2(0.112, 0.08), Vector2(0.1, 0.1)]

func _init(energy_mat: StandardMaterial3D) -> void:
	tip_mat = energy_mat

func _ready() -> void:
	var armor := Looks.tex_mat("armor", Color(0.78, 0.44, 0.2))
	armor.metallic = 0.75
	armor.roughness = 0.3
	var carbon := Looks.tex_mat("metal", Color(0.2, 0.22, 0.26))
	carbon.metallic = 0.6
	carbon.roughness = 0.45
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.95, 0.78, 0.4)
	trim.metallic = 0.95
	trim.roughness = 0.2
	mats = [armor, carbon, trim, tip_mat]
	var I := Transform3D.IDENTITY

	# Core barrel + ribbed forearm sleeve + sensor + heat sink (gunmetal).
	var st := _st()
	var prof := [Vector2(0.0, -0.3), Vector2(0.04, -0.3), Vector2(0.04, -0.38), Vector2(0.068, -0.38),
		Vector2(0.068, 0.1), Vector2(0.086, 0.12)]
	for k in 6:
		var z := 0.14 + k * 0.038
		prof.append_array([Vector2(0.086, z), Vector2(0.096, z + 0.006), Vector2(0.096, z + 0.022), Vector2(0.086, z + 0.028)])
	prof.append_array([Vector2(0.086, 0.37), Vector2(0.062, 0.4), Vector2(0.0, 0.41)])
	MeshGen.lathe(st, I, prof, 24, 0.0, TAU, 3.0)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.108, 0.25)), Vector3(0.036, 0.03, 0.12))
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.124, 0.27)), Vector3(0.018, 0.012, 0.07))
	for k in 4:
		MeshGen.box(st, Transform3D(Basis(), Vector3(0, -0.104, 0.165 + k * 0.05)), Vector3(0.06, 0.03, 0.012))
	_add(st, carbon, self)

	# Gold: coupling ring, muzzle crown prongs, sleeve end ring.
	st = _st()
	MeshGen.lathe(st, I, [Vector2(0.07, 0.095), Vector2(0.104, 0.1), Vector2(0.108, 0.115), Vector2(0.104, 0.13), Vector2(0.086, 0.135)], 24)
	MeshGen.lathe(st, I, [Vector2(0.062, 0.398), Vector2(0.09, 0.372), Vector2(0.094, 0.38), Vector2(0.07, 0.405)], 24)
	for k in 6:
		var b := Basis(Vector3.FORWARD, k * TAU / 6.0 + TAU / 12.0) * Basis(Vector3.RIGHT, -0.25)
		MeshGen.box(st, Transform3D(b, Basis(Vector3.FORWARD, k * TAU / 6.0 + TAU / 12.0) * Vector3(0.0, 0.082, -0.445)), Vector3(0.018, 0.012, 0.05))
	_add(st, trim, self)

	# Bronze: muzzle collar.
	st = _st()
	MeshGen.lathe(st, I, [Vector2(0.046, -0.38), Vector2(0.046, -0.425), Vector2(0.086, -0.425), Vector2(0.098, -0.408),
		Vector2(0.098, -0.35), Vector2(0.078, -0.33), Vector2(0.068, -0.33)], 24, 0.0, TAU, 3.0)
	_add(st, armor, self)

	# Energy: bore lens, coupling glow band, sensor eye.
	st = _st()
	MeshGen.lathe(st, I, [Vector2(0.0, -0.335), Vector2(0.025, -0.33), Vector2(0.04, -0.31)], 16)
	MeshGen.lathe(st, I, [Vector2(0.087, 0.136), Vector2(0.09, 0.14)], 24)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.108, 0.188)), Vector3(0.024, 0.016, 0.004))
	_add(st, tip_mat, self)

	# Spinning energy coil (a helix around the barrel, seen between the plates).
	coil = Node3D.new()
	add_child(coil)
	st = _st()
	_helix(st, 0.08, 0.009, -0.24, 0.07, 6.0)
	_add(st, tip_mat, coil)

	# Three armour plates, each with a gold spine; one shared mesh.
	plate_root = Node3D.new()
	add_child(plate_root)
	var pm := ArrayMesh.new()
	st = _st()
	_shell(st, PLATE_PROF, 0.02, -PLATE_ARC / 2.0, PLATE_ARC / 2.0, 10)
	st.generate_tangents()
	st.commit(pm)
	pm.surface_set_material(0, armor)
	st = _st()
	var spine: Array = []
	for p: Vector2 in PLATE_PROF.slice(1, 7):
		spine.append(p + Vector2(0.004, 0))
	_shell(st, spine, 0.012, -0.05, 0.05, 2)
	st.generate_tangents()
	st.commit(pm)
	pm.surface_set_material(1, trim)
	for k in 3:
		var pivot := Node3D.new()
		pivot.rotation.z = k * TAU / 3.0 + PI / 2.0
		plate_root.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		plates.append(mi)

	# Charge gauge: one pad on each sleeve rib (upper-left, facing the eye),
	# lit one by one from the elbow toward the muzzle as the beam charges.
	var pad := BoxMesh.new()
	pad.size = Vector3(0.022, 0.008, 0.012)
	var ga := deg_to_rad(125.0)
	for k in 6:
		var g := MeshInstance3D.new()
		g.mesh = pad
		g.material_override = tip_mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.basis = Basis(Vector3.FORWARD, -(ga - PI / 2.0))
		g.position = Vector3(cos(ga), sin(ga), 0) * 0.098 + Vector3(0, 0, 0.344 - k * 0.038)
		g.visible = false
		add_child(g)
		gauge.append(g)

	muzzle = Node3D.new()
	muzzle.position.z = -0.43
	add_child(muzzle)

## charge01: 0..1 beam charge. Call every frame.
func tick(delta: float, charge01: float) -> void:
	_t += delta
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	var target := 0.1 + 0.6 * charge01 + _kick
	_open = lerpf(_open, target, minf(1.0, delta * (25.0 if target > _open else 8.0)))
	var jit := 0.0015 * sin(_t * 70.0) if charge01 >= 1.0 else 0.0
	for i in plates.size():
		plates[i].position = Vector3(_open * 0.028 + jit * (1.0 if i % 2 == 0 else -1.0), 0, 0)
	for k in gauge.size():
		gauge[k].visible = charge01 >= (k + 1) / float(gauge.size()) - 0.001
	coil.rotation.z += delta * (2.5 + 22.0 * charge01 + 30.0 * _kick)
	if absf(_twist) > 0.0005:
		var step := _twist * minf(1.0, delta * 12.0)
		plate_root.rotation.z += step
		_twist -= step

func fire(charged: bool) -> void:
	_kick = 1.0 if charged else 0.45

func switch_beam() -> void:
	_twist += TAU / 3.0
	_kick = maxf(_kick, 0.6)

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _add(st: SurfaceTool, m: Material, parent: Node3D) -> void:
	if m is StandardMaterial3D and (m as StandardMaterial3D).normal_enabled:
		st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## A thick partial shell: lathe arc of `prof` with an inner face `thick` below,
## side walls and end caps. The arc is centred on +X.
static func _shell(st: SurfaceTool, prof: Array, thick: float, a0: float, a1: float, seg: int) -> void:
	var I := Transform3D.IDENTITY
	MeshGen.lathe(st, I, prof, seg, a0, a1, 3.0)
	var inner: Array = []
	for i in range(prof.size() - 1, -1, -1):
		inner.append(prof[i] - Vector2(thick, 0))
	MeshGen.lathe(st, I, inner, seg, a0, a1, 3.0)
	var f: Vector2 = prof[0]
	var b: Vector2 = prof[prof.size() - 1]
	MeshGen.lathe(st, I, [f - Vector2(thick, 0), f], seg, a0, a1)
	MeshGen.lathe(st, I, [b, b - Vector2(thick, 0)], seg, a0, a1)
	for a in [a0, a1]:
		var c := Vector2(cos(a), sin(a))
		var side := Vector3(-sin(a), cos(a), 0) * (1.0 if a == a1 else -1.0)
		for i in prof.size() - 1:
			var p: Vector2 = prof[i]
			var q: Vector2 = prof[i + 1]
			var P := func(v: Vector2) -> Vector3: return Vector3(c.x * v.x, c.y * v.x, v.y)
			MeshGen.quad(st, P.call(p), P.call(q), P.call(q - Vector2(thick, 0)), P.call(p - Vector2(thick, 0)), side)

## A tube swept along a helix around Z.
static func _helix(st: SurfaceTool, r: float, tube: float, z0: float, z1: float, turns: float) -> void:
	var n := int(turns * 18.0)
	var sides := 6
	var ring := func(i: int) -> Array:
		var t := float(i) / n
		var th := t * turns * TAU
		var rd := Vector3(cos(th), sin(th), 0)
		var c := rd * r + Vector3(0, 0, lerpf(z0, z1, t))
		var tan := Vector3(-sin(th) * r * turns * TAU, cos(th) * r * turns * TAU, z1 - z0).normalized()
		var bn := tan.cross(rd).normalized()
		var pts: Array = []
		for j in sides + 1:
			var ph := TAU * j / sides
			var nn := rd * cos(ph) + bn * sin(ph)
			pts.append([c + nn * tube, nn])
		return pts
	var prev: Array = ring.call(0)
	for i in range(1, n + 1):
		var cur: Array = ring.call(i)
		for j in sides:
			var a: Array = prev[j]
			var b: Array = prev[j + 1]
			var c: Array = cur[j + 1]
			var d: Array = cur[j]
			MeshGen.quad(st, a[0], b[0], c[0], d[0], (a[1] + c[1]).normalized(), [], [a[1], b[1], c[1], d[1]])
		prev = cur
