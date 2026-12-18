extends RefCounted
## Ship architecture kit for the prologue rooms (CLAUDE PROPOSAL, greybox).
## Rooms are no longer stacks of boxes: this builds pointed arches, ribbed
## vaults, octagonal corridors, round shafts, ring walkways, ramps and stairs,
## with matching collision, and records what it built so the art pass can
## rebuild each piece by hand:
##   room root meta "elements": [{kind, ...parameters in world space}]
##   room root meta "anchors":  [{kind, pos, dir, note}]
## Every position passed in is RELATIVE TO THE ROOM ORIGIN `o` (world = o + p).
## Visuals are merged per section and material tag (one MeshInstance3D each,
## node meta "tag"); cut a room into sections with sec() so no mesh is lit by
## more than a handful of lights. Collision: boxes where a box fits, one
## triangle mesh per room for everything curved or sloped.

const UP := Vector3.UP
const PRO_DOORS := preload("res://scripts/prologue/pro_rooms.gd")

var rb: RoomBuilder          # the engine's room builder (engine/world/room_builder.gd)
var g: Node                  # the game (Game.inst)
var root: Node3D             # room being built
var room_id := ""
var o := Vector3.ZERO
var alarm := false           # the ship is going down: red light, fires
var elements: Array = []
var anchors: Array = []
var body: StaticBody3D
var _tris := PackedVector3Array()
var _st := {}
var _sec := "a"
var _doors: Array = []

static var _mats := {}

func _init(builder: RoomBuilder, origin: Vector3, doors: Array = []) -> void:
	rb = builder
	g = Game.inst
	root = rb.root
	room_id = rb.id
	o = origin
	_doors = doors if not doors.is_empty() else PRO_DOORS.DOORS
	alarm = State.flag("lv_escape")
	body = StaticBody3D.new()
	body.name = "Col"
	root.add_child(body)

# ---------------- materials ----------------
static func _tex(key: String, tint: Color, uv: float, metallic: float, rough: float) -> StandardMaterial3D:
	var m := Looks.tex_mat(key, tint, true, uv)
	m.metallic = metallic
	m.roughness = rough
	return m

static func _flat(c: Color, metallic := 0.0, rough := 0.8, emission := 0.0) -> StandardMaterial3D:
	var m := Util.mat(c, emission, false)
	m.metallic = metallic
	m.roughness = rough
	Looks.made.append(m)
	return m

const GLOWS := {
	"glow": Color(0.5, 0.85, 1.0), "glow_teal": Color(0.35, 0.9, 0.85), "glow_blue": Color(0.4, 0.62, 1.0),
	"glow_ice": Color(0.7, 0.9, 1.0), "glow_red": Color(1.0, 0.22, 0.14), "glow_amber": Color(1.0, 0.6, 0.22),
	"glow_fire": Color(1.0, 0.38, 0.08), "glow_white": Color(1.0, 0.96, 0.88), "glow_gold": Color(1.0, 0.8, 0.4),
}

## Fallback look per tag (the art pass replaces every static surface).
static func mat(tag: String) -> Material:
	if _mats.has(tag):
		return _mats[tag]
	var m: Material
	if GLOWS.has(tag):
		m = Props.glow_mat(GLOWS[tag])
	else:
		match tag:
			"floor": m = _tex("floor", Color(0.62, 0.66, 0.74), 0.35, 0.3, 0.6)
			"plate": m = _tex("metal", Color(0.8, 0.84, 0.92), 0.4, 0.45, 0.5)
			"wall": m = _tex("metal", Color(0.42, 0.5, 0.68), 0.4, 0.4, 0.55)
			"vault": m = _tex("metal", Color(0.27, 0.32, 0.45), 0.3, 0.35, 0.65)
			"rib": m = _tex("frame", Color(0.78, 0.6, 0.36), 0.5, 0.75, 0.38)
			"hull": m = _tex("metal", Color(0.24, 0.26, 0.3), 0.22, 0.5, 0.6)
			"trim": m = Props.dark_mat()
			"grate": m = _tex("frame", Color(0.34, 0.37, 0.42), 1.2, 0.6, 0.5)
			"cargo_white": m = _tex("frame", Color(0.82, 0.8, 0.76), 0.5, 0.2, 0.7)      # the Order's crates: limewashed, stencilled WEIGHT LOGGED
			"cargo_grey": m = _tex("frame", Color(0.5, 0.54, 0.6), 0.5, 0.4, 0.55)
			"cargo_navy": m = _tex("frame", Color(0.2, 0.28, 0.46), 0.5, 0.4, 0.55)
			"brass": m = Shrine.bronze()
			"scraped": m = _tex("rock", Color(0.5, 0.5, 0.52), 0.6, 0.2, 0.9)
			"banner": m = _flat(Color(0.45, 0.06, 0.05), 0.0, 0.95)
			"soot": m = _tex("rock", Color(0.16, 0.14, 0.13), 0.3, 0.1, 0.95)
			"iron": m = _tex("metal", Color(0.3, 0.26, 0.24), 0.35, 0.6, 0.6)
			"brick": m = _tex("rock", Color(0.42, 0.24, 0.18), 0.5, 0.0, 0.95)
			"ice":
				m = _flat(Color(0.7, 0.86, 1.0, 0.55), 0.1, 0.15, 0.25)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			"glass":
				m = _flat(Color(0.5, 0.7, 0.95, 0.22), 0.3, 0.08)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"field":
				m = BeamFX.mat(Color(0.35, 0.7, 1.0, 0.16), "beam")
			_: m = _flat(Color(0.5, 0.5, 0.5))
	_mats[tag] = m
	return m

