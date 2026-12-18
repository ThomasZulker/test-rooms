extends Node3D
## Art for the Reader, the Order's armed brother (assets/art2/props/reader_od.glb),
## the model of the engine's "warden" kind. Faces -Z, origin at its feet.
## Joint the enemy code drives: "ArmR" (pivot at the right shoulder, pitched
## up to shove and to aim the bolt-caster).
##   set_tell(k)   the bolt-caster's mouth and the slit of the helm: a dull
##                 ember at rest, white-hot at 1
const DIM := Color(0.75, 0.16, 0.04)
const HOT := Color(1.0, 0.85, 0.5)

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
		_glow.set_shader_parameter("energy", 1.2 + 3.4 * k)
