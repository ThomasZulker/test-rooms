extends RefCounted
## The prologue's rooms (v3, after Tom's playtest of v29; CLAUDE PROPOSAL
## layouts on Tom's canon): a transport ship adrift in orbit with a beacon
## lit, boarded and stripped before the hunter gets there. Each room is its
## own script in
##   scripts/prologue/rooms/<id>.gd     static func build(rb)
## (rb = the engine's RoomBuilder) built with the ship kit
## (scripts/prologue/kit.gd). The engine finds the rooms through the one-line
## files in world/prologue/<id>.gd (scripts/prologue/pro_room.gd), which ask
## this file for the doors, the room info and the builders.
## Conventions: scripts/prologue/README.md.
##
## NAMES (Tom, 2026-12-18): the factions are armies in space and their names
## are loose placeholders, so no room carries a church word any more. The room
## IDS keep their v2 spelling (lv_nave, lv_chapel) because saves, the art
## hooks and the tests key on them: only what the player reads has changed.
## The ship keeps its cathedral ARCHITECTURE (Tom loves it).
##
## Ship plan. SHIP is the origin every ship room builds from. The hangar is at
## the stern, its mouth opening aft (+z). The bow is toward -z. +x = starboard.
##   lv_bay      Hangar Bay: one scan terminal, four hatch locks    z    0 ..  41
##   lv_nave     Cryo Deck: power console, first log                z  -60 ..   0
##   lv_hold     Cargo Hold: first creatures, the charged shot      x  -33 ..  -9
##   lv_crawl    Service Crawlway: ball form, one bomb              forward of the hold
##   lv_breach   Hull Breach: one grapple swing                     port side of the armory
##   lv_chapel   Armory: the missile lesson, the save station       z  -84 .. -60
##   lv_reactor  Reactor: round well, the boss                      z -116 .. -84
##   lv_spine    Service Spine: the way out, on the clock           starboard, back aft to the cryo deck gallery
## The way in:  bay -> cryo -> hold -> crawl -> breach -> armory -> reactor.
## The way out: reactor -> spine -> cryo deck gallery -> bay -> gunship.
## One idea a room, in the order Prime 1's frigate teaches them (reference
## notes, Omega Metroid chapter 1): scan, shoot what lights up, charge, ball,
## bomb, grapple, missile, save, boss, timed escape.
## CUT in v3: the Whitewall rooms (ba_flue, ba_sanctum) and the ritual. They
## are in git history at b83e34b.

const SHIP := Vector3(-400, 0, 0)
const ORBIT := Vector3(-400, 0, 3000)        # the scene outside the ship (pro_orbit): nothing else is near
const SEABED := Vector3(300, -160, -420)     # the wake-up stand-in (pro_wake), on the sea bed of the planet below
const AREA_SHIP := "Transport Palmer"
const AREA_ORBIT := "Orbit"
const AREA_SEA := "Drowned Crown"
const AREA_KEYS := {AREA_SHIP: "palmer", AREA_ORBIT: "palmer", AREA_SEA: "cistern"}   # engine area keys (map, save)

## Doors (world coordinates; meta() hands them to the engine's RoomDB). "lock" = story
## flag that must be set before the door opens. "lock_text" = what the scan
## of the door says while it is locked: one true clause about what holds it
## (Tom's playtest: the hatch's scan said weapon fire opens it. "Not true."). RULES: the thing that sets a
## lock flag is always on side a, where the player comes from, and a flag is
## never cleared again: no door can lock behind you. A fight may hold a door
## shut (door.locked) only while it is running AND the player is inside its
## arena, and must work that out afresh every frame.
const DOORS := [
	{"id": "DL1", "a": "lv_bay", "b": "lv_nave", "pos": Vector3(-400, 0, 0), "axis": "z", "kind": "beam", "lock": "lv_bay_open", "lock_text": "Sealed by four locks."},
	{"id": "DL2", "a": "lv_nave", "b": "lv_hold", "pos": Vector3(-409, 0, -30), "axis": "x", "kind": "beam", "lock": "lv_power", "lock_text": "Sealed. This deck has no power."},
	{"id": "DL3", "a": "lv_hold", "b": "lv_crawl", "pos": Vector3(-421, -6, -48), "axis": "z", "kind": "beam"},
	{"id": "DL4", "a": "lv_crawl", "b": "lv_breach", "pos": Vector3(-424, 0, -62), "axis": "z", "kind": "beam"},
	{"id": "DL5", "a": "lv_breach", "b": "lv_chapel", "pos": Vector3(-408, 0, -74), "axis": "x", "kind": "beam"},
	{"id": "DL6", "a": "lv_chapel", "b": "lv_reactor", "pos": Vector3(-400, 0, -84), "axis": "z", "kind": "beam", "lock": "lv_gun_dead", "lock_text": "Sealed while the deck sentry is active."},
	{"id": "DL7", "a": "lv_reactor", "b": "lv_spine", "pos": Vector3(-385, 0, -100), "axis": "x", "kind": "beam", "lock": "lv_escape"},
	{"id": "DL8", "a": "lv_spine", "b": "lv_nave", "pos": Vector3(-391, 5, -34), "axis": "x", "kind": "beam", "lock": "lv_escape"},
]