static func all_mats() -> Array:
	for t in ["floor", "plate", "wall", "vault", "rib", "hull", "trim", "grate", "cargo_white", "cargo_grey", "cargo_navy", "brass",
			"scraped", "banner", "soot", "iron", "brick", "ice", "glass", "field"] + GLOWS.keys():
		mat(t)
	return _mats.values()

## Under the alarm, the ship's own light strips and lamps turn red.
func glow_tag() -> String:
	return "glow_red" if alarm else "glow"

# ---------------- low level ----------------
func sec(name: String) -> void:
	_sec = name

func _surf(tag: String) -> SurfaceTool:
	var key := _sec + "|" + tag
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]

func _rec(kind: String, d: Dictionary) -> void:
	d["kind"] = kind
	elements.append(d)

static func v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]

func _w(p: Vector3) -> Array:
	return v3(o + p)

## One triangle (local coordinates); n_out says which side is visible.
func tri(tag: String, a: Vector3, b: Vector3, c: Vector3, n_out: Vector3, collide := false) -> void:
	var gn := (b - a).cross(c - a)
	if gn.length_squared() < 1e-12:
		return
	var st := _surf(tag)
	var flip := gn.dot(n_out) < 0.0
	var n := -gn.normalized() if flip else gn.normalized()
	var order: Array = [a, b, c] if flip else [a, c, b]     # Godot front face = clockwise
	var ax := n.abs()
	for v: Vector3 in order:
		var p := o + v
		st.set_normal(n)
		if ax.y >= ax.x and ax.y >= ax.z:
			st.set_uv(Vector2(p.x, p.z) * 0.5)
		elif ax.x >= ax.z:
			st.set_uv(Vector2(p.z, p.y) * 0.5)
		else:
			st.set_uv(Vector2(p.x, p.y) * 0.5)
		st.add_vertex(p)
	if collide:
		_tris.append_array([o + a, o + b, o + c])

func quad(tag: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n_out: Vector3, collide := false) -> void:
	tri(tag, a, b, c, n_out, collide)
	tri(tag, a, c, d, n_out, collide)

## A convex polygon fan (corner list in order).
func poly(tag: String, pts: Array, n_out: Vector3, collide := false) -> void:
	for i in range(1, pts.size() - 1):
		tri(tag, pts[0], pts[i], pts[i + 1], n_out, collide)

