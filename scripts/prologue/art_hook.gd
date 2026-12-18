## Bridge to the art thread's Art2 loader (scripts/art/art2.gd), which is not in
## every checkout. Everything here answers "no art" when that file is absent,
## so the greybox look stays and nothing fails to compile.
const PATH := "res://scripts/art/art2.gd"

static func lib() -> Script:
	return load(PATH) if ResourceLoader.exists(PATH) else null

static func has_prop(n: String) -> bool:
	var a := lib()
	return a != null and a.has_prop(n)

static func has_room(n: String) -> bool:
	var a := lib()
	return a != null and a.has_room(n)

static func load_prop(n: String) -> Node3D:
	return lib().load_prop(n)

const DRESS := "res://scripts/art/art_dress.gd"

## True when the art thread's version of this room is what the player will see
## (it exists, and the art pass is on: tests and greybox tools turn it off).
static func room_art(n: String) -> bool:
	return has_room(n) and ResourceLoader.exists(DRESS) and load(DRESS).enabled

## Level (0 dead .. 1 full) of zone i of an art room's switched light circuit
## (i = -1: every zone). Safe to call before the art is loaded, and when there is none.
static func zone(room_root: Node, i: int, level: float) -> void:
	if ResourceLoader.exists(DRESS):
		load(DRESS).zone(room_root, i, level)
