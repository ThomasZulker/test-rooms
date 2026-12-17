extends Control
## Title screen: Continue (when there is a save), New Game (when the prologue
## is in the build), Test hub, the free-look and visor options, and which
## controller is connected. D-pad or stick to move, A to choose.
## Choosing a game entry sets Game.boot and changes to game.tscn:
##   Continue {"load": true}, New Game the prologue's boot(), Test hub {}.
## The build tag (bottom right) is the first line of res://build.txt, when
## that file is in the build. Same palette and pieces as the pause screen.

const HS := preload("res://engine/ui/hud_plain.gd")
const Kit := preload("res://engine/ui/ui_kit.gd")
const PROLOGUE := "res://scripts/prologue/boot.gd"
const BUILD_FILE := "res://build.txt"
const GAME := "res://game.tscn"

var buttons: Array[Button] = []
var ids: Array[String] = []   # continue, new, hub, invert, visor: one per button
var build_tag := ""           # first line of BUILD_FILE ("" = no file: nothing is shown)
var go_to_game := true        # tests turn this off: Game.boot is set, the scene stays
var pad_label: Label
var frames_drawn := 0
var skin := {}
var c_main: Color
var c_text: Color
var c_dim: Color
var c_accent: Color
var f_text: Font
var f_body: Font
var f_title: FontVariation
var f_label: FontVariation
var _t := 0.0
var _empty := StyleBoxEmpty.new()

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skin = Kit.palette()
	c_main = skin.main
	c_text = skin.text
	c_dim = skin.dim
	c_accent = skin.accent
	f_text = HS.font_of(skin, "font")
	f_body = HS.font_of(skin, "font_body")
	f_title = FontVariation.new()
	f_title.base_font = HS.font_of(skin, "font_title")
	f_title.spacing_glyph = 14
	f_label = FontVariation.new()
	f_label.base_font = f_text
	f_label.spacing_glyph = 2
	_empty.content_margin_left = 44
	_empty.content_margin_right = 20
	build_tag = read_build_tag(BUILD_FILE)

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.0
	box.anchor_bottom = 1.0
	box.offset_left = -230
	box.offset_right = 230
	box.offset_top = 282
	box.offset_bottom = -84
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	if SaveGame.exists():
		_button(box, "continue", "CONTINUE", func(): _start({"load": true}))
	if ResourceLoader.exists(PROLOGUE):
		_button(box, "new", "NEW GAME", func(): _start(load(PROLOGUE).boot()))
	_button(box, "hub", "TEST HUB", func(): _start({}))
	var inv := _button(box, "invert", "", func(): Controls.set_invert_y(not Controls.invert_y))
	inv.pressed.connect(_label_options)
	if Kit.art() != null:
		var vis := _button(box, "visor", "", func(): Kit.choose_hud_plain(not Kit.hud_plain()))
		vis.pressed.connect(_label_options)
	_label_options()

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
	pad_label.offset_top = -56
	pad_label.offset_bottom = -26
	pad_label.add_theme_font_override("font", f_text)
	pad_label.add_theme_font_size_override("font_size", 20)
	pad_label.add_theme_color_override("font_color", c_dim)
	add_child(pad_label)
	buttons[0].grab_focus()

func _start(boot: Dictionary) -> void:
	Game.boot = boot
	if go_to_game:
		get_tree().change_scene_to_file(GAME)

func _label_options() -> void:
	button("invert").text = "FREE LOOK:  " + ("INVERTED" if Controls.invert_y else "NORMAL")
	if button("visor"):
		button("visor").text = "VISOR:  " + Kit.hud_look_name()

## The first line of a text file, trimmed; "" when the file is not there.
static func read_build_tag(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_line().strip_edges() if f else ""

## The button of an entry (continue, new, hub, invert, visor), or null.
func button(id: String) -> Button:
	var i := ids.find(id)
	return buttons[i] if i >= 0 else null

## A row of the list. The button itself is bare text; _draw puts the
## highlight behind the one that has the focus, as the pause screen does.
func _button(parent: Control, id: String, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", f_label)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(c_main, 0.8))
	b.add_theme_color_override("font_hover_color", c_main)
	b.add_theme_color_override("font_focus_color", c_text)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_pressed_color", Color(1, 1, 1))
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, _empty)
	b.pressed.connect(on_press)
	parent.add_child(b)
	buttons.append(b)
	ids.append(id)
	return b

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
	# The lock ring turning slowly behind the title.
	var art := Kit.art()
	if art != null:
		art.sprite(self, "reticle_lock", c, Color(c_main, 0.1), _t * 0.12, 4.6)
		art.sprite(self, "reticle_free", c, Color(c_accent, 0.1), -_t * 0.07, 3.4)
	else:
		for i in 3:
			var a := _t * 0.12 + i * TAU / 3.0
			draw_arc(c, 232.0, a, a + 1.5, 48, Color(c_main, 0.1), 3.0, true)
			draw_arc(c, 190.0, -a * 1.6, -a * 1.6 + 0.9, 32, Color(c_main, 0.07), 2.0, true)
		draw_arc(c, 264.0, 0.0, TAU, 96, Color(c_main, 0.05), 1.0, true)
	draw_string_outline(f_title, Vector2(7, c.y + 24), "TEST ROOMS", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 72, 10, Color(0.0, 0.02, 0.04, 0.7))
	draw_string(f_title, Vector2(7, c.y + 24), "TEST ROOMS", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 72, c_main)
	var hw := 250.0
	if art != null:
		art.line(self, Vector2(c.x - hw, c.y + 50), Vector2(c.x - 9, c.y + 50), c_accent)
		art.line(self, Vector2(c.x + 9, c.y + 50), Vector2(c.x + hw, c.y + 50), c_accent)
		art.sprite(self, "dot", Vector2(c.x, c.y + 50), c_accent, 0.0, 0.7)
		art.ruler(self, Vector2(c.x - hw, c.y + 50), Vector2(c.x - hw + 42, c.y + 50), c_accent, 7.0, 5, 1.0)
		art.ruler(self, Vector2(c.x + hw, c.y + 50), Vector2(c.x + hw - 42, c.y + 50), c_accent, 7.0, 5, -1.0)
	else:
		draw_line(Vector2(c.x - hw, c.y + 50), Vector2(c.x + hw, c.y + 50), Color(c_main, 0.3), 1.0)
		draw_line(Vector2(c.x - 60, c.y + 50), Vector2(c.x + 60, c.y + 50), c_main, 3.0)
	draw_string(f_body, Vector2(0, c.y + 86), "Development build", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 20, c_dim)
	# The highlight of the entry that has the focus.
	var focus := get_viewport().gui_get_focus_owner() as Button
	if focus and buttons.has(focus):
		var r := Rect2(focus.global_position - global_position, focus.size)
		Kit.select(self, r, c_main)
	Kit.hints(self, f_text, Vector2(sz.x - 72, sz.y - 42), [[Kit.key("move") if Controls.using_pad else "ARROWS", "Move"], [Kit.key("ok"), "Choose"]], c_main, c_text)
	if build_tag != "":
		draw_string(f_body, Vector2(72, sz.y - 72), build_tag, HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 144, 16, Color(c_dim, 0.8))
	frames_drawn += 1
