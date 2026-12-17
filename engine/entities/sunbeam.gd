extends Node3D
## A shaft of sunlight entering through a wall slit. Traced every physics
## tick: it reflects off anything with mirror_normal() (front face only),
## warms anything with sun_hit(), and stops at everything else. Drawn as soft
## additive bands with a flare at each bounce and a light where it lands.
##   dir     the way the light travels from pos (world space)
##   color

const MAX_SEG := 6
const REACH := 60.0

var dir := Vector3.RIGHT
var color := Color(1.0, 0.82, 0.5)
var points: Array[Vector3] = []   # the last traced path (tests, scripts)
var _outer: Array[MeshInstance3D] = []
var _inner: Array[MeshInstance3D] = []
var _flares: Array[MeshInstance3D] = []
var _end_light: OmniLight3D
var _inv := Transform3D.IDENTITY   # world -> this node: the bands are placed in world space
var _q := PhysicsRayQueryParameters3D.new()
var _skip: Array[RID] = []
var _t := 0.0

func _ready() -> void:
	_inv = global_transform.affine_inverse()
	for i in MAX_SEG:
		_outer.append(BeamFX.sprite(self, Color(color.r, color.g, color.b, 0.35), 1.0, "beam"))
		_inner.append(BeamFX.sprite(self, color.lerp(Color.WHITE, 0.5), 1.0, "beam"))
		_flares.append(BeamFX.sprite(self, color, 0.9))
	_end_light = OmniLight3D.new()
	_end_light.light_color = color
	_end_light.light_energy = 2.2
	_end_light.omni_range = 5.0
	add_child(_end_light)

func _physics_process(delta: float) -> void:
	_t += delta
	var space := get_world_3d().direct_space_state
	var from := global_position
	var d := dir.normalized()
	_skip.clear()
	points.clear()
	points.append(from)
	var n := 0
	while n < MAX_SEG:
		_q.from = from
		_q.to = from + d * REACH
		_q.exclude = _skip
		var hit := space.intersect_ray(_q)
		var to: Vector3 = hit.position if hit else _q.to
		_seg(n, from, to)
		n += 1
		points.append(to)
		if not hit:
			break
		var c: Object = hit.collider
		if c.has_method("sun_hit"):
			c.sun_hit(to, delta)
		if c.has_method("mirror_normal"):
			var mn: Vector3 = c.mirror_normal()
			if d.dot(mn) < -0.05:
				d = d.bounce(mn).normalized()
				from = to
				_skip.clear()
				_skip.append(c.get_rid())
				continue
		break
	for i in range(n, MAX_SEG):
		_outer[i].visible = false
		_inner[i].visible = false
		_flares[i].visible = false
	var end: Vector3 = points[points.size() - 1]
	var back: Vector3 = (points[points.size() - 2] - end).normalized()
	_end_light.position = _inv * (end + back * 0.6)

func _seg(i: int, a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	var xf := Transform3D(Basis(), (a + b) / 2.0)
	if len > 0.01:
		var up := Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT
		xf = xf.looking_at(b, up)
	var w := 0.42 + 0.03 * sin(_t * 2.0 + i)
	_outer[i].transform = _inv * xf.scaled_local(Vector3(w, w, len))
	_inner[i].transform = _inv * xf.scaled_local(Vector3(0.13, 0.13, len))
	_flares[i].position = _inv * b
	_flares[i].scale = Vector3.ONE * (0.9 + 0.12 * sin(_t * 5.0 + i * 1.7))
	_outer[i].visible = true
	_inner[i].visible = true
	_flares[i].visible = true
