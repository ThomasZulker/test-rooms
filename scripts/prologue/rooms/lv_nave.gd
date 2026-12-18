extends RefCounted
## SLEEPERS' NAVE (CLAUDE PROPOSAL). The cold-sleep dormitory of the Palmer:
## one long, narrow lancet-vaulted nave, 60 m from the hangar hatch to the
## sealed sanctuary bulkhead, with the regiment asleep in tiers of berths in
## the bays between its piers. On berth power it is dark: rows of small blue
## berth lights, and one amber screen on the ward dais. Scanning the WARD
## CONSOLE brings the main bus up bay by bay (scripts/prologue/lv_nave_power.gd,
## node "NavePower") and releases the port door to the hold. No enemies, ever.
##
## Plan (local frame, +z = aft / the hangar, +x = starboard, floor y 0):
##   aisle        x -3.5..3.5 between the piers; vault springs at 8.5, apex 14
##   piers        z -5 -10 -15 -20 -25 | -35 -40 -45 -50 -55, x 3.5..4.5 both sides
##   berth racks  x 4..8 between the piers, three tiers, top (a ledge) at y 5
##   crossing     z -25.4..-34.6: port arm = the way to DL2; starboard arm =
##                the cold plant, under the gallery bridge
##   ward dais    octagon at (0, 0, -24), top y 0.4, sloped all round
##   stairs       starboard, foot (6, 0, -5) up to (6, 5, -14)
##   gallery      starboard, y 5, x 4..8, z -14..-40.4; DL8 at z -34
##   bulkhead     z -59, the whole end of the nave
## Escape (alarm): DL8 -> gallery aft -> the bridge is broken (jump 2.8 m, or
## drop into the cold plant and walk round) -> stairs -> DL1. Berths shuttered.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const Power := preload("res://scripts/prologue/lv_nave_power.gd")

const HALF := 3.5          # pier faces = half the vault's span
const RACK := 4.0          # front plane of the berth racks
const WALL := 8.0          # inner face of the hull walls
const GAL := 5.0           # gallery floor = top of the racks
const SPRING := 8.5        # the vault springs here ...
const RISE := 5.5          # ... and peaks this much higher
const SIDE_CEIL := 9.8     # ceiling over the racks and the gallery
const PIERS: Array[float] = [-5.0, -10.0, -15.0, -20.0, -25.0, -35.0, -40.0, -45.0, -50.0, -55.0]
## Bays: clear length between pier faces, aft to forward. Index = power group.
const BAYS := [[-1.4, -4.6], [-5.4, -9.6], [-10.4, -14.6], [-15.4, -19.6], [-20.4, -24.6], [-25.4, -34.6],
	[-35.4, -39.6], [-40.4, -44.6], [-45.4, -49.6], [-50.4, -54.6], [-55.4, -58.6]]
const CROSS := 5           # the crossing's index in BAYS
const SECS := [[-1.0, -12.5], [-12.5, -25.0], [-25.0, -35.0], [-35.0, -47.5], [-47.5, -59.0]]
const DAIS := Vector3(0, 0, -24)
const GAP := [-26.0, -28.8]   # the break in the gallery bridge (alarm)

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var g: Node = k.g
	var esc: bool = k.alarm
	var pw := Node3D.new()
	pw.set_script(Power)
	pw.name = "NavePower"
	pw.position = k.o
	pw.game = g
	pw.alarm = esc
	k.root.add_child(pw)

	_shell(k)
	_piers(k)
	for i in BAYS.size():
		var za: float = BAYS[i][0]
		var zb: float = BAYS[i][1]
		for sx: float in [-1.0, 1.0]:
			if i == CROSS:
				if sx < 0.0:
					_arcade(k, sx, za, zb, 3.3, 5.2, 0.5)        # the one wide arch: the way to the hold
				else:
					_arcade(k, sx, za, -29.6, 5.9, 2.6, 0.4)
					_arcade(k, sx, -30.4, zb, 5.9, 2.6, 0.4)
				continue
			_arcade(k, sx, za, zb, 5.9, 2.6, 0.4)
			if sx < 0.0 or i >= 3:
				_pods(k, pw, sx, i, za, zb, esc)
			if sx < 0.0 or i >= 7:
				_upper(k, pw, sx, i, za, zb, esc)
	_racks(k)
	_gallery(k, esc)
	_crossing(k, pw, esc)
	_dais(k, pw, g)
	_bulkhead(k, pw)
	_fittings(k, pw, esc)

	# ---- doors ----
	_sec(k, -2.0)
	k.arch(Vector3(0, 0, -1.3), Vector3(0, 0, -1), 6.6, 3.2, 3.4, 0.45, 0.6, "rib")          # DL1: the hangar hatch
	k.anchor("arch", Vector3(0, 0, -1.3), Vector3(0, 0, -1), "door portal (hangar hatch), inside the first vault rib")
	_sec(k, -30.0)
	k.portal(Vector3(-9, 0, -30), Vector3(1, 0, 0))                                          # DL2: the hold
	k.arch(Vector3(7.7, GAL, -34), Vector3(-1, 0, 0), 6.6, 1.3, 3.3, 0.4, 0.5, "rib")       # DL8: the spine
	k.box(Vector3(8.25, 10.4, -34), Vector3(0.5, 1.2, 6.0), "wall", false)
	k.anchor("arch", Vector3(7.7, GAL, -34), Vector3(-1, 0, 0), "door portal (gallery hatch), low round arch under the gallery ceiling")

	# ---- lights that burn on berth power (the main lamps belong to NavePower) ----
	var blue := Color(0.35, 0.55, 1.0)
	k.lamp(Vector3(0, 1.8, -9), blue, 0.5, 7.5, true)                          # berth-light spill, aft bays
	k.lamp(Vector3(0, 2.4, -23.4), Color(1.0, 0.58, 0.22), 1.25, 8.0)          # the amber screen
	k.lamp(Vector3(-6.2, 3.0, -30), blue, 0.55, 7.0, true)                     # the port arm, toward DL2
	k.lamp(Vector3(0, 1.8, -44), blue, 0.5, 7.5, true)                         # forward bays
	k.lamp(Vector3(0, 4.6, -56), Color(0.7, 0.8, 1.0), 0.8, 9.5, true)         # the bulkhead
	k.lamp(Vector3(6.2, 7.6, -21), blue, 0.4, 7.0, true)                       # the gallery
	# NavePower's lamps: one per group of bays, dark until the bus is up.
	pw.lamp(1, Vector3(0, 9.5, -7.5), 2.2, 13.0)
	pw.lamp(3, Vector3(0, 9.5, -18.0), 2.0, 13.0)
	pw.lamp(4, Vector3(0, 5.3, -24.0), 1.3, 8.0)                               # the corona over the ward dais
	pw.lamp(5, Vector3(0, 8.6, -30.5), 2.3, 14.0)
	pw.lamp(7, Vector3(0, 9.5, -42.0), 2.0, 13.0)
	pw.lamp(9, Vector3(0, 9.0, -53.0), 2.3, 13.0)

	# ---- things ----
	Th.checkpoint(k, Vector3(0, 1.5, -3.6), Vector3(7, 3, 4.6), Vector3(0, 0.1, -3.5))
	Th.checkpoint(k, Vector3(0, 1.9, -23.6), Vector3(6, 3, 6), Vector3(0, 0.5, -22.6))
	Th.checkpoint(k, Vector3(6.3, 6.5, -34), Vector3(3.2, 3, 5), Vector3(6.5, 5.1, -34))
	if esc:
		_alarm(k)
	else:
		Th.spot(k, Vector3(-3.72, 1.5, -11.45), "sleeper_pod")
	for p in [Vector3(7.3, GAL, -21.0), Vector3(7.3, GAL, -38.3), Vector3(7.2, GAL, -39.5)]:
		Th.crate(k, p)
	pw.commit(g.flag("lv_power") or esc)
	k.finish()

