extends Enemy
## Dartwing flock (type "swarm"): `count` small fliers that circle a roost,
## drawn as ONE MultiMesh (one draw call) and simulated in one loop. When the
## flock sees the hunter it drifts over, and members peel off to dive in ones
## and twos: a diver first stops, swells and turns from grey to bright orange
## (the tell), then dives in a straight line and climbs back to the flock.
## Any hit kills one member; a missile or bomb blast kills every member near
## it. The flock is one lock-on target that aims at its nearest member, and
## it is dead when the last member is.

const FLOCK := 0              # member modes
const TELL := 1
const DIVE := 2
const BACK := 3
const SEE_RANGE := 16.0
const LEASH := 12.0           # the flock's middle strays at most this far from home
const HOVER_OUT := 5.5        # it hangs this far short of the hunter
const HOVER_UP := 3.0         # and this high above their feet
const DRIFT_SPEED := 2.5
const FIRST_DIVE := 0.8       # seconds after it turns on the hunter
const DIVE_EVERY := 1.4       # seconds between waves (a wave is 1 or 2 members, alternating)
const TELL_TIME := 0.45       # the tell
const DIVE_SPEED := 13.0
const DIVE_PAST := 2.5        # metres it carries on past where the hunter was
const BACK_SPEED := 7.0
const DIVE_DMG := 8
const MEMBER_R := 0.35        # collision radius of one member
const TOUCH_R := 0.3
const BLAST_R := {"missile": 2.0, "bomb": 1.8}    # these kill every member within, metres
const CHARGED_R := 1.2                             # so does a charged shot
const SHAPE_EVERY := 3        # circling members move their collision sphere every third tick
const COOL := Color(0.5, 0.62, 0.72)
const HOT := Color(3.0, 1.5, 0.45)
const AI := {
	"circle": [["harry", ["see", SEE_RANGE]], ["harry", ["hit"]]],
	"harry": [["circle", ["lost_sight", 4.0]]],
}
const VULN := {"pulse": 1.0, "arc": 1.0, "frost": 1.0, "ember": 1.0, "missile": 1.0, "bomb": 1.0, "charged": 1.0}

var count := 8                # members, 1..16

var n := 0                    # members alive: indices 0 .. n-1 of the arrays below
var _pos := PackedVector3Array()      # relative to the node, which stays at home
var _aim := PackedVector3Array()      # where a diver is going
var _ang := PackedFloat32Array()      # place on its circle
var _rad := PackedFloat32Array()
var _spd := PackedFloat32Array()
var _hgt := PackedFloat32Array()
var _mode := PackedInt32Array()
var _mt := PackedFloat32Array()       # seconds in the member's mode
var _shapes: Array[CollisionShape3D] = []
var _mm: MultiMesh
var _c := Vector3.ZERO        # the flock's middle, relative to home
var _goal := Vector3.ZERO
var _near := 0                # the member lock-on aims at
var _last := Vector3.ZERO     # where the last one died
var _busy := 0                # members in TELL or DIVE
var _dive_t := 0.0
var _wave := 0
var _t := 0.0
var _tick := 0

static var _ball: SphereShape3D
static var _mat: StandardMaterial3D

func _init() -> void:
	kind = "swarm"
	vuln = VULN
	freeze_time = 0.0
	sense_range = SEE_RANGE
	sets_vel = true
	die_color = Color(1.0, 0.6, 0.25)
	die_size = 0.7
	scan_name = "DARTWING FLOCK"
	scan_text = "Colony of small fliers that circle one roost and hunt as one. One or two at a time stop, swell and turn bright orange, then drop out of the flock in a straight dive and climb back. Each is killed by any single hit; a missile or a bomb blast takes several at once."
	ai(AI, "circle")

func _look() -> void:
	count = clampi(count, 1, 16)
	n = count
	max_hp = count
	hp = count
	if _ball == null:
		_ball = SphereShape3D.new()
		_ball.radius = MEMBER_R
		_mat = EnemyLook.new_glow(Color.WHITE, 1.0)
		_mat.vertex_color_use_as_albedo = true
		_mat.emission_enabled = false
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = EnemyLook.mesh("swarm_member", _member)
	_mm.instance_count = count
	_mm.custom_aabb = AABB(Vector3.ONE * -32.0, Vector3.ONE * 64.0)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Flock"
	mmi.multimesh = _mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.add_child(mmi)
	_ang.resize(count)
	_rad.resize(count)
	_spd.resize(count)
	_hgt.resize(count)
	_mt.resize(count)
	_pos.resize(count)
	_aim.resize(count)
	_mode.resize(count)
	for i in count:
		_ang[i] = TAU * i / count
		_rad[i] = 1.2 + 0.9 * (i % 3)
		_spd[i] = 1.6 - 0.25 * (i % 4)
		_hgt[i] = 0.4 + 0.2 * (i % 2)
		_pos[i] = _slot(i)
		var cs := CollisionShape3D.new()
		cs.shape = _ball
		cs.position = _pos[i]
		add_child(cs)
		_shapes.append(cs)
		_mm.set_instance_color(i, COOL)
		_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _pos[i]))

