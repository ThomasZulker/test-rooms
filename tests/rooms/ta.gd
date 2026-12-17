extends RoomDef
## Test world: three plain rooms in a row along -z, A -> B -> C.

func meta() -> Dictionary:
	return {"name": "Room A", "area": "gym", "bounds": [AABB(Vector3(-10, -1, -10), Vector3(20, 10, 20))],
		"spawn": {"pos": Vector3(0, 0.1, 5), "yaw": 0.0},
		"doors": [{"id": "TAB", "pos": Vector3(0, 0, -10), "axis": "z", "kind": "beam", "to": "tb"}]}

func build(b: RoomBuilder) -> void:
	b.shell(AABB(Vector3(-10, 0, -10), Vector3(20, 8, 20)), b.m.floor, b.m.rock, b.m.rock)
	b.box(Vector3(5, 0.15, 0), Vector3(2, 0.3, 2), b.m.metal)          # low ledge: walked up
	b.box(Vector3(-5, 0.4, 0), Vector3(2, 0.8, 2), b.m.metal)          # too tall to walk up
	b.box(Vector3(0, 0.9, 7), Vector3(4, 0.4, 3), b.m.metal, true, Vector3(13, 0, 0))   # ramp
	b.light(Vector3(0, 6, 0), Color(0.6, 0.8, 1.0), 1.5, 16)
