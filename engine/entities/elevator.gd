extends Node3D
## Elevator between areas (Prime-style): stand on the pad and after a moment
## the lift takes you away. The game fades out, drops every room, builds the
## destination and fades back in. Arriving on a pad does not send you straight
## back: you have to step off it first.
##   dest_room, dest_pos, dest_yaw   where it goes
##   label                           shown on arrival ("" = the area's name)

const Kit := preload("res://engine/entities/kit.gd")
const WAIT := 1.2
const RADIUS := 1.3

var dest_room := ""
var dest_pos := Vector3.ZERO
var dest_yaw := 0.0
var label := ""
var scannable := true
var scan_name := "ELEVATOR"
var scan_text := ""
var hold := 0.0
var _armed := false        # the player has been seen off the pad
var _sent := false
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D

static var _pad: Mesh

static func pad_mesh() -> Mesh:
	if _pad == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Vector2(1.8, 0.0), Vector2(1.6, 0.08), Vector2(0.0, 0.08)], 8)   # rim first, so the top faces up
		st.generate_tangents()
		_pad = st.commit()
	return _pad

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	if scan_text == "":
		var where := label if label != "" else RoomDB.area_name(RoomDB.area(dest_room)).to_upper()
		scan_text = "Transit lift. Destination: %s. Stand on the platform to travel." % where
	Kit.mesh(self, pad_mesh(), Shrine.bronze())
	# The ring brightens while you wait, so it needs its own material copy.
	_ring = BeamFX.sprite(self, Color(1.0, 0.7, 0.3, 0.6), 1.0, "sprite", true)
	_ring.basis = Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(3.2, 3.2, 3.2))
	_ring_mat = _ring.material_override
	_ring_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_ring.position.y = 0.1

func is_lockable() -> bool:
	return scannable

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1, 0)

func _physics_process(delta: float) -> void:
	var p := Kit.player()
	if p == null:
		return
	if not Kit.on_pad(p, global_position, RADIUS):
		_armed = true
		_sent = false
		if hold != 0.0:
			hold = 0.0
			_ring_mat.albedo_color.a = 0.6
		return
	if not _armed or _sent or p.cutscene or p.dead:
		return
	hold += delta
	_ring_mat.albedo_color.a = 0.6 + 0.4 * minf(hold / WAIT, 1.0)
	if hold >= WAIT:
		_sent = true
		Perf.note("elevator")
		Game.inst.travel(dest_room, dest_pos, dest_yaw, label)
