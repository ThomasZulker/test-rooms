extends Node2D
## Draws solid tiles with a lit top edge, so ledges read clearly.
var cells: Array[Vector2i] = []
var set_ := {}

func _draw() -> void:
	for c in cells:
		set_[c] = true
	var base := Color(0.27, 0.31, 0.36)
	var inner := Color(0.21, 0.24, 0.28)
	var top := Color(0.45, 0.85, 0.85)
	for c in cells:
		var r := Rect2(Vector2(c) * 32.0, Vector2(32, 32))
		draw_rect(r, base)
		draw_rect(r.grow(-3), inner)
		if not set_.has(c + Vector2i(0, -1)):
			draw_rect(Rect2(r.position, Vector2(32, 3)), top)
