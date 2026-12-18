extends RefCounted
## SANCTUARY (CLAUDE PROPOSAL). The troopship's sanctuary, the room the
## sleepers' nave faces: a short pointed nave between two narrow side aisles.
##   forward (-z)  the NICHE WALL: twelve empty niches in two tiers, six each
##                 side of the hatch to the reactor (DL6), standing on two low
##                 platforms. The Readers cleared it on day 41: each niche
##                 keeps its shelf, its empty lamp bracket and a cleaner patch
##                 of steel. The Order's banner hangs over the scraped emblem.
##   aft (+z)      the great bulkhead to the nave, shut under Cade's lockdown.
##   port          DL5 from the wound, into the side aisle.
## In the middle of the central aisle Brother Cade kneels, facing the niche
## wall, in front of a low stand with the burned tablet and one candle: the
## one warm light in a cold, robbed room, and what you see from the door.
## State lv_taken (and the alarm): Cade and the tablet are gone; the candle
## still burns. Local frame: P.SHIP. Floor y 0.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

const PIER_Z := [-77.2, -70.8, -64.4]          # arcade piers stand at x = -5 and x = 5
const NICHE_X := [3.9, 5.1, 6.3]               # niche columns each side of the hatch (mirrored)
const NICHE_Y := [1.5, 4.0]                    # sill of the lower and the upper tier
const STAND := Vector3(0, 0, -78.4)            # the low stand in front of Cade
const COLD := Color(0.55, 0.72, 1.0)

static func _carve(k, lo: Vector3, hi: Vector3, holes: Array, tag := "wall") -> void:
	var parts := [[(lo + hi) / 2.0, hi - lo]]
	for h in holes:
		var hole := [(h[0] + h[1]) / 2.0, h[1] - h[0]]
		var next := []
		for p in parts:
			next.append_array(Util.subtract(p, hole))
		parts = next
	for p in parts:
		k.box(p[0], p[1], tag)

