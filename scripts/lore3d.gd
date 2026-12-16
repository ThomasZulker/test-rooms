extends StaticBody3D
## A scannable inscription (stele, wall text). Nothing happens on scan beyond
## the log entry.

var scannable := true
var scan_name := "INSCRIPTION"
var scan_text := ""
var size := Vector3(1.0, 1.6, 0.3)
var lore_id := ""        # LoreDB entry: name + text come from there, and it goes in the logbook
var look := "stone"      # stone | terminal (Iconoclast log console)

func _ready() -> void:
	if LoreDB.has(lore_id):
		scan_name = LoreDB.entry(lore_id).title.to_upper()
		scan_text = LoreDB.entry(lore_id).text
	if scannable:
		add_to_group("scannable")
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Looks.room("sandstone") if look == "stone" else Props.dark_mat()
	if look == "terminal":
		var scr := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(size.x * 0.8, size.y * 0.4)
		scr.mesh = qm
		scr.material_override = Util.glow(Color(1.0, 0.3, 0.2), 1.5)
		scr.position = Vector3(0, size.y * 0.72, size.z / 2.0 + 0.01)
		add_child(scr)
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
