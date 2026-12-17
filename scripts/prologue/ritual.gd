extends Node3D
## The ritual in the Furnace Sanctum (CLAUDE PROPOSAL on Tom's canon): the
## fire in the pit, and in it the One Who Answers, not yet physical: a
## towering horned shape of smoke and ember light that the fire is building.
## This node sits at PT sanctum_fire (the centre of the pit, at floor level),
## directly under the room root, and is named "Ritual". The story director
## drives it; every call is safe in any order and safe to repeat.
##
##   actors                      {"sere": Node, "cade": Node, "circle": [12 Nodes]} (the room fills it)
##   surge()                     the fire flares for a second or two (the Readers have fed it)
##   form(to, t)                 0 = only fire .. 1 = the shape fully formed; eased over t seconds
##   turn_to(world_pos)          its head, then the rest of it, turns slowly to look at a point
##   toll(strength := 1.0)       the bell answers: it stirs, light runs up the bronze, dust falls
##   blast_at(world_pos, done)   a lance of fire from the shape to the point (0.8 s), then done.call()
##   collapse_balcony()          the middle of the balcony breaks away (node "BalconyMid")
## Also readable: formed() -> float, head_pos() -> Vector3 (world), busy() -> bool.
##
## The shape: about 12.5 m from the floor to the crown of its head (horn tips
## 15 m, just under the bell's mouth at 16 m), standing in the pit, facing
## north (the Head Reader) until it is told to turn. Dark unshaded mass that
## is eaten away by rising smoke-noise with ember-lit edges; it fills in from
## the bottom up: trunk, shoulders, head, arms, horns last. Two eyes.

const SHADOWS := false           # a shadowed furnace light costs 350 draws a frame against 156 without (measured); the art pass bakes the shadows instead
const COAL_Y := -2.3             # the coal bed, below the floor (the pit is 3 m deep)
const TOP := 15.0                # horn tips above the floor when fully formed

var actors := {"sere": null, "cade": null, "circle": []}

var fire: CPUParticles3D
var licks: CPUParticles3D
var embers: CPUParticles3D
var smoke: CPUParticles3D
var shroud: CPUParticles3D
var furnace_light: OmniLight3D
var bell_light: OmniLight3D
var coal_mat: StandardMaterial3D
var shape: Node3D                # the One Who Answers
var head: Node3D
var body_mat: ShaderMaterial
var eyes: Array[MeshInstance3D] = []
var heart: MeshInstance3D

var _t := 0.0
var _form := 0.0
var _surge := 0.0
var _press := 0.0                # the bell's answer pushes the flames down for a moment
var _yaw := 0.0                  # where the shape wants to face (0 = north, -z)
var _head_pitch := 0.0
var _seen := 0.0                 # 1 once it has been turned on someone: the eyes burn
var _blasts := 0
var _form_tw: Tween
var _surge_tw: Tween
var _toll_tw: Tween
var _fire_v := 4.4

const BODY_SHADER := "
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float form = 0.0;
uniform float base_y = 0.0;
uniform float top = 15.0;
varying vec3 wp;
float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float h = clamp((wp.y - base_y) / top, 0.0, 1.0);
	vec3 q = wp * 0.55 + vec3(0.0, -TIME * 0.7, TIME * 0.06);
	float n = vnoise(q) * 0.62 + vnoise(q * 2.4 + 7.0) * 0.38;
	float t0 = COLOR.r + h * 0.2;
	float p = clamp((form - t0) / 0.28, 0.0, 1.0);
	float feet = 1.0 - smoothstep(0.02, 0.3, h);
	float thr = p * 1.22 - 0.1 - feet * 0.34 * p;
	if (n > thr) {
		discard;
	}
	float edge = smoothstep(thr - 0.14, thr, n);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	vec3 ember = vec3(1.0, 0.34, 0.05);
	vec3 col = vec3(0.010, 0.006, 0.005);
	col += ember * edge * 3.2;
	col += ember * rim * (0.16 + 0.5 * (1.0 - h)) * p;
	col += vec3(0.75, 0.13, 0.02) * exp(-h * 8.0) * (0.35 + 0.65 * n);
	ALBEDO = col;
}
"

func _ready() -> void:
	_build_fire()
	_build_shape()
	_apply(0.0)

