extends RoomDef
## Entity test world: the sunlight trial, laid out as in the first martyr's
## tomb. Light enters by a slit in the west wall; three bronze mirrors carry
## it to the sun seal in the south wall.

const O := Vector3(100, 0, 0)

func meta() -> Dictionary:
	return {"name": "Trial Hall", "area": "gym", "bounds": [AABB(O + Vector3(-6, -1, 22), Vector3(26, 13, 24))],
		"spawn": {"pos": O + Vector3(7, 0.1, 34), "yaw": 0.0}}

func build(b: RoomBuilder) -> void:
	var ss: Material = b.m.sandstone
	b.box(O + Vector3(7, -0.5, 34), Vector3(24, 1, 22), b.m.sand)
	b.box(O + Vector3(7, 10.5, 34), Vector3(24, 1, 22), ss, false)
	b.wall(O + Vector3(7, 5, 23.5), Vector3(24, 10, 1), ss)
	b.wall(O + Vector3(-4.5, 5, 34), Vector3(1, 10, 22), ss, [[O + Vector3(-4.5, 1.6, 39), Vector3(1.2, 0.5, 0.35)]])
	b.wall(O + Vector3(18.5, 5, 34), Vector3(1, 10, 22), ss)
	b.wall(O + Vector3(7, 5, 44.5), Vector3(24, 10, 1), ss, [[O + Vector3(13, 2.1, 44.5), Vector3(4, 4.2, 1.2)]])
	b.spawn("sunbeam", {"pos": O + Vector3(-5.0, 1.6, 39), "dir": Vector3.RIGHT, "color": Color(1.0, 0.82, 0.5)})
	b.light(O + Vector3(7, 8, 32), Color(1.0, 0.72, 0.48), 0.55, 24)
	# Mirrors start turned away; the answer is steps 5 / 1 / 7.
	for mm in [[Vector3(2, 0, 39), 1], [Vector3(2, 0, 29), 6], [Vector3(13, 0, 29), 4]]:
		b.box(O + mm[0] + Vector3(0, 0.15, 0), Vector3(1.1, 0.3, 1.1), ss)
		b.spawn("mirror", {"pos": O + mm[0] + Vector3(0, 0.3, 0), "step": mm[1]})
	b.spawn("seal", {"key": "seal", "pos": O + Vector3(13, 2.1, 44.5)})
