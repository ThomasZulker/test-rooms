extends Node2D
## Distant rock silhouettes for depth.
func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		var x := rng.randf_range(-200, 2600)
		var w := rng.randf_range(60, 260)
		var h := rng.randf_range(200, 900)
		draw_rect(Rect2(x, 1100 - h, w, h), Color(0.05, 0.08, 0.1))
	for i in 25:
		var x := rng.randf_range(-200, 2600)
		draw_rect(Rect2(x, -100, rng.randf_range(40, 160), rng.randf_range(100, 400)), Color(0.04, 0.065, 0.085))
	for i in 60:
		draw_circle(Vector2(rng.randf_range(0, 2400), rng.randf_range(0, 1000)), rng.randf_range(1, 2.5), Color(0.3, 0.7, 0.75, 0.25))
