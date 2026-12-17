extends StaticBody3D
const ArtHook := preload("res://scripts/prologue/art_hook.gd")
## An Order seal (CLAUDE PROPOSAL): a disc of red sealing-glass in an iron
## collar, struck through with a single bar: the Order's mark is the refusal
## of a mark. The chaplains seal doors with them. Brittle: weapon fire breaks
## one. need = "missile": an iron-bound seal that only a missile cracks.
## Faces local +Z.

var scannable := true
var scan_name := "ORDER SEAL"
var scan_text := "Sealing-glass poured and stamped by the Order's chaplains: a circle struck through, the mark of those who keep no images. It holds this hatch shut. Brittle under weapon fire."
var log_cat := "Iconoclast Logs"
var need := ""
var on_broken := Callable()
var broken := false
var _glass: StandardMaterial3D
var _t := 0.0
var _told := false
var _art: Node3D                 # v2 art (assets/art2/props/order_seal*.glb), if present

func _ready() -> void:
	add_to_group("lockable")
	add_to_group("order_seals")
	if scannable:
		add_to_group("scannable")
	if need == "missile":
		scan_name = "IRON-BOUND SEAL"
		scan_text = "An Order seal cased in iron bands. Beam fire glances off. The concussion of a missile will crack it."
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.5
	cs.shape = sh
	add_child(cs)
	var art_name := "order_seal_iron" if need == "missile" else "order_seal"
	if ArtHook.has_prop(art_name):
		_art = ArtHook.load_prop(art_name)
		add_child(_art)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D.IDENTITY, [Vector2(0.34, 0.0), Vector2(0.5, 0.02), Vector2(0.54, 0.1), Vector2(0.5, 0.18), Vector2(0.36, 0.16), Vector2(0.34, 0.0)], 16)
	MeshGen.box(st, Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0, 0, 0.17)), Vector3(1.0, 0.11, 0.06))
	for k in 8:
		var b := Basis(Vector3.BACK, k * TAU / 8.0)
		MeshGen.box(st, Transform3D(b, b * Vector3(0, 0.52, 0.1)), Vector3(0.1, 0.1, 0.12))
	if need == "missile":
		for k in 3:
			MeshGen.box(st, Transform3D(Basis(Vector3.BACK, k * TAU / 6.0 + 0.5), Vector3(0, 0, 0.2)), Vector3(1.12, 0.09, 0.05))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props.dark_mat()
	add_child(mi)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.37
	cm.bottom_radius = 0.37
	cm.height = 0.1
	cm.radial_segments = 16
	cm.rings = 1
	disc.mesh = cm
	disc.rotation.x = PI / 2.0
	disc.position.z = 0.08
	_glass = Util.mat(Color(0.85, 0.1, 0.07), 2.2, false)
	_glass.roughness = 0.15
	disc.material_override = _glass
	add_child(disc)
	BeamFX.sprite(self, Color(1.0, 0.2, 0.12, 0.5), 1.5).position.z = 0.25

func _process(delta: float) -> void:
	_t += delta
	if _art:
		_art.pulse = 0.5 + 0.5 * sin(_t * 2.4)
		return
	_glass.emission_energy_multiplier = 2.0 + 0.7 * sin(_t * 2.4)

func aim_pos() -> Vector3:
	return global_transform * Vector3(0, 0, 0.15)

func is_lockable() -> bool:
	return not broken

func hit(_d: int, kind: String) -> void:
	if broken:
		return
	if need == "missile" and kind != "missile":
		Util.flash(get_parent(), aim_pos(), Color(0.7, 0.7, 0.7), 0.6, 0.15)
		var pl := get_tree().get_first_node_in_group("player")
		if not _told and pl and pl.hud:
			_told = true
			pl.hud.message("THE IRON-BOUND SEAL TURNS BEAM FIRE")
		return
	broken = true
	Perf.note("seal")
	var p := aim_pos()
	Util.flash(get_parent(), p, Color(1.0, 0.3, 0.15), 2.2, 0.35)
	BeamFX.impact(get_parent(), p, global_basis.z, Color(1.0, 0.25, 0.12), 1.4)
	if _art:                      # the collar stays on the door; the glass bursts
		var keep := _art.global_transform
		remove_child(_art)
		get_parent().add_child(_art)
		_art.global_transform = keep
		_art.shatter()
	if on_broken.is_valid():
		on_broken.call()
	queue_free()
