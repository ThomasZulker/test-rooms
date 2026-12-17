extends RefCounted
## THE FLUE (CLAUDE PROPOSAL). Whitewall, the Order's citadel: a round masonry
## furnace flue, 17 m across and 46 m tall. The hunter drops in through the
## vent cap and climbs DOWN 30 m to the furnace door (DB1), once and a half
## round the wall: old spiral stair with treads missing, ledges that end in
## drops, the feed gallery half-way (two Hearers shovelling into a hopper),
## one grapple swing across the shaft from the founder's slate to the porch
## over the door (with the stair as the plain way round). A butterfly damper
## hangs tilted in the middle of the shaft; the fire shows through it.
## Light: cold blue night from the vent and the slit, hot orange from below.
## Nothing here can trap you: every ledge has a way on down, a fall only
## takes you further down, and falls do no damage.
## Local frame (P.BASTION): shaft axis x 0, z -11. Angles as kit.round_shaft:
## 0 = +x (east), 90 = +z (south, where you start), 270 = -z (north, the door).
## The way down turns south -> west -> north -> east, angles rising 90 -> 595.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const M := preload("res://scripts/prologue/ba_parts.gd")

const C := Vector3(0, 0, -11)       # shaft axis
const R := 8.5                      # inside radius of the wall
const RI := 6.3                     # inner edge of the wall walk
const TILT := 0.38                  # the damper's tilt (radians): north edge up
const HUB := Vector3(0, -12.5, -11) # the damper's axle
const ANCHOR := Vector3(0, -14.7, -11)

# The route (angle from, to, height): see build().
const GALLERY_Y := -15.0
const SWING_Y := -21.0              # ledge you swing from (south)
const PORCH_Y := -23.2              # porch roof you land on (north)

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.BASTION)
	var col := PackedVector3Array()
	M.keepers(k, Color(0.07, 0.035, 0.02), 0.013, Color(0.15, 0.19, 0.3), 0.3)
	_shell(k)
	_bottom(k)
	_porch(k)
	_route(k, col)
	_gallery(k)
	_damper(k)
	_top(k)
	M.add_col(k, col)

	# ---- lights: 8 lamps ----
	k.lamp(Vector3(0, 7.2, -5.6), Color(0.5, 0.68, 1.0), 6.0, 21)              # night through the vent cap
	k.lamp(Vector3(0, -8.0, -11), Color(1.0, 0.5, 0.2), 2.2, 14)               # glow coming up through the damper
	k.lamp(Vector3(0, -17.5, -11), Color(1.0, 0.45, 0.14), 3.4, 15)            # under the damper
	k.lamp(Vector3(0, -28.2, -11), Color(1.0, 0.4, 0.1), 8.0, 20)              # the ember pit
	k.lamp(Vector3(7.6, -13.2, -17.2), Color(1.0, 0.55, 0.22), 3.0, 9)         # the feed chute's mouth
	k.lamp(Vector3(0, -20.6, -20.4), Color(1.0, 0.42, 0.1), 5.0, 10)           # the grilles: the next shaft
	k.lamp(Vector3(0, -18.4, -4.3), Color(1.0, 0.7, 0.42), 2.0, 7)             # founder's slate
	k.lamp(Vector3(0, -26.6, -18.6), Color(0.5, 0.75, 1.0), 2.0, 8)            # the door

	# ---- things ----
	Th.checkpoint(k, Vector3(0, 1.6, -4.6), Vector3(11, 3.2, 5.5), P.PT.flue_start)
	Th.checkpoint(k, M.pol(C, 322, 7.2, GALLERY_Y + 1.6), Vector3(8, 3.2, 8), M.pol(C, 300, 7.2, GALLERY_Y + 0.1))
	Th.checkpoint(k, Vector3(0, -28.4, -11), Vector3(17, 3.2, 17), Vector3(0, -29.9, -14.2))
	Th.grapple(k, ANCHOR)
	Th.heat(k, M.pol(C, 192, 7.3, -2.5), Vector3(4.2, 3.0, 4.2))               # ledge B: wall vent
	Th.heat(k, M.pol(C, 521, 7.3, -22.7), Vector3(4.2, 3.0, 4.2))              # ledge I: wall vent
	Th.heat(k, Vector3(0, -27.0, -11), Vector3(5.6, 6.0, 5.6))                 # over the ember pit
	k.finish()

# ---------------- the shell ----------------
static func _shell(k) -> void:
	var door_gap := [[247.0, 293.0]]
	k.sec("wall_a")
	k.round_shaft(C, R, -30.0, -17.6, 32, door_gap, "brick")
	k.round_shaft(C, R, -17.6, -15.0, 32, [], "brick")
	k.sec("wall_b")
	k.round_shaft(C, R, -15.0, -10.2, 32, [[303.0, 338.0]], "brick")
	k.round_shaft(C, R, -10.2, -5.0, 32, [], "brick")
	k.sec("wall_c")
	k.round_shaft(C, R, -5.0, -1.0, 32, [], "scraped")
	k.round_shaft(C, R, -1.0, 3.6, 32, [[56.0, 68.0]], "scraped")
	k.round_shaft(C, R, 3.6, 8.5, 32, [], "scraped")
	# String courses: the limewash line, and one under the cap.
	M.ledge(k, C, 0, 360, R - 0.28, R, -4.85, 0.3, "scraped", "scraped", false)
	M.ledge(k, C, 0, 360, R - 0.4, R, 8.5, 0.4, "scraped", "scraped", false)
	# Eight piers the whole height of the shaft: brick below, limewash above.
	for i in 8:
		var d := 22.5 + 45.0 * i
		k.sec("wall_a")
		k.obox(M.pol(C, d, R - 0.15, -22.5), M.wall_basis(d), Vector3(1.1, 15.0, 0.7), "brick", true)
		k.sec("wall_b")
		k.obox(M.pol(C, d, R - 0.15, -9.9), M.wall_basis(d), Vector3(1.1, 10.2, 0.7), "brick", true)
		k.sec("wall_c")
		k.obox(M.pol(C, d, R - 0.15, 1.85), M.wall_basis(d), Vector3(1.1, 13.3, 0.7), "scraped", true)
		k.obox(M.pol(C, d, R - 0.3, -4.85), M.wall_basis(d), Vector3(1.4, 0.5, 1.0), "scraped")      # impost at the limewash line
	# Old temple niches under the limewash, their figures chiselled flat.
	for d: float in [0.0, 135.0, 270.0]:
		k.sec("wall_c")
		k.obox(M.pol(C, d, R + 0.1, 1.6), M.wall_basis(d), Vector3(1.9, 4.4, 0.5), "soot")
		k.arch(M.pol(C, d, R - 0.05, -0.6), M.rdir(d), 2.3, 3.0, 1.5, 0.3, 0.3, "scraped", false)
		k.anchor("emblem_scraped", M.pol(C, d, R - 0.1, 1.6), -M.rdir(d), "old temple niche: a standing figure, chiselled flat and limewashed over")

# ---------------- the bottom: ember pit and floor ----------------
static func _bottom(k) -> void:
	k.sec("bottom")
	M.ledge(k, C, 0, 360, 3.2, R, -30.0, 1.0, "brick", "soot", false)
	M.cone(k, "soot", C, 3.2, -30.0, 3.0, -32.0, true, 24, true)
	M.disc(k, "glow_fire", C + Vector3(0, -31.5, 0), 0.0, 3.05, Vector3.UP, 24)
	M.disc(k, "soot", C + Vector3(0, -31.45, 0), 1.2, 2.0, Vector3.UP, 12)             # clinker on the coals
	# The grate you can walk on: bars you see, a plate you stand on.
	for i in 9:
		var x := -2.8 + 0.7 * i
		var half := sqrt(maxf(3.2 * 3.2 - x * x, 0.0))
		k.box(C + Vector3(x, -30.06, 0), Vector3(0.16, 0.12, half * 2.0), "iron", false)
	for z: float in [-1.9, 0.0, 1.9]:
		var half := sqrt(3.2 * 3.2 - z * z)
		k.box(C + Vector3(0, -30.1, z), Vector3(half * 2.0, 0.14, 0.22), "iron", false)
	M.ledge(k, C, 0, 360, 3.0, 3.35, -29.98, 0.2, "iron", "iron", false)
	var plate := StaticBody3D.new()
	plate.name = "GrateCol"
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 3.25
	sh.height = 0.3
	cs.shape = sh
	plate.add_child(cs)
	plate.position = k.o + C + Vector3(0, -30.15, 0)
	k.root.add_child(plate)
	k.anchor("sparks", C + Vector3(0, -29.5, 0), Vector3.UP, "ember pit under an iron grate: the bottom of the flue. Embers and heat haze rise the whole height of the shaft")
	Th.fire(k, C + Vector3(0, -31.6, 0), 1.7)

# ---------------- the door porch (north) and the grilles above it ----------------
static func _porch(k) -> void:
	k.sec("porch")
	k.door_wall(Vector3(0, -27.1, -21.5), Vector3(9.2, 7.8, 1.0), "brick")
	k.floor_rect(-3, 3, -22, -18.6, -30.0, "brick", 1.0)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 3.8, -27.0, -18.25), Vector3(1.6, 6.0, 5.5), "brick")           # passage walls
		k.box(Vector3(sx * 3.8, -29.6, -15.2), Vector3(2.0, 0.8, 1.0), "scraped")          # plinths
	k.box(Vector3(0, -23.6, -18.25), Vector3(9.2, 0.8, 5.7), "scraped", true, true)       # porch roof: the swing lands here
	k.arch(Vector3(0, -30, -15.35), Vector3(0, 0, 1), 6.0, 3.6, 2.4, 0.7, 0.9, "scraped")
	M.spandrel(k, Vector3(0, -30, -15.5), Vector3(1, 0, 0), 6.0, 3.6, 2.4, 6.0, Vector3(0, 0, 1), "brick")
	k.vault(Vector3(0, -30, -15.6), Vector3(0, -30, -21), 6.0, 3.6, 2.4, 6.0, "soot", false, false, false)
	k.anchor("arch", Vector3(0, -30, -15.5), Vector3(0, 0, 1), "furnace door porch: a heavy pointed arch in limewashed stone, soot-black inside")
	# East flank: a buttress step, so the porch roof has a way down that is not one long fall.
	k.box(Vector3(5.5, -28.35, -17.6), Vector3(1.8, 3.3, 3.4), "brick", true, true)
	# The grille wall on the porch roof: three barred openings into the next shaft.
	k.box(Vector3(0, -22.75, -19.35), Vector3(6.6, 0.9, 1.0), "brick")
	k.box(Vector3(0, -18.05, -19.35), Vector3(6.6, 0.9, 1.0), "brick")
	for x: float in [-2.95, -1.0, 1.0, 2.95]:
		k.box(Vector3(x, -20.4, -19.35), Vector3(0.7, 3.8, 1.0), "brick")
	for x: float in [-1.975, 0.0, 1.975]:
		k.arch(Vector3(x, -22.3, -18.8), Vector3(0, 0, 1), 1.25, 2.9, 0.9, 0.16, 0.2, "scraped", false)
		for b in 3:
			k.box(Vector3(x - 0.33 + 0.33 * b, -20.4, -19.2), Vector3(0.07, 3.8, 0.07), "iron", false)
		k.box(Vector3(x, -20.9, -19.2), Vector3(1.3, 0.07, 0.07), "iron", false)
		k.blocker(Vector3(x, -20.4, -19.4), Vector3(1.3, 3.8, 0.6))
	for sx: float in [-1.0, 1.0]:                                                          # the embrasure behind
		k.box(Vector3(sx * 3.7, -20.4, -20.9), Vector3(0.9, 5.6, 2.2), "soot", false)
	k.box(Vector3(0, -17.5, -20.9), Vector3(8.2, 0.4, 2.2), "soot", false)
	k.box(Vector3(0, -23.0, -20.9), Vector3(6.6, 0.4, 2.2), "soot", false)
	k.anchor("vista", Vector3(0, -20.4, -21.6), Vector3(0, 0, -1), "through the grilles, the next shaft: furnace glow from below and, filling it, the flank and lip of a bell far too big to be a bell (the Last Word, first glimpse)")
	# What you see through the bars (scripted, so the art pass leaves it): a
	# wall of glow and the dark curve of the bell's flank against it.
	var n: Node3D = Th.dyn(k, "BellGlimpse", Vector3(0, -20.4, -21.75))
	var glow := Util.part(n, Vector3(0, -0.2, -0.2), Vector3(6.6, 5.4, 0.05), Kit.mat("glow_fire"))
	glow.name = "Glow"
	# the flank is a cut-out silhouette: lip at the bottom, the wall of the bell rising out of sight
	var edge := [Vector2(-1.5, -1.95), Vector2(-1.35, -1.6), Vector2(-0.9, -1.15), Vector2(-0.4, -0.3), Vector2(-0.05, 0.9), Vector2(0.2, 2.7)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub := Vector3(3.4, 0.4, 0)
	var ring: Array = []
	for e: Vector2 in edge:
		ring.append(Vector3(e.x, e.y, 0))
	ring.append(Vector3(3.4, 2.7, 0))
	ring.append(Vector3(3.4, -2.1, 0))
	ring.append(Vector3(0.6, -2.12, 0))
	for i in ring.size():
		MeshGen.tri(st, hub, ring[i], ring[(i + 1) % ring.size()], Vector3(0, 0, 1))
	var flank := MeshInstance3D.new()
	flank.name = "Flank"
	flank.mesh = st.commit()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.07, 0.04, 0.025)
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	flank.material_override = dark
	n.add_child(flank)
	# the lip catches the fire
	var lip := Util.part(n, Vector3(0.95, -2.02, 0.03), Vector3(4.9, 0.1, 0.02), Kit.mat("glow_amber"))
	lip.name = "Lip"

# ---------------- the way down ----------------
static func _route(k, col: PackedVector3Array) -> void:
	# 1. Top landing (south), y 0.
	k.sec("r_top")
	M.ledge(k, C, 48, 132, 4.8, R, 0.0, 0.7)
	for st in [[52.0, 0.9], [57.5, 0.9], [63.0, 0.55], [68.0, 0.3], [112.0, 0.25], [117.0, 0.6], [122.5, 0.9], [128.0, 0.9]]:   # what is left of its parapet
		k.obox(M.pol(C, st[0], 5.02, st[1] / 2.0), M.wall_basis(st[0]), Vector3(0.5, st[1], 0.36), "scraped", true)
	# 2. Old spiral stair, south to west: 0 -> -4. Two treads gone.
	col.append_array(M.spiral(k, C, 132, 180, 0.0, -4.0, RI, R, "scraped", "brick", [[9, 10]]))
	# 3. Ledge B (west), y -4: a wall vent, superheated. It ends broken.
	M.ledge(k, C, 180, 205, RI, R, -4.0)
	_vent(k, 192.0, -4.0)
	# 4. Drop 3 m to ledge C (north-west), y -7.
	k.sec("r_up")
	M.ledge(k, C, 199, 230, RI, R, -7.0)
	# 5. Spiral, north-west to north: -7 -> -11.4, past the damper's high edge.
	col.append_array(M.spiral(k, C, 230, 285, -7.0, -11.4, RI, R, "scraped", "brick", [[7, 8]]))
	# 6. Ledge E (north), y -11.4: ends over the feed gallery. Drop 3.6 m.
	M.ledge(k, C, 285, 297, RI, R, -11.4)
	# 7. The feed gallery (north-east), y -15: see _gallery().
	k.sec("r_mid")
	M.ledge(k, C, 293, 352, 5.5, R, GALLERY_Y, 0.7)
	# 8. Spiral, east: -15 -> -18.5. It stops short: drop 2.5 m.
	col.append_array(M.spiral(k, C, 352, 400, GALLERY_Y, -18.5, RI, R))
	# 9. Ledge G (south-east to south), y -21, with the stone tongue you swing from.
	k.sec("r_low")
	M.ledge(k, C, 396, 470, RI, R, SWING_Y)
	M.ledge(k, C, 437, 463, 4.4, RI + 0.05, SWING_Y, 0.7, "scraped", "brick", false)
	k.obox(M.pol(C, 450, 6.0, SWING_Y - 1.5), M.wall_basis(450) * Basis(Vector3.RIGHT, -0.6), Vector3(1.4, 0.8, 4.2), "brick")
	_slate(k)
	# 10. Plain way round. Spiral, south to west: -21 -> -24.4.
	col.append_array(M.spiral(k, C, 470, 512, SWING_Y, -24.2, RI, R, "scraped", "brick", [[6, 7]]))
	# 11. Ledge I (west), y -24.2: a second vent. Broken end: drop 2.4 m.
	M.ledge(k, C, 512, 530, RI, R, -24.2)
	_vent(k, 521.0, -24.2)
	# 12. Ledge J, y -26.6, and the last turn of stair to the floor, short of the porch.
	k.sec("r_bot")
	M.ledge(k, C, 525, 540, RI, R, -26.6)
	col.append_array(M.spiral(k, C, 540, 580, -26.6, -30.0, RI, R))

