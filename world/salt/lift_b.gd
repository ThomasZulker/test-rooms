extends RoomDef
## West Lift: a stand-in second area, to exercise area travel. A small lift
## hall with the return elevator, a save station, a journal stone and a flag
## gate that opens once the first martyr's relic is taken.

func meta() -> Dictionary:
	return {
		"name": "West Lift",
		"area": "salt",
		"bounds": [AABB(Vector3(-10, -1, 490), Vector3(20, 10, 20))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(0, 0.2, 496), "yaw": PI},
	}

func build(b: RoomBuilder) -> void:
	var ss: Material = b.m.sandstone
	b.box(Vector3(0, -0.5, 500), Vector3(20, 1, 20), b.m.sand)
	b.box(Vector3(0, 9.5, 500), Vector3(20, 1, 20), ss, false)
	b.wall(Vector3(-9.5, 4.5, 500), Vector3(1, 9, 20), ss)
	b.wall(Vector3(9.5, 4.5, 500), Vector3(1, 9, 20), ss)
	b.wall(Vector3(0, 4.5, 509.5), Vector3(20, 9, 1), ss)
	b.wall(Vector3(0, 4.5, 490.5), Vector3(20, 9, 1), ss)
	b.elevator(Vector3(0, 0, 500), "hall", Vector3(-17, 0.2, 1.5), 0.0)
	b.savepoint(Vector3(6, 0, 506))
	b.lore("journal_ignorant_1", Vector3(-6, 0, 506), PI)
	b.gate(Vector3(0, 2.5, 491.4), Vector3(4, 5, 0.6), "relic_1")
	b.trim(Vector3(0, 2.5, 491.0), Vector3(4.2, 5.2, 0.2), b.m.dark)
	b.light(Vector3(0, 6, 500), Color(1.0, 0.8, 0.55), 1.4, 18)

	b.boulder(Vector3(-8.0, 0.4, 492.0), 1.4, 31)
	b.boulder(Vector3(8.2, 0.3, 508.0), 1.1, 32)
