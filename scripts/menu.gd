extends Node
## Title screen: start the room, set options.

var buttons: Array[Button] = []
var pad_label: Label

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.custom_minimum_size = Vector2(560, 0)
	box.position = Vector2(-280, -200)
	add_child(box)
	var title := Label.new()
	title.text = "TEST ROOMS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.55, 0.95, 0.9))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Greybox prototype. Art, music and story come later."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	box.add_child(sub)
	if SaveGame.exists():
		_button(box, "Continue", "res://room3d.tscn", func(): load("res://scripts/room3d.gd").load_save = true)
	_button(box, "Prologue (new game)", "res://room3d.tscn", func(): load("res://scripts/room3d.gd").start_prologue = true)
	_button(box, "Test rooms (full kit)", "res://room3d.tscn")
	_button(box, "Art showcase: Sandfall Ruins", "res://showcase.tscn")
	var inv := Button.new()
	inv.custom_minimum_size = Vector2(0, 52)
	inv.add_theme_font_size_override("font_size", 20)
	var label_inv := func(): inv.text = "Free look Y axis: " + ("Inverted" if Controls.invert_y else "Normal")
	label_inv.call()
	inv.pressed.connect(func():
		Controls.set_invert_y(not Controls.invert_y)
		label_inv.call())
	box.add_child(inv)
	buttons.append(inv)
	pad_label = Label.new()
	pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	box.add_child(pad_label)
	var help := Label.new()
	help.text = "D-pad / stick to choose, A to start.  In a room, Start (Esc) returns here."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(0.5, 0.55, 0.6))
	box.add_child(help)
	buttons[0].grab_focus()

func _button(parent: Control, text: String, scene: String, before := Callable()) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func():
		if before.is_valid():
			before.call()
		get_tree().change_scene_to_file(scene))
	parent.add_child(b)
	buttons.append(b)

func _process(_d: float) -> void:
	pad_label.text = Controls.pad_name()
	if get_viewport().gui_get_focus_owner() == null and not buttons.is_empty():
		buttons[0].grab_focus()
