class_name Props
## Generated set dressing: lumpy boulders, wall support ribs and pipe runs.
## A room adds pieces to a Props.Batch; at the end the batch is merged into one
## mesh per material, so a whole room of dressing costs ~3 draw calls.
## Dressing is visual only (no collision); it sits against walls and corners.

const ICO_T := 1.618034

class Batch:
	var rock := SurfaceTool.new()
	var metal := SurfaceTool.new()
	var dark := SurfaceTool.new()
	var glow := SurfaceTool.new()      # light strips / panels (emissive)
	var count := {"rock": 0, "metal": 0, "dark": 0, "glow": 0}
	var glow_color := Color(0.45, 0.85, 1.0)

	func _init() -> void:
		for st: SurfaceTool in [rock, metal, dark, glow]:
			st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## Merge into the room: one MeshInstance3D per material that has anything.
	func commit(parent: Node3D) -> void:
		var looks := {"rock": Looks.room("boulder"), "metal": Looks.room("metal"), "dark": Props.dark_mat(), "glow": Props.glow_mat(glow_color)}
		for k: String in ["rock", "metal", "dark", "glow"]:
			if count[k] == 0:
				continue
			var st: SurfaceTool = get(k)
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = looks[k]
			parent.add_child(mi)

static var _dark: StandardMaterial3D
static func dark_mat() -> StandardMaterial3D:
	if _dark == null:
		_dark = Util.mat(Color(0.14, 0.15, 0.17), 0.0, false)
		_dark.metallic = 0.5
		_dark.roughness = 0.5
	return _dark

static var _glows := {}
static func glow_mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _glows.has(key):
		var m := Util.mat(c, 2.2, false)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glows[key] = m
	return _glows[key]

## A plain box into one of the batch's materials ("metal", "dark", "glow").
static func block(b: Batch, key: String, c: Vector3, size: Vector3) -> void:
	_box(b.get(key), c, Basis(), size)
	b.count[key] += 1

## A boulder: a twice-subdivided icosahedron pushed in and out by smooth
## pseudo-noise, flat-shaded (faceted rock), ~320 triangles.
static func boulder(b: Batch, pos: Vector3, size: Vector3, seed: int, yaw := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var waves := []
	for i in 5:
		waves.append([Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(1.5, 4.0), rng.randf_range(0, TAU), rng.randf_range(0.05, 0.14)])
	var tris := _icosphere(2)
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(size), pos)
	for t in tris:
		var p := []
		for v: Vector3 in t:
			var r := 1.0
			for w in waves:
				r += w[3] * sin(v.dot(w[0]) * w[1] + w[2])
			# Flatten the underside so it sits on the ground.
			var q := v * r
			q.y = maxf(q.y, -0.55)
			p.append(xf * q)
		_tri(b.rock, p[0], p[1], p[2], pos)
	b.count.rock += 1

## A support rib against a wall: two columns and a top beam with a bevelled
## knee brace each side. `along` is the wall direction (unit, horizontal),
## `out` points from the wall into the room.
static func rib(b: Batch, base: Vector3, along: Vector3, out: Vector3, width: float, height: float) -> void:
	var col := Vector3(0.35, height, 0.35)
	for s: float in [-0.5, 0.5]:
		var c := base + along * (s * width) + out * 0.2 + Vector3(0, height / 2.0, 0)
		_box(b.metal, c, _axes(along, out), col)
		# A darker foot plate.
		_box(b.dark, base + along * (s * width) + out * 0.25 + Vector3(0, 0.08, 0), _axes(along, out), Vector3(0.55, 0.16, 0.55))
	_box(b.metal, base + out * 0.2 + Vector3(0, height - 0.2, 0), _axes(along, out), Vector3(width + 0.35, 0.4, 0.35))
	for s: float in [-1.0, 1.0]:
		# 45 deg brace between column and beam.
		var c := base + along * (s * (width / 2.0 - 0.45)) + out * 0.2 + Vector3(0, height - 0.65, 0)
		var basis := Basis(along, out.cross(along).normalized(), out)
		basis = basis * Basis(Vector3(0, 0, 1), s * PI / 4.0)
		_box(b.metal, c, basis, Vector3(0.9, 0.22, 0.25))
	b.count.metal += 1
	b.count.dark += 1

## A horizontal pipe run from a to b with collar rings every 3 m.
static func pipe(b: Batch, a: Vector3, c: Vector3, r := 0.18) -> void:
	var d := c - a
	var len := d.length()
	var y := d / len
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var basis := Basis(x, y, z)
	_cyl(b.dark, (a + c) / 2.0, basis, r, len, 10)
	var n := int(len / 3.0)
	for i in n + 1:
		_cyl(b.metal, a + y * (len * (i + 0.5) / (n + 1)), basis, r * 1.35, 0.18, 10)
	b.count.metal += 1
	b.count.dark += 1

# ---------------- geometry helpers ----------------
static func _axes(along: Vector3, out: Vector3) -> Basis:
	return Basis(along, Vector3.UP, out)

static func _box(st: SurfaceTool, c: Vector3, basis: Basis, size: Vector3) -> void:
	var h := size / 2.0
	var corners := []
	for i in 8:
		var v := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
		corners.append(c + basis * v)
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		_tri(st, corners[f[0]], corners[f[1]], corners[f[2]], c)
		_tri(st, corners[f[0]], corners[f[2]], corners[f[3]], c)

static func _cyl(st: SurfaceTool, c: Vector3, basis: Basis, r: float, h: float, seg: int) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var lo := Vector3(0, -h / 2.0, 0)
		var hi := Vector3(0, h / 2.0, 0)
		_tri(st, c + basis * (p0 + lo), c + basis * (p1 + lo), c + basis * (p1 + hi), c)
		_tri(st, c + basis * (p0 + lo), c + basis * (p1 + hi), c + basis * (p0 + hi), c)
		_tri(st, c + basis * hi, c + basis * (p1 + hi), c + basis * (p0 + hi), c)
		_tri(st, c + basis * lo, c + basis * (p0 + lo), c + basis * (p1 + lo), c)

## Flat-shaded triangle facing away from `center` (the middle of the piece it
## belongs to). Godot treats clockwise triangles as the front, so vertices are
## emitted in that order for the outward normal.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		n = -n
		var tmp := b
		b = c
		c = tmp
	for v in [a, c, b]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.z, v.y) * 0.5)
		st.add_vertex(v)

static var _ico_cache := {}
static func _icosphere(subdiv: int) -> Array:
	if _ico_cache.has(subdiv):
		return _ico_cache[subdiv]
	var t := ICO_T
	var vs := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var fs := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var tris := []
	for f in fs:
		tris.append([vs[f[0]].normalized(), vs[f[1]].normalized(), vs[f[2]].normalized()])
	for s in subdiv:
		var nt := []
		for tr in tris:
			var a: Vector3 = tr[0]
			var b: Vector3 = tr[1]
			var c: Vector3 = tr[2]
			var ab := ((a + b) / 2.0).normalized()
			var bc := ((b + c) / 2.0).normalized()
			var ca := ((c + a) / 2.0).normalized()
			nt.append_array([[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]])
		tris = nt
	_ico_cache[subdiv] = tris
	return tris
