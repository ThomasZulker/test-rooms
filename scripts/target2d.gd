extends StaticBody2D
var center := Vector2.ZERO
var hp := 3
var dead_t := 0.0
var hit_t := 0.0
var t := 0.0

func _ready() -> void:
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 13
	cs.shape = c
	add_child(cs)
	t = randf() * 6.0

func hit(d: int, _kind: String) -> void:
	if dead_t > 0.0:
		return
	hp -= d
	hit_t = 0.1
	if hp <= 0:
		Util2D.puff(get_parent(), global_position, Color(1, 0.5, 0.2), 30.0, 0.4)
		dead_t = 4.0
		visible = false
		collision_layer = 0

func _physics_process(delta: float) -> void:
	if dead_t > 0.0:
		dead_t -= delta
		if dead_t <= 0.0:
			hp = 3
			visible = true
			collision_layer = 1
		return
	t += delta
	hit_t -= delta
	global_position = center + Vector2(sin(t * 0.9) * 40.0, sin(t * 2.1) * 10.0)
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 13, Color(1, 1, 1) if hit_t > 0.0 else Color(0.4, 0.38, 0.45))
	draw_arc(Vector2.ZERO, 17, t * 3.0, t * 3.0 + 4.0, 16, Color(1, 0.5, 0.15), 2.0)
	draw_circle(Vector2(4, 0), 5, Color(1, 0.3, 0.15))