# ---------------- helpers ----------------
## Geometry goes into one mesh per section and material: pick the section by z.
static func _sec(k, z: float) -> void:
	var i := 4
	if z > -12.5:
		i = 0
	elif z > -25.0:
		i = 1
	elif z > -35.0:
		i = 2
	elif z > -47.5:
		i = 3
	k.sec("s%d" % i)

## A long box along the nave (x0..x1, y0..y1, z_aft..z_fwd), cut at the section lines.
static func _zbox(k, x0: float, x1: float, y0: float, y1: float, za: float, zb: float, tag: String, collide := false, record := false) -> void:
	for s in SECS:
		var a := minf(za, s[0])
		var b := maxf(zb, s[1])
		if a - b < 0.01:
			continue
		_sec(k, (a + b) / 2.0)
		var c := Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, (a + b) / 2.0)
		var sz := Vector3(absf(x1 - x0), absf(y1 - y0), a - b)
		if record:
			k.box(c, sz, tag, collide)
		else:
			k.obox(c, Basis(), sz, tag, collide)

# ---------------- the shell ----------------
static func _shell(k) -> void:
	for s in SECS:
		var za: float = s[0]
		var zb: float = s[1]
		var zc := (za + zb) / 2.0
		var ln := za - zb
		_sec(k, zc)
		k.floor_rect(-WALL, WALL, zb, za, 0.0)
		# the aisle runner: a band of plate down the middle
		k.quad("plate", Vector3(-1.15, 0.02, za), Vector3(1.15, 0.02, za), Vector3(1.15, 0.02, zb), Vector3(-1.15, 0.02, zb), Vector3.UP)
		for sx: float in [-1.0, 1.0]:
			k.door_wall(Vector3(sx * 8.5, 8.0, zc), Vector3(1.0, 18.0, ln))
			k.box(Vector3(sx * 5.75, SIDE_CEIL + 0.2, zc), Vector3(4.5, 0.4, ln), "vault")
			k.obox(Vector3(sx * 3.44, SPRING, zc), Basis(), Vector3(0.2, 0.3, ln), "trim")      # string course under the vault
			k.obox(Vector3(sx * 1.22, 0.03, zc), Basis(), Vector3(0.08, 0.04, ln), "trim")      # runner edge
		k.vault(Vector3(0, 0, za), Vector3(0, 0, zb), 2.0 * HALF, SPRING, RISE, 5.0, "vault", false)
		k.obox(Vector3(0, SPRING + RISE - 0.22, zc), Basis(), Vector3(0.3, 0.3, ln), "rib")     # ridge rib
	_sec(k, -0.5)
	k.door_wall(Vector3(0, 8.0, -0.5), Vector3(18.0, 18.0, 1.0))
	_sec(k, -59.5)
	k.box(Vector3(0, 8.0, -59.5), Vector3(18.0, 18.0, 1.0), "hull")

