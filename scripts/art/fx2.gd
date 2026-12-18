class_name Fx2
## Effects for v2 art rooms (style rule 5: something moves in every room).
## A room script emits anchors with Kit.anchor(kind, pos, dir, **params) (tools/art2/kit.py);
## they land in the room's sidecar JSON and Fx2.spawn() turns them into a handful of
## batched draws: all sprites of a room are one MultiMesh, all particles another, all
## shafts one mesh. Nothing here reads the screen or the depth buffer, nothing is
## simulated on the CPU, and everything fades out by 40 m.
##
##   var holder := Fx2.spawn(room_root, Art2.sidecar(name), alarm)
##   Fx2.set_alarm(holder, true)      # anchors with "when": "alarm" / "normal", screens go red
##   Fx2.stats(holder)                # {draw_calls, particles, sprites, lights, kinds}
##   Fx2.prewarm(camera)              # compile every effect shader in use (call after spawn)
##
## Anchor = {"kind", "pos": [x, y, z], "dir": [x, y, z], ...params}; positions are in the
## room's own space (the holder sits at the room origin). Every param has a default and
## unknown kinds are skipped. Any anchor may carry "when": "always" | "alarm" | "normal".
## An anchor may also carry "zone": i, which ties it to zone i of the room's switched
## light circuit (Art2.set_zone): Fx2.set_zone(holder, i, level) dims its sprites,
## particles and lamp light with the circuit and hides its shaft while the zone is dead.
##
##   lamp     {color, energy 1.0, range 8.0, flicker 0.0}      light for moving things only
##   halo     {color, size 1.2, energy 1.0, cone 0.0}          glow around a lamp; cone 1 = seen only from dir
##   shaft    {length 6, w0 1, w1 2, h0 w0, h1 w1, color, strength 0.12}   lit air along dir
##   dust     {size [3,3,3], color, count 40, energy 1.0, drift [0,-0.01,0]}
##   steam    {length 1.5, period 0, color, opacity 0.3, count 14}        jet along dir; period > 0 = puffs
##   sparks   {period 4, color, speed 2.2, count 18, light false}         bursts along dir
##   drip     {fall 2.5, period 3.5, color}
##   fire     {size 1.0, energy 1.0, light false}
##   smoke    {size 1.0, color, rise 0.7, glow 0.0, opacity 0.5, count 10}
##   beacon   {color, period 1.6, length 4.0, size 0.9, strength 0.12, light false}     dir = the axis it spins about
##   blink    {color, size 0.12, period 1.0, duty 0.5, phase random}
##   airfield {w 10, h 8, arch_span w, arch_spring h/2, arch_rise h/2, color, strength 1.0}   dir = normal
##   fan      {radius 0.4, rpm 120, color [1,1,1]}                        dir = normal
##   screen   {w 0.5, h 0.35, mode "text" | "bars" | "wave", color}       dir = normal, "up" optional
##            ("mode", not "kind": that key is the anchor's own kind)

const TEX := "res://assets/art2/fx/"
const SH := "res://assets/art2/shaders/"
const FAR := 40.0          ## effects are gone at this distance (m)
const LAYER := 2           ## visual layer of effect meshes: the baked layer, which no lamp lights
const GROUPS := ["always", "alarm", "normal"]
const WARM := Color(1.0, 0.85, 0.6)

static var clock := 0.0
static var step := 0.0     ## > 0: the clock advances by this much every frame (repeatable captures)
static var _frame := -1
static var _mats := {}
static var _meshes := {}

## ---------------------------------------------------------------- shared resources
## One material per effect type.
static func mat(kind: String) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var m := ShaderMaterial.new()
	m.shader = load(SH + "fx_%s.gdshader" % kind)
	match kind:
		"sprite", "particle":
			m.set_shader_parameter("atlas", load(TEX + "fx_atlas.png"))
			m.set_shader_parameter("far", FAR)
		"shaft", "fire":
			m.set_shader_parameter("noise", load(TEX + "fx_noise.png"))
			m.set_shader_parameter("far", FAR)
		"fan":
			m.set_shader_parameter("blades", load(TEX + "fx_fan.png"))
		"screen":
			m.set_shader_parameter("glyphs", load(TEX + "fx_glyphs.png"))
		"airfield":
			m.set_shader_parameter("hex", load(TEX + "fx_hex.png"))
	m.render_priority = 2 if kind in ["sprite", "particle"] else 1
	_mats[kind] = m
	return m

