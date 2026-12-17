extends Node3D
## The hunter's gunship (assets/art2/props/gunship.glb, built by tools/art2/props/gunship.py).
## Attached to the prop root by Art2.load_prop("gunship").
##   ramp    0 closed .. 1 open (default 1: parked on the pad with the ramp down)
##   gear    0 retracted .. 1 down
##   thrust  0..1, read every frame from the parent's meta "thrust" (this node's own
##           meta "thrust" wins if set): engine throat glow + additive exhaust plumes.
## Idle: throats dark with a slow ember, fin-tip lights and beacon blink.
## No allocations per frame: everything is found and built once in _ready.

@export var ramp := 1.0
var gear := 1.0

const THRUST := &"thrust"
const P_ENERGY := &"energy"
const P_COLOR := &"color"
const P_POWER := &"power"
const EMBER := Color(1.0, 0.3, 0.1)
const HOT := Color(0.55, 0.93, 1.0)

# Defaults; replaced from gunship.json in _ready so the model stays the one source of truth.
var _open_angle := deg_to_rad(83.9)
var _hinge := Vector3(0.0, 0.8, 3.85)
var _stay_pivot := Vector3(0.0, 1.25, 3.98)
var _stay_len := 1.21
var _anchor := Vector2(1.0251, 0.4244)     # stay anchor on the ramp, (y, z) from the hinge, closed pose
var _mat_engine := "glow_ff5a22_0.12"
var _mat_nav_a := "glow_4fe3ff_3.0"
var _mat_nav_b := "glow_ffe2b8_3.0"

var _ramp_node: Node3D
var _gear_node: Node3D
var _stays: Node3D
var _eng: ShaderMaterial
var _nav_a: ShaderMaterial
var _nav_b: ShaderMaterial
var _plume_mat: ShaderMaterial
var _plumes: Array[MeshInstance3D] = []
var _t := 0.0
var _th := 0.0
var _ramp_set := -1.0
var _gear_set := -1.0

const PLUME_SHADER := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.55, 0.93, 1.0, 1.0);
uniform float power = 0.0;
void fragment() {
	float along = UV.y;                         // 0 at the throat, 1 at the tip
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float body = pow(face, 1.6) * pow(1.0 - along, 1.7);
	float shimmer = 0.86 + 0.14 * sin(TIME * 43.0 - along * 21.0) * sin(TIME * 17.0 + UV.x * 12.566);
	float rings = 1.0 + 0.5 * COLOR.g * pow(max(sin(along * 26.0 - TIME * 30.0), 0.0), 6.0) * (1.0 - along);
	vec3 c = mix(color.rgb, vec3(1.0), COLOR.r * 0.75 * (1.0 - along));
	ALBEDO = c * body * shimmer * rings * power * (0.55 + 1.3 * COLOR.r);
}
"

func _ready() -> void:
	var side := Art2.sidecar("gunship", "props")
	var engines: Array = []
	if side.has("ramp"):
		var r: Dictionary = side["ramp"]
		_open_angle = deg_to_rad(float(r["open_deg"]))
		_hinge = Vector3(r["hinge"][0], r["hinge"][1], r["hinge"][2])
	if side.has("stays"):
		var s: Dictionary = side["stays"]
		_stay_pivot = Vector3(s["pivot"][0], s["pivot"][1], s["pivot"][2])
		_stay_len = float(s["length"])
		var al := float(s["ramp_anchor"][0])
		var ad := float(s["ramp_anchor"][1])
		# closed pose: along the ramp (0, cos30, sin30), inward (0, sin30, -cos30)
		_anchor = Vector2(al * 0.8660254 + ad * 0.5, al * 0.5 - ad * 0.8660254)
	if side.has("materials"):
		var m: Dictionary = side["materials"]
		_mat_engine = m.get("engine", _mat_engine)
		_mat_nav_a = m.get("nav_a", _mat_nav_a)
		_mat_nav_b = m.get("nav_b", _mat_nav_b)
	for f: Dictionary in side.get("fx", []):
		if f.get("kind", "") == "engine":
			engines.append(f)
	_ramp_node = find_child("Ramp", true, false) as Node3D
	_gear_node = find_child("Gear", true, false) as Node3D
	_stays = find_child("Stays", true, false) as Node3D
	# This ship's own copies of the animated glow materials (Art2 shares one per name).
	var hull := find_child("Hull", true, false) as MeshInstance3D
	if hull:
		for i in hull.mesh.get_surface_count():
			var src := hull.mesh.surface_get_material(i)
			var nm: String = src.resource_name if src else ""
			var ov := hull.get_surface_override_material(i) as ShaderMaterial
			if ov == null:
				continue
			if nm == _mat_engine:
				_eng = ov.duplicate()
				_eng.set_shader_parameter(&"rim", 0.1)
				hull.set_surface_override_material(i, _eng)
			elif nm == _mat_nav_a:
				_nav_a = ov.duplicate()
				hull.set_surface_override_material(i, _nav_a)
			elif nm == _mat_nav_b:
				_nav_b = ov.duplicate()
				hull.set_surface_override_material(i, _nav_b)
	# Exhaust plumes: one shared cone mesh, additive, hidden while idle.
	var sh := Shader.new()
	sh.code = PLUME_SHADER
	_plume_mat = ShaderMaterial.new()
	_plume_mat.shader = sh
	_plume_mat.render_priority = 2
	var mesh := _plume_mesh()
	for f: Dictionary in engines:
		var mi := MeshInstance3D.new()
		mi.name = "Plume"
		mi.mesh = mesh
		mi.material_override = _plume_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var t: Array = f.get("throat", f["pos"])
		mi.position = Vector3(t[0], t[1], float(t[2]) + 0.05)
		mi.visible = false
		add_child(mi)
		_plumes.append(mi)
	for m: ShaderMaterial in [_eng, _nav_a, _nav_b, _plume_mat]:
		if m and not Art2.made.has(m):
			Art2.made.append(m)
	_pose()
	_process(0.0)