## Piers with their vault ribs. The rib's own columns run down the pier faces
## as shafts. The crossing rib (z -30) lands on corbels.
static func _piers(k) -> void:
	for z: float in PIERS:
		_sec(k, z)
		for sx: float in [-1.0, 1.0]:
			_pier(k, sx, z, 0.8)
		k.arch(Vector3(0, 0, z), Vector3(0, 0, 1), 2.0 * HALF, SPRING, RISE, 0.4, 0.5, "rib")
	for e in [[-1.2, -1.25], [-58.8, -58.75]]:                     # responds on the end walls
		_sec(k, e[0])
		for sx: float in [-1.0, 1.0]:
			_pier(k, sx, e[0], 0.4)
		k.arch(Vector3(0, 0, e[1]), Vector3(0, 0, 1), 2.0 * HALF, SPRING, RISE, 0.4, 0.5, "rib")
	# The crossing rib: a corbel over the wide port arch, a pier and shaft to starboard.
	_sec(k, -30.0)
	k.arch(Vector3(0, 0, -30), Vector3(0, 0, 1), 2.0 * HALF, SPRING, RISE, 0.4, 0.5, "rib", false)
	k.obox(Vector3(-3.28, SPRING - 0.3, -30), Basis(), Vector3(0.45, 0.6, 0.6), "trim")
	k.obox(Vector3(-3.38, SPRING - 0.75, -30), Basis(), Vector3(0.25, 0.4, 0.4), "trim")
	_pier(k, 1.0, -30.0, 0.8)
	k.obox(Vector3(3.3, SPRING / 2.0, -30), Basis(), Vector3(0.4, SPRING, 0.5), "rib")
	k.obox(Vector3(3.3, 0.2, -30), Basis(), Vector3(0.65, 0.4, 0.75), "trim")

static func _pier(k, sx: float, z: float, wz: float) -> void:
	k.box(Vector3(sx * 4.0, SIDE_CEIL / 2.0, z), Vector3(1.0, SIDE_CEIL, wz), "wall")
	k.obox(Vector3(sx * 3.95, 0.3, z), Basis(), Vector3(1.2, 0.6, wz + 0.2), "trim")          # foot
	k.obox(Vector3(sx * 3.98, 5.82, z), Basis(), Vector3(1.1, 0.24, wz + 0.12), "trim")       # impost: the arcade springs here
	k.blocker(Vector3(sx * 3.3, SPRING / 2.0, z), Vector3(0.4, SPRING, 0.5))                  # the shaft is solid too

## One arch of the nave arcade, between two pier faces, with the wall above
## it up to the vault (nave side) and the side ceiling (rack / gallery side).
static func _arcade(k, sx: float, za: float, zb: float, spring: float, rise: float, depth: float) -> void:
	var zc := (za + zb) / 2.0
	var span := za - zb
	_sec(k, zc)
	k.arch(Vector3(sx * 4.0, 0, zc), Vector3(1, 0, 0), span, spring, rise, depth, 1.0, "rib", false)
	var pts := Kit.arch_pts(span, rise)
	for i in pts.size() - 1:
		var z0: float = zc + pts[i].x
		var z1: float = zc + pts[i + 1].x
		var y0: float = spring + pts[i].y
		var y1: float = spring + pts[i + 1].y
		var xn := sx * (HALF + 0.06)
		var xo := sx * (HALF + 0.94)
		k.quad("wall", Vector3(xn, y0, z0), Vector3(xn, y1, z1), Vector3(xn, SPRING, z1), Vector3(xn, SPRING, z0), Vector3(-sx, 0, 0))
		k.quad("wall", Vector3(xo, y0, z0), Vector3(xo, y1, z1), Vector3(xo, SIDE_CEIL, z1), Vector3(xo, SIDE_CEIL, z0), Vector3(sx, 0, 0))

# ---------------- berths ----------------
## The rack blocks behind the berths (solid), cut where the stairs, the
## crossing and the gallery are.
static func _racks(k) -> void:
	# [side, z aft, z forward, top]
	for r in [[-1.0, -1.0, -25.4, GAL], [-1.0, -34.6, -59.0, GAL], [1.0, -14.0, -25.4, GAL - 0.3], [1.0, -34.6, -40.4, GAL - 0.3], [1.0, -40.4, -59.0, GAL]]:
		var sx: float = r[0]
		var za: float = r[1]
		var zb: float = r[2]
		_zbox(k, sx * 4.55, sx * WALL, 0.0, r[3], za, zb, "hull", false, true)
		_zbox(k, sx * 3.95, sx * 4.6, 4.65, r[3], za, zb, "trim")                              # cornice over the top tier
		k.blocker(Vector3(sx * 6.0, GAL / 2.0, (za + zb) / 2.0), Vector3(4.0, GAL, za - zb))
		for z: float in [za - 0.04, zb + 0.04]:                                               # end caps
			_sec(k, z)
			k.obox(Vector3(sx * 4.28, 2.33, z), Basis(), Vector3(0.6, 4.66, 0.08), "trim")
	# the upper register: two more tiers set back on the ledge
	for r in [[-1.0, -1.0, -25.4], [-1.0, -34.6, -59.0], [1.0, -40.4, -59.0]]:
		_zbox(k, r[0] * 5.2, r[0] * WALL, GAL, SIDE_CEIL, r[1], r[2], "hull", true, true)