## A vent slot low in the wall behind a ledge: glow, soot above it.
static func _vent(k, d: float, y: float) -> void:
	k.obox(M.pol(C, d, R - 0.02, y + 0.45), M.wall_basis(d), Vector3(2.6, 0.5, 0.12), "glow_fire")
	for i in 4:
		k.obox(M.pol(C, d - 6.0 + 4.0 * i, R - 0.08, y + 0.45), M.wall_basis(d - 6.0 + 4.0 * i), Vector3(0.1, 0.62, 0.2), "iron")
	k.obox(M.pol(C, d, R - 0.03, y + 2.6), M.wall_basis(d), Vector3(2.9, 3.6, 0.1), "soot")
	k.anchor("steam", M.pol(C, d, R - 0.4, y + 0.5), -M.rdir(d), "furnace vent in the wall: superheated updraft across the ledge, soot fan above")

## The founder's slate, on the south wall where you stand to swing.
static func _slate(k) -> void:
	k.obox(M.pol(C, 450, R - 0.1, SWING_Y + 1.7), M.wall_basis(450), Vector3(2.0, 2.4, 0.16), "soot")
	k.obox(M.pol(C, 450, R - 0.2, SWING_Y + 1.7), M.wall_basis(450), Vector3(1.7, 2.1, 0.1), "iron")
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			k.obox(M.pol(C, 450, R - 0.27, SWING_Y + 1.7 + sy * 0.95) + Vector3(sx * 0.75, 0, 0), Basis(), Vector3(0.1, 0.1, 0.06), "brass")
	for i in 7:                                                                            # the lines of the record
		k.obox(M.pol(C, 450, R - 0.26, SWING_Y + 2.5 - 0.22 * i) + Vector3(0.1 * (i % 2), 0, 0), Basis(), Vector3(1.2 - 0.1 * (i % 3), 0.035, 0.02), "scraped")
	k.anchor("screen", M.pol(C, 450, R - 0.3, SWING_Y + 1.7), Vector3(0, 0, -1), "founder's slate: a casting record cut in plain letters, no ornament (lore flue_cast)")
	Th.spot(k, M.pol(C, 450, R - 0.45, SWING_Y + 1.6), "flue_cast")

