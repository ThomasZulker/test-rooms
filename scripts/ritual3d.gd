extends Node3D
## The prologue ritual: Iconoclast acolytes in a circle around a furnace
## altar, the head priest leading; the half-formed one of fire and smoke
## rising from the furnace; the weapon under the floor. Origin = altar centre
## on the chamber floor. The prologue director drives it.

var acolytes: Array[Node3D] = []
var priest: Node3D
var moloch: Node3D
var shade_mat: StandardMaterial3D
var eyes: Array[MeshInstance3D] = []
var fire: CPUParticles3D
var smoke: CPUParticles3D
var weapon: Node3D
var furnace_light: OmniLight3D
var weapon_light: OmniLight3D
var _t := 0.0
var _form := 0.0          # 0 = only fire .. 1 = silhouette fully formed
var _look := 0.0          # head turn (radians)
const R := 6.5

func _ready() -> void:
	var robe := StandardMaterial3D.new()
	robe.albedo_color = Color(0.32, 0.05, 0.05)
	robe.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.02, 0.02)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.6, 0.48, 0.25)
	brass.metallic = 0.7
	brass.roughness = 0.5
	for m in [robe, dark, brass]:
		Looks.made.append(m)
	var fig := _figure_mesh(robe, dark)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var f := MeshInstance3D.new()
		f.mesh = fig
		f.position = Vector3(cos(a), 0, sin(a)) * R
		add_child(f)
		f.look_at(global_position if is_inside_tree() else Vector3.ZERO, Vector3.UP)
		acolytes.append(f)
	priest = MeshInstance3D.new()
	(priest as MeshInstance3D).mesh = fig
	priest.scale = Vector3(1.15, 1.25, 1.15)
	priest.position = Vector3(0, 0, R - 2.8)
	add_child(priest)
	priest.look_at(global_position, Vector3.UP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0.55, 1.2, -0.2)), Vector3(0.07, 2.4, 0.07))      # staff
	MeshGen.box(st, Transform3D(Basis(Vector3.BACK, PI / 4), Vector3(0.55, 2.45, -0.2)), Vector3(0.3, 0.3, 0.05))
	MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 1.15, 0)), [Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.5, 0.35), Vector2(0.0, 0.4)], 14)  # mantle
	var pm := MeshInstance3D.new()
	pm.mesh = st.commit()
	pm.material_override = brass
	priest.add_child(pm)
	# Furnace altar: an iron bowl with a glowing bed of coals.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(2.2, 0.0), Vector2(2.0, 0.4), Vector2(2.6, 1.3), Vector2(2.8, 1.5), Vector2(2.4, 1.5), Vector2(2.1, 1.0), Vector2(0.0, 1.0)], 24)
	for k in 6:
		var b := Basis(Vector3.UP, k * TAU / 6.0)
		MeshGen.box(st, Transform3D(b, b * Vector3(0, 0.75, 2.35)), Vector3(0.5, 1.5, 0.5))
	var bowl := MeshInstance3D.new()
	bowl.mesh = st.commit()
	bowl.material_override = Props.dark_mat()
	add_child(bowl)
	var coals := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.15
	cm.bottom_radius = 2.15
	cm.height = 0.1
	coals.mesh = cm
	coals.position.y = 1.05
	coals.material_override = Util.glow(Color(1.0, 0.35, 0.08), 2.5)
	add_child(coals)
	var pts := PackedVector3Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(Vector3(cos(a) * randf_range(0.2, 1.9), 1.1, sin(a) * randf_range(0.2, 1.9)))
	fire = BeamFX.emitter(self, Vector3.ZERO, pts, "spark", 90, 1.1, Vector3(0, 4.0, 0), Vector2(0.5, 1.1),
		PackedColorArray([Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.5, 0.08, 0.02, 0.0)]))
	smoke = BeamFX.emitter(self, Vector3(0, 3.5, 0), PackedVector3Array([Vector3(-0.8, 0, 0), Vector3(0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]), "smoke", 40, 5.0, Vector3(0, 2.2, 0), Vector2(2.0, 4.5),
		PackedColorArray([Color(0.05, 0.03, 0.03, 0.0), Color(0.06, 0.04, 0.04, 0.6), Color(0.05, 0.05, 0.05, 0.0)]))
	furnace_light = Util.light(self, Vector3(0, 3.0, 0), Color(1.0, 0.45, 0.15), 3.0, 22.0)
	_build_moloch()
	_build_weapon()

## A hooded robe: one lathe, open dark face under the hood.
func _figure_mesh(robe: Material, dark: Material) -> ArrayMesh:
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.42, 0.6), Vector2(0.3, 1.25), Vector2(0.34, 1.45),
		Vector2(0.24, 1.6), Vector2(0.2, 1.85), Vector2(0.08, 2.0), Vector2(0.0, 2.02)], 12)
	st.commit(am)
	am.surface_set_material(0, robe)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 1.7, -0.2)), Vector3(0.24, 0.26, 0.06))   # shadowed face
	st.commit(am)
	am.surface_set_material(1, dark)
	return am

