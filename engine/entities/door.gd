extends StaticBody3D
## Prime-style door. Shoot the hatch to open it: the game loads the room on the
## other side first. Once you have walked away, it shuts, and rooms you are no
## longer in are unloaded (so only one or two rooms are ever drawn).
## Blue: any beam or missile opens it. Orange: missiles only.
##
## Look (symmetric left/right and top/bottom): a round 16-sided collar standing
## proud of the frame, a glowing inner ring, 8 evenly spaced bolts, a piston on
## each side, and an iris of four petals split along the diagonals (an X) that
## slide apart into the frame. A light core glows through the seams. Every
## surface sits a few cm off any other (no shared planes), so nothing z-fights.

const W := 3.0      # passable width (collision)
const H := 3.5      # passable height (collision)
const HOLE := 6.0   # square hole the rooms leave in their walls; the frame fills it
const R_IN := 1.5   # iris radius: 3 m across, like the opening
const R_OUT := 2.6  # collar outer radius: covers the corners of the opening box
const CY := 1.52    # iris centre height: its bottom point sits 2 cm above the floor
const SIDES := 16   # corners at every 22.5 deg, so the diagonals (petal seams) land on corners
const OPEN_SLIDE := 1.3

var id := ""
var a := ""
var b := ""
var axis := "x"     # the wall plane is x = const ("x") or z = const ("z")
var kind := "beam"
var lock := ""        # story flag that must be set before it opens ("" = never locked)
var locked := false   # held shut by a script (lockdowns)
var pending := false  # shot, waiting for the room behind it to finish loading
var is_open := false
var open_t := 0.0
var scannable := true    # off: no scan marker, cannot be scanned
## What the scan says follows the door's state, so a locked hatch never claims
## that weapon fire opens it [TOM, playtest v29]. A locked hatch scans under
## its own name: having scanned an open one does not hide it.
var scan_name: String:
	get:
		return ("LOCKED " if is_locked() else "") + ("MISSILE HATCH" if kind == "missile" else "HATCH")
var scan_text: String:
	get:
		if is_locked():
			return lock_text if lock_text != "" else "This hatch is sealed. Weapon fire will not open it until its lock is released."
		if kind == "missile":
			return "Hatch with a reinforced blast shield. Beam fire has no effect. A missile impact will destroy the shield and open the hatch."
		return "Standard pressure hatch. Its sensor opens it when struck by any weapon fire."
var lock_text := ""      # what the scan of this hatch says while it is locked ("" = the standard line)
var shutter_shape: CollisionShape3D
var face: Node3D          # door details, built in local XY (normal +Z), turned to fit the wall
var petals: Array[MeshInstance3D] = []
var core: MeshInstance3D
var core_m: StandardMaterial3D
var art: Node3D           # the art thread's model of this door, when one exists (ArtDress.door)
# UV mapping for generated faces: uv = rotate(xy, -uv_rot) * uv_scale + uv_off
var uv_rot := 0.0
var uv_scale := 0.5
var uv_off := Vector2.ZERO

var uv_polar := Vector2.ZERO   # (inner, outer radius) > 0: polar UVs for the collar ring

static var _mats := {}

## Materials shared by every door of a kind (one set per colour): fewer shader
## variants, and room3d draws each once while loading so none compiles on
## first sight (that compile was the hitch just before a door came on screen).
static func mats(kind: String) -> Dictionary:
	if _mats.has(kind):
		return _mats[kind]
	var col := Color(1.0, 0.45, 0.12) if kind == "missile" else Color(0.25, 0.6, 1.0)
	var d := {}
	d.frame = Looks.tex_mat("frame", Color(0.85, 0.88, 0.95), true, 0.5)
	d.collar = Looks.tex_mat("collar", Color(1, 1, 1))
	d.collar.metallic = 0.65
	d.collar.roughness = 0.3
	d.dark = Util.mat(Color(0.12, 0.13, 0.16), 0.0, false)
	d.seam = Util.mat(col, 2.5, false)
	d.core = Util.mat(col, 3.0, false)
	d.petal = Looks.tex_mat("petal", col.lerp(Color.WHITE, 0.1))
	d.petal.emission_enabled = true
	d.petal.emission = col
	d.petal.emission_energy_multiplier = 0.15
	d.petal.metallic = 0.3
	d.petal.roughness = 0.4
	for k in ["collar", "seam", "core", "petal"]:
		d[k].cull_mode = BaseMaterial3D.CULL_DISABLED   # generated meshes: draw both sides, whatever the winding
	_mats[kind] = d
	return d

