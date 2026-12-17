extends StaticBody3D
## A sandstone slab in a wall bearing a gold sun seal (it faces local -Z).
## Rest the sunbeam on the seal and it warms; then the slab grinds down into
## the floor and the way is open, for good (give it a key).

const Kit := preload("res://engine/entities/kit.gd")
const NEED := 1.5                       # seconds of sun
const SIZE := Vector3(4, 4.2, 1)
const DISK := Vector3(0, -0.5, -0.52)   # seal centre relative to the slab centre

var persist_key := ""
var scannable := true
var scan_name := "SUN SEAL"
var scan_text := "A disc of gold set into the stone. It is cold. Grooves around it are worn smooth, as if light once rested here every morning."
var opened := false
var charge := 0.0
var glass: StandardMaterial3D
var _hit_frame := -10

static var _gold: Mesh
static var _lens: Mesh

static func _build() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf := Transform3D(Basis(Vector3.UP, PI), DISK)   # lathe +Z -> slab -Z
	MeshGen.lathe(st, xf, [Vector2(0.62, 0.0), Vector2(0.58, 0.04), Vector2(0.5, 0.0), Vector2(0.42, -0.02)], 24)   # outer edge first: the ring faces out of the wall
	for k in 12:
		var a := k * TAU / 12.0
		var b := Basis(Vector3.FORWARD, a)
		MeshGen.box(st, Transform3D(b, DISK + b * Vector3(0, 0.82 if k % 2 == 0 else 0.74, 0)), Vector3(0.09, 0.32 if k % 2 == 0 else 0.18, 0.06))
	st.generate_tangents()
	_gold = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, xf, [Vector2(0.42, -0.02), Vector2(0.25, 0.03), Vector2(0.0, 0.05)], 24)
	_lens = st.commit()

func _ready() -> void:
	if scannable:
		add_to_group("scannable")
	if _gold == null:
		_build()
	Kit.box(self, Vector3.ZERO, SIZE, Looks.room("sandstone"), true)
	Kit.mesh(self, _gold, Shrine.gold())
	# The lens warms with the light on it: its own material.
	glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.6, 0.4, 0.2)
	glass.metallic = 0.6
	glass.roughness = 0.25
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.75, 0.35)
	glass.emission_energy_multiplier = 0.0
	Kit.mesh(self, _lens, glass)
	if persist_key != "" and State.is_taken(persist_key):
		opened = true
		position.y -= SIZE.y + 0.1
		glass.emission_energy_multiplier = 3.0
		set_physics_process(false)

func is_lockable() -> bool:
	return scannable and not opened

func aim_pos() -> Vector3:
	return global_transform * DISK

## Called by the sunbeam each physics tick it rests on the slab.
func sun_hit(p: Vector3, delta: float) -> void:
	if opened or p.distance_to(aim_pos()) > 0.75:
		return
	_hit_frame = Engine.get_physics_frames()
	charge += delta
	if charge >= NEED:
		_open()

func _physics_process(delta: float) -> void:
	if opened:
		return
	if Engine.get_physics_frames() - _hit_frame > 2:
		charge = maxf(0.0, charge - delta * 0.6)
	glass.emission_energy_multiplier = 4.0 * charge / NEED

func _open() -> void:
	opened = true
	Perf.note("seal open")
	if persist_key != "":
		State.take(persist_key)
	glass.emission_energy_multiplier = 3.0
	Kit.flash(self, aim_pos(), Color(1.0, 0.8, 0.4), 2.5, 0.6)
	# Dust along the foot of the slab while it sinks; it stays where the slab was.
	var dust := BeamFX.emitter(get_parent(), get_parent().global_transform.affine_inverse() * (global_transform * Vector3(0, -SIZE.y / 2.0 + 0.2, -0.7)),
		PackedVector3Array([Vector3(-1.6, 0, 0), Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(1.6, 0, 0)]),
		"smoke", 40, 2.0, Vector3(0, 0.8, -0.4), Vector2(0.6, 1.4),
		PackedColorArray([Color(0.75, 0.62, 0.45, 0.0), Color(0.75, 0.62, 0.45, 0.5), Color(0.7, 0.6, 0.45, 0.0)]))
	dust.preprocess = 0.0
	dust.basis = get_parent().global_transform.basis.inverse() * global_basis
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(self, "position:y", position.y - SIZE.y - 0.1, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): dust.emitting = false)
	tw.tween_interval(2.5)
	tw.tween_callback(dust.queue_free)
