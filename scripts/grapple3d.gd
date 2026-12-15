extends StaticBody3D
## A grapple point: lock on (LT) in mid-air within range and the grapple beam
## latches on. A glowing ring around a blue core, slowly turning.

var scannable := true
var scan_name := "GRAPPLE POINT"
var scan_text := "Magnetic anchor. Lock on in mid-air to latch the grapple beam and swing."
var _ring: Node3D

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.5
	cs.shape = sh
	add_child(cs)
	_ring = Node3D.new()
	add_child(_ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D.IDENTITY, [Vector2(0.45, -0.06), Vector2(0.6, -0.08), Vector2(0.66, 0.0), Vector2(0.6, 0.08), Vector2(0.45, 0.06), Vector2(0.45, -0.06)], 20)
	for k in 4:
		var b := Basis(Vector3.BACK, k * TAU / 4.0)
		MeshGen.box(st, Transform3D(b, b * Vector3(0, 0.72, 0)), Vector3(0.12, 0.22, 0.12))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Shrine.bronze()
	_ring.add_child(mi)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sm.radial_segments = 10
	sm.rings = 5
	core.mesh = sm
	core.material_override = Util.glow(Color(0.45, 0.85, 1.0), 2.5)
	add_child(core)
	BeamFX.sprite(self, Color(0.45, 0.85, 1.0), 1.3)

func _process(delta: float) -> void:
	_ring.rotate_y(delta * 0.8)

func is_lockable() -> bool:
	return true

func grapple_point() -> Vector3:
	return global_position

func aim_pos() -> Vector3:
	return global_position