# ---------------- public ----------------
## The fire flares (the Readers have fed it).
func surge() -> void:
	if _surge_tw and _surge_tw.is_valid():
		_surge_tw.kill()
	_surge_tw = create_tween()
	_surge_tw.tween_property(self, "_surge", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	_surge_tw.tween_property(self, "_surge", 0.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	Util.flash(self, global_position + Vector3(0, 1.5, 0), Color(1.0, 0.5, 0.15), 7.0, 0.7)
	embers.restart()
	for a in _circle():
		if a.get("flare_m") != null and a.flare_m != null:
			var tw := create_tween()
			tw.tween_property(a.flare_m, "emission_energy_multiplier", 6.0, 0.2)
			tw.tween_property(a.flare_m, "emission_energy_multiplier", 1.5, 1.4)

## 0 = only fire; about 0.4 = something is standing in it; 1 = fully formed.
func form(to: float, t: float) -> void:
	if _form_tw and _form_tw.is_valid():
		_form_tw.kill()
	to = clampf(to, 0.0, 1.0)
	if t <= 0.0:
		_form = to
		return
	_form_tw = create_tween()
	_form_tw.tween_property(self, "_form", to, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Its head and eyes turn slowly toward a point in the world (the hunter).
func turn_to(world_pos: Vector3) -> void:
	var d := world_pos - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	_yaw = atan2(-d.x, -d.z)
	var eye_y := global_position.y + 11.6
	_head_pitch = clampf(atan2(world_pos.y - eye_y, Vector2(d.x, d.z).length()), -0.5, 0.5)
	_seen = 1.0

## The bell answers. Purely visual: it stirs on its mount, a slow pulse of
## light runs up the bronze, dust comes down the shaft, the flames duck.
func toll(strength := 1.0) -> void:
	strength = clampf(strength, 0.1, 2.0)
	if _toll_tw and _toll_tw.is_valid():
		_toll_tw.kill()
	var bell := _sibling("Bell")
	_toll_tw = create_tween().set_parallel(true)
	_toll_tw.tween_property(self, "_press", strength, 0.25)
	_toll_tw.tween_property(self, "_press", 0.0, 2.6).set_delay(0.25).set_trans(Tween.TRANS_SINE)
	bell_light.light_energy = 0.0
	_toll_tw.tween_property(bell_light, "light_energy", 5.0 * strength, 0.5)
	_toll_tw.tween_property(bell_light, "light_energy", 0.0, 3.2).set_delay(0.5)
	_toll_tw.tween_property(bell_light, "position:y", 44.0, 3.4).from(17.0)
	if bell:
		var sway := 0.011 * strength
		var sw := create_tween()
		sw.tween_property(bell, "rotation", Vector3(sway, 0, sway * 0.35), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		sw.tween_property(bell, "rotation", Vector3(-sway * 0.7, 0, -sway * 0.2), 2.0).set_trans(Tween.TRANS_SINE)
		sw.tween_property(bell, "rotation", Vector3(sway * 0.35, 0, sway * 0.1), 1.9).set_trans(Tween.TRANS_SINE)
		sw.tween_property(bell, "rotation", Vector3.ZERO, 1.8).set_trans(Tween.TRANS_SINE)
		var m: ShaderMaterial = bell.get_meta("bronze") if bell.has_meta("bronze") else null
		if m:
			m.set_shader_parameter("gain", strength)
			_toll_tw.tween_method(func(v: float): m.set_shader_parameter("pulse", v), -0.08, 1.1, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_toll_tw.tween_method(func(v: float): m.set_shader_parameter("gain", v), strength, 0.0, 1.2).set_delay(2.6)
	_dust(strength)

## A lance of fire from the shape to a point in the world; about 0.8 s, then done.
func blast_at(world_pos: Vector3, done: Callable = Callable()) -> void:
	var from := head_pos()
	var root := Node3D.new()
	root.name = "Blast"
	root.top_level = true
	add_child(root)
	root.global_transform = Transform3D.IDENTITY
	var gather := BeamFX.sprite(root, Color(1.0, 0.62, 0.2, 1.0), 0.3, "sprite", true)
	gather.position = from
	var white := BeamFX.sprite(root, Color(1.0, 0.95, 0.8, 1.0), 0.15, "sprite", true)
	white.position = from
	var halo := BeamFX.sprite(root, Color(1.0, 0.4, 0.08, 0.9), 1.0, "beam", true)
	var core := BeamFX.sprite(root, Color(1.0, 0.9, 0.62, 1.0), 1.0, "beam", true)
	halo.visible = false
	core.visible = false
	var burst := BeamFX.sprite(root, Color(1.0, 0.7, 0.3, 1.0), 0.2, "sprite", true)
	burst.position = world_pos
	burst.visible = false
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.light_energy = 0.0
	l.omni_range = 16.0
	root.add_child(l)
	l.position = from
	_blasts += 1
	var lance := func(tip: Vector3, w: float) -> void:
		var d: Vector3 = tip - from
		var len := d.length()
		if len < 0.05:
			return
		var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		var xf := Transform3D(Basis.looking_at(d / len, up), (from + tip) / 2.0)
		halo.global_transform = xf.scaled_local(Vector3(w * 3.4, w * 3.4, len))
		core.global_transform = xf.scaled_local(Vector3(w, w, len))
	var tw := create_tween()
	# it draws breath
	tw.tween_method(func(v: float):
		gather.scale = Vector3.ONE * lerpf(0.4, 5.0, v)
		white.scale = Vector3.ONE * lerpf(0.2, 1.8, v)
		l.light_energy = 6.0 * v, 0.0, 1.0, 0.25)
	# the lance goes out
	tw.tween_callback(func():
		halo.visible = true
		core.visible = true
		Perf.note("ritual blast"))
	tw.tween_method(func(v: float):
		lance.call(from.lerp(world_pos, v), 0.9)
		l.position = from.lerp(world_pos, v), 0.0, 1.0, 0.09)
	tw.tween_callback(func():
		burst.visible = true
		Util.flash(self, world_pos, Color(1.0, 0.55, 0.18), 6.0, 0.6)
		BeamFX.impact(self, world_pos, Vector3.UP, Color(1.0, 0.5, 0.15), 2.4))
	# it holds
	tw.tween_method(func(v: float):
		lance.call(world_pos, 0.9 + 0.35 * sin(v * 40.0))
		burst.scale = Vector3.ONE * (3.0 + 2.0 * sin(v * 31.0))
		gather.scale = Vector3.ONE * (4.2 + 0.8 * sin(v * 23.0)), 0.0, 1.0, 0.34)
	# and goes out
	tw.tween_method(func(v: float):
		lance.call(world_pos, 0.9 * (1.0 - v))
		burst.scale = Vector3.ONE * 4.0 * (1.0 - v)
		gather.scale = Vector3.ONE * 4.2 * (1.0 - v)
		white.scale = Vector3.ONE * 1.8 * (1.0 - v)
		l.light_energy = 6.0 * (1.0 - v), 0.0, 1.0, 0.12)
	tw.tween_callback(func():
		_blasts -= 1
		root.queue_free()
		if done.is_valid():
			done.call())

## The middle of the balcony breaks away and falls into the quench spillway.
func collapse_balcony() -> void:
	var mid := _sibling("BalconyMid")
	if mid and mid.has_method("collapse"):
		mid.collapse()

func formed() -> float:
	return _form

func busy() -> bool:
	return _blasts > 0

## Where the lance leaves it (world): its mouth, or the top of the fire if it has no head yet.
func head_pos() -> Vector3:
	if _form < 0.35 or head == null:
		return global_position + Vector3(0, 2.5 + 6.0 * _form, 0)
	return head.global_transform * Vector3(0, 0.55, -1.15)

# ---------------- building ----------------
func _sibling(n: String) -> Node:
	var p := get_parent()
	return p.get_node_or_null(n) if p else null

func _circle() -> Array:
	var out := []
	var c = actors.get("circle", [])
	if c is Array:
		for a in c:
			if is_instance_valid(a):
				out.append(a)
	return out

func _build_fire() -> void:
	# The coal bed, 2.3 m down in the pit.
	var coals := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 4.75
	cm.bottom_radius = 4.75
	cm.height = 0.3
	cm.radial_segments = 24
	coals.mesh = cm
	coals.position.y = COAL_Y
	coal_mat = Util.glow(Color(1.0, 0.33, 0.06), 2.6)
	coals.material_override = coal_mat
	add_child(coals)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dark := Util.mat(Color(0.05, 0.03, 0.025), 0.0, false)
	for i in 16:                                               # clinker: dark crusts on the bed
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.6, 4.2)
		var c := Util.part(self, Vector3(cos(a) * r, COAL_Y + 0.17, sin(a) * r), Vector3(rng.randf_range(0.5, 1.3), 0.08, rng.randf_range(0.4, 1.0)), dark)
		c.rotation.y = rng.randf() * TAU
	var pts := PackedVector3Array()
	var mid := PackedVector3Array()
	for i in 28:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 4.0
		pts.append(Vector3(cos(a) * r, COAL_Y + 0.2, sin(a) * r))
		if i < 10:
			mid.append(Vector3(cos(a) * r * 0.45, COAL_Y + 0.4, sin(a) * r * 0.45))
	fire = BeamFX.emitter(self, Vector3.ZERO, pts, "spark", 90, 1.5, Vector3(0, _fire_v, 0), Vector2(1.7, 3.2),
		PackedColorArray([Color(1.0, 0.86, 0.5, 0.0), Color(1.0, 0.6, 0.18, 0.4), Color(0.9, 0.26, 0.05, 0.24), Color(0.4, 0.05, 0.02, 0.0)]))
	fire.mesh = _tall(1.0, 1.9)
	licks = BeamFX.emitter(self, Vector3.ZERO, mid, "spark", 40, 1.9, Vector3(0, 5.0, 0), Vector2(1.0, 2.0),
		PackedColorArray([Color(1.0, 0.9, 0.6, 0.0), Color(1.0, 0.66, 0.24, 0.5), Color(1.0, 0.3, 0.06, 0.3), Color(0.4, 0.05, 0.02, 0.0)]))
	licks.mesh = _tall(0.8, 2.8)
	embers = BeamFX.emitter(self, Vector3.ZERO, pts, "spark", 70, 4.0, Vector3(0, 4.6, 0), Vector2(0.07, 0.16),
		PackedColorArray([Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.5, 0.15, 1.0), Color(0.8, 0.15, 0.04, 0.0)]))
	embers.spread = 20.0
	smoke = BeamFX.emitter(self, Vector3(0, 2.5, 0), PackedVector3Array([Vector3(-1.4, 0, 0), Vector3(1.4, 0, 0.6), Vector3(0, 0, 1.4), Vector3(0.3, 0, -1.4), Vector3.ZERO]), "smoke", 34, 7.0, Vector3(0, 2.5, 0), Vector2(3.0, 6.5),
		PackedColorArray([Color(0.06, 0.035, 0.03, 0.0), Color(0.05, 0.035, 0.03, 0.5), Color(0.04, 0.04, 0.04, 0.0)]))
	furnace_light = Util.light(self, Vector3(0, 2.2, 0), Color(1.0, 0.46, 0.14), 6.0, 38.0)
	furnace_light.shadow_enabled = SHADOWS
	furnace_light.omni_attenuation = 0.8
	# The light that runs up the bell when it answers (off until then).
	bell_light = Util.light(self, Vector3(0, 17.0, 0), Color(1.0, 0.62, 0.25), 0.0, 20.0)

func _build_shape() -> void:
	shape = Node3D.new()
	shape.name = "TheOneWhoAnswers"
	add_child(shape)
	var sh := Shader.new()
	sh.code = BODY_SHADER
	body_mat = ShaderMaterial.new()
	body_mat.shader = sh
	body_mat.set_shader_parameter("top", TOP)
	var up := Basis(Vector3.RIGHT, -PI / 2)
	# ---- the body: trunk rising out of the pit, chest, shoulders, arms ----
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0.0, 0, 0))
	MeshGen.lathe(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.66)) * up, Vector3.ZERO), [Vector2(3.0, COAL_Y), Vector2(2.3, -0.6), Vector2(1.8, 1.6), Vector2(1.55, 3.8), Vector2(1.7, 5.6),
		Vector2(2.3, 7.2), Vector2(3.0, 8.6), Vector2(3.15, 9.5), Vector2(2.6, 10.3), Vector2(1.5, 10.9), Vector2(0.9, 11.3), Vector2(0.0, 11.4)], 14)
	for sx: float in [-1.0, 1.0]:
		st.set_color(Color(0.1, 0, 0))                       # shoulders: hunched, higher than the neck
		MeshGen.lathe(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 0.8)) * up, Vector3(sx * 3.3, 9.7, 0.1)), [Vector2(0.0, -1.5), Vector2(1.1, -1.1), Vector2(1.6, 0.0), Vector2(1.25, 0.95), Vector2(0.0, 1.45)], 10)
		st.set_color(Color(0.26, 0, 0))                      # upper arm
		var sho := Vector3(sx * 3.9, 9.3, 0.0)
		var elb := Vector3(sx * 5.0, 5.4, 0.5)
		var wri := Vector3(sx * 4.5, 1.9, -1.3)
		_limb(st, sho, elb, 1.05, 0.72)
		st.set_color(Color(0.32, 0, 0))                      # forearm
		_limb(st, elb, wri, 0.78, 0.5)
		st.set_color(Color(0.4, 0, 0))                       # the hand: three long claws reaching down at the circle
		for f in 3:
			var tip := wri + Vector3(sx * (0.5 - 0.55 * f), -2.3 + 0.25 * absf(f - 1.0), -0.9 - 0.25 * f)
			_limb(st, wri, tip, 0.3, 0.03)
	st.set_color(Color(0.05, 0, 0))                          # the spine: a ridge of spikes down the back
	for i in 6:
		var y := 4.6 + 1.05 * i
		_limb(st, Vector3(0, y, 0.9 + 0.12 * i), Vector3(0, y + 0.9, 2.1 + 0.16 * i), 0.42, 0.03)
	st.generate_tangents()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = st.commit()
	body.material_override = body_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.add_child(body)
	# ---- the head: low between the shoulders, long skull, two great horns ----
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 10.6, -0.55)
	shape.add_child(head)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0.16, 0, 0))
	MeshGen.lathe(st, Transform3D(Basis.from_scale(Vector3(0.84, 1.0, 1.2)) * up, Vector3(0, 0, -0.1)), [Vector2(0.0, -0.2), Vector2(0.7, 0.0), Vector2(1.08, 0.8), Vector2(1.0, 1.55), Vector2(0.6, 2.1), Vector2(0.0, 2.3)], 12)
	_limb(st, Vector3(0, 0.55, -0.6), Vector3(0, 0.05, -1.75), 0.62, 0.34)                 # the muzzle
	for sx: float in [-1.0, 1.0]:
		var p := Vector3(sx * 0.78, 1.55, 0.05)
		var w := 0.46
		for i in 10:
			# out, then up, then curling in and forward: a crescent, tips toward what it looks at
			var a := deg_to_rad(8.0 + 14.5 * i)
			var d := Vector3(sx * cos(a), sin(a), -0.035 * i * i * 0.3).normalized()
			var q := p + d * (0.74 - 0.02 * i)
			st.set_color(Color(0.34 + 0.03 * i, 0, 0))
			_limb(st, p, q, w, w * 0.8 if i < 9 else 0.02)
			p = q
			w *= 0.8
	st.generate_tangents()
	var hm := MeshInstance3D.new()
	hm.name = "HeadMesh"
	hm.mesh = st.commit()
	hm.material_override = body_mat
	hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(hm)
	for sx: float in [-0.44, 0.44]:
		var e := BeamFX.sprite(head, Color(1.0, 0.5, 0.14, 0.0), 0.62, "sprite", true)
		e.position = Vector3(sx, 1.02, -1.02)
		e.name = "Eye"
		eyes.append(e)
		var pupil := BeamFX.sprite(e, Color(1.0, 0.95, 0.75, 0.0), 0.36, "sprite", true)
		pupil.name = "Core"
	# the furnace in its chest
	heart = BeamFX.sprite(shape, Color(1.0, 0.36, 0.08, 0.0), 4.2, "sprite", true)
	heart.position = Vector3(0, 8.0, -1.9)
	# smoke that clings to it
	var ring := PackedVector3Array()
	for i in 12:
		var a := TAU * i / 12.0
		ring.append(Vector3(cos(a) * 2.6, 1.0 + (i % 4) * 2.6, sin(a) * 1.8))
	shroud = BeamFX.emitter(shape, Vector3.ZERO, ring, "smoke", 30, 3.6, Vector3(0, 1.5, 0), Vector2(2.2, 4.4),
		PackedColorArray([Color(0.03, 0.02, 0.02, 0.0), Color(0.03, 0.02, 0.02, 0.6), Color(0.03, 0.03, 0.03, 0.0)]))
	shroud.color = Color(1, 1, 1, 0)

