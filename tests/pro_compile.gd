extends "res://tests/pro_base.gd"
## Every script of the prologue loads without a compile error: the prologue's
## own folder, its one-line room files, its tests and its tools. (The engine's
## tests/compile.gd leaves these folders to this test.) Also: no script still
## names a file that v3 removed.

const DIRS := ["res://scripts/prologue", "res://world/prologue"]
const LOOSE := [["res://tests", "pro_"], ["res://tools", "pro_"]]

class ErrLog extends Logger:
	var errors: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file.get_file(), line, code, rationale])

func _scan(dir: String, into: Array[String], prefix := "") -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	if prefix == "":
		for sub in d.get_directories():
			_scan(dir.path_join(sub), into)
	for f in d.get_files():
		var file := f.trim_suffix(".remap")
		if file.get_extension() in ["gd", "gdc"] and file.begins_with(prefix):
			var path := dir.path_join(file.get_basename() + ".gd")
			if not into.has(path):
				into.append(path)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var files: Array[String] = []
	for dir: String in DIRS:
		_scan(dir, files)
	for l: Array in LOOSE:
		_scan(l[0], files, l[1])
	files.sort()
	var log := ErrLog.new()
	OS.add_logger(log)
	var bad := 0
	for path in files:
		log.errors.clear()
		var scr := load(path) as Script
		var why := ""
		if scr == null:
			why = "did not load" + ("" if log.errors.is_empty() else ": " + log.errors[0])
		elif not log.errors.is_empty():
			why = log.errors[0]
		elif not scr.can_instantiate() and not scr.is_abstract():
			why = "did not compile"
		if why != "":
			bad += 1
			check(false, "%s compiles (%s)" % [path, why])
	OS.remove_logger(log)
	check(files.size() > 30, "found the prologue's scripts (%d)" % files.size())
	check(bad == 0, "all %d prologue scripts load and compile" % files.size())
	RoomDB.roots.assign(["res://world"])
	RoomDB.rescan()
	for id: String in P.IDS:
		check(RoomDB.has(id), "room %s is in the engine's room table" % id)
	for gone: String in ["ba_flue", "ba_sanctum"]:
		check(not RoomDB.has(gone), "room %s is gone" % gone)
	var problems := RoomDB.validate()
	for line in problems:
		check(false, "room data: " + line)
	finish()
