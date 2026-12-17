extends TestBase
## Every script of the engine, the world, the shared helpers, the test library
## and the tools loads without a compile error, and the room data is sound
## (RoomDB.validate). Other teams' folders are left to their own tests.

const DIRS := ["res://engine", "res://world", "res://scripts", "res://tests/lib", "res://tools"]
const SKIP := ["res://tools/art2", "res://scripts/art", "res://scripts/prologue"]

## Collects script and engine errors (not warnings) while a script loads.
class ErrLog extends Logger:
	var errors: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file.get_file(), line, code, rationale])

func scan(dir: String, into: Array[String]) -> void:
	if SKIP.has(dir):
		return
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		scan(dir.path_join(sub), into)
	for f in d.get_files():
		var file := f.trim_suffix(".remap")
		if file.get_extension() in ["gd", "gdc"] and not into.has(dir.path_join(file.get_basename() + ".gd")):
			into.append(dir.path_join(file.get_basename() + ".gd"))

## "" if the script at `path` loads and compiles, else what is wrong with it.
func trouble(path: String, log: ErrLog) -> String:
	log.errors.clear()
	var res: Resource = load(path)
	var scr := res as Script
	if scr == null:
		return "did not load" + ("" if log.errors.is_empty() else ": " + log.errors[0])
	if not log.errors.is_empty():
		return log.errors[0]
	if not scr.can_instantiate() and not scr.is_abstract():
		return "did not compile"
	return ""

func run() -> void:
	var files: Array[String] = []
	for dir: String in DIRS:
		scan(dir, files)
	files.sort()
	var per_dir := {}
	var bad: Array[String] = []
	var log := ErrLog.new()
	OS.add_logger(log)
	for path in files:
		var top := path.trim_prefix("res://").get_slice("/", 0)
		per_dir[top] = per_dir.get(top, 0) + 1
		var why := trouble(path, log)
		if why != "":
			bad.append(path)
			check(false, "%s compiles (%s)" % [path, why])
	OS.remove_logger(log)
	check(DIRS.all(func(dir): return per_dir.get(dir.trim_prefix("res://").get_slice("/", 0), 0) > 0), "scripts found in every folder: %s" % str(per_dir))
	check(bad.is_empty(), "all %d scripts load and compile" % files.size())
	check(not files.has("res://scripts/art/art_dress.gd") and files.has("res://engine/game.gd") and files.has("res://tests/lib/test_base.gd") and files.has("res://world/gym/hall.gd"),
		"the art team's and the prologue team's folders are skipped, ours are not")
	# The room data.
	RoomDB.roots.assign(["res://world"])
	RoomDB.rescan()
	var problems := RoomDB.validate()
	for line in problems:
		check(false, "room data: " + line)
	check(problems.is_empty() and RoomDB.rooms.size() > 0, "RoomDB.validate() finds nothing wrong in %d rooms and %d doors" % [RoomDB.rooms.size(), RoomDB.doors.size()])