func _tall(w: float, h: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	return q

## A tapered limb from a to b (round, smooth).
func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	MeshGen.lathe(st, Transform3D(Basis.looking_at(-d / len, up), a), [Vector2(0.0, -r0 * 0.4), Vector2(r0, 0.0), Vector2(r1, len), Vector2(0.0, len + r1 * 0.5)], 8)

func _dust(strength: float) -> void:
	# Dust shaken off the bell and the shaft: a ring at the lip, a fall from high up.
	for spec in [[16.4, 9.2, 46, 5.0, Vector2(0.5, 1.2)], [40.0, 12.5, 60, 7.0, Vector2(0.8, 2.0)]]:
		var p := CPUParticles3D.new()
		p.mesh = BeamFX.quad()
		p.material_override = BeamFX.mat(Color.WHITE, "smoke")
		p.one_shot = true
		p.explosiveness = 0.7
		p.amount = int(spec[2] * clampf(strength, 0.4, 1.5))
		p.lifetime = spec[3]
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = spec[1]
		p.emission_ring_inner_radius = spec[1] - 1.2
		p.emission_ring_height = 0.6
		p.direction = Vector3.DOWN
		p.spread = 14.0
		p.gravity = Vector3(0, -3.2, 0)
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 1.6
		p.scale_amount_min = spec[4].x
		p.scale_amount_max = spec[4].y
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.75, 0.66, 0.55, 0.0), Color(0.75, 0.66, 0.55, 0.34), Color(0.6, 0.5, 0.42, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		p.color_ramp = g
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(0, spec[0], 0)
		add_child(p)
		p.emitting = true
		get_tree().create_timer(spec[3] + 1.0, false).timeout.connect(p.queue_free)

# ---------------- every frame ----------------
func _process(delta: float) -> void:
	_t += delta
	_apply(delta)

func _apply(delta: float) -> void:
	var f := _form
	var flick := sin(_t * 11.0) * 0.5 + sin(_t * 17.3) * 0.3 + sin(_t * 5.1) * 0.2
	# the fire: taller when fed, pressed down when the bell answers, darker as the shape takes its light
	var v := _fire_v * (1.0 + 1.5 * _surge) * (1.0 - 0.55 * clampf(_press, 0.0, 1.0))
	fire.initial_velocity_min = v * 0.7
	fire.initial_velocity_max = v * 1.3
	fire.scale_amount_max = 3.2 * (1.0 + 0.6 * _surge)
	licks.initial_velocity_min = v * 0.9
	licks.initial_velocity_max = v * 1.6
	embers.initial_velocity_max = 6.0 * (1.0 + 1.2 * _surge)
	furnace_light.light_energy = (6.0 + 2.5 * f + 7.0 * _surge) * (1.0 - 0.3 * clampf(_press, 0.0, 1.0)) + flick * 0.5
	coal_mat.emission_energy_multiplier = 2.6 + 3.0 * _surge + flick * 0.25
	# the shape
	body_mat.set_shader_parameter("form", f)
	body_mat.set_shader_parameter("base_y", global_position.y)
	shape.visible = f > 0.01
	shape.position.y = lerpf(-4.0, 0.0, smoothstep(0.05, 0.85, f))
	var breathe := 1.0 + sin(_t * 0.9) * 0.012
	shape.scale = Vector3(lerpf(0.86, 1.0, f), lerpf(0.84, 1.0, f) * breathe, lerpf(0.86, 1.0, f))
	# it turns: the head first, the rest of it after
	if delta > 0.0:
		var body_yaw := shape.rotation.y
		var want_head := clampf(wrapf(_yaw - body_yaw, -PI, PI), -1.25, 1.25)
		head.rotation.y = lerp_angle(head.rotation.y, want_head, 1.0 - exp(-1.5 * delta))
		head.rotation.x = lerpf(head.rotation.x, _head_pitch - 0.16, 1.0 - exp(-1.5 * delta))
		shape.rotation.y = lerp_angle(body_yaw, _yaw, 1.0 - exp(-0.55 * delta))
		shape.rotation.z = sin(_t * 0.47) * 0.014
	else:
		head.rotation.x = -0.16
	# eyes: embers at first, burning once it has someone to look at or draws breath
	var eye := clampf((f - 0.5) / 0.3, 0.0, 1.0) * (0.45 + 0.55 * _seen) + (0.6 if _blasts > 0 else 0.0)
	eye = clampf(eye * (0.9 + 0.1 * sin(_t * 7.0)), 0.0, 1.0)
	for e in eyes:
		(e.material_override as StandardMaterial3D).albedo_color.a = eye
		e.scale = Vector3.ONE * (0.5 + 0.34 * _seen + (0.5 if _blasts > 0 else 0.0))
		((e.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = eye * (0.3 + 0.7 * _seen)
	(heart.material_override as StandardMaterial3D).albedo_color.a = clampf((f - 0.3) / 0.5, 0.0, 1.0) * (0.3 + 0.06 * flick + 0.25 * _surge)
	shroud.color = Color(1, 1, 1, clampf(f * 1.4, 0.0, 1.0))
	# the circle sways as it reports
	var c := _circle()
	for i in c.size():
		if c[i].get("model") != null and c[i].model != null:
			c[i].model.rotation.z = sin(_t * 1.3 + i * 0.52) * 0.035
