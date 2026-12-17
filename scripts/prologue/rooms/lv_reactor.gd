extends RefCounted
## THE CROSSING (CLAUDE PROPOSAL). The seventh room and the boss: the reactor
## well of the troopship Palmer, where the ship's four great frames meet.
##
## Plan (local to P.SHIP; angles 0 = +x starboard, 90 = +z aft, centre C):
##   a round shaft, radius 14.6, twenty-four sides. The floor is a ring from
##   radius 6 to the wall, round a well 12 m across and 14 m deep in which the
##   reactor core stands. Four bays are let into the wall at the cardinal
##   points: aft the hatch from the sanctuary (DL6), starboard the hatch to the
##   spine (DL7), forward the arms bay, to port the reactor watch. Four
##   buttress piers stand on the ring at the diagonals, 2.4 x 2.0 m, with a
##   3.2 m lane inside them (by the rail) and a 3.3 m lane behind them (under a
##   flying arch).
## Section: well floor -14, core top -1.3, ring 0, rail 1.05, bay soffits and
##   the gallery 9, pier caps 11, cornice 17, the vault closing to the crown at
##   25, where the upper head of the reactor hangs down to 19.6. A beam stands
##   between the core and the head; the Thurible hangs in it on the reactor's
##   own lifting chains (scripts/prologue/thurible.gd).
## Alarm: the Thurible is in the well and the well is burning; red light,
##   broken chains swinging, wreckage on the ring to go round or hop over.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const Thurible := preload("res://scripts/prologue/thurible.gd")
const Fx := preload("res://scripts/prologue/lv_reactor_fx.gd")

const C := Vector3(0, 0, -100)        # P.PT.reactor_centre
const RS := 14.6                      # shaft radius (corners)
const RW := 6.0                       # well radius
const PIER_R := 10.2                  # piers: centre radius; 2.0 deep, 2.4 wide
const PIERS := [45.0, 135.0, 225.0, 315.0]
const RIBS := [22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5]
const UP := Vector3.UP

## Interactive things (local): the director and the tests read these.
const STATION := Vector3(0, 0, -115.55)                 # arms locker, forward bay, faces aft (+z)
const CRATES := [Vector3(-2.9, 0, -114.9), Vector3(2.9, 0, -114.9)]      # either side of the locker (both states)
const CRATE_DEG := [28.0, 152.0, 208.0, 332.0]          # four more against the wall at radius 13.55 (not in the alarm)
const WATCH_DEG := 64.0                                 # the reactor watch desk on the rail

static func pol(r: float, deg: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(C.x + cos(a) * r, y, C.z + sin(a) * r)

static func out(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a), 0, sin(a))