# ---------------- the feed gallery ----------------
static func _gallery(k) -> void:
	k.sec("gallery")
	var y := GALLERY_Y
	var e0 := M.pol(C, 303.75, R, y)
	var e1 := M.pol(C, 337.5, R, y)
	var mid := (e0 + e1) / 2.0
	var out := M.rdir(320.625)
	var t := M.tdir(320.625)
	var depth := 2.9
	var back := mid + out * depth
	var hw := 2.3
	# floor, walls, pointed vault of the alcove
	k.floor_poly(PackedVector2Array([Vector2(mid.x - t.x * hw, mid.z - t.z * hw), Vector2(mid.x + t.x * hw, mid.z + t.z * hw), Vector2(back.x + t.x * hw, back.z + t.z * hw), Vector2(back.x - t.x * hw, back.z - t.z * hw)]), y - 0.02, "brick", 0.7)
	for s: float in [-1.0, 1.0]:
		var a := mid + t * (s * (hw + 0.3)) - out * 0.2
		var b := back + t * (s * (hw + 0.3)) + out * 0.3
		k.wall(Vector2(a.x, a.z), Vector2(b.x, b.z), y, y + 4.8, 0.6, "brick")
	var ba := back + out * 0.3 - t * (hw + 0.6)
	var bb := back + out * 0.3 + t * (hw + 0.6)
	k.wall(Vector2(ba.x, ba.z), Vector2(bb.x, bb.z), y, y + 4.8, 0.6, "soot")
	k.vault(mid - out * 0.1, back + out * 0.1, hw * 2.0, 2.5, 1.9, 3.0, "soot", false, false, true)
	k.arch(mid - out * 0.25, out, hw * 2.0, 2.5, 1.9, 0.45, 0.7, "scraped", true)
	M.spandrel(k, mid - out * 0.05, t, hw * 2.0, 2.5, 1.9, 4.8, -out, "brick")
	k.anchor("arch", mid, -out, "feed gallery: a deep pointed arch cut through the flue wall, soot-black vault")
	# The hopper against the back wall, and the chute down through it into the fire.
	var hp := back - out * 0.95
	var hb := Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.BACK, PI / 4)
	hb = Basis(Vector3.UP, -atan2(out.z, out.x)) * hb
	k.lathe("iron", hp + Vector3(0, 0.75, 0), [Vector2(0.42, 0.0), Vector2(1.25, 0.95), Vector2(1.3, 1.25), Vector2(1.18, 1.25), Vector2(0.36, 0.1)], 4, hb)
	for sa: float in [-1.0, 1.0]:
		for sb: float in [-1.0, 1.0]:
			k.obox(hp + t * (sa * 0.7) + out * (sb * 0.7) + Vector3(0, 0.75, 0), Basis(), Vector3(0.12, 1.5, 0.12), "iron")
	k.obox(hp + out * 0.55 + Vector3(0, 0.5, 0), Basis.looking_at(out + Vector3(0, -0.8, 0), Vector3.UP), Vector3(0.8, 0.14, 1.7), "iron")
	k.obox(back + out * 0.02 + Vector3(0, 0.55, 0), M.wall_basis(320.625), Vector3(1.0, 0.9, 0.1), "glow_fire")     # the chute's mouth
	k.blocker(hp + Vector3(0, 1.0, 0), Vector3(1.6, 2.0, 1.6))
	k.anchor("prop", hp + Vector3(0, 1.9, 0), Vector3.UP, "hopper contents (heaped, half shovelled): painted boards, carved panels, lamp stands, a child's clay whistle, bone caskets. Never shown whole: see lore flue_feed")
	k.anchor("prop", back - t * 1.7 + Vector3(0, 1.5, 0), -out, "tally slate on the wall: one column of figures, weights only")
	# The Order's red crates, waiting their turn; a barrow.
	var cp := mid + out * 1.2 + t * 1.55
	k.obox(cp + Vector3(0, 0.45, 0), Basis(Vector3.UP, 0.5), Vector3(0.9, 0.9, 0.9), "cargo_red", true)
	k.obox(cp + out * 1.0 + Vector3(0, 0.45, 0), Basis(Vector3.UP, 0.2), Vector3(0.9, 0.9, 0.9), "cargo_red", true)
	k.obox(cp + out * 0.5 + Vector3(0, 1.3, 0), Basis(Vector3.UP, 0.9), Vector3(0.8, 0.8, 0.8), "cargo_red")
	k.obox(mid + out * 0.9 - t * 1.6 + Vector3(0, 0.4, 0), Basis(Vector3.UP, 1.1) * Basis(Vector3.RIGHT, 0.12), Vector3(0.7, 0.5, 1.3), "iron")
	k.anchor("prop", cp + Vector3(0, 0.9, 0), -out, "red crates of the Order, seals broken, lids off; an iron barrow; two shovels")
	Th.spot(k, hp - out * 1.15 + Vector3(0, 1.55, 0), "flue_feed")
	# Two Hearers at the hopper, backs to the shaft. They do not turn round.
	var yaw := atan2(-out.x, -out.z)
	var text := "Hearer of the Order of the Plain Word: rank and file. Grey robe, no staff, no mark of any kind. He shovels without looking at the shovel. The updraft is loud, and he was told long ago that there is nothing in this shaft worth turning round for."
	Th.actor(k, hp - out * 1.5 - t * 0.85 + Vector3(0, -0.02, 0), yaw + 0.25, "hearer", "Hearer1", "HEARER", text)
	Th.actor(k, hp - out * 1.35 + t * 0.95 + Vector3(0, -0.02, 0), yaw - 0.3, "hearer", "Hearer2", "HEARER", text)
	# A rail along the gallery's inner edge (open at both ends).
	var pts := [M.pol(C, 304, 5.62, y), M.pol(C, 318, 5.62, y), M.pol(C, 332, 5.62, y), M.pol(C, 344, 5.62, y)]
	for i in pts.size() - 1:
		k.rail(pts[i], pts[i + 1])

