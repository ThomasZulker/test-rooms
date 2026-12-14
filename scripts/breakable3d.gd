extends StaticBody3D
## A block that only breaks to one weapon kind ("missile" or "bomb").

var need := "missile"
var on_gone := Callable()   # set by the room so a broken block stays broken

var scannable := true    # off: no scan marker, cannot be scanned
var scan_name := ""
var scan_text := ""

func _ready() -> void:
	add_to_group("breakables")
	if scannable:
		add_to_group("scannable")
	if need == "missile":
		scan_name = "REINFORCED BULKHEAD"
		scan_text = "Dense alloy plating. Beam fire is absorbed, but the concussive force of a missile will shatter it."
	else:
		scan_name = "FRACTURED STONE"
		scan_text = "Weakened rock riddled with stress fractures. A Morph Ball bomb blast at its base will break it apart."

func is_lockable() -> bool:
	return true

func hit(_d: int, kind: String) -> void:
	if kind != need:
		Util.flash(get_parent(), global_position, Color(0.6, 0.6, 0.6), 0.5, 0.15)
		return
	Util.flash(get_parent(), global_position, Color(1.0, 0.6, 0.2), 3.5, 0.5)
	if on_gone.is_valid():
		on_gone.call()
	queue_free()