## The art team's swarm.tscn gives one member: its first MeshInstance3D's mesh
## (nose along -Z) and material replace the generated ones.
func _use_art(scene: PackedScene) -> void:
	var src := scene.instantiate()
	var found := src.find_children("*", "MeshInstance3D", true, false)
	if src is MeshInstance3D:
		found.push_front(src)
	if not found.is_empty():
		var mi: MeshInstance3D = found[0]
		_mm.mesh = mi.mesh
		var m := mi.material_override if mi.material_override else mi.get_active_material(0)
		if m:
			(look.get_child(0) as MultiMeshInstance3D).material_override = m
	src.free()

## One member: a dart of a body with two swept wings, 0.9 m span, nose along -Z.
static func _member(st: SurfaceTool) -> void:
	st.set_color(Color(0.5, 0.5, 0.5))
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.09, 0.08, 0.32), 4, 2)
	st.set_color(Color(1, 1, 1))
	for sx: float in [-1.0, 1.0]:
		MeshGen.tri(st, Vector3(sx * 0.05, 0.02, -0.16), Vector3(sx * 0.45, 0.06, 0.12), Vector3(sx * 0.05, 0.02, 0.2), Vector3.UP)

func is_lockable() -> bool:
	return not dead and n > 0

func aim_pos() -> Vector3:
	return global_position + (_pos[_near] if n > 0 else _last)

## Where member i (0 .. n-1) is, in the world.
func member_pos(i: int) -> Vector3:
	return global_position + _pos[i]

## Members in the tell or the dive right now.
func divers() -> int:
	return _busy

func _slot(i: int) -> Vector3:
	var a := _ang[i]
	return _c + Vector3(cos(a) * _rad[i], sin(a * 1.3 + i) * _hgt[i], sin(a) * _rad[i])

# ---------------------------------------------------------------- the flock
func st_circle(_delta: float) -> void:
	_goal = Vector3.ZERO

func st_harry_enter() -> void:
	_dive_t = FIRST_DIVE

## Hang near the hunter, on the home side, and send a wave when nobody is diving.
func st_harry(delta: float) -> void:
	var to := pl.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	var g := flat - flat.normalized() * minf(HOVER_OUT, flat.length())
	g.y = to.y + HOVER_UP
	_goal = g.limit_length(LEASH)
	_dive_t -= delta
	if _dive_t <= 0.0 and _busy == 0:
		_dive_t = DIVE_EVERY
		_wave += 1
		for k in (1 if _wave % 2 == 1 else 2):
			var pick := _nearest(to + Vector3(0, 0.9, 0), true)
			if pick >= 0:
				_mode[pick] = TELL
				_mt[pick] = 0.0
				_busy += 1

## Every member, every tick: move it, pose it, and note the one nearest the hunter.
func tick(delta: float) -> void:
	_t += delta
	_tick += 1
	_c = _c.move_toward(_goal, DRIFT_SPEED * delta)
	var here := global_position
	var eye := pl.body_center() - here
	var best := -1
	var best_d := INF
	var busy := 0
	for i in n:
		var p := _pos[i]
		var mode := _mode[i]
		var fwd := Vector3.FORWARD
		var size := 1.0
		var span := 0.6 + 0.4 * sin(_t * 21.0 + i * 1.7)
		var a := _ang[i] + _spd[i] * delta
		_ang[i] = a
		match mode:
			FLOCK:
				fwd = Vector3(-sin(a), 0.0, cos(a))
				p = p.move_toward(_slot(i), 9.0 * delta)
			TELL:
				busy += 1
				_mt[i] += delta
				var k := minf(_mt[i] / TELL_TIME, 1.0)
				size = 1.0 + 0.6 * k
				fwd = (eye - p).normalized()
				_mm.set_instance_color(i, COOL.lerp(HOT, k))
				if k >= 1.0:
					_commit(i, p, eye, fwd)
			DIVE:
				busy += 1
				size = 1.6
				span = 0.45
				fwd = (_aim[i] - p).normalized()
				p = p.move_toward(_aim[i], DIVE_SPEED * delta)
				if pl.hurt_t <= 0.0 and Util.touching(pl, here + p, TOUCH_R):
					pl.hurt(DIVE_DMG, here + p)
					touched = true
					_climb(i)
				elif p.distance_squared_to(_aim[i]) < 0.0001:
					_climb(i)
			BACK:
				var slot := _slot(i)
				fwd = (slot - p).normalized()
				p = p.move_toward(slot, BACK_SPEED * delta)
				if p.distance_squared_to(slot) < 0.25:
					_mode[i] = FLOCK
		if fwd.length_squared() < 0.5:
			fwd = Vector3.FORWARD
		var moved := p - _pos[i]
		_pos[i] = p
		if mode != FLOCK or (_tick + i) % SHAPE_EVERY == 0:
			_shapes[i].position = p
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var rl := right.length()
		right = right / rl if rl > 0.001 else Vector3.RIGHT
		_mm.set_instance_transform(i, Transform3D(right * (size * span), right.cross(fwd) * size, fwd * -size, p))
		# Divers first, then nearest; the current pick keeps a metre's advantage so the aim does not flicker.
		var d := p.distance_to(eye) - (1.0 if i == _near else 0.0) - (4.0 if mode == DIVE or mode == TELL else 0.0)
		if d < best_d:
			best_d = d
			best = i
		if i == _near:
			vel = moved / delta
	_busy = busy
	if best >= 0:
		_near = best

