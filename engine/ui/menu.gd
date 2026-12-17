extends Control
## Title screen: Continue, New Game, Test hub, Art showcase, the free-look
## option, and which controller is connected. D-pad or stick to move, A to
## choose. Entries that have nothing behind them yet are left out.

const HS := preload("res://engine/ui/hud_plain.gd")
const Kit := preload("res://engine/ui/ui_kit.gd")
const PROLOGUE := "res://scripts/prologue/boot.gd"
const SHOWCASE := "res://showcase.tscn"
const GAME := "res://game.tscn"

var buttons: Array[Button] = []
var ids: Array[String] = []   # continue, new, hub, showcase, invert: one per button
var pad_label: Label
var skin := {}
var c_main: Color
var c_text: Color
var c_dim: Color
var f_text: Font
var f_title: FontVariation
var f_label: FontVariation
var _t := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skin = HS.current()
	c_main = skin.main
	c_text = skin.text
	c_dim = skin.dim
	f_text = HS.font_of(skin, "font")
	f_title = FontVariation.new()
	f_title.base_font = HS.font_of(skin, "font_title")
	f_title.spacing_glyph = 14
	f_label = FontVariation.new()
	f_label.base_font = f_text
	f_label.spacing_glyph = 2

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.0
	box.anchor_bottom = 1.0
	box.offset_left = -240
	box.offset_right = 240
	box.offset_top = 288
	box.offset_bottom = -96
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	if SaveGame.exists():
		_button(box, "continue", "CONTINUE", func():
			Game.boot = {"load": true}
			get_tree().change_scene_to_file(GAME))
	if ResourceLoader.exists(PROLOGUE):
		_button(box, "new", "NEW GAME", func():
			Game.boot = load(PROLOGUE).boot()
			get_tree().change_scene_to_file(GAME))
	_button(box, "hub", "TEST HUB", func():
		Game.boot = {}
		get_tree().change_scene_to_file(GAME))
	if ResourceLoader.exists(SHOWCASE):
		_button(box, "showcase", "ART SHOWCASE", func(): get_tree().change_scene_to_file(SHOWCASE))
	var inv := _button(box, "invert", "", func(): Controls.set_invert_y(not Controls.invert_y))
	inv.pressed.connect(_label_invert)
	_label_invert()

	# Up from the first entry goes to the last, and back.
	var n := buttons.size()
	for i in n:
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(buttons[(i + n - 1) % n])
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(buttons[(i + 1) % n])
		buttons[i].focus_neighbor_left = buttons[i].get_path()
		buttons[i].focus_neighbor_right = buttons[i].get_path()

	pad_label = Label.new()
	pad_label.anchor_top = 1.0
	pad_label.anchor_bottom = 1.0
	pad_label.anchor_right = 1.0
	pad_label.offset_left = 72
	pad_label.offset_top = -62
	pad_label.offset_bottom = -34
	pad_label.add_theme_font_override("font", f_text)
	pad_label.add_theme_font_size_override("font_size", 16)
	pad_label.add_theme_color_override("font_color", c_dim)
	add_child(pad_label)
	buttons[0].grab_focus()

func _label_invert() -> void:
	button("invert").text = "FREE LOOK:  " + ("INVERTED" if Controls.invert_y else "NORMAL")

## The button of an entry (continue, new, hub, showcase, invert), or null.
func button(id: String) -> Button:
	var i := ids.find(id)
	return buttons[i] if i >= 0 else null

func _button(parent: Control, id: String, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 54)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", f_label)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(c_text, 0.85))
	b.add_theme_color_override("font_hover_color", c_text)
	b.add_theme_color_override("font_focus_color", c_main)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _style(Color(skin.panel_bg, 0.55), Color(c_main, 0.18), 1))
	b.add_theme_stylebox_override("hover", _style(Color(c_main, 0.08), Color(c_main, 0.4), 1))
	b.add_theme_stylebox_override("pressed", _style(Color(c_main, 0.3), c_main, 2))
	var focus := _style(Color(c_main, 0.12), c_main, 2)
	focus.border_width_left = 6
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(on_press)
	parent.add_child(b)
	buttons.append(b)
	ids.append(id)
	return b

func _style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := HS.box(bg, border, bw, 12)
	sb.content_margin_left = 28
	sb.content_margin_right = 20
	return sb

func _process(delta: float) -> void:
	_t += delta
	pad_label.text = Controls.pad_name()
	if get_viewport().gui_get_focus_owner() == null and not buttons.is_empty():
		buttons[0].grab_focus()
	queue_redraw()

func _draw() -> void:
	var sz := size
	var c := Vector2(sz.x * 0.5, 150.0)
	Kit.backdrop(self, sz, Color(skin.shade, 1.0), c_main)
	# A lock ring turning slowly behind the title.
	for i in 3:
		var a := _t * 0.12 + i * TAU / 3.0
		draw_arc(c, 232.0, a, a + 1.5, 48, Color(c_main, 0.1), 3.0, true)
		draw_arc(c, 190.0, -a * 1.6, -a * 1.6 + 0.9, 32, Color(c_main, 0.07), 2.0, true)
	draw_arc(c, 264.0, 0.0, TAU, 96, Color(c_main, 0.05), 1.0, true)
	draw_string(f_title, Vector2(7, c.y + 24), "TEST ROOMS", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 68, c_main)
	var hw := 250.0
	draw_line(Vector2(c.x - hw, c.y + 50), Vector2(c.x + hw, c.y + 50), Color(c_main, 0.3), 1.0)
	draw_line(Vector2(c.x - 60, c.y + 50), Vector2(c.x + 60, c.y + 50), c_main, 3.0)
	draw_string(f_text, Vector2(0, c.y + 84), "Greybox prototype. Art, music and story come later.", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 18, c_dim)
	Kit.hints(self, f_text, Vector2(sz.x - 72, sz.y - 48), [[Kit.key("move") if Controls.using_pad else "ARROWS", "Move"], [Kit.key("ok"), "Choose"]], c_main, c_text, 16)
