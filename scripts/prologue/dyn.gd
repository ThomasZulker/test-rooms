extends Node3D
## A moving or changing set piece (a bulkhead that opens, a lift, the Order's
## courier, a fire). It carries a script only so that the art pass leaves it
## and everything under it alone: scripts/art/art_dress.gd hides and replaces
## every mesh that has NO scripted node between it and the room root.
## Give it a model later by adding res://assets/props/<name>.glb.

## Slide to a local position over t seconds (returns the tween).
func slide(to: Vector3, t: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(self, "position", to, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw
