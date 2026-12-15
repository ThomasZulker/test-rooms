class_name Looks
## Shared textures and textured materials (256 px albedo + normal maps made by
## tools/gen_textures.py). Materials are cached so each look is one material,
## and room3d draws every one of them once while loading (prewarm), so no
## shader compiles mid-play.

const TEX := {
	"metal": [preload("res://textures/metal_plate_albedo.png"), preload("res://textures/metal_plate_normal.png")],
	"petal": [preload("res://textures/petal_paint_albedo.png"), preload("res://textures/petal_paint_normal.png")],
	"frame": [preload("res://textures/frame_plate_albedo.png"), preload("res://textures/frame_plate_normal.png")],
	"collar": [preload("res://textures/collar_albedo.png"), preload("res://textures/collar_normal.png")],
	"rock": [preload("res://textures/rock_albedo.png"), preload("res://textures/rock_normal.png")],
	"floor": [preload("res://textures/floor_albedo.png"), preload("res://textures/floor_normal.png")],
	"armor": [preload("res://textures/armor_albedo.png"), preload("res://textures/armor_normal.png")],
}

static var made: Array[Material] = []   # every material made here (for the prewarm)
static var _cache := {}

static func tex_mat(key: String, tint: Color, triplanar := false, uv_s := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = TEX[key][0]
	m.normal_enabled = true
	m.normal_texture = TEX[key][1]
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * uv_s
	made.append(m)
	return m

## Cached room surface looks (triplanar, world-aligned so boxes line up).
static func room(key: String) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m: StandardMaterial3D
	match key:
		"rock": m = tex_mat("rock", Color(0.95, 0.92, 0.88), true, 0.22)
		"floor": m = tex_mat("floor", Color(0.9, 0.92, 0.95), true, 0.35)
		"metal": m = tex_mat("metal", Color(0.95, 0.97, 1.0), true, 0.4)
		"boulder": m = tex_mat("rock", Color(0.8, 0.76, 0.7), true, 0.45)
		"sandstone": m = tex_mat("rock", Color(1.25, 1.0, 0.72), true, 0.2)
		"sand": m = tex_mat("floor", Color(1.15, 0.95, 0.7), true, 0.3)
	m.roughness = 0.9 if key in ["rock", "boulder", "sandstone", "sand"] else 0.6
	if key == "metal":
		m.metallic = 0.4
	_cache[key] = m
	return m

## Painted icon panel (tomb shrines): display only, never interactive.
static func icon(key: String) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/%s.png" % key)
	m.roughness = 0.35
	m.metallic = 0.15
	if key == "banner":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		m.metallic = 0.0
	made.append(m)
	_cache[key] = m
	return m
