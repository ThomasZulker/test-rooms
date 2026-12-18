class_name EnemyLook
## Shared pieces for the generated enemy looks. Parts are added to one
## SurfaceTool per material (so an enemy is a few draw calls), meshes are
## built once per kind and kept, and materials are cached by name so every
## enemy of a kind shares them. Models face -Z; the origin is what the kind
## says it is in docs/ENEMIES.md.

static var _mats := {}
static var _meshes := {}

static func tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## A mesh built once and shared: `build` is a func(st: SurfaceTool) that adds the parts.
static func mesh(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var st := tool()
		build.call(st)
		_meshes[key] = st.commit()
	return _meshes[key]

## Low-poly ellipsoid. The poles sit on the Z axis (turn it with `rot`).
static func ball(st: SurfaceTool, c: Vector3, radii: Vector3, seg := 8, rings := 4, rot := Basis.IDENTITY) -> void:
	var prof := []
	for i in rings + 1:
		var a := PI * i / rings
		prof.append(Vector2(sin(a), -cos(a)))
	MeshGen.lathe(st, Transform3D(rot * Basis.from_scale(radii), c), prof, seg)

## Capped, tapered tube from a (radius ra) to b (radius rb).
static func tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, seg := 6) -> void:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.FORWARD
	var xf := Transform3D(Basis.looking_at(-d, up), a)
	MeshGen.lathe(st, xf, [Vector2(0, 0), Vector2(ra, 0), Vector2(rb, d.length()), Vector2(0, d.length())], seg)

static func box(st: SurfaceTool, c: Vector3, size: Vector3, rot_deg := Vector3.ZERO) -> void:
	MeshGen.box(st, Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c), size)

## A flat plate lying in the XZ plane: outline points are (x, forward), `thick` up.
static func plate(st: SurfaceTool, c: Vector3, outline: PackedVector2Array, thick: float) -> void:
	MeshGen.extrude(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), c), outline, thick)

## A ring around the Z axis with a diamond cross-section.
static func ring(st: SurfaceTool, c: Vector3, r: float, w: float, seg := 12) -> void:
	MeshGen.lathe(st, Transform3D(Basis.IDENTITY, c), [Vector2(r - w, 0), Vector2(r, -w), Vector2(r + w, 0), Vector2(r, w), Vector2(r - w, 0)], seg)

## Lit surface, shared by name.
static func mat(key: String, color: Color, metallic := 0.0, rough := 0.85) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metallic
		m.roughness = rough
		m.disable_receive_shadows = true
		_mats[key] = m
	return _mats[key]

## Unlit glowing surface, shared by name (opaque: no blending cost).
static func glow(key: String, color: Color, energy := 2.0) -> StandardMaterial3D:
	if not _mats.has(key):
		_mats[key] = new_glow(color, energy)
	return _mats[key]

## A glow material of one's own (wind-up tells brighten per enemy).
static func new_glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func flash_mat() -> StandardMaterial3D:
	return glow("_flash", Color(1, 1, 1), 2.0)

static func frozen_mat() -> StandardMaterial3D:
	return mat("_frozen", Color(0.6, 0.85, 1.0), 0.2, 0.3)

## Every shared material made so far (for a shader prewarm).
static func all_mats() -> Array:
	return _mats.values()
