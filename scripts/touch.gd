extends Control
## Simple on-screen touch controls, shown only after the screen is touched.
## Left half: a floating stick. Right half: buttons, and dragging elsewhere looks around.

var stick_actions: Array = []   # [left, right, up, down]
var buttons: Array = []         # [{label, action, pos (fraction of screen), r}]
var look_cb: Callable
var stick_id := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var look_id := -1
var held := {}                  # touch index -> action

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _btn_at(p: Vector2) -> String:
	for b in buttons:
		if p.distance_to(b.pos * size) < b.r:
			return b.action
	return ""

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var a := _btn_at(event.position)
			if a != "":
				held[event.index] = a
				Input.action_press(a)
			elif event.position.x < size.x * 0.45 and stick_id == -1:
				stick_id = event.index
				stick_origin = event.position
				stick_pos = event.position
			elif look_id == -1:
				look_id = event.index
		else:
			if held.has(event.index):
				Input.action_release(held[event.index])
				held.erase(event.index)
			if event.index == stick_id:
				stick_id = -1
				for s in stick_actions:
					Input.action_release(s)
			if event.index == look_id:
				look_id = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == stick_id:
			stick_pos = event.position
			var v: Vector2 = (stick_pos - stick_origin) / 70.0
			v = v.limit_length(1.0)
			_axis(stick_actions[0], stick_actions[1], v.x)
			_axis(stick_actions[2], stick_actions[3], v.y)
			queue_redraw()
		elif event.index == look_id and look_cb.is_valid():
			look_cb.call(event.relative)

func _axis(neg: String, pos: String, v: float) -> void:
	if v < -0.15:
		Input.action_press(neg, -v)
		Input.action_release(pos)
	elif v > 0.15:
		Input.action_press(pos, v)
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)

func _draw() -> void:
	if not Controls.touch_active:
		return
	var col := Color(1, 1, 1, 0.18)
	if stick_id != -1:
		draw_arc(stick_origin, 70, 0, TAU, 32, col, 3.0)
		draw_circle(stick_pos, 28, Color(1, 1, 1, 0.25))
	else:
		draw_arc(Vector2(size.x * 0.15, size.y * 0.75), 70, 0, TAU, 32, Color(1, 1, 1, 0.08), 3.0)
	var font := ThemeDB.fallback_font
	for b in buttons:
		var p: Vector2 = b.pos * size
		var on := held.values().has(b.action)
		draw_circle(p, b.r, Color(1, 1, 1, 0.3 if on else 0.14))
		draw_string(font, p + Vector2(-b.r, 6), b.label, HORIZONTAL_ALIGNMENT_CENTER, b.r * 2, 16, Color(1, 1, 1, 0.8))

func _process(_d: float) -> void:
	size = get_viewport_rect().size
	if Controls.touch_active:
		queue_redraw()
