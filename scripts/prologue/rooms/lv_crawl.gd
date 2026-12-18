extends RefCounted
## UNDERCROFT (CLAUDE PROPOSAL). The maintenance spaces under the berth decks,
## between hold two and the port compartments. Three places and a crawlway:
##   the PUMP ROOM   (floor y -6, at DL3): a tall pointed bay over the ballast
##                   pump in its sump, low pipe aisles either side, one warm
##                   work light at the mouth of conduit 3;
##   CONDUIT 3       1.2 m wide, 1.1 m high: ball form only. West out of the
##                   pump room, north round the pipe chase, then east behind
##                   the pump room's back wall. In order: a bolted grate
##                   (bomb), the step where it climbs the frame (bomb jump,
##                   1.0 m), and near the far end a second grate in the side
##                   wall: the cable locker somebody uses to be unobserved;
##   the STAIR HALL  (y -5 up to y 0): the conduit comes out at the foot of a
##                   stair up to the landing and DL4.
## Lessons: ball form, ball bombs, the bomb jump. Local frame: P.SHIP.
## Everything the ball touches is box collision cut out of three solid masses.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const Bombs := preload("res://scripts/prologue/lv_crawl_bombs.gd")

const LOW := -6.0        # conduit floor before the step (the pump room's floor too)
const HIGH := -5.0       # conduit floor after the step (the stair hall's foot too)
const STEP_X := -27.0    # the step's face
const GRATE1 := Vector3(-29.0, -5.45, -52.0)
const GRATE2 := Vector3(-13.0, -4.45, -55.25)

## A solid block lo..hi with box-shaped holes [lo, hi] cut out of it.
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

## Bars across a slot in a wall (visual) and a flush invisible pane (collision).
## c = centre of the slot on the conduit's wall plane, n = unit normal out of
## the conduit, len along the wall, h high.
static func _bars(k, c: Vector3, n: Vector3, len: float, h: float) -> void:
	var along := n.cross(Vector3.UP).normalized()
	var count := int(len / 0.2)
	for i in count:
		var p := c + along * (-len / 2.0 + (i + 0.5) * len / count) + n * 0.2
		k.box(p, Vector3(0.05, h, 0.05), "trim", false)
	var s := Vector3(0.1, h, len) if absf(n.x) > 0.5 else Vector3(len, h, 0.1)
	k.blocker(c + n * 0.05, s)

