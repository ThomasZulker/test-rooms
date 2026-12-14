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

func setup(radius: float) -> void:
	fx_size = 1.4 if kind == "missile" else clampf(radius * 5.0, 0.6, 2.0)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	mi.material_override = Util.glow(color, 4.0)
	add_child(mi)
	if kind == "missile":
		mi.scale = Vector3(0.6, 0.6, 1.8)
	# No light on shots: every extra light makes nearby objects draw again, and
	# rapid fire adds them mid-frame. The glowing material + bloom carries the look.

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if homing and is_instance_valid(homing) and homing.is_lockable():
		var want := (homing.global_position - global_position).normalized()
		dir = dir.slerp(want, minf(1.0, turn * delta)).normalized()
	var from := global_position
	var to := from + dir * speed * delta
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		if hit.collider.has_method("hit"):
			hit.collider.hit(dmg, kind)
		Util.flash(get_parent(), hit.position, color, fx_size)
		queue_free()
		return
	global_position = to
	if dir.length() > 0.0 and absf(dir.dot(Vector3.UP)) < 0.99:
		look_at(to + dir, Vector3.UP)