## Story flags (game.set_flag / game.flag), who sets them, what they do.
##   lv_bay_open    lv_bay room: all four hatch locks shot off. Opens DL1.
##   lv_power       lv_nave room: DECK POWER scanned. The lights come up. Opens DL2.
##   lv_gun_dead    lv_chapel room: the deck sentry is destroyed (a missile). Opens DL6.
##   lv_boss_dead   lv_reactor boss: the core leech is destroyed.
##   lv_escape      director: the ship is going down (set a moment after lv_boss_dead).
##                  Opens DL7 and DL8. Every ship room builds its alarm state (kit.alarm).
##   prologue_done  director: the hunter has woken on the planet.
## One-off things inside a room (locks, grates, shutters, consoles used) are
## kept in game.taken["<room id>:<key>"] so they stay done when the room is
## rebuilt. The hangar's: "lv_bay:cycle" (HATCH CONTROL scanned), "lv_bay:shown"
## (the director has shown the locks lighting up), "lv_bay:lock0".."lock3".

const IDS := ["lv_bay", "lv_nave", "lv_hold", "lv_crawl", "lv_breach", "lv_chapel", "lv_reactor", "lv_spine", "pro_orbit", "pro_wake"]
## pro_orbit is a set for two scenes (the ship seen from outside: the approach
## at the start, the break-up at the end): the player is parked in it and
## never walks there. pro_wake is a STAND-IN for
## the world design's Spillway Foot (room dc_wake, Drowned Crown): the director
## uses dc_wake instead as soon as a room of that name exists.

## Fixed points other rooms and the director rely on, in each room's LOCAL
## frame (ship rooms: + SHIP). Floor heights are
## the y of these points.
const PT := {
	# lv_bay
	"bay_start": Vector3(0, 0.1, 20.6),          # in front of the gunship's nose, facing the hatch
	"bay_pad": Vector3(0, 0, 26),                # gunship origin (pad centre)
	"bay_board": Vector3(0, 0.1, 31.5),          # foot of the gunship's ramp: reach this in the escape to leave
	# lv_nave (floor y 0; starboard gallery y 5)
	"nave_ward": Vector3(0, 0, -24),             # the dais in the middle: DECK POWER
	"nave_gallery_door": Vector3(7, 5, -34),     # gallery floor inside DL8
	# lv_hold (gantry y 0 at DL2; pit floor y -6)
	"hold_gantry": Vector3(-12, 0, -30),
	"hold_pit": Vector3(-21, -6, -31),           # centre of the pit floor
	# lv_reactor (ring floor y 0; well centre)
	"reactor_centre": Vector3(0, 0, -100),
	"reactor_entry": Vector3(0, 0.1, -87.5),     # just inside DL6
	# lv_spine
	"spine_entry": Vector3(17.5, 0.1, -100),
	# pro_orbit (ORBIT frame): where the player is parked, out of every shot
	"orbit_park": Vector3(0, -900.9, 0),
	# pro_wake (SEABED frame; sand y 0)
	"wake_start": Vector3(0, 0.1, 0),            # where the hunter comes to, facing north (-z)
	"wake_lamp": Vector3(-1.7, 0.62, -3.6),       # the clay lamp's flame
}

static func has(id: String) -> bool:
	return id in IDS

static func origin(id: String) -> Vector3:
	if id == "pro_orbit":
		return ORBIT
	if id == "pro_wake":
		return SEABED
	return SHIP

## A PT point in world coordinates for a room.
static func pt(id: String, key: String) -> Vector3:
	return origin(id) + PT[key]

static func _box(lo: Vector3, hi: Vector3, o := SHIP) -> AABB:
	return AABB(o + lo, hi - lo)

