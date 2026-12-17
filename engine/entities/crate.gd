extends StaticBody3D
## Breakable container (Prime-style): any shot, missile or bomb breaks it and
## it may leave an orb. Comes back when the room is rebuilt.
##   look   "crate" (Crusader supply crate) | "urn" (clay urn, planet ruins)
##   drop   ""        most of the time an orb, leaning toward what you are short of
##          "energy"  always an energy orb      "missile"  always missile ammo
##          "none"    nothing

const Kit := preload("res://engine/entities/kit.gd")
const DROP_CHANCE := 0.85
const MISSILE_AMMO := 2

var look := "crate"
var drop := ""
var size := Vector3.ZERO       # zero: the usual size for the look
var scannable := true
var scan_name := ""
var scan_text := ""
var log_cat := "Scans"
var broken := false

static var _mats := {}
static var _urns := {}         # size -> mesh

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

static func _urn_mesh(s: Vector3) -> Mesh:
	if not _urns.has(s):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := s.x / 2.0
		var h := s.y
		MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(r * 0.55, 0.0), Vector2(r * 0.95, h * 0.35),
			Vector2(r, h * 0.55), Vector2(r * 0.6, h * 0.85), Vector2(r * 0.42, h * 0.92), Vector2(r * 0.5, h), Vector2(r * 0.38, h), Vector2(0.0, h * 0.9)], 10)
		_urns[s] = st.commit()
	return _urns[s]

func _ready() -> void:
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	var urn := look == "urn"
	if size == Vector3.ZERO:
		size = Vector3(0.8, 1.0, 0.8) if urn else Vector3(1.1, 1.1, 1.1)
	if scan_name == "":
		scan_name = "CLAY URN" if urn else "SUPPLY CRATE"
	if scan_text == "":
		scan_text = "Fired clay storage urn. Brittle. Something inside rattles." if urn else "Crusader supply crate, standard issue. Light alloy shell: any weapon will break it open. Often holds energy cells or missile ammunition."
	var m := mats()
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(size)
	cs.position.y = size.y / 2.0
	add_child(cs)
	if urn:
		Kit.mesh(self, _urn_mesh(size), m.clay)
		Kit.box(self, Vector3(0, size.y * 0.62, 0), Vector3(size.x * 1.01, size.y * 0.06, size.x * 1.01), m.glaze)
	else:
		Kit.box(self, Vector3(0, size.y / 2.0, 0), size, m.shell)
		for y: float in [0.2, 0.8]:
			Kit.box(self, Vector3(0, size.y * y, 0), Vector3(size.x + 0.04, 0.08, size.z + 0.04), m.stripe)

func is_lockable() -> bool:
	return not broken

func aim_pos() -> Vector3:
	return global_position + Vector3(0, size.y / 2.0, 0)

func hit(_dmg: int, _kind: String) -> void:
	if broken:
		return
	broken = true
	Perf.note("crate")
	var c := aim_pos()
	var urn := look == "urn"
	Kit.flash(self, c, Color(1.0, 0.7, 0.35) if urn else Color(0.5, 0.9, 1.0), 1.2, 0.3)
	var fx := Kit.fx(self)
	if fx:
		BeamFX.impact(fx, c, Vector3.UP, Color(0.8, 0.6, 0.4) if urn else Color(0.6, 0.8, 0.9), 0.6)
	_drop(c)
	queue_free()

func _drop(at: Vector3) -> void:
	var what := drop
	if what == "none":
		return
	if what == "":
		if randf() > DROP_CHANCE:
			return
		what = "energy"
		var p := Kit.player()
		if p and p.has_power("missile") and p.missiles < p.max_missiles:
			var need_m: float = 1.0 - float(p.missiles) / p.max_missiles
			var need_e: float = 1.0 - float(p.energy) / p.max_energy
			if randf() < 0.3 + 0.5 * (need_m - need_e):
				what = "missile"
	if what == "missile":
		Kit.orb(at, "missile", MISSILE_AMMO)
	else:
		Kit.orb(at, "energy", 20 if randf() < 0.25 else 10)
