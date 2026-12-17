extends RoomDef
## Furnace Walk (proving area, west of the Flooded Vault). One idea: ground
## and air that hurt. A straight corridor, south to north:
##   1. a stretch of superheated air (drains energy unless the suit has thermal plating);
##   2. a pit of molten rock that no suit stops, 9 m across: ride the platform
##      that shuttles over it, or swing across on the grapple point above;
##   3. the far landing: the Deep Suit, and the door to the Sealed Arena.

const HEAT_DPS := 10.0
const LAVA_DPS := 20.0

static var _line: Material

func meta() -> Dictionary:
	return {
		"name": "Furnace Walk",
		"area": "gym",
		"bounds": [AABB(Vector3(-44, -3, -20), Vector3(7, 13, 29.5))],
		"kill_y": -20.0,
		"env": "heat",
		"spawn": {"pos": Vector3(-40.5, 0.1, 6), "yaw": 0.0},
		"doors": [
			{"id": "D9", "pos": Vector3(-37, 0, -15), "axis": "x", "kind": "beam", "to": "arena"},
		],
	}

func build(b: RoomBuilder) -> void:
	var m := b.m
	if _line == null:
		_line = Util.mat(Color(1.0, 0.5, 0.15), 1.5, false)
		_line.resource_name = "heat_line"
	b.box(Vector3(-40.5, -1, 2.75), Vector3(7, 2, 13.5), m.floor)          # south floor
	b.box(Vector3(-40.5, -1, -16.5), Vector3(7, 2, 7), m.floor)            # far landing
	b.box(Vector3(-40.5, -2, -8.5), Vector3(7, 1, 9), m.dark)              # pit floor, 1.5 m down
	b.box(Vector3(-40.5, 9.5, -5.25), Vector3(7, 1, 29.5), m.rock, false)
	b.wall(Vector3(-43.75, 3.25, -5.25), Vector3(0.5, 11.5, 29.5), m.rock)
	b.wall(Vector3(-37.25, 3.25, -5.25), Vector3(0.5, 11.5, 29.5), m.rock)
	b.wall(Vector3(-40.5, 3.25, -19.75), Vector3(6, 11.5, 0.5), m.rock)
	b.wall(Vector3(-40.5, 3.25, 9.25), Vector3(6, 11.5, 0.5), m.rock)
	# 1. Superheated air, marked by a lit line on the floor at each end.
	b.hazard(Vector3(-40.5, 3, -0.75), Vector3(6, 6, 6.5), "heat", HEAT_DPS)
	b.trim(Vector3(-40.5, 0.03, 2.5), Vector3(6, 0.06, 0.12), _line)
	b.trim(Vector3(-40.5, 0.03, -3.95), Vector3(6, 0.06, 0.12), _line)
	# 2. Molten rock: the platform, and the grapple point over the middle.
	b.hazard(Vector3(-40.5, -1, -8.5), Vector3(6, 1, 9), "lava", LAVA_DPS)
	b.mover(Vector3(-40.5, -0.25, -5.5), Vector3(-40.5, -0.25, -11.5), Vector3(3, 0.5, 3), 7.0)
	b.grapple(Vector3(-40.5, 7.5, -8.5))
	# 3. The far landing.
	b.trim(Vector3(-40.5, 0.03, -13.05), Vector3(6, 0.06, 0.1), m.edge)
	b.pickup("deep_suit", Vector3(-40.5, 1.0, -18.3), "deep")
	b.light(Vector3(-40.5, 5, 6), Color(1.0, 0.7, 0.45), 1.2, 12)
	b.light(Vector3(-40.5, 4, -0.75), Color(1.0, 0.45, 0.15), 1.4, 10)
	b.light(Vector3(-40.5, 2, -8.5), Color(1.0, 0.3, 0.1), 1.8, 12)
	b.light(Vector3(-40.5, 5, -16.5), Color(1.0, 0.75, 0.5), 1.2, 12)