## Unit plume: an outer sheath and a hot core, both cones along +Z, length 1.
func _plume_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shell in 2:
		var r0 := 0.285 if shell == 0 else 0.17
		var r1 := 0.07 if shell == 0 else 0.015
		var z1 := 1.0 if shell == 0 else 0.6
		var col := Color(float(shell), 1.0 - float(shell), 0.0)
		var n := 12
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var d0 := Vector3(cos(a0), sin(a0), 0.0)
			var d1 := Vector3(cos(a1), sin(a1), 0.0)
			var quad := [[d0 * r0, d0, Vector2(float(i) / n, 0.0)], [d1 * r0, d1, Vector2(float(i + 1) / n, 0.0)],
				[d1 * r1 + Vector3(0, 0, z1), d1, Vector2(float(i + 1) / n, 1.0)], [d0 * r1 + Vector3(0, 0, z1), d0, Vector2(float(i) / n, 1.0)]]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal(quad[k][1])
				st.set_uv(quad[k][2])
				st.add_vertex(quad[k][0])
	return st.commit()

## Ramp, stays and gear follow `ramp` and `gear` (only touched when they change).
func _pose() -> void:
	var r := clampf(ramp, 0.0, 1.0)
	if not is_equal_approx(r, _ramp_set):
		_ramp_set = r
		var a := r * _open_angle
		if _ramp_node:
			_ramp_node.rotation.x = a
		if _stays:
			var c := cos(a)
			var s := sin(a)
			var dy := _hinge.y + _anchor.x * c - _anchor.y * s - _stay_pivot.y
			var dz := _hinge.z + _anchor.x * s + _anchor.y * c - _stay_pivot.z
			_stays.rotation.x = atan2(-dy, dz)
			_stays.scale.z = sqrt(dy * dy + dz * dz) / _stay_len
	var g := clampf(gear, 0.0, 1.0)
	if not is_equal_approx(g, _gear_set):
		_gear_set = g
		if _gear_node:
			_gear_node.visible = g > 0.02
			_gear_node.position.y = (1.0 - g) * 0.9
			_gear_node.scale.y = lerpf(0.35, 1.0, g)

func _process(delta: float) -> void:
	_t += delta
	_pose()
	var th := 0.0
	var p := get_parent()
	if p:
		th = float(p.get_meta(THRUST, 0.0))
	if has_meta(THRUST):
		th = float(get_meta(THRUST))
	_th = lerpf(_th, clampf(th, 0.0, 1.0), clampf(delta * 6.0, 0.0, 1.0)) if delta > 0.0 else clampf(th, 0.0, 1.0)
	if _eng:
		var ember := 0.11 + 0.035 * sin(_t * 1.3) + 0.02 * sin(_t * 3.7)
		var k := smoothstep(0.0, 0.3, _th)
		_eng.set_shader_parameter(P_COLOR, EMBER.lerp(HOT, k))
		_eng.set_shader_parameter(P_ENERGY, ember * (1.0 - k) + (1.2 + 5.5 * _th) * k)
	var on := _th > 0.01
	for mi in _plumes:
		if mi.visible != on:
			mi.visible = on
		if on:
			mi.scale = Vector3(0.9 + 0.2 * _th, 0.9 + 0.2 * _th, 0.5 + 3.4 * _th)
	if on:
		_plume_mat.set_shader_parameter(P_POWER, 0.5 + 2.2 * _th)
	if _nav_a:        # fin tips: a slow swell, once every 2.6 s
		_nav_a.set_shader_parameter(P_ENERGY, 0.12 + 3.4 * pow(maxf(sin(_t * TAU / 2.6), 0.0), 8.0))
	if _nav_b:        # beacon: a double flash every 3.4 s
		var f := fposmod(_t, 3.4)
		_nav_b.set_shader_parameter(P_ENERGY, 3.6 if (f < 0.07 or (f > 0.2 and f < 0.27)) else 0.06)
