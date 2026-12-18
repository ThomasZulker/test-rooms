extends StaticBody3D
## Wreckage across the way (CLAUDE PROPOSAL look: a fallen bulkhead plate,
## buckled, its torn edge still glowing). The charge shot's lesson: a plain
## shot only scorches it (a grey flash, as the engine shows "no effect"); a
## charged shot or a missile blows it apart, for good ("<room>:<key>" in the
## game's taken list). It is a lock-on target and carries no scan.

var size := Vector3(4.4, 3.4, 0.9)
var key := ""                 # set before it enters the tree; "" = comes back with the room
var broken := false
var _t := 0.0
var _edge: StandardMaterial3D

func _ready() -> void:
	add_to_group("lockable")
	add_to_group("debris")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position.y = size.y / 2.0
	add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := size.x
	var h := size.y
	# three buckled plates leaning on each other, and two beams through them
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(0.08, 0.0, 0.1)), Vector3(-w * 0.2, h * 0.5, 0.0)), Vector3(w * 0.62, h * 1.02, size.z * 0.5))
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(-0.1, 0.0, -0.16)), Vector3(w * 0.24, h * 0.46, 0.08)), Vector3(w * 0.56, h * 0.94, size.z * 0.5))
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 1.2)), Vector3(0.0, h * 0.82, -0.1)), Vector3(h * 0.5, w * 0.9, size.z * 0.4))
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(0.0, 0.2, 0.5)), Vector3(-w * 0.1, h * 0.35, 0.3)), Vector3(w * 1.05, 0.3, 0.3))
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(0.0, -0.15, -0.7)), Vector3(w * 0.1, h * 0.55, 0.32)), Vector3(w * 0.9, 0.24, 0.24))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props.dark_mat()
	add_child(mi)
	# the hot torn seam: this is what says "shoot here"
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.32)), Vector3(0.0, h * 0.5, size.z * 0.3)), Vector3(0.16, h * 0.9, 0.08))
	MeshGen.box(st, Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -0.9)), Vector3(w * 0.12, h * 0.62, size.z * 0.3)), Vector3(0.12, h * 0.5, 0.08))
	st.generate_tangents()
	var seam := MeshInstance3D.new()
	seam.mesh = st.commit()
	_edge = Util.mat(Color(1.0, 0.5, 0.15), 2.4, false)
	_edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seam.material_override = _edge
	add_child(seam)
	Util.light(self, Vector3(0, h * 0.5, 1.2), Color(1.0, 0.5, 0.2), 0.8, 5.0)

func _process(delta: float) -> void:
	_t += delta
	_edge.emission_energy_multiplier = 2.0 + 0.8 * sin(_t * 3.0)

func aim_pos() -> Vector3:
	return global_transform * Vector3(0, size.y * 0.5, size.z * 0.5)

func is_lockable() -> bool:
	return not broken

func breaks_to(kind: String) -> bool:
	return Hit.charged or kind == "missile"

func hit(_dmg: int, kind: String) -> void:
	if broken:
		return
	if not breaks_to(kind):
		var at := Hit.pos if Hit.pos.distance_to(aim_pos()) < size.length() else aim_pos()
		Util.flash(get_parent(), at, Color(0.6, 0.6, 0.6), 0.5, 0.15)
		return
	broken = true
	Perf.note("debris")
	if key != "" and Game.inst != null:
		Game.inst.taken[key] = true
	var p := aim_pos()
	Util.flash(get_parent(), p, Color(1.0, 0.6, 0.25), 3.0, 0.45)
	BeamFX.impact(get_parent(), p, global_basis.z, Color(1.0, 0.55, 0.2), 2.6)
	if Game.inst != null:
		Game.inst.shake(0.18, 0.4)
	queue_free()
