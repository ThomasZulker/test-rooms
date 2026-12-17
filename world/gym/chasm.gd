extends RoomDef
## Chasm: a long room over a bottomless pit. Moving platforms (sideways, then
## up) that a power relay switches on, then a row of pillars. Falling in puts
## you back at the door you came in by.

func meta() -> Dictionary:
	return {
		"name": "Chasm",
		"area": "gym",
		"bounds": [AABB(Vector3(-41, -1, -36), Vector3(72, 36, 12))],
		"kill_y": 12.0,
		"spawn": {"pos": Vector3(-38, 21.1, -30), "yaw": -PI / 2},
		"doors": [
			{"id": "D4", "pos": Vector3(31, 21, -30), "axis": "x", "kind": "beam", "to": "descent"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	b.box(Vector3(-5, -0.5, -30), Vector3(72, 1, 12), m.dark)
	b.box(Vector3(-5, 34.5, -30), Vector3(72, 1, 12), m.rock, false)
	b.wall(Vector3(-5, 17, -24.25), Vector3(72, 34, 0.5), m.rock)
	b.wall(Vector3(-5, 17, -35.75), Vector3(72, 34, 0.5), m.rock)
	b.wall(Vector3(-40.75, 17, -30), Vector3(0.5, 34, 12), m.rock)
	b.wall(Vector3(30.75, 17, -30), Vector3(0.5, 34, 12), m.rock)
	b.box(Vector3(-38, 20.5, -30), Vector3(6, 1, 12), m.metal)             # entry ledge
	b.box(Vector3(-29, 20.5, -30), Vector3(4, 1, 4), m.metal)
	b.panel(Vector3(-37, 21, -34.8), 0.0, "chasm:power")                   # powers the two platforms
	b.mover(Vector3(-23, 20.5, -30), Vector3(-13, 20.5, -30), Vector3(4, 1, 4), 6.0, "chasm:power")
	b.box(Vector3(-8, 20.5, -30), Vector3(6, 1, 8), m.metal)               # island
	b.mover(Vector3(-2, 20.5, -30), Vector3(-2, 24.5, -30), Vector3(3, 1, 3), 5.0, "chasm:power")
	b.box(Vector3(4, 23.5, -30), Vector3(6, 1, 6), m.metal)                # high ledge
	b.box(Vector3(11, 12, -30), Vector3(2, 24, 2), m.metal)                # pillars
	b.box(Vector3(15, 11.5, -30), Vector3(2, 23, 2), m.metal)
	b.box(Vector3(19, 11, -30), Vector3(2, 22, 2), m.metal)
	b.box(Vector3(27, 20.5, -30), Vector3(8, 1, 12), m.metal)              # exit ledge
	b.light(Vector3(-38, 26, -30), Color(0.4, 0.6, 1.0), 1.2, 14)
	b.light(Vector3(-8, 27, -30), Color(0.3, 0.9, 0.85), 1.2, 16)
	b.light(Vector3(15, 28, -30), Color(0.4, 0.6, 1.0), 1.2, 16)
	b.light(Vector3(27, 26, -30), Color(1.0, 0.7, 0.4), 1.2, 14)
	b.light(Vector3(-5, 3, -30), Color(1.0, 0.25, 0.15), 2.0, 30)
	b.drone(Vector3(-8, 25, -30), 3.0, 0.7, 0.0)
	b.drone(Vector3(20, 27, -30), 2.0, 1.0, 2.0)
	b.swooper(Vector3(4, 28.5, -30))

	# Big rocks down in the pit (seen from the platforms), a few on the ledges.
	b.boulder(Vector3(-25.0, 1.2, -29.0), 4.0, 31)
	b.boulder(Vector3(-12.0, 1.0, -33.0), 3.2, 32)
	b.boulder(Vector3(2.0, 1.4, -27.5), 4.5, 33)
	b.boulder(Vector3(16.0, 1.0, -33.5), 3.0, 34)
	b.boulder(Vector3(22.0, 1.2, -26.5), 3.6, 35)
	b.boulder(Vector3(-39.8, 21.4, -35.0), 0.9, 36)
	b.boulder(Vector3(30.0, 21.5, -25.0), 1.2, 37)
	for x: float in [-24.0, -6.0, 12.0]:
		b.rib(Vector3(x, 0.0, -35.5), Vector3(1, 0, 0), Vector3(0, 0, 1), 5.0, 33.8)
