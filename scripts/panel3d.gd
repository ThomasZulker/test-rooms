extends StaticBody3D
## A control panel you scan to switch something on (Prime-style). Shows an
## orange screen while offline, teal once activated. The room sets on_scanned.

var scannable := true    # off: no scan marker, cannot be scanned
var scan_name := "POWER RELAY"
var scan_text := "Auxiliary power relay. Status: offline. Visor interface established... power restored."
var key := ""                 # remembered in game.taken once used
var on_scanned := Callable()
var used := false
var screen_m: StandardMaterial3D

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	var base_m := Util.mat(Color(0.35, 0.38, 0.44))
	_part(Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5), base_m)
	_part(Vector3(0, 1.35, 0), Vector3(1.1, 0.7, 0.25), base_m)
	var screen := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.5, 0.05)
	screen.mesh = bm
	screen_m = Util.mat(Color(1.0, 0.5, 0.15), 1.5, false)
	screen.material_override = screen_m
	screen.position = Vector3(0, 1.35, 0.14)
	add_child(screen)
	if used:
		_lit()

func _part(p: Vector3, s: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = m
	mi.position = p
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.position = p
	add_child(cs)

## Scan marker / lock point on the screen at eye level, not the base.
func aim_pos() -> Vector3:
	return global_transform * Vector3(0, 1.35, 0.15)

func is_lockable() -> bool:
	return true

func scan_done() -> void:
	if used:
		return
	used = true
	_lit()
	if on_scanned.is_valid():
		on_scanned.call()

func _lit() -> void:
	screen_m.albedo_color = Color(0.3, 0.95, 0.9)
	screen_m.emission = Color(0.3, 0.95, 0.9)
