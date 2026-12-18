extends Node3D
## Art for the Thurifer, the Order's censer engine (assets/art2/props/thurifer_od.glb),
## the model of the engine's "drone" kind. Faces -Z, origin at its centre.
## Joint the enemy code drives: "Ring" (tumbled, faster as it arms).
##   set_tell(k)   the embers in its mouth, its lid and on the ring: a dull
##                 red at rest, white-hot at 1
const DIM := Color(0.95, 0.22, 0.05)
const HOT := Color(1.0, 0.86, 0.55)

var _glow: ShaderMaterial

func _ready() -> void:
	_glow = (Art2.material("glow_ffffff_2", null) as ShaderMaterial).duplicate()
	_glow.set_shader_parameter("rim", 0.15)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src and src.resource_name.begins_with("glow"):
				mi.set_surface_override_material(i, _glow)
	set_tell(0.0)

func set_tell(k: float) -> void:
	if _glow:
		_glow.set_shader_parameter("color", DIM.lerp(HOT, k))
		_glow.set_shader_parameter("energy", 1.3 + 3.2 * k)
