extends Control
## Pause screen (Start): Resume, Logbook, Quit to title. The logbook lists
## every entry you have scanned, by category; pick one to reread it.
## Pad: up/down (stick or D-pad) to move, A (fire) to choose, B (jump) back.

const TEAL := Color(0.45, 0.95, 0.9)
var game: Node
var page := "main"        # main | book | entry
var sel := 0
var _rows: Array = []     # current list: [label, kind, payload]
var _entry := {}
var _repeat := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	game = Game.inst

func open() -> void:
	page = "main"
	sel = 0
	visible = true
	_build()

func close() -> void:
	visible = false

func _build() -> void:
	_rows = []
	match page:
		"main":
			_rows = [["RESUME", "resume", null], ["LOGBOOK  (%d)" % game.logbook.size(), "book", null], ["QUIT TO TITLE", "quit", null]]
		"book":
			for cat in LoreDB.CATEGORIES + ["Scans"]:
				var items := []
				for id in game.logbook:
					var e: Dictionary = game.logbook[id]
					if e.cat == cat:
						items.append([e.title, "entry", e])
				if not items.is_empty():
					_rows.append([cat.to_upper(), "header", null])
					_rows.append_array(items)
			if _rows.is_empty():
				_rows = [["(nothing scanned yet)", "header", null]]
	sel = clampi(sel, 0, maxi(_rows.size() - 1, 0))
	_skip_headers(1)

func _skip_headers(dir: int) -> void:
	var n := _rows.size()
	for i in n:
		if _rows[sel][1] != "header":
			return
		sel = (sel + dir + n) % n

func _process(delta: float) -> void:
	if not visible:
		return
	size = get_viewport_rect().size
	_repeat -= delta
	var v := Input.get_axis("move_forward", "move_back")
	if Input.is_action_just_pressed("ui_up"):
		v = -1.0
	if Input.is_action_just_pressed("ui_down"):
		v = 1.0
	if absf(v) > 0.5 and _repeat <= 0.0 and page != "entry" and not _rows.is_empty():
		_repeat = 0.22
		var d := 1 if v > 0 else -1
		sel = (sel + d + _rows.size()) % _rows.size()
		_skip_headers(d)
	elif absf(v) < 0.3:
		_repeat = 0.0
	if Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("ui_accept"):
		_choose()
	elif Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_cancel"):
		_back()
	queue_redraw()

func _choose() -> void:
	if _rows.is_empty():
		return
	var r: Array = _rows[sel]
	match r[1]:
		"resume": game.close_pause()
		"quit": game.quit_to_title()
		"book":
			page = "book"
			sel = 0
			_build()
		"entry":
			_entry = r[2]
			page = "entry"

func _back() -> void:
	match page:
		"main": game.close_pause()
		"book":
			page = "main"
			sel = 1
			_build()
		"entry":
			page = "book"

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.05, 0.9))
	var font := ThemeDB.fallback_font
	var title: String = "PAUSED" if page == "main" else "LOGBOOK"
	draw_string(font, Vector2(0, 60), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, TEAL)
	if page == "entry":
		draw_string(font, Vector2(size.x * 0.12, 120), _entry.get("title", ""), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.76, 24, Color(1.0, 0.75, 0.4))
		draw_multiline_string(font, Vector2(size.x * 0.12, 165), _entry.get("text", ""), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.76, 20, -1, Color(0.9, 0.92, 0.9))
		draw_string(font, Vector2(0, size.y - 30), "B: back", HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(TEAL, 0.6))
		return
	var y := 120.0
	var first := 0
	var per := int((size.y - 170) / 30)
	if sel >= per:
		first = sel - per + 1
	for i in range(first, mini(_rows.size(), first + per)):
		var r: Array = _rows[i]
		var header: bool = r[1] == "header"
		var col := Color(1.0, 0.6, 0.25) if header else (TEAL if i == sel else Color(0.8, 0.85, 0.85))
		var x := size.x * (0.12 if header or page == "main" else 0.16)
		if page == "main":
			draw_string(font, Vector2(0, y + 40), ("> " if i == sel else "") + r[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, col)
			y += 50
		else:
			draw_string(font, Vector2(x, y), ("> " if i == sel and not header else "") + r[0], HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.7, 20, col)
			y += 30
	draw_string(font, Vector2(0, size.y - 30), "A: choose    B: back", HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(TEAL, 0.6))
