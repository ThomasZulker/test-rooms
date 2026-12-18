extends Node3D
## Art for the Crusader ready-use locker (assets/art2/props/locker_cr.glb): the
## wall locker you stand at to reload. Art2.load_prop() attaches this.
##   var art := Art2.load_prop("locker_cr")    # origin on the floor at the wall, faces +z
##   art.kind = "arms"                         # "arms" missiles | "aid" energy cells | "muster" both
## The kind picks what stands in the niche and the colour of every lamp (the
## niche window, the step strip, the status lamps up the sides). Nothing here
## runs per frame: the slow swell of the lamps is in the shaders.
const COLORS := {"arms": Color(1.0, 0.55, 0.15), "aid": Color(0.4, 0.95, 0.6), "muster": Color(0.5, 0.85, 1.0)}
const STOCKS := ["arms", "aid", "muster"]

var kind := "arms": set = set_kind
static var _mats := {}     # "glow|arms" / "lamps|arms" -> material shared by every locker of that kind

func _ready() -> void:
	_apply()

func set_kind(k: String) -> void:
	kind = k if COLORS.has(k) else "arms"
	if is_node_ready():
		_apply()

## The colour this locker's lamps burn in.
func color() -> Color:
	return COLORS[kind]

func _apply() -> void:
	for s: String in STOCKS:
		var n := find_child("Stock" + s.capitalize(), true, false) as Node3D
		if n:
			n.position = Vector3.ZERO       # parked beside the body in the file (clean baked shading)
			n.visible = s == kind
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var nm: String = src.resource_name if src else ""
			if nm.begins_with("glow"):
				mi.set_surface_override_material(i, _mat("glow", nm))
			elif nm.begins_with("lamps_"):
				mi.set_surface_override_material(i, _mat("lamps", nm))

func _mat(what: String, src_name: String) -> ShaderMaterial:
	var key := what + "|" + kind
	if not _mats.has(key):
		var m: ShaderMaterial = (Art2.material(src_name, null) as ShaderMaterial).duplicate()
		m.set_shader_parameter("color", COLORS[kind])
		m.set_shader_parameter("energy", 1.25 if what == "glow" else 1.1)
		m.set_shader_parameter("breathe", 0.16)
		_mats[key] = m
		Art2.made.append(m)
	return _mats[key]
