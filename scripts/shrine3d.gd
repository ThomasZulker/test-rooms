class_name Shrine
## Tomb furnishings: icons on display (never interactive), candle stands,
## incense burners, the sarcophagus. Static parts merged per material.

static var _m := {}

static func bronze() -> StandardMaterial3D:
	if not _m.has("bronze"):
		var m := Looks.tex_mat("armor", Color(0.62, 0.42, 0.22))
		m.metallic = 0.85
		m.roughness = 0.35
		_m.bronze = m
	return _m.bronze

static func gold() -> StandardMaterial3D:
	if not _m.has("gold"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.76, 0.38)
		m.metallic = 0.95
		m.roughness = 0.22
		Looks.made.append(m)
		_m.gold = m
	return _m.gold

static func wax() -> StandardMaterial3D:
	if not _m.has("wax"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.93, 0.88, 0.76)
		m.roughness = 0.6
		Looks.made.append(m)
		_m.wax = m
	return _m.wax

static func _add(parent: Node3D, st: SurfaceTool, m: Material) -> void:
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## An icon on a stand (kiot), facing local +Z, with a tiered candle stand in
## front. pos = floor point under the icon; yaw in radians.
static func icon_shrine(parent: Node3D, pos: Vector3, yaw: float, key: String) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	var I := Transform3D.IDENTITY
	# Gilded frame + carved stand.
	var st := _st()
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 2.05, -0.05)), Vector3(1.25, 1.7, 0.1))    # back board
	for p in [[Vector3(0, 2.95, 0.02), Vector3(1.35, 0.12, 0.16)], [Vector3(0, 1.15, 0.02), Vector3(1.35, 0.12, 0.16)],
			[Vector3(-0.62, 2.05, 0.02), Vector3(0.12, 1.9, 0.16)], [Vector3(0.62, 2.05, 0.02), Vector3(0.12, 1.9, 0.16)]]:
		MeshGen.box(st, Transform3D(Basis(), p[0]), p[1])
	MeshGen.extrude(st, Transform3D(Basis(), Vector3(0, 3.0, 0.0)), PackedVector2Array([Vector2(-0.75, 0), Vector2(0.75, 0), Vector2(0, 0.45)]), 0.2)
	_add(n, st, gold())
	st = _st()
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.55, 0)), Vector3(1.1, 1.1, 0.5))       # stand
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 1.12, 0.05)), Vector3(1.3, 0.06, 0.65))
	_add(n, st, Looks.room("sandstone"))
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 1.65)
	q.mesh = qm
	q.material_override = Looks.icon(key)
	q.position = Vector3(0, 2.05, 0.005)
	n.add_child(q)
	# Candle stand (bronze, two tiers) in front.
	var cs := Vector3(0, 0, 1.0)
	st = _st()
	MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), cs), [Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.06, 0.08), Vector2(0.05, 0.95), Vector2(0.0, 0.95)], 14)
	MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), cs + Vector3(0, 0.95, 0)), [Vector2(0.0, -0.03), Vector2(0.45, -0.03), Vector2(0.5, 0.04), Vector2(0.0, 0.04)], 18)
	_add(n, st, bronze())
	st = _st()
	var flames := PackedVector3Array()
	var k := 0
	for ring in [[0.36, 7], [0.18, 4]]:
		for i in ring[1]:
			var a: float = TAU * i / ring[1] + k * 0.3
			var h: float = 0.16 + 0.08 * ((i * 7) % 3)
			var c: Vector3 = cs + Vector3(cos(a) * ring[0], 0.99, sin(a) * ring[0])
			MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2), c), [Vector2(0.0, 0.0), Vector2(0.022, 0.0), Vector2(0.022, h), Vector2(0.0, h)], 6)
			flames.append(c + Vector3(0, h + 0.04, 0))
		k += 1
	_add(n, st, wax())
	BeamFX.emitter(n, Vector3.ZERO, flames, "spark", 44, 0.35, Vector3(0, 0.35, 0), Vector2(0.05, 0.08),
		PackedColorArray([Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.6, 0.2, 0.9), Color(0.9, 0.3, 0.1, 0.0)]))

## Incense burner: bronze bowl on a tripod with a rising thread of smoke.
static func incense(parent: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var st := _st()
	var up := Basis(Vector3.RIGHT, -PI / 2)
	MeshGen.lathe(st, Transform3D(up, Vector3(0, 0.75, 0)), [Vector2(0.0, -0.18), Vector2(0.18, -0.16), Vector2(0.3, -0.04), Vector2(0.33, 0.06), Vector2(0.28, 0.06), Vector2(0.0, 0.0)], 16)
	MeshGen.lathe(st, Transform3D(up, Vector3(0, 0.82, 0)), [Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.12, 0.14), Vector2(0.04, 0.22), Vector2(0.0, 0.26)], 12)   # pierced lid
	for i in 3:
		var a := TAU * i / 3.0
		var foot := Vector3(cos(a) * 0.38, 0, sin(a) * 0.38)
		var top := Vector3(cos(a) * 0.2, 0.62, sin(a) * 0.2)
		var mid := (foot + top) / 2.0
		var b := Basis.looking_at(top - foot, Vector3(cos(a), 0, sin(a)).cross(Vector3.UP))
		MeshGen.box(st, Transform3D(b, mid), Vector3(0.05, 0.05, foot.distance_to(top)))
	_add(n, st, bronze())
	BeamFX.emitter(n, Vector3(0, 1.08, 0), PackedVector3Array([Vector3.ZERO]), "smoke", 18, 3.2, Vector3(0, 0.45, 0), Vector2(0.18, 0.6),
		PackedColorArray([Color(0.85, 0.82, 0.78, 0.0), Color(0.8, 0.78, 0.75, 0.35), Color(0.75, 0.74, 0.72, 0.0)]))

## Stone sarcophagus with a bronze-banded lid; long axis along X.
static func sarcophagus(parent: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var st := _st()
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.15, 0)), Vector3(2.7, 0.3, 1.3))
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(2.5, 0.6, 1.1))
	MeshGen.extrude(st, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.9, 0)), PackedVector2Array([Vector2(-0.62, 0), Vector2(0.62, 0), Vector2(0.4, 0.22), Vector2(-0.4, 0.22)]), 2.6)
	_add(n, st, Looks.room("sandstone"))
	st = _st()
	for x in [-0.9, 0.0, 0.9]:
		MeshGen.extrude(st, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x, 0.9, 0)), PackedVector2Array([Vector2(-0.64, -0.01), Vector2(0.64, -0.01), Vector2(0.42, 0.235), Vector2(-0.42, 0.235)]), 0.12)
	_add(n, st, bronze())
	var cs := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.7, 1.15, 1.3)
	c.shape = bs
	c.position.y = 0.575
	cs.add_child(c)
	n.add_child(cs)