static func materials() -> Array:
	return _mats.values()

## Advance the effect clock (once per frame, whoever calls first) and hand it to the shaders.
static func tick(delta: float) -> void:
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	clock = fmod(clock + (step if step > 0.0 else delta), 3600.0)
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("clock", clock)

## Unit quad in the xy plane facing +z, uv (0,0) at the top left. base = true: x -0.5..0.5, y 0..1.
static func quad(base := false) -> ArrayMesh:
	var key := "quad_base" if base else "quad"
	if _meshes.has(key):
		return _meshes[key]
	var y0 := 0.0 if base else -0.5
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, y0 + 1.0, 0), Vector3(0.5, y0 + 1.0, 0), Vector3(0.5, y0, 0), Vector3(-0.5, y0, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_meshes[key] = m
	return m

## ---------------------------------------------------------------- small helpers
static func _v3(v, d: Vector3) -> Vector3:
	if v is Array and v.size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return d

static func _col(fx: Dictionary, d: Color, key := "color") -> Color:
	var v = fx.get(key)
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return d

static func _f(fx: Dictionary, key: String, d: float) -> float:
	var v = fx.get(key)
	return float(v) if (v is float or v is int) else d

static func _b(fx: Dictionary, key: String) -> bool:
	var v = fx.get(key)
	if v is bool:
		return v
	return (v is float or v is int) and v != 0

## A light's colour, more saturated: a glow in the air reads warmer (or colder) than its lamp,
## and a pale tail of the lamp colour would tone-map to grey.
static func deepen(c: Color) -> Color:
	var m := maxf(maxf(c.r, c.g), maxf(c.b, 0.001))
	return Color(pow(c.r / m, 1.7) * m, pow(c.g / m, 1.7) * m, pow(c.b / m, 1.7) * m)

## Basis whose z is dir (a quad's normal) and whose y is as close to up as it can be.
static func basis_z(dir: Vector3, up := Vector3.UP) -> Basis:
	var z := dir.normalized() if dir.length() > 0.0001 else Vector3.BACK
	var y := up - z * up.dot(z)
	if y.length() < 0.01:
		y = Vector3.FORWARD - z * Vector3.FORWARD.dot(z)
	y = y.normalized()
	return Basis(y.cross(z), y, z)

## Basis whose y is the axis.
static func basis_y(axis: Vector3) -> Basis:
	var b := basis_z(axis)
	return Basis(b.x, b.z, -b.y)

## Instances of one MultiMesh, with their bounds.
class Batch:
	var xf: Array[Transform3D] = []
	var col := PackedColorArray()
	var cus := PackedColorArray()
	var box := AABB()
	var any := false
	func add(t: Transform3D, c: Color, d: Color, reach: float) -> int:
		xf.append(t)
		col.append(c)
		cus.append(d)
		grow(t.origin, reach)
		return xf.size() - 1
	func grow(p: Vector3, reach: float) -> void:
		var b := AABB(p - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
		box = b if not any else box.merge(b)
		any = true

## Everything one "when" group collects before it is committed.
class Group:
	var sprites := Batch.new()
	var parts := Batch.new()
	var fires := Batch.new()
	var fans := Batch.new()
	var screens := Batch.new()
	var beams := Batch.new()
	var shaft := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "box": Batch.new()}
	var nodes: Array[Node3D] = []      # lights, air fields

static func _mode(mode: int, k: float) -> float:
	return float(mode) + clampf(k / 4.0, 0.02, 0.98)

static func _geo(n: GeometryInstance3D, box: AABB) -> void:
	n.layers = 1 << (LAYER - 1)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.custom_aabb = box
	n.visibility_range_end = FAR + box.size.length() * 0.5 + 1.0

static func _commit(b: Batch, mesh: Mesh, kind: String, parent: Node3D, node_name: String) -> MultiMeshInstance3D:
	if b.xf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = b.xf.size()
	for i in b.xf.size():
		mm.set_instance_transform(i, b.xf[i])
		mm.set_instance_color(i, b.col[i])
		mm.set_instance_custom_data(i, b.cus[i])
	mm.custom_aabb = b.box
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = mat(kind)
	_geo(mi, b.box)
	parent.add_child(mi)
	return mi

## An open cone of lit air from org along dir: w x h wide at each end.
static func _cone(s: Dictionary, org: Vector3, dir: Vector3, length: float, w0: float, w1: float, h0: float, h1: float, c: Color, sd: float) -> void:
	const NS := 12
	const NL := 4
	var b := basis_z(dir)
	var v: PackedVector3Array = s.v
	var base := v.size()
	for j in NL + 1:
		var t := float(j) / NL
		var rx := lerpf(w0, w1, t) * 0.5
		var ry := lerpf(h0, h1, t) * 0.5
		for i in NS + 1:
			var a := TAU * i / NS
			s.v.append(org + b.z * (length * t) + b.x * (cos(a) * rx) + b.y * (sin(a) * ry))
			s.n.append((b.x * (cos(a) * ry) + b.y * (sin(a) * rx)).normalized())
			s.uv.append(Vector2(float(i) / NS, t))
			s.uv2.append(Vector2(length, sd))
			s.c.append(c)
	for j in NL:
		for i in NS:
			var a := base + j * (NS + 1) + i
			var d := a + NS + 1
			s.i.append_array(PackedInt32Array([a, d, a + 1, a + 1, d, d + 1]))
	var bb: Batch = s.box
	bb.grow(org, maxf(w0, h0) * 0.5)
	bb.grow(org + b.z * length, maxf(w1, h1) * 0.5)

static func _cone_mesh(s: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = s.v
	a[Mesh.ARRAY_NORMAL] = s.n
	a[Mesh.ARRAY_TEX_UV] = s.uv
	a[Mesh.ARRAY_TEX_UV2] = s.uv2
	a[Mesh.ARRAY_COLOR] = s.c
	a[Mesh.ARRAY_INDEX] = s.i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Two beams from the origin along +x and -x, one metre long (beacons; spun by the shader).
static func beam_mesh() -> ArrayMesh:
	if not _meshes.has("beam"):
		var s := Group.new().shaft
		_cone(s, Vector3.ZERO, Vector3.RIGHT, 1.0, 0.03, 0.24, 0.03, 0.24, Color.WHITE, 0.3)
		_cone(s, Vector3.ZERO, Vector3.LEFT, 1.0, 0.03, 0.24, 0.03, 0.24, Color.WHITE, 0.7)
		_meshes["beam"] = _cone_mesh(s)
	return _meshes["beam"]

static func _light(g: Group, pos: Vector3, c: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.light_cull_mask = 1          # moving things only: the room's own light is baked (layer 2)
	g.nodes.append(l)
	return l

## ---------------------------------------------------------------- spawn
static func spawn(room_root: Node3D, sidecar: Dictionary, alarm := false) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Fx2"
	holder.set_script(load("res://scripts/art/fx/fx_room.gd"))
	var groups := {}
	for gname: String in GROUPS:
		groups[gname] = Group.new()
	var kinds := {}
	var zrec := {}       # zone -> {spr: [[group, index, colour]], par: [...], lights: [light]}
	var zshafts := {}    # "group|zone" -> shaft arrays (a zone's shafts are their own mesh)
	var mms := {}        # "group|sprites" / "group|particles" -> MultiMesh
	var rng := RandomNumberGenerator.new()
	var list = sidecar.get("fx", [])
	var idx := 0
	for fx in (list if list is Array else []):
		idx += 1
		if not (fx is Dictionary):
			continue
		var kind := String(fx.get("kind", ""))
		var w := String(fx.get("when", "always"))
		var g: Group = groups[w if groups.has(w) else "always"]
		var p := _v3(fx.get("pos"), Vector3.ZERO)
		var dir := _v3(fx.get("dir"), Vector3.FORWARD)
		if dir.length() < 0.0001:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		rng.seed = hash("%s %d %s" % [kind, idx, p])
		var known := true
		# an anchor on the room's switched circuit: remember what it adds
		var zv = fx.get("zone")
		var zi := int(zv) if (zv is float or zv is int) else -1
		var gkey: String = w if groups.has(w) else "always"
		var n_spr := g.sprites.xf.size()
		var n_par := g.parts.xf.size()
		var n_nod := g.nodes.size()
		var shaft_all: Dictionary = g.shaft
		if zi >= 0 and kind == "shaft":
			var sk := "%s|%d" % [gkey, zi]
			if not zshafts.has(sk):
				zshafts[sk] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "box": Batch.new()}
			g.shaft = zshafts[sk]
		match kind:
			"lamp":
				var l := _light(g, p, _col(fx, WARM), _f(fx, "energy", 1.0), _f(fx, "range", 8.0))
				if _f(fx, "flicker", 0.0) > 0.0:
					holder.flickers.append({"l": l, "e": l.light_energy, "f": _f(fx, "flicker", 0.0), "s": rng.randf() * 50.0})
			"halo":
				var c := deepen(_col(fx, WARM)) * _f(fx, "energy", 1.0)
				c.a = clampf(_f(fx, "cone", 0.0), 0.0, 1.0)
				var size := _f(fx, "size", 1.2)
				g.sprites.add(Transform3D(basis_z(dir) * size, p), c, Color(0, 0, 0, 0), size)
			"blink":
				var c := _col(fx, Color(1.0, 0.2, 0.1)) * _f(fx, "energy", 1.6)
				c.a = clampf(_f(fx, "cone", 0.0), 0.0, 1.0)
				var size := _f(fx, "size", 0.12)
				g.sprites.add(Transform3D(basis_z(dir) * size, p), c,
					Color(_f(fx, "phase", rng.randf()), maxf(_f(fx, "period", 1.0), 0.05), clampf(_f(fx, "duty", 0.5), 0.02, 0.98), 1.0), size)
			"shaft":
				var w0 := _f(fx, "w0", 1.0)
				var w1 := _f(fx, "w1", 2.0)
				var c := _col(fx, Color(0.6, 0.75, 1.0)) * _f(fx, "strength", 0.12)
				_cone(g.shaft, p, dir, _f(fx, "length", 6.0), w0, w1, _f(fx, "h0", w0), _f(fx, "h1", w1), c, rng.randf())
			"dust":
				var size := _v3(fx.get("size"), Vector3(3, 3, 3))
				var c := _col(fx, Color(1.0, 0.9, 0.75)) * _f(fx, "energy", 1.0)
				var drift := _v3(fx.get("drift"), Vector3(0, -0.01, 0))
				for i in clampi(int(_f(fx, "count", 40.0)), 1, 60):
					var o := p + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * size
					var v := drift + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.05
					g.parts.add(Transform3D(Basis(v, Vector3.ZERO, Vector3.ZERO), o), c,
						Color(rng.randf(), rng.randf_range(6.0, 12.0), 0.0, _mode(0, _f(fx, "scale", 1.0))), 1.0)
			"steam":
				var length := _f(fx, "length", 1.5)
				var c := _col(fx, Color(0.8, 0.85, 0.9))
				c.a = _f(fx, "opacity", 0.3)
				var n := clampi(int(_f(fx, "count", 14.0)), 1, 40)
				var life := clampf(0.8 + 0.5 * length, 0.8, 2.6)
				for i in n:
					g.parts.add(Transform3D(Basis(dir * length, Vector3(0, 0.35, 0), Vector3.ZERO), p), c,
						Color((i + rng.randf() * 0.6) / n, life, maxf(_f(fx, "period", 0.0), 0.0), _mode(1, _f(fx, "scale", 1.0))), length + 1.0)
			"sparks":
				var period := maxf(_f(fx, "period", 4.0), 1.2)
				var c := _col(fx, Color(1.0, 0.62, 0.22))
				var sd := rng.randf()
				var life := minf(0.75, 0.5 * period - 0.2)
				for i in clampi(int(_f(fx, "count", 18.0)), 2, 40):
					g.parts.add(Transform3D(Basis(dir * _f(fx, "speed", 2.2), Vector3(0, -7.0, 0), Vector3.ZERO), p), c,
						Color(sd, life, period, _mode(2, _f(fx, "scale", 1.0))), 3.0)
				g.sprites.add(Transform3D(Basis.IDENTITY * 1.0, p), c * 1.5 * Color(1, 1, 1, 0), Color(sd, period, 0.0, 4.0), 1.0)
				if _b(fx, "light"):
					holder.flashes.append({"l": _light(g, p, c, 0.0, 5.0), "s": sd, "p": period, "e": _f(fx, "energy", 2.5)})
			"drip":
				var fall := maxf(_f(fx, "fall", 2.5), 0.05)
				var period := maxf(_f(fx, "period", 3.5), 2.0 + sqrt(fall / 4.9) * 1.5)
				var c := _col(fx, Color(0.55, 0.75, 1.0))
				var sd := rng.randf()
				for mode in [3, 4]:
					g.parts.add(Transform3D(Basis(Vector3.DOWN * fall, Vector3.ZERO, Vector3.UP), p), c * (1.0 if mode == 3 else 0.6),
						Color(sd, 1.0, period, _mode(mode, _f(fx, "scale", 1.0))), fall + 0.5)
			"fire":
				var size := _f(fx, "size", 1.0)
				var e := _f(fx, "energy", 1.0)
				# [x offset, width, height, depth toward the eye, energy]: a core and four tongues
				var sheets := [[0.0, 1.0, 1.45, 0.0, 0.5], [0.05, 0.7, 1.9, 0.05, 0.42], [-0.3, 0.55, 1.05, 0.08, 0.4], [0.32, 0.5, 0.85, 0.1, 0.4], [-0.08, 0.45, 1.2, 0.12, 0.36]]
				for s in sheets:
					g.fires.add(Transform3D(Basis(Vector3.RIGHT * size * s[1], Vector3.UP * size * s[2], Vector3.BACK), p + Vector3(s[0] * size, 0, s[0] * size * 0.6)),
						Color(e * s[4], e * s[4], e * s[4]), Color(rng.randf(), s[3] * size, 0.0, 0.0), size * 2.0)
				for i in 8:
					g.parts.add(Transform3D(Basis(Vector3.UP * (0.9 + 0.5 * size), Vector3.ZERO, Vector3.RIGHT * 0.22 * size), p + Vector3.UP * 0.25 * size), Color(1, 1, 1),
						Color(rng.randf(), rng.randf_range(1.2, 2.2), 0.0, _mode(5, 1.0)), 3.0 * size + 1.0)
				g.sprites.add(Transform3D(Basis.IDENTITY * (size * 3.2), p + Vector3.UP * 0.5 * size), Color(1.0, 0.42, 0.12, 0.0) * 0.5 * e * Color(1, 1, 1, 0),
					Color(rng.randf(), 0.0, 0.0, 3.0), size * 3.2)
				if _b(fx, "light"):
					var l := _light(g, p + Vector3.UP * 0.6 * size, Color(1.0, 0.5, 0.18), 2.2 * e, 5.0 + 3.0 * size)
					holder.flickers.append({"l": l, "e": l.light_energy, "f": 0.45, "s": rng.randf() * 50.0})
			"smoke":
				var size := _f(fx, "size", 1.0)
				var c := _col(fx, Color(0.035, 0.035, 0.04))
				c.a = _f(fx, "opacity", 0.5)
				var n := clampi(int(_f(fx, "count", 10.0)), 1, 30)
				for i in n:
					g.parts.add(Transform3D(Basis(Vector3.UP * _f(fx, "rise", 0.7), _v3(fx.get("drift"), Vector3.ZERO), Vector3.RIGHT * 0.25 * size), p), c,
						Color((i + rng.randf() * 0.6) / n, 5.0, clampf(_f(fx, "glow", 0.0), 0.0, 1.0), _mode(6, 1.0)), 5.0 + size * 2.0)
			"beacon":
				var c := _col(fx, Color(1.0, 0.16, 0.05))
				var period := maxf(_f(fx, "period", 1.6), 0.2)
				var ph := _f(fx, "phase", rng.randf())
				var length := _f(fx, "length", 4.0)
				var by := basis_y(dir)
				var cb := c * _f(fx, "strength", 0.12)
				cb.a = 1.0
				g.beams.add(Transform3D(by * length, p), cb, Color(ph, period, 0.0, 0.0), length)
				var size := _f(fx, "size", 0.9)
				g.sprites.add(Transform3D(by * size, p), Color(c.r, c.g, c.b, 0.0), Color(ph, period, 0.0, 2.0), size)
				if _b(fx, "light"):
					holder.beacons.append({"l": _light(g, p, c, 0.0, _f(fx, "range", 9.0)), "ph": ph, "p": period, "e": _f(fx, "energy", 2.0)})
			"fan":
				var r := _f(fx, "radius", 0.4)
				g.fans.add(Transform3D(basis_z(dir, _v3(fx.get("up"), Vector3.UP)) * (r * 2.0), p), _col(fx, Color(1, 1, 1)),
					Color(_f(fx, "rpm", 120.0), rng.randf(), 0.0, 0.0), r * 1.5)
			"screen":
				var sw := _f(fx, "w", 0.5)
				var sh := _f(fx, "h", 0.35)
				var sk := {"text": 0.0, "bars": 1.0, "wave": 2.0}
				var b := basis_z(dir, _v3(fx.get("up"), Vector3.UP))
				g.screens.add(Transform3D(Basis(b.x * sw, b.y * sh, b.z), p), _col(fx, Color(1.0, 0.62, 0.22)),
					Color(rng.randf(), sk.get(String(fx.get("mode", fx.get("style", "text"))), 0.0), 1.0 if alarm else 0.0, sw / maxf(sh, 0.01)), maxf(sw, sh))
			"airfield":
				var aw := _f(fx, "w", 10.0)
				var ah := _f(fx, "h", 8.0)
				var m: ShaderMaterial = mat("airfield").duplicate()
				m.set_shader_parameter("size", Vector2(aw, ah))
				m.set_shader_parameter("span", _f(fx, "arch_span", aw))
				m.set_shader_parameter("spring", _f(fx, "arch_spring", ah * 0.5))
				m.set_shader_parameter("rise", _f(fx, "arch_rise", ah * 0.5))
				m.set_shader_parameter("color", _col(fx, Color(0.45, 0.75, 1.0)))
				m.set_shader_parameter("strength", _f(fx, "strength", 1.0))
				m.set_shader_parameter("cell", _f(fx, "cell", 0.16))
				var mi := MeshInstance3D.new()
				mi.name = "airfield"
				mi.mesh = quad()
				mi.material_override = m
				var b := basis_z(dir, _v3(fx.get("up"), Vector3.UP))
				mi.transform = Transform3D(Basis(b.x * aw, b.y * ah, b.z), p)
				_geo(mi, AABB(Vector3(-0.5, -0.5, -0.05), Vector3(1, 1, 0.1)))
				mi.visibility_range_end = FAR * 2.0 + maxf(aw, ah)
				g.nodes.append(mi)
				holder.clocked.append(m)
			_:
				known = false
		g.shaft = shaft_all
		if zi >= 0:
			if not zrec.has(zi):
				zrec[zi] = {"spr": [], "par": [], "lights": []}
			for k in range(n_spr, g.sprites.xf.size()):
				zrec[zi].spr.append([gkey, k, g.sprites.col[k]])
			for k in range(n_par, g.parts.xf.size()):
				zrec[zi].par.append([gkey, k, g.parts.col[k]])
			for k in range(n_nod, g.nodes.size()):
				if g.nodes[k] is Light3D:
					zrec[zi].lights.append(g.nodes[k])
		if known:
			kinds[kind] = int(kinds.get(kind, 0)) + 1
	# ---- commit: at most one node per effect type and group
	for gname: String in GROUPS:
		var g: Group = groups[gname]
		var gn := Node3D.new()
		gn.name = gname
		holder.add_child(gn)
		holder.group_nodes[gname] = gn
		if not g.shaft.v.is_empty():
			var mi := MeshInstance3D.new()
			mi.name = "shafts"
			mi.mesh = _cone_mesh(g.shaft)
			mi.material_override = mat("shaft")
			var sb: Batch = g.shaft.box
			_geo(mi, sb.box)
			gn.add_child(mi)
		_commit(g.beams, beam_mesh(), "shaft", gn, "beacons")
		_commit(g.fans, quad(), "fan", gn, "fans")
		var scr := _commit(g.screens, quad(), "screen", gn, "screens")
		if scr:
			holder.screens.append({"mm": scr.multimesh, "cus": g.screens.cus})
		_commit(g.fires, quad(true), "fire", gn, "fires")
		var pmi := _commit(g.parts, quad(), "particle", gn, "particles")
		var smi := _commit(g.sprites, quad(), "sprite", gn, "sprites")
		if pmi:
			mms[gname + "|particles"] = pmi.multimesh
		if smi:
			mms[gname + "|sprites"] = smi.multimesh
		for n in g.nodes:
			gn.add_child(n)
	# ---- the switched circuit: what each zone dims
	for zi: int in zrec:
		var z := {"inst": [], "lights": [], "nodes": []}
		for e: Array in zrec[zi].spr:
			z.inst.append([mms[e[0] + "|sprites"], e[1], e[2]])
		for e: Array in zrec[zi].par:
			z.inst.append([mms[e[0] + "|particles"], e[1], e[2]])
		for l: Light3D in zrec[zi].lights:
			var fl = null
			for d: Dictionary in holder.flickers:
				if d.l == l:
					fl = d
			z.lights.append({"l": l, "e": l.light_energy, "d": fl})
		holder.zones[zi] = z
	for sk: String in zshafts:
		var zi := int(sk.get_slice("|", 1))
		var mi := MeshInstance3D.new()
		mi.name = "shafts_zone%d" % zi
		mi.mesh = _cone_mesh(zshafts[sk])
		mi.material_override = mat("shaft")
		var sb: Batch = zshafts[sk].box
		_geo(mi, sb.box)
		holder.group_nodes[sk.get_slice("|", 0)].add_child(mi)
		if not holder.zones.has(zi):
			holder.zones[zi] = {"inst": [], "lights": [], "nodes": []}
		holder.zones[zi].nodes.append(mi)
	holder.kinds = kinds
	room_root.add_child(holder)
	set_alarm(holder, alarm)
	return holder

## Show the "alarm" or the "normal" anchors of a room, and turn its screens to the alert page.
static func set_alarm(holder: Node3D, on: bool) -> void:
	if holder == null or not ("group_nodes" in holder):
		return
	holder.alarm = on
	holder.group_nodes["alarm"].visible = on
	holder.group_nodes["normal"].visible = not on
	for s: Dictionary in holder.screens:
		var mm: MultiMesh = s.mm
		for i in mm.instance_count:
			var c: Color = s.cus[i]
			c.b = 1.0 if on else 0.0
			mm.set_instance_custom_data(i, c)

## Level (0 .. 1) of zone i of the room's switched circuit, for the anchors tied
## to it ("zone": i); i = -1 sets every zone.
static func set_zone(holder: Node3D, i: int, level: float) -> void:
	if holder == null or not ("zones" in holder):
		return
	level = clampf(level, 0.0, 1.0)
	for zi: int in holder.zones:
		if i >= 0 and zi != i:
			continue
		var z: Dictionary = holder.zones[zi]
		for e: Array in z.inst:
			var c: Color = e[2]
			(e[0] as MultiMesh).set_instance_color(e[1], Color(c.r * level, c.g * level, c.b * level, c.a))
		for d: Dictionary in z.lights:
			if d.d != null:
				d.d.e = d.e * level
			else:
				(d.l as Light3D).light_energy = d.e * level
		for n: Node3D in z.nodes:
			n.visible = level > 0.3

## What this room's effects cost: draw calls (visible groups), particle and sprite quads, lights.
static func stats(holder: Node3D) -> Dictionary:
	var d := {"draw_calls": 0, "particles": 0, "sprites": 0, "lights": 0, "kinds": {}}
	if holder == null or not ("group_nodes" in holder):
		return d
	d.kinds = holder.kinds
	for gn: Node3D in holder.group_nodes.values():
		if not gn.visible:
			continue
		for n in gn.get_children():
			if n is MultiMeshInstance3D:
				d.draw_calls += 1
				if String(n.name) in ["particles", "fires"]:
					d.particles += n.multimesh.instance_count
				elif String(n.name) == "sprites":
					d.sprites += n.multimesh.instance_count
			elif n is MeshInstance3D:
				d.draw_calls += 1
			elif n is Light3D:
				d.lights += 1
	return d

## Draw one speck of every effect material in use, as a child of the camera, so their
## shaders compile now and not when the effect first comes into view.
static func prewarm(cam: Node3D) -> void:
	if cam == null or not cam.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "Fx2Prewarm"
	cam.add_child(root)
	root.position = Vector3(0, 0, -0.4)
	for kind: String in _mats:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = beam_mesh() if kind == "shaft" else quad(kind == "fire")
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.IDENTITY * 0.0005, Vector3.ZERO))
		mm.set_instance_color(0, Color(0, 0, 0, 0))
		mm.set_instance_custom_data(0, Color(0.5, 1.0, 1.0, 0.25))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mats[kind]
		mi.layers = 1 << (LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		if kind in ["shaft", "airfield"]:           # these also draw as plain meshes
			var pi := MeshInstance3D.new()
			pi.mesh = mm.mesh
			pi.material_override = _mats[kind]
			pi.scale = Vector3.ONE * 0.0005
			pi.layers = mi.layers
			pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(pi)
	cam.get_tree().create_timer(0.4).timeout.connect(root.queue_free)