static func along(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(-sin(a), 0, cos(a))

## Basis with x along the wall and z across it, for a box standing at `deg`.
static func turn(deg: float) -> Basis:
	var t := along(deg)
	return Basis(UP, atan2(-t.z, t.x))

static func sec_of(deg: float) -> String:
	return "q%d" % (int(floor(fposmod(deg, 360.0) / 90.0)))

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var g: Node = k.g
	var esc: bool = k.alarm
	var gone: bool = esc or g.flag("lv_boss_dead")      # the Thurible is in the well
	var core_tag := "glow_fire" if esc else "glow_teal"

	# ---- the ring floor, the rail, the lower wall: one section a quadrant ----
	for q in 4:
		k.sec("q%d" % q)
		var a0 := q * PI / 2.0
		k.ring(C, RW, 7.2, 0.5, 6, a0, a0 + PI / 2.0, "plate")
		k.ring(C, 7.2, RS + 0.1, 0.5, 6, a0, a0 + PI / 2.0, "floor")
		k.round_shaft(C, RS, -0.5, 9.0, 24, [[-1.0, q * 90.0 + 15.0], [q * 90.0 + 75.0, 361.0]], "wall")
		for i in 6:
			var d0 := q * 90.0 + i * 15.0
			k.rail(pol(RW + 0.08, d0), pol(RW + 0.08, d0 + 15.0))
			k.strip(pol(7.32, d0 + 0.6), pol(7.32, d0 + 14.4), UP, 0.14)                    # a line of light round the well
			if i >= 1 and i <= 4:                                                           # wall panels between the bays
				var m := d0 + 7.5
				for sx: float in [-1.0, 1.0]:
					var base := pol(RS * cos(deg_to_rad(7.5)) - 0.02, m) + along(m) * (sx * 1.15)
					k.strip(base + UP * 1.2, base + UP * 7.6, -out(m), 0.12)
		for deg: float in [22.5, 67.5]:                                                     # the deck seams run in to the well
			k.strip(pol(7.6, q * 90.0 + deg), pol(13.9, q * 90.0 + deg), UP, 0.3, "trim")

	# ---- the four bays ----
	# Each is cut 7.6 m wide into the round wall between its corners at -15 and
	# +15 degrees, 9 m high, with a flat back wall. back = how far that wall's
	# face is from the centre.
	var chord := RS * cos(deg_to_rad(15.0))            # 14.10
	for bay: Array in [[0.0, 14.0], [90.0, 15.0], [180.0, 14.8], [270.0, 15.6]]:
		var deg: float = bay[0]
		var back: float = bay[1]
		var o3 := out(deg)
		var t3 := along(deg)
		k.sec(sec_of(deg - 1.0))
		var depth := back - (chord - 0.2)
		var mid := C + o3 * ((back + chord - 0.2) / 2.0)
		k.obox(mid + UP * 9.25, turn(deg), Vector3(8.2, 0.5, depth), "trim", true)          # soffit
		k.obox(mid + UP * -0.27, turn(deg), Vector3(7.7, 0.5, depth + 0.4), "plate", true)  # threshold, 2 cm under the ring
		if back > chord:
			for sx: float in [-1.0, 1.0]:                                                   # jambs
				k.obox(mid + t3 * (sx * 4.03) + UP * 4.5, turn(deg), Vector3(0.5, 10.0, depth + 0.3), "wall", true)
		k.strip(C + o3 * (chord - 0.5) - t3 * 3.0 + UP * 0.01, C + o3 * (chord - 0.5) + t3 * 3.0 + UP * 0.01, UP, 0.2)
	k.sec("q0")
	k.door_wall(Vector3(14.5, 4.5, -100), Vector3(1.0, 10.0, 8.6))                           # DL7, starboard
	k.portal(Vector3(14.0, 0, -100), Vector3(-1, 0, 0))
	k.anchor("emblem_painted_over", Vector3(13.9, 7.2, -100), Vector3(-1, 0, 0), "the Lit Door over the spine hatch, painted out")
	k.sec("q1")
	k.door_wall(Vector3(0, 4.5, -84.5), Vector3(8.6, 10.0, 1.0))                             # DL6, aft: the way in
	k.portal(Vector3(0, 0, -85.0), Vector3(0, 0, -1))
	# Port: the reactor watch. Desks along the back wall, dead screens.
	k.box(Vector3(-15.0, 4.5, -100), Vector3(0.4, 10.0, 8.6), "wall")
	k.arch(C + out(180.0) * (chord - 0.9), out(180.0), 7.4, 4.6, 3.2, 0.55, 0.7)
	k.box(Vector3(-14.35, 0.5, -100), Vector3(0.9, 1.0, 5.6), "trim")
	k.box(Vector3(-14.45, 1.08, -100), Vector3(0.7, 0.16, 5.6), "plate", false)
	for z: float in [-101.9, -100.0, -98.1]:
		k.quad("glow_red" if esc else "glow_ice", Vector3(-14.78, 1.55, z - 0.7), Vector3(-14.78, 1.55, z + 0.7), Vector3(-14.78, 2.45, z + 0.7), Vector3(-14.78, 2.45, z - 0.7), Vector3(1, 0, 0))
		k.box(Vector3(-14.76, 2.0, z), Vector3(0.1, 1.1, 1.6), "trim", false)
	k.anchor("screen", Vector3(-14.7, 2.0, -100), Vector3(1, 0, 0), "three reactor watch screens: containment open, bus unstable, charges waiting")
	k.anchor("prop", Vector3(-13.6, 0, -98.5), Vector3(1, 0, 0), "watch stool knocked over, a cold cup on the desk")
	# Forward: the arms bay. The locker stands in the middle of its back wall.
	k.sec("q2")
	k.box(Vector3(0, 4.5, -115.8), Vector3(8.6, 10.0, 0.4), "wall")
	k.arch(C + out(270.0) * (chord - 0.9), out(270.0), 7.4, 4.6, 3.2, 0.55, 0.7)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 2.2, 3.4, -115.5), Vector3(0.25, 6.4, 0.25), "rib", false)
		k.strip(Vector3(sx * 1.3, 2.9, -115.58), Vector3(sx * 1.3, 5.6, -115.58), Vector3(0, 0, 1), 0.12, "glow_amber" if not esc else "glow_red")
	k.box(Vector3(0, 6.3, -115.45), Vector3(4.7, 0.3, 0.35), "rib", false)
	k.anchor("emblem_scraped", Vector3(0, 7.4, -115.55), Vector3(0, 0, 1), "the Lit Door over the arms bay, scraped back to bare steel")

	# ---- the four piers: the feet of the ship's frames ----
	for deg: float in PIERS:
		k.sec(sec_of(deg))
		var c := pol(PIER_R, deg)
		var o3 := out(deg)
		var t3 := along(deg)
		var pb := turn(deg)
		k.wall(Vector2(c.x - t3.x * 1.2, c.z - t3.z * 1.2), Vector2(c.x + t3.x * 1.2, c.z + t3.z * 1.2), 0.0, 11.0, 2.0, "wall")
		k.obox(c + UP * 0.3, pb, Vector3(2.7, 0.6, 2.3), "trim")
		k.obox(c + UP * 5.6, pb, Vector3(2.6, 0.35, 2.2), "rib")
		k.obox(c + UP * 11.0, pb, Vector3(3.0, 0.7, 2.6), "rib")
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.obox(c + t3 * (sx * 1.2) + o3 * (sz * 1.0) + UP * 5.5, pb, Vector3(0.3, 11.0, 0.3), "rib")
			k.strip(c + t3 * (sx * 1.21) + UP * 1.3, c + t3 * (sx * 1.21) + UP * 5.0, t3 * sx, 0.16)
		k.strip(c - o3 * 1.01 + UP * 6.4, c - o3 * 1.01 + UP * 10.0, -o3, 0.22, core_tag)
		k.arch(c - o3 * 1.0, -o3, 1.9, 2.5, 1.3, 0.22, 0.24, "rib")                         # a blind arch on the face toward the well
		k.strip(pol(7.5, deg), pol(PIER_R - 1.2, deg), UP, 0.5, "trim")
		k.anchor("emblem_scraped" if deg < 180.0 else "emblem_painted_over", c - o3 * 1.02 + UP * 2.4, -o3, "the Lit Door in the blind arch on the pier, toward the well")
		# The flying arch over the lane behind the pier, and the web above it.
		k.arch(pol(12.85, deg), t3, 3.3, 5.2, 2.2, 0.5, 1.4, "rib", false)
		k.obox(pol(12.85, deg, 8.2), pb, Vector3(1.0, 1.6, 3.3), "wall")
		# The frame itself: from the pier cap it leans in and climbs to the crown.
		var arc := [Vector2(PIER_R, 11.2), Vector2(9.95, 14.0), Vector2(9.1, 17.0), Vector2(7.5, 20.0), Vector2(5.5, 22.6), Vector2(3.7, 24.3)]
		k.sec("crown")
		for i in arc.size() - 1:
			var a3 := pol(arc[i].x, deg, arc[i].y)
			var b3 := pol(arc[i + 1].x, deg, arc[i + 1].y)
			var dir := (b3 - a3).normalized()
			k.obox((a3 + b3) / 2.0, Basis(t3, dir.cross(t3), dir), Vector3(1.3, 0.9, (b3 - a3).length() + 0.4), "rib")
			k.obox((a3 + b3) / 2.0 - dir.cross(t3) * 0.48, Basis(t3, dir.cross(t3), dir), Vector3(0.5, 0.1, (b3 - a3).length() + 0.4), "trim")
		# A chain hoist hanging from each frame, well above your head.
		var hang := pol(7.5, deg, 19.6)
		var drop: float = [6.5, 4.5, 7.5, 5.5][PIERS.find(deg)]
		k.pipe(hang, hang - UP * drop, 0.06)
		k.obox(hang - UP * (drop + 0.3), Basis(UP, deg), Vector3(0.5, 0.6, 0.5), "trim")

	# ---- wall ribs, the gallery, the upper drum, the vault and the crown ----
	for deg: float in RIBS:
		k.sec(sec_of(deg))
		k.obox(pol(14.22, deg, 4.5), turn(deg), Vector3(0.55, 9.0, 0.5), "rib")
		k.sec("drum")
		k.obox(pol(14.25, deg, 13.0), turn(deg), Vector3(0.45, 8.0, 0.45), "rib")
		k.sec("crown")
		var arc := [Vector2(14.3, 17.0), Vector2(12.4, 19.9), Vector2(9.45, 22.65), Vector2(6.1, 24.4), Vector2(3.6, 25.3)]
		var t3 := along(deg)
		for i in arc.size() - 1:
			var a3 := pol(arc[i].x, deg, arc[i].y)
			var b3 := pol(arc[i + 1].x, deg, arc[i + 1].y)
			var dir := (b3 - a3).normalized()
			k.obox((a3 + b3) / 2.0, Basis(t3, dir.cross(t3), dir), Vector3(0.4, 0.35, (b3 - a3).length() + 0.2), "rib")
	k.sec("drum")
	k.round_shaft(C, RS, 9.0, 17.0, 24, [], "vault")
	k.ring(C + UP * 9.0, 12.9, RS + 0.1, 0.3, 24, 0.0, TAU, "grate")                          # the gallery (out of reach)
	for i in 24:
		k.rail(pol(12.95, i * 15.0, 9.0), pol(12.95, i * 15.0 + 15.0, 9.0), 1.05, false)
	k.lathe(k.glow_tag(), C, [Vector2(12.88, 8.95), Vector2(12.88, 8.8)], 24)
	k.ring(C + UP * 17.0, 13.7, RS + 0.1, 0.4, 24, 0.0, TAU, "trim")                         # cornice
	k.lathe(k.glow_tag(), C, [Vector2(13.68, 16.55), Vector2(13.68, 16.4)], 24)
	k.anchor("prop", pol(13.8, 100.0, 9.0), -out(100.0), "gallery: tool lockers, a coiled hose, a Crusader watch coat on a hook")
	k.sec("crown")
	k.lathe("vault", C, [Vector2(3.2, 25.6), Vector2(6.2, 24.6), Vector2(9.6, 22.8), Vector2(12.6, 20.0), Vector2(RS, 17.0)], 24)
	k.lathe("hull", C, [Vector2(0.0, 25.9), Vector2(3.3, 25.9)], 12)
	k.ring(C + UP * 24.7, 2.8, 4.1, 0.7, 12, 0.0, TAU, "trim")
	# The upper head of the reactor, hanging through the crown.
	k.lathe("plate", C, [Vector2(0.0, 19.6), Vector2(0.55, 19.7), Vector2(0.9, 20.6), Vector2(1.5, 21.4), Vector2(1.7, 22.6), Vector2(2.5, 23.4), Vector2(2.6, 25.9)], 12)
	k.lathe(core_tag, C, [Vector2(0.97, 20.7), Vector2(1.5, 21.38)], 12)
	k.lathe(core_tag, C, [Vector2(1.74, 22.7), Vector2(2.14, 23.1)], 12)
	for deg: float in Thurible.CHAIN_DEG:                                                    # the lifting winches
		k.obox(pol(Thurible.CHAIN_R, deg, Thurible.CHAIN_Y + 0.35), turn(deg), Vector3(0.9, 0.7, 0.7), "trim")
	k.anchor("prop", C + UP * 24.4, Vector3.DOWN, "three lifting winches on the crown ring, chains down to the Thurible")

	# ---- the well and the core ----
	k.sec("well")
	k.round_shaft(C, RW, -14.0, -0.5, 24, [], "hull")
	k.ring(C + UP * -14.0, 0.0, RW, 0.4, 12, 0.0, TAU, "hull")
	for y: float in [-1.6, -5.6, -9.6]:
		k.lathe(core_tag, C, [Vector2(RW - 0.06, y), Vector2(RW - 0.06, y - 0.25)], 24)
	k.lathe("plate", C, [Vector2(3.4, -13.9), Vector2(3.4, -12.6), Vector2(2.3, -11.6), Vector2(2.3, -4.6), Vector2(2.9, -4.0), Vector2(2.9, -3.0), Vector2(1.7, -1.9), Vector2(1.0, -1.3), Vector2(0.0, -1.3)], 16)
	for band: Array in [[2.33, -10.6, -10.2], [2.33, -7.7, -7.3], [2.93, -3.75, -3.25]]:
		k.lathe(core_tag, C, [Vector2(band[0], band[1]), Vector2(band[0], band[2])], 16)
	k.lathe(core_tag, C, [Vector2(0.85, -1.27), Vector2(0.0, -1.27)], 16)
	for deg: float in PIERS:                                                                # the frames' roots
		k.obox(pol(4.15, deg, -6.0), turn(deg), Vector3(0.9, 1.3, 3.8), "rib")
		k.obox(pol(4.15, deg, -11.0), turn(deg), Vector3(0.7, 0.9, 3.8), "rib")
	for deg: float in [0.0, 90.0, 180.0, 270.0]:
		k.pipe(pol(5.6, deg + 12.0, -13.8), pol(5.6, deg + 12.0, -0.6), 0.22)
		k.pipe(pol(5.5, deg - 14.0, -13.8), pol(5.5, deg - 14.0, -0.6), 0.14)
	k.anchor("steam", C + UP * -1.0, UP, "heat haze over the core's mouth")
	k.anchor("vista", pol(6.6, 90.0, 1.6), Vector3(0, -0.8, -1), "over the rail: the core in the well, the beam going up into the crown")
	# The containment beam between the core and the head (scripted: it flickers).
	var beam := Node3D.new()
	beam.set_script(Fx)
	beam.name = "CoreBeam"
	beam.mode = "beam"
	beam.amp = 0.35 if esc else 0.08
	beam.speed = 23.0 if esc else 5.0
	beam.position = k.o + C + UP * 9.15
	k.root.add_child(beam)
	var bcol := Color(1.0, 0.42, 0.12, 0.6) if esc else Color(0.35, 0.95, 0.9, 0.5)
	for w: float in [0.7, 2.2]:
		var s := BeamFX.sprite(beam, Color(bcol, bcol.a * (1.0 if w < 1.0 else 0.35)), 1.0, "beam")
		s.basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(w, w, 20.9))
	# The unseen wall round the well (see lv_reactor_fx.gd).
	var guard := Node3D.new()
	guard.set_script(Fx)
	guard.name = "WellGuard"
	guard.mode = "guard"
	guard.position = k.o + C
	k.root.add_child(guard)

	# ---- the reactor watch desk on the rail (scan) ----
	k.sec(sec_of(WATCH_DEG))
	var wd := turn(WATCH_DEG)
	k.obox(pol(6.5, WATCH_DEG, 0.55), wd, Vector3(0.7, 1.1, 0.3), "trim", true)
	k.obox(pol(6.56, WATCH_DEG, 1.2), wd * Basis(Vector3.RIGHT, 0.5 * (1.0 if (wd * Vector3(0, 0, 1)).dot(out(WATCH_DEG)) > 0.0 else -1.0)), Vector3(0.8, 0.06, 0.5), core_tag)
	Th.spot(k, pol(6.8, WATCH_DEG, 1.36), "reactor_core")

	# ---- lights ----
	k.lamp(C + UP * -3.5, Color(1.0, 0.42, 0.12) if esc else Color(0.3, 0.95, 0.85), 2.6 if esc else 2.2, 22)      # the core, from below
	k.lamp(C + UP * 15.0, Color(0.45, 0.6, 1.0), 1.5, 22, true)                                                    # the cold shaft
	k.lamp(C + UP * 22.6, Color(1.0, 0.45, 0.15) if esc else Color(0.4, 0.9, 0.85), 1.0, 12)                        # the head in the crown
	k.lamp(Vector3(0, 5.5, -88.5), Color(0.6, 0.8, 1.0), 1.1, 11, true)                                            # the way in
	k.lamp(Vector3(11.0, 5.5, -100), Color(0.6, 0.8, 1.0), 1.0, 11, true)                                          # the way out
	k.lamp(Vector3(0, 4.5, -112.0), Color(1.0, 0.62, 0.3), 1.0, 10)                                                # arms bay
	k.lamp(Vector3(-11.5, 4.5, -100), Color(0.5, 0.75, 1.0), 0.9, 10, true)                                        # the watch

	# ---- things ----
	Th.checkpoint(k, Vector3(0, 1.5, -87.3), Vector3(7.0, 3.0, 4.2), P.PT.reactor_entry)
	Th.station(k, STATION, 0.0, "arms")
	for p: Vector3 in CRATES:
		Th.crate(k, p)
	if not esc:
		for deg: float in CRATE_DEG:
			Th.crate(k, pol(13.55, deg))
	if not gone:
		var boss := Node3D.new()
		boss.set_script(Thurible)
		boss.name = "Thurible"
		boss.position = k.o + C
		k.root.add_child(boss)
	else:
		_aftermath(k, esc)
	k.finish()

