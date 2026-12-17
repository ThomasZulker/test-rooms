extends StaticBody3D
## A block that breaks to one weapon only. Anything else flashes grey and does
## nothing. Stays broken for good.
##   need   "missile" | "bomb" | "any" | a beam name ("pulse", "arc", "frost", "ember")
## The map marks every node in group "breakables" by its `need`.

const Kit := preload("res://engine/entities/kit.gd")
const ONCE := true

var need := "missile"
var size := Vector3(2, 2, 2)
var color := Color(0.6, 0.6, 0.65)
var persist_key := ""
var scannable := true
var scan_name := ""
var scan_text := ""
var log_cat := "Scans"
var broken := false

static var _mats := {}     # colour -> material

func _ready() -> void:
	if persist_key != "" and State.is_taken(persist_key):
		broken = true
		queue_free()
		return
	add_to_group("breakables")
	if need != "bomb":
		add_to_group("lockable")     # a bomb block cannot be shot, so it is not a lock target
	if scannable:
		add_to_group("scannable")
	var key := color.to_html()
	if not _mats.has(key):
		_mats[key] = Util.mat(color, 0.4)
	Kit.box(self, Vector3.ZERO, size, _mats[key], true)
	_describe()

func _describe() -> void:
	var title := "KEYED PLATING"
	var text := "Plating tuned to one energy signature. Only the %s Beam will shatter it." % need.capitalize()
	match need:
		"missile":
			title = "REINFORCED BULKHEAD"
			text = "Dense alloy plating. Beam fire is absorbed, but the concussive force of a missile will shatter it."
		"bomb":
			title = "FRACTURED STONE"
			text = "Weakened rock riddled with stress fractures. A Morph Ball bomb blast at its base will break it apart."
		"any":
			title = "CRACKED WALL"
			text = "Brittle masonry, already split through. Any weapon will bring it down."
	if scan_name == "":
		scan_name = title
	if scan_text == "":
		scan_text = text

func is_lockable() -> bool:
	return not broken

func aim_pos() -> Vector3:
	return global_position

func breaks_to(kind: String) -> bool:
	return need == "any" or kind == need

func hit(_dmg: int, kind: String) -> void:
	if broken:
		return
	if not breaks_to(kind):
		# "No effect": a small grey flash where the shot landed.
		var at := Hit.pos if Hit.pos.distance_to(global_position) < size.length() * 0.6 else global_position
		Kit.flash(self, at, Color(0.6, 0.6, 0.6), 0.5, 0.15)
		return
	broken = true
	Perf.note("break")
	if persist_key != "":
		State.take(persist_key)
	Kit.flash(self, global_position, Color(1.0, 0.6, 0.2), 3.5, 0.5)
	queue_free()
