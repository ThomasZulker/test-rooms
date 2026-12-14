extends Area2D
func _ready() -> void:
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 12
	cs.shape = c
	add_child(cs)
	body_entered.connect(func(b):
		if b.has_method("add_missiles"):
			b.add_missiles(5)
			Util2D.puff(get_parent(), global_position, Color(0.3, 1, 0.6), 30.0, 0.4)
			queue_free())

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var y := sin(Time.get_ticks_msec() * 0.004) * 3.0
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10 + y), Vector2(8, 6 + y), Vector2(-8, 6 + y)]), Color(0.3, 1.0, 0.6))
