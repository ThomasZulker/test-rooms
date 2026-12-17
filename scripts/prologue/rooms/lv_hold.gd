extends RefCounted
## RELIQUARY HOLD (CLAUDE PROPOSAL). The third room and the first fight: the
## troopship's cargo hold, given over to the Order. You come in high on the
## starboard gantry (y 0) and look down into container canyons (pit floor
## y -6): white sealed crates of the Order stacked among grey Crusader stores,
## under an underhung crane whose load still hangs over the one crate that
## has been broken open by hand. One hard work lamp hangs over that crate.
##
## Plan (local frame, +x starboard, -z forward):
##   starboard  x -14..-10  gantry (y 0) on a pointed arcade; DL2 at z -30
##   north      z -38..-36  the step row: 2-stack (top -0.8), 1-stack (-3.4),
##                          the way down by hops and back up by held jumps
##   middle                 the arena: the opened crate (an island), the lamp
##   port       x -32..-29  the tall white wall, one alcove with a sentry
##   south      z -24..-22  cross row; behind it the lane to the stairs
##   aft wall               stairs from the pit back to the gantry (the quiet way)
##   forward    z -47..-41  forecourt of DL3 (exit to the undercroft)
## Ceiling: five pointed barrel vaults running across the hold on girders;
## the widest and tallest is the bay of the hatch and the crate.
## The ambush itself is scripts/prologue/lv_hold_fight.gd (node "HoldFight").

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const Fight := preload("res://scripts/prologue/lv_hold_fight.gd")

const PIT := -6.0
const SPRING := 4.5                                   # the vaults spring here
const CRATE := Vector3(-23.3, PIT, -30.0)             # the opened crate (floor centre)
## Vault bays along z: [from, to, rise]. Girders stand on the lines between.
const BAYS := [[-47.0, -41.0, 3.8], [-41.0, -35.0, 3.8], [-35.0, -25.0, 5.2], [-25.0, -20.0, 3.4], [-20.0, -15.0, 3.4]]
const FRAMES := [-41.0, -35.0, -25.0, -20.0]
const PIERS := [-40.0, -36.0, -32.0, -28.0, -24.0, -18.2]
## Small white crates the ash mites come out of: [crate floor centre, where the
## mite appears, its first heading, the middle of its beat].
const HATCHES := [
	[Vector3(-10.75, PIT, -36.1), Vector3(-12.0, PIT + 0.45, -35.3), Vector3(-0.8, 0, 0.6), Vector3(-18.5, PIT + 0.45, -30.4)],
	[Vector3(-10.75, PIT, -23.9), Vector3(-12.0, PIT + 0.45, -24.7), Vector3(-0.8, 0, -0.6), Vector3(-18.5, PIT + 0.45, -29.6)],
	[Vector3(-28.6, PIT, -36.7), Vector3(-27.2, PIT + 0.45, -36.7), Vector3(0, 0, 1), Vector3(-27.2, PIT + 0.45, -31.0)],
	[Vector3(-28.6, PIT, -25.2), Vector3(-26.4, PIT + 0.45, -25.3), Vector3(0, 0, 1), Vector3(-26.4, PIT + 0.45, -29.0)],
]
## Sentry plinths (floor points): the one further from you wakes.
const PLINTHS := [Vector3(-30.2, PIT, -30.0), Vector3(-16.6, PIT, -25.4)]
const PLINTH_H := 2.0

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var g: Node = k.g
	var esc: bool = k.alarm
	_shell(k)
	_gantry(k)
	_stacks(k, esc)
	_crane(k, esc)
	_open_crate(k)
	_lights(k, esc)
	_things(k, g, esc)
	k.finish()

# ---------------- the shell: walls, girders, vaults ----------------
static func _shell(k) -> void:
	k.sec("shell")
	k.floor_rect(-32, -10, -47, -15, PIT, "floor")
	k.door_wall(Vector3(-9.5, 1.5, -31), Vector3(1.0, 17.0, 34.0))            # starboard, DL2
	k.door_wall(Vector3(-21, 1.5, -47.5), Vector3(24.0, 17.0, 1.0))           # forward, DL3
	k.box(Vector3(-32.5, 1.5, -31), Vector3(1.0, 17.0, 34.0), "wall")         # port
	k.box(Vector3(-21, 1.5, -14.5), Vector3(24.0, 17.0, 1.0), "wall")         # aft
	k.portal(Vector3(-10, 0, -30), Vector3(-1, 0, 0))
	k.portal(Vector3(-21, PIT, -47), Vector3(0, 0, 1))
	# Hull plating low on the pit walls, and a kerb strip at the foot of DL3.
	k.box(Vector3(-31.9, -4.6, -45.4), Vector3(0.2, 2.8, 3.0), "hull", false)
	k.strip(Vector3(-24, PIT, -43.0), Vector3(-18, PIT, -43.0), Vector3.UP, 0.16)
	# Across the pit from the hatch, high on the port wall: the Crusader
	# emblem, painted out (a tall white patch under the middle vault).
	k.box(Vector3(-31.95, 6.7, -30), Vector3(0.1, 3.6, 2.2), "plate", false)
	k.box(Vector3(-31.93, 6.7, -30), Vector3(0.08, 4.0, 2.6), "trim", false)
	k.anchor("emblem_painted_over", Vector3(-31.9, 6.7, -30), Vector3(1, 0, 0), "the Lit Door, two storeys tall, painted out white; you face it across the pit as you come in")
	k.sec("roof")
	for b in BAYS:
		var zc: float = (b[0] + b[1]) / 2.0
		k.vault(Vector3(-32, SPRING, zc), Vector3(-10, SPRING, zc), b[1] - b[0], 0.0, b[2], 5.5)
	for z: float in FRAMES:
		k.box(Vector3(-21, 4.2, z), Vector3(22.0, 0.8, 0.8), "rib")                           # girder under the valley
		k.box(Vector3(-21, 3.77, z), Vector3(22.0, 0.07, 1.1), "trim", false)
		for sz: float in [-1.0, 1.0]:
			k.strip(Vector3(-31.2, 4.05, z + sz * 0.4), Vector3(-10.8, 4.05, z + sz * 0.4), Vector3(0, 0, sz), 0.06)
		k.box(Vector3(-31.65, -1.1, z), Vector3(0.7, 9.8, 0.9), "rib")                        # port pilaster, pit floor to girder
		k.box(Vector3(-10.3, 1.9, z), Vector3(0.6, 3.8, 0.8), "rib")                          # starboard pilaster, on the gantry
		k.obox(Vector3(-30.1, 2.8, z), Basis(Vector3.BACK, 0.695), Vector3(3.1, 0.3, 0.4), "rib")   # knee braces
		k.obox(Vector3(-11.4, 3.1, z), Basis(Vector3.BACK, 2.42), Vector3(2.1, 0.26, 0.36), "rib")
	k.anchor("arch", Vector3(-21, SPRING, -30), Vector3(1, 0, 0), "middle vault: the tallest, pointed, ribs every 5.5 m; the crane runs under it")

# ---------------- the gantry, its arcade, the stairs ----------------
static func _gantry(k) -> void:
	k.sec("gantry")
	k.floor_rect(-14, -10, -42, -15, 0.0, "plate", 0.4)
	# Rails with a solid kick plate: the plate stops you walking off, and is
	# low enough to lock on and fire over into the pit (a full-height rail
	# wall would stop shots and the scan visor). In front of the hatch the
	# edge is an open loading gap: the view straight down onto the crate.
	for r in [[Vector3(-14.05, 0, -41.95), Vector3(-14.05, 0, -40.8)], [Vector3(-13.95, 0, -41.95), Vector3(-10.05, 0, -41.95)],
			[Vector3(-14.05, 0, -35.6), Vector3(-14.05, 0, -32.6)], [Vector3(-14.05, 0, -27.4), Vector3(-14.05, 0, -17.85)]]:
		k.rail(r[0], r[1], 1.05, false)
		var mid: Vector3 = (r[0] + r[1]) / 2.0
		var d: Vector3 = (r[1] - r[0]).abs()
		k.box(mid + Vector3(0, 0.25, 0), Vector3(maxf(d.x, 0.1), 0.5, maxf(d.z, 0.1)), "trim")
	for z: float in [-32.6, -27.4]:
		k.box(Vector3(-14.05, 0.65, z), Vector3(0.2, 1.3, 0.2), "rib")
	k.strip(Vector3(-14.25, 0, -32.4), Vector3(-14.25, 0, -27.6), Vector3.UP, 0.22, "glow_amber")
	k.anchor("prop", Vector3(-14.05, 0.9, -30), Vector3(-1, 0, 0), "loading gap in the rail: two posts, a chain unhooked and hanging from one")
	k.strip(Vector3(-14.5, 0, -38.0), Vector3(-14.5, 0, -35.8), Vector3.UP, 0.18, "glow_amber")     # the step-off
	k.strip(Vector3(-12.0, 0, -33.4), Vector3(-12.0, 0, -37.6), Vector3.UP, 0.1)
	k.strip(Vector3(-12.0, 0, -26.6), Vector3(-12.0, 0, -18.4), Vector3.UP, 0.1)
	# The arcade under it: piers and pointed arches along the pit side.
	k.sec("arcade")
	k.box(Vector3(-13.6, -3.2, -41.6), Vector3(0.8, 5.6, 0.8), "rib")
	for z: float in PIERS:
		k.box(Vector3(-13.6, -3.2, z), Vector3(0.8, 5.6, 0.8), "rib")
	for i in PIERS.size() - 1:
		var span: float = PIERS[i + 1] - PIERS[i] - 0.8
		k.arch(Vector3(-13.6, PIT, (PIERS[i] + PIERS[i + 1]) / 2.0), Vector3(1, 0, 0), span, 5.5 - maxf(2.4, span * 0.56), maxf(2.4, span * 0.56), 0.35, 0.6)
	k.box(Vector3(-13.85, -0.65, -29.8), Vector3(0.3, 0.5, 24.4), "trim", false)
	k.strip(Vector3(-10.02, -1.2, -39.0), Vector3(-10.02, -1.2, -21.0), Vector3(-1, 0, 0), 0.08)
	# The quiet way back up: stairs along the aft wall.
	k.sec("aft")
	k.stairs(Vector3(-25, PIT, -16.5), Vector3(-14, 0, -16.5), 2.6)
	k.rail(Vector3(-25, PIT, -17.75), Vector3(-14.1, 0, -17.75), 1.05, false)
	k.strip(Vector3(-26.2, PIT, -17.6), Vector3(-26.2, PIT, -15.4), Vector3.UP, 0.18, "glow_amber")

# ---------------- container stacks: the canyons ----------------
static func _stacks(k, esc: bool) -> void:
	k.sec("fwd")
	k.container(Vector3(-17, PIT, -36.9), PI / 2, "grey", 2)                 # step 1: top -0.8, against the gantry
	k.container(Vector3(-22.5, PIT, -36.9), PI / 2, "navy", 1, 5.0)          # step 2: top -3.4
	k.container(Vector3(-17, PIT, -39.5), PI / 2, "white", 3)                  # behind them: the Order's
	k.container(Vector3(-23, PIT, -39.5), PI / 2, "white", 2)
	k.container(Vector3(-30.7, PIT, -40.8), 0.0, "white", 3)                   # port wall
	k.container(Vector3(-30.7, PIT, -35.4), 0.0, "white", 2, 4.8)
	k.container(Vector3(-11.3, PIT, -44.6), 0.0, "grey", 1, 4.0)             # forecourt, starboard corner
	k.strip(Vector3(-19.6, -0.8, -37.9), Vector3(-19.6, -0.8, -35.9), Vector3.UP, 0.18, "glow_amber")
	k.sec("aft")
	k.container(Vector3(-30.7, PIT, -24.0), 0.0, "white", 3)
	k.container(Vector3(-30.7, PIT, -18.0), 0.0, "navy", 2)
	k.container(Vector3(-17, PIT, -23.1), PI / 2, "grey", 2)                 # the south cross row
	k.container(Vector3(-23, PIT, -23.1), PI / 2, "grey", 3)
	k.container(Vector3(-27.7, PIT, -23.1), PI / 2, "navy", 1, 3.4)
	k.container(Vector3(-11.3, PIT, -17.4), 0.0, "grey", 1, 4.0)             # under the gantry's aft end
	# Sentry plinths: one in the port alcove, one on the south side of the arena.
	k.sec("mid")
	for p: Vector3 in PLINTHS:
		k.column(p, 0.85, PLINTH_H, 8, "rib")
		k.column(p, 1.0, 0.3, 8, "trim", false)
		k.lathe("glow_amber" if not esc else "glow_red", p, [Vector2(0.87, PLINTH_H - 0.22), Vector2(0.87, PLINTH_H - 0.12)], 8)
	k.box(Vector3(-31.9, -3.4, -30), Vector3(0.2, 5.2, 5.6), "hull", false)                 # back of the alcove
	k.anchor("prop", Vector3(-31.6, -3.0, -30), Vector3(1, 0, 0), "alcove between the red stacks: lashing rails, a handler's stencil 'SENTRY: STANDBY'")
	# The mites' crates: small, red, sealed like the big ones.
	for h in HATCHES:
		var c: Vector3 = h[0]
		k.box(c + Vector3(0, 0.55, 0), Vector3(1.3, 1.1, 1.3), "cargo_white")
		k.box(c + Vector3(0, 0.3, 0), Vector3(1.34, 0.1, 1.34), "brass", false)
	if esc:
		# The crane's load has come down across the arena floor: go round it.
		k.container(Vector3(-18.4, PIT, -31.6), 0.5, "white", 1)
		k.obox(Vector3(-20.6, PIT + 0.5, -28.6), Basis.from_euler(Vector3(0.2, 0.9, 0.5)), Vector3(2.4, 0.12, 2.0), "cargo_white")

# ---------------- the crane and its slung load ----------------
static func _crane(k, esc: bool) -> void:
	k.sec("crane")
	for x: float in [-27.3, -17.3]:
		k.box(Vector3(x, 3.6, -28.0), Vector3(0.36, 0.34, 18.0), "trim", false)          # runways, hung under the girders
		k.box(Vector3(x, 3.18, -30.0), Vector3(0.5, 0.5, 2.2), "trim", false)            # end trucks
	for dz: float in [-0.6, 0.6]:
		k.box(Vector3(-22.3, 3.18, -30.0 + dz), Vector3(10.4, 0.5, 0.3), "rib")          # the bridge
	k.box(Vector3(-23.3, 2.75, -30.0), Vector3(1.6, 0.5, 1.5), "trim")                   # trolley
	k.box(Vector3(-23.3, 2.3, -30.0), Vector3(0.7, 0.4, 0.7), "rib", false)              # hoist block
	k.strip(Vector3(-27.4, 2.92, -30.0), Vector3(-17.2, 2.92, -30.0), Vector3.DOWN, 0.1, "glow_amber" if not esc else "glow_red")
	if not esc:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.pipe(Vector3(-23.3 + sx * 0.3, 2.15, -30.0 + sz * 0.3), Vector3(-23.3 + sx * 1.05, 1.62, -30.0 + sz * 2.5), 0.035)
		k.container(Vector3(-23.3, -1.0, -30.0), 0.05, "white", 1)                          # the slung load
		k.anchor("prop", Vector3(-23.3, 1.7, -30), Vector3.DOWN, "spreader and four slings; the load sways a hand's width")
	else:
		k.pipe(Vector3(-23.6, 2.15, -30.3), Vector3(-23.9, -0.6, -30.6), 0.035)
		k.pipe(Vector3(-23.0, 2.15, -29.7), Vector3(-22.6, 0.4, -29.5), 0.035)
	# The work lamp, slung from the bridge over the opened crate.
	k.pipe(Vector3(-20.9, 2.95, -30.6), Vector3(-20.9, -2.2, -30.6), 0.025)
	k.lathe("trim", Vector3(-20.9, -2.75, -30.6), [Vector2(0.42, 0.0), Vector2(0.16, 0.38), Vector2(0.08, 0.55), Vector2(0.0, 0.55)], 10)
	k.box(Vector3(-20.9, -2.72, -30.6), Vector3(0.5, 0.05, 0.5), "glow_white" if not esc else "glow_red", false)

