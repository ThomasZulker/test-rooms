extends RefCounted
## LOW ORBIT (CLAUDE PROPOSAL): the set for the two silent scenes outside the
## ship, played by the director (scripts/prologue/director.gd):
##   the opening   the transport hanging dark over the planet, one light
##                 blinking on her spire (the distress beacon), and the
##                 hunter's gunship coming in astern;
##   the ending    the same ship burning, breaking in two, and the gunship
##                 thrown down at the planet.
## Nobody walks here: the player is parked on a plate far below (PT
## orbit_park) and the director's camera does the looking.
## Local frame (P.ORBIT): the ship lies along x, bow toward -x, 380 m long;
## the planet is behind and below it (-z, -y); the cameras stand off to +z.
## Scripted nodes, all under "Palmer": "Fore" and "Aft" (the two halves of the
## hull), "Hold" (the long pale deck on her back), fire sprites
## "Fire0".."FireN" in both halves (hidden until the ending), "Aft/Beacon".
## Also "Gunship" and "Space". The art pass: every one of these is a stand-in
## for a model seen from 300 to 600 m.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const ArtHook := preload("res://scripts/prologue/art_hook.gd")

const PLANET_DIR := Vector3(-0.15, -0.5, -1.0)
const HOLD_AT := Vector3(-30, 40, 0)          # the cryo deck's long hull on her back
const BEACON_AT := Vector3(150, 83, 0)        # the top of the bridge spire
const GUNSHIP_AT := Vector3(150, 6, 60)       # just out of the hangar mouth, astern

static func _mesh(parent: Node3D, st: SurfaceTool, m: Material) -> MeshInstance3D:
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 400.0
	parent.add_child(mi)
	return mi

static func _box(st: SurfaceTool, c: Vector3, s: Vector3, rot := Basis()) -> void:
	MeshGen.box(st, Transform3D(rot, c), s)

## One half of the hull: x0..x1 along the keel. A tall narrow nave of a ship:
## keel block, the nave above it, buttress frames every 30 m, a ridge.
static func _half(n: Node3D, x0: float, x1: float, hull: Material, glow: Material, fire_from: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xm := (x0 + x1) / 2.0
	var len := absf(x1 - x0)
	_box(st, Vector3(xm, -14, 0), Vector3(len, 22, 44))               # keel
	_box(st, Vector3(xm, 10, 0), Vector3(len, 30, 30))                # nave
	_box(st, Vector3(xm, 28, 0), Vector3(len * 0.96, 8, 14))          # ridge
	var x := minf(x0, x1) + 12.0
	while x < maxf(x0, x1) - 6.0:
		for sz: float in [-1.0, 1.0]:                                  # buttress frames
			_box(st, Vector3(x, 2, sz * 20.0), Vector3(5, 46, 6), Basis(Vector3.RIGHT, sz * 0.22))
		_box(st, Vector3(x, 26, 0), Vector3(4, 6, 40))
		x += 30.0
	_mesh(n, st, hull)
	# Lit ports along the nave: two rows a side.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	x = minf(x0, x1) + 20.0
	while x < maxf(x0, x1) - 10.0:
		for y: float in [4.0, 14.0]:
			_box(st, Vector3(x, y, 15.2), Vector3(9, 1.1, 0.4))
		x += 15.0
	_mesh(n, st, glow)
	# The fire in her: soft additive sprites along the keel and in the break.
	var rng := RandomNumberGenerator.new()
	rng.seed = fire_from * 31 + 7
	for i in 7:
		var f: MeshInstance3D = BeamFX.sprite(n, Color(1.0, 0.46, 0.12, 0.85), rng.randf_range(34.0, 70.0), "sprite", true)
		f.name = "Fire%d" % (fire_from + i)
		f.position = Vector3(lerpf(x0, x1, rng.randf_range(0.02, 0.95)), rng.randf_range(-24.0, 6.0), rng.randf_range(8.0, 26.0))
		f.set_meta("base", f.scale)
		f.set_meta("phase", rng.randf_range(0.0, TAU))
		f.visible = false                                              # the director lights them for the ending

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.ORBIT)
	k.alarm = false
	var sp: Node3D = Th.space(k, PLANET_DIR)
	sp.burn = 0.0
	if "planet_dist" in sp:
		sp.planet_dist = 2100.0
		sp.planet_r = 1500.0
	# Where the player stands while the scene runs: a plate nothing looks at.
	k.sec("park")
	k.box(P.PT.orbit_park + Vector3(0, -0.6, 0), Vector3(6, 1, 6), "plate")

	var hull := Kit.mat("hull")
	var glow := Kit.mat("glow_amber")
	var ship: Node3D = Th.dyn(k, "Palmer")
	var fore := Node3D.new()
	fore.name = "Fore"
	ship.add_child(fore)
	_half(fore, -190.0, -8.0, hull, glow, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-204, -6, 0), Vector3(30, 30, 22), Basis(Vector3.UP, 0.0))      # the prow
	_box(st, Vector3(-222, -4, 0), Vector3(16, 18, 10))
	_mesh(fore, st, hull)
	var aft := Node3D.new()
	aft.name = "Aft"
	ship.add_child(aft)
	_half(aft, 8.0, 180.0, hull, glow, 7)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(192, -4, 0), Vector3(26, 50, 54))                               # the engine block and the hangar under it
	_box(st, Vector3(150, 48, 0), Vector3(16, 44, 12))                               # the bridge spire
	_box(st, Vector3(150, 74, 0), Vector3(8, 12, 6))
	for sz: float in [-1.0, 1.0]:
		_box(st, Vector3(212, 6, sz * 16.0), Vector3(16, 20, 20))                    # drive bells
	_mesh(aft, st, hull)
	# The distress beacon: one red light on the spire. The director blinks it.
	var bc: MeshInstance3D = BeamFX.sprite(aft, Color(1.0, 0.16, 0.08, 0.0), 30.0, "sprite", true)
	bc.name = "Beacon"
	bc.position = BEACON_AT
	# The cryo deck: a long pale hull on her back.
	var hold := Node3D.new()
	hold.name = "Hold"
	hold.position = HOLD_AT
	ship.add_child(hold)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3.ZERO, Vector3(150, 16, 22))
	_box(st, Vector3(0, 9, 0), Vector3(140, 4, 12))
	for i in 5:
		_box(st, Vector3(-60.0 + i * 30.0, 0, 0), Vector3(3, 19, 25))
	var pale := StandardMaterial3D.new()                      # it is the bright piece: sunlit white
	pale.albedo_color = Color(0.8, 0.8, 0.78)
	pale.emission_enabled = true
	pale.emission = Color(1.0, 0.86, 0.7)
	pale.emission_energy_multiplier = 0.55
	pale.roughness = 0.6
	_mesh(hold, st, pale)

	# The gunship: art's model if there is one, else a small dart.
	var gs: Node3D = Th.dyn(k, "Gunship", GUNSHIP_AT)
	var model: Node3D = null
	if ArtHook.has_prop("gunship"):
		model = ArtHook.load_prop("gunship")
	elif ResourceLoader.exists("res://assets/props/gunship.glb"):
		model = load("res://assets/props/gunship.glb").instantiate()
	if model != null:
		gs.add_child(model)
	else:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		MeshGen.lathe(st, Transform3D(Basis(), Vector3(0, 1.9, 0)), [Vector2(0.0, -4.6), Vector2(0.9, -3.6), Vector2(1.5, -1.0), Vector2(1.4, 2.6), Vector2(0.7, 4.0), Vector2(0.0, 4.2)], 10)
		_box(st, Vector3(0, 1.5, 1.2), Vector3(7.6, 0.4, 3.0))
		_mesh(gs, st, Kit.mat("plate"))
	for sx: float in [-1.0, 1.0]:
		BeamFX.sprite(gs, Color(0.5, 0.85, 1.0, 0.9), 1.6).position = Vector3(sx * 1.1, 1.8, 4.6)       # its drives
	k.anchor("vista", Vector3(0, 0, 0), Vector3(0, 0, 1), "the transport from outside, 380 m long, a steel cathedral lying on its side over the planet: seen from 300 to 600 m; first dark with one red beacon blinking on the spire, at the end burning and in two halves")
	k.finish()
