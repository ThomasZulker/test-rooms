extends Node
## Cutscene + powers: plays a short scripted scene, then takes powers away.
var room: Node
var cs: Cutscene
var frame := 0
var done := false
var called := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _physics_process(_d: float) -> void:
	frame += 1
	if frame == 10:
		cs = Cutscene.new()
		cs.player = room.player
		add_child(cs)
		cs.finished.connect(func(): done = true)
		var p: Vector3 = room.player.global_position
		cs.play([{"cam": [p + Vector3(4, 3, 4), p]}, {"say": "Test line.", "who": "VOICE", "t": 0.5},
			{"move": [p + Vector3(-4, 2, 4), p], "t": 0.5}, {"call": func(): called = true}, {"wait": 0.2}])
	if frame == 20:
		print("during: cutscene=", room.player.cutscene, " cam current=", cs.cam.current)
	if done and frame < 1000:
		print("after: cutscene=", room.player.cutscene, " player cam current=", room.player.cam.current, " called=", called)
		for p in ["arc", "frost", "ember", "charge", "bomb", "boost"]:
			room.player.set_power(p, false)
		room.player.beam = 0
		print("powers: ", room.player.powers)
		print("CUTSCENE TEST DONE")
		get_tree().quit()
		frame = 1000
	if frame > 900 and frame < 1000:
		print("TIMEOUT"); get_tree().quit()
