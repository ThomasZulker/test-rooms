extends RefCounted
## HANGAR NARTHEX (CLAUDE PROPOSAL). The first room: the gunship sits on an
## island cradle over the launch well, the bay mouth behind it open to space
## with the planet below. A gantry leads to the inner deck and the arched
## hatch, held shut by three Order seals. The Order's courier hangs in the
## roof cradle (gone, once they have what they came for).
## Lessons: walk and turn (you start facing the planet), lock on + fire (the
## seals; the top one needs free look when you stand close), scan (the bay
## console cycles the lock), shoot the hatch. Optional: supply crates, the
## watch officer's helm, the launch well under the pad (bay log, crates).
## Escape: bridge gone (jump it), cargo down across the deck, re-entry fire
## outside. Local frame: +z = bay mouth, door DL1 at the origin.

const Kit := preload("res://scripts/prologue/kit.gd")
const T := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

const PAD := Vector3(0, 0, 26)
const START := Vector3(0, 0.1, 31.3)      # at the foot of the gunship's ramp, facing the planet
const SEALS := [Vector3(-4.7, 1.7, 1.1), Vector3(4.7, 1.7, 1.1), Vector3(0, 6.85, 1.1)]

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
	k.box(Vector3(0, -2.6, 39.25), Vector3(24, 4.8, 0.5), "hull")                      # sill under the bay mouth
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
	k.quad("field", Vector3(-12, -0.2, 39.3), Vector3(12, -0.2, 39.3), Vector3(12, 13, 39.3), Vector3(-12, 13, 39.3), Vector3(0, 0, -1))
	k.anchor("vista", Vector3(0, 3, 39), Vector3(0.25, -0.35, 1.0), "bay mouth: stars, the planet below and ahead")
	k.anchor("window", Vector3(0, 6, 39.3), Vector3(0, 0, -1), "air field across the bay mouth, faint shimmer")
	T.space(k, Vector3(0.25, -0.38, 1.0))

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
	T.gunship(k, PAD)
	T.checkpoint(k, PAD + Vector3(0, 1.5, 0), Vector3(14, 3, 14), START)
	T.checkpoint(k, Vector3(0, 1.5, 8), Vector3(24, 3, 13), Vector3(0, 0.1, 12.5))
	# The heirloom lamp, on its shelf inside the gunship's hatch (story bible: scannable).
	var lamp_at := PAD + Vector3(0.9, 1.9, 4.2)
	T.spot(k, lamp_at + Vector3(0, 0, 0.25), "hunter_lamp")
	BeamFX.sprite(k.root, Color(1.0, 0.72, 0.35, 0.9), 0.22).position = k.o + lamp_at
	Util.light(k.root, k.o + lamp_at, Color(1.0, 0.7, 0.4), 0.5, 3.0)
	# The hatch: three seals and the bay console (either order).
	var check := func():
		var left := 0
		for i in SEALS.size():
			if not g.taken.has("lv_bay:seal%d" % i):
				left += 1
		if left == 0 and g.taken.has("lv_bay:cycle"):
			g.set_flag("lv_bay_open")
	for i in SEALS.size():
		var key := "lv_bay:seal%d" % i
		if not g.taken.has(key):
			T.seal(k, SEALS[i], Vector3(0, 0, 1), func():
				g.taken[key] = true
				check.call())
	T.control(k, Vector3(5.9, 0, 2.5), 0.0, "BAY CONTROL", "Troopship Palmer, hangar control. Visor interface accepted. Inner hatch: lock cycle started. Note on file: hatch sealed from the bay side by ship's chaplains, three seals, no reason logged.", func():
		g.taken["lv_bay:cycle"] = true
		check.call(), g.taken.has("lv_bay:cycle"))
	# The watch officer's helm, on the dais by the lockers.
	k.sec("deck")
	k.lathe("plate", Vector3(8.6, 0.3, 5.6), [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.2, 0.12), Vector2(0.19, 0.24), Vector2(0.1, 0.33), Vector2(0.0, 0.35)], 10, Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, 0.9))
	T.spot(k, Vector3(8.6, 0.78, 5.6), "palmer_helm")
	T.log_terminal(k, Vector3(11.0, -5, 22.0), -PI / 2, "palmer_bay_log")
	if not esc:
		for p in [Vector3(2.6, 0, 12.6), Vector3(3.8, 0, 12.9), Vector3(3.1, 1.1, 12.7), Vector3(-5.2, 0, 8.6), Vector3(-6.4, 0, 8.9), Vector3(8.0, -5, 30.0), Vector3(6.8, -5, 30.6)]:
			T.crate(k, p)
		_shuttle(k)
	else:
		for p in [Vector3(-4, 0, 7), Vector3(7.5, 0, 10.5), Vector3(-9, -5, 24)]:
			BeamFX.emitter(k.root, k.o + p, PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0.2), Vector3(0, 0, -0.5)]), "spark", 36, 0.9, Vector3(0, 2.6, 0), Vector2(0.4, 0.9),
				PackedColorArray([Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.4, 0.08, 0.02, 0.0)]))
			k.lamp(p + Vector3(0, 1.2, 0), Color(1.0, 0.45, 0.15), 1.2, 7)
	k.finish()

