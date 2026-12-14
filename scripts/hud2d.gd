extends Control
var player: Node
var msg := ""
var msg_t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func message(t: String) -> void:
	msg = t
	msg_t = 3.0

func _process(delta: float) -> void:
	size = get_viewport_rect().size
	msg_t -= delta
	queue_redraw()

func _draw() -> void:
	var f := ThemeDB.fallback_font
	var teal := Color(0.45, 0.95, 0.9)
	draw_rect(Rect2(0, 0, size.x, 44), Color(0, 0, 0, 0.55))
	var armed: bool = Input.is_action_pressed("p2_missile")
	draw_string(f, Vector2(20, 29), "MISSILES %d / %d" % [player.missiles, player.max_missiles], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.55, 0.15) if armed else teal)
	draw_string(f, Vector2(size.x - 420, 29), Controls.pad_name() if Controls.using_pad else "Keyboard", HORIZONTAL_ALIGNMENT_RIGHT, 400, 14, Color(teal, 0.7))
	if msg_t > 0.0:
		draw_string(f, Vector2(0, 90), msg, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(0.5, 1, 0.7, clampf(msg_t, 0, 1)))
	var help := ""
	if Controls.using_pad:
		help = "Stick/D-pad: move, aim   A: jump (hold = higher, run + jump = spin, spin into wall + A = wall jump)   X: fire (hold = charge)   LB: angle aim (+down = down-angle)   RB + X: missile   Down x2: Morph Ball   Start: menu"
	elif Controls.touch_active:
		help = "Left pad: move/aim/crouch   Buttons: jump, fire, angle, missile (hold) "
	else:
		help = "Arrows/WASD: move, aim   Space/K: jump   J/click: fire (hold = charge)   Shift: angle aim   Hold Q/E + fire: missile   Down x2: Morph Ball   Esc: menu"
	draw_string(f, Vector2(20, size.y - 14), help, HORIZONTAL_ALIGNMENT_CENTER, size.x - 40, 13, Color(0.75, 0.8, 0.85, 0.75))
