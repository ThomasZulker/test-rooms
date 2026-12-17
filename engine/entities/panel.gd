extends StaticBody3D
## A control panel you scan to switch something on (Prime-style). Orange
## screen while offline, teal once used. Using it sets its State key and wakes
## every node in group "powered" that waits on the same key.
##   power   the State key ("room:name") it sets
##   shoot   optional: a hit kind ("missile", a beam name, or "any") that also
##           switches it on, like an energy conduit. "" = scan only.

const Kit := preload("res://engine/entities/kit.gd")
const SCREEN := Vector3(0, 1.35, 0.14)

var power := ""
var shoot := ""
var scannable := true
var scan_name := "POWER RELAY"
var scan_text := ""
var used := false
var _screen: MeshInstance3D

static var _mats := {}

static func mats() -> Dictionary:
	if _mats.is_empty():
		_mats.base = Util.mat(Color(0.35, 0.38, 0.44))
		_mats.off = Util.mat(Color(1.0, 0.5, 0.15), 1.5, false)
		_mats.on = Util.mat(Color(0.3, 0.95, 0.9), 1.5, false)
	return _mats

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	var m := mats()
	Kit.box(self, Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5), m.base, true)
	Kit.box(self, Vector3(0, 1.35, 0), Vector3(1.1, 0.7, 0.25), m.base, true)
	_screen = Kit.box(self, SCREEN, Vector3(0.9, 0.5, 0.05), m.off)
	used = power != "" and State.is_taken(power)
	if shoot != "" and not used:
		add_to_group("lockable")
	_show()

func _show() -> void:
	_screen.material_override = mats().on if used else mats().off
	if used:
		scan_text = "Auxiliary power relay. Status: online."
	elif scan_text == "":
		scan_text = "Auxiliary power relay. Status: offline. Visor interface established... power restored."

## Scan marker and lock point on the screen at eye level, not the base.
func aim_pos() -> Vector3:
	return global_transform * (SCREEN + Vector3(0, 0, 0.01))

func is_lockable() -> bool:
	return scannable or (shoot != "" and not used)

## Called by the game when a scan of this panel completes.
func scan_done() -> void:
	activate()

func hit(_dmg: int, kind: String) -> void:
	if shoot == "" or used:
		return
	if shoot == "any" or kind == shoot:
		activate()
	else:
		Kit.flash(self, aim_pos(), Color(0.6, 0.6, 0.6), 0.5, 0.15)

func activate() -> void:
	if used:
		return
	used = true
	Perf.note("panel")
	if is_in_group("lockable"):
		remove_from_group("lockable")
	if power != "":
		State.take(power)
		for n in get_tree().get_nodes_in_group("powered"):
			if n.get("power") == power:
				n.set_powered(true)
	_show()
