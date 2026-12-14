extends Node2D
var color := Color.WHITE
var size := 14.0
var time := 0.25
var t := 0.0

func _process(delta: float) -> void:
	t += delta
	if t >= time:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var k := t / time
	draw_circle(Vector2.ZERO, size * (0.3 + k), Color(color, 1.0 - k))
