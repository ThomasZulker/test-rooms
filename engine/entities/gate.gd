extends StaticBody3D
## A barrier controlled by a story flag: solid while the flag is not in the
## wanted state, sunk into the floor while it is. Story code flips flags with
## State.set_flag(); every gate listens (group "flag_listeners").
##   flag, open_when   open while State.flag(flag) == open_when
##   size              the slab; pos is its middle

const Kit := preload("res://engine/entities/kit.gd")

var flag := ""
var open_when := true
var size := Vector3(4, 5, 0.6)
var scannable := true
var scan_name := "SEALED BARRIER"
var scan_text := "Something sealed this way. It will not open by force."
var is_open := false
var _mi: MeshInstance3D
var _cs: CollisionShape3D
var _tw: Tween

static var _mat: Material

func _ready() -> void:
	add_to_group("flag_listeners")
	if _mat == null:
		_mat = Util.mat(Color(0.25, 0.08, 0.06), 0.6)
	_mi = Kit.box(self, Vector3.ZERO, size, _mat)
	_cs = CollisionShape3D.new()
	_cs.shape = Kit.box_shape(size)
	add_child(_cs)
	_apply(State.flag(flag) == open_when, false)

func is_lockable() -> bool:
	return scannable and not is_open

func aim_pos() -> Vector3:
	return global_position

func is_closed() -> bool:
	return not is_open

func on_flag(name: String, value: bool) -> void:
	if name == flag and (value == open_when) != is_open:
		_apply(value == open_when, true)

func _apply(open: bool, animate: bool) -> void:
	is_open = open
	_cs.set_deferred("disabled", open)
	if scannable and not open:
		add_to_group("scannable")
	elif is_in_group("scannable"):
		remove_from_group("scannable")
	var y := -size.y - 0.2 if open else 0.0
	if _tw:
		_tw.kill()
		_tw = null
	if not animate or not is_visible_in_tree():     # a hidden room changes without a show
		_mi.position.y = y
		return
	_tw = create_tween()
	_tw.tween_property(_mi, "position:y", y, 1.5 if open else 0.6).set_trans(Tween.TRANS_SINE)
	if open:
		Kit.flash(self, global_position, Color(1.0, 0.6, 0.3), 2.0, 0.5)