## End of the tell: the dive line is fixed here (one ray finds the floor or wall on it).
func _commit(i: int, p: Vector3, eye: Vector3, dir: Vector3) -> void:
	var here := global_position
	var to := eye + dir * DIVE_PAST
	_skip.append(pl.get_rid())
	var r := ray(here + p, here + to)
	_skip.pop_back()
	if not r.is_empty():
		to = r.position - here - dir * 0.3
	_aim[i] = to
	_mode[i] = DIVE
	_mm.set_instance_color(i, HOT)

func _climb(i: int) -> void:
	_mode[i] = BACK
	_mm.set_instance_color(i, COOL)

## Index of the member nearest a point (relative to the node), -1 if none.
func _nearest(at: Vector3, circling_only := false) -> int:
	var best := -1
	var best_d := INF
	for i in n:
		if circling_only and _mode[i] != FLOCK:
			continue
		var d := _pos[i].distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = i
	return best

# ---------------------------------------------------------------- hits
## A hit always kills the member it landed on; blasts and charged shots also
## kill every member within their radius.
func hit(dmg: int, hit_kind: String) -> void:
	if dead or n <= 0:
		return
	var m: float = vuln.get(hit_kind, vuln.get("other", 1.0))
	if Hit.charged:
		m *= float(vuln.get("charged", 1.0))
	if m <= 0.0 or dmg <= 0:
		no_effect()
		return
	was_hit = true
	unseen_t = 0.0
	var at := Hit.pos - global_position
	if at.length_squared() < 0.000001:
		at = _blast_point(Hit.dir)      # Hit.blast reports our own origin, not where it went off
	var r: float = BLAST_R.get(hit_kind, CHARGED_R if Hit.charged else 0.0)
	var first := _nearest(at)
	for i in range(n - 1, -1, -1):
		if i == first or _pos[i].distance_to(at) <= r:
			_kill(i)
	if n <= 0:
		die()

## Where a blast went off, given only its direction to our origin: the point
## on that line that passes closest to a member.
func _blast_point(dir: Vector3) -> Vector3:
	if dir.length_squared() < 0.5:
		return Vector3.ZERO
	var best_s := 0.0
	var best_d := INF
	for i in n:
		var s := maxf(-_pos[i].dot(dir), 0.0)
		var d := (_pos[i] + dir * s).length_squared()
		if d < best_d:
			best_d = d
			best_s = s
	return -dir * best_s

## Member i dies; the last living member takes its place in the arrays.
func _kill(i: int) -> void:
	_last = _pos[i]
	Util.flash(fx(), global_position + _last, die_color, die_size, 0.25)
	n -= 1
	hp = n
	var dead_shape := _shapes[i]
	if i != n:
		_pos[i] = _pos[n]
		_aim[i] = _aim[n]
		_ang[i] = _ang[n]
		_rad[i] = _rad[n]
		_spd[i] = _spd[n]
		_hgt[i] = _hgt[n]
		_mode[i] = _mode[n]
		_mt[i] = _mt[n]
		_shapes[i] = _shapes[n]
		_shapes[n] = dead_shape
		_mm.set_instance_transform(i, _mm.get_instance_transform(n))
		_mm.set_instance_color(i, _mm.get_instance_color(n))
	dead_shape.disabled = true
	_mm.visible_instance_count = n
	if _near == n:
		_near = i
	_near = clampi(_near, 0, maxi(n - 1, 0))
