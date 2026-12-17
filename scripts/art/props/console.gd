extends Node3D
## Art for the Crusader bay console (assets/art2/props/console.glb and
## console_wall.glb). Art2.load_prop() attaches this to the prop's root.
##   var art := Art2.load_prop("console")
##   art.color = Color(1.0, 0.55, 0.18)   # screen colour, any time
##   art.used = true                      # dim, one steady line, lamp stops blinking
const SCREEN := preload("res://assets/art2/shaders/screen.gdshader")

var color := Color(0.45, 0.8, 1.0): set = set_color
var used := false: set = set_used
## The screen throws a little of its colour on the console itself. The light
## only reaches visual layer 1 (props), never the baked room meshes, so it
## costs one small extra pass. Set false before adding to the tree to skip it.
var screen_light := true
var _mat: ShaderMaterial
var _light: OmniLight3D

func _ready() -> void:
	var scr := find_child("Screen", true, false) as MeshInstance3D
	if scr == null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = SCREEN
	# every console shows its own text, the same one each visit
	_mat.set_shader_parameter("seed", fposmod(global_position.x * 3.7 + global_position.z * 1.3 + global_position.y, 50.0))
	for i in scr.mesh.get_surface_count():
		scr.set_surface_override_material(i, _mat)
	if screen_light:
		_light = OmniLight3D.new()
		_light.omni_range = 1.5
		_light.omni_attenuation = 1.4
		_light.light_cull_mask = 1
		_light.shadow_enabled = false
		_light.light_specular = 0.3
		scr.add_child(_light)
		_light.position = scr.transform.basis.inverse() * (global_transform.basis * Vector3(0, -0.05, 0.42))
	_apply()

func set_color(c: Color) -> void:
	color = c
	_apply()

func set_used(u: bool) -> void:
	used = u
	_apply()

func _apply() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("color", color)
	_mat.set_shader_parameter("used", 1.0 if used else 0.0)
	if _light:
		_light.light_color = color.lerp(Color.WHITE, 0.25)
		_light.light_energy = 0.45 if used else 1.3

## World position of the middle of the screen (for scan markers and lock-on).
func screen_pos() -> Vector3:
	var scr := find_child("Screen", true, false) as Node3D
	return scr.global_position if scr else global_position + Vector3(0, 1.45, 0)
