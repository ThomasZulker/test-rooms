extends RefCounted
## HULL BREACH (CLAUDE PROPOSAL). A machine compartment on the port side,
## cut open from outside by the boarders. The port hull and most of the deck
## are gone: you walk out of the crawlway (DL4) onto a ledge of deck (A) with
## the ship's frames torn open like ribs, stars to port, the planet below.
## Route: A --a span of catwalk--> island B (between the two dead pump
## housings) --ONE swing on G2--> porch C --> vestibule --> DL5.
## LESSON (Tom, playtest of v29: one idea at a time): the grapple line, once.
## TOM, 2026-12-18: "the things to grapple onto were way too high up in the
## air, and they were far past the actual beam ... so you had to jump while
## locking onto it, and it just didn't work." So the swing is laid out to be
## seen and to forgive:
##  * You climb a stair between the two dead pump housings and turn onto a
##    catwalk that points straight at the anchor. The anchor hangs ahead of
##    the catwalk's torn end and a little ABOVE EYE LINE (6.5 m out, 3 m above
##    the eye: 25 degrees up, 7.2 m away, well inside the line's 16 m), so it
##    is on the screen all the way along the catwalk without looking up.
##  * The catwalk stands STAGE_H (4.6 m) above the deck you land on. The
##    line is never longer than 7.2 m here, so the lowest point of the swing
##    is still above porch C: the swing cannot dip under the far edge, and
##    letting go anywhere past the edge lands you.
##  * The gap (9.3 m) is more than a running jump from that height covers,
##    so the line is what crosses it.
## The reference notes say nothing on how Prime's grapple attaches; the
## engine thread is checking its rule against Prime (attach from the ground).
## GONE since v29: the first swing (a bridge now), the venting plasma conduit
## and its heat (Tom: "I don't like that at all"), both scan spots. One
## logbook entry on A. A fall costs nothing: checkpoints on A, B and C.
## Local frame: P.SHIP. Port = -x, bow = -z. The hull section is an ellipse
## (_ell) in the x-y plane; frames stand every 5 m along z.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const Drift := preload("res://scripts/prologue/lv_breach_drift.gd")

# Route points (local). The tests read these.
const STAGE_H := 4.6                            # the launch catwalk stands this far above the landing deck
const DIR1 := Vector3(-0.6344, 0, -0.7731)      # the first swing: from A's deck edge toward the middle of B's landing pad
const LIP_A := Vector3(-27.0, 0, -68.5)         # middle of A's deck edge, where the catwalk stub crosses it
const LAUNCH_A := Vector3(-27.89, 1.6, -69.58)  # end of A's catwalk stub (LIP_A + DIR1 * 1.4): jump from here
const LIP_B := Vector3(-33.52, 0, -76.45)       # where the first swing crosses B's edge, 8.9 m from LAUNCH_A
const G1 := Vector3(-31.70, 12.4, -74.22)       # the old first anchor: only its bracket is left up there
const STAIR_FOOT := Vector3(-37.0, 0, -80.6)    # the stair between the pump housings
const STAIR_TOP := Vector3(-37.0, 4.6, -87.3)   # ... up to the catwalk (35 degrees)
const LAUNCH_B := Vector3(-28.8, 4.6, -88.5)    # the catwalk's torn end: swing from here
const LIP_B2 := Vector3(-30.0, 0, -88.5)        # B's deck edge facing C (under the catwalk)
const LIP_C := Vector3(-19.5, 0, -88.5)         # C's edge facing B, 9.3 m from LAUNCH_B
const G2 := Vector3(-22.3, 9.2, -88.5)          # anchor: 6.5 m out from LAUNCH_B, 3.0 m above the eye of someone standing there
const CP_A := Vector3(-25.4, 0.1, -66.6)        # where a fall puts you back: on A's deck, at the bridge
const CP_B := Vector3(-36.0, 0.1, -79.4)        # B, landing pad
const CP_B2 := Vector3(-33.0, 4.7, -88.5)       # B, on the launch catwalk
const CP_C := Vector3(-15.0, 0.1, -86.0)        # C
const LOG_AT := Vector3(-22.6, 0, -67.6)        # the damage report's terminal (floor point): ahead of you out of DL4, beside the way to the bridge
const SPACE_DIR := Vector3(-0.62, -0.6, -0.5)   # toward the planet: port, below, a little ahead

# Hull section: ellipse centre and half-axes. Angle 0 = crown, 90 = port side, 180 = keel.
const ECX := -20.0
const ECY := 2.0
const EA := 24.8
const EB := 14.5
const FRAMES := [-63.5, -68.5, -73.5, -78.5, -83.5, -89.0]
const UP_END := [62.0, 38.0, 71.0, 30.0, 55.0, 78.0]          # where each frame's upper half is torn off
const ROOF_END := [28.0, 22.0, 34.0, 18.0, 30.0, 40.0]        # where the roof plating ends at that frame
const LOW_END := [150.0, 128.0, 160.0, 118.0, 98.0, 98.0]     # where the lower half is torn off (98 = reaches the deck)
const KEEL_END := [168.0, 160.0, 172.0, 152.0, 146.0, 150.0]  # where the bottom plating ends

