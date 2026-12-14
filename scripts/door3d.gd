extends StaticBody3D
## Prime-style door. Shoot the hatch to open it: the game loads the room on the
## other side first. Once you have walked away, it shuts, and rooms you are no
## longer in are unloaded (so only one or two rooms are ever drawn).
## Blue: any beam or missile opens it. Orange: missiles only.
##
## Look: a heavy frame slab with an octagonal collar standing proud of it, a
## glowing seam ring, four hydraulic pistons, and an iris of four armored
## petals that slide apart into the frame. A light core glows through the
## seams between the petals. Every surface sits a few cm off any other
## (no shared planes), so nothing z-fights.

const W := 3.0      # passable width (collision)
const H := 3.5      # passable height (collision)
const HOLE := 6.0   # square hole the rooms leave in their walls; the frame fills it
const R_IN := 1.62  # iris circumradius: its flat sides line up with the 3 m opening
const R_OUT := 2.35 # collar outer circumradius
const CY := 1.52    # iris centre height: its bottom edge sits 2 cm above the floor
const SIDES := 8
const OPEN_SLIDE := 1.3

var game: Node
var id := ""
var a := ""
var b := ""
var axis := "x"     # the wall plane is x = const ("x") or z = const ("z")
var kind := "beam"
var is_open := false
var open_t := 0.0
var scannable := true    # off: no scan marker, cannot be scanned
var scan_name := ""
var scan_text := ""
var shutter_shape: CollisionShape3D
var face: Node3D          # door details, built in local XY (normal +Z), turned to fit the wall
var petals: Array[MeshInstance3D] = []
var core: MeshInstance3D
var core_m: StandardMaterial3D

