extends Node
## Sets up every input action in code so keyboard, mouse and gamepad all work
## without editing the Input Map by hand. Gamepad buttons follow the GameCube
## layout by position: GC A (big) = bottom face, GC B = left face,
## GC X = right face, GC Y = top face, L/R = triggers.

const DEADZONE := 0.25

var using_pad := false      # true after the last input came from a gamepad
var classic_3d := true      # Prime-style: stick turns. false = dual-stick
var touch_active := false   # set when the screen is touched
var invert_y := true        # free look (RT + stick): pull down to look up, like Prime

const SETTINGS := "user://settings.cfg"
var settings_file := SETTINGS   # the player's options (also UiKit's); tests point this elsewhere (TestBase)

func set_invert_y(on: bool) -> void:
	invert_y = on
	var cfg := ConfigFile.new()
	cfg.load(settings_file)
	cfg.set_value("controls", "invert_y", on)
	cfg.save(settings_file)

## Read the options from settings_file (the defaults when it is not there).
func load_settings() -> void:
	invert_y = true
	var cfg := ConfigFile.new()
	if cfg.load(settings_file) == OK:
		invert_y = cfg.get_value("controls", "invert_y", true)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	# --- 3D (Prime-style) ---
	_add("move_forward", [], [[JOY_AXIS_LEFT_Y, -1.0]], [], [KEY_W, KEY_UP])
	_add("move_back", [], [[JOY_AXIS_LEFT_Y, 1.0]], [], [KEY_S, KEY_DOWN])
	_add("move_left", [], [[JOY_AXIS_LEFT_X, -1.0]], [], [KEY_A, KEY_LEFT])
	_add("move_right", [], [[JOY_AXIS_LEFT_X, 1.0]], [], [KEY_D, KEY_RIGHT])
	# Camera look is mouse / touch only; the right stick selects beams (like the GameCube C-stick).
	_add("look_up", [], [], [], [])
	_add("look_down", [], [], [], [])
	_add("look_left", [], [], [], [])
	_add("look_right", [], [], [], [])
	# Face buttons by their printed labels on an Xbox-style pad (the Flip 2):
	# A (bottom) fire, B (right) jump, X (left) missile, Y (top) Morph Ball.
	_add("fire", [JOY_BUTTON_A], [], [MOUSE_BUTTON_LEFT], [KEY_J])
	_add("jump", [JOY_BUTTON_B], [], [], [KEY_SPACE])
	_add("morph", [JOY_BUTTON_Y], [], [], [KEY_C, KEY_CTRL])
	_add("missile", [JOY_BUTTON_X], [], [MOUSE_BUTTON_MIDDLE], [KEY_Q, KEY_E])
	_add("map", [JOY_BUTTON_RIGHT_SHOULDER], [], [], [KEY_M, KEY_TAB])
	_add("beam_up", [], [[JOY_AXIS_RIGHT_Y, -1.0]], [], [KEY_1])
	_add("beam_right", [], [[JOY_AXIS_RIGHT_X, 1.0]], [], [KEY_2])
	_add("beam_down", [], [[JOY_AXIS_RIGHT_Y, 1.0]], [], [KEY_3])
	_add("beam_left", [], [[JOY_AXIS_RIGHT_X, -1.0]], [], [KEY_4])
	for b in ["beam_up", "beam_right", "beam_down", "beam_left"]:
		InputMap.action_set_deadzone(b, 0.6)
	_add("lock", [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]], [MOUSE_BUTTON_RIGHT], [KEY_SHIFT])
	_add("free_aim", [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [], [KEY_F])
	_add("visor_scan", [JOY_BUTTON_DPAD_LEFT], [], [], [KEY_V])
	_add("visor_combat", [JOY_BUTTON_DPAD_UP], [], [], [KEY_B])
	# --- 2D (Fusion / Zero Mission style) ---
	_add("p2_left", [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]], [], [KEY_A, KEY_LEFT])
	_add("p2_right", [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]], [], [KEY_D, KEY_RIGHT])
	_add("p2_up", [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]], [], [KEY_W, KEY_UP])
	_add("p2_down", [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]], [], [KEY_S, KEY_DOWN])
	_add("p2_jump", [JOY_BUTTON_A], [], [], [KEY_SPACE, KEY_K])
	_add("p2_fire", [JOY_BUTTON_X], [], [MOUSE_BUTTON_LEFT], [KEY_J])
	_add("p2_angle", [JOY_BUTTON_LEFT_SHOULDER], [[JOY_AXIS_TRIGGER_LEFT, 1.0]], [], [KEY_SHIFT, KEY_L])
	_add("p2_missile", [JOY_BUTTON_RIGHT_SHOULDER], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [], [KEY_Q, KEY_E])
	# --- shared ---
	_add("menu", [JOY_BUTTON_START], [], [], [KEY_ESCAPE])
	_add("ui_accept", [JOY_BUTTON_A], [], [], [])
	_add("ui_up", [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]], [], [])
	_add("ui_down", [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]], [], [])
	# Startup report in the log, to check the GPU and controller on a new device.
	get_tree().create_timer(2.0).timeout.connect(func():
		print("[TestRooms] GPU: ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_vendor(), " | API ", RenderingServer.get_video_adapter_api_version())
		print("[TestRooms] Joypads: ", Input.get_connected_joypads().map(func(i): return Input.get_joy_name(i) + " (" + Input.get_joy_guid(i) + ")")))

func _add(action: String, buttons: Array, axes: Array, mouse: Array, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.device = -1
		_put(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		e.device = -1
		_put(action, e)
	for m in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = m
		_put(action, e)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		_put(action, e)

func _put(action: String, e: InputEvent) -> void:
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		using_pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventMouseMotion and event.relative.length() > 2.0:
		using_pad = false
	elif event is InputEventScreenTouch:
		if not touch_active:
			_strip_mouse()
		touch_active = true
		using_pad = false
	if event is InputEventJoypadButton and event.pressed and OS.is_stdout_verbose() == false:
		print("[TestRooms] pad button ", event.button_index, " device ", event.device)

func pad_name() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "No controller detected (press any button on it)"
	return "Controller: " + Input.get_joy_name(pads[0])

## On touch screens, taps are also reported as mouse clicks; remove mouse bindings
## so a tap on a touch button does not also fire the beam.
func _strip_mouse() -> void:
	for a in InputMap.get_actions():
		for e in InputMap.action_get_events(a):
			if e is InputEventMouseButton:
				InputMap.action_erase_event(a, e)
