extends RefCounted
## STARBOARD SPINE (CLAUDE PROPOSAL): the way out. A service passage along
## the starboard hull from the reactor (DL7) back aft to the nave gallery
## (DL8, one deck up). The ship is breaking up, the clock is running, and the
## passage asks for everything the Palmer taught, once each, in a row:
##   lock lobby     arms locker (missiles and energy), the bridge channel log
##   the shutter    seized blast shutter: one missile
##   burning run    a plasma main has let go: superheated air, ash mites in it
##   the Tear       the outer hull and the deck are gone for 9 m: one swing
##                  on the cargo anchor, from a catwalk stub, planet below
##   the jam        a blast door stuck 1.1 m off the deck: ball form under it
##   the fall-in    the deck above has pancaked down in three slabs: jump up
##   top landing    the starboard port (the sleeper hold falling away clean),
##                  DL8 to the nave gallery
## Nothing here can trap you: a fall in the Tear puts you back on the stub,
## every slab can be jumped from the one below, and no door is held shut.
## Local frame: P.SHIP. Aft = +z (the way you run), starboard = +x.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

# Route points (local). The tests read these.
const CX := 18.8                                 # centre line of the passage
const W := 5.6                                   # its width: x 16 .. 21.6
const X0 := 16.0
const X1 := 21.6
const STATION := Vector3(24.95, 0, -103.5)       # arms locker, on the lobby's starboard wall
const LOG := Vector3(19.0, 0, -106.95)           # bridge channel terminal, on the bow wall
const SHUTTER := Vector3(18.8, 1.7, -92.5)       # centre of the seized shutter
const SHUTTER_S := Vector3(3.2, 3.4, 0.5)
const HEAT_C := Vector3(18.8, 1.6, -87.0)        # superheated air: centre, size
const HEAT_S := Vector3(5.6, 3.2, 7.0)
const STAGE_H := 1.6                             # the launch stub stands this far above the landing deck
const STUB_FOOT := Vector3(18.8, 0, -81.2)
const STUB_TOP := Vector3(18.8, 1.6, -78.4)
const LAUNCH := Vector3(18.8, 1.6, -76.0)        # jump from here
const LIP_FAR := Vector3(18.8, 0, -67.2)         # far edge of the Tear, 8.8 m from LAUNCH
const G := Vector3(18.8, 12.4, -70.0)            # cargo anchor: 6 m out from LAUNCH, 10.8 m above it
const JAM_Z0 := -60.0                            # the jammed door: a crawlway from here ...
const JAM_Z1 := -57.0                            # ... to here, 2.4 m wide, 1.1 m high
const JAM_H := 1.1
const SLAB1 := 1.7                               # tops of the fallen slabs
const SLAB2 := 3.4
const TOP := 5.0                                 # the upper deck (DL8)
const CP_LOBBY := Vector3(17.5, 0.1, -100.0)
const CP_STUB := Vector3(18.8, 1.7, -77.6)       # where a fall in the Tear puts you back
const CP_FAR := Vector3(18.8, 0.1, -63.5)
const CP_TOP := Vector3(15.0, 5.1, -34.0)
const SPOT_WINDOW := Vector3(21.45, 6.55, -34.0)
const SPACE_DIR := Vector3(0.8, -0.5, 0.3)       # the planet: to starboard and below (the ship has rolled)