func _ready() -> void:
	add_to_group("doors")
	if scannable:
		add_to_group("scannable")
	if kind == "missile":
		scan_name = "MISSILE HATCH"
		scan_text = "Hatch with a reinforced blast shield. Beam fire has no effect. A missile impact will destroy the shield and open the hatch."
	else:
		scan_name = "HATCH"
		scan_text = "Standard pressure hatch. Its sensor opens it when struck by any weapon fire."
	var across := Vector3(0, 0, 1) if axis == "x" else Vector3(1, 0, 0)
	var thick := Vector3(1, 0, 0) if axis == "x" else Vector3(0, 0, 1)
	var col := Color(1.0, 0.45, 0.12) if kind == "missile" else Color(0.25, 0.6, 1.0)

	# Frame slab: fills the wall hole, solid, 0.96 thick so its faces sit
	# inside the wall faces instead of on them.
	var frame_m := Util.mat(Color(0.22, 0.24, 0.28))
	var opening := across * W + Vector3(0, H, 0) + thick * 3.0
	for p in Util.subtract([Vector3(0, HOLE / 2.0, 0), across * (HOLE - 0.04) + Vector3(0, HOLE - 0.04, 0) + thick * 0.96], [Vector3(0, H / 2.0, 0), opening]):
		_box_part(p[0], p[1], frame_m)

	face = Node3D.new()
	face.position = Vector3(0, CY, 0)
	face.rotation.y = PI / 2.0 if axis == "x" else 0.0
	add_child(face)
	var metal := Util.mat(Color(0.46, 0.49, 0.55), 0.0, false)
	metal.metallic = 0.6
	metal.roughness = 0.4
	var dark := Util.mat(Color(0.12, 0.13, 0.16), 0.0, false)
	var seam := Util.mat(col, 2.5, false)
	for m in [metal, seam]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED   # generated meshes: draw both sides, whatever the winding
	# All static detail is merged into one mesh per material (3 draw calls per
	# door instead of ~45): collar, seam ring, bolts, pistons.
	var sts := {}
	for k in ["metal", "dark", "seam"]:
		sts[k] = SurfaceTool.new()
		sts[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	# Collar: thick octagonal ring standing 0.17 proud of the frame on both sides,
	# with a bevelled lip and an inner glowing seam ring.
	sts.metal.append_from(_ring(R_IN, R_OUT, 1.3, 0.12), 0, Transform3D())
	sts.seam.append_from(_ring(R_IN - 0.06, R_IN + 0.04, 0.5, 0.0), 0, Transform3D())
	# Raised bolts on the collar, front and back.
	var bolt := _cyl_mesh(0.07, 0.09, 0.08, 6)
	for i in SIDES:
		var ang := TAU * (i + 0.5) / SIDES
		var pos := Vector2(cos(ang), sin(ang)) * (R_OUT - 0.22)
		for z: float in [-0.68, 0.68]:
			sts.dark.append_from(bolt, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(pos.x, pos.y, z)))
	# Hydraulic pistons (left, right and the two upper diagonals; the lower
	# ones would sink into the floor), on both faces: housing + rod + end light.
	var housing := _cyl_mesh(0.13, 0.13, 0.55, 8)
	var rod := _cyl_mesh(0.06, 0.06, 0.5, 8)
	var tip := _cyl_mesh(0.15, 0.15, 0.06, 8)
	for ang: float in [0.0, PI / 4.0, 3.0 * PI / 4.0, PI]:
		var dir := Vector3(cos(ang), sin(ang), 0)
		var rot := Basis(Vector3.BACK, ang - PI / 2.0)
		for z: float in [-0.62, 0.62]:
			var zv := Vector3(0, 0, z)
			sts.metal.append_from(housing, 0, Transform3D(rot, dir * (R_OUT + 0.25) + zv))
			sts.dark.append_from(rod, 0, Transform3D(rot, dir * (R_OUT - 0.1) + zv))
			sts.seam.append_from(tip, 0, Transform3D(rot, dir * (R_OUT + 0.55) + zv))
	_mesh(sts.metal.commit(), metal)
	_mesh(sts.dark.commit(), dark)
	_mesh(sts.seam.commit(), seam)
	# Light core behind the petals: shows through the seams.
	core_m = Util.mat(col, 3.0, false)
	core_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	core = _mesh(_prism(_poly(R_IN - 0.02, 0.0, TAU), 0.06), core_m)
	# Iris: four petals (each a quarter of the octagon), plated in the door
	# colour, with a darker armour rib along the middle.
	var petal_m := Util.mat(col.darkened(0.35), 0.4, false)
	petal_m.metallic = 0.5
	petal_m.roughness = 0.35
	petal_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rib_m := Util.mat(col.darkened(0.6), 0.0, false)
	for i in 4:
		var a0 := TAU * i / 4.0 + TAU / 16.0
		var pts := _poly(R_IN - 0.03, a0, TAU / 4.0)
		var mid := a0 + TAU / 8.0
		var gap := Vector2(cos(mid), sin(mid)) * 0.035     # seam between petals
		var shifted := PackedVector2Array()
		for q in pts:
			shifted.append(q + gap)
		var pet := _mesh(_prism(shifted, 0.32), petal_m)
		var rib := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, R_IN * 0.8, 0.4)
		rib.mesh = bm
		rib.material_override = rib_m
		rib.position = Vector3(cos(mid), sin(mid), 0) * (R_IN * 0.5)
		rib.rotation.z = mid - PI / 2.0
		pet.add_child(rib)
		pet.set_meta("dir", Vector3(cos(mid), sin(mid), 0))
		petals.append(pet)

	shutter_shape = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = across * W + Vector3(0, H, 0) + thick * 0.4
	shutter_shape.shape = sh
	shutter_shape.position = Vector3(0, H / 2.0, 0)
	add_child(shutter_shape)

func _box_part(pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	add_child(cs)

func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	face.add_child(mi)
	return mi

## A low-poly cylinder (axis Y) as an ArrayMesh, ready to merge.
func _cyl_mesh(r_top: float, r_bot: float, h: float, seg: int) -> ArrayMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cm.get_mesh_arrays())
	return am