# ---------------- the damper, the hoist beam, the chains ----------------
static func _damper(k) -> void:
	k.sec("damper")
	var tb := Basis(Vector3.RIGHT, TILT)
	var up := tb * Basis(Vector3.RIGHT, -PI / 2)
	k.pipe(HUB + Vector3(-R, 0, 0), HUB + Vector3(R, 0, 0), 0.32, "iron")                  # the axle, wall to wall
	for sx: float in [-1.0, 1.0]:
		k.box(HUB + Vector3(sx * (R - 0.35), 0, 0), Vector3(0.9, 1.5, 1.7), "iron")        # bearing blocks
	k.lathe("iron", HUB, [Vector2(4.75, -0.14), Vector2(5.2, -0.14), Vector2(5.2, 0.14), Vector2(4.75, 0.14), Vector2(4.75, -0.14)], 32, up)
	k.lathe("iron", HUB, [Vector2(3.1, -0.07), Vector2(3.35, -0.07), Vector2(3.35, 0.07), Vector2(3.1, 0.07), Vector2(3.1, -0.07)], 28, up)
	k.lathe("iron", HUB, [Vector2(1.5, -0.07), Vector2(1.72, -0.07), Vector2(1.72, 0.07), Vector2(1.5, 0.07), Vector2(1.5, -0.07)], 20, up)
	k.lathe("iron", HUB, [Vector2(0.0, -0.3), Vector2(0.75, -0.3), Vector2(0.75, 0.3), Vector2(0.0, 0.3)], 12, up)
	for i in 12:
		var a := TAU * i / 12.0
		k.obox(HUB + tb * (Vector3(cos(a), 0, sin(a)) * 2.9), tb * Basis(Vector3.UP, -a), Vector3(4.4, 0.12, 0.16), "iron")
	for i in 24:                                                                           # the leaves between the spokes: slats, gaps between
		var a := TAU * (float(i) + 0.5) / 24.0
		k.obox(HUB + tb * (Vector3(cos(a), 0, sin(a)) * 4.05), tb * Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.5), Vector3(1.3, 0.05, 0.75), "iron")
		k.obox(HUB + tb * (Vector3(cos(a), 0, sin(a)) * 2.4), tb * Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.5), Vector3(1.25, 0.05, 0.45), "iron")
	var body := StaticBody3D.new()
	body.name = "DamperCol"
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 5.2
	sh.height = 0.3
	cs.shape = sh
	body.add_child(cs)
	body.transform = Transform3D(tb, k.o + HUB)
	k.root.add_child(body)
	k.anchor("prop", HUB, Vector3.UP, "butterfly damper: an iron disc 10 m across on a wall-to-wall axle, tilted open, slatted so the fire shows through. Solid to stand on")
	# Hoist beam high in the shaft; the damper's chains hang from it.
	k.sec("r_top")
	k.box(Vector3(0, 5.6, -11), Vector3(2.0 * R, 0.7, 0.55), "iron")
	for a: float in [0.25, 0.75, 1.25, 1.75]:                                               # four chains, clear of the middle of the view
		var rim := HUB + tb * Vector3(cos(a * PI) * 4.95, 0, sin(a * PI) * 4.95)
		M.chain(k, Vector3(rim.x, 5.3, rim.z), rim)
	k.box(Vector3(-3.5, 5.6, -11), Vector3(0.5, 0.5, 2.0 * R - 3.0), "iron", false)
	k.box(Vector3(3.5, 5.6, -11), Vector3(0.5, 0.5, 2.0 * R - 3.0), "iron", false)
	M.chain(k, HUB + Vector3(0, -0.3, 0), ANCHOR + Vector3(0, 0.5, 0))

