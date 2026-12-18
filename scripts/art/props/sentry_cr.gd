extends Node3D
## Art for the Crusader deck sentry gun (assets/art2/props/sentry_cr.glb), the
## model of the engine's "bulwark" kind. Faces -Z, origin on the floor.
## Joints the enemy code drives: "Head" (yaw), "Eye" under it (swells in the tell).
##   set_tell(k)      the lens: dull red at rest, hot and bright at 1
##   set_hurt(k)      from half its hit points gone the helm is scorched
##   standby = true   head down in its collar, shutter shut, lens dark (the
##                    sleeping sentries of the hold; ArtEnts sets it)
const DIM := Color(0.85, 0.10, 0.06)
const HOT := Color(1.0, 0.80, 0.52)

var standby := false: set = set_standby
var _glow: ShaderMaterial
var _head: Node3D
var _head_y := 1.1
var _drop := 0.42
var _scorched := false

func _ready() -> void:
	var sc := Art2.sidecar("sentry_cr", "props")
	_head_y = sc.get("head_y", 1.1)
	_drop = sc.get("standby_drop", 0.42)
	_head = find_child("Head", true, false) as Node3D
	var eye := find_child("Eye", true, false) as MeshInstance3D
	if eye:
		_glow = (Art2.material("glow_ffffff_2", null) as ShaderMaterial).duplicate()
		_glow.set_shader_parameter("rim", 0.1)
		eye.set_surface_override_material(0, _glow)
	set_tell(0.0)
	_pose()

func set_tell(k: float) -> void:
	if _glow:
		_glow.set_shader_parameter("color", DIM.lerp(HOT, k))
		_glow.set_shader_parameter("energy", 1.5 + 3.5 * k)

func set_hurt(k: float) -> void:
	if k < 0.5 or _scorched or _head == null:
		return
	_scorched = true
	var mi := _head as MeshInstance3D
	if mi == null:
		return
	for i in mi.mesh.get_surface_count():
		var m := mi.get_surface_override_material(i) as ShaderMaterial
		if m and m.shader and m.shader.resource_path.ends_with("prop.gdshader"):
			var d: ShaderMaterial = m.duplicate()
			d.set_shader_parameter("tint", Color(0.62, 0.36, 0.30))
			mi.set_surface_override_material(i, d)

func set_standby(on: bool) -> void:
	standby = on
	if is_node_ready():
		_pose()

func _pose() -> void:
	if _head:
		_head.position.y = _head_y - (_drop if standby else 0.0)
	for nm: String in ["Eye", "Shutter"]:
		var n := find_child(nm, true, false) as Node3D
		if n:
			n.visible = standby == (nm == "Shutter")
