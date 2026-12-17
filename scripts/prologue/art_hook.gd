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
