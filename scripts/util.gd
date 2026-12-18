class_name Util
## Small helpers for greybox building: materials, boxes, flashes.

static var _grid: ImageTexture

static func grid_texture() -> ImageTexture:
	if _grid:
		return _grid
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.78, 0.78, 0.78))
	for i in 128:
		for j in 128:
			var edge := i % 32 == 0 or j % 32 == 0
			var big := i == 0 or j == 0 or i == 127 or j == 127
			if big:
				img.set_pixel(i, j, Color(0.45, 0.45, 0.45))
			elif edge:
				img.set_pixel(i, j, Color(0.62, 0.62, 0.62))
	img.generate_mipmaps()
	_grid = ImageTexture.create_from_image(img)
	return _grid

static func mat(color: Color, emission := 0.0, grid := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if grid:
		m.albedo_texture = grid_texture()
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.25, 0.25, 0.25)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func box(parent: Node, pos: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body

static func light(parent: Node, pos: Vector3, color: Color, energy := 1.5, rng := 12.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	parent.add_child(l)
	return l

## A quick expanding, fading sphere with a light: used for hits and explosions.
static func flash(parent: Node, pos: Vector3, color: Color, size := 0.6, time := 0.25) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var m := glow(color, 3.0)
	mi.material_override = m
	root.add_child(mi)
	# Only big flashes (bombs, explosions) light the room; small hits and muzzle
	# flashes are glow only, to keep the light count down.
	var l: OmniLight3D = null
	if size >= 1.0:
		l = OmniLight3D.new()
		l.light_color = color
		l.light_energy = 3.0
		l.omni_range = size * 6.0
		root.add_child(l)
	root.scale = Vector3.ONE * size * 0.3
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE * size, time).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	if l:
		tw.tween_property(l, "light_energy", 0.0, time)
	tw.chain().tween_callback(root.queue_free)

## Cut a box-shaped hole out of a box. Boxes are [center, size]; returns up to 6
## boxes covering what is left. Used for door holes in walls.
static func subtract(bx: Array, hole: Array) -> Array:
	var bmin: Vector3 = bx[0] - bx[1] / 2.0
	var bmax: Vector3 = bx[0] + bx[1] / 2.0
	var hmin: Vector3 = hole[0] - hole[1] / 2.0
	var hmax: Vector3 = hole[0] + hole[1] / 2.0
	if hmin.x >= bmax.x or hmax.x <= bmin.x or hmin.y >= bmax.y or hmax.y <= bmin.y or hmin.z >= bmax.z or hmax.z <= bmin.z:
		return [bx]
	var out := []
	var cmin := bmin.max(hmin)
	var cmax := bmax.min(hmax)
	_piece(out, bmin, Vector3(cmin.x, bmax.y, bmax.z))                                  # -x side
	_piece(out, Vector3(cmax.x, bmin.y, bmin.z), bmax)                                  # +x side
	_piece(out, Vector3(cmin.x, bmin.y, bmin.z), Vector3(cmax.x, cmin.y, bmax.z))       # below
	_piece(out, Vector3(cmin.x, cmax.y, bmin.z), Vector3(cmax.x, bmax.y, bmax.z))       # above
	_piece(out, Vector3(cmin.x, cmin.y, bmin.z), Vector3(cmax.x, cmax.y, cmin.z))       # -z side
	_piece(out, Vector3(cmin.x, cmin.y, cmax.z), Vector3(cmax.x, cmax.y, bmax.z))       # +z side
	return out

static func _piece(out: Array, lo: Vector3, hi: Vector3) -> void:
	var s := hi - lo
	if s.x > 0.001 and s.y > 0.001 and s.z > 0.001:
		out.append([(lo + hi) / 2.0, s])

## Enemy contact: is a sphere (pos, r) touching the player capsule (or ball)?
static func touching(p: Node3D, pos: Vector3, r: float) -> bool:
	var close: Vector3
	if p.morphed:
		close = p.global_position + Vector3(0, 0.4, 0)
	else:
		var y := clampf(pos.y, p.global_position.y + 0.4, p.global_position.y + 1.4)
		close = Vector3(p.global_position.x, y, p.global_position.z)
	return close.distance_to(pos) < r + 0.4 + 0.15

## A defeated enemy may leave an energy orb (10, sometimes 20).
static func drop_orb(parent: Node, pos: Vector3, chance: float) -> void:
	if randf() >= chance:
		return
	var orb := Node3D.new()
	orb.set_script(preload("res://engine/entities/orb.gd"))
	orb.amount = 20 if randf() < 0.25 else 10
	orb.position = pos
	parent.add_child(orb)

## A mesh (box, or low-poly sphere when sphere_r > 0) added to parent.
static func part(parent: Node, pos: Vector3, size: Vector3, m: Material, sphere_r := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if sphere_r > 0.0:
		var sm := SphereMesh.new()
		sm.radius = sphere_r
		sm.height = sphere_r * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		mi.scale = size
	else:
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi
