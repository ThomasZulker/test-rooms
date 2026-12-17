extends Control
## Pause screen (Start): Resume, Map, Logbook, Tuning, Options, Quit to title.
## Game calls open() / close() and reads `visible`; this screen calls
## game.close_pause() and game.quit_to_title().
## Colours and fonts are UiKit.palette(): the art team's visor skin when its
## files are there, the plain palette otherwise.
##
## Pad: up / down with the left stick or the D-pad, A (fire) chooses, B (jump)
## goes back, left / right changes a value (hold to keep changing).
## Pages: main | map | book | entry | tuning | options | quit.

const HS := preload("res://engine/ui/hud_plain.gd")
const Kit := preload("res://engine/ui/ui_kit.gd")
const MapScript := preload("res://engine/ui/map.gd")

const L := 72.0               # left and right margin
const BOOK_W := 400.0         # width of the logbook's list
const MAIN := [
	["RESUME", "resume", "Back to the game."],
	["MAP", "map", "The rooms you have been through in this area. RB opens the map straight from the game."],
	["LOGBOOK", "book", "Everything you have scanned, by subject."],
	["TUNING", "tuning", "How the hunter moves and how the view behaves. A change works at once and is kept on this device."],
	["OPTIONS", "options", "Which way free look tilts, and how much of the visor is drawn."],
	["QUIT TO TITLE", "quit", "Back to the title screen. Anything since your last save is lost."],
]
const TITLES := {"main": "PAUSED", "map": "MAP", "book": "LOGBOOK", "entry": "LOGBOOK", "tuning": "TUNING", "options": "OPTIONS", "quit": "QUIT TO TITLE?"}
const CONTROLS := [
	["A", "Fire, hold to charge"], ["B", "Jump"], ["X", "Missile"], ["Y", "Ball form"],
	["LT", "Lock on, scan"], ["RT", "Free look"], ["R STICK", "Choose a beam"],
	["D-PAD LEFT", "Scan visor"], ["D-PAD UP", "Combat visor"], ["RB", "Map"], ["START", "Pause"],
]

var game: Game
var page := "main"
var sel := 0
var first := 0                # first row on screen (lists that scroll)
var frames_drawn := 0
var _rows: Array = []         # the list of the page: [label, kind, payload, ...]
var _entry := {}              # logbook entry on the right
var _para: TextParagraph
var _line0 := 0               # first text line shown of a long entry
var _lines_fit := 1
var map: Control              # the map inside this screen (the Map page)
var _close_at := -1           # physics frame at which the game resumes
var _rep_dir := [0, 0]        # held direction, vertical and horizontal
var _rep_t := [0.0, 0.0]
var _where := ""
var _time := ""
var _hud_was := true
var skin := {}
var c_main: Color
var c_text: Color
var c_dim: Color
var c_accent: Color
var c_warn: Color
var c_danger: Color
var f_text: Font
var f_body: Font              # long text: descriptions, logbook entries
var f_title: FontVariation
var f_label: FontVariation

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	game = Game.inst
	skin = Kit.palette()
	c_main = skin.main
	c_text = skin.text
	c_dim = skin.dim
	c_accent = skin.accent
	c_warn = skin.warn
	c_danger = skin.danger
	f_text = HS.font_of(skin, "font")
	f_body = HS.font_of(skin, "font_body")
	f_title = FontVariation.new()
	f_title.base_font = HS.font_of(skin, "font_title")
	f_title.spacing_glyph = 4
	f_label = FontVariation.new()
	f_label.base_font = f_text
	f_label.spacing_glyph = 2
	map = Control.new()
	map.set_script(MapScript)
	map.embedded = true
	map.visible = false
	add_child(map)

func open() -> void:
	page = "main"
	sel = 0
	first = 0
	_close_at = -1
	map.visible = false
	_where = "%s   /   %s" % [RoomDB.area_name(RoomDB.area(game.current)).to_upper(), game.room_name().to_upper()]
	_time = "TIME  " + Kit.clock(State.play_time)
	# A stick that is already held must be let go before it moves the list.
	_rep_dir = [_dir(_axis_v()), _dir(_axis_h())]
	_rep_t = [0.4, 0.4]
	if game.hud and not visible:
		_hud_was = game.hud.visible
		game.hud.visible = false       # the visor readouts would show through the menu
	visible = true
	_build()
	queue_redraw()

func close() -> void:
	if visible and game.hud:
		game.hud.visible = _hud_was
	visible = false
	map.visible = false

# ---------------------------------------------------------------- lists
func _build() -> void:
	_rows = []
	match page:
		"main":
			for m: Array in MAIN:
				_rows.append([m[0], m[1], m[2]])
		"book", "entry":
			var cats: Array = LoreDB.CATEGORIES.duplicate()
			for id in State.logbook:
				var cat: String = State.logbook[id].get("cat", "Research")
				if not cats.has(cat):
					cats.append(cat)
			for cat: String in cats:
				var items := []
				for id in State.logbook:
					var e: Dictionary = State.logbook[id]
					if e.get("cat", "Research") == cat:
						items.append([str(e.get("title", id)), "entry", e])
				if items.is_empty():
					continue
				items.sort_custom(func(a, b): return a[0].naturalnocasecmp_to(b[0]) < 0)
				_rows.append([cat.to_upper(), "header", null])
				_rows.append_array(items)
			if _rows.is_empty():
				_rows = [["NOTHING SCANNED YET", "header", null]]
		"tuning":
			for t: Array in T.TUNABLE:
				var v: float = T.get(t[0])
				var def := T.default_of(t[0])
				var span := maxf(t[3] - t[2], 0.0001)
				_rows.append([t[1], "tune", t, _fmt(v, t[4]), absf(v - def) > t[4] * 0.01,
					clampf((v - t[2]) / span, 0.0, 1.0), clampf((def - t[2]) / span, 0.0, 1.0), "default " + _fmt(def, t[4])])
			_rows.append(["RESET ALL TO DEFAULTS", "reset", null])
		"options":
			_rows = [["FREE LOOK, UP AND DOWN", "invert", null, "INVERTED" if Controls.invert_y else "NORMAL",
				"Inverted: pull the stick back to look up." if Controls.invert_y else "Normal: push the stick forward to look up."]]
			if Kit.art() != null:
				# Without the art files there is only the plain look, so nothing to choose.
				_rows.append(["VISOR", "visor", null, Kit.hud_look_name(),
					"Plain: flat read-outs and nothing over the view." if Kit.hud_plain() else "Full: the helmet, its glass and its gauges."])
		"quit":
			_rows = [["STAY", "cancel", null], ["QUIT TO TITLE", "quit_yes", null]]
	sel = clampi(sel, 0, maxi(_rows.size() - 1, 0))
	if not _rows.is_empty() and _rows[sel][1] == "header":
		_move(1)
	_selected()

## How many tuning values are not at their default.
func changed_count() -> int:
	var n := 0
	for t: Array in T.TUNABLE:
		if absf(float(T.get(t[0])) - T.default_of(t[0])) > t[4] * 0.01:
			n += 1
	return n

static func _fmt(v: float, step: float) -> String:
	if step >= 1.0:
		return "%d" % roundi(v)
	if step >= 0.1 and is_equal_approx(step, snappedf(step, 0.1)):
		return "%.1f" % v
	if step >= 0.01:
		return "%.2f" % v
	return "%.3f" % v

func _move(d: int) -> void:
	var n := _rows.size()
	if n == 0:
		return
	for i in n:
		sel = (sel + d + n) % n
		if _rows[sel][1] != "header":
			break
	_selected()

## The selection changed: show its logbook entry.
func _selected() -> void:
	if page != "book" or _rows.is_empty() or _rows[sel][1] != "entry":
		if page == "book":
			_entry = {}
			_para = null
		return
	_entry = _rows[sel][2]
	_line0 = 0
	_para = TextParagraph.new()
	_para.width = maxf(size.x - L * 2.0 - BOOK_W - 20.0 - 72.0, 200.0)
	_para.add_string(str(_entry.get("text", "")), f_body, 20)

# ---------------------------------------------------------------- input
func _axis_v() -> float:
	if Input.is_action_pressed("ui_up"):
		return -1.0
	if Input.is_action_pressed("ui_down"):
		return 1.0
	return Input.get_axis("move_forward", "move_back")

func _axis_h() -> float:
	if Input.is_action_pressed("ui_left"):
		return -1.0
	if Input.is_action_pressed("ui_right"):
		return 1.0
	return Input.get_axis("move_left", "move_right")

static func _dir(v: float) -> int:
	return 0 if absf(v) < 0.5 else (1 if v > 0.0 else -1)

## -1, 0 or 1: a step on the press, then repeats while held.
func _step(i: int, v: float, delta: float, again := 0.1) -> int:
	var d := _dir(v)
	if d == 0:
		if absf(v) < 0.3:
			_rep_dir[i] = 0
		return 0
	if d != _rep_dir[i]:
		_rep_dir[i] = d
		_rep_t[i] = 0.4
		return d
	_rep_t[i] -= delta
	if _rep_t[i] <= 0.0:
		_rep_t[i] = again
		return d
	return 0

func _process(delta: float) -> void:
	if not visible:
		return
	if _close_at >= 0:
		# Resume one physics tick after the press, so the B (or A) that closed
		# the menu is not also a jump (or a shot).
		if Engine.get_physics_frames() >= _close_at:
			_close_at = -1
			game.close_pause()
		return
	var back := Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_cancel")
	var ok := not back and (Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("ui_accept"))
	if page == "map":
		if back:
			_back()
		return
	var dv := _step(0, _axis_v(), delta, 0.05 if page == "entry" else 0.1)
	var dh := _step(1, _axis_h(), delta, 0.06)
	if dv != 0:
		if page == "entry":
			_line0 = clampi(_line0 + dv, 0, maxi(_para.get_line_count() - _lines_fit, 0)) if _para else 0
		else:
			_move(dv)
	if dh != 0:
		_adjust(dh)
	if ok:
		_choose()
	elif back:
		_back()
	queue_redraw()

func _resume() -> void:
	_close_at = Engine.get_physics_frames() + 1

func _go(to: String, at := 0) -> void:
	page = to
	sel = at
	first = 0
	map.visible = to == "map"
	_build()

func _choose() -> void:
	if _rows.is_empty():
		return
	var r: Array = _rows[sel]
	match r[1]:
		"resume": _resume()
		"map", "book", "tuning", "options": _go(r[1])
		"quit": _go("quit")
		"cancel": _go("main", 5)
		"quit_yes": game.quit_to_title()
		"entry":
			page = "entry"
			_line0 = 0
		"reset":
			T.reset_all()
			_build()
		"invert", "visor": _adjust(1)

func _back() -> void:
	match page:
		"main": _resume()
		"map": _go("main", 1)
		"book": _go("main", 2)
		"tuning": _go("main", 3)
		"options": _go("main", 4)
		"quit": _go("main", 5)
		"entry": page = "book"

## Left / right on a row that holds a value.
func _adjust(d: int) -> void:
	if _rows.is_empty():
		return
	var r: Array = _rows[sel]
	if page == "tuning" and r[1] == "tune":
		var t: Array = r[2]
		var def := T.default_of(t[0])
		var v := clampf(float(T.get(t[0])) + d * t[4], t[2], t[3])
		if absf(v - def) < t[4] * 0.01:
			v = def
		T.tune(t[0], v)
		_build()
	elif page == "options" and r[1] == "invert":
		Controls.set_invert_y(not Controls.invert_y)
		_build()
	elif page == "options" and r[1] == "visor":
		Kit.choose_hud_plain(not Kit.hud_plain())
		_build()

