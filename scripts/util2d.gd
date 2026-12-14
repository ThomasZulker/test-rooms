class_name Util2D
## 2D effect helpers.

static func puff(parent: Node, pos: Vector2, color: Color, size := 14.0, time := 0.25) -> void:
	var n := Node2D.new()
	n.set_script(preload("res://scripts/puff2d.gd"))
	n.color = color
	n.size = size
	n.time = time
	parent.add_child(n)
	n.global_position = pos
