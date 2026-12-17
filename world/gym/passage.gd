extends RoomDef
## West Passage: a low corridor with a bend. A barrier you can only pass in the
## Morph Ball, a low step (tap jump) and a tall step (full jump).

func meta() -> Dictionary:
	return {
		"name": "West Passage",
		"area": "gym",
		"bounds": [AABB(Vector3(-50, -1, 9.5), Vector3(27, 7, 5)), AABB(Vector3(-50, -1, -20), Vector3(6, 7, 29.5))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(-26, 0.1, 12), "yaw": PI / 2},
		"doors": [
			{"id": "D2", "pos": Vector3(-47, 0, -20), "axis": "z", "kind": "beam", "to": "shaft"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	b.box(Vector3(-36.5, -0.5, 12), Vector3(27, 1, 5), m.floor)
	b.box(Vector3(-47, -0.5, -5.25), Vector3(6, 1, 29.5), m.floor)
	b.box(Vector3(-36.5, 5.5, 12), Vector3(27, 1, 5), m.rock, false)
	b.box(Vector3(-47, 5.5, -5.25), Vector3(6, 1, 29.5), m.rock, false)
	b.wall(Vector3(-33.5, 2.5, 9.75), Vector3(21, 5, 0.5), m.rock)
	b.wall(Vector3(-36.5, 2.5, 14.25), Vector3(27, 5, 0.5), m.rock)
	b.wall(Vector3(-23.25, 2.5, 12), Vector3(0.5, 5, 5), m.rock)
	b.wall(Vector3(-49.75, 2.5, -2.75), Vector3(0.5, 5, 34.5), m.rock)
	b.wall(Vector3(-44.25, 2.5, -5.25), Vector3(0.5, 5, 29.5), m.rock)
	b.wall(Vector3(-47, 2.5, -19.75), Vector3(6, 5, 0.5), m.rock)
	b.box(Vector3(-29, 0.3, 11), Vector3(1.2, 0.6, 2.5), m.metal)          # low step
	b.box(Vector3(-36, 3, 12), Vector3(1, 4, 5), m.metal)                  # barrier: 1 m gap under it
	b.trim(Vector3(-36, 1.02, 12), Vector3(1.02, 0.06, 5), m.edge)
	b.box(Vector3(-47, 0.75, -3), Vector3(5.5, 1.5, 1.2), m.metal)         # tall step
	b.light(Vector3(-30, 4, 12), Color(0.3, 0.9, 0.85), 1.2, 10)
	b.light(Vector3(-42, 4, 12), Color(0.4, 0.6, 1.0), 1.0, 9)
	b.light(Vector3(-47, 4, -3), Color(0.3, 0.9, 0.85), 1.0, 10)
	b.light(Vector3(-47, 4, -15), Color(1.0, 0.6, 0.3), 1.0, 9)
	b.drone(Vector3(-47, 3, -11), 1.2, 1.0, 1.0)

	b.boulder(Vector3(-30.5, 0.3, 13.5), 0.6, 11)
	b.boulder(Vector3(-49.0, 0.45, 13.4), 1.1, 12)
	b.boulder(Vector3(-44.9, 0.3, -16.0), 0.7, 13)
	b.pipe(Vector3(-24.0, 4.6, 14.0), Vector3(-49.5, 4.6, 14.0), 0.12)