# ---------------------------------------------------------------- drawing
func _draw() -> void:
	if page == "map":
		frames_drawn += 1
		return                # the map covers the screen
	var sz := size
	Kit.backdrop(self, sz, skin.shade, c_main)
	draw_string(f_title, Vector2(L, 92), TITLES.get(page, "PAUSED"), HORIZONTAL_ALIGNMENT_LEFT, -1, 44, c_main)
	Kit.rule(self, Vector2(L, 112), sz.x - L, c_accent, c_main)
	draw_string(f_label, Vector2(L, 66), _where, HORIZONTAL_ALIGNMENT_RIGHT, sz.x - L * 2.0, 20, c_dim)
	draw_string(f_label, Vector2(L, 94), _time, HORIZONTAL_ALIGNMENT_RIGHT, sz.x - L * 2.0, 20, c_dim)
	var keys: Array
	match page:
		"main":
			_draw_main(sz)
			keys = [[Kit.key("ok"), "Choose"], [Kit.key("back"), "Resume"]]
		"book":
			_draw_book(sz)
			keys = [[Kit.key("ok"), "Read"], [Kit.key("back"), "Back"]]
		"entry":
			_draw_book(sz)
			keys = [[Kit.key("move"), "Scroll"], [Kit.key("back"), "Back"]]
		"tuning":
			_draw_values(sz, 28.0, 20)
			keys = [[Kit.key("adjust"), "Change"], [Kit.key("back"), "Back"]]
			draw_string(f_text, Vector2(L, sz.y - 34), "Kept on this device. %d changed." % changed_count(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_dim)
		"options":
			_draw_values(sz, 56.0, 24)
			keys = [[Kit.key("adjust"), "Change"], [Kit.key("back"), "Back"]]
		_:
			_draw_quit(sz)
			keys = [[Kit.key("ok"), "Choose"], [Kit.key("back"), "Back"]]
	Kit.hints(self, f_text, Vector2(sz.x - L, sz.y - 40), keys, c_main, c_text)
	frames_drawn += 1

func _row(y: float, x: float, w: float, h: float, on: bool) -> void:
	if on:
		Kit.select(self, Rect2(x, y, w, h), c_main)

func _draw_main(sz: Vector2) -> void:
	var y := 146.0
	for i in _rows.size():
		var r: Array = _rows[i]
		var on := i == sel
		_row(y, L - 16, 380, 48, on)
		draw_string(f_label, Vector2(L + 20, y + 34), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, c_text if on else Color(c_main, 0.8))
		var note := ""
		if r[1] == "book":
			note = str(State.logbook.size())
		elif r[1] == "tuning" and changed_count() > 0:
			note = "%d changed" % changed_count()
		if note != "":
			draw_string(f_text, Vector2(L, y + 33), note, HORIZONTAL_ALIGNMENT_RIGHT, 348, 20, c_warn if r[1] == "tuning" else c_dim)
		y += 56.0
	# What the highlighted line is, and the controls.
	var px := L + 404.0
	var pane := Rect2(px, 140, sz.x - L - px, sz.y - 140 - 84)
	Kit.pane(self, pane)
	var x := px + 34.0
	var w := pane.size.x - 68.0
	var cur: Array = _rows[sel]
	draw_string(f_label, Vector2(x, pane.position.y + 40), cur[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_accent)
	draw_multiline_string(f_body, Vector2(x, pane.position.y + 72), cur[2], HORIZONTAL_ALIGNMENT_LEFT, w, 20, 3, c_text)
	var cy := pane.position.y + 164.0
	Kit.divider(self, Vector2(x, cy - 22), Vector2(x + w, cy - 22), c_accent)
	draw_string(f_label, Vector2(x, cy + 8), "CONTROLS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_accent)
	cy += 46.0
	var half := ceili(CONTROLS.size() / 2.0)
	for i in CONTROLS.size():
		var col := i / half
		var p := Vector2(x + col * (w * 0.45), cy + (i % half) * 40.0)
		var text_x := p.x + (144.0 if col > 0 else 62.0)
		Kit.glyph(self, f_text, p, CONTROLS[i][0], c_main)
		draw_string(f_text, Vector2(text_x, p.y + 7), CONTROLS[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c_text)

func _draw_book(sz: Vector2) -> void:
	var reading := page == "entry"
	# The list.
	var top := 140.0
	var step := 34.0
	var fit := maxi(int((sz.y - top - 84.0) / step), 1)
	first = clampi(first, maxi(sel - fit + 1, 0), sel)
	if first == 1 and _rows[0][1] == "header":
		first = 0
	var y := top
	for i in range(first, mini(_rows.size(), first + fit)):
		var r: Array = _rows[i]
		if r[1] == "header":
			draw_string(f_label, Vector2(L, y + 25), r[0], HORIZONTAL_ALIGNMENT_LEFT, BOOK_W - 20, 20, c_accent)
			Kit.divider(self, Vector2(L, y + 31), Vector2(L + BOOK_W - 20, y + 31), c_accent)
		else:
			var on := i == sel
			_row(y, L - 16, BOOK_W + 6, step - 2.0, on)
			var col := (c_text if on else Color(c_main, 0.8)) if not reading else Color(c_text, 0.9 if on else 0.4)
			draw_string(f_text, Vector2(L + 20, y + 24), r[0], HORIZONTAL_ALIGNMENT_LEFT, BOOK_W - 40, 22, col)
		y += step
	if _rows.size() > fit:
		var k := float(first) / (_rows.size() - fit)
		draw_rect(Rect2(L + BOOK_W - 4, top + (fit * step - 40.0) * k, 3, 40), Color(c_main, 0.6))
	# The entry.
	var px := L + BOOK_W + 20.0
	var pane := Rect2(px, top, sz.x - L - px, sz.y - top - 84)
	Kit.pane(self, pane, reading)
	if _entry.is_empty() or _para == null:
		draw_multiline_string(f_body, Vector2(px + 40, pane.get_center().y), "Scan things with the scan visor to fill the logbook.", HORIZONTAL_ALIGNMENT_CENTER, pane.size.x - 80, 20, 3, c_dim)
		return
	var x := px + 36.0
	draw_string(f_label, Vector2(x, pane.position.y + 40), str(_entry.get("cat", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_accent)
	draw_string(f_label, Vector2(x, pane.position.y + 78), str(_entry.get("title", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, pane.size.x - 72, 28, c_text)
	Kit.divider(self, Vector2(x, pane.position.y + 94), Vector2(pane.end.x - 36, pane.position.y + 94), c_accent)
	var line := f_body.get_height(20) + 4.0
	var ty := pane.position.y + 108.0
	_lines_fit = maxi(int((pane.end.y - 22.0 - ty) / line), 1)
	var n := _para.get_line_count()
	_line0 = clampi(_line0, 0, maxi(n - _lines_fit, 0))
	for i in range(_line0, mini(n, _line0 + _lines_fit)):
		_para.draw_line(get_canvas_item(), Vector2(x, ty + (i - _line0) * line), i, c_text)
	if n > _lines_fit:
		var k := float(_line0) / (n - _lines_fit)
		var track := pane.size.y - 132.0
		var bar_h := track * _lines_fit / n
		draw_rect(Rect2(pane.end.x - 18, ty, 3, track), Color(c_main, 0.12))
		draw_rect(Rect2(pane.end.x - 18, ty + (track - bar_h) * k, 3, bar_h), c_main if reading else Color(c_main, 0.4))

## Tuning and Options: a label, a bar where there is a range, the value.
func _draw_values(sz: Vector2, step: float, px: int) -> void:
	var top := 132.0
	var fit := maxi(int((sz.y - top - 70.0) / step), 1)
	first = clampi(first, maxi(sel - fit + 1, 0), mini(sel, maxi(_rows.size() - fit, 0)))
	var y := top
	var w := sz.x - L * 2.0
	var base := step * 0.5 + px * 0.34
	for i in range(first, mini(_rows.size(), first + fit)):
		var r: Array = _rows[i]
		var on := i == sel
		_row(y, L - 16, w + 32, step - 2.0, on)
		var col := c_text if on else Color(c_main, 0.8)
		draw_string(f_text, Vector2(L + 20, y + base), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, c_warn if r[1] == "reset" and on else col)
		var bx := sz.x - L - 480.0
		match r[1]:
			"tune":
				var changed: bool = r[4]
				var vc := c_warn if changed else col
				var by := y + step * 0.5 - 3.0
				draw_rect(Rect2(bx, by, 250, 5), Color(c_main, 0.16))
				draw_rect(Rect2(bx, by, 250.0 * r[5], 5), Color(vc, 0.95 if on else 0.6))
				draw_rect(Rect2(bx + 250.0 * r[6] - 1.0, by - 5, 2, 15), Color(c_accent, 0.9))
				draw_rect(Rect2(bx + 250.0 * r[5] - 3.0, by - 6, 6, 17), vc)
				draw_string(f_text, Vector2(bx + 270, y + base), r[3], HORIZONTAL_ALIGNMENT_LEFT, -1, px, vc)
				if changed:
					draw_string(f_text, Vector2(bx + 330, y + base), r[7], HORIZONTAL_ALIGNMENT_RIGHT, 136, px, c_dim)
			"invert", "visor":
				draw_string(f_label, Vector2(bx, y + base), r[3], HORIZONTAL_ALIGNMENT_RIGHT, 464, px, c_warn if on else col)
		y += step
	if _rows.size() > fit:
		# More rows than fit: a mark at the side shows where the list is.
		var k := float(first) / (_rows.size() - fit)
		var track := fit * step
		draw_rect(Rect2(sz.x - L + 22, top, 3, track), Color(c_main, 0.12))
		draw_rect(Rect2(sz.x - L + 22, top + (track - 60.0) * k, 3, 60), Color(c_main, 0.7))
	if page == "options" and not _rows.is_empty():
		# What the highlighted option does.
		var ny := top + _rows.size() * step + 26.0
		Kit.divider(self, Vector2(L, ny), Vector2(sz.x - L, ny), c_accent)
		draw_multiline_string(f_body, Vector2(L + 20, ny + 40), _rows[sel][4], HORIZONTAL_ALIGNMENT_LEFT, w - 40, 20, 3, c_text)

func _draw_quit(sz: Vector2) -> void:
	draw_string(f_body, Vector2(L + 4, 172), "Anything since your last save is lost.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_text)
	var y := 206.0
	for i in _rows.size():
		var on := i == sel
		_row(y, L - 16, 380, 48, on)
		draw_string(f_label, Vector2(L + 20, y + 34), _rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, (c_danger if i == 1 else c_text) if on else Color(c_main, 0.8))
		y += 56.0