## Points of an octagon arc (circumradius r) from angle a0 spanning `span`, plus the centre.
func _poly(r: float, a0: float, span: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := int(round(span / (TAU / SIDES)))
	if n >= SIDES:
		for i in SIDES:
			var t := a0 + TAU * i / SIDES + TAU / 16.0
			pts.append(Vector2(cos(t), sin(t)) * r)
		return pts
	pts.append(Vector2.ZERO)
	for i in n + 1:
		var t := a0 + TAU * i / SIDES
		pts.append(Vector2(cos(t), sin(t)) * r)
	return pts

## A flat convex polygon (XY) extruded along Z, centred on z = 0.
func _prism(pts: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth / 2.0
	var n := pts.size()
	for i in range(1, n - 1):
		_tri(st, Vector3(pts[0].x, pts[0].y, hz), Vector3(pts[i].x, pts[i].y, hz), Vector3(pts[i + 1].x, pts[i + 1].y, hz))
		_tri(st, Vector3(pts[0].x, pts[0].y, -hz), Vector3(pts[i + 1].x, pts[i + 1].y, -hz), Vector3(pts[i].x, pts[i].y, -hz))
	for i in n:
		var p := pts[i]
		var q := pts[(i + 1) % n]
		_quad(st, Vector3(p.x, p.y, hz), Vector3(p.x, p.y, -hz), Vector3(q.x, q.y, -hz), Vector3(q.x, q.y, hz))
	return st.commit()

## An octagonal ring (flat sides) between circumradii ri and ro, `depth` thick,
## with a bevel of size `bev` on the inner front and back edges.
func _ring(ri: float, ro: float, depth: float, bev: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth / 2.0
	for i in SIDES:
		var t0 := TAU * i / SIDES + TAU / 16.0
		var t1 := TAU * (i + 1) / SIDES + TAU / 16.0
		var d0 := Vector2(cos(t0), sin(t0))
		var d1 := Vector2(cos(t1), sin(t1))
		var i0 := d0 * ri
		var i1 := d1 * ri
		var b0 := d0 * (ri + bev)
		var b1 := d1 * (ri + bev)
		var o0 := d0 * ro
		var o1 := d1 * ro
		for s in [1.0, -1.0]:
			var z: float = s * hz
			var zi: float = s * (hz - bev)
			var f := func(v: Vector2, zz: float) -> Vector3: return Vector3(v.x, v.y, zz)
			if s > 0.0:
				_quad(st, f.call(b0, z), f.call(o0, z), f.call(o1, z), f.call(b1, z))        # face
				if bev > 0.0:
					_quad(st, f.call(i0, zi), f.call(b0, z), f.call(b1, z), f.call(i1, zi))  # bevel
			else:
				_quad(st, f.call(b1, z), f.call(o1, z), f.call(o0, z), f.call(b0, z))
				if bev > 0.0:
					_quad(st, f.call(i1, zi), f.call(b1, z), f.call(b0, z), f.call(i0, zi))
		var zi2 := hz - bev
		_quad(st, Vector3(o0.x, o0.y, hz), Vector3(o0.x, o0.y, -hz), Vector3(o1.x, o1.y, -hz), Vector3(o1.x, o1.y, hz))      # outer side
		_quad(st, Vector3(i1.x, i1.y, zi2), Vector3(i1.x, i1.y, -zi2), Vector3(i0.x, i0.y, -zi2), Vector3(i0.x, i0.y, zi2))  # inner side
	return st.commit()

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x, v.y) * 0.5)
		st.add_vertex(v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)

## Lock-on and scan aim at the middle of the hatch, not the floor.
func aim_pos() -> Vector3:
	return global_position + Vector3(0, CY, 0)

func is_lockable() -> bool:
	return not is_open

func hit(_d: int, k: String) -> void:
	if is_open or k == "bomb":
		return
	if kind == "missile" and k != "missile":
		Util.flash(get_parent(), aim_pos(), Color(0.6, 0.6, 0.6), 0.5, 0.15)
		return
	game.open_door(self)

func open_now() -> void:
	is_open = true
	open_t = 0.0
	shutter_shape.set_deferred("disabled", true)
	var tw := create_tween().set_parallel(true)
	for p in petals:
		tw.tween_property(p, "position", p.get_meta("dir") * OPEN_SLIDE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(core, "scale", Vector3(0.01, 0.01, 1), 0.15)

func close_now() -> void:
	is_open = false
	shutter_shape.set_deferred("disabled", false)
	var tw := create_tween().set_parallel(true)
	for p in petals:
		tw.tween_property(p, "position", Vector3.ZERO, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(core, "scale", Vector3.ONE, 0.25)

func _physics_process(delta: float) -> void:
	if not is_open:
		core_m.emission_energy_multiplier = 2.5 + 0.8 * sin(Time.get_ticks_msec() * 0.004)
		return
	open_t += delta
	var pl: Node3D = game.player
	if open_t > 2.0 and pl.global_position.distance_to(global_position + Vector3(0, 1.0, 0)) > 5.0:
		close_now()
		game.door_closed(self)
