extends StaticBody2D
var need := "missile"

func _ready() -> void:
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(32, 32)
	cs.shape = r
	add_child(cs)

func hit(_d: int, kind: String) -> void:
	if kind != need:
		return
	Util2D.puff(get_parent(), global_position, Color(1, 0.6, 0.2), 30.0, 0.35)
	queue_free()

func _draw() -> void:
	var col := Color(1.0, 0.45, 0.12) if need == "missile" else Color(0.9, 0.8, 0.25)
	draw_rect(Rect2(-16, -16, 32, 32), col)
	draw_rect(Rect2(-13, -13, 26, 26), col.darkened(0.35))
	draw_line(Vector2(-10, -10), Vector2(2, 0), col, 2)
	draw_line(Vector2(2, 0), Vector2(-4, 10), col, 2)
