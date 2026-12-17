extends Node3D
## Save station: step into the light column. Energy and missiles are refilled
## and the game is saved. Step out and back in to save again. Starting the
## game inside one (after loading that save) does not save a second time.

const Kit := preload("res://engine/entities/kit.gd")
const RADIUS := 1.1
const HEIGHT := 2.6

var scannable := true
var scan_name := "SAVE STATION"
var scan_text := "Step into the light to restore energy and missiles and record your progress."
var inside := false
var saves := 0             # times it has saved since the room was built
var _seen := false         # the first look only notes where the player is
var _col_mat: StandardMaterial3D
var _t := 0.0

static var _frame: Mesh

static func frame_mesh() -> Mesh:
	if _frame == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var up := Basis(Vector3.RIGHT, -PI / 2)
		MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(1.5, 0.0), Vector2(1.45, 0.05), Vector2(1.2, 0.12), Vector2(0.0, 0.12)], 24)        # floor plate, faces up
		MeshGen.lathe(st, Transform3D(up, Vector3(0, 3.2, 0)), [Vector2(0.0, -0.15), Vector2(1.2, -0.15), Vector2(1.45, -0.08), Vector2(1.5, 0.0)], 24)   # canopy, faces down
		st.generate_tangents()
		_frame = st.commit()
	return _frame

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	Kit.mesh(self, frame_mesh(), Shrine.bronze())
	# The column pulses, so it needs its own material copy.
	var col := BeamFX.sprite(self, Color(0.5, 0.85, 1.0, 0.5), 1.0, "beam", true)
	col.basis = Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1.6, 1.6, 3.1))
	col.position.y = 1.6
	_col_mat = col.material_override
	Util.light(self, Vector3(0, 2.0, 0), Color(0.5, 0.85, 1.0), 1.2, 6.0)

func is_lockable() -> bool:
	return scannable

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.5, 0)

func _process(delta: float) -> void:
	_t += delta
	_col_mat.albedo_color.a = 0.35 + 0.15 * sin(_t * 2.0)

func _physics_process(_delta: float) -> void:
	var p := Kit.player()
	if p == null:
		return
	var now := Kit.on_pad(p, global_position, RADIUS, HEIGHT)
	if not _seen:
		_seen = true
		inside = now
		return
	if now and not inside and not p.dead and not p.cutscene:
		inside = true
		_save(p)
	elif not now:
		inside = false

func _save(p: Player) -> void:
	p.energy = p.max_energy
	p.missiles = p.max_missiles
	var ok: bool = Game.inst.save_game()
	saves += 1
	Perf.note("saved")
	Kit.message("ENERGY AND MISSILES RESTORED.  PROGRESS SAVED." if ok else "SAVE FAILED")
	Kit.flash(self, global_position + Vector3(0, 1.4, 0), Color(0.5, 0.85, 1.0), 2.0, 0.5)
