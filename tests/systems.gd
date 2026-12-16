extends Node
## Shared systems: lore scan -> logbook, travel by elevator to another area,
## flag gate opening, save + Continue, pause menu + logbook.
var room: Node
var frame := 0
var step := 0
var wait_until := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	if FileAccess.file_exists(SaveGame.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.PATH))
	room = load("res://room3d.tscn").instantiate()
	add_child(room)

func _find(id: String, method: String) -> Node:
	for c in room.rooms[id].get_children():
		if c.has_method(method) or c.get(method) != null:
			return c
	return null

func _physics_process(_d: float) -> void:
	frame += 1
	if frame > 3000:
		print("TIMEOUT"); get_tree().quit()
	if frame < wait_until:
		return
	step += 1
	var w := 1
	match step:
		1: w = 20
		2:
			var stone: Node = null
			for c in room.rooms["hall"].get_children():
				if c.get("lore_id") == "journal_believer_1": stone = c
			room.scan_complete(stone)
			room.scan_open = false; room.hud.hide_scan(); get_tree().paused = false
			print("logbook after scan: ", room.logbook.keys())
		3:
			room.pause_view.open(); room.pause_view.page = "book"; room.pause_view._build()
			print("pause logbook rows: ", room.pause_view._rows.map(func(r): return r[0]))
			room.close_pause()
			room.travel("lift_b", Vector3(0, 0.2, 496), PI); w = 150
		4:
			var gate := _find("lift_b", "on_flag")
			print("in area B: room=", room.current, " loaded=", room.rooms.keys(), " gate closed=", gate.is_closed())
			room.set_flag("relic_1"); w = 10
		5:
			var gate := _find("lift_b", "on_flag")
			print("after flag: gate closed=", gate.is_closed(), " flags=", room.flags)
			room.player.global_position = Vector3(6, 0.2, 506); w = 30   # walk into the save station
		6:
			print("save exists=", SaveGame.exists(), " energy=", room.player.energy)
			room.queue_free()
			load("res://scripts/room3d.gd").load_save = true
			room = load("res://room3d.tscn").instantiate()
			add_child(room); w = 30
		7:
			var gate := _find("lift_b", "on_flag")
			print("continued: room=", room.current, " pos=", room.player.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " logbook=", room.logbook.keys(), " flags=", room.flags, " gate closed=", gate.is_closed())
			var el := _find("lift_b", "dest_room")
			room.player.global_position = el.global_position + Vector3(0, 0.2, 0); w = 200
		8:
			print("elevator back: room=", room.current, " loaded=", room.rooms.keys())
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.PATH))   # leave no test save behind
			print("SYSTEMS TEST DONE"); get_tree().quit()
	wait_until = frame + w
