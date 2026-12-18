extends RoomDef

func meta() -> Dictionary:
	return {"name": "Room B", "area": "gym", "bounds": [AABB(Vector3(-10, -1, -30), Vector3(20, 10, 20))],
		"env": "warm", "variants_on": ["t_variant"],
		"doors": [{"id": "TBC", "pos": Vector3(0, 0, -30), "axis": "z", "kind": "missile", "to": "tc"}]}

func build(b: RoomBuilder) -> void:
	b.shell(AABB(Vector3(-10, 0, -30), Vector3(20, 8, 20)), b.m.floor, b.m.rock, b.m.rock)
	if b.flag("t_variant"):
		b.box(Vector3(0, 1, -20), Vector3(2, 2, 2), b.m.metal)
	b.light(Vector3(0, 6, -20), Color(1.0, 0.7, 0.4), 1.5, 16)
