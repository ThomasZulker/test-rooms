extends RefCounted
## SPILLWAY FOOT, STAND-IN (CLAUDE PROPOSAL). Where the hunter wakes after the
## fall: the sea bed under Whitewall, at the foot of the furnace hall's quench
## spillway, beside a clay lamp that is burning under water. The real place is
## the world design's room dc_wake in the Drowned Crown; this is a small pocket
## of it so that the prologue has somewhere to end, and the director uses
## dc_wake instead as soon as that room exists.
## What it has to show: you are under water, the armour is heavy here (the
## water volume slows the walk and the jump: Tom's rule for the one drowned
## region), nearly everything you had is gone, and somebody left a light.
## Local frame (P.SEABED): sand at y 0, the spillway wall to the south (+z)
## behind you, the way on to the north (-z), not built yet.

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

const LAMP := Vector3(-1.7, 0.0, -3.6)      # the flat stone the lamp stands on (P.PT.wake_lamp is its flame)
const SURFACE := 34.0

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.SEABED)
	k.alarm = false
	# ---- the sea bed: sand, rising a little toward the rocks ----
	k.sec("bed")
	k.floor_rect(-20, 20, -28, 12, 0.0, "scraped", 1.0)
	for d: Array in [[-9.0, -9.0, 5.0, 0.16], [8.0, -14.0, 6.5, -0.12], [-4.0, -20.0, 7.0, 0.1], [11.0, 2.0, 4.0, 0.2]]:      # dunes
		k.obox(Vector3(d[0], 0.05, d[1]), Basis(Vector3.UP, d[3] * 5.0) * Basis(Vector3.RIGHT, d[3]), Vector3(d[2], 0.5, d[2] * 0.7), "scraped", true)
	# ---- south: the spillway wall and its mouth, and what came down with you ----
	k.sec("wall")
	k.box(Vector3(0, 16, 11.5), Vector3(40, 34, 3.0), "brick")
	k.arch(Vector3(0, 7.0, 9.9), Vector3(0, 0, 1), 6.0, 2.4, 3.0, 0.6, 0.8, "rib", false)
	k.box(Vector3(0, 9.4, 10.1), Vector3(5.2, 4.6, 0.3), "soot", false)                       # the mouth: black
	k.obox(Vector3(0, 3.4, 7.6), Basis(Vector3.RIGHT, 0.62), Vector3(5.6, 0.6, 9.0), "brick", true)   # the chute's last slope
	for s: Array in [[Vector3(-3.4, 0.4, 3.2), Vector3(0.5, 0.4, 0.2), Vector3(2.6, 0.5, 1.8)], [Vector3(3.8, 0.3, 4.4), Vector3(0.1, 1.1, -0.3), Vector3(2.2, 0.5, 2.4)],
			[Vector3(-1.2, 0.2, 5.6), Vector3(-0.2, 0.3, 0.1), Vector3(1.6, 0.4, 1.2)]]:
		k.obox(s[0], Basis.from_euler(s[1]), s[2], "brick", true)                             # balcony slabs
	k.anchor("prop", Vector3(0, 9.4, 10.0), Vector3(0, 0, -1), "the spillway mouth in Whitewall's foundation wall: an arched outfall 9 m above the sea bed, quench water still trailing out of it; fallen balcony slabs on the sand under it")
	# ---- the rocks that close the pocket: east, west, and a gap to the north ----
	k.sec("rocks")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var z := 9.0 - i * 6.0
			var h := rng.randf_range(7.0, 14.0)
			k.obox(Vector3(side * rng.randf_range(15.5, 18.5), h / 2.0 - 0.5, z), Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0, 3.0), rng.randf_range(-0.15, 0.15))),
				Vector3(rng.randf_range(6.0, 9.0), h, rng.randf_range(6.0, 9.0)), "scraped", true)
	for x: float in [-13.0, -7.5, 7.0, 12.5]:
		var h := rng.randf_range(6.0, 12.0)
		k.obox(Vector3(x, h / 2.0 - 0.5, -27.0), Basis.from_euler(Vector3(0.05, rng.randf_range(0, 3.0), 0.08)), Vector3(7.0, h, 6.0), "scraped", true)
	k.blocker(Vector3(-19.5, 15, -8), Vector3(1.0, 34, 42))
	k.blocker(Vector3(19.5, 15, -8), Vector3(1.0, 34, 42))
	k.blocker(Vector3(0, 15, -25.5), Vector3(40, 34, 1.0))                                    # the way on: not built yet
	# A line of old paving runs north out of the pocket: where the next room will begin.
	for i in 5:
		k.box(Vector3(-0.4 + 0.25 * (i % 2), 0.04, -9.0 - i * 3.6), Vector3(1.5, 0.12, 2.4), "brick", false)
	k.anchor("vista", Vector3(0, 2, -24), Vector3(0, 0, -1), "the way on (north): drowned paving leading out between the rocks into green murk; the world design's Drowned Crown starts here")
	# ---- the lamp: a clay lamp on a flat stone, its flame steady under water ----
	k.sec("lamp")
	k.obox(LAMP + Vector3(0, 0.2, 0), Basis(Vector3.UP, 0.4), Vector3(1.3, 0.4, 1.0), "scraped", true)
	k.lathe("brick", LAMP + Vector3(0, 0.4, 0), [Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.13, 0.05), Vector2(0.11, 0.11), Vector2(0.05, 0.13), Vector2(0.0, 0.13)], 10)
	var flame: Node3D = Th.glint(k, P.PT.wake_lamp, Color(1.0, 0.8, 0.45, 1.0), 0.3)
	flame.name = "Lamp"
	Util.light(flame, Vector3(0, 0.3, 0), Color(1.0, 0.72, 0.4), 3.0, 10.0)
	Th.spot(k, P.PT.wake_lamp + Vector3(0, 0.02, 0.1), "seabed_lamp")
	k.anchor("prop", LAMP + Vector3(0, 0.4, 0), Vector3.UP, "clay lamp, the twin of the one in the gunship: on a flat stone on the sea bed, burning steadily under water")
	# ---- light from above, and the water itself ----
	k.lamp(Vector3(0, 12, -2), Color(0.35, 0.8, 0.8), 1.4, 26.0)
	k.lamp(Vector3(-6, 7, -14), Color(0.25, 0.6, 0.7), 0.9, 18.0)
	Th.ent(k, "water", {"pos": k.o + Vector3(0, SURFACE / 2.0 - 2.0, -8), "size": Vector3(44, SURFACE + 4.0, 46), "fog_color": Color(0.02, 0.13, 0.16), "fog_density": 0.045})
	Th.checkpoint(k, Vector3(0, 1.5, 0), Vector3(6, 3, 6), P.PT.wake_start)
	k.finish()
