extends Node3D
## Root of an enemy's art scene, res://assets/art2/enemies/<kind>.tscn (the
## contract is in docs/ENEMIES.md, "Art models"). The model itself is a prop
## built by tools/art2/enemies/<name>.py (assets/art2/props/<name>.glb, its
## joints are nodes of that file, its behaviour is scripts/art/props/<name>.gd);
## this root only brings it in when the scene is instanced, so the engine finds
## the joints at once, and passes the calls on.
@export var prop := ""
var model: Node3D

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED and model == null and prop != "" and Art2.has_prop(prop):
		model = Art2.load_prop(prop)
		add_child(model)

## The wind-up glow, 0 (rest) .. 1 (about to strike).
func set_tell(k: float) -> void:
	if model and model.has_method("set_tell"):
		model.call("set_tell", k)

## How hurt it is, 0 (whole) .. 1 (dead). Optional for the engine to call.
func set_hurt(k: float) -> void:
	if model and model.has_method("set_hurt"):
		model.call("set_hurt", k)
