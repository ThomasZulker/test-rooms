extends Node3D
## A robed figure for the prologue's scenes (CLAUDE PROPOSAL look, greybox):
## the Order's Readers and Hearers, the First Reader, Brother Cade. Not an
## enemy: no collision, cannot be shot, can be scanned. Scenes move it with
## walk_to() / face() / kneel(). Faces local -Z.
##   look: "reader"  red robe, bronze gorget, censer-staff
##         "hearer"  grey robe, hood, no staff
##         "sere"    the First Reader: white robe, tall, gold collar, staff
##         "cade"    undyed robe, hood down, right hand bound in cloth

var look := "reader"
var scannable := true
var scan_name := ""
var scan_text := ""
var lore_id := ""
var log_cat := "Iconoclast Logs"
var speed := 2.2
var model: Node3D
var flare: MeshInstance3D           # staff head (readers, sere): scenes can brighten it
var flare_m: StandardMaterial3D
var _tw: Tween
var _t := 0.0
var _walking := false
var _kneel := 0.0

const LOOKS := {
	"reader": {"robe": Color(0.5, 0.11, 0.09), "h": 1.0, "staff": true, "trim": "bronze"},
	"hearer": {"robe": Color(0.34, 0.33, 0.35), "h": 0.96, "staff": false, "trim": ""},
	"sere": {"robe": Color(0.86, 0.84, 0.8), "h": 1.14, "staff": true, "trim": "gold"},
	"cade": {"robe": Color(0.52, 0.47, 0.4), "h": 1.0, "staff": false, "trim": ""},
}
static var _robe: ArrayMesh
static var _mats := {}

static func robe_mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := Util.mat(c, 0.0, false)
		m.roughness = 0.92
		Looks.made.append(m)
		_mats[c] = m
	return _mats[c]

static func all_mats() -> Array:
	for k in LOOKS:
		robe_mat(LOOKS[k].robe)
	return _mats.values()

func _ready() -> void:
	if LoreDB.has(lore_id):
		scan_name = LoreDB.entry(lore_id).title.to_upper()
		scan_text = LoreDB.entry(lore_id).text
	if scannable and scan_name != "" and scan_text != "":
		add_to_group("scannable")
	var L: Dictionary = LOOKS.get(look, LOOKS.reader)
	model = Node3D.new()
	model.scale = Vector3.ONE * L.h
	add_child(model)
	if _robe == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.42, 0.6), Vector2(0.3, 1.25), Vector2(0.36, 1.45),
			Vector2(0.24, 1.6), Vector2(0.21, 1.85), Vector2(0.08, 2.0), Vector2(0.0, 2.02)], 10)
		st.generate_tangents()
		_robe = st.commit()
	var robe := MeshInstance3D.new()
	robe.mesh = _robe
	robe.material_override = robe_mat(L.robe)
	model.add_child(robe)
	Util.part(model, Vector3(0, 1.72, -0.19), Vector3(0.24, 0.26, 0.06), Props.dark_mat())            # the face is always in shadow
	if L.trim != "":
		var tm: Material = Shrine.gold() if L.trim == "gold" else Shrine.bronze()
		Util.part(model, Vector3(0, 1.42, -0.02), Vector3(0.62, 0.16, 0.5), tm)                       # gorget
		Util.part(model, Vector3(0, 1.05, -0.3), Vector3(0.1, 0.62, 0.04), tm)                        # the plain bar down the chest
	if L.staff:
		var tm2: Material = Shrine.gold() if L.trim == "gold" else Shrine.bronze()
		Util.part(model, Vector3(0.44, 1.1, -0.15), Vector3(0.06, 2.1, 0.06), tm2)
		flare_m = Util.glow(Color(1.0, 0.45, 0.15), 1.5)
		flare = Util.part(model, Vector3(0.44, 2.2, -0.15), Vector3.ONE, flare_m, 0.13)
	if look == "cade":
		Util.part(model, Vector3(0.3, 1.02, -0.2), Vector3(0.2, 0.2, 0.24), robe_mat(Color(0.8, 0.78, 0.7)))   # the bound right hand
		Util.part(model, Vector3(0, 1.93, 0.0), Vector3(0.2, 0.1, 0.22), robe_mat(Color(0.2, 0.17, 0.15)))     # hood down: cropped hair

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.45 - _kneel * 0.5, 0)

func is_lockable() -> bool:
	return visible

## Turn to look at a point (world), keeping upright.
func face(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0.0
	if d.length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)

## Walk in a straight line to a point (world). Returns the tween (await its `finished`).
func walk_to(p: Vector3, spd := 0.0) -> Tween:
	face(p)
	if _tw and _tw.is_valid():
		_tw.kill()
	_walking = true
	_tw = create_tween()
	_tw.tween_property(self, "global_position", p, global_position.distance_to(p) / (spd if spd > 0.0 else speed))
	_tw.tween_callback(func(): _walking = false)
	return _tw

## Put it somewhere at once (world), for when a scene is skipped.
func put(p: Vector3, look_at_p := Vector3.INF) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_walking = false
	global_position = p
	if look_at_p != Vector3.INF:
		face(look_at_p)

func kneel(on := true) -> void:
	create_tween().tween_property(self, "_kneel", 1.0 if on else 0.0, 0.6)

func _process(delta: float) -> void:
	_t += delta
	var bob := sin(_t * 9.0) * 0.04 if _walking else 0.0
	model.position.y = bob - _kneel * 0.62
	model.rotation.x = -_kneel * 0.28 + (0.05 if _walking else 0.0)
