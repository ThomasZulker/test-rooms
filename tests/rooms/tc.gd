extends RoomDef

func meta() -> Dictionary:
	return {"name": "Room C", "area": "gym", "kill_y": -5.0, "bounds": [AABB(Vector3(-10, -8, -50), Vector3(20, 17, 20))]}

func build(b: RoomBuilder) -> void:
	b.wall(Vector3(0, 4, -29.5), Vector3(22, 8, 1), b.m.rock)
	b.box(Vector3(0, -0.5, -34), Vector3(20, 1, 8), b.m.floor)        # then a pit
	b.box(Vector3(0, 8.5, -40), Vector3(22, 1, 22), b.m.rock, false)
	b.light(Vector3(0, 6, -40), Color(0.5, 1.0, 0.7), 1.5, 16)
