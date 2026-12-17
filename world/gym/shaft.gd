extends RoomDef
## Shaft: a tall square shaft climbed by a spiral of ledges with full jumps.

func meta() -> Dictionary:
	return {
		"name": "Shaft",
		"area": "gym",
		"bounds": [AABB(Vector3(-53, -1, -32), Vector3(12, 32, 12))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(-47, 0.1, -23), "yaw": 0.0},
		"doors": [
			{"id": "D3", "pos": Vector3(-41, 21, -28), "axis": "x", "kind": "beam", "to": "chasm"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	b.box(Vector3(-47, -0.5, -26), Vector3(12, 1, 12), m.floor)
	b.box(Vector3(-47, 30.5, -26), Vector3(12, 1, 12), m.rock, false)
	b.wall(Vector3(-47, 15, -20.25), Vector3(12, 30, 0.5), m.rock)
	b.wall(Vector3(-47, 15, -31.75), Vector3(12, 30, 0.5), m.rock)
	b.wall(Vector3(-52.75, 15, -26), Vector3(0.5, 30, 12), m.rock)
	b.wall(Vector3(-41.25, 15, -26), Vector3(0.5, 30, 12), m.rock)
	var ledges := [
		[Vector3(-50.5, 0, -22), 2.6], [Vector3(-50.5, 0, -26), 5.2], [Vector3(-50.5, 0, -30), 7.8],
		[Vector3(-46.5, 0, -30), 10.4], [Vector3(-43, 0, -30), 13.0], [Vector3(-43, 0, -24.5), 15.6],
		[Vector3(-47, 0, -22.5), 18.2],
	]
	for l: Array in ledges:
		var c: Vector3 = l[0]
		b.box(Vector3(c.x, l[1] - 0.5, c.z), Vector3(3, 1, 3), m.metal)
	b.box(Vector3(-42.75, 20.5, -28), Vector3(2.5, 1, 5), m.metal)         # exit ledge, top 21
	b.light(Vector3(-47, 3, -26), Color(0.3, 0.9, 0.85), 1.2, 12)
	b.light(Vector3(-47, 14, -26), Color(0.4, 0.6, 1.0), 1.2, 12)
	b.light(Vector3(-47, 26, -26), Color(1.0, 0.7, 0.4), 1.2, 12)
	b.drone(Vector3(-47, 12, -26), 2.0, 0.7, 0.5)
	b.pickup("ledge", Vector3(-46.5, 11.2, -30))

	b.boulder(Vector3(-51.8, 0.6, -23.5), 1.5, 21)
	b.boulder(Vector3(-42.4, 0.5, -30.6), 1.3, 22)
	b.boulder(Vector3(-42.6, 0.35, -21.6), 0.8, 23)
	for y: float in [8.0, 16.0, 24.0]:
		b.pipe(Vector3(-52.4, y, -31.4), Vector3(-52.4, y, -20.6), 0.14)
