extends Node
## Autoload "State": everything the world remembers. Story flags and counters,
## one-time things already used up (pickups taken, blocks broken, shields
## blown), scans, the logbook and the map. Save files are this plus the suit.
## Rooms read it when they are built; entities listen for changes.

signal flag_changed(name: String, value: bool)
signal count_changed(name: String, value: int)

var flags := {}        # story flags: name -> true
var counts := {}       # story counters: name -> int (e.g. "kindling")
var taken := {}        # "room:key" -> true: gone for good
var scanned := {}      # scan name -> true
var scan_progress := {}  # scan name -> 0..1 kept between looks (Prime: scan retention)
var logbook := {}      # id -> {cat, title, text}
var visited := {}      # room id -> true
var map_boxes: Array = []   # [center, size, room id] of walls/platforms seen so far
var play_time := 0.0

func reset() -> void:
	flags = {}
	counts = {}
	taken = {}
	scanned = {}
	scan_progress = {}
	logbook = {}
	visited = {}
	map_boxes = []
	play_time = 0.0

# ---- flags
func flag(name: String) -> bool:
	return flags.get(name, false)

func set_flag(name: String, value := true) -> void:
	if flags.get(name, false) == value:
		return
	if value:
		flags[name] = true
	else:
		flags.erase(name)
	Perf.note("flag " + name)
	flag_changed.emit(name, value)
	for n in get_tree().get_nodes_in_group("flag_listeners"):
		n.on_flag(name, value)

# ---- counters
func count(name: String) -> int:
	return int(counts.get(name, 0))

func set_count(name: String, value: int) -> void:
	if count(name) == value:
		return
	counts[name] = value
	Perf.note("count %s=%d" % [name, value])
	count_changed.emit(name, value)
	for n in get_tree().get_nodes_in_group("count_listeners"):
		n.on_count(name, value)

func add_count(name: String, by := 1) -> void:
	set_count(name, count(name) + by)

# ---- one-time things
func is_taken(key: String) -> bool:
	return taken.has(key)

func take(key: String) -> void:
	taken[key] = true

# ---- save data
static func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func _to_v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func to_dict() -> Dictionary:
	var boxes := []
	for b in map_boxes:
		boxes.append([_v(b[0]), _v(b[1]), b[2]])
	return {"flags": flags.duplicate(), "counts": counts.duplicate(), "taken": taken.duplicate(),
		"scanned": scanned.duplicate(), "scan_progress": scan_progress.duplicate(),
		"logbook": logbook.duplicate(true), "visited": visited.duplicate(), "boxes": boxes, "time": play_time}

func from_dict(d: Dictionary) -> void:
	reset()
	flags = d.get("flags", {})
	for k in d.get("counts", {}):
		counts[k] = int(d.counts[k])
	taken = d.get("taken", {})
	scanned = d.get("scanned", {})
	scan_progress = d.get("scan_progress", {})
	logbook = d.get("logbook", {})
	visited = d.get("visited", {})
	play_time = float(d.get("time", 0.0))
	for b in d.get("boxes", []):
		map_boxes.append([_to_v(b[0]), _to_v(b[1]), str(b[2]) if b.size() > 2 else ""])
