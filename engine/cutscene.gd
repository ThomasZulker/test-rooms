class_name Cutscene
extends Node
## In-engine cutscenes: letterbox bars, subtitles, a scripted camera.
##
##   var cs := Cutscene.new()
##   add_child(cs)                      # anywhere under the game
##   await cs.play([ ...steps... ])     # or connect to cs.finished
## or, in one line, a node that frees itself:  await Cutscene.run([ ... ])
##
## Steps (dictionaries), run in order:
##   {"cam": [pos, look_at]}                    cut the camera there
##   {"move": [pos, look_at], "t": secs}        glide the camera there
##   {"say": "text", "who": "NAME", "t": secs}  subtitle (waits t)
##   {"wait": secs}
##   {"call": Callable}                         run code (spawn, animate, ...)
## One step may carry several keys: "move" with "say" glides while the line
## shows. The player gets no input while it runs (player.cutscene) and the HUD
## is hidden; both come back after. Hold JUMP (B) to skip: the camera work and
## the lines are dropped, every "call" that is left still runs, so the world
## ends up as the scene would have left it.

signal finished
signal _ticked

const SKIP_HOLD := 0.8        # seconds B must be held
const BARS := 0.11            # height of one letterbox bar, as a share of the screen

var player: Node              # default: Game.inst.player
var cam: Camera3D
var running := false
var skipped := false          # the last scene was skipped
var who := ""                 # speaker of the line that is showing
var line := ""                # the line that is showing ("" = none)

var _ui: Control
var _layer: CanvasLayer
var _bars := 0.0
var _skip_t := 0.0
var _left := 0.0
var _move: Tween
var _hud: CanvasItem
var _hud_was := true

## Play a scene on a throw-away node under the game and wait for its end.
static func run(steps: Array) -> void:
	var cs := Cutscene.new()
	Game.inst.add_child(cs)
	await cs.play(steps)
	cs.queue_free()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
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
	if running:
		push_warning("Cutscene.play: a scene is already running")
		return
	if player == null and Game.inst:
		player = Game.inst.player
	if player == null:
		push_error("Cutscene.play: no player")
		return
	running = true
	skipped = false
	_skip_t = 0.0
	player.cutscene = true
	_hud = Game.inst.hud if Game.inst else player.get("hud")
	if _hud:
		_hud_was = _hud.visible
		_hud.visible = false
	cam.global_transform = player.cam.global_transform
	cam.make_current()
	create_tween().tween_property(self, "_bars", 1.0, 0.4)
	for s: Dictionary in steps:
		if skipped:
			if s.has("call"):
				s["call"].call()     # keep the world state right when skipping
			continue
		if s.has("cam"):
			cam.global_position = s.cam[0]
			cam.look_at(s.cam[1], Vector3.UP)
		if s.has("move"):
			var to := Transform3D(Basis(), s.move[0]).looking_at(s.move[1], Vector3.UP)
			if _move:
				_move.kill()
			_move = create_tween()
			_move.tween_property(cam, "global_transform", to, s.get("t", 2.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			if not s.has("say"):
				await _wait(s.get("t", 2.0))
		if s.has("call"):
			s["call"].call()
		if s.has("say"):
			who = s.get("who", "")
			line = s.say
			await _wait(s.get("t", 3.0))
			line = ""
		if s.has("wait"):
			await _wait(s.wait)
	_end()
	finished.emit()

func _end() -> void:
	line = ""
	who = ""
	if _move:
		_move.kill()
		_move = null
	if is_inside_tree():
		create_tween().tween_property(self, "_bars", 0.0, 0.4)
	if is_instance_valid(player):
		if is_instance_valid(player.cam) and player.cam.is_inside_tree():
			player.cam.make_current()
		player.cutscene = false
	if is_instance_valid(_hud):
		_hud.visible = _hud_was
	running = false

func _exit_tree() -> void:
	if running:
		_end()      # freed in mid-scene: hand the controls back

func _wait(t: float) -> void:
	_left = t
	while _left > 0.0 and not skipped:
		await _ticked

func _process(delta: float) -> void:
	if running:
		player.cutscene = true      # a lift ride in a "call" must not hand the controls back
		_left -= delta
		if Input.is_action_pressed("jump"):
			_skip_t += delta
			if _skip_t >= SKIP_HOLD:
				skipped = true
		else:
			_skip_t = 0.0
		_ticked.emit()
	_ui.queue_redraw()

func _draw_ui() -> void:
	var sz := _ui.get_viewport_rect().size
	var bh := sz.y * BARS * _bars
	if bh <= 0.5:
		return
	_ui.draw_rect(Rect2(0, 0, sz.x, bh), Color.BLACK)
	_ui.draw_rect(Rect2(0, sz.y - bh, sz.x, bh), Color.BLACK)
	var font := ThemeDB.fallback_font
	var fs := int(sz.y * 0.032)
	if line != "":
		var y := sz.y - bh * 0.55
		if who != "":
			_ui.draw_string(font, Vector2(sz.x * 0.1, y - fs * 1.1), who, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.8), Color(1.0, 0.6, 0.3))
		_ui.draw_multiline_string(font, Vector2(sz.x * 0.1, y), line, HORIZONTAL_ALIGNMENT_LEFT, sz.x * 0.8, fs, 2, Color(0.95, 0.93, 0.88))
	if running and _skip_t > 0.0:
		_ui.draw_string(font, Vector2(sz.x * 0.82, bh * 0.6), "SKIP", HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.7), Color(1, 1, 1, minf(1.0, _skip_t / SKIP_HOLD)))
