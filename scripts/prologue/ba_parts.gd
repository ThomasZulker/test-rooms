extends RefCounted
## Old masonry for the Whitewall rooms (ba_flue, ba_sanctum): pieces the ship
## kit does not have. Round work is given in polar form about a shaft axis c:
## angle in degrees (0 = +x, 90 = +z, as in kit.round_shaft), radius, height.
## Everything is local to the kit's origin, like the kit's own pieces.
## Visuals go through the kit (k.quad / k.obox), so they merge per section and
## tag; walkable curved surfaces return collision triangles that the room adds
## once with add_col(). Each piece records itself in k.elements for the art pass.

const UP := Vector3.UP
const Air := preload("res://scripts/prologue/ba_air.gd")
const Deep := preload("res://scripts/prologue/ba_deep.gd")

static func pol(c: Vector3, deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)

static func rdir(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a), 0, sin(a))

static func tdir(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(-sin(a), 0, cos(a))

## Basis for a box set against a round wall at `deg`: x along the wall, y up,
## z toward the axis.
static func wall_basis(deg: float) -> Basis:
	return Basis(tdir(deg), UP, -rdir(deg))

## The two nodes every Whitewall room carries: its air, and the keeper that
## lets the player go below y -20 (see ba_deep.gd).
static func keepers(k, fog := Color(0.05, 0.03, 0.025), density := 0.012, ambient := Color(0.16, 0.2, 0.3), energy := 0.3) -> void:
	var air := Node.new()
	air.set_script(Air)
	air.name = "Air"
	air.room_id = k.room_id
	air.fog_color = fog
	air.fog_density = density
	air.ambient = ambient
	air.ambient_energy = energy
	k.root.add_child(air)
	var deep := Node.new()
	deep.set_script(Deep)
	deep.name = "DeepKeeper"
	k.root.add_child(deep)

static func _map(k, c: Vector3, s: Vector3) -> void:
	if k.first:
		k.g.boxes.append([k.o + c, s, k.room_id])

## Stone ledge against a round wall: a flat annular sector, top at y, from
## angle d0 to d1 between radii r0 (inner edge) and r1 (the wall). Solid.
## corbels: stone brackets under it.
static func ledge(k, c: Vector3, d0: float, d1: float, r0: float, r1: float, y: float, thick := 0.6, tag := "scraped", under := "brick", corbels := true) -> void:
	var n := maxi(1, int(ceil(absf(d1 - d0) / 7.5)))
	var dn := Vector3(0, -thick, 0)
	for i in n:
		var a := lerpf(d0, d1, float(i) / n)
		var b := lerpf(d0, d1, float(i + 1) / n)
		var p00 := pol(c, a, r0, y)
		var p01 := pol(c, a, r1, y)
		var p10 := pol(c, b, r0, y)
		var p11 := pol(c, b, r1, y)
		k.quad(tag, p00, p01, p11, p10, UP, true)
		k.quad(under, p00 + dn, p01 + dn, p11 + dn, p10 + dn, -UP, true)
		k.quad(tag, p00, p10, p10 + dn, p00 + dn, -rdir((a + b) / 2.0), true)
		_map(k, pol(c, (a + b) / 2.0, (r0 + r1) / 2.0, y - thick / 2.0), Vector3(r1 - r0, thick, r1 - r0))
	for e in [[d0, -1.0], [d1, 1.0]]:
		var d: float = e[0]
		k.quad(tag, pol(c, d, r0, y), pol(c, d, r1, y), pol(c, d, r1, y) + dn, pol(c, d, r0, y) + dn, tdir(d) * (e[1] * signf(d1 - d0)), true)
	if corbels:
		var m := maxi(1, int(round(absf(d1 - d0) / 15.0)))
		for i in m + 1:
			var d := lerpf(d0, d1, (float(i) + 0.0) / m)
			d = clampf(d, minf(d0, d1) + 1.5, maxf(d0, d1) - 1.5)
			var w := r1 - r0
			k.obox(pol(c, d, r1 - w * 0.36, y - thick - 0.22), wall_basis(d), Vector3(0.5, 0.44, w * 0.72), under)
			k.obox(pol(c, d, r1 - w * 0.2, y - thick - 0.62), wall_basis(d), Vector3(0.44, 0.4, w * 0.4), under)
	k.elements.append({"kind": "ledge", "centre": Kit_v3(k.o + c), "a0": d0, "a1": d1, "r0": r0, "r1": r1, "y": k.o.y + y, "thick": thick, "tag": tag})

static func Kit_v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]

