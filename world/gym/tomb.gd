extends RoomDef
## The first martyr's tomb (south of the Landing Hall). Trial hall: sunlight
## enters through a slit in the west wall; turn three bronze mirrors (shoot
## them) to carry it onto the sun seal in the south wall, which sinks and
## opens the burial chamber: sarcophagus, relic, icons with candles, incense.
## The icons and shrine pieces are for looking at only.

static var _daylight: Material

func meta() -> Dictionary:
	return {
		"name": "Martyr's Tomb",
		"area": "gym",
		"bounds": [AABB(Vector3(-5, -1, 23), Vector3(24, 12, 22)), AABB(Vector3(5, -1, 45), Vector3(14, 9, 12))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(7, 0.1, 27), "yaw": PI},
	}

func build(b: RoomBuilder) -> void:
	var ss: Material = b.m.sandstone
	var sand: Material = b.m.sand
	b.section("trial_hall")
	b.box(Vector3(7, -0.5, 34), Vector3(24, 1, 22), sand)
	b.box(Vector3(7, 10.5, 34), Vector3(24, 1, 22), ss, false)
	b.wall(Vector3(7, 5, 23.5), Vector3(24, 10, 1), ss)
	b.wall(Vector3(-4.5, 5, 34), Vector3(1, 10, 22), ss, [[Vector3(-4.5, 1.6, 39), Vector3(1.2, 0.5, 0.35)]])
	b.wall(Vector3(18.5, 5, 34), Vector3(1, 10, 22), ss)
	b.wall(Vector3(7, 5, 44.5), Vector3(24, 10, 1), ss, [[Vector3(13, 2.1, 44.5), Vector3(4, 4.2, 1.2)]])
	# Daylight outside the slit, and the shaft of sun it lets in.
	if _daylight == null:
		_daylight = Util.glow(Color(1.0, 0.92, 0.75), 3.0)
		_daylight.resource_name = "daylight"
	b.trim(Vector3(-5.3, 1.6, 39), Vector3(0.1, 1.0, 1.0), _daylight)
	b.spawn("sunbeam", {"pos": Vector3(-5.0, 1.6, 39), "dir": Vector3.RIGHT})
	b.light(Vector3(-3.4, 2.2, 39), Color(1.0, 0.85, 0.6), 1.4, 7)
	b.light(Vector3(7, 8, 32), Color(1.0, 0.72, 0.48), 0.55, 24)
	# Mirrors (start turned away; solution steps 5 / 1 / 7).
	for mm: Array in [[Vector3(2, 0, 39), 1], [Vector3(2, 0, 29), 6], [Vector3(13, 0, 29), 4]]:
		var at: Vector3 = mm[0]
		b.box(at + Vector3(0, 0.15, 0), Vector3(1.1, 0.3, 1.1), ss)
		b.spawn("mirror", {"pos": at + Vector3(0, 0.3, 0), "step": mm[1]})
	b.spawn("seal", {"key": "seal", "pos": Vector3(13, 2.1, 44.5)})
	b.spawn("lore", {"pos": Vector3(10.5, 0, 26), "scan_name": "WORN INSCRIPTION",
		"scan_text": "...each morning the light came in by the narrow window, and we turned the bright bronze to carry it home. Turn it once more, you who come after, and the door will know you."})
	# Burial chamber.
	b.section("burial_chamber")
	b.box(Vector3(12, -0.5, 51), Vector3(14, 1, 12), sand)
	b.box(Vector3(12, 7.5, 51), Vector3(14, 1, 12), ss, false)
	b.wall(Vector3(5.5, 3.5, 51), Vector3(1, 7, 12), ss)
	b.wall(Vector3(18.5, 3.5, 51), Vector3(1, 7, 12), ss)
	b.wall(Vector3(12, 3.5, 56.5), Vector3(14, 7, 1), ss)
	var shrine := Node3D.new()
	shrine.name = "Shrine"
	Shrine.sarcophagus(shrine, Vector3(12, 0, 51.5))
	Shrine.icon_shrine(shrine, Vector3(8.6, 0, 55.4), PI, "icon_a")
	Shrine.icon_shrine(shrine, Vector3(15.4, 0, 55.4), PI, "icon_b")
	Shrine.incense(shrine, Vector3(6.8, 0, 53.2))
	Shrine.incense(shrine, Vector3(17.2, 0, 53.2))
	b.add(shrine)
	b.spawn("lore", {"pos": Vector3(12, 0.3, 50.65), "size": Vector3(0.9, 0.45, 0.12), "scan_name": "TOMB OF A MARTYR",
		"scan_text": "Here rests one who stayed behind to keep watch over the gift, and gave their life rather than surrender it."})
	b.box(Vector3(12, 0.6, 55.3), Vector3(2.4, 1.2, 1.4), ss)
	b.spawn("pickup", {"key": "relic", "pos": Vector3(12, 1.8, 55.3), "kind": "relic", "flag": "relic_1"})
	b.lore("journal_naysayer_1", Vector3(-3.6, 0, 30), PI / 2)
	b.light(Vector3(12, 2.6, 53.6), Color(1.0, 0.62, 0.32), 1.6, 10)
	b.light(Vector3(12, 5.5, 47), Color(1.0, 0.75, 0.5), 0.4, 10)

	# Broken columns along the trial hall (none in the sunbeam's path) and drifted sand.
	b.section("trial_hall")
	for c: Array in [[Vector3(-2.6, 0, 27), 10.0], [Vector3(-2.6, 0, 33), 3.4], [Vector3(16.6, 0, 27), 10.0], [Vector3(16.6, 0, 33), 5.2], [Vector3(16.6, 0, 39), 10.0]]:
		var base: Vector3 = c[0]
		var h: float = c[1]
		b.box(base + Vector3(0, h / 2.0, 0), Vector3(1.2, h, 1.2), ss)
	b.boulder(Vector3(-3.3, 0.3, 32.0), 1.0, 11)
	b.boulder(Vector3(-3.6, 0.2, 43.4), 1.6, 12)
	b.boulder(Vector3(17.4, 0.25, 43.6), 1.4, 13)
	b.boulder(Vector3(17.2, 0.2, 24.6), 1.2, 14)
	b.boulder(Vector3(15.6, 0.3, 34.2), 0.8, 15)
