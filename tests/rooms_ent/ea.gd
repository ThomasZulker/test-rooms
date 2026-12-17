extends RoomDef
## Entity test world, main room: one of everything, spread out over a 60 m
## floor so no station disturbs another. tests/entities.gd walks through it.

func meta() -> Dictionary:
	return {"name": "Entity Yard", "area": "gym", "bounds": [AABB(Vector3(-31, -1, -31), Vector3(62, 16, 62))],
		"spawn": {"pos": Vector3(0, 0.1, 20), "yaw": 0.0},
		"doors": [{"id": "EAB", "pos": Vector3(0, 0, -30), "axis": "z", "kind": "beam", "to": "eb"}]}

func build(b: RoomBuilder) -> void:
	b.shell(AABB(Vector3(-30, 0, -30), Vector3(60, 14, 60)), b.m.floor, b.m.rock, b.m.rock)
	b.light(Vector3(0, 10, 0), Color(0.7, 0.85, 1.0), 1.5, 40)

	# Pickups (z = 24).
	b.pickup("msl", Vector3(-26, 1, 24))
	b.pickup("tank", Vector3(-22, 1, 24), "energy_tank")
	b.spawn("pickup", {"key": "relic", "pos": Vector3(-18, 1, 24), "kind": "relic", "flag": "e_relic"})
	b.pickup("boots", Vector3(-14, 1, 24), "double_jump", false)
	b.pickup("spare", Vector3(-10, 1, 24))

	# Lore (z = 27).
	b.lore("journal_believer_1", Vector3(-4, 0, 27), PI)
	b.lore("icon_log_1", Vector3(0, 0, 27), PI, "terminal")
	b.spawn("lore", {"pos": Vector3(4, 0, 27), "yaw": PI, "scan_name": "TEST PLAQUE", "scan_text": "Words cut for the test.", "size": Vector3(0.9, 0.45, 0.12)})

	# Breakable blocks (z = 10).
	b.breakable("mblock", "missile", Vector3(-26, 1.5, 10), Vector3(3, 3, 1), Color(0.5, 0.55, 0.65))
	b.breakable("bblock", "bomb", Vector3(-18, 0.5, 10), Vector3(1, 1, 1), Color(0.6, 0.5, 0.4))
	b.breakable("fblock", "frost", Vector3(-12, 1, 10), Vector3(2, 2, 1), Color(0.5, 0.8, 0.9), false)
	b.breakable("ablock", "any", Vector3(-6, 1, 10), Vector3(2, 2, 1), Color(0.6, 0.6, 0.6))

	# Crates (z = -4).
	b.crate(Vector3(-24, 0, -4), "crate", "energy")
	b.crate(Vector3(-20, 0, -4), "crate", "missile")
	b.crate(Vector3(-16, 0, -4), "crate", "none")
	b.crate(Vector3(-12, 0, -4), "urn")

	# Platform and its panel.
	b.mover(Vector3(14, 1, 12), Vector3(14, 1, 2), Vector3(3, 0.5, 3), 4.0, "ea:lift")
	b.panel(Vector3(19, 0, 14), 0.0, "ea:lift")
	b.spawn("panel", {"pos": Vector3(22, 0, 14), "power": "ea:conduit", "shoot": "arc"})

	# Flag gates.
	b.gate(Vector3(24, 2.5, -6), Vector3(4, 5, 0.6), "e_gate")
	b.gate(Vector3(16, 2.5, -6), Vector3(4, 5, 0.6), "e_gate2", false)

	# Elevator to the far room, save station.
	b.elevator(Vector3(26, 0, 24), "ec", Vector3(200, 0.2, 0), 0.0, "TEST LIFT")
	b.savepoint(Vector3(10, 0, 24))

	# Hazards.
	b.hazard(Vector3(-24, 1.5, -18), Vector3(6, 3, 6), "heat", 20.0)
	b.hazard(Vector3(-14, 0.25, -18), Vector3(4, 0.5, 4), "lava", 20.0)
	b.hazard(Vector3(-8, 0.5, -24), Vector3(3, 1, 3), "acid")
	b.spawn("hazard", {"pos": Vector3(-16, 1.5, -26), "size": Vector3(4, 3, 4), "kind": "cold", "dps": 10.0, "immune": "varia"})
	b.hazard(Vector3(-5, 2, -14), Vector3(4, 4, 4), "dark")

	# Water: a deep tank and a shallow one with a current and its own look.
	b.water(Vector3(8, 1.5, -18), Vector3(6, 3, 6))
	b.spawn("water", {"pos": Vector3(18, 0.75, -18), "size": Vector3(6, 1.5, 6), "current": Vector3(3, 0, 0),
		"fog_color": Color(0.2, 0.1, 0.05), "fog_density": 0.4})

	# Triggers.
	b.spawn("trigger", {"key": "trig", "pos": Vector3(4, 1.5, 6), "size": Vector3(4, 3, 4), "flag": "e_trig"})
	b.trigger(Vector3(4, 1.5, -2), Vector3(4, 3, 4), "", false).on_enter = func(): State.add_count("e_enters")

	# Grapple point.
	b.grapple(Vector3(0, 10, 6))

	# One enemy, and a lockdown on the door until it is dead.
	b.spawn("res://tests/lib/dummy_target.gd", {"pos": Vector3(6, 1.2, -27)})
	b.spawn("lockdown", {"doors": ["EAB"], "until": "clear", "sets": "e_clear"})