## Three tiers of sleeper berths in one bay: tray, glass front, the sleeper,
## one small berth light each. Under the alarm: an armoured shutter instead.
static func _pods(k, pw, sx: float, bay: int, za: float, zb: float, esc: bool) -> void:
	var zc := (za + zb) / 2.0
	var clear := za - zb
	_sec(k, zc)
	var cols: Array[float] = [zc + 1.05, zc - 1.05]
	if clear < 4.0:
		cols = [zc]
	k.obox(Vector3(sx * 4.275, 0.375, zc), Basis(), Vector3(0.55, 0.75, clear), "trim")        # plinth
	k.obox(Vector3(sx * 3.99, 0.6, zc), Basis(), Vector3(0.04, 0.08, clear - 0.3), "rib")
	if esc:
		k.obox(Vector3(sx * 3.93, 2.7, zc), Basis(), Vector3(0.12, 3.9, clear), "iron")
		for i in 7:
			k.obox(Vector3(sx * 3.86, 1.0 + i * 0.58, zc), Basis(), Vector3(0.05, 0.14, clear - 0.1), "trim")
		for e: float in [-1.0, 1.0]:
			k.obox(Vector3(sx * 3.84, 2.7, zc + e * (clear / 2.0 - 0.12)), Basis(), Vector3(0.1, 3.9, 0.18), "rib")
		for zp: float in cols:                                                                # still alive in there
			k.obox(Vector3(sx * 3.83, 0.62, zp), Basis(), Vector3(0.03, 0.07, 0.5), "glow_blue")
		return
	for t in 3:
		var y0 := 0.75 + 1.3 * t
		k.obox(Vector3(sx * 4.275, y0 + 0.07, zc), Basis(), Vector3(0.55, 0.14, clear), "plate")   # tray
		if clear < 4.0:
			for e: float in [-1.0, 1.0]:
				k.obox(Vector3(sx * 4.25, y0 + 0.72, zc + e * (clear / 2.0 - 0.27)), Basis(), Vector3(0.5, 1.16, 0.54), "trim")
		for zp: float in cols:
			for e: float in [-1.0, 1.0]:
				k.obox(Vector3(sx * 4.275, y0 + 0.72, zp + e * 1.0), Basis(), Vector3(0.55, 1.16, 0.1), "trim")
			var x := sx * 4.03
			k.quad("glass", Vector3(x, y0 + 0.2, zp - 0.95), Vector3(x, y0 + 0.2, zp + 0.95), Vector3(x, y0 + 1.22, zp + 0.95), Vector3(x, y0 + 1.22, zp - 0.95), Vector3(-sx, 0, 0))
			x = sx * 4.02
			k.quad("ice", Vector3(x, y0 + 0.2, zp - 0.95), Vector3(x, y0 + 0.2, zp + 0.95), Vector3(x, y0 + 0.36, zp + 0.95), Vector3(x, y0 + 0.36, zp - 0.95), Vector3(-sx, 0, 0))
			k.quad("ice", Vector3(x, y0 + 1.12, zp - 0.95), Vector3(x, y0 + 1.12, zp + 0.95), Vector3(x, y0 + 1.22, zp + 0.95), Vector3(x, y0 + 1.22, zp - 0.95), Vector3(-sx, 0, 0))
			# the sleeper under a sheet, lying one way or the other
			var hd := 1.0 if (t + bay + int(zp < zc)) % 2 == 0 else -1.0
			var xs := sx * 4.28
			k.obox(Vector3(xs, y0 + 0.25, zp), Basis(), Vector3(0.42, 0.22, 1.84), "trim")                 # the bed
			k.obox(Vector3(xs, y0 + 0.5, zp + hd * 0.7), Basis(), Vector3(0.22, 0.24, 0.24), "sheet")    # head
			k.obox(Vector3(xs, y0 + 0.52, zp + hd * 0.3), Basis(), Vector3(0.36, 0.32, 0.5), "sheet")    # chest
			k.obox(Vector3(xs, y0 + 0.47, zp - hd * 0.33), Basis(), Vector3(0.32, 0.22, 0.78), "sheet")  # hips, legs
			k.obox(Vector3(xs, y0 + 0.5, zp - hd * 0.77), Basis(), Vector3(0.24, 0.28, 0.12), "sheet")   # feet
			k.obox(Vector3(sx * 3.985, y0 + 0.07, zp + hd * 0.62), Basis(), Vector3(0.03, 0.06, 0.42), "glow_blue")   # berth light
			pw.glow(bay, "pod", Vector3(sx * 4.5, y0 + 0.72, zp), Vector3(0.04, 1.0, 1.86))
			pw.glow(bay, "bar", Vector3(sx * 4.44, y0 + 1.13, zp), Vector3(0.05, 0.05, 1.5))