func _vis_box(tag: String, c: Vector3, basis: Basis, s: Vector3) -> void:
	var h := s / 2.0
	for f in [[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]:
		for sgn: float in [1.0, -1.0]:
			var nrm: Vector3 = f[0] * sgn
			var ctr: Vector3 = nrm * h
			var hu: Vector3 = f[1] * h
			var hv: Vector3 = f[2] * h
			quad(tag, c + basis * (ctr - hu - hv), c + basis * (ctr + hu - hv), c + basis * (ctr + hu + hv), c + basis * (ctr - hu + hv), basis * nrm)

func _col_box(c: Vector3, basis: Basis, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.transform = Transform3D(basis, o + c)
	body.add_child(cs)

func _map(c: Vector3, s: Vector3) -> void:
	rb.map_boxes.append([o + c, s, room_id])

# ---------------- pieces ----------------
## Axis-aligned box: centre and size.
func box(c: Vector3, s: Vector3, tag := "plate", collide := true, on_map := false) -> void:
	_vis_box(tag, c, Basis(), s)
	if collide:
		_col_box(c, Basis(), s)
	if on_map:
		_map(c, s)
	_rec("box", {"c": _w(c), "s": v3(s), "tag": tag})

## Oriented box (visual + optional collision), not recorded: detail pieces.
func obox(c: Vector3, basis: Basis, s: Vector3, tag := "plate", collide := false) -> void:
	_vis_box(tag, c, basis, s)
	if collide:
		_col_box(c, basis, s)

## Rectangular floor: top face at height y.
func floor_rect(x0: float, x1: float, z0: float, z1: float, y: float, tag := "floor", thick := 0.5) -> void:
	var c := Vector3((x0 + x1) / 2.0, y - thick / 2.0, (z0 + z1) / 2.0)
	var s := Vector3(absf(x1 - x0), thick, absf(z1 - z0))
	_vis_box(tag, c, Basis(), s)
	_col_box(c, Basis(), s)
	_map(c, s)
	_rec("floor", {"poly": [[o.x + x0, o.z + z0], [o.x + x1, o.z + z0], [o.x + x1, o.z + z1], [o.x + x0, o.z + z1]], "y": o.y + y, "thick": thick, "tag": tag})

## Convex polygon floor (corners as Vector2(x, z), any winding): top at y.
func floor_poly(pts: PackedVector2Array, y: float, tag := "floor", thick := 0.5) -> void:
	var top: Array = []
	var bot: Array = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var ctr := Vector2.ZERO
	for p in pts:
		top.append(Vector3(p.x, y, p.y))
		bot.append(Vector3(p.x, y - thick, p.y))
		lo = lo.min(p)
		hi = hi.max(p)
		ctr += p / pts.size()
	poly(tag, top, UP, true)
	poly(tag, bot, -UP, true)
	var n := pts.size()
	for i in n:
		var j := (i + 1) % n
		var mid := (pts[i] + pts[j]) / 2.0 - ctr
		quad(tag, top[i], top[j], bot[j], bot[i], Vector3(mid.x, 0, mid.y), true)
	_map(Vector3((lo.x + hi.x) / 2.0, y - thick / 2.0, (lo.y + hi.y) / 2.0), Vector3(hi.x - lo.x, thick, hi.y - lo.y))
	var wp := []
	for p in pts:
		wp.append([o.x + p.x, o.z + p.y])
	_rec("floor", {"poly": wp, "y": o.y + y, "thick": thick, "tag": tag})

## Straight wall of any heading between two floor points a, b (Vector2 x,z),
## centred on that line, from y0 up to y1.
func wall(a: Vector2, b: Vector2, y0: float, y1: float, thick := 0.5, tag := "wall", collide := true) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01:
		return
	var yaw := atan2(-d.y, d.x)
	var c := Vector3((a.x + b.x) / 2.0, (y0 + y1) / 2.0, (a.y + b.y) / 2.0)
	var basis := Basis(UP, yaw)
	_vis_box(tag, c, basis, Vector3(len, y1 - y0, thick))
	if collide:
		_col_box(c, basis, Vector3(len, y1 - y0, thick))
	_rec("wall", {"a": _w(Vector3(a.x, y0, a.y)), "b": _w(Vector3(b.x, y0, b.y)), "y0": o.y + y0, "y1": o.y + y1, "thick": thick, "tag": tag})

## Axis-aligned wall slab (centre, size) with every door hole cut out of it.
## Use for any wall a door sits in.
func door_wall(c: Vector3, s: Vector3, tag := "wall") -> void:
	var parts := [[o + c, s]]
	for d in _doors:
		var hole: Array = RoomDB.door_hole(d)
		var next := []
		for p in parts:
			next.append_array(Util.subtract(p, hole))
		parts = next
	for p in parts:
		_vis_box(tag, p[0] - o, Basis(), p[1])
		_col_box(p[0] - o, Basis(), p[1])
	_rec("wall", {"c": _w(c), "s": v3(s), "tag": tag, "door": true})

## Sloped walkway whose top surface runs from a to b (centre line), w wide.
func ramp(a: Vector3, b: Vector3, w: float, tag := "plate", thick := 0.3) -> void:
	var d := b - a
	var len := d.length()
	var f := d / len
	var side := f.cross(UP).normalized()
	var up := side.cross(f).normalized()
	var basis := Basis(side, up, -f)
	var c := (a + b) / 2.0 - up * (thick / 2.0)
	_vis_box(tag, c, basis, Vector3(w, thick, len))
	_col_box(c, basis, Vector3(w, thick, len))
	_map(Vector3(c.x, minf(a.y, b.y), c.z), Vector3(maxf(absf(d.x), w), 0.3, maxf(absf(d.z), w)))
	_rec("ramp", {"a": _w(a), "b": _w(b), "w": w, "tag": tag})

## Stairs from a (bottom, front edge) to b (top): you walk a smooth ramp, you
## see steps.
func stairs(a: Vector3, b: Vector3, w: float, tag := "plate") -> void:
	var d := b - a
	var run := Vector3(d.x, 0, d.z)
	var f := run.normalized()
	var side := f.cross(UP).normalized()
	var n := maxi(2, int(round(absf(d.y) / 0.25)))
	var basis := Basis(side, UP, -f)
	for i in n:
		var t0 := float(i) / n
		var h := d.y * float(i + 1) / n
		var sc := a + run * (t0 + 0.5 / n) + UP * (h / 2.0)
		_vis_box(tag, sc, basis, Vector3(w, absf(h), run.length() / n))
	# collision: one thin ramp along the step noses, plus a solid block under it.
	var up := side.cross(d.normalized()).normalized()
	var rb2 := Basis(side, up, -d.normalized())
	_col_box((a + b) / 2.0 - up * 0.15, rb2, Vector3(w, 0.3, d.length()))
	# ...and closed sides and back, so nobody walks in under the steps.
	var foot := Vector3(b.x, a.y, b.z)
	for sx: float in [-1.0, 1.0]:
		var off := side * (sx * w / 2.0)
		_tris.append_array([o + a + off, o + b + off, o + foot + off])
	var hw := side * (w / 2.0)
	_tris.append_array([o + b - hw, o + b + hw, o + foot + hw, o + b - hw, o + foot + hw, o + foot - hw])
	_map(a + run / 2.0, Vector3(maxf(absf(run.x), w), 0.3, maxf(absf(run.z), w)))
	_rec("stairs", {"a": _w(a), "b": _w(b), "w": w, "tag": tag})

## Profile of a pointed arch: from the left springing point (-span/2, 0) over
## the apex (0, rise) to the right one, as two circular arcs.
static func arch_pts(span: float, rise: float, n := 6) -> PackedVector2Array:
	var cx := (rise * rise - span * span / 4.0) / span
	var r := cx + span / 2.0
	var ta := atan2(rise, -cx)
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(PI, ta, float(i) / n)
		pts.append(Vector2(cx + r * cos(t), r * sin(t)))
	for i in range(n - 1, -1, -1):
		pts.append(Vector2(-pts[i].x, pts[i].y))
	return pts

## A pointed arch rib standing across the direction `along`: two columns up to
## `spring`, then the arch to spring + rise. c = floor point under the apex.
## depth = how far it stands in from the opening, width = thickness along `along`.
func arch(c: Vector3, along: Vector3, span: float, spring: float, rise: float, depth := 0.45, width := 0.5, tag := "rib", columns := true) -> void:
	var f := along.normalized()
	var right := f.cross(UP).normalized()
	var pts := arch_pts(span, rise)
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var mid := (p0 + p1) / 2.0
		var t := (p1 - p0).normalized()
		var nin := Vector2(-t.y, t.x)
		if nin.dot(Vector2(0, rise * 0.3) - mid) < 0.0:
			nin = -nin
		var t3 := right * t.x + UP * t.y
		var n3 := right * nin.x + UP * nin.y
		var ctr := c + right * mid.x + UP * (spring + mid.y) + n3 * (depth / 2.0)
		_vis_box(tag, ctr, Basis(t3, n3, t3.cross(n3)), Vector3((p1 - p0).length() + depth * 0.5, depth, width))
	if columns and spring > 0.0:
		for sx: float in [-1.0, 1.0]:
			var cc := c + right * (sx * (span / 2.0 - depth / 2.0)) + UP * (spring / 2.0)
			_vis_box(tag, cc, Basis(right, UP, -f), Vector3(depth, spring, width))
			# a wider foot
			_vis_box("trim", c + right * (sx * (span / 2.0 - depth / 2.0)) + UP * 0.2, Basis(right, UP, -f), Vector3(depth + 0.25, 0.4, width + 0.25))
	_rec("arch", {"c": _w(c), "along": v3(f), "span": span, "spring": spring, "rise": rise, "depth": depth, "width": width})

## A pointed barrel vault over the line a -> b (floor points): the ceiling
## springs at `spring` above a.y and peaks `rise` higher. Ribs every `bay` m.
## side_walls: also build the straight walls below the springing line.
func vault(a: Vector3, b: Vector3, span: float, spring: float, rise: float, bay := 4.0, tag := "vault", ribs := true, side_walls := false, collide := true) -> void:
	var d := b - a
	var len := d.length()
	var f := d / len
	var right := f.cross(UP).normalized()
	var pts := arch_pts(span, rise)
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var mid := (p0 + p1) / 2.0
		var nin := right * (-mid.x) + UP * (-mid.y + rise * 0.2)
		var o0 := right * p0.x + UP * (spring + p0.y)
		var o1 := right * p1.x + UP * (spring + p1.y)
		quad(tag, a + o0, b + o0, b + o1, a + o1, nin, collide)
	if side_walls:
		for sx: float in [-1.0, 1.0]:
			var off := right * (sx * (span / 2.0 + 0.25))
			var a2 := a + off
			var b2 := b + off
			wall(Vector2(a2.x, a2.z), Vector2(b2.x, b2.z), a.y, a.y + spring, 0.5, "wall")
	if ribs:
		var n := maxi(1, int(round(len / bay)))
		for i in n + 1:
			arch(a + f * (len * i / n), f, span, spring, rise, 0.4, 0.45, "rib", true)
	_rec("vault", {"a": _w(a), "b": _w(b), "span": span, "spring": spring, "rise": rise, "bay": bay, "arch": "pointed"})

## Corridor with an octagonal cross-section from a to b (floor centre line):
## w wide, h tall, the upper corners cut at 45 degrees by `ch`.
func oct_corridor(a: Vector3, b: Vector3, w: float, h: float, ch := 0.9, floor_tag := "floor", ends := false) -> void:
	var d := b - a
	var len := d.length()
	var f := d / len
	var right := f.cross(UP).normalized()
	var basis := Basis(right, UP, -f)
	var mid := (a + b) / 2.0
	_vis_box(floor_tag, mid - UP * 0.25, basis, Vector3(w, 0.5, len))
	_col_box(mid - UP * 0.25, basis, Vector3(w, 0.5, len))
	_map(mid - UP * 0.25, Vector3(maxf(absf(d.x), w), 0.5, maxf(absf(d.z), w)))
	for sx: float in [-1.0, 1.0]:
		var wc := mid + right * (sx * (w / 2.0 + 0.2)) + UP * ((h - ch) / 2.0)
		_vis_box("wall", wc, basis, Vector3(0.4, h - ch, len))
		_col_box(wc, basis, Vector3(0.4, h - ch, len))
		# skirting and the chamfer panel
		_vis_box("trim", mid + right * (sx * (w / 2.0 - 0.06)) + UP * 0.12, basis, Vector3(0.12, 0.24, len))
		var p0 := right * (sx * w / 2.0) + UP * (h - ch)
		var p1 := right * (sx * (w / 2.0 - ch)) + UP * h
		quad("vault", a + p0, b + p0, b + p1, a + p1, right * -sx - UP, true)
		_vis_box(glow_tag(), mid + right * (sx * (w / 2.0 - ch * 0.5 - 0.03)) + UP * (h - ch * 0.5 - 0.03), Basis(right, UP, -f) * Basis(Vector3(0, 0, 1), -sx * PI / 4.0), Vector3(0.22, 0.04, len * 0.7))
	var cw := w - 2.0 * ch
	quad("vault", a + right * (-cw / 2.0) + UP * h, b + right * (-cw / 2.0) + UP * h, b + right * (cw / 2.0) + UP * h, a + right * (cw / 2.0) + UP * h, -UP, true)
	# frames every 4 m
	var n := maxi(1, int(round(len / 4.0)))
	for i in n + 1:
		var p := a + f * (len * i / n)
		for sx: float in [-1.0, 1.0]:
			_vis_box("rib", p + right * (sx * (w / 2.0 - 0.1)) + UP * ((h - ch) / 2.0), basis, Vector3(0.2, h - ch, 0.3))
			_vis_box("rib", p + right * (sx * (w / 2.0 - ch / 2.0 - 0.07)) + UP * (h - ch / 2.0 - 0.07), basis * Basis(Vector3(0, 0, 1), sx * PI / 4.0), Vector3(0.2, ch * 1.45, 0.3))
		_vis_box("rib", p + UP * (h - 0.1), basis, Vector3(cw, 0.2, 0.3))
	if ends:
		for e: Vector3 in [a, b]:
			_vis_box("wall", e + UP * (h / 2.0), basis, Vector3(w, h, 0.4))
			_col_box(e + UP * (h / 2.0), basis, Vector3(w, h, 0.4))
	_rec("oct_corridor", {"a": _w(a), "b": _w(b), "w": w, "h": h, "chamfer": ch})

## Round shaft wall (you are inside it): centre c (floor level), radius r,
## from y0 to y1. gaps = [[from_deg, to_deg], ...] leaves openings (for the
## flat door walls). Angles: 0 = +x, 90 = +z.
func round_shaft(c: Vector3, r: float, y0: float, y1: float, seg := 24, gaps := [], tag := "wall", collide := true) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var am := rad_to_deg((a0 + a1) / 2.0)
		var skip := false
		for gp in gaps:
			if am > gp[0] and am < gp[1]:
				skip = true
		if skip:
			continue
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		quad(tag, p0 + UP * y0, p1 + UP * y0, p1 + UP * y1, p0 + UP * y1, c - (p0 + p1) / 2.0, collide)
	_rec("round_shaft", {"centre": _w(c), "r": r, "y0": o.y + c.y + y0, "y1": o.y + c.y + y1, "gaps": gaps})

## Flat ring (annulus) walkway: top at c.y, between radii r0 and r1, from angle
## a0 to a1 (radians). Rim faces included.
func ring(c: Vector3, r0: float, r1: float, thick := 0.5, seg := 24, a0 := 0.0, a1 := TAU, tag := "floor") -> void:
	for i in seg:
		var t0 := lerpf(a0, a1, float(i) / seg)
		var t1 := lerpf(a0, a1, float(i + 1) / seg)
		var d0 := Vector3(cos(t0), 0, sin(t0))
		var d1 := Vector3(cos(t1), 0, sin(t1))
		var dn := UP * -thick
		quad(tag, c + d0 * r0, c + d0 * r1, c + d1 * r1, c + d1 * r0, UP, true)
		quad(tag, c + d0 * r0 + dn, c + d0 * r1 + dn, c + d1 * r1 + dn, c + d1 * r0 + dn, -UP, true)
		quad("trim", c + d0 * r1, c + d1 * r1, c + d1 * r1 + dn, c + d0 * r1 + dn, d0 + d1, true)
		if r0 > 0.01:
			quad("trim", c + d0 * r0, c + d1 * r0, c + d1 * r0 + dn, c + d0 * r0 + dn, -(d0 + d1), true)
	_map(c - UP * (thick / 2.0), Vector3(r1 * 2.0, thick, r1 * 2.0))
	_rec("platform", {"shape": "ring", "centre": _w(c), "r0": r0, "r1": r1, "a0": a0, "a1": a1, "thick": thick, "tag": tag})

## Upright prism column: p = floor centre, radius r, height h.
func column(p: Vector3, r: float, h: float, sides := 8, tag := "rib", collide := true) -> void:
	var rot := PI / sides
	for i in sides:
		var a0 := TAU * i / sides + rot
		var a1 := TAU * (i + 1) / sides + rot
		var d0 := Vector3(cos(a0), 0, sin(a0)) * r
		var d1 := Vector3(cos(a1), 0, sin(a1)) * r
		quad(tag, p + d0, p + d1, p + d1 + UP * h, p + d0 + UP * h, d0 + d1)
		tri(tag, p + UP * h, p + d0 + UP * h, p + d1 + UP * h, UP)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		cs.position = o + p + UP * (h / 2.0)
		body.add_child(cs)
	_rec("column", {"p": _w(p), "r": r, "h": h, "sides": sides, "tag": tag})

## A grated catwalk along a path of points (top surface), w wide, with rails.
func catwalk(pts: Array, w := 2.0, rails := true, tag := "grate") -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := b - a
		var len := d.length()
		var f := d / len
		var side := f.cross(UP).normalized()
		var up := side.cross(f).normalized()
		var basis := Basis(side, up, -f)
		var c := (a + b) / 2.0 - up * 0.1
		_vis_box(tag, c, basis, Vector3(w, 0.2, len + (0.0 if absf(f.y) > 0.01 else w * 0.5)))
		_col_box(c, basis, Vector3(w, 0.2, len + (0.0 if absf(f.y) > 0.01 else w * 0.5)))
		_vis_box("trim", c - up * 0.2, basis, Vector3(0.25, 0.3, len))
		_map(Vector3(c.x, c.y, c.z), Vector3(maxf(absf(d.x), w), 0.2, maxf(absf(d.z), w)))
		if rails:
			for sx: float in [-1.0, 1.0]:
				rail(a + side * (sx * (w / 2.0 - 0.05)), b + side * (sx * (w / 2.0 - 0.05)))
	var wp := []
	for p: Vector3 in pts:
		wp.append(_w(p))
	_rec("catwalk", {"path": wp, "w": w, "rails": rails})

## A raised catwalk to launch a grapple swing from: stairs from foot up to
## top, then a level run to its open end (the launch edge). l, r > 0: a rail
## on the left / right side (seen walking up it). w: its width.
## Why raised (Tom, 2026-12-18: the anchor must be in view from the edge and
## within easy reach, and the swing must not need a jump): the anchor hangs
## 6.5 m ahead of the end and only 3 m above the eye, so the line is about
## 7 m long. A swing on a line that short dips about 4 m, so the launch
## stands 4.6 m above the deck you land on and the whole swing passes above it.
func launch_stub(foot: Vector3, top: Vector3, end: Vector3, l: float, r: float, w := 2.4) -> void:
	stairs(foot, top, w, "grate")
	ramp(top, end, w, "grate", 0.2)
	var f := (end - top).normalized()
	var side := f.cross(UP).normalized()
	for sx: float in [-1.0, 1.0]:
		if (sx < 0.0 and l > 0.0) or (sx > 0.0 and r > 0.0):
			var off: Vector3 = side * (sx * (w / 2.0 - 0.05))
			rail(foot + off, top + off)
			rail(top + off, end + off)
		obox((top + end) / 2.0 + side * (sx * (w / 2.0 - 0.1)) + Vector3(0, -0.32, 0), Basis.looking_at(f, UP), Vector3(0.16, 0.36, (end - top).length()), "trim")
	var rise := top.y - foot.y
	obox(top + Vector3(0, -rise / 2.0 - 0.2, 0) + f * 0.3, Basis.looking_at(f, UP), Vector3(w - 0.4, rise - 0.4, 0.2), "rib", true)
	strip(top + f * 0.2, end - f * 0.25, UP, 0.18)
	obox(end - f * 0.06 + Vector3(0, 0.02, 0), Basis.looking_at(f, UP), Vector3(w, 0.05, 0.12), "glow_amber")

## Hand rail from a to b (walk-surface points): posts, a top bar, and a thin
## collision wall so nobody is knocked or walks off the edge.
func rail(a: Vector3, b: Vector3, h := 1.05, collide := true) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.05:
		return
	var f := d / len
	var side := f.cross(UP).normalized()
	var up := side.cross(f).normalized()
	var basis := Basis(side, up, -f)
	_vis_box("trim", (a + b) / 2.0 + UP * h, basis, Vector3(0.07, 0.07, len))
	_vis_box("trim", (a + b) / 2.0 + UP * (h * 0.5), basis, Vector3(0.04, 0.04, len))
	var n := maxi(1, int(len / 2.0))
	for i in n + 1:
		_vis_box("trim", a + d * (float(i) / n) + UP * (h / 2.0), Basis(), Vector3(0.07, h, 0.07))
	if collide:
		_col_box((a + b) / 2.0 + UP * (h / 2.0), basis, Vector3(0.1, h, len))

## Pipe from a to b with collars (visual only).
func pipe(a: Vector3, b: Vector3, r := 0.18, tag := "trim") -> void:
	var d := b - a
	var len := d.length()
	var y := d / len
	var x := y.cross(UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var seg := 8
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := (x * cos(a0) + z * sin(a0)) * r
		var d1 := (x * cos(a1) + z * sin(a1)) * r
		quad(tag, a + d0, a + d1, b + d1, b + d0, d0 + d1)
	var n := int(len / 3.0)
	for i in n + 1:
		var p := a + y * (len * (i + 0.5) / (n + 1))
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var d0 := (x * cos(a0) + z * sin(a0)) * r * 1.35
			var d1 := (x * cos(a1) + z * sin(a1)) * r * 1.35
			quad("rib", p + d0 - y * 0.09, p + d1 - y * 0.09, p + d1 + y * 0.09, p + d0 + y * 0.09, d0 + d1)

## Emissive strip from a to b lying on a surface whose normal is n.
func strip(a: Vector3, b: Vector3, n: Vector3, w := 0.14, tag := "") -> void:
	var d := (b - a)
	var side := d.normalized().cross(n).normalized() * (w / 2.0)
	var lift := n.normalized() * 0.02
	quad(tag if tag != "" else glow_tag(), a - side + lift, b - side + lift, b + side + lift, a + side + lift, n)

## A static light. The art pass bakes these; until then they light the room.
## ship = true: one of the ship's own lamps (turns red under the alarm).
func lamp(p: Vector3, color: Color, energy: float, rng: float, ship := false) -> OmniLight3D:
	var col := Color(1.0, 0.22, 0.15) if ship and alarm else color
	var l := Util.light(root, o + p, col, energy, rng)
	anchors.append({"kind": "light", "pos": _w(p), "dir": [0, 0, 0], "note": "%s e%.1f r%.0f%s" % [col.to_html(false), energy, rng, " ship" if ship else ""]})
	return l

## A note for the art pass: where something hand-made should go.
func anchor(kind: String, p: Vector3, dir := Vector3.ZERO, note := "") -> void:
	anchors.append({"kind": kind, "pos": _w(p), "dir": v3(dir), "note": note})

## Decorative pointed portal around a standard door: p = the door's floor
## point (local), out = unit vector pointing from the door into this room.
func portal(p: Vector3, out: Vector3, tag := "rib") -> void:
	var c := p + out * 1.15
	arch(c, out, 7.4, 4.6, 3.2, 0.55, 0.7, tag)
	arch(c + out * 0.5, out, 8.4, 4.9, 3.6, 0.4, 0.3, "trim")
	var right := out.cross(UP).normalized()
	strip(c + right * -3.0 + UP * 0.02 + out * 0.6, c + right * 3.0 + UP * 0.02 + out * 0.6, UP, 0.2)
	anchor("arch", c, out, "door portal")

## Merge everything built so far into the room. Call once, last.
func finish() -> void:
	for key: String in _st:
		var tag: String = key.get_slice("|", 1)
		var st: SurfaceTool = _st[key]
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.name = "kit_" + key.replace("|", "_")
		mi.mesh = st.commit()
		mi.material_override = mat(tag)
		mi.set_meta("tag", tag)
		root.add_child(mi)
	if not _tris.is_empty():
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(_tris)
		cs.shape = sh
		body.add_child(cs)
	root.set_meta("elements", elements)
	root.set_meta("anchors", anchors)

## Revolve a profile [(radius, height), ...] about the vertical axis at p.
func lathe(tag: String, p: Vector3, prof: Array, seg := 12, basis := Basis(Vector3.RIGHT, -PI / 2)) -> void:
	MeshGen.lathe(_surf(tag), Transform3D(basis, o + p), prof, seg)

## A cargo container (2.6 x 2.6 x 6 m module) with its long side along the
## heading `yaw`; stack = how many high. Solid. kind: grey (Crusader stores),
## navy, red (the Order's sealed reliquary crates).
func container(p: Vector3, yaw := 0.0, kind := "grey", stack := 1, length := 6.0) -> void:
	var basis := Basis(UP, yaw)
	for i in stack:
		var c := p + UP * (1.3 + 2.6 * i)
		_vis_box("cargo_" + kind, c, basis, Vector3(2.5, 2.5, length - 0.1))
		for sz: float in [-1.0, 1.0]:
			_vis_box("trim", c + basis * Vector3(0, 0, sz * (length / 2.0 - 0.08)), basis, Vector3(2.6, 2.6, 0.16))
		for q in 3:
			_vis_box("trim", c + basis * Vector3(0, 0, (q - 1) * length * 0.25), basis, Vector3(2.56, 2.56, 0.1))
		_vis_box("trim", c + UP * 1.27, basis, Vector3(2.6, 0.08, length))
		_vis_box("trim", c - UP * 1.27, basis, Vector3(2.6, 0.08, length))
		if kind == "red":
			_vis_box("brass", c + basis * Vector3(1.27, 0, 0), basis, Vector3(0.06, 0.7, 0.7))
			_vis_box("glow_red", c + basis * Vector3(1.31, 0, 0), basis, Vector3(0.03, 0.4, 0.08))
			_vis_box("brass", c + basis * Vector3(-1.27, 0, 0), basis, Vector3(0.06, 0.7, 0.7))
			_vis_box("glow_red", c + basis * Vector3(-1.31, 0, 0), basis, Vector3(0.03, 0.4, 0.08))
		else:
			_vis_box(glow_tag(), c + basis * Vector3(1.27, -0.9, 0), basis, Vector3(0.03, 0.06, length * 0.6))
			_vis_box(glow_tag(), c + basis * Vector3(-1.27, -0.9, 0), basis, Vector3(0.03, 0.06, length * 0.6))
	_col_box(p + UP * (1.3 * stack), basis, Vector3(2.6, 2.6 * stack, length))
	_map(p + UP * (1.3 * stack), Vector3(2.6, 2.6 * stack, length) if absf(sin(yaw)) < 0.5 else Vector3(length, 2.6 * stack, 2.6))
	_rec("box", {"c": _w(p + UP * (1.3 * stack)), "s": v3(Vector3(2.6, 2.6 * stack, length)), "yaw": yaw, "tag": "container_" + kind, "stack": stack})

## Invisible wall (keeps you in where there is nothing to see: fields, glass).
func blocker(c: Vector3, s: Vector3) -> void:
	_col_box(c, Basis(), s)