static func _ell(deg: float, z: float, s := 1.0) -> Vector3:
	var t := deg_to_rad(deg)
	return Vector3(ECX - EA * s * sin(t), ECY + EB * s * cos(t), z)

## A piece of hull frame along the section from angle d0 to d1.
static func _rib(k, z: float, d0: float, d1: float, tag := "rib", sec := 0.8, wid := 0.6) -> void:
	var n := maxi(1, int(ceil(absf(d1 - d0) / 6.0)))
	for i in n:
		var p0 := _ell(lerpf(d0, d1, float(i) / n), z)
		var p1 := _ell(lerpf(d0, d1, float(i + 1) / n), z)
		var d := p1 - p0
		var t3 := d.normalized()
		var n3 := Vector3(0, 0, 1).cross(t3).normalized()
		k.obox((p0 + p1) / 2.0, Basis(t3, n3, Vector3(0, 0, 1)), Vector3(d.length() + 0.12, sec, wid), tag)

## The snapped end of a frame at angle deg: a few thinner, twisted pieces.
static func _snap(k, z: float, deg: float, dir: float, rng: RandomNumberGenerator) -> void:
	var p := _ell(deg, z)
	var along := (_ell(deg + dir * 4.0, z) - p).normalized()
	for i in 3:
		var b := Basis.looking_at(along + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.3), rng.randf_range(-0.6, 0.6)), Vector3.UP)
		var len := rng.randf_range(0.9, 2.2)
		k.obox(p + b * Vector3(0, 0, -len * 0.5) + Vector3(0, 0, (i - 1) * 0.18), b, Vector3(0.16, rng.randf_range(0.2, 0.5), len), "trim" if i == 1 else "rib")

## Torn plating hanging off a deck edge from a to b.
static func _shards(k, a: Vector3, b: Vector3, n: int, rng: RandomNumberGenerator, tag := "plate") -> void:
	var d := b - a
	var along := d.normalized()
	var out := along.cross(Vector3.UP).normalized()
	for i in n:
		var t := (i + rng.randf_range(0.15, 0.85)) / n
		var w := rng.randf_range(0.7, 1.7)
		var l := rng.randf_range(0.6, 1.9)
		var droop := rng.randf_range(0.25, 1.25)
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP)) * Basis(Vector3.RIGHT, droop) * Basis(Vector3.UP, rng.randf_range(-0.2, 0.2))
		var dn := basis * Vector3(0, 0, 1)
		k.obox(a + d * t + dn * (l * 0.5) + Vector3(0, -0.12, 0) - out * 0.02, basis, Vector3(w, 0.07, l), tag if rng.randf() > 0.3 else "hull")