## The upper register: berths seen through the arcade, never reached.
static func _upper(k, pw, sx: float, bay: int, za: float, zb: float, esc: bool) -> void:
	var zc := (za + zb) / 2.0
	var clear := za - zb
	_sec(k, zc)
	var cols: Array[float] = [zc + 1.05, zc - 1.05]
	if clear < 4.0:
		cols = [zc]
	if esc:
		k.obox(Vector3(sx * 5.14, 6.7, zc), Basis(), Vector3(0.12, 2.9, clear), "iron")
		for i in 5:
			k.obox(Vector3(sx * 5.07, 5.6 + i * 0.58, zc), Basis(), Vector3(0.05, 0.14, clear - 0.1), "trim")
		for zp: float in cols:
			k.obox(Vector3(sx * 5.06, 5.3, zp), Basis(), Vector3(0.03, 0.07, 0.5), "glow_blue")
		return
	for t in 2:
		var y0 := GAL + 0.3 + 1.3 * t
		k.obox(Vector3(sx * 5.14, y0, zc), Basis(), Vector3(0.14, 0.14, clear), "plate")
		for zp: float in cols:
			k.obox(Vector3(sx * 5.17, y0 + 0.66, zp), Basis(), Vector3(0.08, 1.14, 1.96), "trim")
			var x := sx * 5.1
			k.quad("glass", Vector3(x, y0 + 0.2, zp - 0.88), Vector3(x, y0 + 0.2, zp + 0.88), Vector3(x, y0 + 1.1, zp + 0.88), Vector3(x, y0 + 1.1, zp - 0.88), Vector3(-sx, 0, 0))
			k.obox(Vector3(sx * 5.06, y0, zp + 0.62), Basis(), Vector3(0.03, 0.06, 0.42), "glow_blue")
			pw.glow(bay, "pod", Vector3(sx * 5.12, y0 + 0.65, zp), Vector3(0.02, 0.86, 1.72))
			pw.glow(bay, "bar", Vector3(sx * 5.105, y0 + 1.0, zp), Vector3(0.02, 0.05, 1.4))

# ---------------- stairs and gallery ----------------
static func _gallery(k, esc: bool) -> void:
	_sec(k, -8.0)
	k.stairs(Vector3(6.0, 0, -5.0), Vector3(6.0, GAL, -14.0), 4.0)
	k.rail(Vector3(4.15, 0, -5.45), Vector3(4.15, GAL, -14.0))
	k.strip(Vector3(7.96, 1.6, -5.2), Vector3(7.96, 6.4, -13.8), Vector3(-1, 0, 0), 0.1, "glow_blue")     # berth-power guide up the stair wall
	_sec(k, -20.0)
	k.floor_rect(RACK, WALL, -25.4, -14.0, GAL, "plate", 0.3)
	_sec(k, -30.0)
	if not esc:
		k.floor_rect(RACK, WALL, -34.6, -25.4, GAL, "grate", 0.3)
		k.rail(Vector3(4.2, GAL, -25.4), Vector3(4.2, GAL, -29.6))
	else:
		# The bridge over the cold plant has broken: jump it, or drop and walk round.
		k.floor_rect(RACK, WALL, GAP[0], -25.4, GAL, "grate", 0.3)
		k.floor_rect(RACK, WALL, -34.6, GAP[1], GAL, "grate", 0.3)
		k.rail(Vector3(4.2, GAL, GAP[1] - 0.3), Vector3(4.2, GAL, -29.6))
		k.obox(Vector3(6.1, 4.45, GAP[1] + 0.5), Basis.from_euler(Vector3(-0.62, 0.0, 0.06)), Vector3(3.6, 0.25, 1.3), "grate")
		k.obox(Vector3(5.9, 0.3, -27.4), Basis.from_euler(Vector3(0.16, 0.12, 0.0)), Vector3(3.3, 0.28, 2.5), "grate", true)
		k.obox(Vector3(4.4, 0.9, -27.0), Basis.from_euler(Vector3(0.3, 0.2, 1.1)), Vector3(2.6, 0.07, 0.07), "trim")
		k.anchor("sparks", Vector3(6.0, 4.8, GAP[1]), Vector3(0, -1, 0), "torn conduit at the broken end of the bridge")
	for sup: float in [-25.9, -34.1]:                             # bridge beams
		k.obox(Vector3(6.0, 4.5, sup), Basis(), Vector3(4.0, 0.4, 0.4), "trim")
	_sec(k, -37.5)
	k.floor_rect(RACK, WALL, -40.4, -34.6, GAL, "plate", 0.3)
	k.rail(Vector3(4.0, GAL, -40.3), Vector3(5.2, GAL, -40.3))
	for b in [[-14.05, -14.6], [-15.4, -19.6], [-20.4, -24.6], [-30.4, -34.6], [-35.4, -39.6]]:
		_sec(k, b[0])
		k.rail(Vector3(4.2, GAL, b[0]), Vector3(4.2, GAL, b[1]))
	# beams under the gallery ceiling, one per pier
	for z: float in [-15.0, -20.0, -25.0, -30.0, -35.0, -40.0]:
		_sec(k, z)
		k.obox(Vector3(6.25, SIDE_CEIL - 0.2, z), Basis(), Vector3(3.5, 0.4, 0.35), "rib")
	# soldiers' lockers, the captain's wall terminal, pipes
	_sec(k, -17.5)
	k.box(Vector3(7.6, GAL + 1.1, -17.5), Vector3(0.8, 2.2, 3.9), "cargo_navy")
	for i in 6:
		k.obox(Vector3(7.19, GAL + 1.12, -15.9 - i * 0.64), Basis(), Vector3(0.04, 1.96, 0.56), "cargo_grey")
		k.obox(Vector3(7.16, GAL + 1.25, -15.72 - i * 0.64), Basis(), Vector3(0.03, 0.16, 0.05), "trim")
	k.obox(Vector3(7.6, GAL + 2.26, -17.5), Basis(), Vector3(0.86, 0.12, 4.0), "trim")
	k.anchor("prop", Vector3(7.2, GAL, -17.5), Vector3(-1, 0, 0), "six soldiers' lockers, resealed with the ward chaplain's tape; one lining pulled loose")
	Th.spot(k, Vector3(7.0, GAL + 1.55, -17.2), "pocket_icon")
	Th.log_terminal(k, Vector3(7.98, GAL, -22.6), -PI / 2, "captain_log", true)
	for r in [[-14.2, -24.9], [-25.1, -34.9], [-35.1, -40.2]]:
		_sec(k, r[0])
		k.pipe(Vector3(7.78, 9.0, r[0]), Vector3(7.78, 9.0, r[1]), 0.16)
		k.pipe(Vector3(7.84, 8.55, r[0]), Vector3(7.84, 8.55, r[1]), 0.09)