static func info(id: String) -> Dictionary:
	match id:
		"lv_bay": return {"name": "Hangar Bay", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-15, -6, 0), Vector3(15, 16, 41))]}
		"lv_nave": return {"name": "Cryo Deck", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-9, -1, -60), Vector3(9, 17, 0))]}
		"lv_hold": return {"name": "Cargo Hold", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-33, -8, -48), Vector3(-9, 10, -14))]}
		"lv_crawl": return {"name": "Service Crawlway", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-33, -8, -62), Vector3(-9, 6, -48))]}
		"lv_breach": return {"name": "Hull Breach", "area": AREA_SHIP, "kill_y": -9.0, "space": [_box(Vector3(-46, -12, -92), Vector3(-8, 18, -62))]}
		"lv_chapel": return {"name": "Armory", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-8, -1, -84), Vector3(8, 14, -60))]}
		"lv_reactor": return {"name": "Reactor", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-15, -14, -116), Vector3(15, 26, -84))]}
		"lv_spine": return {"name": "Service Spine", "area": AREA_SHIP, "kill_y": -9.0, "space": [_box(Vector3(15, -3, -108), Vector3(26, 13, -84)), _box(Vector3(9, -12, -84), Vector3(22.5, 16, -28))]}
		"pro_orbit": return {"name": "Low Orbit", "area": AREA_ORBIT, "kill_y": -5000.0, "space": [_box(Vector3(-1500, -1500, -1500), Vector3(1500, 1500, 1500), ORBIT)]}
		"pro_wake": return {"name": "Sea Bed", "area": AREA_SEA, "kill_y": SEABED.y - 30.0, "space": [_box(Vector3(-22, -4, -30), Vector3(22, 40, 14), SEABED)]}
	return {}

## Story flags that change how a room is built: the engine rebuilds the room
## when one of them changes (at once if out of view, else when it leaves view).
const VARIANTS := {
	"lv_bay": ["lv_escape"], "lv_nave": ["lv_escape"], "lv_hold": ["lv_escape"], "lv_crawl": ["lv_escape"],
	"lv_breach": ["lv_escape"], "lv_chapel": ["lv_escape"], "lv_reactor": ["lv_escape"], "lv_spine": ["lv_escape"],
	"pro_orbit": [], "pro_wake": [],
}
## Where "start here" puts the player (tests, menus): [PT key, yaw].
const SPAWNS := {
	"lv_bay": ["bay_start", 0.0], "lv_nave": [Vector3(0, 0.1, -3), 0.0], "lv_hold": [Vector3(-11.5, 0.1, -30), PI / 2],
	"lv_crawl": [Vector3(-21, -5.9, -50.4), 0.0], "lv_breach": [Vector3(-24, 0.1, -64.5), 0.0], "lv_chapel": [Vector3(-6, 0.1, -74), -PI / 2],
	"lv_reactor": ["reactor_entry", 0.0], "lv_spine": ["spine_entry", -PI / 2],
	"pro_orbit": ["orbit_park", 0.0], "pro_wake": ["wake_start", 0.0],
}
## The air of each place (engine env presets or overrides; art's ArtEnv wins where it has a preset).
const ENV_SHIP := {"ambient_color": Color(0.3, 0.4, 0.52), "ambient_energy": 0.5, "fog_color": Color(0.05, 0.09, 0.13), "fog_density": 0.018, "sun_energy": 0.3}
## Orbit: hard sunlight, no air. The sea bed: what the water volume does not tint (it tints everything).
const ENV_ORBIT := {"bg_color": Color(0, 0, 0), "ambient_color": Color(0.25, 0.3, 0.42), "ambient_energy": 0.35, "fog_density": 0.0,
	"sun_color": Color(1.0, 0.96, 0.88), "sun_energy": 1.5, "sun_dir": Vector3(0.5, -0.45, -0.75)}
const ENV_SEABED := {"bg_color": Color(0.01, 0.05, 0.07), "ambient_color": Color(0.2, 0.5, 0.55), "ambient_energy": 0.55,
	"fog_color": Color(0.02, 0.12, 0.15), "fog_density": 0.05, "sun_energy": 0.0}
const ENVS := {"pro_orbit": ENV_ORBIT, "pro_wake": ENV_SEABED}

## The room's entry for the engine's RoomDB (see engine/world/room_def.gd).
static func meta(id: String) -> Dictionary:
	var i := info(id)
	if i.is_empty():
		return {}
	var doors := []
	for d: Dictionary in DOORS:
		if d.a == id:
			doors.append({"id": d.id, "pos": d.pos, "axis": d.axis, "kind": d.kind, "to": d.b, "lock": d.get("lock", ""), "lock_text": d.get("lock_text", "")})
	var sp: Array = SPAWNS[id]
	var at: Vector3 = (PT[sp[0]] if sp[0] is String else sp[0]) + origin(id)
	return {
		"name": i.name, "area": AREA_KEYS[i.area], "bounds": i.space, "kill_y": i.kill_y, "doors": doors,
		"spawn": {"pos": at, "yaw": sp[1]}, "env": ENVS.get(id, ENV_SHIP),
		"alarm_flag": "lv_escape" if id.begins_with("lv_") else "", "variants_on": VARIANTS[id],
	}

static func build(rb: RoomBuilder, id: String) -> void:
	load("res://scripts/prologue/rooms/%s.gd" % id).build(rb)
