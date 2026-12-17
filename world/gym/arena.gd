extends RoomDef
## Sealed Arena (proving area, north of the Flooded Vault). One idea: the
## doors lock behind you until everything in the room is dead. Two wardens
## hold the floor, two pitmaws wait under it and a dartwing flock roosts
## above. Supply crates in the west corners refill you. The energy tank waits
## in the caged corner; the cage sinks when the room is clear.

const CLEAR := "arena_clear"

func meta() -> Dictionary:
	return {
		"name": "Sealed Arena",
		"area": "gym",
		"bounds": [AABB(Vector3(-37, -1, -24), Vector3(14, 11, 16))],
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(-26.5, 0.1, -10.5), "yaw": 0.0},
		"doors": [
			{"id": "D10", "pos": Vector3(-26.5, 0, -8), "axis": "z", "kind": "beam", "to": "vault"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	b.box(Vector3(-30, -0.5, -16), Vector3(14, 1, 16), m.floor)
	b.box(Vector3(-30, 9.5, -16), Vector3(14, 1, 16), m.rock, false)
	b.wall(Vector3(-36.75, 4.5, -16), Vector3(0.5, 9, 16), m.rock)
	b.wall(Vector3(-23.25, 4.5, -16), Vector3(0.5, 9, 16), m.rock)
	b.wall(Vector3(-30, 4.5, -23.75), Vector3(13, 9, 0.5), m.rock)
	b.wall(Vector3(-30, 4.5, -8.25), Vector3(13, 9, 0.5), m.rock)
	# Cover.
	b.box(Vector3(-32.5, 2, -13), Vector3(1.5, 4, 1.5), m.metal)
	b.box(Vector3(-28, 2, -18.5), Vector3(1.5, 4, 1.5), m.metal)
	# The caged corner: a wing wall, and a gate that sinks when the room is clear.
	b.box(Vector3(-25.75, 2.5, -20.25), Vector3(4.5, 5, 0.5), m.metal)
	b.gate(Vector3(-27.75, 2.5, -22), Vector3(0.5, 5, 3), CLEAR)
	b.pickup("tank", Vector3(-25.5, 1.0, -22), "energy_tank")
	b.spawn("lockdown", {"doors": ["D9", "D10"], "until": "clear", "sets": CLEAR})
	# Guards.
	b.spawn("warden", {"pos": Vector3(-33.5, 0, -21.5), "yaw_deg": 180.0})
	b.spawn("warden", {"pos": Vector3(-25.5, 0, -15), "yaw_deg": 135.0})
	b.spawn("lurker", {"pos": Vector3(-30, 0, -16)})
	b.spawn("lurker", {"pos": Vector3(-30, 0, -22)})
	b.spawn("swarm", {"pos": Vector3(-30, 6, -16), "count": 6})
	# Refills.
	b.crate(Vector3(-35.5, 0, -9.5), "crate", "energy")
	b.crate(Vector3(-34.2, 0, -9.5))
	b.crate(Vector3(-35.5, 0, -22.5), "crate", "missile")
	b.crate(Vector3(-34.2, 0, -22.5), "crate", "energy")
	b.light(Vector3(-30, 7, -16), Color(0.6, 0.8, 1.0), 1.4, 18)
	b.light(Vector3(-25.5, 3, -22), Color(1.0, 0.75, 0.45), 1.2, 6)
	b.light(Vector3(-34, 4, -21), Color(1.0, 0.4, 0.3), 1.0, 10)