# ---------------- the crossing ----------------
static func _crossing(k, pw, esc: bool) -> void:
	_sec(k, -30.0)
	# port arm: the way to the hold. Guide strips come up with the bus.
	for dz: float in [-1.3, 1.3]:
		pw.glow(CROSS, "strip", Vector3(-5.6, 0.025, -30 + dz), Vector3(3.2, 0.03, 0.14))
	k.pipe(Vector3(-7.75, 8.9, -25.6), Vector3(-7.75, 8.9, -34.4), 0.2)
	# The painted-out emblem on the crossing pier beside the hold door.
	k.obox(Vector3(-4.0, 1.75, -34.58), Basis(), Vector3(0.7, 1.5, 0.05), "scraped")
	k.anchor("emblem_painted_over", Vector3(-4.0, 1.75, -34.55), Vector3(0, 0, 1), "the Lit Door on the pier face, painted out in white, brush marks, the old outline just showing")
	Th.spot(k, Vector3(-4.0, 1.6, -34.3), "painted_door")
	# starboard arm, under the gallery bridge: the cold plant that feeds the berths.
	for z: float in [-31.5, -33.6]:
		k.lathe("plate", Vector3(6.5, 0, z), [Vector2(0.0, 0.0), Vector2(0.85, 0.0), Vector2(0.95, 0.25), Vector2(0.95, 3.0), Vector2(0.65, 3.5), Vector2(0.0, 3.6)], 12)
		k.lathe("glow_blue", Vector3(6.5, 0, z), [Vector2(0.97, 1.5), Vector2(0.97, 1.58)], 12)
		k.lathe("ice", Vector3(6.5, 0, z), [Vector2(0.99, 0.3), Vector2(0.99, 1.1)], 12)
		k.blocker(Vector3(6.5, 1.8, z), Vector3(1.8, 3.6, 1.8))
		k.pipe(Vector3(6.5, 3.5, z), Vector3(7.7, 4.1, z), 0.12)
	k.pipe(Vector3(7.7, 4.1, -25.6), Vector3(7.7, 4.1, -34.4), 0.2)
	k.pipe(Vector3(7.75, 0.5, -25.6), Vector3(7.75, 0.5, -34.4), 0.14)
	k.box(Vector3(7.4, 0.6, -26.6), Vector3(1.0, 1.2, 1.4), "trim")                            # pump housing
	k.obox(Vector3(6.88, 0.9, -26.6), Basis(), Vector3(0.04, 0.3, 0.8), "glow_blue")
	k.quad("ice", Vector3(4.7, 0.015, -30.0), Vector3(7.9, 0.015, -29.4), Vector3(7.9, 0.015, -34.5), Vector3(4.9, 0.015, -34.5), Vector3.UP)
	k.anchor("steam", Vector3(6.5, 0.2, -32.5), Vector3(0, 1, 0), "cold vapour creeping over the floor from the coolant tanks")
	k.anchor("prop", Vector3(6.5, 0, -32.5), Vector3(-1, 0, 0), "cold plant: two frosted coolant tanks, manifold, hoses into the rack walls")

# ---------------- the ward station ----------------
static func _oct(r: float, y: float) -> Array:
	var out := []
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		out.append(DAIS + Vector3(cos(a) * r, y, sin(a) * r))
	return out

