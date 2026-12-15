class_name Cutscene
extends Node
## In-engine cutscenes: letterbox bars, subtitles, a scripted camera.
## Steps (dictionaries), run in order:
##   {"cam": [pos, look_at]}                 cut the camera there
##   {"move": [pos, look_at], "t": secs}     glide the camera there
##   {"say": "text", "who": "NAME", "t": secs}  subtitle (waits t)
##   {"wait": secs}
##   {"call": Callable}                      run code (spawn, animate, ...)
## The player gets no input while it runs; the player's camera returns after.
## Hold JUMP (B) to skip.

signal finished
var player: Node
var cam: Camera3D
var _ui: Control
var _layer: CanvasLayer
var _who := ""
var _line := ""
var _bars := 0.0
var _skip_t := 0.0
var _skipped := false
var running := false

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.05
	add_child(cam)
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	_layer.add_child(_ui)

func play(steps: Array) -> void:
	running = true
	_skipped = false
	player.cutscene = true
	if player.hud:
		player.hud.visible = false
	cam.global_transform = player.cam.global_transform
	cam.make_current()
	create_tween().tween_property(self, "_bars", 1.0, 0.4)
	for s: Dictionary in steps:
		if _skipped:
			if s.has("call"):
				s.call.call()     # keep the world state right when skipping
			continue
		if s.has("cam"):
			cam.global_position = s.cam[0]
			cam.look_at(s.cam[1], Vector3.UP)
		if s.has("move"):
			var to := Transform3D(Basis(), s.move[0]).looking_at(s.move[1], Vector3.UP)
			var tw := create_tween()
			tw.tween_property(cam, "global_transform", to, s.get("t", 2.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			if not s.has("say"):
				await _wait(s.get("t", 2.0))
		if s.has("call"):
			s.call.call()
		if s.has("say"):
			_who = s.get("who", "")
			_line = s.say
			await _wait(s.get("t", 3.0))
			_line = ""
		if s.has("wait"):
			await _wait(s.wait)
	_line = ""
	var tw2 := create_tween()
	tw2.tween_property(self, "_bars", 0.0, 0.4)
	player.cam.make_current()
	player.cutscene = false
	if player.hud:
		player.hud.visible = true
	running = false
	finished.emit()

func _wait(t: float) -> void:
	var left := t
	while left > 0.0 and not _skipped:
		await get_tree().process_frame
		left -= get_process_delta_time()

func _process(delta: float) -> void:
	if running and Input.is_action_pressed("jump"):
		_skip_t += delta
		if _skip_t > 0.8:
			_skipped = true
	else:
		_skip_t = 0.0
	_ui.queue_redraw()

func _draw_ui() -> void:
	var sz := _ui.get_viewport_rect().size
	var bh := sz.y * 0.11 * _bars
	if bh <= 0.5:
		return
	_ui.draw_rect(Rect2(0, 0, sz.x, bh), Color.BLACK)
	_ui.draw_rect(Rect2(0, sz.y - bh, sz.x, bh), Color.BLACK)
	var font := ThemeDB.fallback_font
	var fs := int(sz.y * 0.032)
	if _line != "":
		var y := sz.y - bh * 0.55
		if _who != "":
			_ui.draw_string(font, Vector2(sz.x * 0.1, y - fs * 1.1), _who, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.8), Color(1.0, 0.6, 0.3))
		_ui.draw_multiline_string(font, Vector2(sz.x * 0.1, y), _line, HORIZONTAL_ALIGNMENT_LEFT, sz.x * 0.8, fs, 2, Color(0.95, 0.93, 0.88))
	if _skip_t > 0.0:
		_ui.draw_string(font, Vector2(sz.x * 0.82, bh * 0.6), "SKIP", HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.7), Color(1, 1, 1, minf(1.0, _skip_t / 0.8)))