func _ready() -> void:
	add_to_group("doors")
	if scannable:
		add_to_group("scannable")
	var across := Vector3(0, 0, 1) if axis == "x" else Vector3(1, 0, 0)
	var thick := Vector3(1, 0, 0) if axis == "x" else Vector3(0, 0, 1)
	var M := mats(kind)

	# Frame slab: fills the wall hole, solid, 0.96 thick so its faces sit
	# inside the wall faces instead of on them.
	var frame_m: Material = M.frame
	var opening := across * W + Vector3(0, H, 0) + thick * 3.0
	for p in Util.subtract([Vector3(0, HOLE / 2.0, 0), across * (HOLE - 0.04) + Vector3(0, HOLE - 0.04, 0) + thick * 0.96], [Vector3(0, H / 2.0, 0), opening]):
		_box_part(p[0], p[1], frame_m)

	face = Node3D.new()
	face.position = Vector3(0, CY, 0)
	face.rotation.y = PI / 2.0 if axis == "x" else 0.0
	add_child(face)
	# All static detail is merged into one mesh per material (3 draw calls per
	# door): collar + pistons, seam ring + piston lights, piston rods.
	var sts := {}
	for k in ["metal", "dark", "seam"]:
		sts[k] = SurfaceTool.new()
		sts[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	# Collar: smooth round ring standing 0.17 proud of the frame on both sides,
	# bevelled inner lip; its texture is mapped around it (polar UVs), so the
	# grooves run in circles. Inner glowing seam ring.
	uv_polar = Vector2(R_IN, R_OUT)
	sts.metal.append_from(_ring(R_IN, R_OUT, 1.3, 0.12), 0, Transform3D())
	uv_polar = Vector2.ZERO
	sts.seam.append_from(_ring(R_IN - 0.06, R_IN + 0.04, 0.5, 0.0), 0, Transform3D())
	# One hydraulic piston on each side (left and right), lying on both collar
	# faces: housing + rod + end light.
	var housing := _cyl_mesh(0.12, 0.12, 0.5, 8)
	var rod := _cyl_mesh(0.055, 0.055, 0.4, 8)
	var tip := _cyl_mesh(0.14, 0.14, 0.05, 8)
	for ang: float in [0.0, PI]:
		var dir := Vector3(cos(ang), sin(ang), 0)
		var rot := Basis(Vector3.BACK, ang - PI / 2.0)
		for z: float in [-0.78, 0.78]:
			var zv := Vector3(0, 0, z)
			sts.metal.append_from(housing, 0, Transform3D(rot, dir * 2.15 + zv))
			sts.dark.append_from(rod, 0, Transform3D(rot, dir * 1.75 + zv))
			sts.seam.append_from(tip, 0, Transform3D(rot, dir * 2.43 + zv))
	_mesh(sts.metal.commit(), M.collar)
	_mesh(sts.dark.commit(), M.dark)
	_mesh(sts.seam.commit(), M.seam)
	# Light core behind the petals: shows through the seams.
	core_m = M.core
	core = _mesh(_prism(_poly(R_IN - 0.02, 0.0, TAU), 0.06), core_m)
	# Iris: four petals (top, bottom, left, right quarters), split along the
	# diagonals, plated in the door colour.
	var petal_m: Material = M.petal
	for i in 4:
		var a0 := TAU * i / 4.0 - TAU / 8.0
		var pts := _poly(R_IN - 0.03, a0, TAU / 4.0)
		var mid := a0 + TAU / 8.0
		var gap := Vector2(cos(mid), sin(mid)) * 0.035     # seam between petals
		var shifted := PackedVector2Array()
		for q in pts:
			shifted.append(q + gap)
		# Texture runs outward along the petal, centred across it.
		uv_rot = mid
		uv_scale = 1.0 / 2.2
		uv_off = Vector2(0.0, 0.5)
		var pet := _mesh(_prism(shifted, 0.32), petal_m)
		uv_rot = 0.0
		uv_scale = 0.5
		uv_off = Vector2.ZERO
		pet.set_meta("dir", Vector3(cos(mid), sin(mid), 0))
		petals.append(pet)

	shutter_shape = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = across * W + Vector3(0, H, 0) + thick * 0.4
	shutter_shape.shape = sh
	shutter_shape.position = Vector3(0, H / 2.0, 0)
	add_child(shutter_shape)
	# Art pass: a modelled door for these rooms hides the generated look above
	# (collision and logic stay) and is told this door's state every tick.
	art = ArtDress.door(self)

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
	# Un-indexed, like the generated rings: merging indexed and un-indexed
	# geometry in one SurfaceTool drops the un-indexed triangles.
	var st := SurfaceTool.new()
	st.create_from(cm, 0)
	st.deindex()
	return st.commit()

## Points of the polygon arc (radius r, corners every 22.5 deg) from angle a0
## spanning `span`, plus the centre; or the whole polygon if span is a full turn.
func _poly(r: float, a0: float, span: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := int(round(span / (TAU / SIDES)))
	if n >= SIDES:
		for i in SIDES:
			var t := a0 + TAU * i / SIDES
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
	st.generate_tangents()
	return st.commit()

## A 16-sided ring between radii ri and ro, `depth` thick,
## with a bevel of size `bev` on the inner front and back edges.
func _ring(ri: float, ro: float, depth: float, bev: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth / 2.0
	for i in SIDES:
		var t0 := TAU * i / SIDES
		var t1 := TAU * (i + 1) / SIDES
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
	st.generate_tangents()
	return st.commit()

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	var uvs := []
	if uv_polar.y > 0.0:
		# u: around the ring, one texture tile per 45 deg; v: outward. Keep a
		# triangle's angles together so none spans the 0/360 wrap.
		var ang := []
		for v: Vector3 in [a, b, c]:
			ang.append(fposmod(atan2(v.y, v.x), TAU))
		if ang.max() - ang.min() > PI:
			for i in 3:
				if ang[i] < PI:
					ang[i] += TAU
		var k := 0
		for v: Vector3 in [a, b, c]:
			var rr := clampf((Vector2(v.x, v.y).length() - uv_polar.x) / (uv_polar.y - uv_polar.x), 0.0, 1.0)
			uvs.append(Vector2(ang[k] / TAU * 8.0, rr))
			k += 1
	else:
		for v: Vector3 in [a, b, c]:
			uvs.append(Vector2(v.x, v.y).rotated(-uv_rot) * uv_scale + uv_off)
	var j := 0
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(uvs[j])
		st.add_vertex(v)
		j += 1

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)

## Lock-on and scan aim at the middle of the hatch, not the floor.
func aim_pos() -> Vector3:
	return global_position + Vector3(0, CY, 0)

func is_lockable() -> bool:
	return not is_open

func is_locked() -> bool:
	return locked or (lock != "" and not State.flag(lock))

func hit(_d: int, k: String) -> void:
	if is_open or pending or k == "bomb":
		return
	if is_locked():
		if art:
			art.deny()
		Util.flash(get_parent(), aim_pos(), Color(1.0, 0.2, 0.15), 0.7, 0.2)
		if Game.inst and Game.inst.hud:
			Game.inst.hud.message("DOOR LOCKED")
		return
	if kind == "missile" and k != "missile":
		if art:
			art.refuse()
		Util.flash(get_parent(), aim_pos(), Color(0.6, 0.6, 0.6), 0.5, 0.15)
		return
	Game.inst.world.request_open(self)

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
	if art:
		art.sync(is_locked(), pending, is_open)
	if not is_open:
		# Waiting on the next room: a quick flicker, like a hatch thinking about it.
		var rate := 0.03 if pending else 0.004
		core_m.emission_energy_multiplier = 2.5 + (1.6 if pending else 0.8) * sin(Time.get_ticks_msec() * rate)
		return
	open_t += delta
	var pl: Node3D = Game.inst.player
	if open_t > 2.0 and pl.global_position.distance_to(global_position + Vector3(0, 1.0, 0)) > 5.0:
		close_now()
		Game.inst.world.door_closed(self)
