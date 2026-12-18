extends Node3D
## Wreckage adrift in the emergency field of the Wound (lv_breach): every
## child turns slowly about its own axis (meta "axis", "spin") and bobs a
## little. Scripted, so the art pass leaves it alone.
var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	var i := 0
	for c in get_children():
		i += 1
		var n := c as Node3D
		if n == null:
			continue
		var ax: Vector3 = n.get_meta("axis", Vector3.UP)
		n.rotate(ax, delta * float(n.get_meta("spin", 0.1)))
		n.position.y = float(n.get_meta("y0", n.position.y)) + sin(_t * 0.25 + i * 1.7) * 0.25