## The Thurible is gone: its chains hang broken from the crown. In the alarm
## the well burns and the ring is strewn with what came down.
static func _aftermath(k, esc: bool) -> void:
	var lens := [13.0, 16.5, 9.0]
	for i in 3:
		var n := Node3D.new()
		n.set_script(Fx)
		n.name = "BrokenChain%d" % i
		n.mode = "sway"
		n.amp = 0.16 if esc else 0.05
		n.speed = 1.1 + 0.23 * i
		n.phase = i * 2.1
		n.position = k.o + pol(Thurible.CHAIN_R, Thurible.CHAIN_DEG[i], Thurible.CHAIN_Y)
		k.root.add_child(n)
		var mi := MeshInstance3D.new()
		mi.mesh = Fx.chain_mesh()
		mi.material_override = Kit.mat("iron")
		n.add_child(mi)
		Fx.span(mi, Vector3.ZERO, Vector3(0, -lens[i], 0))
	if not esc:
		return
	# The well, burning.
	var fire: Node3D = Th.dyn(k, "WellFire", C + UP * -1.6)
	var pts := PackedVector3Array()
	for i in 12:
		pts.append(Vector3(cos(i * 2.4) * (0.8 + 0.34 * i), 0, sin(i * 2.4) * (0.8 + 0.34 * i)))
	var ramp := PackedColorArray([Color(1.0, 0.92, 0.55, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.4, 0.07, 0.02, 0.0)])
	BeamFX.emitter(fire, Vector3.ZERO, pts, "spark", 64, 1.25, Vector3(0, 3.6, 0), Vector2(2.2, 4.4), ramp)                 # the body of the fire
	var sparks := BeamFX.emitter(fire, Vector3(0, 2.0, 0), pts, "spark", 30, 1.7, Vector3(0, 7.5, 0), Vector2(0.25, 0.7), ramp)  # and what it throws up the shaft
	sparks.spread = 14.0
	BeamFX.emitter(fire, Vector3(0, 7.5, 0), PackedVector3Array([Vector3(-1.5, 0, 0.5), Vector3(1.2, 0, -1.0), Vector3(0, 0, 1.6)]), "smoke", 26, 4.0, Vector3(0, 3.4, 0), Vector2(2.5, 5.0),
		PackedColorArray([Color(0.2, 0.12, 0.1, 0.0), Color(0.12, 0.1, 0.1, 0.55), Color(0.05, 0.05, 0.06, 0.0)]))
	Util.light(fire, Vector3(0, 3.5, 0), Color(1.0, 0.4, 0.12), 2.4, 18.0)
	k.sec("well")
	k.lathe("brass", C + Vector3(1.6, -13.9, -1.1), [Vector2(0.9, 0.0), Vector2(1.55, 0.7), Vector2(1.85, 1.5), Vector2(1.7, 2.1)], 12, Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, 1.1))
	# Wreckage. Every lane keeps one clear way: the tests walk both.
	k.sec("q0")
	k.obox(pol(12.9, 62.0, 0.75), turn(62.0) * Basis(Vector3.BACK, 0.22), Vector3(1.5, 1.5, 3.0), "grate", true)          # a length of gallery, down across the lane behind the pier line
	k.obox(pol(12.6, 60.0, 1.5), turn(60.0) * Basis.from_euler(Vector3(0.3, 0.4, 0.5)), Vector3(0.1, 1.1, 2.6), "trim")
	k.sec("q2")
	k.obox(pol(7.75, 200.0, 0.6), turn(200.0) * Basis(Vector3.BACK, -0.15), Vector3(1.6, 1.2, 2.4), "rib", true)          # a hoist block and its beam, against the rail
	k.obox(pol(8.6, 196.0, 0.25), turn(196.0) * Basis(UP, 0.5), Vector3(3.2, 0.25, 0.3), "trim")
	k.sec("q3")
	k.obox(pol(10.4, 292.0, 0.2), turn(292.0), Vector3(0.6, 0.4, 6.4), "rib", true)                                       # a fallen rib across the ring: hop it
	k.anchor("sparks", pol(12.9, 62.0, 2.0), UP, "torn gallery cable, arcing")
	k.anchor("sparks", pol(14.0, 315.0, 7.0), -out(315.0), "burst conduit on the flying arch")
	k.anchor("steam", pol(13.5, 140.0, 0.2), UP, "coolant venting from the floor seam")
	for f: Array in [[12.4, 118.0, 1.2, true], [8.4, 250.0, 1.0, true], [13.0, 338.0, 1.0, false], [9.0, 20.0, 0.8, false], [13.2, 232.0, 0.9, false]]:
		Th.fire(k, pol(f[0], f[1]), f[2], f[3])
