extends StaticBody3D
## Something to read with the scan visor: a journal stone, a wall text, an
## Iconoclast log console. Nothing happens on scan beyond the logbook entry.
##   lore_id   LoreDB entry: title, text and logbook category come from there
##   look      "stone" | "terminal"
## Without a lore_id, give scan_name and scan_text (and log_cat if it should be
## filed somewhere other than "Scans").

const Kit := preload("res://engine/entities/kit.gd")

var lore_id := ""
var look := "stone"
var size := Vector3.ZERO       # zero: the usual size for the look
var scannable := true
var scan_name := "INSCRIPTION"
var scan_text := ""
var log_cat := ""

static var _screen_mat: Material
static var _quads := {}        # size -> QuadMesh

func _ready() -> void:
	if LoreDB.has(lore_id):
		var e := LoreDB.entry(lore_id)
		scan_name = str(e.title).to_upper()
		scan_text = e.text
		log_cat = e.get("cat", "Scans")
	elif log_cat == "":
		log_cat = "Scans"
	if scannable:
		add_to_group("scannable")
	var terminal := look == "terminal"
	if size == Vector3.ZERO:
		size = Vector3(0.8, 1.5, 0.4) if terminal else Vector3(0.9, 1.3, 0.3)
	Kit.box(self, Vector3(0, size.y / 2.0, 0), size, Props.dark_mat() if terminal else Looks.room("sandstone"), true)
	if terminal:
		if _screen_mat == null:
			_screen_mat = Util.glow(Color(1.0, 0.3, 0.2), 1.5)
		var qs := Vector2(size.x * 0.8, size.y * 0.4)
		if not _quads.has(qs):
			var qm := QuadMesh.new()
			qm.size = qs
			_quads[qs] = qm
		Kit.mesh(self, _quads[qs], _screen_mat, Vector3(0, size.y * 0.72, size.z / 2.0 + 0.01))

func is_lockable() -> bool:
	return scannable

func aim_pos() -> Vector3:
	return global_position + Vector3(0, size.y * 0.75, 0)

## Present so the scan visor marks it as a logbook scan (red), as before.
func scan_done() -> void:
	pass
