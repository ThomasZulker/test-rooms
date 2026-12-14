extends Node2D
var fuse := 0.8
var player: Node

func _process(delta: float) -> void:
	fuse -= delta
	queue_redraw()
	if fuse <= 0.0:
		_explode()

func _explode() -> void:
	Util2D.puff(get_parent(), global_position, Color(1.0, 0.8, 0.3), 40.0, 0.3)
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = 40.0
	q.shape = c
	q.transform = Transform2D(0, global_position)
	for r in get_world_2d().direct_space_state.intersect_shape(q, 16):
		if r.collider.has_method("hit"):
			r.collider.hit(2, "bomb")
	if player and player.pose == player.Pose.BALL:
		if (player.global_position + Vector2(0, -10)).distance_to(global_position) < 34.0:
			player.bomb_jump()
	queue_free()

func _draw() -> void:
	var on := int(fuse * 12.0) % 2 == 0
	draw_circle(Vector2.ZERO, 5, Color(1, 0.9, 0.4) if on else Color(1, 0.3, 0.1))
