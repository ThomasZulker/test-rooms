extends StaticBody3D
## A scannable inscription (stele, wall text). Nothing happens on scan beyond
## the log entry.

var scannable := true
var scan_name := "INSCRIPTION"
var scan_text := ""
var size := Vector3(1.0, 1.6, 0.3)

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Looks.room("sandstone")
	mi.position.y = size.y / 2.0
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position.y = size.y / 2.0
	add_child(cs)

func is_lockable() -> bool:
	return true

func aim_pos() -> Vector3:
	return global_position + Vector3(0, size.y * 0.75, 0)

func scan_done() -> void:
	pass
