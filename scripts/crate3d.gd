extends StaticBody3D
## Breakable container (Prime-style): any shot, missile or bomb breaks it and
## it may drop an energy orb or missile ammo. Leans toward whichever you are
## short of (Claude's pick; tune freely). Comes back when the room reloads.
## look: "crate" (Crusader supply crate) or "urn" (clay urn, planet ruins).

var look := "crate"
var size := Vector3(1.1, 1.1, 1.1)
var scannable := true
var scan_name := "SUPPLY CRATE"
var scan_text := "Crusader supply crate, standard issue. Light alloy shell: any weapon will break it open. Often holds energy cells or missile ammunition."
var _broken := false

static var _mats := {}

static func mats() -> Dictionary:
	if _mats.is_empty():
		var shell := Util.mat(Color(0.42, 0.46, 0.5), 0.0, false)
		shell.metallic = 0.5
		shell.roughness = 0.45
		_mats.shell = shell
		_mats.stripe = Util.mat(Color(0.25, 0.75, 0.8), 1.6, false)
		var clay := Util.mat(Color(0.62, 0.38, 0.24), 0.0, false)
		clay.roughness = 0.9
		_mats.clay = clay
		_mats.glaze = Util.mat(Color(0.2, 0.45, 0.55), 0.0, false)
	return _mats

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	var m := mats()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position.y = size.y / 2.0
	add_child(cs)
	if look == "urn":
		scan_name = "CLAY URN"
		scan_text = "Fired clay storage urn. Brittle. Something inside rattles."
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := size.x / 2.0
		var h := size.y
		MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(r * 0.55, 0.0), Vector2(r * 0.95, h * 0.35),
			Vector2(r, h * 0.55), Vector2(r * 0.6, h * 0.85), Vector2(r * 0.42, h * 0.92), Vector2(r * 0.5, h), Vector2(r * 0.38, h), Vector2(0.0, h * 0.9)], 10)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m.clay
		add_child(mi)
		Util.part(self, Vector3(0, h * 0.62, 0), Vector3(r * 2.02, h * 0.06, r * 2.02), m.glaze)
	else:
		Util.part(self, Vector3(0, size.y / 2.0, 0), size, m.shell)
		for y in [0.2, 0.8]:
			Util.part(self, Vector3(0, size.y * y, 0), Vector3(size.x + 0.04, 0.08, size.z + 0.04), m.stripe)

func is_lockable() -> bool:
	return not _broken

func aim_pos() -> Vector3:
	return global_position + Vector3(0, size.y / 2.0, 0)

func hit(_d: int, _kind: String) -> void:
	if _broken:
		return
	_broken = true
	Perf.note("crate")
	var c := aim_pos()
	Util.flash(get_parent(), c, Color(1.0, 0.7, 0.35) if look == "urn" else Color(0.5, 0.9, 1.0), 1.2, 0.3)
	BeamFX.impact(get_parent(), c, Vector3.UP, Color(0.8, 0.6, 0.4) if look == "urn" else Color(0.6, 0.8, 0.9), 0.6)
	_drop(c)
	queue_free()

func _drop(at: Vector3) -> void:
	if randf() > 0.85:
		return
	var p := get_tree().get_first_node_in_group("player")
	var want_missiles := false
	if p and p.has_power("missile") and p.missiles < p.max_missiles:
		var need_m: float = 1.0 - float(p.missiles) / p.max_missiles
		var need_e: float = 1.0 - float(p.energy) / p.max_energy
		want_missiles = randf() < 0.3 + 0.5 * (need_m - need_e)
	var orb := Node3D.new()
	orb.set_script(preload("res://scripts/orb3d.gd"))
	if want_missiles:
		orb.kind = "missile"
		orb.amount = 2
	else:
		orb.amount = 20 if randf() < 0.25 else 10
	orb.position = at
	get_parent().add_child(orb)
