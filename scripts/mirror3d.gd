extends StaticBody3D
## A bronze mirror on a turning yoke (tomb light trial). Each hit turns it an
## eighth of a circle. Its polished face (local +Z) reflects the sunbeam.

var scannable := true
var scan_name := "BRONZE MIRROR"
var scan_text := "Polished bronze on a turning yoke, its face still bright after all these years. A strike will turn it an eighth of a circle."
var step := 0          # 0..7, eighths of a turn
var _yaw := 0.0
const H := 1.6         # height of the mirror centre

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	_yaw = step * PI / 4.0
	rotation.y = _yaw
	var bronze := Shrine.bronze()
	var face := StandardMaterial3D.new()
	face.albedo_color = Color(0.95, 0.78, 0.5)
	face.metallic = 1.0
	face.roughness = 0.08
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
	_mesh(st.commit(), bronze)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, xf, [Vector2(0.6, 0.04), Vector2(0.0, 0.05)], 28)
	_mesh(st.commit(), face)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.5, 1.5, 0.2)
	cs.shape = sh
	cs.position = Vector3(0, H, 0)
	add_child(cs)

func _mesh(mesh: Mesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)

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
	Util.flash(get_parent(), aim_pos(), Color(1.0, 0.85, 0.5), 0.5, 0.12)

func _physics_process(delta: float) -> void:
	rotation.y = move_toward(rotation.y, _yaw, delta * 3.2)