## A kneeling rail from x0 to x1 at z (you kneel on its aft side, facing -z).
static func _rail(k, x0: float, x1: float, z: float) -> void:
	var xm := (x0 + x1) / 2.0
	var len := absf(x1 - x0)
	k.box(Vector3(xm, 0.43, z), Vector3(len, 0.86, 0.26), "trim")
	k.box(Vector3(xm, 0.9, z), Vector3(len + 0.12, 0.08, 0.4), "rib", false)
	k.box(Vector3(xm, 0.08, z + 0.5), Vector3(len, 0.1, 0.4), "iron", false)
	for x: float in [minf(x0, x1) + 0.06, maxf(x0, x1) - 0.06]:
		k.box(Vector3(x, 0.5, z), Vector3(0.12, 1.0, 0.4), "rib", false)

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var g: Node = k.g
	var esc: bool = k.alarm
	var gone: bool = g.flag("lv_taken") or esc      # the Readers have taken Cade and the tablet

	# ================= shell: nave vault, side aisles, arcades =================
	k.sec("floor")
	k.floor_rect(-7, 7, -83, -61, 0.0)
	for sx: float in [-1.0, 1.0]:                                                         # the aisle's edge: a brass line set in the floor
		k.box(Vector3(sx * 1.56, 0.005, -72.2), Vector3(0.08, 0.01, 20.4), "brass", false)
	k.sec("port")
	k.door_wall(Vector3(-7.5, 6.5, -72), Vector3(1.0, 15, 24))
	k.sec("star")
	k.box(Vector3(7.5, 6.5, -72), Vector3(1.0, 15, 24), "wall")
	k.sec("roof")
	k.vault(Vector3(0, 0, -83), Vector3(0, 0, -61), 10.0, 6.5, 5.2, 6.4, "vault", false)
	k.box(Vector3(0, 11.62, -72), Vector3(0.3, 0.3, 22), "rib", false)                    # ridge
	var rib_z: Array = PIER_Z + [-82.75, -61.25]
	for z: float in rib_z:
		k.arch(Vector3(0, 0, z), Vector3(0, 0, 1), 10.0, 6.5, 5.2, 0.45, 0.5, "rib", false)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 6.0, 6.75, -72), Vector3(2.0, 0.5, 22), "vault")               # aisle ceiling
		k.box(Vector3(sx * 5.0, 6.25, -72), Vector3(0.9, 0.5, 22), "rib")                 # the beam the vault springs from
	k.sec("arcade")
	var bays := [[-83.0, PIER_Z[0]], [PIER_Z[0], PIER_Z[1]], [PIER_Z[1], PIER_Z[2]], [PIER_Z[2], -61.0]]
	for sx: float in [-1.0, 1.0]:
		for z: float in PIER_Z:
			k.box(Vector3(sx * 5.0, 3.0, z), Vector3(0.9, 6.0, 0.9), "plate")
			k.box(Vector3(sx * 5.0, 0.25, z), Vector3(1.2, 0.5, 1.2), "trim")
			k.box(Vector3(sx * 5.0, 5.8, z), Vector3(1.1, 0.4, 1.1), "trim", false)
			k.box(Vector3(sx * 6.1, 6.35, z), Vector3(1.8, 0.3, 0.5), "rib", false)       # aisle frame
			k.box(Vector3(sx * 6.86, 3.25, z), Vector3(0.28, 6.5, 0.7), "rib", false)     # and its wall post
		k.box(Vector3(sx * 5.0, 3.0, -61.22), Vector3(0.9, 6.0, 0.45), "plate")           # half pier at the bulkhead
		for b in bays.slice(1):                                                           # (the bay at the niche wall stays open: nothing in front of the niches)
			var span: float = b[1] - b[0]
			var rise := maxf(span / 2.0, 3.0)
			k.arch(Vector3(sx * 5.0, 0, (b[0] + b[1]) / 2.0), Vector3(1, 0, 0), span, 6.0 - rise, rise, 0.4, 0.7, "rib", false)

	# ================= forward: the niche wall and the hatch (DL6) =================
	k.sec("fore")
	k.door_wall(Vector3(0, 6.5, -83.5), Vector3(16, 15, 1.0))
	k.arch(Vector3(0, 0, -82.8), Vector3(0, 0, 1), 6.4, 3.0, 3.3, 0.5, 0.5)
	k.strip(Vector3(-2.4, 0, -82.2), Vector3(2.4, 0, -82.2), Vector3.UP, 0.2)
	for sx: float in [-1.0, 1.0]:
		# The platform that carries the wall, and its steps.
		k.box(Vector3(sx * 5.0, 0.3, -81.7), Vector3(4.0, 0.6, 2.6), "plate", true, true)
		k.stairs(Vector3(sx * 5.0, 0, -79.6), Vector3(sx * 5.0, 0.6, -80.4), 4.0)
		k.strip(Vector3(sx * 3.05, 0.6, -80.45), Vector3(sx * 6.95, 0.6, -80.45), Vector3.UP, 0.08)
		# The wall of niches: a slab with twelve openings, six a side.
		var holes := []
		for nx: float in NICHE_X:
			for ny: float in NICHE_Y:
				var x := sx * nx
				holes.append([Vector3(x - 0.4, ny, -83.0), Vector3(x + 0.4, ny + 1.6, -82.6)])
				k.box(Vector3(x, ny - 0.04, -82.42), Vector3(0.96, 0.08, 0.42), "trim", false)                 # shelf
				k.box(Vector3(x, ny + 0.85, -82.985), Vector3(0.46, 0.8, 0.03), "plate", false)                 # the cleaner patch
				for d: float in [-1.0, 1.0]:                                                                   # pointed hood
					k.obox(Vector3(x + d * 0.24, ny + 1.78, -82.56), Basis(Vector3(0, 0, 1), -d * 0.62), Vector3(0.62, 0.08, 0.14), "rib")
				k.box(Vector3(x + 0.3, ny + 1.25, -82.42), Vector3(0.04, 0.04, 0.4), "brass", false)            # lamp bracket: empty
				k.box(Vector3(x + 0.3, ny + 1.16, -82.24), Vector3(0.03, 0.2, 0.03), "brass", false)
				k.lathe("brass", Vector3(x + 0.3, ny + 1.02, -82.24), [Vector2(0.06, 0.0), Vector2(0.09, 0.0), Vector2(0.09, 0.03), Vector2(0.06, 0.03), Vector2(0.06, 0.0)], 8)
		var lo := Vector3(minf(sx * 3.2, sx * 7.0), 0.6, -83.0)
		var hi := Vector3(maxf(sx * 3.2, sx * 7.0), 6.4, -82.6)
		_carve(k, lo, hi, holes, "wall")
		k.box(Vector3(sx * 5.1, 3.55, -82.5), Vector3(3.8, 0.14, 0.28), "rib", false)                           # string course between the tiers
		k.box(Vector3(sx * 5.1, 6.3, -82.5), Vector3(3.8, 0.2, 0.3), "rib", false)                              # cornice
		k.anchor("prop", Vector3(sx * 5.1, 2.3, -82.8), Vector3(0, 0, 1), "six empty niches (two tiers of three): shelf, empty lamp bracket, a cleaner patch of steel where something hung; screw holes, wax drips")
	# Over the hatch: the scraped emblem, and the Order's plain banner hung over it.
	k.box(Vector3(0, 8.7, -82.97), Vector3(2.8, 3.2, 0.05), "scraped", false)
	k.pipe(Vector3(-1.3, 10.35, -82.8), Vector3(1.3, 10.35, -82.8), 0.05, "brass")
	k.box(Vector3(0, 8.5, -82.8), Vector3(2.1, 3.7, 0.05), "banner", false)
	k.anchor("emblem_scraped", Vector3(0, 8.7, -82.95), Vector3(0, 0, 1), "the Lit Door over the hatch, chiselled flat: only its outline is left")
	k.anchor("banner", Vector3(0, 8.5, -82.8), Vector3(0, 0, 1), "banner of the Order: plain red cloth, no device, hung over the scraped emblem")
	Th.spot(k, Vector3(3.9, 1.95, -82.35), "chapel_stripped")

	# ================= aft: the great bulkhead to the nave, shut =================
	k.sec("aft")
	k.box(Vector3(0, 6.5, -60.5), Vector3(16, 15, 1.0), "wall")
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 4.15, 4.2, -61.35), Vector3(0.9, 8.4, 0.7), "rib")             # frame
		k.box(Vector3(sx * 1.84, 4.15, -61.2), Vector3(3.62, 8.3, 0.4), "plate")          # the two leaves
		for q in 3:                                                                       # raised panels on each leaf
			k.box(Vector3(sx * 1.95, 1.5 + q * 2.65, -61.43), Vector3(2.6, 2.1, 0.08), "iron", false)
		k.strip(Vector3(sx * 3.4, 0, -61.9), Vector3(sx * 0.3, 0, -61.9), Vector3.UP, 0.25, "glow_amber" if not esc else "glow_red")
	k.box(Vector3(0, 8.8, -61.35), Vector3(9.2, 0.9, 0.7), "rib")                         # lintel
	for i in 9:                                                                           # the seam: interlocked teeth
		k.box(Vector3(0.14 if i % 2 == 0 else -0.14, 0.45 + i * 0.9, -61.45), Vector3(0.5, 0.46, 0.12), "trim", false)
	for y: float in [1.7, 4.2, 6.7]:                                                      # three locking bars, thrown
		k.box(Vector3(0, y, -61.56), Vector3(6.6, 0.42, 0.3), "rib")
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(sx * 3.25, y, -61.6), Vector3(0.5, 0.8, 0.42), "trim", false)
		k.box(Vector3(0, y, -61.73), Vector3(0.6, 0.16, 0.04), "glow_red", false)         # held: lockdown
	k.box(Vector3(0, 10.2, -61.03), Vector3(2.4, 1.6, 0.05), "scraped", false)
	k.anchor("emblem_scraped", Vector3(0, 10.2, -61.05), Vector3(0, 0, -1), "the Lit Door over the bulkhead, chiselled flat")
	k.anchor("prop", Vector3(0, 4.2, -61.5), Vector3(0, 0, -1), "the great bulkhead to the sleepers' nave from inside: two leaves, three locking bars thrown, lockdown lights")

	# ================= the nave: kneeling rails, banners, what Cade has made of it =================
	k.sec("nave")
	for sx: float in [-1.0, 1.0]:
		var rows: Array = [-63.6, -65.4, -67.2, -69.0]
		if sx > 0.0:
			rows += [-72.6, -74.4]                                                         # port side stays open at the door
		for z: float in rows:
			if esc and sx < 0.0 and z == -67.2:
				k.obox(Vector3(-3.3, 0.3, -66.7), Basis.from_euler(Vector3(1.3, 0.4, 0.0)), Vector3(2.3, 0.86, 0.26), "trim", true)   # thrown down
			else:
				_rail(k, sx * 2.0, sx * 4.3, z)
		for z: float in [PIER_Z[0], PIER_Z[1]]:                                           # the Order's banners on the piers
			k.box(Vector3(sx * 4.535, 5.0, z), Vector3(0.03, 0.9, 0.7), "scraped", false)
			k.box(Vector3(sx * 4.5, 4.1, z), Vector3(0.04, 2.8, 0.6), "banner", false)
			k.anchor("banner", Vector3(sx * 4.5, 4.1, z), Vector3(-sx, 0, 0), "banner of the Order, plain red, over a scraped pier emblem")
			k.anchor("emblem_scraped", Vector3(sx * 4.535, 5.0, z), Vector3(-sx, 0, 0), "pier emblem, chiselled flat")
	# The corona: a ring of lamp cups hung in the nave. The cups are empty.
	var ring := Vector3(0, 7.4, -70.8)
	k.lathe("brass", ring, [Vector2(1.9, 0.0), Vector2(2.02, 0.0), Vector2(2.02, 0.16), Vector2(1.9, 0.16), Vector2(1.9, 0.0)], 16)
	for i in 8:
		var a := TAU * i / 8.0
		k.lathe("brass", ring + Vector3(cos(a), 0, sin(a)) * 1.96 + Vector3(0, 0.16, 0), [Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.13, 0.14), Vector2(0.11, 0.14), Vector2(0.0, 0.03)], 6)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		k.pipe(ring + Vector3(cos(a), 0, sin(a)) * 1.96 + Vector3(0, 0.16, 0), Vector3(0, 11.5, ring.z), 0.025, "brass")
	k.anchor("prop", ring, Vector3.DOWN, "hanging corona: a brass ring of eight lamp cups on three chains, every cup empty")
	# The stand, the candle (always), the tablet and Cade (until he is taken).
	k.column(STAND, 0.15, 0.98, 6, "trim", true)
	k.box(STAND + Vector3(0, 0.03, 0), Vector3(0.42, 0.06, 0.42), "trim", false)
	k.box(STAND + Vector3(0, 1.0, 0), Vector3(0.46, 0.04, 0.38), "trim", false)
	var candle: Node3D = Th.glint(k, STAND + Vector3(0.15, 1.15, 0.1), Color(1.0, 0.74, 0.36, 0.95), 0.2)
	candle.name = "Candle"
	Util.part(candle, Vector3(0, -0.08, 0), Vector3(0.05, 0.11, 0.05), Kit.mat("scraped"))
	Util.light(candle, Vector3(0, 0.2, 0.5), Color(1.0, 0.66, 0.34), 2.0, 7.5)
	if not gone:
		var brand: Node3D = Th.dyn(k, "Brand", STAND + Vector3(0, 1.02, -0.06))
		var slab := Util.part(brand, Vector3(0, 0.12, 0), Vector3(0.2, 0.24, 0.03), Kit.mat("brick"))
		slab.rotation.x = -0.28
		Util.part(brand, Vector3(0, 0.05, -0.06), Vector3(0.06, 0.1, 0.06), Kit.mat("trim"))            # what it leans on
		var s: Node = Th.spot(k, STAND + Vector3(0, 1.2, 0.12), "brand_tablet")
		s.reparent(brand)
		k.anchor("prop", STAND + Vector3(0, 1.02, -0.06), Vector3(0, 0, 1), "the burned tablet (lore brand_tablet): greybox is a plain clay slab, the painting is the artist's; node Brand")
		var cade: Node3D = Th.actor(k, P.PT.chapel_cade, 0.0, "cade", "Cade", "", "", "cade")
		cade.kneel(true)
	# Where he has been living: the starboard aisle, by the chapel terminal.
	k.sec("star")
	Th.log_terminal(k, Vector3(6.98, 0, -79.0), -PI / 2, "cade_testimony", true)
	k.box(Vector3(6.4, 0.06, -75.4), Vector3(0.8, 0.12, 1.9), "cargo_navy", false)
	k.box(Vector3(6.4, 0.16, -76.2), Vector3(0.7, 0.2, 0.32), "cargo_grey", false)
	k.lathe("iron", Vector3(5.75, 0, -76.3), [Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.11, 0.16), Vector2(0.0, 0.16)], 8)
	k.anchor("prop", Vector3(6.4, 0, -75.4), Vector3(-1, 0, 0), "Cade's bedroll: a Crusader issue blanket, a water flask, ration tins, a tin cup; four days of living on the floor")
	# The muster station in its bay on the starboard wall.
	var st: Vector3 = P.PT.chapel_station
	k.box(Vector3(6.5, 1.8, st.z), Vector3(1.0, 3.6, 2.7), "wall")
	k.arch(Vector3(5.98, 0, st.z), Vector3(-1, 0, 0), 2.6, 2.3, 1.3, 0.2, 0.16)
	Th.station(k, st, -PI / 2, "muster")
	# DL5: the way in from the wound.
	k.sec("port")
	k.arch(Vector3(-6.8, 0, -74), Vector3(1, 0, 0), 6.6, 2.9, 3.4, 0.45, 0.4, "rib", false)
	k.strip(Vector3(-6.2, 0, -76.4), Vector3(-6.2, 0, -71.6), Vector3.UP, 0.2)

	# ================= light: cold everywhere, one candle =================
	k.lamp(Vector3(0, 9.5, -70), COLD, 0.9, 15, true)                                     # high in the nave
	k.lamp(Vector3(0, 6.2, -80.2), Color(0.62, 0.8, 1.0), 1.1, 11, true)                  # the niche wall
	k.lamp(Vector3(0, 4.6, -64.8), Color(0.45, 0.8, 0.9), 1.9, 10, true)                  # the bulkhead
	k.lamp(Vector3(-5.9, 4.6, -74), COLD, 0.7, 6.5, true)                                 # DL5
	k.lamp(Vector3(5.9, 4.2, -69.5), COLD, 0.6, 7.0, true)                                # starboard aisle

	# ================= checkpoints, alarm =================
	Th.checkpoint(k, Vector3(-5.8, 1.5, -74), Vector3(2.4, 3, 5), Vector3(-6.0, 0.1, -74))
	var cp: Node = Th.checkpoint(k, Vector3(0, 1.5, -80.6), Vector3(6, 3, 3.6), Vector3(0, 0.1, -80))
	cp.yaw = 0.0                                                                           # facing DL6
	if esc:
		Th.fire(k, Vector3(-3.3, 0, -65.6), 1.3, true)
		Th.fire(k, Vector3(5.9, 0, -72.2), 1.0, false)
		k.obox(Vector3(4.2, 0.03, -71.0), Basis(Vector3.UP, 0.5), Vector3(0.6, 0.04, 2.8), "banner")     # a banner, down
	k.finish()
