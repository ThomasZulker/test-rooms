extends RoomDef
## Landing Hall: the original test chamber. Pillars, a ramp, steps to a
## walkway, a missile block, a morph tunnel with a bomb block. Doors: west
## (blue, West Passage), east (orange, back from the Descent), south (the
## Martyr's Tomb) and, between the two ribs of the west wall, the proving area.

func meta() -> Dictionary:
	return {
		"name": "Landing Hall",
		"area": "gym",
		"bounds": [AABB(Vector3(-23, -1, -23), Vector3(46, 18, 46))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(0, 0.1, 14), "yaw": 0.0},
		"doors": [
			{"id": "D1", "pos": Vector3(-23, 0, 12), "axis": "x", "kind": "beam", "to": "passage"},
			{"id": "D6", "pos": Vector3(7, 0, 23), "axis": "z", "kind": "beam", "to": "tomb"},
			{"id": "D7", "pos": Vector3(-23, 0, -3), "axis": "x", "kind": "beam", "to": "vault"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	b.box(Vector3(0, -0.5, 0), Vector3(46, 1, 46), m.floor)
	b.box(Vector3(0, 16.5, 0), Vector3(46, 1, 46), m.rock, false)
	b.wall(Vector3(0, 8, -22.5), Vector3(46, 16, 1), m.rock)
	b.wall(Vector3(0, 8, 22.5), Vector3(46, 16, 1), m.rock)
	b.wall(Vector3(-22.5, 8, 0), Vector3(1, 16, 46), m.rock)
	b.wall(Vector3(22.5, 8, 0), Vector3(1, 16, 46), m.rock)
	b.box(Vector3(-7, 3, 4), Vector3(2, 6, 2), m.metal)
	b.box(Vector3(7, 2, 6), Vector3(2.5, 4, 2.5), m.metal)
	b.box(Vector3(-4, 0.9, 16), Vector3(4, 0.4, 8), m.metal, true, Vector3(13, 0, 0))   # ramp
	b.box(Vector3(-4, 1.0, 10.5), Vector3(4, 2.0, 3), m.metal)
	b.box(Vector3(-16, 0.75, -6), Vector3(3, 1.5, 3), m.metal)
	b.box(Vector3(-13, 1.5, -10), Vector3(3, 3.0, 3), m.metal)
	b.box(Vector3(-17, 2.25, -13.5), Vector3(3, 4.5, 3), m.metal)
	b.box(Vector3(-9, 5.5, -19.5), Vector3(22, 1, 5), m.metal)                       # walkway
	b.box(Vector3(13, 5.5, -19.5), Vector3(14, 1, 5), m.metal)
	b.trim(Vector3(-9, 6.05, -17.05), Vector3(22, 0.1, 0.1), m.edge)
	b.trim(Vector3(13, 6.05, -17.05), Vector3(14, 0.1, 0.1), m.edge)
	b.box(Vector3(18, 9.5, -19.5), Vector3(8, 1, 5), m.metal)
	b.box(Vector3(18, 8, -16.75), Vector3(8, 4, 0.5), m.metal)
	b.breakable("missile_block", "missile", Vector3(14.25, 7.5, -19.5), Vector3(0.5, 3, 5), Color(1.0, 0.45, 0.12))
	b.box(Vector3(17, 3.5, 2), Vector3(10, 1, 16), m.rock)                           # morph tunnel
	b.box(Vector3(16, 2, 2), Vector3(8, 2, 16), m.rock)
	b.box(Vector3(16, 0.5, -3.3), Vector3(8, 1, 5.4), m.rock)
	b.box(Vector3(16, 0.5, 5.3), Vector3(8, 1, 9.4), m.rock)
	b.box(Vector3(21, 1.5, -4.5), Vector3(2, 3, 3), m.rock)
	b.box(Vector3(21, 1.5, 6.5), Vector3(2, 3, 7), m.rock)
	b.trim(Vector3(11.95, 1.02, 0), Vector3(0.1, 0.06, 1.4), m.edge)
	b.breakable("bomb_block", "bomb", Vector3(17, 0.5, 0), Vector3(1, 1, 1.2), Color(0.9, 0.8, 0.25))
	b.light(Vector3(0, 12, 0), Color(0.5, 0.8, 1.0), 1.2, 30)
	b.light(Vector3(-16, 5, -10), Color(0.3, 0.9, 0.85), 1.5, 14)
	b.light(Vector3(14, 9, -19), Color(1.0, 0.6, 0.3), 1.5, 10)
	b.light(Vector3(21, 2, 0), Color(1.0, 0.7, 0.3), 1.5, 6)
	b.light(Vector3(10, 2, 0), Color(0.3, 0.9, 0.85), 1.0, 6)
	b.light(Vector3(0, 3, 18), Color(0.4, 0.6, 1.0), 1.0, 14)
	b.drone(Vector3(0, 3.5, 2), 6.0, 0.6, 0.0)
	b.drone(Vector3(-9, 8, -6), 2.5, 1.1, 2.0)
	b.drone(Vector3(8, 10, -14), 4.0, 0.8, 4.0)
	b.drone(Vector3(-7, 7.2, 4), 0.0, 0.0, 0.0)
	b.crawler(Vector3(2, 0.4, -6), Vector3(1, 0, 0), 5.0)
	b.swooper(Vector3(8, 9, 12))
	b.turret(Vector3(-14, 6, -20))
	b.pickup("walkway", Vector3(18, 7, -19.5))
	b.savepoint(Vector3(-16, 0, 17))
	b.elevator(Vector3(-17, 0, -2), "lift_b", Vector3(0, 0.2, 496), PI)
	b.lore("journal_believer_1", Vector3(-20.5, 0, 6), PI / 2)
	b.pickup("tunnel", Vector3(21, 0.8, 0))

	# Set dressing: support ribs and pipes on the walls, boulders in the corners.
	for z: float in [-8.0, 2.0]:
		b.rib(Vector3(-22.0, 0, z), Vector3(0, 0, 1), Vector3(1, 0, 0), 4.0, 10.0)
	for x: float in [-12.0, 0.0, 16.0]:
		b.rib(Vector3(x, 0, 22.0), Vector3(1, 0, 0), Vector3(0, 0, -1), 4.0, 10.0)
	b.pipe(Vector3(-21.5, 11.5, 21.7), Vector3(21.5, 11.5, 21.7))
	b.pipe(Vector3(-21.5, 12.2, 21.4), Vector3(21.5, 12.2, 21.4), 0.12)
	b.pipe(Vector3(-21.7, 11.5, -21.5), Vector3(-21.7, 11.5, 21.5))
	b.boulder(Vector3(-20.6, 0.7, 20.6), 2.2, 1)
	b.boulder(Vector3(-18.4, 0.4, 21.3), 1.1, 2)
	b.boulder(Vector3(-21.3, 0.4, 18.2), 0.9, 3)
	b.boulder(Vector3(20.8, 0.6, 21.0), 1.6, 4)
	b.boulder(Vector3(-21.0, 0.6, -20.6), 1.8, 5)
	b.boulder(Vector3(-8.7, 0.3, 5.6), 0.6, 6)
	b.boulder(Vector3(8.9, 0.35, 7.9), 0.7, 7)
	b.boulder(Vector3(21.2, 0.5, -20.8), 1.3, 8)
