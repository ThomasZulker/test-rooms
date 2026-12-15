extends Node
## Headless check of the first martyr's tomb: door from the hall, sunbeam path,
## mirrors turned by shots, seal opens, walk into the chamber, take the relic.
var room: Node
var frame := 0
var step := 0
var wait_until := 0
var sun: Node3D
var mirrors: Array = []
var seal: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _put(p: Vector3) -> void:
	room.player.global_position = p
	room.player.velocity = Vector3.ZERO

func _path() -> String:
	var s := ""
	for p: Vector3 in sun.points:
		s += str(p.snapped(Vector3(0.1, 0.1, 0.1))) + " "
	return s

func _physics_process(_d: float) -> void:
	frame += 1
	if frame < wait_until:
		return
	step += 1
	var w := 1
	match step:
		1: _put(Vector3(7, 0.2, 19)); room.doors["D6"].hit(1, "pulse"); w = 10
		2: _put(Vector3(7, 0.2, 27)); w = 120
		3:
			print("room=", room.current, " loaded=", room.rooms.keys())
			for c in room.rooms["tomb"].get_children():
				if c.has_method("mirror_normal"): mirrors.append(c)
				if c.has_method("sun_hit"): seal = c
				if c.get("points") != null: sun = c
			print("mirrors=", mirrors.size(), " seal=", seal != null, " sun=", sun != null)
			print("beam at start: ", _path())
		4:
			var need := [5, 1, 7]
			for i in 3:
				while mirrors[i].step != need[i]:
					mirrors[i].hit(1, "pulse")
			w = 150
		5: print("beam solved: ", _path()); print("seal charge=%.2f opened=%s" % [seal.charge, seal.opened]); w = 300
		6:
			print("seal opened=", seal.opened, " slab y=%.2f" % seal.position.y, " taken=", room.taken.keys())
			_put(Vector3(13, 0.2, 42)); w = 5
		7: _put(Vector3(12, 1.3, 55.3)); w = 60
		8: print("in chamber: room=", room.current, " taken=", room.taken.keys(), " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))); print("TOMB TEST DONE"); get_tree().quit()
	wait_until = frame + w
