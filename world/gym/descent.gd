extends RoomDef
## Descent: drop down three terraces, then a full-width wall with one ball
## tunnel on top of a 1 m block (bomb-jump up, or jump and change form), sealed
## by a bomb block. A short corridor leads to the orange door back into the
## Landing Hall.

func meta() -> Dictionary:
	return {
		"name": "Descent",
		"area": "gym",
		"bounds": [AABB(Vector3(31, -1, -36), Vector3(14, 32, 56)), AABB(Vector3(23, -1, 12), Vector3(8, 7, 8))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(38, 21.1, -32), "yaw": PI},
		"doors": [
			{"id": "D5", "pos": Vector3(23, 0, 16), "axis": "x", "kind": "missile", "to": "hall"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	b.box(Vector3(38, -0.5, -8), Vector3(14, 1, 56), m.floor)
	b.box(Vector3(38, 30.5, -8), Vector3(14, 1, 56), m.rock, false)
	b.wall(Vector3(31.25, 15, -8), Vector3(0.5, 30, 56), m.rock, [[Vector3(31.25, 2.5, 16), Vector3(2, 5, 8)]])
	b.wall(Vector3(44.75, 15, -8), Vector3(0.5, 30, 56), m.rock)
	b.wall(Vector3(38, 15, -35.75), Vector3(14, 30, 0.5), m.rock)
	b.wall(Vector3(38, 15, 19.75), Vector3(14, 30, 0.5), m.rock)
	b.box(Vector3(38, 20.5, -32), Vector3(14, 1, 8), m.metal)              # entry ledge, top 21
	b.box(Vector3(38, 15.5, -24), Vector3(14, 1, 8), m.metal)              # terraces
	b.box(Vector3(38, 10.5, -16), Vector3(14, 1, 8), m.metal)
	b.box(Vector3(38, 5.5, -8), Vector3(14, 1, 8), m.metal)
	b.box(Vector3(38, 0.5, 8), Vector3(14, 1, 4), m.metal)                 # 1 m block
	b.wall(Vector3(38, 15, 10.5), Vector3(14, 30, 1), m.rock, [[Vector3(38, 1.5, 10.5), Vector3(2, 1, 2)]])
	b.trim(Vector3(38, 2.02, 10), Vector3(2, 0.06, 0.1), m.edge)
	b.breakable("tunnel_block", "bomb", Vector3(38, 1.5, 10.5), Vector3(2, 1, 1), Color(0.9, 0.8, 0.25))
	# Corridor to the Landing Hall.
	b.box(Vector3(27, -0.5, 16), Vector3(8, 1, 8), m.floor)
	b.box(Vector3(27, 5.5, 16), Vector3(8, 1, 8), m.rock, false)
	b.wall(Vector3(27, 2.5, 12.25), Vector3(8, 5, 0.5), m.rock)
	b.wall(Vector3(27, 2.5, 19.75), Vector3(8, 5, 0.5), m.rock)
	b.wall(Vector3(23.25, 2.5, 16), Vector3(0.5, 5, 8), m.rock)
	b.light(Vector3(38, 25, -32), Color(0.4, 0.6, 1.0), 1.2, 14)
	b.light(Vector3(38, 14, -20), Color(0.3, 0.9, 0.85), 1.2, 14)
	b.light(Vector3(38, 6, 0), Color(1.0, 0.7, 0.4), 1.2, 14)
	b.light(Vector3(38, 3, 15), Color(0.3, 0.9, 0.85), 1.0, 10)
	b.light(Vector3(27, 3, 16), Color(1.0, 0.6, 0.3), 1.0, 8)
	b.drone(Vector3(38, 14, -16), 3.0, 0.8, 1.0)
	b.drone(Vector3(38, 5, 2), 4.0, 0.6, 3.0)
	b.crawler(Vector3(38, 11.4, -16), Vector3(1, 0, 0), 4.0)
	b.turret(Vector3(34, 0, 3))
	b.pickup("corner", Vector3(42, 0.8, 16))

	b.boulder(Vector3(32.4, 0.6, 4.0), 1.5, 41)
	b.boulder(Vector3(43.6, 0.5, 4.5), 1.2, 42)
	b.boulder(Vector3(43.5, 11.4, -12.6), 0.9, 43)
	b.boulder(Vector3(32.6, 16.4, -20.8), 1.0, 44)
	b.pipe(Vector3(44.4, 7.2, -35.0), Vector3(44.4, 7.2, 9.5), 0.16)
	b.pipe(Vector3(44.4, 7.8, -35.0), Vector3(44.4, 7.8, 9.5), 0.1)
