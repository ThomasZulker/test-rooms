extends Area3D
## Save station: step into the light column. Energy and missiles are refilled
## and the game is saved. Steps out and back in to save again.

var scannable := true
var scan_name := "SAVE STATION"
var scan_text := "Step into the light to restore energy and missiles and record your progress."
var _inside := false
var _col: MeshInstance3D
var _t := 0.0

func _ready() -> void:
	add_to_group("scannable")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.1
	sh.height = 2.6
	cs.shape = sh
	cs.position.y = 1.3
	add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.0, 0.12), Vector2(1.2, 0.12), Vector2(1.45, 0.05), Vector2(1.5, 0.0)], 24)
	MeshGen.lathe(st, Transform3D(up, Vector3(0, 3.2, 0)), [Vector2(1.5, 0.0), Vector2(1.45, -0.08), Vector2(1.2, -0.15), Vector2(0.0, -0.15)], 24)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Shrine.bronze()
	add_child(mi)
	_col = BeamFX.sprite(self, Color(0.5, 0.85, 1.0, 0.5), 1.0, "beam", true)
	_col.basis = Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1.6, 1.6, 3.1))
	_col.position.y = 1.6
	Util.light(self, Vector3(0, 2.0, 0), Color(0.5, 0.85, 1.0), 1.2, 6.0)
	body_entered.connect(_on_enter)
	body_exited.connect(func(b): if b.has_method("has_power"): _inside = false)

func is_lockable() -> bool:
	return false

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.5, 0)

func _process(delta: float) -> void:
	_t += delta
	(_col.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.15 * sin(_t * 2.0)

func _on_enter(b: Node) -> void:
	if not b.has_method("has_power") or _inside:
		return
	_inside = true
	var game := get_tree().get_first_node_in_group("game")
	b.energy = b.max_energy
	b.missiles = b.max_missiles
	var ok := SaveGame.write(game)
	Perf.note("saved")
	if b.hud:
		b.hud.message("ENERGY AND MISSILES RESTORED.  PROGRESS SAVED." if ok else "SAVE FAILED")
	Util.flash(get_parent(), global_position + Vector3(0, 1.4, 0), Color(0.5, 0.85, 1.0), 2.0, 0.5)
