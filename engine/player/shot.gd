extends Node3D
## A shot that moves by raycasting each physics frame, so fast shots never skip through walls.

var dir := Vector3.FORWARD
var speed := 48.0
var dmg := 1
var kind := "beam"
var life := 2.0
var homing: Node3D = null
var turn := 6.0
var color := Color(1.0, 0.85, 0.3)
var fx_size := 0.6
var exclude: Array[RID] = []
var charged := false
var source: Node = null

var _halo: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _t := 0.0
var _r := 0.12

func setup(radius: float) -> void:
	_r = radius
	fx_size = 1.4 if kind == "missile" else clampf(radius * 5.0, 0.6, 2.0)
	var big := radius > 0.2          # charged shot
	if absf(dir.normalized().dot(Vector3.UP)) < 0.99:
		look_at(global_position + dir, Vector3.UP)
	if kind == "missile":
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		mi.mesh = sm
		mi.material_override = Util.glow(color, 4.0)
		mi.scale = Vector3(0.6, 0.6, 1.8)
		add_child(mi)
		_halo = BeamFX.sprite(self, color, radius * 4.0)
		var tail := BeamFX.sprite(self, color, 1.0, "streak")
		tail.scale = Vector3(radius * 2.5, radius * 2.5, 1.2)
		tail.position.z = 0.7
		_light = BeamFX.shot_light(self, color, 1.5, 5.0)
		return
	# Beam bolt: white-hot core, coloured halo, a tapered streak behind, and
	# for the Pulse (power) beam two sparks corkscrewing around it.
	_halo = BeamFX.sprite(self, color, radius * 5.5)
	BeamFX.sprite(self, color.lerp(Color.WHITE, 0.75), radius * 1.8)
	var len := 2.4 if big else 1.5
	var tail := BeamFX.sprite(self, color, 1.0, "streak")
	tail.scale = Vector3(radius * 3.0, radius * 3.0, len)
	tail.position.z = len * 0.45
	var inner := BeamFX.sprite(self, color.lerp(Color.WHITE, 0.6), 1.0, "streak")
	inner.scale = Vector3(radius * 1.2, radius * 1.2, len * 0.7)
	inner.position.z = len * 0.3
	if kind == "pulse" or big:
		for i in (3 if big else 2):
			_sparks.append(BeamFX.sprite(self, color.lerp(Color.WHITE, 0.3), radius * 1.4))
	_light = BeamFX.shot_light(self, color, 3.0 if big else 1.8, 9.0 if big else 6.0)

func _process(delta: float) -> void:
	_t += delta
	var n := _sparks.size()
	for i in n:
		var a := _t * 28.0 + TAU * i / n
		_sparks[i].position = Vector3(cos(a), sin(a), 0.25 + 0.15 * sin(_t * 9.0 + i)) * _r * 2.2
	if _halo:
		_halo.scale = Vector3.ONE * _r * 5.5 * (0.9 + 0.15 * sin(_t * 47.0))

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if homing and is_instance_valid(homing) and homing.is_lockable():
		var aim: Vector3 = homing.aim_pos() if homing.has_method("aim_pos") else homing.global_position
		var want := (aim - global_position).normalized()
		dir = dir.slerp(want, minf(1.0, turn * delta)).normalized()
	var from := global_position
	var to := from + dir * speed * delta
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		Hit.deal(hit.collider, dmg, kind, hit.position, dir, charged, source)
		BeamFX.impact(get_parent(), hit.position, hit.normal, color, fx_size)
		if kind == "missile":
			Util.flash(get_parent(), hit.position, color, fx_size)
			# Splash: things next to the impact take a lighter hit (Prime missiles have a blast radius).
			var skip: Array[RID] = exclude.duplicate()
			if hit.collider is CollisionObject3D:
				skip.append(hit.collider.get_rid())
			Hit.blast(get_world_3d(), hit.position, 1.6, 1, "missile", source, skip)
		queue_free()
		return
	global_position = to
	if dir.length() > 0.0 and absf(dir.dot(Vector3.UP)) < 0.99:
		look_at(to + dir, Vector3.UP)
