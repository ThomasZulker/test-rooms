extends RoomDef
## Entity test world, far room: where the elevator goes, with the lift back.

func meta() -> Dictionary:
	return {"name": "Far Landing", "area": "salt", "bounds": [AABB(Vector3(189, -1, -11), Vector3(22, 10, 22))],
		"spawn": {"pos": Vector3(200, 0.1, 5), "yaw": 0.0}}

func build(b: RoomBuilder) -> void:
	b.shell(AABB(Vector3(190, 0, -10), Vector3(20, 8, 20)), b.m.floor, b.m.rock, b.m.rock)
	b.light(Vector3(200, 6, 0), Color(0.5, 1.0, 0.7), 1.5, 16)
	b.elevator(Vector3(200, 0, 0), "ea", Vector3(26, 0.2, 18), PI)