## The ragged edge of plating torn away: teeth in the plane x, from the line
## z = z0 out along dz, between heights y0 and y1.
static func _teeth(k, x: float, z0: float, dz: float, y0: float, y1: float, rng: RandomNumberGenerator, tag := "hull") -> void:
	var y := y0
	while y < y1:
		var h := rng.randf_range(1.2, 2.8)
		var l := rng.randf_range(0.8, 3.2)
		var tip := Vector3(x, y + h * rng.randf_range(0.2, 0.8), z0 + dz * l)
		for nx: float in [-1.0, 1.0]:
			k.tri(tag, Vector3(x, y, z0), Vector3(x, y + h, z0), tip, Vector3(nx, 0, 0))
		y += h

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7781

	# ---------------- the lock lobby (inside DL7) ----------------
	k.sec("lobby")
	k.floor_rect(X0, 25.0, -107.0, -93.0, 0.0)
	k.floor_rect(X0, X1, -93.0, -92.0, 0.0)                                              # the shutter's threshold
	k.door_wall(Vector3(15.5, 4.0, -100.0), Vector3(1.0, 9.0, 15.0))                     # port wall: DL7
	k.portal(Vector3(16.0, 0, -100.0), Vector3(1, 0, 0))
	k.box(Vector3(20.5, 4.0, -107.25), Vector3(9.5, 9.0, 0.5), "wall")                    # bow wall
	k.box(Vector3(25.25, 4.0, -100.0), Vector3(0.5, 9.0, 15.0), "wall")                   # starboard wall
	k.box(Vector3(16.6, 4.0, -92.5), Vector3(1.2, 9.0, 1.0), "wall")                      # aft bulkhead round the shutter
	k.box(Vector3(22.7, 4.0, -92.5), Vector3(4.6, 9.0, 1.0), "wall")
	k.box(Vector3(CX, 5.95, -92.5), Vector3(3.2, 5.1, 1.0), "wall")
	k.vault(Vector3(20.5, 0, -107.0), Vector3(20.5, 0, -93.0), 9.0, 4.4, 3.0, 4.0, "vault", false)
	for z: float in [-105.6, -94.4]:                                                     # ribs, clear of the door
		k.arch(Vector3(20.5, 0, z), Vector3(0, 0, 1), 9.0, 4.4, 3.0, 0.4, 0.45, "rib")
	for q in 2:                                                                          # gables at the vault's ends
		var gz := -107.0 if q == 0 else -93.0
		var ap := Kit.arch_pts(9.0, 3.0)
		for i in ap.size() - 1:
			k.quad("wall", Vector3(20.5 + ap[i].x, 4.4 + ap[i].y, gz), Vector3(20.5 + ap[i + 1].x, 4.4 + ap[i + 1].y, gz),
				Vector3(20.5 + ap[i + 1].x, 8.6, gz), Vector3(20.5 + ap[i].x, 8.6, gz), Vector3(0, 0, 1.0 if q == 0 else -1.0))
	# The shutter's frame: heavy jambs and a lintel, hazard light over it.
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(CX + sx * 1.85, 1.9, -93.15), Vector3(0.5, 3.8, 0.4), "iron")
	k.box(Vector3(CX, 3.75, -93.15), Vector3(4.2, 0.5, 0.4), "iron")
	k.strip(Vector3(CX - 1.5, 4.1, -93.02), Vector3(CX + 1.5, 4.1, -93.02), Vector3(0, 0, -1), 0.12, "glow_amber")
	k.strip(Vector3(17.6, 0, -98.0), Vector3(CX, 0, -94.2), Vector3.UP, 0.18)             # guide strip: door -> shutter
	# Lockers and stores along the walls (the arms locker is the Station).
	k.box(Vector3(24.6, 1.2, -97.5), Vector3(0.8, 2.4, 4.0), "trim")
	k.strip(Vector3(24.18, 1.9, -99.2), Vector3(24.18, 1.9, -95.8), Vector3(-1, 0, 0), 0.08)
	k.box(Vector3(22.6, 0.45, -106.4), Vector3(3.2, 0.9, 1.0), "plate")                   # a bench under the bow wall
	k.pipe(Vector3(16.3, 6.2, -106.9), Vector3(24.9, 6.2, -106.9), 0.22)
	k.pipe(Vector3(24.95, 0.2, -93.6), Vector3(24.95, 7.0, -93.6), 0.2)
	k.anchor("emblem_painted_over", Vector3(20.5, 6.6, -106.95), Vector3(0, 0, 1), "the Lit Door on the lobby's bow wall, painted out white")
	k.lamp(Vector3(20.5, 5.6, -100.0), Color(1.0, 0.8, 0.55), 1.6, 12, true)
	k.lamp(Vector3(CX, 3.6, -94.0), Color(1.0, 0.6, 0.22), 1.2, 7)

	# ---------------- the burning run ----------------
	k.sec("burn")
	k.oct_corridor(Vector3(CX, 0, -92.0), Vector3(CX, 0, -82.0), W, 5.0, 1.0)
	k.pipe(Vector3(CX + 1.2, 4.3, -92.0), Vector3(CX + 1.2, 4.3, -88.0), 0.4, "iron")     # the plasma main, burst over the middle
	k.pipe(Vector3(CX + 1.2, 4.3, -86.0), Vector3(CX + 1.2, 4.3, -82.0), 0.4, "iron")
	for q in 4:
		var pb := Basis.looking_at(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.9, -0.2), 1.0 if q % 2 == 0 else -1.0), Vector3.UP)
		k.obox(Vector3(CX + 1.2, 4.3, -87.0 + (0.8 if q % 2 == 0 else -0.8)) + pb * Vector3(0, 0, -0.3), pb, Vector3(0.45, 0.06, 0.8), "iron")
	k.box(Vector3(CX, 0.015, -87.0), Vector3(W - 0.3, 0.03, 7.4), "soot", false)
	for sx: float in [-1.0, 1.0]:
		k.strip(Vector3(CX + sx * 2.6, 0.03, -90.5), Vector3(CX + sx * 2.6, 0.03, -83.5), Vector3.UP, 0.14, "glow_fire")
	k.anchor("steam", Vector3(CX + 1.2, 4.3, -87.0), Vector3(0, -1, 0), "plasma venting from the burst main down across the passage")
	k.lamp(Vector3(CX, 2.6, -87.0), Color(1.0, 0.45, 0.12), 2.8, 12)

	# ---------------- the Tear ----------------
	k.sec("tear")
	k.floor_rect(X0, X1, -82.0, -77.2, 0.0, "floor", 0.6)                                 # near deck
	k.floor_rect(X0, X1, -67.2, -60.0, 0.0, "floor", 0.6)                                 # far deck
	k.box(Vector3(CX, -3.3, -79.6), Vector3(W, 5.4, 4.8), "hull")                         # what the decks stand on
	k.box(Vector3(CX, -3.3, -63.6), Vector3(W, 5.4, 7.2), "hull")
	k.wall(Vector2(15.75, -82.0), Vector2(15.75, -60.0), -6.0, 15.5, 0.5, "wall")         # the inboard wall survives
	k.box(Vector3(CX, 10.25, -82.25), Vector3(W + 0.5, 10.5, 0.5), "wall")                # over the burning run's mouth
	k.box(Vector3(CX, 15.25, -71.0), Vector3(W + 1.0, 0.5, 22.5), "vault")                # roof
	for z: float in [-80.0, -75.5, -71.0, -66.5, -62.0]:                                  # frames on the inboard wall
		k.box(Vector3(16.15, 4.5, z), Vector3(0.4, 21.0, 0.6), "rib", false)
	for y: float in [-2.5, 4.6, 9.4, 13.2]:
		k.box(Vector3(16.1, y, -71.0), Vector3(0.26, 0.4, 21.6), "trim", false)
	k.anchor("emblem_scraped", Vector3(16.05, 7.2, -71.0), Vector3(1, 0, 0), "the Lit Door on the inboard wall of the Tear, scorched, lit from below by the burning planet-side hull")
	# The outer hull is gone from frame to frame: snapped frames, hanging plate, the field.
	for i in 5:
		var fz: float = [-80.0, -75.5, -71.0, -66.5, -62.0][i]
		var up_end: float = [9.0, 12.5, 13.8, 11.0, 7.5][i]
		var low_end: float = [-1.0, -4.5, -6.0, -3.0, 0.5][i]
		k.box(Vector3(21.95, (15.0 + up_end) / 2.0, fz), Vector3(0.5, 15.0 - up_end, 0.5), "rib", false)
		k.box(Vector3(21.95, (low_end - 6.0) / 2.0, fz), Vector3(0.5, low_end + 6.0, 0.5), "rib", false)
		k.obox(Vector3(22.1, up_end - 0.5, fz + 0.2), Basis(Vector3(0, 0, 1), rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(-0.6, 0.6)), Vector3(0.18, 1.6, 0.3), "trim")
	_teeth(k, 21.9, -82.0, 1.0, -6.0, 15.0, rng)
	_teeth(k, 21.9, -60.0, -1.0, -6.0, 15.0, rng)
	for q in 6:                                                                          # roof plating torn along the top
		var z0 := -81.0 + q * 3.6
		k.tri("hull", Vector3(21.9, 15.0, z0), Vector3(21.9, 15.0, z0 + 3.6), Vector3(21.9 + rng.randf_range(-0.3, 0.5), 15.0 - rng.randf_range(0.8, 2.6), z0 + rng.randf_range(0.6, 3.0)), Vector3(-1, 0, 0))
		k.tri("hull", Vector3(21.9, 15.0, z0), Vector3(21.9, 15.0, z0 + 3.6), Vector3(21.9 + rng.randf_range(-0.3, 0.5), 15.0 - rng.randf_range(0.8, 2.6), z0 + rng.randf_range(0.6, 3.0)), Vector3(1, 0, 0))
	for q in 5:                                                                          # the emergency field: faint panes
		var z0 := -82.0 + q * 4.4
		k.quad("field", Vector3(22.3, -9, z0), Vector3(22.3, -9, z0 + 4.4), Vector3(22.3, 15, z0 + 4.4), Vector3(22.3, 15, z0), Vector3(-1, 0, 0))
	k.blocker(Vector3(22.2, 3.0, -71.0), Vector3(0.6, 26.0, 22.5))
	k.anchor("vista", Vector3(20.0, 2.0, -74.0), SPACE_DIR, "the Tear: the planet filling the starboard side, the hull glowing along the keel, debris falling away")
	k.anchor("window", Vector3(22.3, 3.0, -71.0), Vector3(-1, 0, 0), "emergency air field across the missing hull, faint shimmer")
	# The catwalk stub you launch from, the rails, what hangs in the gap.
	k.launch_stub(STUB_FOOT, STUB_TOP, LAUNCH, 1.0, 1.0)
	k.rail(Vector3(21.55, 0, -82.0), Vector3(21.55, 0, -77.3))                            # the open side of both decks
	k.rail(Vector3(21.55, 0, -67.1), Vector3(21.55, 0, -60.2))
	k.rail(Vector3(16.1, 0, -77.25), Vector3(17.5, 0, -77.25))                            # the near deck's edge either side of the stub
	k.rail(Vector3(20.1, 0, -77.25), Vector3(21.5, 0, -77.25))
	k.strip(Vector3(CX, 0, -66.6), Vector3(CX, 0, -60.6), Vector3.UP, 0.18)               # guide strip: landing -> the jam
	for d in [[Vector3(17.2, -2.4, -74.6), 0.5, 3.4], [Vector3(20.3, -3.6, -70.2), -0.4, 2.6], [Vector3(18.4, -1.6, -68.4), 0.9, 1.8]]:   # deck girders left in the gap
		k.obox(d[0], Basis(Vector3.UP, d[1]) * Basis(Vector3.RIGHT, 0.25), Vector3(0.4, 0.5, d[2]), "rib")
	for q in 4:                                                                          # plating hanging off both deck ends
		var hx := X0 + 0.7 + q * 1.4
		k.obox(Vector3(hx, -0.55, -76.9 + rng.randf_range(-0.1, 0.2)), Basis(Vector3.RIGHT, rng.randf_range(0.9, 1.4)), Vector3(1.1, 0.07, rng.randf_range(0.9, 1.6)), "plate")
		k.obox(Vector3(hx, -0.55, -67.5 + rng.randf_range(-0.2, 0.1)), Basis(Vector3.RIGHT, -rng.randf_range(0.9, 1.4)), Vector3(1.1, 0.07, rng.randf_range(0.9, 1.6)), "grate")
	# The overhead cargo rail the anchor hangs from (no collision).
	k.box(Vector3(CX, G.y + 1.3, -71.0), Vector3(0.5, 0.5, 22.0), "trim", false)
	for z: float in [-80.0, -75.5, -66.5, -62.0]:
		k.box(Vector3(CX, (G.y + 1.5 + 15.0) / 2.0, z), Vector3(0.18, 15.0 - G.y - 1.5, 0.18), "trim", false)
	k.box(Vector3(CX, G.y + 0.75, G.z), Vector3(0.22, 0.7, 0.22), "rib", false)
	k.box(Vector3(CX, G.y + 1.0, G.z), Vector3(1.1, 0.3, 0.9), "rib", false)
	k.lamp(Vector3(24.0, -3.0, -71.0), Color(1.0, 0.5, 0.2), 3.2, 30)                    # the burning planet-side, from below
	k.lamp(Vector3(CX, 4.6, -79.0), Color(1.0, 0.8, 0.55), 1.0, 8, true)
	k.lamp(Vector3(CX, 4.0, -63.0), Color(1.0, 0.8, 0.55), 1.0, 9, true)
	k.lamp(Vector3(CX, 13.4, -70.0), Color(0.55, 0.85, 0.9), 0.8, 9)                     # the anchor

	# ---------------- the jam: a blast door stuck 1.1 m off the deck ----------------
	k.sec("jam")
	k.floor_rect(X0, X1, JAM_Z0, JAM_Z1, 0.0, "floor", 0.6)
	k.box(Vector3(16.8, JAM_H / 2.0, -58.5), Vector3(1.6, JAM_H, 3.0), "iron")           # the door's two feet
	k.box(Vector3(20.8, JAM_H / 2.0, -58.5), Vector3(1.6, JAM_H, 3.0), "iron")
	k.box(Vector3(CX, (JAM_H + 15.5) / 2.0, -58.5), Vector3(W + 0.5, 15.5 - JAM_H, 3.0), "iron")   # the door itself, and the bulkhead above
	for sz: float in [-1.0, 1.0]:
		var fz := -58.5 + sz * 1.52
		k.strip(Vector3(CX - 1.2, JAM_H + 0.12, fz), Vector3(CX + 1.2, JAM_H + 0.12, fz), Vector3(0, 0, sz), 0.16, "glow_amber")
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(CX + sx * 1.5, 2.6, fz), Vector3(0.3, 3.0, 0.12), "trim", false)
		k.box(Vector3(CX, 4.2, fz), Vector3(3.3, 0.3, 0.12), "trim", false)
		for q in 3:
			k.box(Vector3(CX, 1.7 + q * 0.7, fz), Vector3(2.6, 0.12, 0.08), "rib", false)
	k.anchor("prop", Vector3(CX, 0.55, -60.0), Vector3(0, 0, -1), "blast door jammed 1.1 m off the deck, its drive burned out: the only way on is under it")

	# ---------------- the fall-in: three slabs of the deck above ----------------
	k.sec("climb")
	k.floor_rect(X0, X1, JAM_Z1, -54.0, 0.0, "floor", 0.6)
	k.box(Vector3(CX, SLAB1 / 2.0, -52.25), Vector3(W, SLAB1, 3.5), "plate")              # z -54 .. -50.5
	k.box(Vector3(CX, SLAB2 / 2.0, -48.75), Vector3(W, SLAB2, 3.5), "plate")              # z -50.5 .. -47
	k.box(Vector3(CX, TOP / 2.0, -43.5), Vector3(W, TOP, 7.0), "plate")                   # z -47 .. -40: the upper deck's end
	for d in [[-54.0, SLAB1], [-50.5, SLAB2], [-47.0, TOP]]:                              # each edge: a lit lip and torn plate
		k.strip(Vector3(X0 + 0.3, d[1], d[0] + 0.12), Vector3(X1 - 0.3, d[1], d[0] + 0.12), Vector3.UP, 0.16, "glow_amber")
		for q in 3:
			k.obox(Vector3(X0 + 1.0 + q * 1.8, d[1] - 0.35, d[0] - 0.25), Basis(Vector3.RIGHT, rng.randf_range(0.7, 1.2)) * Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), Vector3(1.2, 0.07, 0.9), "grate")
	k.obox(Vector3(17.2, SLAB1 + 0.5, -52.6), Basis(Vector3(0, 0, 1), 0.5) * Basis(Vector3.UP, 0.3), Vector3(0.3, 0.3, 2.6), "rib", true)   # a fallen beam on the first slab
	k.wall(Vector2(15.75, JAM_Z1), Vector2(15.75, -40.0), 0.0, 11.5, 0.5, "wall")         # inboard wall up to the landing
	k.wall(Vector2(21.85, JAM_Z1), Vector2(21.85, -36.5), 0.0, 11.5, 0.5, "wall")         # hull side
	k.vault(Vector3(CX, 0, JAM_Z1), Vector3(CX, 0, -40.0), W, 9.0, 2.2, 4.25, "vault", true)
	k.lamp(Vector3(CX, 4.6, -55.0), Color(1.0, 0.8, 0.55), 1.2, 9, true)
	k.lamp(Vector3(CX, 8.2, -48.0), Color(1.0, 0.8, 0.55), 1.2, 10, true)

	# ---------------- top landing: the starboard port, DL8 ----------------
	k.sec("top")
	k.floor_rect(10.0, X1, -40.0, -29.0, TOP, "floor", 0.6)
	k.door_wall(Vector3(9.5, 8.0, -34.5), Vector3(1.0, 7.0, 11.5))                        # port wall: DL8
	k.portal(Vector3(10.0, TOP, -34.0), Vector3(1, 0, 0))
	k.box(Vector3(12.9, 8.0, -40.25), Vector3(6.2, 7.0, 0.5), "wall")                     # bow wall of the landing's port half
	k.box(Vector3(15.8, 8.0, -28.75), Vector3(12.6, 7.0, 0.5), "wall")                    # aft wall
	k.wall(Vector2(21.85, -31.5), Vector2(21.85, -28.5), TOP, 11.5, 0.5, "wall")          # hull side, round the port
	k.box(Vector3(21.85, 5.5, -34.0), Vector3(0.5, 1.0, 5.0), "wall")
	k.box(Vector3(21.85, 10.05, -34.0), Vector3(0.5, 2.9, 5.0), "wall")
	k.blocker(Vector3(21.9, 7.3, -34.0), Vector3(0.3, 2.6, 5.0))                          # the glass
	for z: float in [-36.5, -34.0, -31.5]:
		k.box(Vector3(21.62, 7.3, z), Vector3(0.14, 2.7, 0.16), "trim", false)
	for y: float in [6.0, 8.6]:
		k.box(Vector3(21.62, y, -34.0), Vector3(0.14, 0.16, 5.1), "trim", false)
	k.anchor("window", Vector3(21.85, 7.3, -34.0), Vector3(-1, 0, 0), "starboard port: thick glass, the planet filling it, a second smaller fire falling ahead toward the mountains")
	k.vault(Vector3(CX, TOP, -40.0), Vector3(CX, TOP, -29.0), W, 4.0, 2.2, 5.5, "vault", false)
	k.box(Vector3(12.9, 11.25, -34.5), Vector3(6.2, 0.5, 11.5), "vault")                  # flat ceiling over the port half
	for z: float in [-39.6, -29.4]:
		k.arch(Vector3(12.9, TOP, z), Vector3(0, 0, 1), 5.8, 4.4, 1.6, 0.4, 0.45, "rib")
	k.strip(Vector3(CX, TOP, -44.0), Vector3(CX, TOP, -35.5), Vector3.UP, 0.18)           # guide strip: up the slabs -> round to DL8
	k.strip(Vector3(CX - 0.6, TOP, -34.0), Vector3(11.4, TOP, -34.0), Vector3.UP, 0.18)
	k.box(Vector3(20.9, TOP + 0.45, -30.0), Vector3(1.2, 0.9, 1.6), "trim")               # a stores locker under the port
	k.anchor("emblem_painted_over", Vector3(15.8, 9.2, -28.95), Vector3(0, 0, -1), "the Lit Door on the landing's aft wall, painted out white")
	k.lamp(Vector3(15.0, 9.4, -34.0), Color(1.0, 0.8, 0.55), 1.6, 12, true)
	k.lamp(Vector3(20.6, 7.4, -34.0), Color(1.0, 0.55, 0.25), 2.2, 9)                    # the fire outside the glass

	# ---------------- space ----------------
	Th.space(k, SPACE_DIR)

	# ---------------- things ----------------
	Th.station(k, STATION, -PI / 2, "muster")
	Th.log_terminal(k, LOG, 0.0, "spine_evac", true)
	Th.breakable(k, "shutter", "missile", SHUTTER, SHUTTER_S)
	Th.heat(k, HEAT_C, HEAT_S)
	var vent: Node3D = Th.dyn(k, "SpineVent", Vector3(CX + 1.2, 4.3, -87.0))
	BeamFX.emitter(vent, Vector3.ZERO, PackedVector3Array([Vector3(0, 0, -0.9), Vector3(0, 0, 0.9), Vector3(0.2, -0.2, -0.5), Vector3(-0.2, -0.2, 0.5), Vector3(0, -0.3, 0)]),
		"spark", 48, 0.75, Vector3(-0.6, -5.0, 0), Vector2(0.5, 1.3), PackedColorArray([Color(0.85, 0.95, 1.0, 1.0), Color(1.0, 0.6, 0.18, 0.9), Color(0.5, 0.1, 0.02, 0.0)]))
	BeamFX.sprite(vent, Color(1.0, 0.55, 0.2, 0.55), 2.6)
	# Two ash mites keep to the far half of the run: when the shutter goes they
	# are beyond their sight (10 m) of where you fired from, so the first
	# charge always starts with the whole run between you and them.
	Th.mite(k, Vector3(17.8, 0, -84.4), Vector3(0, 0, 1), 1.2)
	Th.mite(k, Vector3(19.8, 0, -83.6), Vector3(0, 0, -1), 1.2)
	var an: Node = Th.grapple(k, G)
	if an:
		an.scan_name = "CARGO ANCHOR"
	Th.spot(k, SPOT_WINDOW, "spine_window")
	Th.checkpoint(k, Vector3(20.5, 1.6, -100.0), Vector3(9.0, 3.2, 14.0), CP_LOBBY)
	Th.checkpoint(k, Vector3(CX, 2.2, -79.6), Vector3(W, 4.4, 4.8), CP_STUB)
	Th.checkpoint(k, Vector3(CX, 1.6, -63.6), Vector3(W, 3.2, 7.0), CP_FAR)
	Th.checkpoint(k, Vector3(15.8, TOP + 1.6, -34.5), Vector3(11.4, 3.2, 10.6), CP_TOP)
	for p in [Vector3(24.2, 0, -94.2), Vector3(23.2, 0, -105.9), Vector3(16.9, 0, -105.8), Vector3(20.9, 0, -61.0), Vector3(20.7, TOP, -45.6), Vector3(11.0, TOP, -30.0)]:
		Th.crate(k, p)
	# The ship is burning wherever you look.
	Th.fire(k, Vector3(24.3, 0, -106.2), 1.0, true)
	Th.fire(k, Vector3(16.8, 0, -89.6), 1.1, true)
	Th.fire(k, Vector3(21.0, 0, -84.4), 0.9)
	Th.fire(k, Vector3(16.7, 0, -61.2), 0.9, true)
	Th.fire(k, Vector3(16.8, SLAB1, -53.2), 0.8)
	Th.fire(k, Vector3(21.0, SLAB2, -49.6), 0.9, true)
	Th.fire(k, Vector3(11.2, TOP, -39.2), 1.0, true)
	k.finish()
