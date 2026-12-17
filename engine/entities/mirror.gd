extends StaticBody3D
## A bronze mirror on a turning yoke (the sunlight trial). Each hit turns it
## an eighth of a circle. Its polished face (local +Z) reflects the sunbeam.
##   step   0..7, eighths of a turn it starts at (this, not yaw, sets its facing)

const Kit := preload("res://engine/entities/kit.gd")
const H := 1.6             # height of the mirror centre above pos

var step := 0
var scannable := true
var scan_name := "BRONZE MIRROR"
var scan_text := "Polished bronze on a turning yoke, its face still bright after all these years. A strike will turn it an eighth of a circle."
var _yaw := 0.0

static var _frame: Mesh
static var _face: Mesh
static var _face_mat: StandardMaterial3D
static var _shape: BoxShape3D

static func _build() -> void:
	_face_mat = StandardMaterial3D.new()
	_face_mat.albedo_color = Color(0.95, 0.78, 0.5)
	_face_mat.metallic = 1.0
	_face_mat.roughness = 0.08
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf := Transform3D(Basis(), Vector3(0, H, 0))
	MeshGen.lathe(st, xf, [Vector2(0.62, -0.06), Vector2(0.72, -0.05), Vector2(0.74, 0.0), Vector2(0.72, 0.06), Vector2(0.6, 0.07), Vector2(0.6, 0.04)], 28)
	MeshGen.lathe(st, xf, [Vector2(0.0, -0.08), Vector2(0.55, -0.08), Vector2(0.62, -0.06)], 28)  # back plate
	MeshGen.box(st, Transform3D(Basis(), Vector3(0.82, H - 0.45, 0)), Vector3(0.1, 1.2, 0.14))
	MeshGen.box(st, Transform3D(Basis(), Vector3(-0.82, H - 0.45, 0)), Vector3(0.1, 1.2, 0.14))
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.95, 0)), Vector3(1.74, 0.1, 0.18))
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(0.18, 0.9, 0.18))
	st.generate_tangents()
	_frame = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, xf, [Vector2(0.6, 0.04), Vector2(0.0, 0.05)], 28)
	_face = st.commit()
	_shape = BoxShape3D.new()
	_shape.size = Vector3(1.5, 1.5, 0.2)

func _ready() -> void:
	add_to_group("mirrors")
	if scannable:
		add_to_group("scannable")
	if _frame == null:
		_build()
	_yaw = step * PI / 4.0
	rotation.y = _yaw
	Kit.mesh(self, _frame, Shrine.bronze())
	Kit.mesh(self, _face, _face_mat)
	var cs := CollisionShape3D.new()
	cs.shape = _shape
	cs.position = Vector3(0, H, 0)
	add_child(cs)

func is_lockable() -> bool:
	return true

func aim_pos() -> Vector3:
	return global_position + Vector3(0, H, 0)

## Outward normal of the polished face (world space).
func mirror_normal() -> Vector3:
	return global_basis.z.normalized()

func hit(_dmg: int, _kind: String) -> void:
	step = (step + 1) % 8
	_yaw += PI / 4.0
	Kit.flash(self, aim_pos(), Color(1.0, 0.85, 0.5), 0.5, 0.12)

func _physics_process(delta: float) -> void:
	if rotation.y != _yaw:
		rotation.y = move_toward(rotation.y, _yaw, delta * 3.2)
