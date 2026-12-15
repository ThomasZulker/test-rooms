class_name BeamFX
## Beam shot visuals: soft additive sprites (white-hot core, coloured halo,
## streak, corkscrew sparks), a moving light per shot (capped, no shadows), and
## an impact burst (sparks + flash + light). Materials are cached per colour so
## the shader prewarm can compile them once at load.

const MAX_SHOT_LIGHTS := 4
const MAX_FLASH_LIGHTS := 3
static var shot_lights := 0
static var flash_lights := 0
static var _tex: Texture2D
static var _band_tex: Texture2D
static var _streak_tex: Texture2D
static var _mats := {}
static var _quad: QuadMesh
static var _streak: ArrayMesh

## Soft round falloff sprite.
static func tex() -> Texture2D:
	if _tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_tex = t
	return _tex

## Soft band: bright down the middle, fading to both sides (sunbeams).
static func band_tex() -> Texture2D:
	if _band_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.5, 0.65, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 4
		_band_tex = t
	return _band_tex

## kind: "sprite" (billboard), "streak" (along the shot), "spark" (additive
## particles), "smoke" (alpha-blended particles), "beam" (streak with a band
## texture, for long light shafts).
static func mat(c: Color, kind := "sprite") -> StandardMaterial3D:
	var key := "%s|%s" % [c.to_html(), kind]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = band_tex() if kind == "beam" else tex()
	m.albedo_color = c
	m.disable_receive_shadows = true
	match kind:
		"smoke":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.vertex_color_use_as_albedo = true
		"sprite":
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
		"spark":
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.vertex_color_use_as_albedo = true
	_mats[key] = m
	return m

static func all_mats() -> Array:
	return _mats.values()

static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	return _quad

## Two crossed quads along -Z (behind the shot), UV across x, along y, so the
## round falloff texture stretches into a tapered streak.
static func streak() -> ArrayMesh:
	if _streak == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ax in [Vector3.RIGHT, Vector3.UP]:
			var a: Vector3 = ax * 0.5
			var p := [-a + Vector3(0, 0, -0.5), a + Vector3(0, 0, -0.5), a + Vector3(0, 0, 0.5), -a + Vector3(0, 0, 0.5)]
			var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv[i])
				st.add_vertex(p[i])
		_streak = st.commit()
	return _streak

## own_mat: give it a private copy of the material (same shader) so it can fade
## (per-instance transparency is ignored by the Compatibility renderer).
static func sprite(parent: Node3D, c: Color, size: float, kind := "sprite", own_mat := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = streak() if kind in ["streak", "beam"] else quad()
	mi.material_override = mat(c, kind).duplicate() if own_mat else mat(c, kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * size
	parent.add_child(mi)
	return mi

## A light that follows a shot. Returns null when the cap is reached.
static func shot_light(parent: Node3D, c: Color, energy: float, rng: float) -> OmniLight3D:
	if shot_lights >= MAX_SHOT_LIGHTS:
		return null
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.light_specular = 1.0
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	shot_lights += 1
	l.tree_exiting.connect(func(): shot_lights -= 1)
	return l

## Impact: sparks thrown off the surface, a hot flash and a short light.
static func impact(parent: Node, pos: Vector3, normal: Vector3, c: Color, size: float) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos + normal * 0.05
	var flash := sprite(root, c.lerp(Color.WHITE, 0.4), size * 0.5, "sprite", true)
	var core := sprite(root, Color(1, 1, 1, 0.9), size * 0.2, "sprite", true)
	var p := CPUParticles3D.new()
	p.mesh = quad()
	p.material_override = mat(Color.WHITE, "spark")
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(10 + size * 6)
	p.lifetime = 0.4
	p.direction = normal if normal.length() > 0.1 else Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 3.0 * size
	p.initial_velocity_max = 8.0 * size
	p.gravity = Vector3(0, -14, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.14
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), c, Color(c.r, c.g, c.b, 0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.color_ramp = ramp
	p.emitting = true
	root.add_child(p)
	var l: OmniLight3D = null
	if flash_lights < MAX_FLASH_LIGHTS:
		l = OmniLight3D.new()
		l.light_color = c
		l.light_energy = 2.5
		l.omni_range = 3.0 + size * 2.0
		l.shadow_enabled = false
		root.add_child(l)
		flash_lights += 1
		l.tree_exiting.connect(func(): flash_lights -= 1)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * size * 1.6, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash.material_override, "albedo_color:a", 0.0, 0.18)
	tw.tween_property(core.material_override, "albedo_color:a", 0.0, 0.1)
	if l:
		tw.tween_property(l, "light_energy", 0.0, 0.2)
	tw.chain().tween_interval(0.25)
	tw.chain().tween_callback(root.queue_free)

## Muzzle burst: a quick hot bloom at the barrel (no light; the shot's own light
## is already there).
static func muzzle(parent: Node3D, c: Color, size: float) -> void:
	var s := sprite(parent, c.lerp(Color.WHITE, 0.5), size * 0.4, "sprite", true)
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * size, 0.08)
	tw.tween_property(s.material_override, "albedo_color:a", 0.0, 0.1)
	tw.chain().tween_callback(s.queue_free)

## Looping particles (candle flames, incense smoke). pts: emission points
## (local), all sharing one emitter = one draw call.
static func emitter(parent: Node3D, pos: Vector3, pts: PackedVector3Array, kind: String, amount: int, life: float, vel: Vector3, size: Vector2, ramp_cols: PackedColorArray) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.mesh = quad()
	p.material_override = mat(Color.WHITE, kind)
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = pts
	p.direction = vel.normalized() if vel.length() > 0.0 else Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = vel.length() * 0.7
	p.initial_velocity_max = vel.length() * 1.3
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 1.0 if kind == "smoke" else 0.2))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.colors = ramp_cols
	var offs := PackedFloat32Array()
	for i in ramp_cols.size():
		offs.append(float(i) / (ramp_cols.size() - 1))
	g.offsets = offs
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p
