extends RoomDef
## Entity test world, side room behind door EAB: a lockdown that waits on a flag.

func meta() -> Dictionary:
	return {"name": "Hold", "area": "gym", "bounds": [AABB(Vector3(-10, -1, -50), Vector3(20, 10, 20))]}

func build(b: RoomBuilder) -> void:
	b.shell(AABB(Vector3(-10, 0, -50), Vector3(20, 8, 20)), b.m.floor, b.m.rock, b.m.rock)
	b.light(Vector3(0, 6, -40), Color(1.0, 0.7, 0.4), 1.5, 16)
	b.spawn("lockdown", {"key": "hold", "doors": ["EAB"], "until": "e_lift", "sets": "e_lifted"})