## The Order's courier, hung by its back from the roof cradle on the port
## side of the well (CLAUDE PROPOSAL look: black iron, one brass dome, no
## markings at all). Scripted so the director can send it away.
static func _shuttle(k) -> void:
	var n := Node3D.new()
	n.name = "OrderShuttle"
	n.position = k.o + Vector3(-7.2, 7.3, 28.5)
	n.rotation = Vector3(0.0, 0.12, 0.0)
	k.root.add_child(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fwd := Transform3D(Basis(), Vector3.ZERO)       # lathe axis = local z (nose toward +z, the bay mouth)
	MeshGen.lathe(st, fwd, [Vector2(0.0, -4.6), Vector2(0.9, -4.4), Vector2(1.5, -3.2), Vector2(1.7, -1.0), Vector2(1.6, 1.4), Vector2(1.1, 3.4), Vector2(0.45, 4.6), Vector2(0.0, 4.8)], 10)
	for sx: float in [-1.0, 1.0]:
		MeshGen.box(st, Transform3D(Basis(Vector3.BACK, sx * 0.5), Vector3(sx * 2.1, -0.5, -1.6)), Vector3(2.4, 0.16, 3.4))
		MeshGen.lathe(st, Transform3D(Basis(), Vector3(sx * 1.5, 0.2, -4.4)), [Vector2(0.0, -0.9), Vector2(0.55, -0.8), Vector2(0.65, 0.4), Vector2(0.4, 0.9), Vector2(0.0, 0.9)], 8)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Kit.mat("iron")
	n.add_child(mi)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -1.35, 1.2)), [Vector2(0.0, 0.0), Vector2(0.95, 0.0), Vector2(0.85, 0.45), Vector2(0.5, 0.8), Vector2(0.0, 0.9)], 10)
	for q in 2:                                                                       # the cradle clamps it hangs from
		MeshGen.box(st, Transform3D(Basis(), Vector3(0, 2.6, -2.0 + q * 4.0)), Vector3(0.5, 2.4, 0.5))
		MeshGen.box(st, Transform3D(Basis(), Vector3(0, 1.55, -2.0 + q * 4.0)), Vector3(3.0, 0.4, 0.8))
	st.generate_tangents()
	mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Shrine.bronze()
	n.add_child(mi)
	for sx: float in [-1.0, 1.0]:
		BeamFX.sprite(n, Color(1.0, 0.3, 0.1, 0.5), 1.0).position = Vector3(sx * 1.5, 0.2, -5.4)
	var s := T.spot(k, Vector3(-7.2, 5.6, 28.5), "order_courier")
	s.reparent(n)