static func _dais(k, pw, g: Node) -> void:
	_sec(k, -24.0)
	var top := PackedVector2Array()
	for p: Vector3 in _oct(2.5, 0.0):
		top.append(Vector2(p.x, p.z))
	k.floor_poly(top, 0.4, "plate", 0.4)
	# Sloped all round: you walk on and off it anywhere.
	var hi := _oct(2.5, 0.4)
	var lo := _oct(3.3, 0.0)
	var inl := _oct(1.9, 0.41)
	for i in 8:
		var j := (i + 1) % 8
		var out: Vector3 = (lo[i] + lo[j]) / 2.0 - DAIS
		k.quad("trim", lo[i], lo[j], hi[j], hi[i], out + Vector3.UP * 3.0, true)
		k.strip(inl[i], inl[j], Vector3.UP, 0.07, "brass")
		var edge: Vector3 = (hi[i] + hi[j]) / 2.0 - out.normalized() * 0.12
		pw.glow(4, "strip", edge + Vector3(0, 0.02, 0), Vector3(1.5, 0.03, 0.08), Basis(Vector3.UP, -(TAU * (i + 0.5) / 8.0 + PI / 8.0) + PI / 2))
	k.anchor("prop", DAIS + Vector3(0, 0.4, 0), Vector3(0, 0, 1), "ward station: octagonal dais, the console at its centre facing the hatch, under the corona")
	# The corona: a ring of lamps hung over the dais, dark until the bus is up.
	for i in 8:
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		var bs := Basis(Vector3.UP, -a + PI / 2)
		var c := DAIS + dir * 2.2 + Vector3(0, 6.2, 0)
		k.obox(c, bs, Vector3(1.95, 0.32, 0.14), "rib")
		pw.glow(4, "warm", c - dir * 0.085, Vector3(1.6, 0.14, 0.03), bs)
		pw.glow(4, "warm", c - Vector3(0, 0.17, 0), Vector3(1.6, 0.03, 0.1), bs)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var q := DAIS + Vector3(cos(a), 0, sin(a)) * 2.3
		k.pipe(q + Vector3(0, 6.3, 0), Vector3(q.x * 0.72, 12.9, q.z + (DAIS.z - q.z) * 0.28), 0.04)
	k.anchor("light", DAIS + Vector3(0, 6.2, 0), Vector3(0, -1, 0), "corona: hanging ring of lamps over the ward station, lit only when the main bus is up")
	# The ward master's desk, behind the log terminal on the starboard side. The
	# port side of the dais stays clear: it is the way to the hold (2.6 m lane).
	k.box(Vector3(0.95, 0.82, -25.55), Vector3(1.0, 0.84, 0.5), "trim")
	k.obox(Vector3(0.95, 1.26, -25.53), Basis(Vector3.RIGHT, -0.3), Vector3(0.92, 0.04, 0.46), "plate")
	for i in 3:
		k.obox(Vector3(0.65 + i * 0.3, 1.3, -25.43), Basis(Vector3.RIGHT, -0.3), Vector3(0.18, 0.03, 0.1), "glow_blue")
	k.anchor("prop", Vector3(0.95, 1.3, -25.5), Vector3(0, 0, 1), "ward master's desk: berth board, a cold cup, a chair pushed back")
	var restore := func():
		g.set_flag("lv_power")
		if is_instance_valid(pw):
			pw.power_on(true)
	Th.control(k, DAIS + Vector3(0, 0.4, -0.9), 0.0, "WARD CONSOLE",
		"Sleeper ward, troopship Palmer. Console standing by. Visor accepted. Main bus restored: nave lighting, one bay after another. Port hold door released. Two thousand berths, all steady.",
		restore, g.flag("lv_power"))
	Th.log_terminal(k, DAIS + Vector3(1.55, 0.4, -0.7), -0.45, "nave_ward_log")

# ---------------- the sanctuary bulkhead ----------------
static func _bulkhead(k, pw) -> void:
	_sec(k, -58.5)
	var z := -59.0
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 3.05, 4.3, z + 0.45), Vector3(0.6, 8.6, 0.9), "hull")                 # jambs
		k.obox(Vector3(sx * 2.72, 4.3, z + 0.92), Basis(), Vector3(0.12, 8.0, 0.1), "rib")
		k.box(Vector3(sx * 1.4, 4.0, z + 0.2), Vector3(2.7, 8.0, 0.4), "plate")                  # the two leaves
		for y: float in [0.8, 2.7, 4.9, 6.9]:
			k.obox(Vector3(sx * 1.45, y, z + 0.46), Basis(), Vector3(2.45, 0.3, 0.14), "trim")
		k.obox(Vector3(sx * 0.28, 4.0, z + 0.45), Basis(), Vector3(0.34, 7.9, 0.12), "iron")
		for y: float in [1.75, 5.85]:                                                            # bar clamps
			k.obox(Vector3(sx * 2.6, y, z + 0.7), Basis(), Vector3(0.6, 0.85, 0.5), "rib")
		pw.glow(10, "strip", Vector3(sx * 3.05, 4.3, z + 0.915), Vector3(0.1, 6.4, 0.03))
	k.obox(Vector3(0, 4.0, z + 0.05), Basis(), Vector3(0.14, 8.0, 0.2), "trim")                    # the seam itself: black
	var side := 1.0
	for y: float in [0.75, 2.3, 5.2, 6.45, 7.5]:                                                 # interlocking teeth down the seam
		k.obox(Vector3(side * 0.13, y, z + 0.5), Basis(), Vector3(0.52, 0.44, 0.22), "trim")
		side = -side
	k.box(Vector3(0, 8.45, z + 0.5), Vector3(6.7, 0.9, 1.0), "hull")                             # lintel
	k.obox(Vector3(0, 8.95, z + 0.55), Basis(), Vector3(7.0, 0.14, 1.1), "rib")
	for y: float in [1.75, 5.85]:                                                                # locking bars
		k.box(Vector3(0, y, z + 0.6), Vector3(5.5, 0.44, 0.3), "iron", false)
	# the lock, under a Finder's seal: the one red thing in the room
	k.lathe("iron", Vector3(0, 3.7, z + 0.4), [Vector2(1.3, 0.0), Vector2(1.3, 0.32), Vector2(1.1, 0.48), Vector2(0.62, 0.48), Vector2(0.52, 0.62), Vector2(0.0, 0.62)], 16, Basis())
	k.lathe("glow_red", Vector3(0, 3.7, z + 0.4), [Vector2(1.0, 0.49), Vector2(0.74, 0.49)], 16, Basis())
	k.lathe("brass", Vector3(0, 3.7, z + 0.4), [Vector2(0.3, 0.63), Vector2(0.3, 0.7), Vector2(0.0, 0.7)], 8, Basis())
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		k.obox(Vector3(cos(a) * 1.2, 3.7 + sin(a) * 1.2, z + 0.74), Basis(Vector3.BACK, a), Vector3(0.16, 0.16, 0.1), "rib")
	k.blocker(Vector3(0, 3.7, z + 0.7), Vector3(2.6, 2.6, 0.7))
	Th.spot(k, Vector3(0, 1.6, -57.75), "nave_bulkhead")
	# the tympanum over the lintel: a clean pale field where the emblem was
	k.obox(Vector3(0, 10.5, z + 0.04), Basis(), Vector3(2.0, 2.6, 0.08), "scraped")
	k.anchor("emblem_painted_over", Vector3(0, 10.5, z + 0.1), Vector3(0, 0, 1), "the Lit Door over the sanctuary bulkhead, three metres tall, painted out in white")
	k.anchor("prop", Vector3(0, 4.0, z + 0.5), Vector3(0, 0, 1), "sanctuary bulkhead: two blast leaves, toothed seam, two locking bars, round lock under a red Order seal; never opens")