static func _cyl(k, p: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = k.o + p + Vector3(0, h / 2.0, 0)
	k.body.add_child(cs)

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var esc: bool = k.alarm
	var warm := Color(1.0, 0.62, 0.3)

	# ================= the pump room (vestibule at DL3) =================
	k.sec("vest")
	k.door_wall(Vector3(-21, -1, -48.5), Vector3(24, 14, 1.0))
	# Floor round the sump (thick, so the sump's sides are closed).
	k.floor_rect(-27, -23, -55, -49, LOW, "floor", 1.7)
	k.floor_rect(-19, -15, -55, -49, LOW, "floor", 1.7)
	k.floor_rect(-23, -19, -51.8, -49, LOW, "floor", 1.7)
	k.floor_rect(-23, -19, -55, -51.8, -7.2, "grate", 0.5)
	k.rail(Vector3(-23, LOW, -51.8), Vector3(-19, LOW, -51.8))
	k.rail(Vector3(-23, LOW, -54.95), Vector3(-23, LOW, -51.8))
	k.rail(Vector3(-19, LOW, -54.95), Vector3(-19, LOW, -51.8))
	# The section: a tall pointed bay over the pump, a low aisle either side.
	k.box(Vector3(-25.5, -0.8, -52), Vector3(3, 3.6, 6), "vault")
	k.box(Vector3(-16.5, -0.8, -52), Vector3(3, 3.6, 6), "vault")
	k.box(Vector3(-21, 1.25, -52), Vector3(6, 0.5, 6), "hull")
	k.vault(Vector3(-21, LOW, -49), Vector3(-21, LOW, -55), 6.0, 3.4, 3.2, 3.0, "vault", false)
	for z: float in [-49.3, -52.0, -54.7]:
		k.arch(Vector3(-21, LOW, z), Vector3(0, 0, 1), 6.0, 3.4, 3.2, 0.4, 0.45)
	for sx: float in [-1.0, 1.0]:
		k.blocker(Vector3(-21 + sx * 2.8, -4.3, -52.0), Vector3(0.4, 3.4, 0.45))
		k.box(Vector3(-21 + sx * 3.2, -2.85, -52), Vector3(0.4, 0.5, 6), "rib", false)          # beam along the aisle
		for z: float in [-50.6, -53.4]:                                                         # aisle ceiling frames
			k.box(Vector3(-21 + sx * 4.6, -2.7, z), Vector3(2.8, 0.2, 0.3), "rib", false)
	# The ballast pump: a tank standing in the sump, up into the vault.
	var tank := Vector3(-21, -7.2, -53.4)
	k.lathe("plate", tank, [Vector2(0.0, 0.0), Vector2(1.25, 0.0), Vector2(1.35, 0.25), Vector2(1.35, 4.3), Vector2(1.2, 4.9), Vector2(0.75, 5.4), Vector2(0.42, 5.55), Vector2(0.42, 8.0)], 14)
	k.lathe("rib", tank, [Vector2(1.38, 0.9), Vector2(1.44, 1.0), Vector2(1.38, 1.1)], 14)
	k.lathe("rib", tank, [Vector2(1.38, 4.0), Vector2(1.44, 4.1), Vector2(1.38, 4.2)], 14)
	k.lathe("glow_red" if esc else "glow_amber", tank, [Vector2(1.37, 2.9), Vector2(1.37, 3.04)], 14)
	_cyl(k, tank, 1.36, 5.6)
	k.box(tank + Vector3(0, 2.3, 1.36), Vector3(0.7, 0.5, 0.08), "trim", false)                 # gauge panel, facing the door
	k.box(tank + Vector3(0, 2.3, 1.41), Vector3(0.5, 0.3, 0.02), "glow_red" if esc else "glow_amber", false)
	k.box(Vector3(-22.4, -6.85, -52.4), Vector3(0.8, 0.7, 0.8), "trim", false)                  # pump motor in the sump
	k.pipe(Vector3(-22.4, -6.6, -52.4), Vector3(-22.4, -6.6, -53.2), 0.2)
	k.anchor("prop", tank, Vector3(0, 0, 1), "ballast pump: riveted tank in a sump, gauge panel, motor, drip trays")
	# Pipe runs: out of the tank into both aisles, along the back wall, up the corners.
	k.pipe(Vector3(-22.3, -3.6, -53.4), Vector3(-26.98, -3.6, -53.4), 0.28)
	k.pipe(Vector3(-19.7, -3.9, -53.4), Vector3(-15.02, -3.9, -53.4), 0.22)
	k.pipe(Vector3(-26.98, -3.55, -54.75), Vector3(-22.5, -3.55, -54.75), 0.16)
	k.pipe(Vector3(-19.5, -3.55, -54.75), Vector3(-15.02, -3.55, -54.75), 0.16)
	k.pipe(Vector3(-26.98, -3.15, -54.8), Vector3(-23.6, -3.15, -54.8), 0.09, "rib")
	k.pipe(Vector3(-15.3, LOW, -54.7), Vector3(-15.3, -2.6, -54.7), 0.2)
	k.pipe(Vector3(-15.3, LOW, -49.4), Vector3(-15.3, -2.6, -49.4), 0.14)
	k.pipe(Vector3(-26.7, LOW, -49.35), Vector3(-26.7, -2.6, -49.35), 0.14)
	k.pipe(Vector3(-15.25, -4.6, -49.5), Vector3(-15.25, -4.6, -54.5), 0.12, "rib")
	k.pipe(Vector3(-15.25, -4.2, -49.5), Vector3(-15.25, -4.2, -54.5), 0.08)
	# Cable trays under the aisle ceilings, lockers in the starboard aisle.
	k.box(Vector3(-26.2, -2.95, -52), Vector3(0.7, 0.06, 5.8), "trim", false)
	k.box(Vector3(-15.9, -2.95, -52), Vector3(0.7, 0.06, 5.8), "trim", false)
	k.box(Vector3(-15.5, -5.0, -51.4), Vector3(1.0, 2.0, 1.8), "trim")                          # valve cabinet
	k.strip(Vector3(-16.01, -4.4, -52.1), Vector3(-16.01, -4.4, -50.7), Vector3(-1, 0, 0), 0.08)
	k.anchor("prop", Vector3(-15.5, LOW, -51.4), Vector3(-1, 0, 0), "valve cabinet, hand wheels, a hose reel")
	# The mouth of conduit 3 in the port wall, and what leads the eye to it.
	for z: float in [-52.72, -51.28]:
		k.box(Vector3(-26.94, -5.35, z), Vector3(0.12, 1.3, 0.16), "rib", false)
	k.box(Vector3(-26.94, -4.74, -52), Vector3(0.12, 0.22, 1.6), "rib", false)
	k.strip(Vector3(-26.98, -4.5, -52.7), Vector3(-26.98, -4.5, -51.3), Vector3(1, 0, 0), 0.1)
	k.strip(Vector3(-22.0, LOW, -50.4), Vector3(-25.2, LOW, -52), Vector3.UP, 0.1)
	k.strip(Vector3(-25.2, LOW, -52), Vector3(-27, LOW, -52), Vector3.UP, 0.1)
	k.anchor("prop", Vector3(-26.9, -4.3, -52), Vector3(1, 0, 0), "stencil over the opening: CONDUIT 3")
	Th.log_terminal(k, Vector3(-26.98, LOW, -50.3), PI / 2, "crawl_note", true)
	# The work light: a lamp on a stand, left on.
	var wl := Vector3(-25.7, LOW, -54.0)
	for a in 3:
		var d := Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0)) * 0.45
		k.pipe(wl + d, wl + Vector3(0, 1.1, 0), 0.03)
	k.pipe(wl + Vector3(0, 1.1, 0), wl + Vector3(0, 1.75, 0), 0.03)
	k.obox(wl + Vector3(0.05, 1.85, 0.08), Basis(Vector3.UP, 0.6), Vector3(0.5, 0.32, 0.14), "trim")
	var wg: Node3D = Th.glint(k, wl + Vector3(0.11, 1.85, 0.17), Color(1.0, 0.75, 0.4, 0.95), 0.5)
	wg.name = "WorkLight"
	k.lamp(wl + Vector3(0.6, 1.9, 0.9), warm, 1.5, 8.5)
	k.lamp(Vector3(-21, -6.5, -52.3), Color(0.3, 0.9, 0.85), 0.9, 5.5, true)                    # down in the sump
	Th.checkpoint(k, Vector3(-21, -4.5, -50.4), Vector3(8, 3, 2.8), Vector3(-21, -5.9, -50.4))
	if esc:
		Th.fire(k, Vector3(-16.6, LOW, -53.3), 1.2, true)
		k.obox(Vector3(-17.2, -5.5, -52.0), Basis.from_euler(Vector3(0.2, 0.5, 1.1)), Vector3(0.7, 0.06, 3.6), "trim")   # a cable tray has come down

	# ================= conduit 3: three solid masses with the crawlway cut out =================
	var c1 := [Vector3(-31.6, LOW, -52.6), Vector3(-27, LOW + 1.1, -51.4)]                      # west, out of the pump room
	var c2 := [Vector3(-31.6, LOW, -56.6), Vector3(-30.4, LOW + 1.1, -51.4)]                    # north, round the pipe chase
	var c3a := [Vector3(-31.6, LOW, -56.6), Vector3(STEP_X, LOW + 1.1, -55.4)]                  # east, to the foot of the step
	var well := [Vector3(STEP_X - 2.6, LOW, -56.6), Vector3(STEP_X, HIGH + 1.1, -55.4)]         # head room for the bomb jump (and for rolling back off the step)
	var chase := [Vector3(-29.9, LOW, -54.9), Vector3(-27.5, -2.4, -53.1)]                      # pipe chase, seen through a grated slot
	var chase_win := [Vector3(-30.4, -5.72, -54.6), Vector3(-29.9, -5.22, -53.4)]
	var alcove := [Vector3(-32.5, 0, -57), Vector3(-28.7, 3.4, -55.2)]                          # valve alcove off the landing
	k.sec("port")
	_carve(k, Vector3(-33, -8, -57), Vector3(-27, 6, -49), [c1, c2, c3a, well, chase, chase_win, alcove])
	_bars(k, Vector3(-30.4, -5.47, -54.0), Vector3(1, 0, 0), 1.2, 0.5)
	for z: float in [-54.5, -54.0, -53.5]:
		k.pipe(Vector3(-28.6, LOW, z), Vector3(-28.6, -2.4, z), 0.14 if z != -54.0 else 0.22, "rib" if z == -54.0 else "trim")
	k.pipe(Vector3(-29.9, -3.6, -53.4), Vector3(-27.5, -3.6, -53.4), 0.28)
	k.strip(Vector3(-27.52, -5.6, -54.0), Vector3(-27.52, -3.0, -54.0), Vector3(-1, 0, 0), 0.25, "glow_amber")   # a warning strip in the chase
	k.lamp(Vector3(-30.2, -5.0, -55.2), Color(0.45, 0.85, 1.0), 0.9, 5.5, true)                 # the turns and the foot of the step

	var c3b := [Vector3(STEP_X, HIGH, -56.6), Vector3(-15, HIGH + 1.1, -55.4)]                  # east, behind the pump room
	var w1a := [Vector3(-25.5, -4.7, -55.4), Vector3(-23.9, -4.2, -55)]                         # grated slots into the pump room
	var w1b := [Vector3(-18.1, -4.7, -55.4), Vector3(-16.5, -4.2, -55)]
	k.sec("back")
	_carve(k, Vector3(-27, -8, -57), Vector3(-15, 6, -55), [c3b, w1a, w1b])
	_bars(k, Vector3(-24.7, -4.45, -55.4), Vector3(0, 0, 1), 1.6, 0.5)
	_bars(k, Vector3(-17.3, -4.45, -55.4), Vector3(0, 0, 1), 1.6, 0.5)

	var c3c := [Vector3(-15, HIGH, -56.6), Vector3(-10.4, HIGH + 1.1, -55.4)]
	var exit := [Vector3(-11.6, HIGH, -57), Vector3(-10.4, HIGH + 1.1, -56.6)]                  # north, into the stair hall
	var branch := [Vector3(-13.6, HIGH, -55.4), Vector3(-12.4, HIGH + 1.1, -54.4)]              # the side branch
	var niche := [Vector3(-14.4, HIGH, -54.4), Vector3(-11.2, -2.4, -51.4)]                     # the cable locker
	k.sec("star")
	_carve(k, Vector3(-15, -8, -57), Vector3(-9, 6, -49), [c3c, exit, branch, niche])

	# Glow strips along the floor of the conduit, and its floor on the map.
	k.sec("duct")
	var line := [Vector3(-27, LOW, -52), Vector3(-31, LOW, -52), Vector3(-31, LOW, -56), Vector3(STEP_X - 0.02, LOW, -56)]
	for i in line.size() - 1:
		k.strip(line[i], line[i + 1], Vector3.UP, 0.08)
	k.strip(Vector3(STEP_X, HIGH, -56), Vector3(-11, HIGH, -56), Vector3.UP, 0.08)
	k.strip(Vector3(-11, HIGH, -56), Vector3(-11, HIGH, -57), Vector3.UP, 0.08)
	k.strip(Vector3(STEP_X + 0.03, HIGH, -56.55), Vector3(STEP_X + 0.03, HIGH, -55.45), Vector3.UP, 0.06, "glow_amber")   # the step's edge
	k.strip(Vector3(STEP_X - 0.45, LOW, -56.45), Vector3(STEP_X - 0.45, LOW, -55.55), Vector3.UP, 0.14, "glow_amber")       # where to set the bomb
	for dz: float in [-0.35, 0.35]:                                                             # two marks up the step's face
		k.strip(Vector3(STEP_X - 0.001, -5.85, -56 + dz), Vector3(STEP_X - 0.001, -5.15, -56 + dz), Vector3(-1, 0, 0), 0.08, "glow_amber")
	for c in [c1, c2, c3a, c3b, c3c, exit, branch]:
		var lo: Vector3 = c[0]
		var hi: Vector3 = c[1]
		k.rb.map_boxes.append([k.o + Vector3((lo.x + hi.x) / 2.0, lo.y - 0.1, (lo.z + hi.z) / 2.0), Vector3(hi.x - lo.x, 0.2, hi.z - lo.z), k.room_id])
	k.lamp(Vector3(-19.0, -4.2, -56.0), Color(0.45, 0.85, 1.0), 0.8, 8.0, true)                 # the long run behind the pump room
	# (a) the bolted grate and (c) the grate over the side branch.
	# (lv_crawl_bombs.gd makes sure a bomb in reach never misses one: see there.)
	var guard := Node.new()
	guard.set_script(Bombs)
	guard.name = "GrateGuard"
	var g1: Node = Th.breakable(k, "grate1", "bomb", GRATE1, Vector3(0.2, 1.1, 1.2))
	var g2: Node = Th.breakable(k, "grate2", "bomb", GRATE2, Vector3(1.2, 1.1, 0.2), "LOCKER GRATE",
		"Light grate over a side branch, hung on two bolts and one wire. It has been taken down and put back many times. A ball bomb will do it faster.")
	if g1:
		g1.name = "Grate1"
		guard.grates.append([g1, Vector3(0.1, 0.55, 0.6)])
	if g2:
		g2.name = "Grate2"
		guard.grates.append([g2, Vector3(0.6, 0.55, 0.1)])
	k.root.add_child(guard)

	# ---- the cable locker (display only: nothing here is a switch) ----
	k.sec("niche")
	k.box(Vector3(-12.8, HIGH + 0.01, -52.9), Vector3(3.2, 0.02, 3.0), "grate", false, true)
	for x: float in [-14.25, -14.05, -13.85]:                                                   # cables up the port wall and over
		k.pipe(Vector3(x, HIGH, -51.6), Vector3(x, -2.45, -51.6), 0.05)
	k.box(Vector3(-12.8, -2.6, -52.9), Vector3(3.0, 0.06, 0.5), "trim", false)
	for z: float in [-53.05, -52.9, -52.75]:
		k.pipe(Vector3(-14.35, -2.52, z), Vector3(-11.25, -2.52, z), 0.04, "rib")
	# The board on its nail: a blank panel only; the picture is the artist's.
	var board := Vector3(-12.6, -3.4, -51.43)
	k.box(board, Vector3(0.3, 0.4, 0.04), "scraped", false)
	k.box(board + Vector3(0, 0.26, 0.0), Vector3(0.03, 0.06, 0.05), "trim", false)
	k.box(board + Vector3(0, -0.5, -0.1), Vector3(0.5, 0.05, 0.22), "trim", false)              # a bracket for a shelf
	k.box(board + Vector3(0.0, -0.46, -0.12), Vector3(0.12, 0.02, 0.12), "plate", false)        # jar lid
	k.anchor("prop", board, Vector3(0, 0, -1), "small hidden painted board on a nail (the picture is in lore crawl_niche: greybox shows a blank board); under it a tallow candle stub in a jar lid and a pinch of incense resin on a bolt head")
	var flame: Node3D = Th.glint(k, board + Vector3(0.0, -0.36, -0.12), Color(1.0, 0.72, 0.35, 0.95), 0.16)
	flame.name = "NicheCandle"
	Util.part(flame, Vector3(0, -0.06, 0), Vector3(0.04, 0.07, 0.04), Kit.mat("scraped"))
	Util.light(flame, Vector3(0, 0.1, -0.5), Color(1.0, 0.68, 0.36), 1.0, 4.5)
	Th.spot(k, board + Vector3(0, -0.05, -0.2), "crawl_niche")
	Th.crate(k, Vector3(-11.85, HIGH, -52.1))
	Th.crate(k, Vector3(-11.85, HIGH, -53.4))

	# ================= the stair hall (to DL4) =================
	k.sec("hall")
	k.door_wall(Vector3(-21, -1, -61.5), Vector3(24, 14, 1.0))
	k.box(Vector3(-32.75, -1, -59), Vector3(0.5, 14, 4), "wall")
	k.box(Vector3(-9.25, -1, -59), Vector3(0.5, 14, 4), "wall")
	k.floor_rect(-13.5, -9.5, -61, -57, HIGH)
	k.stairs(Vector3(-13.5, HIGH, -59), Vector3(-20.5, 0, -59), 4.0)
	k.floor_rect(-32.5, -20.5, -61, -57, 0.0)
	k.box(Vector3(-30.6, 0.01, -56.1), Vector3(3.8, 0.02, 1.8), "grate", false, true)
	k.vault(Vector3(-32.5, 0, -59), Vector3(-9.5, 0, -59), 4.0, 3.7, 2.1, 4.0, "vault", false)
	for a in [[-27.4, 0.0], [-20.6, 0.0], [-17.0, -2.5], [-13.5, HIGH], [-9.9, HIGH]]:      # buttress frames, each down to its own floor
		var x: float = a[0]
		var fy: float = a[1]
		k.arch(Vector3(x, fy, -59), Vector3(1, 0, 0), 4.0, 3.7 - fy, 2.1, 0.35, 0.4)
		for sz: float in [-1.0, 1.0]:
			k.blocker(Vector3(x, (fy + 3.7) / 2.0, -59 + sz * 1.83), Vector3(0.4, 3.7 - fy, 0.35))
	# Pipes climbing out of the undercroft along the aft wall.
	for q in 3:
		k.pipe(Vector3(-12.9 - q * 0.45, HIGH, -57.2), Vector3(-12.9 - q * 0.45, 5.0, -57.2), 0.16 if q != 1 else 0.1, "trim" if q != 1 else "rib")
	k.pipe(Vector3(-9.8, 3.2, -57.25), Vector3(-28.6, 3.2, -57.25), 0.2)
	k.pipe(Vector3(-9.8, 2.75, -57.2), Vector3(-28.6, 2.75, -57.2), 0.1, "rib")
	k.pipe(Vector3(-9.8, -1.2, -60.75), Vector3(-9.8, 4.6, -60.75), 0.22)
	# The conduit's mouth at the foot of the stair.
	for x: float in [-11.72, -10.28]:
		k.box(Vector3(x, -4.35, -57.06), Vector3(0.16, 1.3, 0.12), "rib", false)
	k.box(Vector3(-11, -3.74, -57.06), Vector3(1.6, 0.22, 0.12), "rib", false)
	k.strip(Vector3(-11.7, -3.5, -57.02), Vector3(-10.3, -3.5, -57.02), Vector3(0, 0, -1), 0.1)
	k.strip(Vector3(-11, HIGH, -57), Vector3(-11, HIGH, -58.4), Vector3.UP, 0.08)
	# The landing: the hatch between two piers, the valve alcove at its port end.
	for x: float in [-27.0, -21.0]:
		k.strip(Vector3(x, 0.0, -60.6), Vector3(x, 0.0, -57.4), Vector3.UP, 0.12)
	k.strip(Vector3(-26.4, 0.0, -60.4), Vector3(-21.6, 0.0, -60.4), Vector3.UP, 0.2)
	k.rail(Vector3(-28.7, 0, -57.05), Vector3(-28.7, 0, -55.3), 1.05, false)
	for z: float in [-56.6, -56.1, -55.6]:
		k.pipe(Vector3(-32.2, 0, z), Vector3(-32.2, 3.4, z), 0.16 if z != -56.1 else 0.24, "trim" if z != -56.1 else "rib")
	k.pipe(Vector3(-32.4, 1.3, -55.45), Vector3(-28.8, 1.3, -55.45), 0.2)
	k.pipe(Vector3(-32.4, 2.2, -55.4), Vector3(-28.8, 2.2, -55.4), 0.12, "rib")
	k.anchor("prop", Vector3(-30.6, 0, -55.6), Vector3(0, 0, -1), "valve manifold: hand wheels, tags, a drip bucket")
	k.anchor("emblem_painted_over", Vector3(-24, 5.0, -60.95), Vector3(0, 0, 1), "small Lit Door plate over the hatch, painted out white")
	k.lamp(Vector3(-11.6, -2.4, -59.2), Color(0.3, 0.9, 0.85), 1.0, 7.5, true)                  # foot of the stair
	k.lamp(Vector3(-24, 4.2, -59.0), Color(0.6, 0.8, 1.0), 1.3, 9.0, true)                      # the hatch
	k.strip(Vector3(-32.4, 3.38, -56.1), Vector3(-28.8, 3.38, -56.1), Vector3.DOWN, 0.3, "glow_amber")   # alcove light
	k.lamp(Vector3(-30.8, 2.4, -57.4), Color(1.0, 0.6, 0.25), 1.2, 6.0)                         # warm at the head of the stair
	# The port end wall: the risers come up through the landing here.
	for z: float in [-60.4, -59.7, -59.0, -58.3, -57.6]:
		k.pipe(Vector3(-32.25, 0, z), Vector3(-32.25, 5.4, z), 0.2 if int(z * 10.0) % 2 == 0 else 0.13, "rib" if z == -59.0 else "trim")
	k.box(Vector3(-32.3, 1.5, -59), Vector3(0.3, 0.16, 3.6), "rib", false)
	k.box(Vector3(-32.3, 3.6, -59), Vector3(0.3, 0.16, 3.6), "rib", false)
	k.strip(Vector3(-32.12, 2.6, -60.2), Vector3(-32.12, 2.6, -57.8), Vector3(1, 0, 0), 0.12, "glow_amber")
	Th.checkpoint(k, Vector3(-11.5, -3.5, -59), Vector3(4, 3, 4), Vector3(-11.5, -4.9, -59))
	Th.checkpoint(k, Vector3(-24, 1.5, -59), Vector3(7, 3, 4), Vector3(-24, 0.1, -59.3))
	if esc:
		Th.fire(k, Vector3(-30.5, 0, -58.6), 1.0, false)
	k.finish()