# ---------------- the opened crate ----------------
## A white crate of the Order with one long side torn off by hand. Nothing of
## what the crates hold is modelled: packing only, and one empty space.
static func _open_crate(k) -> void:
	k.sec("mid")
	var c := CRATE
	k.box(c + Vector3(0, 0.08, 0), Vector3(2.6, 0.16, 6.0), "cargo_white", false)
	k.box(c + Vector3(0, 2.52, 0), Vector3(2.6, 0.16, 6.0), "cargo_white", false)
	k.box(c + Vector3(-1.22, 1.3, 0), Vector3(0.16, 2.6, 6.0), "cargo_white", false)
	for sz: float in [-1.0, 1.0]:
		k.box(c + Vector3(0, 1.3, sz * 2.92), Vector3(2.6, 2.6, 0.16), "cargo_white", false)
		k.box(c + Vector3(1.25, 1.3, sz * 2.93), Vector3(0.14, 2.62, 0.16), "trim", false)
	k.box(c + Vector3(1.25, 2.5, 0), Vector3(0.14, 0.22, 6.0), "trim", false)
	k.box(c + Vector3(1.25, 0.1, 0), Vector3(0.14, 0.2, 6.0), "trim", false)
	k.blocker(c + Vector3(0, 1.3, 0), Vector3(2.6, 2.6, 6.0))
	# Packing: bales of cut cloth, and the one fitted space that is empty.
	k.box(c + Vector3(-0.15, 0.86, -1.8), Vector3(1.9, 1.4, 2.0), "banner", false)
	k.box(c + Vector3(0.0, 1.62, -1.9), Vector3(1.5, 0.12, 1.5), "soot", false)
	k.box(c + Vector3(-0.2, 0.7, 1.75), Vector3(1.8, 1.1, 2.1), "soot", false)
	k.box(c + Vector3(-0.3, 1.45, 1.9), Vector3(1.3, 0.4, 1.4), "banner", false)
	k.box(c + Vector3(-0.2, 0.56, -0.05), Vector3(1.8, 0.8, 1.3), "soot", false)
	for dz: float in [-2.3, -1.3, 1.2, 2.3]:
		k.box(c + Vector3(0.78, 0.75, dz), Vector3(0.05, 1.22, 0.08), "brass", false)
	k.box(c + Vector3(0.1, 0.97, -0.05), Vector3(0.8, 0.05, 0.56), "trim", false)
	k.box(c + Vector3(0.1, 0.975, -0.05), Vector3(0.92, 0.03, 0.68), "brass", false)
	# The torn side: one sheet flat on the deck, one hanging by its top edge.
	k.obox(c + Vector3(2.75, 0.04, 1.3), Basis(Vector3.UP, 0.22), Vector3(2.2, 0.06, 2.7), "cargo_white")
	k.obox(c + Vector3(1.62, 1.42, -2.0), Basis(Vector3.BACK, 0.3), Vector3(0.08, 2.3, 1.8), "cargo_white")
	k.box(c + Vector3(2.0, 0.035, -0.6), Vector3(0.34, 0.05, 0.3), "brass", false)
	k.box(c + Vector3(2.5, 0.035, -1.0), Vector3(0.22, 0.05, 0.3), "brass", false)
	k.anchor("prop", c + Vector3(0, 1.0, 0), Vector3(1, 0, 0), "inside the opened crate: packing of cut-up vestments in bales, one empty fitted space the size of a roof tile, ash and gilt on the sill. Model no contents.")
	k.anchor("prop", c + Vector3(2.2, 0.05, -0.8), Vector3.UP, "Order seal snapped in two on the deck, a handprint burned into the torn sheet")

