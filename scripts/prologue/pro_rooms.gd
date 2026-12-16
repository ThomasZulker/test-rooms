extends RefCounted
## The prologue's rooms (CLAUDE PROPOSAL layouts on Tom's canon): the Crusader
## troopship Palmer in orbit, then the furnace sanctum of the Bastion.
## Each room is its own script in scripts/prologue/rooms/<id>.gd with
##   static func build(rb)   rb = the room builder (scripts/rooms3d.gd)
## built with the ship kit (scripts/prologue/kit.gd). scripts/rooms3d.gd asks
## this file for the doors, the room info and the builders.
##
## Ship plan (SHIP is the origin all ship rooms build from; the hangar is at
## the stern with its mouth opening aft, +z; the bow is toward -z; +x is
## starboard):
##   lv_bay      hangar, bay mouth open to space           z   0 ..  40
##   lv_nave     cold-sleep dormitory nave                 z -60 ..   0
##   lv_hold     reliquary hold, port side of the nave          x -41 ..  -9
##   lv_crawl    undercroft crawlway (Morph Ball)          forward of the hold
##   lv_breach   the torn compartment (grapple)            port side of the chapel
##   lv_chapel   sanctuary: where Cade is                  z -84 .. -60
##   lv_reactor  the crossing: round reactor well (boss)   z -116 .. -84
##   lv_spine    starboard service spine (the escape)      starboard side, back aft to the nave gallery

const SHIP := Vector3(-400, 0, 0)
const BASTION := Vector3(300, 0, -300)
const AREA_SHIP := "Troopship Palmer"
const AREA_BASTION := "Whitewall"

## Doors, in the same form as Rooms.DOORS (world coordinates). "lock" = story
## flag that must be set before the door opens. RULE: the thing that sets a
## lock flag is always on side a, where the player comes from, and a flag is
## never cleared again: no door can lock behind you.
const DOORS := [
	{"id": "DL1", "a": "lv_bay", "b": "lv_nave", "pos": Vector3(-400, 0, 0), "axis": "z", "kind": "beam", "lock": "lv_bay_open"},
	{"id": "DL2", "a": "lv_nave", "b": "lv_hold", "pos": Vector3(-409, 0, -30), "axis": "x", "kind": "beam", "lock": "lv_power"},
	{"id": "DL3", "a": "lv_hold", "b": "lv_crawl", "pos": Vector3(-425, -10, -48), "axis": "z", "kind": "beam", "lock": "lv_hold_clear"},
	{"id": "DL4", "a": "lv_crawl", "b": "lv_breach", "pos": Vector3(-424, 0, -62), "axis": "z", "kind": "beam"},
	{"id": "DL5", "a": "lv_breach", "b": "lv_chapel", "pos": Vector3(-408, 0, -74), "axis": "x", "kind": "beam"},
	{"id": "DL6", "a": "lv_chapel", "b": "lv_reactor", "pos": Vector3(-400, 0, -84), "axis": "z", "kind": "beam", "lock": "lv_taken"},
	{"id": "DL7", "a": "lv_reactor", "b": "lv_spine", "pos": Vector3(-385, 0, -100), "axis": "x", "kind": "beam", "lock": "lv_boss_dead"},
	{"id": "DL8", "a": "lv_spine", "b": "lv_nave", "pos": Vector3(-391, 5, -34), "axis": "x", "kind": "beam", "lock": "lv_escape"},
	{"id": "DB1", "a": "ba_flue", "b": "ba_sanctum", "pos": Vector3(300, -30, -322), "axis": "z", "kind": "beam"},
]

const IDS := ["lv_bay", "lv_nave", "lv_hold", "lv_crawl", "lv_breach", "lv_chapel", "lv_reactor", "lv_spine", "ba_flue", "ba_sanctum"]

static func has(id: String) -> bool:
	return id in IDS

static func _box(lo: Vector3, hi: Vector3, origin := SHIP) -> AABB:
	return AABB(origin + lo, hi - lo)

static func info(id: String) -> Dictionary:
	match id:
		"lv_bay": return {"name": "Hangar Narthex", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-15, -6, 0), Vector3(15, 16, 41))]}
		"lv_nave": return {"name": "Sleepers' Nave", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-9, -1, -60), Vector3(9, 17, 0))]}
		"lv_hold": return {"name": "Reliquary Hold", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-41, -11, -48), Vector3(-9, 8, -12))]}
		"lv_crawl": return {"name": "Undercroft", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-36, -11, -62), Vector3(-12, 6, -48))]}
		"lv_breach": return {"name": "The Wound", "area": AREA_SHIP, "kill_y": -9.0, "space": [_box(Vector3(-44, -12, -92), Vector3(-8, 16, -62))]}
		"lv_chapel": return {"name": "Sanctuary", "area": AREA_SHIP, "kill_y": -30.0, "space": [_box(Vector3(-8, -1, -84), Vector3(8, 14, -60))]}
		"lv_reactor": return {"name": "The Crossing", "area": AREA_SHIP, "kill_y": -8.0, "space": [_box(Vector3(-15, -14, -116), Vector3(15, 26, -84))]}
		"lv_spine": return {"name": "Starboard Spine", "area": AREA_SHIP, "kill_y": -12.0, "space": [_box(Vector3(15, -2, -108), Vector3(25, 12, -84)), _box(Vector3(9, -2, -84), Vector3(21, 12, -28))]}
		"ba_flue": return {"name": "The Flue", "area": AREA_BASTION, "kill_y": -60.0, "space": [_box(Vector3(-10, -32, -22), Vector3(10, 14, 0), BASTION)]}
		"ba_sanctum": return {"name": "Furnace Sanctum", "area": AREA_BASTION, "kill_y": -70.0, "space": [_box(Vector3(-22, -46, -64), Vector3(22, 6, -22), BASTION)]}
	return {}

static func build(rb: RefCounted, id: String) -> void:
	load("res://scripts/prologue/rooms/%s.gd" % id).build(rb)
