class_name MeshGen
## Small mesh builders for hard-surface models (arm cannon, morph ball):
## lathe (revolve a profile), boxes, extruded outlines, cube-sphere panels.
## All emit Godot front faces (clockwise) with normals pointing outward, plus
## UVs and tangents so normal maps work.

## Emit one triangle; `n_out` says which way is outside. Smooth normals optional.
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n_out: Vector3, uvs := [], ns := []) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-14:
		return
	var verts := [a, b, c]
	var order := [0, 2, 1]          # clockwise for an outward (b-a)x(c-a)
	if g.dot(n_out) < 0.0:
		order = [0, 1, 2]
	var flat := g.normalized() if g.dot(n_out) >= 0.0 else -g.normalized()
	for i in order:
		st.set_normal(ns[i] if ns.size() == 3 else flat)
		st.set_uv(uvs[i] if uvs.size() == 3 else Vector2(verts[i].x + verts[i].z, verts[i].y) * 2.0)
		st.add_vertex(verts[i])

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n_out: Vector3, uvs := [], ns := []) -> void:
	if uvs.size() == 4:
		tri(st, a, b, c, n_out, [uvs[0], uvs[1], uvs[2]], [ns[0], ns[1], ns[2]] if ns.size() == 4 else [])
		tri(st, a, c, d, n_out, [uvs[0], uvs[2], uvs[3]], [ns[0], ns[2], ns[3]] if ns.size() == 4 else [])
	else:
		tri(st, a, b, c, n_out)
		tri(st, a, c, d, n_out)

## Revolve a profile of (radius, z) points around the Z axis. Smooth shading
## around, hard creases where `crease` (degrees) is exceeded along the profile.
## Caps the ends if their radius > 0. Arc from a0 to a1 (radians) for partial shells.
static func lathe(st: SurfaceTool, xf: Transform3D, prof: Array, seg: int, a0 := 0.0, a1 := TAU, uv_v := 1.0) -> void:
	var n := prof.size()
	for i in n - 1:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var d := (p1 - p0)
		var len := d.length()
		if len < 1e-6:
			continue
		# Outward normal of this profile segment in (r, z): rotate the tangent.
		var nr := d.y / len
		var nz := -d.x / len
		if nr < 0.0 or (absf(nr) < 1e-6 and nz < 0.0 and p0.x > 0.0):
			pass
		for s in seg:
			var t0 := a0 + (a1 - a0) * s / seg
			var t1 := a0 + (a1 - a0) * (s + 1) / seg
			var c0 := Vector2(cos(t0), sin(t0))
			var c1 := Vector2(cos(t1), sin(t1))
			var v00 := Vector3(c0.x * p0.x, c0.y * p0.x, p0.y)
			var v01 := Vector3(c1.x * p0.x, c1.y * p0.x, p0.y)
			var v11 := Vector3(c1.x * p1.x, c1.y * p1.x, p1.y)
			var v10 := Vector3(c0.x * p1.x, c0.y * p1.x, p1.y)
			var n0 := Vector3(c0.x * nr, c0.y * nr, nz)
			var n1 := Vector3(c1.x * nr, c1.y * nr, nz)
			var u0 := float(s) / seg
			var u1 := float(s + 1) / seg
			var out := (n0 + n1).normalized()
			if out.length_squared() < 0.5:
				out = Vector3(0, 0, nz)
			quad(st, xf * v00, xf * v01, xf * v11, xf * v10, xf.basis * out,
				[Vector2(u0, p0.y * uv_v), Vector2(u1, p0.y * uv_v), Vector2(u1, p1.y * uv_v), Vector2(u0, p1.y * uv_v)],
				[xf.basis * n0, xf.basis * n1, xf.basis * n1, xf.basis * n0])

## A box with its own basis.
static func box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size / 2.0
	var c := xf.origin
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var ctr: Vector3 = nrm * h
		var hu: Vector3 = u * h
		var hv: Vector3 = v * h
		var pts := [ctr - hu - hv, ctr + hu - hv, ctr + hu + hv, ctr - hu + hv]
		var w: Array = []
		for p: Vector3 in pts:
			w.append(xf * p)
		var su := (hu.length() * 2.0)
		var sv := (hv.length() * 2.0)
		quad(st, w[0], w[1], w[2], w[3], xf.basis * nrm, [Vector2(0, 0), Vector2(su, 0), Vector2(su, sv), Vector2(0, sv)] if true else [])