# ---------------- lights ----------------
static func _lights(k, esc: bool) -> void:
	# Cold light turns the white crates grey, so the light that falls on the
	# Order's stacks is warm or white; the steel above is left cold.
	var cold := Color(0.55, 0.8, 1.0)
	var pale := Color(1.0, 0.92, 0.82)
	k.lamp(Vector3(-20.9, -3.1, -30.6), Color(1.0, 0.94, 0.8) if not esc else Color(1.0, 0.3, 0.2), 3.4, 12.0)      # the work lamp: the one hard light
	k.lamp(Vector3(-12.6, 3.0, -30), Color(0.6, 0.86, 1.0), 1.3, 11.0, true)         # the hatch
	k.lamp(Vector3(-19.5, 5.6, -30), Color(0.84, 0.88, 1.0), 2.2, 22.0, true)        # the middle vault, the crane and its load, the emblem
	k.lamp(Vector3(-21, -1.6, -44.2), pale, 1.6, 13.0, true)                         # DL3 forecourt
	k.lamp(Vector3(-27.4, -2.6, -30), Color(1.0, 0.66, 0.4), 2.0, 14.0)              # the white wall and its alcove
	k.lamp(Vector3(-11.8, -2.6, -30), Color(1.0, 0.62, 0.3), 1.0, 9.0)               # under the gantry
	k.lamp(Vector3(-20, 0.6, -19.4), cold, 1.5, 14.0, true)                          # stairs and the aft lane
	k.lamp(Vector3(-19, 2.2, -37.6), pale, 1.6, 12.0, true)                          # the step row
	# The lamp's shaft and bloom (scripted, so the art pass leaves them).
	var n: Node3D = Th.dyn(k, "WorkLamp", Vector3(-20.9, -2.75, -30.6))
	var col := Color(1.0, 0.92, 0.72, 0.45) if not esc else Color(1.0, 0.25, 0.15, 0.45)
	BeamFX.sprite(n, Color(col.r, col.g, col.b, 0.9), 1.3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var top: Vector3 = ax * 0.22
		var bot: Vector3 = ax * 2.6
		var foot := Vector3(-0.5, -3.25, 0.2)
		var pts := [-top, top, foot + bot, foot - bot]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[i])
			st.add_vertex(pts[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = BeamFX.mat(col, "beam")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)

# ---------------- things ----------------
static func _things(k, g: Node, esc: bool) -> void:
	# Scans.
	Th.log_terminal(k, Vector3(-10.7, 0, -23.6), -PI / 2, "hold_manifest")
	Th.log_terminal(k, Vector3(-10.7, PIT, -31.4), -PI / 2, "hold_fauna")
	Th.spot(k, CRATE + Vector3(1.5, 1.5, -0.4), "hold_open_crate")
	# A sealed crate at eye level beside the gantry (the top of the red 3-stack).
	k.sec("fwd")
	k.box(Vector3(-13.98, 1.3, -39.5), Vector3(0.06, 0.5, 0.7), "brass", false)
	k.box(Vector3(-13.94, 1.3, -39.5), Vector3(0.03, 0.08, 0.4), "glow_red", false)
	Th.spot(k, Vector3(-13.8, 1.3, -39.5), "reliquary_crate")
	k.anchor("prop", Vector3(-13.95, 1.3, -39.5), Vector3(1, 0, 0), "every crate of the Order: limewashed white, WEIGHT LOGGED stencilled in black on each side, nothing else; here an Order seal and a weight tag on the crate end, vent slots above it")
	# Checkpoints: the gantry by the hatch; the pit, under the gantry (reached
	# from the foot of the steps too), out of the middle of the fight.
	Th.checkpoint(k, Vector3(-12, 1.5, -30), Vector3(4, 3, 8), P.PT.hold_gantry + Vector3(0, 0.1, 0))
	var pit_at := Vector3(-11.8, PIT + 0.1, -29.0)
	Th.checkpoint(k, Vector3(-12, PIT + 1.5, -30), Vector3(3.6, 3, 8), pit_at)
	Th.checkpoint(k, Vector3(-18.5, PIT + 1.5, -34.2), Vector3(7, 3, 2.6), pit_at)
	# Missiles for the sentry: on the south side of the arena.
	Th.station(k, Vector3(-20.6, PIT, -24.4), PI, "arms")
	if esc:
		Th.fire(k, Vector3(-16.0, PIT, -33.4), 1.5, true)      # by the fallen load
		Th.fire(k, Vector3(-20.6, PIT, -27.6), 1.2, true)
		Th.fire(k, Vector3(-27.6, PIT, -42.6), 1.1, true)      # the forecourt, port side
	else:
		for p in [Vector3(-17.4, -0.8, -37.6), Vector3(-18.6, -0.8, -37.6), Vector3(-24.4, -3.4, -37.5),      # on the steps
				Vector3(-11.0, 0, -21.6), Vector3(-10.9, 0, -20.4),                                           # gantry
				Vector3(-10.8, PIT, -27.4), Vector3(-10.8, PIT, -26.2),                                       # under the gantry
				Vector3(-30.9, PIT, -45.6), Vector3(-30.6, PIT, -46.5),                                       # forecourt, port corner
				Vector3(-18.2, PIT, -21.2), Vector3(-17.0, PIT, -21.2), Vector3(-28.9, PIT, -28.0)]:
			Th.crate(k, p)

	# The ambush (not in the alarm state: by then the hold is empty of them).
	var f := Node3D.new()
	f.set_script(Fight)
	f.name = "HoldFight"
	f.g = g
	f.o = k.o
	f.room = k.root
	f.off = esc
	var opened: bool = g.flag("lv_hold_trap") or esc
	for i in HATCHES.size():
		var h: Array = HATCHES[i]
		var top: Vector3 = h[0] + Vector3(0, 1.17, 0)
		var lid: Node3D = null
		if not opened:
			lid = Th.dyn(k, "HatchLid%d" % i, top)
			Util.part(lid, Vector3.ZERO, Vector3(1.36, 0.14, 1.36), Kit.mat("cargo_white"))
			Util.part(lid, Vector3(0, 0.08, 0), Vector3(0.4, 0.03, 0.4), Kit.mat("brass"))
		f.hatches.append({"crate": top, "at": h[1], "dir": h[2], "beat": h[3], "lid": lid})
	# After the fight the plinth of the sentry that woke stays bare
	# (g.taken["lv_hold:sentry"] = its index, written by the fight).
	var bare: int = int(g.taken.get("lv_hold:sentry", 1)) if (g.flag("lv_hold_clear") or esc) else -1
	for i in PLINTHS.size():
		var top: Vector3 = PLINTHS[i] + Vector3(0, PLINTH_H, 0)
		var dummy: Node3D = null
		if i != bare:
			dummy = _standby_sentry(k, "SentryStandby%d" % i, top, -PI / 2 if i == 0 else 0.0)
		f.plinths.append({"at": top, "dummy": dummy})
	k.root.add_child(f)

## A deck sentry with its shutter down (scripted node: the fight removes it
## when the real one wakes in its place).
static func _standby_sentry(k, node_name: String, p: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Th.dyn(k, node_name, p)
	n.rotation.y = yaw
	Util.part(n, Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 1.4), Kit.mat("trim"))
	Util.part(n, Vector3(0, 0.82, 0), Vector3(1.2, 0.5, 1.2), Kit.mat("iron"))
	Util.part(n, Vector3(0, 0.82, -0.56), Vector3(0.34, 0.1, 0.12), Kit.mat("trim"))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.4, 1.1, 1.4)
	cs.shape = sh
	cs.position = Vector3(0, 0.55, 0)
	body.add_child(cs)
	n.add_child(body)
	var s: Node = Th.spot(k, p + Vector3(0, 0.85, 0), "", "DECK SENTRY, STANDBY", "Crusader deck sentry gun, shutter down. Set to standby in this hold at the handler's request. It will wake for the bridge and for no one else.", "Crusader Records")
	s.reparent(n)
	return n
