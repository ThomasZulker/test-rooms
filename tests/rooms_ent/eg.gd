extends RoomDef
## Entity test world: a swing from a high walkway down to a low deck, the
## shape of the prologue's two swings. Looking -z: a walkway 4.6 m up that
## ends at z 10, a pit 9.3 m across, a deck at 0 from z 0.7 on (long, to measure the throw). The grapple
## point hangs 6.5 m beyond the walkway's end, 3.0 m above eye height there.

const O := Vector3(300, 0, 0)

func meta() -> Dictionary:
	return {"name": "Swing Yard", "area": "gym", "bounds": [AABB(O + Vector3(-6, -8, -32), Vector3(12, 24, 54))],
		"kill_y": -30.0,
		"spawn": {"pos": O + Vector3(0, 4.7, 18), "yaw": 0.0}}

func build(b: RoomBuilder) -> void:
	b.box(O + Vector3(0, 4.4, 15), Vector3(4, 0.4, 10), b.m.metal)        # walkway, top 4.6, z 10..20
	b.box(O + Vector3(0, -0.5, -14.65), Vector3(10, 1, 30.7), b.m.floor)  # deck, top 0, z 0.7..-30
	b.box(O + Vector3(0, -6.5, -5), Vector3(10, 1, 54), b.m.dark)          # pit floor, 6 m under the deck
	b.grapple(O + Vector3(0, 4.6 + T.eye + 3.0, 3.5))
	b.light(O + Vector3(0, 9, 6), Color(0.7, 0.8, 1.0), 1.4, 22)