## The ragged edge of a wall torn off toward port: teeth from x0 out, on the plane z.
static func _fringe(k, x0: float, z: float, y0: float, y1: float, rng: RandomNumberGenerator, tag := "wall") -> void:
	var y := y0
	while y < y1:
		var h := rng.randf_range(1.6, 3.6)
		var l := rng.randf_range(1.2, 5.5)
		var tip := Vector3(x0 - l, y + h * rng.randf_range(0.2, 0.8), z)
		for nz: float in [-1.0, 1.0]:
			k.tri(tag, Vector3(x0, y, z), Vector3(x0, y + h, z), tip, Vector3(0, 0, nz))
		y += h

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var esc: bool = k.alarm
	var rng := RandomNumberGenerator.new()
	rng.seed = 4104

	# ---------------- ledge A: what is left of the deck inside DL4 ----------------
	k.sec("a")
	k.floor_poly(PackedVector2Array([Vector2(-17.25, -62), Vector2(-30.5, -62), Vector2(-30.5, -65), Vector2(-29.17, -67.25),
		Vector2(-24.83, -69.75), Vector2(-21, -69.3), Vector2(-17.25, -67.5)]), 0.0, "floor", 0.6)
	k.door_wall(Vector3(-25.0, 2.5, -62.5), Vector3(16.5, 29.0, 1.0))                  # aft bulkhead, x -33.25 .. -16.75
	_fringe(k, -33.25, -62.5, -12.0, 15.0, rng)
	k.portal(Vector3(-24, 0, -63.0), Vector3(0, 0, -1))
	k.anchor("emblem_scraped", Vector3(-24, 9.4, -62.95), Vector3(0, 0, -1), "the Lit Door over the crawlway hatch, scorched")
	# A span of the old catwalk still crosses from A to island B: you walk it,
	# with the hole and the planet under you. (v29 had a grapple swing here as
	# well. Tom's playtest: one idea at a time, so the room keeps one swing.)
	k.catwalk([LIP_A + Vector3(0, 0.02, 0) - DIR1 * 0.4, LIP_B + Vector3(0, 0.02, 0) + DIR1 * 0.4], 2.4, true)
	k.strip(Vector3(-24.2, 0, -64.4), LIP_A - DIR1 * 0.6, Vector3.UP, 0.18)
	k.rail(Vector3(-24.7, 0, -69.65), Vector3(-21.05, 0, -69.2))
	k.rail(Vector3(-20.9, 0, -69.15), Vector3(-17.4, 0, -67.5))
	k.rail(Vector3(-29.1, 0, -67.3), Vector3(-28.2, 0, -67.82))                         # the deck edge either side of the stub
	k.rail(Vector3(-25.75, 0, -69.22), Vector3(-24.9, 0, -69.7))
	# stringers and risers on the aft bulkhead
	k.box(Vector3(-25.0, 8.9, -63.15), Vector3(16.4, 0.35, 0.3), "trim", false)
	k.box(Vector3(-25.0, 12.6, -63.15), Vector3(16.4, 0.35, 0.3), "trim", false)
	k.pipe(Vector3(-31.6, -11.5, -63.3), Vector3(-31.6, 13.5, -63.3), 0.3)
	k.pipe(Vector3(-32.4, -11.5, -63.25), Vector3(-32.4, 9.0, -63.25), 0.16)
	_shards(k, Vector3(-29.17, 0, -67.25), Vector3(-30.5, 0, -65), 2, rng)
	_shards(k, Vector3(-24.83, 0, -69.75), Vector3(-29.17, 0, -67.25), 2, rng, "grate")
	_shards(k, Vector3(-17.25, 0, -67.5), Vector3(-24.83, 0, -69.75), 5, rng)
	_shards(k, Vector3(-30.5, 0, -65), Vector3(-30.5, 0, -62.2), 2, rng)
	k.container(Vector3(-20.2, 0, -65.4), 0.0, "grey", 1, 4.4)                         # a stores module, with a crate tucked behind it
	# The spent breaching frame, thrown back onto the deck edge: a square of
	# black iron you look through at the hole it made.
	var fb := Basis(Vector3(0, 0, 1), 0.2) * Basis(Vector3.UP, 0.06)
	var fc := Vector3(-29.85, 1.85, -64.8)
	for s: float in [-1.0, 1.0]:
		k.obox(fc + fb * Vector3(0, 0, s * 1.55), fb, Vector3(0.34, 3.6, 0.34), "iron", true)       # uprights
		k.obox(fc + fb * Vector3(0, s * 1.62, 0), fb, Vector3(0.34, 0.34, 3.44), "iron")            # top, bottom
		for q in 3:
			k.obox(fc + fb * Vector3(-0.2, (q - 1) * 1.05, s * 1.55), fb, Vector3(0.14, 0.5, 0.46), "brass")   # spent charge shoes
	k.obox(fc + fb * Vector3(0.1, 1.95, -0.9), fb * Basis(Vector3.RIGHT, 0.5), Vector3(0.2, 0.2, 1.5), "iron")
	k.box(Vector3(-29.4, 0.015, -64.8), Vector3(2.0, 0.03, 4.2), "soot", false)
	k.anchor("prop", fc, Vector3(1, 0, 0), "spent breaching frame of the Order: black iron, brass charge shoes, scorched")

	# ---------------- the surviving bulkhead and the vestibule behind it ----------------
	k.sec("bulk")
	k.wall(Vector2(-17, -62), Vector2(-17, -80), -12.0, 16.6, 0.5, "wall")
	for zc: float in [-65.0, -71.0, -77.0]:                                            # blind arcade on its open face
		k.arch(Vector3(-17.3, 0, zc), Vector3(1, 0, 0), 5.6, 6.2, 3.6, 0.5, 0.5, "rib")
	for z: float in [-62.5, -68.0, -74.0, -79.8]:
		k.box(Vector3(-17.45, -6.0, z), Vector3(0.4, 12.0, 0.6), "rib", false)
		k.box(Vector3(-17.4, 13.2, z), Vector3(0.3, 6.6, 0.5), "rib", false)
	k.box(Vector3(-17.38, 10.2, -71), Vector3(0.26, 0.4, 18), "trim", false)
	k.box(Vector3(-17.38, -4.0, -71), Vector3(0.26, 0.4, 18), "trim", false)
	k.pipe(Vector3(-17.55, -7.5, -62.6), Vector3(-17.55, -7.5, -79.9), 0.28)
	k.pipe(Vector3(-17.5, -8.4, -62.6), Vector3(-17.5, -8.4, -79.9), 0.14)
	_shards(k, Vector3(-17.3, 0, -79.9), Vector3(-17.3, 0, -67.6), 7, rng)
	k.anchor("emblem_painted_over", Vector3(-17.3, 8.0, -71), Vector3(-1, 0, 0), "the Lit Door on the bulkhead, painted out white, soot over the white")
	# Vestibule: tall, narrow, vaulted; DL5 in its starboard wall.
	k.floor_rect(-16.75, -9, -80, -68.3, 0.0)
	k.door_wall(Vector3(-8.5, 2.5, -77.0), Vector3(1.0, 29.0, 30.0))                   # starboard wall, whole room
	k.box(Vector3(-12.9, 5.2, -68.15), Vector3(7.9, 10.6, 0.3), "wall")
	k.vault(Vector3(-12.875, 0, -80), Vector3(-12.875, 0, -68.3), 7.75, 6.3, 4.0, 4.0, "vault", false)
	for z: float in [-77.75, -70.25, -68.5]:
		k.arch(Vector3(-12.875, 0, z), Vector3(0, 0, 1), 7.75, 6.3, 4.0, 0.4, 0.45, "rib")
	k.arch(Vector3(-12.875, 0, -79.7), Vector3(0, 0, 1), 7.75, 6.3, 4.0, 0.7, 0.9, "rib")
	k.portal(Vector3(-9, 0, -74), Vector3(-1, 0, 0))
	k.strip(Vector3(-12.9, 0, -79.5), Vector3(-12.9, 0, -75.6), Vector3.UP, 0.16)
	k.box(Vector3(-16.45, 1.2, -70.6), Vector3(0.6, 2.4, 3.2), "trim")                 # locker bank on the bulkhead side
	k.strip(Vector3(-16.13, 1.9, -72.0), Vector3(-16.13, 1.9, -69.2), Vector3(1, 0, 0), 0.08)
	# The gable over the vestibule mouth, up to the roof.
	var ap := Kit.arch_pts(7.75, 4.0)
	for i in ap.size() - 1:
		k.quad("wall", Vector3(-12.875 + ap[i].x, 6.3 + ap[i].y, -80), Vector3(-12.875 + ap[i + 1].x, 6.3 + ap[i + 1].y, -80),
			Vector3(-12.875 + ap[i + 1].x, 10.5, -80), Vector3(-12.875 + ap[i].x, 10.5, -80), Vector3(0, 0, -1))
	k.box(Vector3(-12.9, 13.55, -80.2), Vector3(8.2, 6.1, 0.4), "wall")
	k.box(Vector3(-12.9, 10.6, -80.05), Vector3(8.2, 0.4, 0.5), "trim", false)

	# ---------------- island B: the pump station, hanging on its frames ----------------
	k.sec("b")
	k.floor_poly(PackedVector2Array([Vector2(-30, -78.5), Vector2(-35.5, -75.3), Vector2(-41, -76.5), Vector2(-44, -80),
		Vector2(-44, -89), Vector2(-42, -91), Vector2(-30, -91)]), 0.0, "floor", 0.6)
	for z: float in [-79.5, -84.7, -90.3]:                                             # deck girders, torn off short toward C
		k.box(Vector3(-36.0, -1.0, z), Vector3(16.0 + (0.0 if z < -80 else -3.0), 0.8, 0.5), "rib", false)
	k.box(Vector3(-37.0, -1.0, -84.0), Vector3(0.5, 0.7, 13.0), "rib", false)
	# Two pump housings with the conduit between them: the only way past is under the rupture.
	for bx: float in [-42.0, -32.0]:
		k.box(Vector3(bx, 2.1, -84.7), Vector3(4.0, 4.2, 5.0), "iron")
		k.box(Vector3(bx, 4.3, -84.7), Vector3(4.2, 0.25, 5.2), "trim", false)
		k.box(Vector3(bx, 0.2, -84.7), Vector3(4.2, 0.4, 5.2), "trim", false)
		var inx := 2.02 if bx < -37.0 else -2.02
		k.box(Vector3(bx + inx, 2.2, -84.7), Vector3(0.1, 2.4, 3.6), "plate", false)
		k.strip(Vector3(bx + inx * 1.03, 3.7, -86.6), Vector3(bx + inx * 1.03, 3.7, -82.8), Vector3(signf(inx), 0, 0), 0.12, "glow_amber")
		for s: float in [-1.0, 1.0]:
			k.strip(Vector3(bx - 1.6, 1.4, -84.7 + s * 2.52), Vector3(bx + 1.6, 1.4, -84.7 + s * 2.52), Vector3(0, 0, s), 0.1, "glow_amber")
	k.pipe(Vector3(-32.0, 4.3, -84.7), Vector3(-32.0, 11.0, -84.7), 0.4, "iron")       # riser to the roof main
	k.pipe(Vector3(-32.0, 11.0, -84.7), Vector3(-17.4, 11.0, -84.7), 0.4, "iron")
	k.strip(Vector3(-35.6, 0, -78.6), Vector3(-37.0, 0, -80.2), Vector3.UP, 0.16)       # guide strip: off the bridge to the foot of the stair
	# THE LAUNCH: a stair up between the housings, a landing, and a catwalk
	# that runs east along the housing's side to its torn end over the gap.
	var cat_w := 2.4
	var cz: float = LAUNCH_B.z
	k.stairs(STAIR_FOOT, STAIR_TOP, cat_w, "grate")
	k.ramp(Vector3(-38.2, STAGE_H, cz), LAUNCH_B, cat_w, "grate", 0.2)                   # landing + catwalk: one level deck, x -38.2 .. -28.8
	for sx: float in [-1.0, 1.0]:
		k.rail(STAIR_FOOT + Vector3(sx * 1.15, 0, 0), STAIR_TOP + Vector3(sx * 1.15, 0, 0))
		k.box(Vector3(-37.0 + sx * 2.1, 1.3, -82.4), Vector3(1.8, 2.6, 0.4), "iron")    # pipe racks close the gaps beside the stair: the only way on is up
		k.box(Vector3(-37.0 + sx * 2.1, 2.66, -82.4), Vector3(1.9, 0.12, 0.5), "trim", false)
	k.rail(Vector3(-38.15, STAGE_H, cz - 1.15), Vector3(LAUNCH_B.x, STAGE_H, cz - 1.15))  # the catwalk's bow side, all the way
	k.rail(Vector3(-38.15, STAGE_H, cz - 1.15), Vector3(-38.15, STAGE_H, cz + 1.15))      # the landing's port end
	k.rail(Vector3(-35.85, STAGE_H, cz + 1.15), Vector3(LAUNCH_B.x, STAGE_H, cz + 1.15))  # the side toward the housing, from the stair on
	for x: float in [-37.0, -33.4, -30.4]:                                               # what carries it
		k.box(Vector3(x, STAGE_H / 2.0 - 0.1, cz), Vector3(0.3, STAGE_H - 0.2, 2.0), "rib")
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(-33.5, STAGE_H - 0.32, cz + sz * 1.1), Vector3(9.4, 0.36, 0.16), "trim", false)
	k.strip(Vector3(-36.4, STAGE_H, cz), LAUNCH_B - Vector3(0.25, 0, 0), Vector3.UP, 0.18)   # the lit line along it points at the anchor
	k.obox(LAUNCH_B + Vector3(-0.06, 0.02, 0), Basis.looking_at(Vector3(1, 0, 0), Vector3.UP), Vector3(cat_w, 0.05, 0.12), "glow_amber")   # the torn end, lit
	k.rail(Vector3(-34.0, 0, -90.9), Vector3(-30.05, 0, -90.9))
	k.rail(Vector3(-30.05, 0, -90.9), Vector3(-30.05, 0, -87.3))
	k.rail(Vector3(-43.9, 0, -80.2), Vector3(-43.9, 0, -82.1))
	k.rail(Vector3(-43.9, 0, -87.4), Vector3(-43.9, 0, -88.9))
	k.rail(Vector3(-41.9, 0, -90.9), Vector3(-34.0, 0, -90.9))
	_shards(k, Vector3(-30, 0, -78.5), Vector3(-30, 0, -82.2), 3, rng)
	_shards(k, Vector3(-30, 0, -87.3), Vector3(-30, 0, -90.9), 3, rng, "grate")
	_shards(k, Vector3(-35.5, 0, -75.3), Vector3(-30, 0, -78.5), 4, rng)
	_shards(k, Vector3(-41, 0, -76.5), Vector3(-35.5, 0, -75.3), 4, rng)
	_shards(k, Vector3(-44, 0, -80), Vector3(-41, 0, -76.5), 3, rng)

	# ---------------- porch C and the bow bulkhead ----------------
	k.sec("c")
	k.floor_rect(LIP_C.x, -9, -91, -80, 0.0, "floor", 0.6)
	k.box(Vector3(-21.0, 2.5, -91.5), Vector3(26.0, 29.0, 1.0), "wall")                # bow bulkhead, x -34 .. -8
	_fringe(k, -34.0, -91.5, -12.0, 15.0, rng)
	for x: float in [-33.0, -27.0, -21.0, -15.0, -9.6]:
		k.box(Vector3(x, 2.0, -90.85), Vector3(0.5, 27.0, 0.4), "rib", false)
	k.box(Vector3(-21.0, 8.9, -90.85), Vector3(25.8, 0.35, 0.3), "trim", false)
	k.box(Vector3(-21.0, -4.0, -90.85), Vector3(25.8, 0.35, 0.3), "trim", false)
	for z: float in [-81.0, -85.5, -90.3]:
		k.box(Vector3(-15.5, -1.0, z), Vector3(13.0 if z < -84 else 9.0, 0.8, 0.5), "rib", false)
	k.strip(LIP_C + Vector3(0.6, 0, 0), Vector3(-16.0, 0, LIP_C.z), Vector3.UP, 0.16)
	k.strip(Vector3(-13.0, 0, -86.5), Vector3(-13.0, 0, -80.6), Vector3.UP, 0.16)
	k.rail(Vector3(LIP_C.x + 0.1, 0, -80.1), Vector3(-17.4, 0, -80.1))
	k.container(Vector3(-10.4, 0, -83.8), 0.0, "grey", 1, 3.6)                          # out of the line of the swing
	_shards(k, Vector3(LIP_C.x, 0, -90.9), Vector3(LIP_C.x, 0, -89.9), 1, rng, "grate")   # none in the line of the swing
	_shards(k, Vector3(LIP_C.x, 0, -86.8), Vector3(LIP_C.x, 0, -80.2), 4, rng)

	# ---------------- the frames, the roof and the keel ----------------
	for i in FRAMES.size():
		k.sec("rib%d" % i)
		var z: float = FRAMES[i]
		_rib(k, z, -29.0, UP_END[i])
		_snap(k, z, UP_END[i], 1.0, rng)
		_rib(k, z, 208.5, LOW_END[i])
		if LOW_END[i] > 100.0:
			_snap(k, z, LOW_END[i], -1.0, rng)
		else:
			k.box(Vector3(-44.4, -0.5, z), Vector3(1.0, 0.6, 0.6), "trim", false)       # the frame still carries the island here
		if i < FRAMES.size() - 1:
			var z1: float = FRAMES[i + 1]
			var a0 := -29.0
			while a0 < maxf(ROOF_END[i], ROOF_END[i + 1]):
				var b0 := minf(a0 + 7.0, ROOF_END[i])
				var b1 := minf(a0 + 7.0, ROOF_END[i + 1])
				var c0 := minf(a0, ROOF_END[i])
				var c1 := minf(a0, ROOF_END[i + 1])
				k.quad("vault", _ell(c0, z, 1.02), _ell(c1, z1, 1.02), _ell(b1, z1, 1.02), _ell(b0, z, 1.02), Vector3(0, -1, 0))
				a0 += 7.0
			a0 = 208.5
			while a0 > minf(KEEL_END[i], KEEL_END[i + 1]):
				var b0 := maxf(a0 - 7.0, KEEL_END[i])
				var b1 := maxf(a0 - 7.0, KEEL_END[i + 1])
				var c0 := maxf(a0, KEEL_END[i])
				var c1 := maxf(a0, KEEL_END[i + 1])
				k.quad("hull", _ell(c0, z, 1.02), _ell(c1, z1, 1.02), _ell(b1, z1, 1.02), _ell(b0, z, 1.02), Vector3(0, 1, 0))
				a0 -= 7.0
	# A span of the upper gantry deck, folded down and hanging by one edge. It
	# breaks the long view from A, and it hides the far anchor (G2) from A and
	# the near one (G1) from C, so a lock always takes the anchor you mean.
	k.sec("slab")
	k.box(Vector3(-24.5, 8.7, -80.5), Vector3(10.0, 10.6, 0.4), "hull")
	for x: float in [-29.2, -26.0, -22.9, -19.8]:
		k.box(Vector3(x, 8.7, -80.5), Vector3(0.35, 10.9, 0.8), "rib", false)
	for y: float in [4.2, 7.6, 11.0, 13.8]:
		k.box(Vector3(-24.5, y, -80.5), Vector3(10.3, 0.3, 0.7), "trim", false)
	for q in 3:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(-27.6 + q * 3.1, 9.3, -80.5 + sz * 0.23), Vector3(2.3, 2.6, 0.06), "grate", false)
	for x: float in [-28.5, -24.5, -20.5]:
		var top := ECY + EB * sqrt(1.0 - pow((x - ECX) / EA, 2.0)) - 0.3
		k.pipe(Vector3(x, 14.0, -80.5), Vector3(x + 0.4, top, -78.9), 0.06)
		k.pipe(Vector3(x, 14.0, -80.5), Vector3(x - 0.3, top, -83.2), 0.06)
	for q in 7:
		var x0 := -29.4 + q * 1.42
		var h := rng.randf_range(0.5, 1.9)
		for nz: float in [-1.0, 1.0]:
			k.tri("hull", Vector3(x0, 3.42, -80.5), Vector3(x0 + 1.42, 3.42, -80.5), Vector3(x0 + rng.randf_range(0.2, 1.2), 3.42 - h, -80.5 + rng.randf_range(-0.5, 0.5)), Vector3(0, 0, nz))
	k.sec("rails")
	# Roof and keel plating out to the end bulkheads.
	for e in [[-63.5, -62.0, 0], [-89.0, -92.0, 5]]:
		var a0 := -29.0
		while a0 < ROOF_END[e[2]]:
			var b0 := minf(a0 + 7.0, ROOF_END[e[2]])
			k.quad("vault", _ell(a0, e[0], 1.02), _ell(a0, e[1], 1.02), _ell(b0, e[1], 1.02), _ell(b0, e[0], 1.02), Vector3(0, -1, 0))
			a0 += 7.0
		a0 = 208.5
		while a0 > KEEL_END[e[2]]:
			var b0 := maxf(a0 - 7.0, KEEL_END[e[2]])
			k.quad("hull", _ell(a0, e[0], 1.02), _ell(a0, e[1], 1.02), _ell(b0, e[1], 1.02), _ell(b0, e[0], 1.02), Vector3(0, 1, 0))
			a0 -= 7.0
	# Stringers along the frames (two survive up top, one along the keel).
	for deg: float in [-12.0, 14.0]:
		k.obox((_ell(deg, -62.2, 0.985) + _ell(deg, -91.8, 0.985)) / 2.0, Basis(), Vector3(0.35, 0.35, 29.6), "trim")
	k.obox((_ell(190.0, -62.2, 0.985) + _ell(190.0, -91.8, 0.985)) / 2.0, Basis(), Vector3(0.4, 0.4, 29.6), "trim")
	# The overhead cargo rails the anchors hang from (clear of everything: no collision).
	var top1 := ECY + EB * sqrt(1.0 - pow((G1.x - ECX) / EA, 2.0)) - 0.4
	k.box(Vector3(G1.x, G1.y + 1.3, -70.6), Vector3(0.5, 0.5, 16.4), "trim", false)
	for z: float in [-63.5, -68.5, -73.5, -78.5]:
		k.box(Vector3(G1.x, (G1.y + 1.5 + top1) / 2.0, z), Vector3(0.18, maxf(top1 - G1.y - 1.5, 0.1), 0.18), "trim", false)
	k.box(Vector3(G1.x, G1.y + 0.75, G1.z), Vector3(0.22, 0.7, 0.22), "rib", false)
	k.box(Vector3(G1.x, G1.y + 1.0, G1.z), Vector3(0.9, 0.3, 1.1), "rib", false)
	k.box(Vector3(-22.6, G2.y + 1.3, G2.z), Vector3(22.0, 0.5, 0.5), "trim", false)
	for x: float in [-31.0, -24.0, -17.0, -12.0]:
		var top := ECY + EB * sqrt(1.0 - pow((x - ECX) / EA, 2.0)) - 0.4
		k.box(Vector3(x, (G2.y + 1.5 + top) / 2.0, G2.z), Vector3(0.18, maxf(top - G2.y - 1.5, 0.1), 0.18), "trim", false)
	k.box(Vector3(G2.x, G2.y + 0.75, G2.z), Vector3(0.22, 0.7, 0.22), "rib", false)
	k.box(Vector3(G2.x, G2.y + 1.0, G2.z), Vector3(1.1, 0.3, 0.9), "rib", false)
	# Cables: the island hangs from the frame ends; loose ones trail into the hole.
	k.pipe(_ell(71.0, -73.5), Vector3(-41.0, 0.0, -76.6), 0.05)
	k.pipe(_ell(55.0, -83.5), Vector3(-41.2, 4.2, -84.0), 0.05)
	k.pipe(_ell(78.0, -88.5), Vector3(-43.6, 0.0, -90.2), 0.05)
	k.pipe(_ell(30.0, -78.5), Vector3(-33.0, 4.2, -82.6), 0.05)
	k.pipe(_ell(38.0, -68.5), _ell(38.0, -68.5) + Vector3(-1.2, -7.5, 0.8), 0.04)
	k.pipe(_ell(62.0, -63.5), _ell(62.0, -63.5) + Vector3(0.6, -9.0, -1.0), 0.04)
	k.pipe(Vector3(-20.5, G2.y + 1.3, G2.z), Vector3(-21.5, 5.2, G2.z - 0.6), 0.04)

	# ---------------- the hole: field, space, what keeps you in ----------------
	for q in 6:                                                                       # the emergency field: faint panes far out across the hole
		var z0 := -92.0 + q * 5.0
		k.quad("field", Vector3(-46, -12, z0), Vector3(-46, -12, z0 + 5.0), Vector3(-46, 18, z0 + 5.0), Vector3(-46, 18, z0), Vector3(1, 0, 0))
	k.blocker(Vector3(-46.4, 3, -77), Vector3(0.8, 32, 31))
	k.blocker(Vector3(-40.0, 3, -61.9), Vector3(13.5, 32, 0.6))
	k.blocker(Vector3(-40.0, 3, -92.1), Vector3(12.5, 32, 0.6))
	k.blocker(Vector3(-27, 18.4, -77), Vector3(39, 0.8, 31))
	k.anchor("vista", Vector3(-30, 2, -70), SPACE_DIR, "the hole: stars to port, the planet filling the view below and ahead")
	k.anchor("window", Vector3(-46, 3, -77), Vector3(1, 0, 0), "emergency air field across the missing hull, faint shimmer")
	var sp: Node3D = Th.space(k, SPACE_DIR)
	# Turn the planet so the round sea and the deserts face the hole (the default shows mostly ice cap from here).
	var ball: Node3D = sp.get("_ball")
	if ball:
		ball.basis = Basis(Quaternion(Vector3(0.1, -0.35, 0.93).normalized(), -SPACE_DIR.normalized()))
	var drift := Node3D.new()
	drift.set_script(Drift)
	drift.name = "Debris"
	drift.position = k.o
	k.root.add_child(drift)
	for d in [[Vector3(-39.5, 6.5, -68.0), Vector3(2.6, 0.12, 1.8), "plate"], [Vector3(-42.0, -3.5, -72.5), Vector3(1.2, 1.2, 1.2), "cargo_grey"],
			[Vector3(-36.5, -6.0, -67.0), Vector3(3.4, 0.14, 2.2), "hull"], [Vector3(-43.0, 9.5, -79.0), Vector3(0.3, 0.3, 3.6), "rib"],
			[Vector3(-26.0, -5.5, -79.5), Vector3(2.2, 0.1, 2.8), "grate"], [Vector3(-40.5, 2.5, -63.5), Vector3(0.9, 0.5, 0.6), "brass"],
			[Vector3(-24.0, -6.8, -73.0), Vector3(1.6, 0.1, 1.2), "plate"], [Vector3(-38.0, 11.5, -87.0), Vector3(1.8, 0.1, 1.4), "hull"]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = d[1]
		mi.mesh = bm
		mi.material_override = Kit.mat(d[2])
		mi.position = d[0]
		mi.rotation = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-1.0, 1.0))
		mi.set_meta("axis", Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized())
		mi.set_meta("spin", rng.randf_range(0.04, 0.16))
		mi.set_meta("y0", d[0].y)
		drift.add_child(mi)

	# ---------------- lights ----------------
	var shine := Color(1.0, 0.5, 0.2) if esc else Color(0.55, 0.72, 1.0)
	k.lamp(Vector3(-40, -7, -80), shine, 2.6 if esc else 2.2, 42)                      # planet-shine from below and to port
	k.lamp(Vector3(-24, 4.2, -65.2), Color(1.0, 0.8, 0.55), 1.1, 10, true)             # work lamp over A
	k.lamp(Vector3(-37, 7.4, -84.0), Color(0.5, 0.7, 1.0), 0.9, 10, true)              # over the stair between the pump housings
	k.lamp(G2 + Vector3(0, 0.9, 0), Color(0.55, 0.9, 1.0), 1.3, 9)                     # the anchor: lit, so the eye goes to it
	k.lamp(Vector3(-12.6, 5.0, -74.5), Color(0.5, 0.8, 1.0), 1.4, 12, true)            # vestibule
	k.lamp(Vector3(-14.5, 4.5, -86.5), Color(0.4, 0.85, 0.85), 1.0, 10, true)          # porch C
	k.lamp(Vector3(-36.5, 5.0, -78.6), Color(0.5, 0.66, 1.0), 0.7, 10, true)           # B's landing pad
	k.lamp(Vector3(-25, 13.0, -77), Color(0.5, 0.62, 0.9), 0.8, 19)                    # up in the frames
	k.lamp(Vector3(-19.2, 6.5, -73), Color(1.0, 0.62, 0.3), 0.8, 9)                    # the arcade

	# ---------------- things ----------------
	Th.grapple(k, G2)
	Th.checkpoint(k, Vector3(-24, 2.2, -66.05), Vector3(13, 4.4, 6.7), CP_A)       # starts inside the hatch: the room change comes first
	Th.checkpoint(k, Vector3(-37, 1.6, -78.8), Vector3(13.5, 3.2, 6.4), CP_B)
	Th.checkpoint(k, Vector3(-33.4, STAGE_H + 1.6, -88.5), Vector3(10.0, 3.6, 2.6), CP_B2)   # on the catwalk
	Th.checkpoint(k, Vector3(-14.5, 1.6, -85.6), Vector3(10.5, 3.2, 10.5), CP_C)
	# The third story entry: on A's deck, turned toward the hatch you come out of.
	Th.log_terminal(k, LOG_AT, -0.25, "log_damage").name = "DamageLog"
	if not esc:
		# Crates can be locked on to, and a lock takes whatever is nearest the middle
		# of the view: keep them where they cannot be seen from a launch edge.
		for p in [Vector3(-18.05, 0, -63.6), Vector3(-15.8, 0, -69.6)]:
			Th.crate(k, p)
	else:
		Th.fire(k, Vector3(-29.3, 0, -63.6), 1.2, true)
		Th.fire(k, Vector3(-42.4, 0, -79.2), 1.2, true)
		Th.fire(k, Vector3(-10.8, 0, -89.6), 1.2, true)
		Th.fire(k, Vector3(-15.6, 0, -69.4), 0.9)
		Th.fire(k, Vector3(-42.6, 0, -89.6), 0.9)
		Th.fire(k, Vector3(-18.0, 0, -66.9), 0.8)
	k.finish()
