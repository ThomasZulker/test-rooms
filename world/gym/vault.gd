extends RoomDef
## Flooded Vault (proving area, behind the Landing Hall's west door).
## One idea: water. A dry rim runs along the east and south walls and links
## the three doors. The pool is 5 m deep: a still basin under the rim, and
## along the west wall a channel with a strong current running south.
##   - Without the Deep Suit you walk slowly, jump low and the channel sweeps
##     you to its south end, where the steps out begin (each step is one
##     under-water jump high).
##   - The missile expansion sits on a ledge at the head of the channel: a
##     short hop with the Deep Suit, a full jump against the current without.
##   - The Deep Suit itself is at the far end of the Furnace Walk next door.

const SURFACE := -0.5       # water level
const DEEP := -5.0          # pool floor
const CURRENT := Vector3(0, 0, 14)   # m/s^2: more than a wading walk can hold against

func meta() -> Dictionary:
	return {
		"name": "Flooded Vault",
		"area": "gym",
		"bounds": [AABB(Vector3(-37, -7, -8), Vector3(14, 15, 17.5))],
		"kill_y": -20.0,
		"env": "cold",
		"spawn": {"pos": Vector3(-26, 0.1, -3), "yaw": PI / 2},
		"doors": [
			{"id": "D8", "pos": Vector3(-37, 0, 6), "axis": "x", "kind": "beam", "to": "furnace"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	# Shell: pool floor, ceiling, four walls from the pool floor up.
	b.box(Vector3(-30, -5.5, 0.75), Vector3(14, 1, 17.5), m.floor)
	b.box(Vector3(-30, 7.5, 0.75), Vector3(14, 1, 17.5), m.rock, false)
	b.wall(Vector3(-23.25, 1, 0.75), Vector3(0.5, 12, 17.5), m.rock)
	b.wall(Vector3(-36.75, 1, 0.75), Vector3(0.5, 12, 17.5), m.rock)
	b.wall(Vector3(-30, 1, -7.75), Vector3(13, 12, 0.5), m.rock)
	b.wall(Vector3(-30, 1, 9.25), Vector3(13, 12, 0.5), m.rock)
	# The dry rim: east side (hall door, arena door) and south side (furnace door).
	b.box(Vector3(-26.25, -2.5, 0.75), Vector3(5.5, 5, 16.5), m.metal)
	b.box(Vector3(-32.75, -2.5, 6), Vector3(7.5, 5, 6), m.metal)
	b.trim(Vector3(-29.05, 0.03, -2.25), Vector3(0.1, 0.06, 10.5), m.edge)
	b.trim(Vector3(-32.75, 0.03, 3.05), Vector3(7.5, 0.06, 0.1), m.edge)
	# The way out: three steps up the south side of the basin, 1.25 m each.
	b.box(Vector3(-32.75, -4.375, 2), Vector3(1.5, 1.25, 2), m.metal)
	b.box(Vector3(-31.25, -3.75, 2), Vector3(1.5, 2.5, 2), m.metal)
	b.box(Vector3(-29.75, -3.125, 2), Vector3(1.5, 3.75, 2), m.metal)
	# The ledge at the head of the channel, against the far wall, 1.8 m above the pool floor.
	b.box(Vector3(-35.75, -4.1, -6.25), Vector3(1.5, 1.8, 2.5), m.metal)
	b.pickup("ledge", Vector3(-35.8, -2.5, -6.6))
	# A lit line on the pool floor between basin and channel, so the channel reads from above.
	b.trim(Vector3(-33.5, -4.97, -2.25), Vector3(0.12, 0.06, 10.5), m.edge)
	# Water: the still basin, and the channel with its current.
	b.water(Vector3(-31.25, (SURFACE + DEEP) / 2.0, -2.25), Vector3(4.5, SURFACE - DEEP, 10.5))
	b.water(Vector3(-35, (SURFACE + DEEP) / 2.0, -2.25), Vector3(3, SURFACE - DEEP, 10.5), CURRENT)
	b.light(Vector3(-26, 5, -3), Color(0.5, 0.8, 1.0), 1.3, 14)
	b.light(Vector3(-32, 5, 6), Color(0.4, 0.6, 1.0), 1.1, 12)
	b.light(Vector3(-33, -3, -3), Color(0.2, 0.8, 0.9), 1.4, 9)
	b.light(Vector3(-35, -1.8, -6.6), Color(0.3, 1.0, 0.6), 0.8, 5)
