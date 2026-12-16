extends StaticBody3D
## A barrier controlled by a story flag: solid while the flag is not in the
## wanted state, gone (sunk away) once it is. Story events flip flags with
## game.set_flag(); every gate listens.

var flag := ""
var open_when := true
var size := Vector3(4, 5, 0.6)
var scannable := true
var scan_name := "SEALED BARRIER"
var scan_text := "Something sealed this way. It will not open by force."
var _mi: MeshInstance3D
var _cs: CollisionShape3D

func _ready() -> void:
	add_to_group("flag_listeners")
	add_to_group("scannable")
	_mi = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	_mi.mesh = bm
	_mi.material_override = Util.mat(Color(0.25, 0.08, 0.06), 0.6)
	add_child(_mi)
	_cs = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	_cs.shape = sh
	add_child(_cs)
	var game := get_tree().get_first_node_in_group("game")
	_apply(game.flag(flag) if game else false, false)

func is_lockable() -> bool:
	return is_closed()

func aim_pos() -> Vector3:
	return global_position

func is_closed() -> bool:
	return _cs.disabled == false

func on_flag(name: String, value: bool) -> void:
	if name == flag:
		_apply(value, true)

func _apply(value: bool, animate: bool) -> void:
	var open := value == open_when
	_cs.set_deferred("disabled", open)
	if open and animate:
		var tw := create_tween()
		tw.tween_property(_mi, "position:y", -size.y - 0.2, 1.5).set_trans(Tween.TRANS_SINE)
		Util.flash(get_parent(), global_position, Color(1.0, 0.6, 0.3), 2.0, 0.5)
	else:
		_mi.position.y = -size.y - 0.2 if open else 0.0
	if open:
		remove_from_group("scannable")
	elif not is_in_group("scannable"):
		add_to_group("scannable")
