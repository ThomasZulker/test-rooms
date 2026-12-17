extends Node3D
## The middle of the sanctum balcony (node "BalconyMid"): solid until
## collapse() is called, then it breaks into slabs and falls into the quench
## spillway underneath, taking whoever stands on it. The room builds the
## pieces and calls setup(); scripts/prologue/ritual.gd collapse_balcony()
## (or the director) calls collapse(). Safe to call twice.

signal collapsed

var is_collapsed := false
var col: StaticBody3D            # its collision: removed on collapse
var chunks: Array[Node3D] = []   # the slabs that fall
var _vel: Array[Vector3] = []
var _spin: Array[Vector3] = []
var _falling := false
var _t := 0.0

func setup(body: StaticBody3D, pieces: Array) -> void:
	col = body
	for p in pieces:
		chunks.append(p)

func collapse() -> void:
	if is_collapsed:
		return
	is_collapsed = true
	if col and is_instance_valid(col):
		col.queue_free()
		col = null
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for c in chunks:
		_vel.append(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-2.5, -0.5), rng.randf_range(-0.6, 0.2)))
		_spin.append(Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.7, 0.7)))
	_falling = true
	# Dust where it broke off.
	var p := CPUParticles3D.new()
	p.mesh = BeamFX.quad()
	p.material_override = BeamFX.mat(Color.WHITE, "smoke")
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 40
	p.lifetime = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.0, 0.2, 2.5)
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, -1.5, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.6
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.7, 0.62, 0.52, 0.0), Color(0.7, 0.62, 0.52, 0.4), Color(0.55, 0.48, 0.4, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	p.color_ramp = g
	p.position = Vector3(0, -0.2, -2.5)
	add_child(p)
	p.emitting = true
	Perf.note("balcony collapse")
	collapsed.emit()

func _physics_process(delta: float) -> void:
	if not _falling:
		return
	_t += delta
	for i in chunks.size():
		var c := chunks[i]
		if not is_instance_valid(c):
			continue
		_vel[i].y = maxf(_vel[i].y - 34.0 * delta, -31.0)
		c.position += _vel[i] * delta
		c.rotation += _spin[i] * delta
		if c.position.y < -48.0:
			c.visible = false
	if _t > 4.0:
		_falling = false
