class_name TestBase
extends Node
## Base of the headless tests: run() does the work with awaits, check() counts.
## Run one:   godot --headless res://tests/<name>.tscn
## Run all:   tools/run_tests.sh
## The process exit code is 0 only when every check passed.

const UiKit := preload("res://engine/ui/ui_kit.gd")

var game: Game
var passed := 0
var failed := 0
var test_name := "TEST"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	ArtDress.enabled = false
	# Never touch the player's own files: the save, the tuning and the options
	# all go to test files, and each test starts from the defaults.
	SaveGame.path = "user://test_save.json"
	T.file = "user://test_tweaks.cfg"
	Controls.settings_file = "user://test_settings.cfg"
	for f: String in [T.file, Controls.settings_file]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Controls.load_settings()
	UiKit.reload_settings()
	test_name = get_script().resource_path.get_file().get_basename().to_upper()
	await get_tree().process_frame
	await run()
	release_all()
	print("%s TEST DONE: %d passed, %d failed" % [test_name, passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func run() -> void:
	pass

func check(ok: bool, what: String) -> bool:
	if ok:
		passed += 1
		print("  ok    ", what)
	else:
		failed += 1
		print("  FAIL  ", what)
	return ok

func near(a: float, b: float, tol: float, what: String) -> bool:
	return check(absf(a - b) <= tol, "%s (%.3f, want %.3f +/- %.3f)" % [what, a, b, tol])

func note(what: String) -> void:
	print("  ..    ", what)

## Start a game. boot as for Game.boot; rooms_root replaces the room folders
## (tests use their own little worlds so content changes cannot break them).
func start(boot := {}, rooms_root := "") -> Game:
	if game:
		game.queue_free()
		await frames(2)
	RoomDB.roots.assign([rooms_root] if rooms_root != "" else ["res://world"])
	RoomDB.rescan()
	Game.boot = boot
	game = load("res://game.tscn").instantiate()
	add_child(game)
	await frames(3)
	return game

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func seconds(s: float) -> void:
	await frames(int(ceil(s * Engine.physics_ticks_per_second)))

## Wait until fn() is true (true) or max_frames pass (false).
func until(fn: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		if fn.call():
			return true
		await get_tree().physics_frame
	return fn.call()

func press(action: String, strength := 1.0) -> void:
	Input.action_press(action, strength)

func release(action: String) -> void:
	Input.action_release(action)

func tap(action: String, hold_frames := 2) -> void:
	Input.action_press(action)
	await frames(hold_frames)
	Input.action_release(action)
	await frames(1)

func release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "fire", "jump", "morph", "missile", "lock",
			"free_aim", "visor_scan", "visor_combat", "menu", "map", "beam_up", "beam_right", "beam_down", "beam_left"]:
		Input.action_release(a)

func put(p: Vector3, yaw := INF) -> void:
	game.player.global_position = p
	game.player.velocity = Vector3.ZERO
	if yaw != INF:
		game.player.yaw = yaw
		game.player.pitch = 0.0
