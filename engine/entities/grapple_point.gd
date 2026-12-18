extends StaticBody3D
## A grapple point: hold LT on it within T.grapple_range, standing or in the
## air, and the grapple line latches on (the swing is in player.gd). A bronze ring turning slowly round a blue core, with a soft
## glow the eye (and the HUD's lock marker) finds from across a room.

const Kit := preload("res://engine/entities/kit.gd")

var scannable := true
var scan_name := "GRAPPLE POINT"
var scan_text := "Magnetic anchor. Hold LT on it to latch the grapple line and swing. Let go to jump off."
var log_cat := "Scans"
var _ring: MeshInstance3D

static var _ring_mesh: Mesh
static var _core_mesh: SphereMesh
static var _core_mat: Material
static var _shape: SphereShape3D

static func _build() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D.IDENTITY, [Vector2(0.45, -0.06), Vector2(0.6, -0.08), Vector2(0.66, 0.0), Vector2(0.6, 0.08), Vector2(0.45, 0.06), Vector2(0.45, -0.06)], 20)
	for k in 4:
		var b := Basis(Vector3.BACK, k * TAU / 4.0)
		MeshGen.box(st, Transform3D(b, b * Vector3(0, 0.72, 0)), Vector3(0.12, 0.22, 0.12))
	st.generate_tangents()
	_ring_mesh = st.commit()
	_core_mesh = SphereMesh.new()
	_core_mesh.radius = 0.25
	_core_mesh.height = 0.5
	_core_mesh.radial_segments = 10
	_core_mesh.rings = 5
	_core_mat = Util.glow(Color(0.45, 0.85, 1.0), 2.5)
	_shape = SphereShape3D.new()
	_shape.radius = 0.5

func _ready() -> void:
	add_to_group("lockable")
	add_to_group("grapple_points")
	if scannable:
		add_to_group("scannable")
	if _ring_mesh == null:
		_build()
	var cs := CollisionShape3D.new()
	cs.shape = _shape
	add_child(cs)
	_ring = Kit.mesh(self, _ring_mesh, Shrine.bronze())
	Kit.mesh(self, _core_mesh, _core_mat)
	BeamFX.sprite(self, Color(0.45, 0.85, 1.0), 1.3)

func _process(delta: float) -> void:
	_ring.rotate_y(delta * 0.8)

func is_lockable() -> bool:
	return true

func grapple_point() -> Vector3:
	return global_position

func aim_pos() -> Vector3:
	return global_position
