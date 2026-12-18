extends StaticBody3D
## A lock clamp on a hatch frame (CLAUDE PROPOSAL look: a dark iron clamp with
## one round lamp). The first thing the game teaches you to shoot, so it must
## read as a target at a glance: dark and dead until the hatch control is
## scanned, then it lights up red and pulses. Only a lit lock can be locked on
## to or broken. Any weapon breaks it. It carries no scan (Tom: no scan marks
## on things that have nothing to say). Faces local +Z.

var lit := false: set = set_lit
var broken := false
var on_broken := Callable()
var _lamp: StandardMaterial3D
var _glow: MeshInstance3D
var _light: OmniLight3D
var _t := 0.0

func _ready() -> void:
	add_to_group("lockable")
	add_to_group("hatch_locks")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.5
	cs.shape = sh
	add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0, 0.09)), Vector3(1.5, 0.62, 0.18))                 # the bar across the frame
	MeshGen.lathe(st, Transform3D.IDENTITY, [Vector2(0.3, 0.0), Vector2(0.46, 0.04), Vector2(0.5, 0.2), Vector2(0.44, 0.3), Vector2(0.3, 0.26), Vector2(0.3, 0.0)], 12)
	for sx: float in [-1.0, 1.0]:
		MeshGen.box(st, Transform3D(Basis(), Vector3(sx * 0.66, 0, 0.2)), Vector3(0.16, 0.44, 0.12))      # bolt heads
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props.dark_mat()
	add_child(mi)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.31
	cm.bottom_radius = 0.31
	cm.height = 0.1
	cm.radial_segments = 12
	cm.rings = 1
	disc.mesh = cm
	disc.rotation.x = PI / 2.0
	disc.position.z = 0.24
	_lamp = Util.mat(Color(0.16, 0.05, 0.04), 0.0, false)
	_lamp.roughness = 0.2
	disc.material_override = _lamp
	add_child(disc)
	_glow = BeamFX.sprite(self, Color(1.0, 0.22, 0.1, 0.6), 1.7)
	_glow.position.z = 0.4
	_light = Util.light(self, Vector3(0, 0, 0.7), Color(1.0, 0.3, 0.15), 0.9, 4.0)
	set_lit(lit)

func set_lit(v: bool) -> void:
	lit = v
	if _lamp == null:
		return
	_glow.visible = v
	_light.visible = v
	_lamp.albedo_color = Color(0.95, 0.14, 0.08) if v else Color(0.16, 0.05, 0.04)
	_lamp.emission_enabled = v
	_lamp.emission = Color(1.0, 0.2, 0.1)

## Lights it with a flash (the hatch control's cutscene).
func light_up() -> void:
	if lit or broken:
		return
	set_lit(true)
	Util.flash(get_parent(), aim_pos(), Color(1.0, 0.35, 0.15), 1.6, 0.3)
	Perf.note("lock_lit")

func _process(delta: float) -> void:
	if not lit:
		return
	_t += delta
	_lamp.emission_energy_multiplier = 2.4 + 1.0 * sin(_t * 5.0)

func aim_pos() -> Vector3:
	return global_transform * Vector3(0, 0, 0.25)

func is_lockable() -> bool:
	return lit and not broken

func hit(_d: int, _kind: String) -> void:
	if broken or not lit:
		return
	broken = true
	Perf.note("lock_broken")
	var p := aim_pos()
	Util.flash(get_parent(), p, Color(1.0, 0.4, 0.2), 2.4, 0.35)
	BeamFX.impact(get_parent(), p, global_basis.z, Color(1.0, 0.3, 0.15), 1.5)
	if on_broken.is_valid():
		on_broken.call()
	queue_free()