# ---------------- lamp fittings, floor strips ----------------
static func _fittings(k, pw, esc: bool) -> void:
	for i in BAYS.size():
		var za: float = BAYS[i][0]
		var zb: float = BAYS[i][1]
		var zc := (za + zb) / 2.0
		_sec(k, zc)
		# floor guide strips either side of the runner
		for sx: float in [-1.0, 1.0]:
			if i != 4:
				pw.glow(i, "strip", Vector3(sx * 1.45, 0.025, zc), Vector3(0.1, 0.03, za - zb - 0.4))
		# a pendant lamp in each bay (the corona takes bay 4's place)
		var lost := esc and i in [2, 6, 8]
		if i == 4 or i == 10:
			continue
		for pz: float in ([zc] if i != CROSS else [zc - 2.6, zc + 3.2]):
			k.obox(Vector3(0, 12.25 if not lost else 13.2, pz), Basis(), Vector3(0.07, 3.0 if not lost else 1.1, 0.07), "trim")
			if lost:
				continue
			k.obox(Vector3(0, 10.62, pz), Basis(), Vector3(0.9, 0.26, 0.9), "trim")
			k.obox(Vector3(0, 10.8, pz), Basis(), Vector3(0.5, 0.2, 0.5), "rib")
			pw.glow(i, "warm", Vector3(0, 10.47, pz), Vector3(0.7, 0.05, 0.7))
			k.anchor("light", Vector3(0, 10.5, pz), Vector3(0, -1, 0), "pendant nave lamp, bay %d" % i)
	# sconces on the piers, at the level of the ledge
	for z: float in PIERS:
		var grp := 0
		for i in BAYS.size():
			if z < BAYS[i][0]:
				grp = i
		for sx: float in [-1.0, 1.0]:
			_sec(k, z)
			k.obox(Vector3(sx * 3.06, 4.5, z), Basis(), Vector3(0.1, 0.5, 0.3), "trim")
			pw.glow(grp, "warm", Vector3(sx * 3.0, 4.5, z), Vector3(0.03, 0.36, 0.18))

# ---------------- the alarm: the ship is going down ----------------
static func _alarm(k) -> void:
	for p in [Vector3(-1.3, 0, -10.2), Vector3(1.7, 0, -18.3), Vector3(-0.9, 0, -41.0)]:
		Th.fire(k, p, 1.2, true)
	Th.fire(k, Vector3(5.6, 0.4, -27.6), 0.8)
	_sec(k, -13.0)
	# a vault rib down across the aisle (room to walk round it on the starboard side)
	k.obox(Vector3(-1.0, 0.32, -13.2), Basis.from_euler(Vector3(0.0, 0.5, 0.06)), Vector3(4.2, 0.45, 0.5), "rib", true)
	k.obox(Vector3(-2.4, 0.2, -11.6), Basis.from_euler(Vector3(0.0, -0.8, 0.0)), Vector3(1.6, 0.4, 0.45), "rib", true)
	# pendant lamps on the floor
	k.obox(Vector3(1.4, 0.16, -12.2), Basis.from_euler(Vector3(0.2, 0.7, 0.1)), Vector3(0.9, 0.26, 0.9), "trim")
	_sec(k, -37.5)
	k.obox(Vector3(-0.6, 0.16, -38.4), Basis.from_euler(Vector3(0.1, 0.3, 0.25)), Vector3(0.9, 0.26, 0.9), "trim")
	k.obox(Vector3(0.9, 0.25, -42.6), Basis.from_euler(Vector3(0.0, 1.2, 0.05)), Vector3(3.0, 0.4, 0.45), "rib", true)
	k.anchor("sparks", Vector3(0, 13.0, -12.5), Vector3(0, -1, 0), "torn lamp cable spitting sparks")
	k.anchor("sparks", Vector3(0, 13.0, -37.5), Vector3(0, -1, 0), "torn lamp cable spitting sparks")
	k.anchor("screen", Vector3(-3.6, 3.0, -22.5), Vector3(1, 0, 0), "shutter status board: SLEEPER HOLD SEALED, SEPARATION ARMED, 2000 STEADY")
	var text := "Armoured berth shutter, closed and locked from inside. The sleeper hold is sealing itself, bay by bay, to break away from the ship. Berth power: independent. Two thousand vital signs: steady. They will not know any of this happened."
	Th.spot(k, Vector3(-3.7, 1.6, -11.45), "", "BERTH SHUTTER", text, "Crusader Records")
	Th.spot(k, Vector3(-4.95, 6.6, -22.5), "", "BERTH SHUTTER", text, "Crusader Records")
