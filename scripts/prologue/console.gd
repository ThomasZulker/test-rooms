extends StaticBody3D
## A terminal you scan (CLAUDE PROPOSAL look). Either a log (lore_id: the text
## comes from LoreDB and goes in the logbook) or a control (on_scanned runs
## once: power, locks; its one line is shown and NOT kept in the logbook). The scan marker and lock point sit on the
## SCREEN, at eye level, never at the base (Tom's playtest note).
## Faces local +Z. wall = true: a wall-mounted panel with no pedestal.

var scannable := true
var scan_name := "TERMINAL"
var scan_text := ""
var lore_id := ""
var log_cat = "Crusader Records"     # null for a control: the engine then keeps its scan out of the logbook
var wall := false
var on_scanned := Callable()
var used := false
var color := Color(1.0, 0.55, 0.18)        # screen while waiting (amber); controls turn teal once used
var _screen: StandardMaterial3D
var _art: Node3D                            # v2 art (assets/art2/props/console*.glb), if present
const ArtHook := preload("res://scripts/prologue/art_hook.gd")
const SCREEN_Y := 1.45

func _ready() -> void:
	if LoreDB.has(lore_id):
		scan_name = LoreDB.entry(lore_id).title.to_upper()
		scan_text = LoreDB.entry(lore_id).text
	else:
		log_cat = null       # Tom: the logbook is for the story, never for a switch
	if scannable:
		add_to_group("scannable")
	add_to_group("consoles")
	var art_name := "console_wall" if wall else "console"
	if ArtHook.has_prop(art_name):
		_art = ArtHook.load_prop(art_name)
		_art.color = color
		add_child(_art)
	else:
		_old_look()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.0, 1.9, 0.5) if not wall else Vector3(1.2, 1.0, 0.2)
	cs.shape = sh
	cs.position = Vector3(0, 0.95, 0) if not wall else Vector3(0, SCREEN_Y, 0.06)
	add_child(cs)
	if used:
		_lit()

func _old_look() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	var tilt := Basis(Vector3.RIGHT, -0.32)
	if wall:
		MeshGen.box(st, Transform3D(Basis(), Vector3(0, SCREEN_Y, 0.06)), Vector3(1.2, 0.95, 0.12))
		MeshGen.box(st, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, SCREEN_Y - 0.55, 0.2)), Vector3(1.0, 0.08, 0.34))
	else:
		MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(0.42, 0.0), Vector2(0.42, 0.08), Vector2(0.2, 0.16), Vector2(0.14, 1.0), Vector2(0.24, 1.1), Vector2(0.0, 1.1)], 8)
		MeshGen.box(st, Transform3D(tilt, Vector3(0, SCREEN_Y, 0.0)), Vector3(1.0, 0.72, 0.16))
		MeshGen.box(st, Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0, 1.08, 0.22)), Vector3(0.8, 0.06, 0.3))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props.dark_mat()
	add_child(mi)
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.84, 0.56) if not wall else Vector2(1.0, 0.7)
	scr.mesh = qm
	_screen = Util.mat(color, 1.6, false)
	_screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scr.material_override = _screen
	if wall:
		scr.position = Vector3(0, SCREEN_Y, 0.125)
	else:
		scr.transform = Transform3D(tilt, Vector3(0, SCREEN_Y, 0.0) + tilt * Vector3(0, 0, 0.085))
	add_child(scr)

func aim_pos() -> Vector3:
	return global_transform * Vector3(0, SCREEN_Y, 0.2)

func is_lockable() -> bool:
	return true

func scan_done() -> void:
	if used or not on_scanned.is_valid():
		return
	used = true
	_lit()
	on_scanned.call()

func _lit() -> void:
	if _art:
		_art.color = Color(0.3, 0.95, 0.9)
		_art.used = true
		return
	_screen.albedo_color = Color(0.3, 0.95, 0.9)
	_screen.emission = Color(0.3, 0.95, 0.9)
