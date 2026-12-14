extends Node
## Headless smoke test: loads each room and drives it with simulated input.
## Run: godot --headless --path . res://tests/smoke.tscn

var frame := 0
var room: Node
var log_lines: Array[String] = []
var steps := []
var which := "3d"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	_load("res://room3d.tscn")
	steps = [
		[10, "press", "move_forward"], [60, "release", "move_forward"],
		[61, "press", "move_right"], [90, "release", "move_right"],
		[91, "press", "fire"], [92, "release", "fire"],
		[100, "press", "fire"], [170, "release", "fire"],
		[171, "press", "lock"], [175, "press", "fire"], [176, "release", "fire"],
		[180, "press", "move_right"], [181, "press", "jump"], [183, "release", "jump"], [220, "release", "move_right"],
		[221, "press", "missile"], [222, "release", "missile"], [230, "release", "lock"],
		[231, "press", "free_aim"], [232, "press", "move_forward"], [260, "release", "move_forward"], [261, "release", "free_aim"],
		[262, "press", "jump"], [264, "release", "jump"],
		[265, "press", "beam_right"], [266, "release", "beam_right"], [267, "press", "map"], [268, "release", "map"], [270, "mapcheck"], [280, "press", "map"], [281, "release", "map"], [290, "press", "beam_down"], [291, "release", "beam_down"], [292, "press", "lock"], [293, "press", "fire"], [294, "release", "fire"], [296, "release", "lock"], [300, "press", "morph"], [301, "release", "morph"],
		[302, "press", "move_forward"], [340, "release", "move_forward"],
		[341, "press", "fire"], [342, "release", "fire"],
		[343, "press", "jump"], [380, "release", "jump"],
		[440, "press", "morph"], [441, "release", "morph"],
		[460, "report3d"], [461, "load2d"],
		[470, "press", "p2_right"], [520, "press", "p2_jump"], [540, "release", "p2_jump"], [560, "release", "p2_right"],
		[600, "press", "p2_fire"], [601, "release", "p2_fire"],
		[602, "press", "p2_up"], [603, "press", "p2_fire"], [604, "release", "p2_fire"], [605, "release", "p2_up"],
		[606, "press", "p2_angle"], [607, "press", "p2_fire"], [608, "release", "p2_fire"], [609, "release", "p2_angle"],
		[610, "press", "p2_missile"], [611, "press", "p2_fire"], [612, "release", "p2_fire"], [613, "release", "p2_missile"],
		[620, "press", "p2_fire"], [690, "release", "p2_fire"],
		[700, "press", "p2_down"], [702, "release", "p2_down"], [710, "press", "p2_down"], [712, "release", "p2_down"],
		[720, "press", "p2_fire"], [721, "release", "p2_fire"],
		[800, "press", "p2_up"], [802, "release", "p2_up"],
		[810, "press", "p2_up"], [812, "release", "p2_up"],
		[820, "report2d"], [821, "load_menu"], [840, "quit"],
	]

func _load(path: String) -> void:
	if room:
		room.queue_free()
	room = load(path).instantiate()
	get_tree().root.add_child.call_deferred(room)

func _physics_process(_d: float) -> void:
	frame += 1
	for s in steps:
		if s[0] != frame:
			continue
		match s[1]:
			"press": Input.action_press(s[2])
			"release": Input.action_release(s[2])
			"report3d":
				var p = room.player
				print("3D: beam=", p.beam, " paused=", get_tree().paused, " map=", room.map_view.visible)
				print("3D: pos=", p.global_position, " missiles=", p.missiles, " morphed=", p.morphed, " on_floor=", p.is_on_floor(), " yaw=", p.yaw)
			"mapcheck": print("MAP open=", room.map_view.visible, " paused=", get_tree().paused)
			"load2d": _load("res://room2d.tscn")
			"report2d":
				var p = room.player
				print("2D: pos=", p.global_position, " missiles=", p.missiles, " pose=", p.pose, " on_floor=", p.is_on_floor())
			"load_menu": _load("res://menu.tscn")
			"quit":
				print("SMOKE TEST DONE")
				get_tree().quit()