# ---------------- the top: landing, slit, vent cap ----------------
static func _top(k) -> void:
	k.sec("cap")
	M.cone(k, "soot", C, R - 0.3, 8.5, 2.6, 12.6, true, 32, true)
	M.disc(k, "iron", C + Vector3(0, 12.6, 0), 0.0, 2.6, Vector3.DOWN, 16, true)
	for i in 8:
		var d := 22.5 + 45.0 * i
		var a := M.pol(C, d, R - 0.5, 8.7)
		var b := M.pol(C, d, 2.6, 12.5)
		k.obox((a + b) / 2.0, Basis.looking_at((b - a).normalized(), Vector3.UP), Vector3(0.55, 0.5, a.distance_to(b)), "scraped")
	M.ledge(k, C, 0, 360, 2.3, 2.9, 12.5, 0.4, "iron", "iron", false)
	# The vent cap the hunter came in by: on the south slope of the cap, its
	# grate torn inward. Night shows through; a shaft of cold light falls on the landing.
	var a0 := M.pol(C, 90, R - 0.3, 8.5)
	var slope := (M.pol(C, 90, 2.6, 12.6) - a0).normalized()
	var nin := Vector3(0, -slope.z, slope.y) * -1.0            # into the shaft (down and north)
	if nin.y > 0.0:
		nin = -nin
	var vc := a0 + slope * 3.1
	var vb := Basis(Vector3.RIGHT, slope, Vector3.RIGHT.cross(slope))
	var n: Node3D = Th.dyn(k, "VentCap", vc + nin * 0.06)
	n.basis = vb
	var night := StandardMaterial3D.new()
	night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	night.albedo_color = Color(0.11, 0.17, 0.34)
	Util.part(n, Vector3.ZERO, Vector3(2.4, 2.8, 0.04), night)
	for sx: float in [-1.0, 1.0]:
		Util.part(n, Vector3(sx * 1.3, 0, 0.0), Vector3(0.22, 3.2, 0.22), Kit.mat("iron"))
		Util.part(n, Vector3(0, sx * 1.5, 0.0), Vector3(2.8, 0.22, 0.22), Kit.mat("iron"))
	for i in 4:                                                                            # the grate, bent in
		var bar := Util.part(n, Vector3(-0.9 + 0.6 * i, -0.2 - 0.25 * (i % 2), 0.0), Vector3(0.07, 2.6, 0.07), Kit.mat("iron"))
		bar.rotation = Vector3(0.5 + 0.2 * i, 0, 0.12 * (i - 1.5))
		bar.position += bar.basis * Vector3(0, 0, 0.0) + Vector3(0, 0, 0.0)
	var beam := BeamFX.sprite(n, Color(0.5, 0.7, 1.0, 0.1), 1.0, "beam")
	beam.top_level = true
	var foot: Vector3 = k.o + Vector3(0, 0.0, -4.6)
	var head: Vector3 = k.o + vc
	beam.global_transform = Transform3D(Basis.looking_at((foot - head).normalized(), Vector3.RIGHT), (head + foot) / 2.0).scaled_local(Vector3(3.2, 3.2, head.distance_to(foot)))
	k.anchor("window", vc, nin, "vent cap in the flue's crown, iron grate torn inward: the way in. Night sky beyond")
	k.anchor("light", Vector3(0, 0.1, -4.6), Vector3.UP, "pool of cold light on the top landing under the vent")
	# The barred slit by the landing's east end: Whitewall by night.
	k.sec("r_top")
	var sd := 61.875
	var so := M.rdir(sd)
	for s: float in [-1.0, 1.0]:
		k.obox(M.pol(C, sd, R + 0.45, 1.3) + M.tdir(sd) * (s * 0.6), M.wall_basis(sd) * Basis(Vector3.UP, s * 0.28), Vector3(0.8, 4.6, 1.3), "scraped", true)
	k.obox(M.pol(C, sd, R + 0.45, -0.25), M.wall_basis(sd), Vector3(1.7, 1.5, 1.3), "scraped", true)
	k.obox(M.pol(C, sd, R + 0.45, 3.35), M.wall_basis(sd), Vector3(1.7, 0.5, 1.3), "scraped", true)
	for by: float in [1.1, 1.9, 2.6]:
		k.obox(M.pol(C, sd, R + 0.5, by), M.wall_basis(sd), Vector3(0.6, 0.06, 0.06), "iron")
	k.blocker(M.pol(C, sd, R + 0.7, 1.3), Vector3(1.8, 4.6, 1.2))
	var ns: Node3D = Th.dyn(k, "NightSlit", M.pol(C, sd, R + 1.05, 1.8))
	ns.basis = M.wall_basis(sd)
	Util.part(ns, Vector3.ZERO, Vector3(1.6, 3.4, 0.04), night)
	var sb := BeamFX.sprite(ns, Color(0.5, 0.7, 1.0, 0.12), 1.0, "beam")
	sb.position = Vector3(0, -0.75, 2.2)
	sb.rotation.x = 0.35
	sb.scale = Vector3(0.7, 2.2, 4.6)
	k.anchor("vista", M.pol(C, sd, R + 1.0, 1.8), so, "through the slit: Whitewall by night from high on the keep. White curtain walls on a drowned mount, the round sea, no lights but the furnace glow")
	Th.spot(k, M.pol(C, sd, R - 0.25, 1.55), "flue_whitewall")
