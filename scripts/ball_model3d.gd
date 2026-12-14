class_name BallModel
extends Node3D
## The morph ball (an original design): six bronze armour panels on a cube-
## sphere, each with a raised centre plate, over a glowing energy core that
## shows through the seams. Gold studs where three seams meet. The panels
## breathe outward with speed and pop on a bomb; the core pulses.
## Draw calls: 6 panels + studs + core.

var r := 0.4
var shell: Node3D           # rolls with movement
var core_mat: StandardMaterial3D
var light: OmniLight3D
var mats: Array[Material] = []
var panels: Array[Node3D] = []
var _spread := 0.0
var _pop := 0.0
var _t := 0.0

const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]

func _init(radius: float) -> void:
	r = radius

func _ready() -> void:
	var armor := Looks.tex_mat("armor", Color(0.78, 0.44, 0.2))
	armor.metallic = 0.75
	armor.roughness = 0.3
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.95, 0.78, 0.4)
	trim.metallic = 0.95
	trim.roughness = 0.2
	core_mat = Util.glow(Color(1.0, 0.6, 0.25), 2.0)
	mats = [armor, trim, core_mat]
	shell = Node3D.new()
	add_child(shell)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r * 0.8
	sm.height = r * 1.6
	sm.radial_segments = 16
	sm.rings = 8
	core.mesh = sm
	core.material_override = core_mat
	shell.add_child(core)
	for ax: Vector3 in AXES:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_panel(st, ax, r * 0.955, r * 0.82, 0.085, 10)
		st.generate_tangents()
		var pm := st.commit()
		pm.surface_set_material(0, armor)
		# Glowing ring set into the raised centre plate.
		var gs := SurfaceTool.new()
		gs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var R := r * 0.955 * 1.035 + 0.002
		var ring: Array = []
		for rho in [0.2, 0.15]:
			ring.append(Vector2(rho * r, sqrt(R * R - rho * r * rho * r)))
		MeshGen.lathe(gs, Transform3D(Basis.looking_at(-ax, Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT), Vector3.ZERO), ring, 20)
		gs.commit(pm)
		pm.surface_set_material(1, core_mat)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var pivot := Node3D.new()
		shell.add_child(pivot)
		pivot.add_child(mi)
		pivot.set_meta("axis", ax)
		panels.append(pivot)
	# Corner studs: small gold domes where three seams meet.
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var d := Vector3(sx, sy, sz).normalized()
				var b := Basis.looking_at(-d, d.cross(Vector3.RIGHT).normalized() if absf(d.x) < 0.9 else Vector3.UP)
				# Lathe runs along local Z; looking_at(-d) points local -Z at -d, so +Z is outward.
				MeshGen.lathe(st2, Transform3D(b, d * r * 0.86), [Vector2(0.075, 0.0), Vector2(0.075, 0.085), Vector2(0.05, 0.12), Vector2(0.0, 0.13)].map(func(v): return v * r), 10)
	var studs := MeshInstance3D.new()
	studs.mesh = st2.commit()
	studs.material_override = trim
	shell.add_child(studs)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.4)
	light.light_energy = 0.6
	light.omni_range = 3.0
	add_child(light)

func set_color(c: Color) -> void:
	core_mat.albedo_color = c
	core_mat.emission = c
	light.light_color = c.lerp(Color.WHITE, 0.3)

func roll(axis: Vector3, angle: float) -> void:
	shell.global_rotate(axis, angle)

## speed01: 0..1 rolling speed. Call every physics frame while morphed.
func tick(delta: float, speed01: float) -> void:
	_t += delta
	_pop = move_toward(_pop, 0.0, delta * 3.0)
	_spread = lerpf(_spread, 0.004 + 0.014 * speed01 + 0.05 * _pop, minf(1.0, delta * 10.0))
	for p in panels:
		p.position = (p.get_meta("axis") as Vector3) * _spread
	core_mat.emission_energy_multiplier = 1.6 + 0.6 * sin(_t * 3.5) + 1.2 * speed01 + 4.0 * _pop
	light.light_energy = 0.5 + 0.3 * speed01 + 1.5 * _pop

## A bomb was laid / a boost fired.
func pop(amount := 1.0) -> void:
	_pop = maxf(_pop, amount)

## One cube-sphere panel with a raised centre plate (smoothstep step), inner
## face and seam walls. Normals from the surface itself (finite differences).
static func _panel(st: SurfaceTool, axis: Vector3, r_out: float, r_in: float, gap: float, grid: int) -> void:
	var u := Vector3(axis.y, axis.z, axis.x)
	var v := axis.cross(u)
	var lim := 1.0 - gap
	var S := func(a: float, b: float, rr: float, raised: bool) -> Vector3:
		var h := 0.0
		if raised:
			var m := maxf(absf(a), absf(b)) / lim
			h = rr * 0.035 * clampf((0.72 - m) / 0.12, 0.0, 1.0)
		return (axis + u * a + v * b).normalized() * (rr + h)
	var N := func(a: float, b: float) -> Vector3:
		var e := 0.004
		var da: Vector3 = S.call(a + e, b, r_out, true) - S.call(a - e, b, r_out, true)
		var db: Vector3 = S.call(a, b + e, r_out, true) - S.call(a, b - e, r_out, true)
		var n := da.cross(db).normalized()
		return n if n.dot(axis + u * a + v * b) > 0.0 else -n
	var g := func(i: int) -> float: return -lim + 2.0 * lim * i / grid
	for i in grid:
		for j in grid:
			var A := [g.call(i), g.call(i + 1), g.call(i + 1), g.call(i)]
			var B := [g.call(j), g.call(j), g.call(j + 1), g.call(j + 1)]
			var o: Array = []
			var ns: Array = []
			var inn: Array = []
			var uv: Array = []
			for k in 4:
				o.append(S.call(A[k], B[k], r_out, true))
				ns.append(N.call(A[k], B[k]))
				inn.append(S.call(A[k], B[k], r_in, false))
				uv.append(Vector2(A[k], B[k]) * 0.5 + Vector2(0.5, 0.5))
			MeshGen.quad(st, o[0], o[1], o[2], o[3], (o[0] + o[2]).normalized(), uv, ns)
			MeshGen.quad(st, inn[0], inn[1], inn[2], inn[3], -(inn[0] + inn[2]).normalized())
	for k in grid:
		for e in [[k, 0, k + 1, 0], [grid, k, grid, k + 1], [k + 1, grid, k, grid], [0, k + 1, 0, k]]:
			var ao: Vector3 = S.call(g.call(e[0]), g.call(e[1]), r_out, false)
			var bo: Vector3 = S.call(g.call(e[2]), g.call(e[3]), r_out, false)
			var ai: Vector3 = S.call(g.call(e[0]), g.call(e[1]), r_in, false)
			var bi: Vector3 = S.call(g.call(e[2]), g.call(e[3]), r_in, false)
			var mid := (ao + bo) / 2.0
			MeshGen.quad(st, ao, bo, bi, ai, (mid - axis * mid.dot(axis)).normalized())
