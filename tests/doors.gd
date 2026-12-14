extends Node
## Headless tour of the room loop: opens each door, moves the player through,
## and checks that rooms load and unload (only 1-2 rooms loaded at once).
var room: Node
var frame := 0
var step := 0
var wait_until := 0
var mover_x0 := 0.0
var mv: Node3D
var mv_x0 := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _put(p: Vector3) -> void:
	room.player.global_position = p
	room.player.velocity = Vector3.ZERO

func _state(label: String) -> void:
	var pl = room.player
	print("%-28s room=%-8s loaded=%s doors=%s on_floor=%s pos=%s nodes=%d" % [label, room.current, str(room.rooms.keys()), str(room.doors.keys()), pl.is_on_floor(), str(pl.global_position.snapped(Vector3(0.1, 0.1, 0.1))), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])

func _open(id: String, kind := "pulse") -> void:
	room.doors[id].hit(1, kind)

func _physics_process(_d: float) -> void:
	frame += 1
	if frame < wait_until:
		return
	step += 1
	var w := 1
	match step:
		1: _state("start")
		2: _open("D1"); _state("D1 shot")
		3: _put(Vector3(-40, 0.2, 12)); w = 200
		4: _state("in passage, D1 shut")
		5: _put(Vector3(-47, 0.2, -16)); _open("D2"); _put(Vector3(-47, 0.2, -26)); w = 200
		6: _state("in shaft")
		7: _put(Vector3(-43, 21.2, -28)); w = 30
		8: _state("shaft exit ledge"); _open("D3"); _put(Vector3(-38, 21.2, -30)); w = 200
		9: _state("in chasm")
		10: _put(Vector3(-5, 16, -30)); w = 90
		11: _state("fell in pit -> respawn")
		12:
			for c in room.rooms["chasm"].get_children():
				if c is AnimatableBody3D and c.a.y == c.b.y:
					mv = c
			mv.set_powered(true)   # normally switched on by scanning the panel
			_put(mv.global_position + Vector3(0, 0.7, 0)); w = 3
		13: mover_x0 = room.player.global_position.x; mv_x0 = mv.global_position.x; w = 120
		14: print("riding mover: player moved %.2f m, platform moved %.2f m, on_floor=%s" % [room.player.global_position.x - mover_x0, mv.global_position.x - mv_x0, room.player.is_on_floor()])
		15: _put(Vector3(27, 21.2, -30)); _open("D4"); _put(Vector3(38, 21.2, -32)); w = 200
		16: _state("in descent")
		17: _put(Vector3(38, 0.2, 15)); w = 30
		18: _state("past bomb tunnel"); _put(Vector3(26, 0.2, 16)); _open("D5"); w = 5
		19: print("D5 after beam shot: open=", room.doors["D5"].is_open); _open("D5", "missile"); w = 5
		20: print("D5 after missile: open=", room.doors["D5"].is_open); _put(Vector3(15, 0.2, 16)); w = 200
		21: _state("back in hall")
		22: print("map boxes: ", room.boxes.size(), "  taken: ", room.taken.keys()); print("DOORS TEST DONE"); get_tree().quit()
	wait_until = frame + w
