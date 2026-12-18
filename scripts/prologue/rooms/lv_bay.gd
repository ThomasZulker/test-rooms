extends RefCounted
## HANGAR BAY (CLAUDE PROPOSAL). The first room: the gunship sits on an
## island cradle over the launch well, the bay mouth behind it open to space
## with the planet below. A gantry leads to the inner deck and the arched
## hatch into the ship.
## ONE LESSON AT A TIME (Tom, playtest of v29): you start at the gunship's
## nose looking straight at the hatch. One terminal stands beside the path.
## Scan it (scan mode, then scan). A short silent scene shows the four locks
## on the hatch frame light up. Lock on and shoot the four. The hatch opens.
## Nothing else in the room asks for anything: no crates, no logs. The only
## other scan is the gunship itself.
## Escape: bridge gone (jump it), cargo down across the deck, re-entry fire
## outside. Local frame: +z = bay mouth, door DL1 at the origin.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

const PAD := Vector3(0, 0, 26)
const START := Vector3(0, 0.1, 20.6)      # in front of the gunship's nose, facing the hatch
const TERMINAL := Vector3(3.2, 0, 6.2)    # hatch control: beside the path, screen toward the gunship
## The four hatch locks: two each side of the arch, all in view from the deck
## with no need to look up (the old third seal sat at 6.85 m and could not be locked on to).
const LOCKS := [Vector3(-4.9, 1.5, 1.1), Vector3(4.9, 1.5, 1.1), Vector3(-4.9, 3.0, 1.1), Vector3(4.9, 3.0, 1.1)]
const HatchLock := preload("res://scripts/prologue/hatch_lock.gd")

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SHIP)
	var g: Node = k.g
	var esc: bool = k.alarm

	# ---- inner deck and the hatch wall ----
	k.sec("deck")
	k.floor_rect(-12, 12, 1, 14.5, 0.0)
	k.door_wall(Vector3(0, 4.5, 0.5), Vector3(25, 19, 1.0))
	k.portal(Vector3(0, 0, 1.0), Vector3(0, 0, 1))
	k.anchor("emblem_painted_over", Vector3(0, 9.6, 1.05), Vector3(0, 0, 1), "the Lit Door over the hatch, painted out white")
	for sx: float in [-1.0, 1.0]:      # guide strips toward the hatch
		k.strip(Vector3(sx * 1.4, 0, 13.8), Vector3(sx * 1.4, 0, 2.2), Vector3.UP, 0.16)
	# Port side: Crusader stores. Starboard: bay control, the watch post.
	k.container(Vector3(-9.6, 0, 5.4), 0.0, "grey", 2)
	k.container(Vector3(-6.9, 0, 4.4), 0.0, "navy", 1, 4.0)
	k.container(Vector3(-9.6, 0, 11.3), PI / 2, "grey", 1, 4.4)
	k.box(Vector3(9.3, 0.15, 4.2), Vector3(5.0, 0.3, 5.6), "plate")                    # watch dais
	k.box(Vector3(11.4, 1.6, 4.2), Vector3(0.8, 2.6, 5.0), "trim")                     # locker bank
	k.strip(Vector3(11.0, 2.6, 2.0), Vector3(11.0, 2.6, 6.4), Vector3(-1, 0, 0), 0.1)
	k.anchor("prop", Vector3(11.4, 0.3, 4.2), Vector3(-1, 0, 0), "watch lockers, one hanging open")
	# Overhead crane with a slung container (clear of your head).
	k.sec("roof")
	k.box(Vector3(0, 10.2, 9.0), Vector3(23.6, 0.6, 0.9), "trim", false)
	k.box(Vector3(5.5, 9.5, 9.0), Vector3(1.8, 0.9, 1.6), "rib", false)
	for dx: float in [-0.8, 0.8]:
		k.pipe(Vector3(5.5 + dx, 9.1, 9.0), Vector3(5.5 + dx, 7.9, 9.0), 0.05)
	if not esc:
		k.obox(Vector3(5.5, 6.6, 9.0), Basis(Vector3.UP, 0.25), Vector3(2.5, 2.5, 4.0), "cargo_grey")
	else:
		# Escape: it has come down across the approach. Go round it.
		k.container(Vector3(1.5, 0, 8.6), 1.1, "grey", 1, 4.0)

	# ---- launch well, the cradle pad and the gantry ----
	k.sec("well")
	k.floor_rect(-12, 12, 14.5, 39, -5.0, "hull")
	k.box(Vector3(0, -2.75, 14.25), Vector3(24, 4.5, 0.5), "hull")
	k.box(Vector3(0, -4.4, 39.25), Vector3(24, 1.2, 0.5), "hull")                      # low sill under the bay mouth: the planet shows over it
	k.column(Vector3(PAD.x, -5, PAD.z), 2.4, 4.5, 8, "hull")
	for a in 4:                                                                       # cradle arms under the pad
		var d := Vector3(cos(a * PI / 2 + PI / 4), 0, sin(a * PI / 2 + PI / 4))
		k.obox(PAD + d * 3.6 + Vector3(0, -1.6, 0), Basis.looking_at(d + Vector3(0, 0.75, 0), Vector3.UP), Vector3(0.7, 0.7, 5.6), "rib")
	k.pipe(Vector3(-11.6, -4.2, 15.2), Vector3(-11.6, -4.2, 38.6), 0.35)
	k.pipe(Vector3(-10.8, -4.5, 15.2), Vector3(-10.8, -4.5, 38.6), 0.2)
	k.pipe(Vector3(-11.6, -4.2, 30.0), Vector3(-2.2, -4.2, 27.0), 0.25)
	for z: float in [20.0, 32.0]:                                                     # fuel tanks on the port side of the well
		k.lathe("plate", Vector3(-8.5, -5, z), [Vector2(0.0, 0.0), Vector2(1.5, 0.0), Vector2(1.7, 0.3), Vector2(1.7, 2.5), Vector2(1.2, 3.1), Vector2(0.0, 3.2)], 12)
		k.lathe("glow_amber", Vector3(-8.5, -5, z), [Vector2(1.72, 1.2), Vector2(1.72, 1.32)], 12)
		k.blocker(Vector3(-8.5, -3.4, z), Vector3(3.2, 3.2, 3.2))
	k.stairs(Vector3(10.4, -5, 27.5), Vector3(10.4, 0, 18.0), 3.0)                    # the way back up
	k.floor_rect(8.9, 12, 14.5, 18.0, 0.0, "plate", 0.4)
	k.rail(Vector3(8.95, 0, 17.95), Vector3(8.95, 0, 14.6))
	k.sec("pad")
	var oct := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		oct.append(Vector2(PAD.x + cos(a) * 7.0, PAD.z + sin(a) * 7.0))
	k.floor_poly(oct, 0.0, "plate", 0.7)
	for i in 8:                                                                       # landing lights on the pad rim
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		var tan := Vector3(-dir.z, 0, dir.x)
		k.strip(PAD + dir * 6.2 - tan * 1.6, PAD + dir * 6.2 + tan * 1.6, Vector3.UP, 0.18, "glow_amber" if not esc else "glow_red")
	k.strip(PAD + Vector3(-1.2, 0, -5.6), PAD + Vector3(-1.2, 0, 5.6), Vector3.UP, 0.1)
	k.strip(PAD + Vector3(1.2, 0, -5.6), PAD + Vector3(1.2, 0, 5.6), Vector3.UP, 0.1)
	if not esc:
		k.catwalk([Vector3(0, 0.02, 19.9), Vector3(0, 0.02, 14.2)], 3.0, true)
	else:
		# Escape: the gantry has torn away. A stub each side; jump the gap
		# (or drop into the well and take the stairs).
		k.catwalk([Vector3(0, 0.02, 15.6), Vector3(0, 0.02, 14.2)], 3.0, false)
		k.obox(Vector3(0.6, -4.2, 17.6), Basis.from_euler(Vector3(0.5, 0.3, 0.2)), Vector3(3.0, 0.2, 3.6), "grate")

	# ---- the shell: side walls, pointed vault, the bay mouth ----
	k.sec("shell")
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 12.25, 0.5, 20), Vector3(0.5, 11.0, 38), "wall")
		k.box(Vector3(sx * 12.1, -2.5, 26.5), Vector3(0.3, 5.0, 24), "hull", false)
	k.vault(Vector3(0, 0, 1), Vector3(0, 0, 39), 24.0, 6.0, 7.0, 6.34)
	k.arch(Vector3(0, 0, 39.2), Vector3(0, 0, 1), 24.0, 6.0, 7.0, 1.0, 1.2, "hull")
	k.blocker(Vector3(0, 4, 39.6), Vector3(26, 19, 0.6))                              # the air field holds you too
	k.quad("field", Vector3(-12, -3.8, 39.3), Vector3(12, -3.8, 39.3), Vector3(12, 13, 39.3), Vector3(-12, 13, 39.3), Vector3(0, 0, -1))
	k.anchor("vista", Vector3(0, 3, 39), Vector3(0.25, -0.35, 1.0), "bay mouth: stars, the planet below and ahead")
	k.anchor("window", Vector3(0, 6, 39.3), Vector3(0, 0, -1), "air field across the bay mouth, faint shimmer")
	Th.space(k, Vector3(0.25, -0.38, 1.0))

	# ---- lights ----
	var orange := Color(1.0, 0.5, 0.18)
	k.lamp(Vector3(0, 6.5, 35), orange if esc else Color(0.62, 0.76, 1.0), 2.2 if esc else 1.7, 28)     # planet-shine / re-entry glow
	k.lamp(Vector3(0, 4.5, 23), Color(1.0, 0.72, 0.42), 1.0, 13)                                       # pad work light
	k.lamp(Vector3(0, 5.0, 4.5), Color(0.55, 0.85, 1.0), 1.25, 13, true)                               # hatch
	k.lamp(Vector3(8.6, 3.0, 4.6), Color(1.0, 0.62, 0.3), 0.9, 8)                                      # watch post
	k.lamp(Vector3(-7.5, 4.5, 9.5), Color(0.5, 0.7, 1.0), 0.8, 11, true)
	k.lamp(Vector3(0, -3.2, 21), Color(0.3, 0.9, 0.85), 0.9, 12, true)                                 # down in the well
	k.lamp(Vector3(-7, -2.6, 33), Color(1.0, 0.6, 0.25), 0.8, 10)

	# ---- things ----
	Th.gunship(k, PAD)
	Th.spot(k, PAD + Vector3(-2.1, 1.6, -2.0), "gunship")            # the hunter's own ship: optional scan
	Th.checkpoint(k, PAD + Vector3(0, 1.5, 0), Vector3(14, 3, 14), START)
	Th.checkpoint(k, Vector3(0, 1.5, 8), Vector3(24, 3, 13), Vector3(0, 0.1, 12.5))
	# Stair rail down into the well: the art's rail has no collision of its own.
	for i in 8:
		var f := (i + 0.5) / 8.0
		k.blocker(Vector3(8.95, -5.0 + 5.0 * f + 0.55, 27.5 - 9.5 * f), Vector3(0.12, 1.1 + 5.0 / 8.0, 9.5 / 8.0 + 0.02))
	# The hatch: scan the control, the four locks light up, shoot the four.
	# lv_bay:cycle = control scanned. lv_bay:shown = the scene that lights the
	# locks has played (the director sets it). lv_bay:lock<i> = that lock is broken.
	var check := func():
		for i in LOCKS.size():
			if not g.taken.has("lv_bay:lock%d" % i):
				return
		g.set_flag("lv_bay_open")
	for i in LOCKS.size():
		var key := "lv_bay:lock%d" % i
		if g.taken.has(key):
			continue
		var l := StaticBody3D.new()
		l.set_script(HatchLock)
		l.name = "HatchLock%d" % i
		l.lit = g.taken.has("lv_bay:shown")
		l.on_broken = func():
			g.taken[key] = true
			check.call()
		l.position = k.o + LOCKS[i]
		k.root.add_child(l)
	var term := Th.control(k, TERMINAL, 0.0, "HATCH CONTROL", "Inner hatch: four locks, released to manual.", func():
		g.taken["lv_bay:cycle"] = true, g.taken.has("lv_bay:cycle"))
	term.name = "HatchControl"
	Util.light(term, Vector3(0, 1.6, 0.9), Color(1.0, 0.6, 0.25), 0.9, 5.0)      # it is the one thing lit on the deck
	if esc:
		for p in [Vector3(-4, 0, 7), Vector3(7.5, 0, 10.5), Vector3(-9, -5, 24)]:
			Th.fire(k, p, 1.0, true)
	k.finish()
