extends Node3D
## A slow enemy bolt. Moves by raycast; hurts the player on contact.

var dir := Vector3.FORWARD
var speed := 12.0
var dmg := 8
var life := 4.0
var exclude := []

func _ready() -> void:
	var m := Util.glow(Color(1.0, 0.35, 0.25), 4.0)
	Util.part(self, Vector3.ZERO, Vector3.ONE, m, 0.22)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and p.has_method("hurt") and Util.touching(p, global_position, 0.25):
		p.hurt(dmg, global_position)
		Util.flash(get_parent(), global_position, Color(1.0, 0.35, 0.25), 0.8)
		queue_free()
		return
	var from := global_position
	var to := from + dir * speed * delta
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		if hit.collider.has_method("hurt"):
			hit.collider.hurt(dmg, global_position)
		Util.flash(get_parent(), hit.position, Color(1.0, 0.35, 0.25), 0.8)
		queue_free()
		return
	global_position = to
