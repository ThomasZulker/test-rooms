extends StaticBody3D
## Something you can scan that has no model of its own: a mark over a prop,
## a body of text on a wall, a thing seen through glass. The marker sits at
## this node's position. Set lore_id (LoreDB) or scan_name + scan_text.

var scannable := true
var scan_name := "OBJECT"
var scan_text := ""
var lore_id := ""
var log_cat := "Research"
var size := Vector3(0.6, 0.6, 0.6)
var solid := false      # true: also blocks movement and shots
var on_scanned := Callable()

func _ready() -> void:
	if LoreDB.has(lore_id):
		scan_name = LoreDB.entry(lore_id).title.to_upper()
		scan_text = LoreDB.entry(lore_id).text
	add_to_group("scannable")
	# No collision unless solid: the scan needs only a clear line of sight to
	# this point, and an invisible shape would stop shots.
	if solid:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)

func aim_pos() -> Vector3:
	return global_position

func is_lockable() -> bool:
	return true

func scan_done() -> void:
	if on_scanned.is_valid():
		on_scanned.call()
