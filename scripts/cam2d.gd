extends Camera2D
## Follows the player with a little look-ahead in the facing direction.
var target: Node2D
var ahead := 0.0

func _process(delta: float) -> void:
	if not target:
		return
	ahead = move_toward(ahead, target.facing * 70.0, delta * 160.0)
	global_position = target.global_position + Vector2(ahead, -40)