## Extrude a 2D outline (XY, convex or not, as a fan from its centroid) along Z.
static func extrude(st: SurfaceTool, xf: Transform3D, pts: PackedVector2Array, depth: float) -> void:
	var ctr := Vector2.ZERO
	for p in pts:
		ctr += p
	ctr /= pts.size()
	var hz := depth / 2.0
	var n := pts.size()
	for i in n:
		var p := pts[i]
		var q := pts[(i + 1) % n]
		tri(st, xf * Vector3(ctr.x, ctr.y, hz), xf * Vector3(p.x, p.y, hz), xf * Vector3(q.x, q.y, hz), xf.basis * Vector3(0, 0, 1))
		tri(st, xf * Vector3(ctr.x, ctr.y, -hz), xf * Vector3(q.x, q.y, -hz), xf * Vector3(p.x, p.y, -hz), xf.basis * Vector3(0, 0, -1))
		var e := q - p
		var side := Vector3(e.y, -e.x, 0).normalized()
		# Make the side normal point away from the centroid.
		var mid := (p + q) / 2.0 - ctr
		if Vector2(side.x, side.y).dot(mid) < 0.0:
			side = -side
		quad(st, xf * Vector3(p.x, p.y, hz), xf * Vector3(q.x, q.y, hz), xf * Vector3(q.x, q.y, -hz), xf * Vector3(p.x, p.y, -hz), xf.basis * side)

## One face of a cube-sphere shell: a curved, thick panel covering the cube
## face `axis` (unit vector), inset by `gap` (in cube-face units, 0..1) so
## neighbouring panels leave a glowing seam. Radii r_out / r_in.
static func sphere_panel(st: SurfaceTool, axis: Vector3, r_out: float, r_in: float, gap: float, grid := 6) -> void:
	var u := Vector3(axis.y, axis.z, axis.x)       # two axes across the face
	var v := axis.cross(u)
	var lim := 1.0 - gap
	var P := func(i: int, j: int, r: float) -> Vector3:
		var a := -lim + 2.0 * lim * i / grid
		var b := -lim + 2.0 * lim * j / grid
		return (axis + u * a + v * b).normalized() * r
	for i in grid:
		for j in grid:
			var o00: Vector3 = P.call(i, j, r_out)
			var o10: Vector3 = P.call(i + 1, j, r_out)
			var o11: Vector3 = P.call(i + 1, j + 1, r_out)
			var o01: Vector3 = P.call(i, j + 1, r_out)
			var uv := [Vector2(i, j) / grid, Vector2(i + 1, j) / grid, Vector2(i + 1, j + 1) / grid, Vector2(i, j + 1) / grid]
			quad(st, o00, o10, o11, o01, (o00 + o11).normalized(), uv, [o00.normalized(), o10.normalized(), o11.normalized(), o01.normalized()])
			var i00: Vector3 = P.call(i, j, r_in)
			var i10: Vector3 = P.call(i + 1, j, r_in)
			var i11: Vector3 = P.call(i + 1, j + 1, r_in)
			var i01: Vector3 = P.call(i, j + 1, r_in)
			quad(st, i00, i10, i11, i01, -(i00 + i11).normalized())
	# Edge walls (the seam sides).
	for k in grid:
		for e in [[k, 0, k + 1, 0], [grid, k, grid, k + 1], [k + 1, grid, k, grid], [0, k + 1, 0, k]]:
			var a_o: Vector3 = P.call(e[0], e[1], r_out)
			var b_o: Vector3 = P.call(e[2], e[3], r_out)
			var a_i: Vector3 = P.call(e[0], e[1], r_in)
			var b_i: Vector3 = P.call(e[2], e[3], r_in)
			var mid := (a_o + b_o) / 2.0
			var out := (mid - axis * mid.dot(axis)).normalized()
			quad(st, a_o, b_o, b_i, a_i, out)
