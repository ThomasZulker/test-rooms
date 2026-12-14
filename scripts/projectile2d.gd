extends Node2D
var dir := Vector2.RIGHT
var speed := 600.0
var dmg := 1
var kind := "beam"
var color := Color.YELLOW
var radius := 4.0
var life := 1.2
var exclude: Array[RID] = []

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var from := global_position
	var to := from + dir * speed * delta
	var q := PhysicsRayQueryParameters2D.create(from, to)
	q.exclude = exclude
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit:
		if hit.collider.has_method("hit"):
			hit.collider.hit(dmg, kind)
		Util2D.puff(get_parent(), hit.position, color, radius * 3.0)
		queue_free()
		return
	global_position = to
	queue_redraw()

func _draw() -> void:
	if kind == "missile":
		draw_line(-dir * 12, dir * 4, color, 6)
		draw_line(-dir * 22, -dir * 12, Color(1, 0.8, 0.4, 0.5), 3)
	else:
		draw_circle(Vector2.ZERO, radius, color)
		draw_line(-dir * radius * 3, Vector2.ZERO, Color(color, 0.4), radius)
