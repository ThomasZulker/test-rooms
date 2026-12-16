extends Area3D
## Elevator between areas (Prime-style): stand on the pad and the lift takes
## you to another area after a moment. The game fades out, unloads every room,
## builds the destination and fades back in.

var dest_room := ""
var dest_pos := Vector3.ZERO
var dest_yaw := 0.0
var label := "ELEVATOR"
var scannable := true
var scan_name := "ELEVATOR"
var scan_text := ""
var _hold := 0.0
var _player: Node = null
var _ring: MeshInstance3D
const WAIT := 1.2

func _ready() -> void:
	add_to_group("scannable")
	if scan_text == "":
		scan_text = "Transit lift. Destination: %s. Stand on the platform to travel." % label
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.3
	sh.height = 2.0
	cs.shape = sh
	cs.position.y = 1.0
	add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Vector2(0.0, 0.08), Vector2(1.6, 0.08), Vector2(1.8, 0.0)], 8)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Shrine.bronze()
	add_child(mi)
	_ring = BeamFX.sprite(self, Color(1.0, 0.7, 0.3, 0.6), 1.0, "sprite", true)
	_ring.basis = Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(3.2, 3.2, 3.2))
	(_ring.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_ring.position.y = 0.1
	body_entered.connect(func(b): if b.has_method("has_power"): _player = b)
	body_exited.connect(func(b): if b == _player:
		_player = null
		_hold = 0.0)

func is_lockable() -> bool:
	return false

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1, 0)

func _physics_process(delta: float) -> void:
	if _player == null or _player.cutscene:
		return
	_hold += delta
	(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.6 + 0.4 * minf(_hold / WAIT, 1.0)
	if _hold >= WAIT:
		_hold = -999.0
		get_tree().get_first_node_in_group("game").travel(dest_room, dest_pos, dest_yaw, label)