func _build_moloch() -> void:
	moloch = Node3D.new()
	moloch.position.y = 1.0
	add_child(moloch)
	shade_mat = StandardMaterial3D.new()
	shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade_mat.albedo_color = Color(0.03, 0.0, 0.0, 0.0)
	shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	Looks.made.append(shade_mat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(1.2, 0.0), Vector2(1.6, 2.0), Vector2(2.6, 5.0), Vector2(3.6, 7.2),
		Vector2(3.4, 8.0), Vector2(1.2, 8.6), Vector2(0.9, 9.0), Vector2(0.0, 9.0)], 14)
	MeshGen.lathe(st, Transform3D(up, Vector3(0, 8.8, 0.3)), [Vector2(0.0, 0.0), Vector2(1.0, 0.3), Vector2(1.25, 1.2), Vector2(1.0, 2.0), Vector2(0.0, 2.3)], 12)
	for sx in [-1.0, 1.0]:
		var p := Vector3(0.9 * sx, 10.4, 0.3)
		var d := Vector3(0.7 * sx, 0.45, 0.0)
		var w := 0.45
		for k in 6:
			var q := p + d
			var b := Basis.looking_at((q - p).normalized(), Vector3.BACK)
			MeshGen.box(st, Transform3D(b, (p + q) / 2.0), Vector3(w, w, d.length() * 1.15))
			p = q
			d = d.rotated(Vector3.BACK, -0.32 * sx) * 0.92
			w *= 0.8
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = shade_mat
	moloch.add_child(mi)
	for sx in [-0.42, 0.42]:
		var e := BeamFX.sprite(moloch, Color(1.0, 0.35, 0.1, 0.0), 0.7, "sprite", true)
		e.position = Vector3(sx, 9.9, 1.15)
		eyes.append(e)
	moloch.scale = Vector3.ONE * 0.6

func _build_weapon() -> void:
	weapon = Node3D.new()
	weapon.position = Vector3(0, -16.0, -13.0)
	add_child(weapon)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(4.0, 0.0), Vector2(3.6, 1.5), Vector2(2.2, 2.0), Vector2(2.0, 9.0),
		Vector2(2.6, 9.6), Vector2(2.6, 10.4), Vector2(1.6, 11.0), Vector2(1.2, 14.0), Vector2(0.0, 15.5)], 6)
	for k in 3:
		MeshGen.lathe(st, Transform3D(up, Vector3(0, 3.0 + k * 2.0, 0)), [Vector2(2.0, 0.0), Vector2(2.5, 0.15), Vector2(2.5, 0.55), Vector2(2.0, 0.7)], 6)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props.dark_mat()
	weapon.add_child(mi)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.65
	cm.bottom_radius = 2.65
	cm.height = 0.5
	cm.radial_segments = 6
	core.mesh = cm
	core.position.y = 10.0
	core.material_override = Util.glow(Color(1.0, 0.12, 0.08), 3.0)
	weapon.add_child(core)
	BeamFX.sprite(weapon, Color(1.0, 0.15, 0.1), 3.0).position = Vector3(0, 10.0, 0)
	weapon_light = Util.light(weapon, Vector3(0, 10.0, 3.5), Color(1.0, 0.15, 0.1), 0.0, 18.0)

func _process(delta: float) -> void:
	_t += delta
	for i in acolytes.size():
		acolytes[i].rotation.z = sin(_t * 1.6 + i * 0.4) * 0.05     # swaying chant
	priest.rotation.x = -0.12 + sin(_t * 0.8) * 0.05
	shade_mat.albedo_color.a = clampf(_form * 0.82 + sin(_t * 7.0) * 0.04 * _form, 0.0, 0.9)
	moloch.scale = Vector3.ONE * lerpf(0.6, 1.0, _form) * (1.0 + sin(_t * 1.3) * 0.015)
	moloch.rotation.y = lerp_angle(moloch.rotation.y, _look, delta * 2.0)
	for e in eyes:
		(e.material_override as StandardMaterial3D).albedo_color.a = clampf(_form * 1.4 - 0.4, 0.0, 1.0)
	furnace_light.light_energy = 3.0 + _form * 2.0 + sin(_t * 11.0) * 0.4

## The fire flares up (the offering).
func surge() -> void:
	fire.amount = 160
	fire.initial_velocity_min = 6.0
	fire.initial_velocity_max = 9.0
	Util.flash(self, global_position + Vector3(0, 3, 0), Color(1.0, 0.5, 0.15), 5.0, 0.8)

func form(to: float, t: float) -> void:
	create_tween().tween_property(self, "_form", to, t).set_trans(Tween.TRANS_SINE)

## Turn the head toward a world point.
func turn_to(p: Vector3) -> void:
	var d := p - moloch.global_position
	_look = atan2(d.x, d.z)

func raise_weapon(t: float) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(weapon, "position:y", 0.0, t).set_trans(Tween.TRANS_SINE)
	tw.tween_property(weapon_light, "light_energy", 3.0, t)

## A bolt of fire from the head to p; calls done on impact.
func blast_at(p: Vector3, done: Callable) -> void:
	var b := Node3D.new()
	get_parent().add_child(b)
	b.global_position = moloch.global_transform * Vector3(0, 9.9, 1.2)
	BeamFX.sprite(b, Color(1.0, 0.45, 0.12), 3.0)
	BeamFX.sprite(b, Color(1.0, 0.9, 0.6), 1.2)
	BeamFX.shot_light(b, Color(1.0, 0.45, 0.15), 4.0, 12.0)
	var tw := b.create_tween()
	tw.tween_property(b, "global_position", p, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Util.flash(get_parent(), p, Color(1.0, 0.5, 0.15), 6.0, 0.7)
		BeamFX.impact(get_parent(), p, Vector3.UP, Color(1.0, 0.5, 0.15), 2.0)
		b.queue_free()
		done.call())