## Old spiral stair against a round wall, from angle d0 at height y0 to d1 at
## y1: cantilevered stone treads you see, a smooth ramp you walk (returned as
## collision triangles). gaps = [[from_step, to_step], ...] are missing treads:
## nothing there, not even to stand on.
static func spiral(k, c: Vector3, d0: float, d1: float, y0: float, y1: float, r0: float, r1: float, tag := "scraped", under := "brick", gaps := []) -> PackedVector3Array:
	var col := PackedVector3Array()
	var steps := maxi(2, int(round(absf(y1 - y0) / 0.25)))
	var dn := Vector3(0, -0.5, 0)
	var sg := signf(d1 - d0)
	for i in steps:
		var gone := false
		for gp in gaps:
			if i >= gp[0] and i <= gp[1]:
				gone = true
		if gone:
			continue
		var a := lerpf(d0, d1, float(i) / steps)
		var b := lerpf(d0, d1, float(i + 1) / steps)
		var ty := lerpf(y0, y1, float(i + 1) / (steps + 1))
		var p00 := pol(c, a, r0, ty)
		var p01 := pol(c, a, r1, ty)
		var p10 := pol(c, b, r0, ty)
		var p11 := pol(c, b, r1, ty)
		k.quad(tag, p00, p01, p11, p10, UP)
		k.quad(under, p00 + dn, p01 + dn, p11 + dn, p10 + dn, -UP)
		k.quad(tag, p00, p10, p10 + dn, p00 + dn, -rdir((a + b) / 2.0))
		k.quad(tag, p10, p11, p11 + dn, p10 + dn, tdir(b) * sg)
		k.quad(under, p00, p01, p01 + dn, p00 + dn, tdir(a) * -sg)
		# the ramp under your feet, along the tread noses
		var ya := lerpf(y0, y1, float(i) / steps)
		var yb := lerpf(y0, y1, float(i + 1) / steps)
		var q00: Vector3 = k.o + pol(c, a, r0, ya)
		var q01: Vector3 = k.o + pol(c, a, r1, ya)
		var q10: Vector3 = k.o + pol(c, b, r0, yb)
		var q11: Vector3 = k.o + pol(c, b, r1, yb)
		col.append_array([q00, q01, q11, q00, q11, q10])
		# its inner edge, so nobody slips in under the treads from the side
		var e := Vector3(0, -0.5, 0)
		col.append_array([q00, q10, q10 + e, q00, q10 + e, q00 + e])
	_map(k, pol(c, (d0 + d1) / 2.0, (r0 + r1) / 2.0, (y0 + y1) / 2.0), Vector3(r1 - r0, absf(y1 - y0), r1 - r0))
	k.elements.append({"kind": "spiral_stair", "centre": Kit_v3(k.o + c), "a0": d0, "a1": d1, "y0": k.o.y + y0, "y1": k.o.y + y1, "r0": r0, "r1": r1, "missing_steps": gaps, "tag": tag})
	return col

## Collision for the curved walkable pieces: one triangle mesh, added once.
static func add_col(k, tris: PackedVector3Array, node_name := "ColCurved") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	if not tris.is_empty():
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(tris)
		cs.shape = sh
		body.add_child(cs)
	k.root.add_child(body)
	return body

## The wall face between a pointed arch and a level line above it (the
## spandrel): c = floor point under the apex, right = unit vector along the
## wall, n_out = the side it is seen from. Solid if collide.
static func spandrel(k, c: Vector3, right: Vector3, span: float, spring: float, rise: float, top: float, n_out: Vector3, tag := "brick", collide := true) -> void:
	var pts: PackedVector2Array = k.arch_pts(span, rise)
	for i in pts.size() - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		k.quad(tag, c + right * p0.x + UP * (spring + p0.y), c + right * p1.x + UP * (spring + p1.y), c + right * p1.x + UP * top, c + right * p0.x + UP * top, n_out, collide)

## Flat disc or ring (top face only by default) about c at height c.y.
static func disc(k, tag: String, c: Vector3, r0: float, r1: float, n_out := Vector3.UP, seg := 24, collide := false) -> void:
	for i in seg:
		var a := 360.0 * i / seg
		var b := 360.0 * (i + 1) / seg
		if r0 < 0.01:
			k.tri(tag, c, pol(c, a, r1, c.y), pol(c, b, r1, c.y), n_out, collide)
		else:
			k.quad(tag, pol(c, a, r0, c.y), pol(c, a, r1, c.y), pol(c, b, r1, c.y), pol(c, b, r0, c.y), n_out, collide)

## A cone or drum face between two rings (inside of a shaft cap, a pit wall):
## radius r0 at y0, r1 at y1. inward: seen from the axis.
static func cone(k, tag: String, c: Vector3, r0: float, y0: float, r1: float, y1: float, inward := true, seg := 24, collide := true, d0 := 0.0, d1 := 360.0) -> void:
	for i in seg:
		var a := lerpf(d0, d1, float(i) / seg)
		var b := lerpf(d0, d1, float(i + 1) / seg)
		var n := rdir((a + b) / 2.0) * (-1.0 if inward else 1.0)
		k.quad(tag, pol(c, a, r0, y0), pol(c, b, r0, y0), pol(c, b, r1, y1), pol(c, a, r1, y1), n, collide)

## An iron chain (thin, visual only) hanging from a to b.
static func chain(k, a: Vector3, b: Vector3, tag := "iron") -> void:
	var d := b - a
	var len := d.length()
	var n := maxi(1, int(len / 0.34))
	var y := d / len
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
	var z := x.cross(y)
	for i in n:
		var p := a + d * ((float(i) + 0.5) / n)
		var bs := Basis(x, y, z) if i % 2 == 0 else Basis(z, y, -x)
		k.obox(p, bs, Vector3(0.11, len / n * 1.15, 0.035), tag)
