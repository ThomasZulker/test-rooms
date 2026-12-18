extends Control
## The prologue's own layer of the visor (CLAUDE PROPOSAL look): spoken lines
## with the speaker's name, the bounty ledger card, the letterbox of a scene,
## flashes and blackouts, the big words of the One Who Answers, and the list
## of what the fire took. The engine's HUD has no radio or subtitles yet, so
## the director draws them here, on a canvas layer above the game's.
##
##   say(who, text, secs := 0.0)   queue a spoken line (secs 0 = by its length)
##   line_time(text) -> float      how long say() shows a line
##   clear_lines()
##   card(lines, typed, side)      the ledger card ("c" centred, "l" lower left); card_hide()
##   bars(on)                      letterbox
##   black(alpha, secs)            blackout (0 = clear), eased
##   flash(color, secs)            a flash that fades
##   big(text, secs)               two or three huge words in the middle
##   note(text, secs)              a small centred line (titles, notices)
##   loss(text)                    add a line to the list of what was lost
##   hint(text)                    bottom right, e.g. "Hold B: skip"

const S := preload("res://scripts/prologue/script.gd")
const TEAL := Color(0.45, 0.95, 0.9)
const LEDGER := Color(0.62, 1.0, 0.72)
const TYPE_RATE := 46.0        # ledger characters a second

var font: Font
var _lines: Array = []         # [{who, text, t, len}]
var _line_t := 0.0             # time the front line has been up
var _card: Array = []
var _card_n := 0.0
var _card_typed := true
var _card_a := 0.0             # eased alpha
var _card_on := false
var _card_side := "c"          # "c" centred (over black), "l" lower left (over a shot)
var _bars := 0.0
var _bars_to := 0.0
var _black := 0.0
var _black_from := 0.0
var _black_to := 0.0
var _black_t := 1.0
var _black_len := 0.0
var _flash := Color(0, 0, 0, 0)
var _flash_t := 0.0
var _flash_len := 1.0
var _big := ""
var _big_t := 0.0
var _big_len := 1.0
var _note := ""
var _note_t := 0.0
const LOSS_LIFE := 7.0
var _losses: Array = []        # [{text, t}]
var _hint := ""
var _time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font

# ---------------------------------------------------------------- API
static func line_time(text: String) -> float:
	return clampf(1.5 + text.length() * 0.055, 2.4, 7.5)

func say(who: String, text: String, secs := 0.0) -> void:
	_lines.append({"who": who, "text": text, "len": secs if secs > 0.0 else line_time(text)})
	if _lines.size() == 1:
		_line_t = 0.0

func clear_lines() -> void:
	_lines.clear()
	_line_t = 0.0

func talking() -> bool:
	return not _lines.is_empty()

func card(lines: Array, typed := true, side := "c") -> void:
	_card_side = side
	_card = lines.duplicate()
	_card_n = 0.0 if typed else 100000.0
	_card_typed = typed
	_card_on = true

func card_hide() -> void:
	_card_on = false

func card_done() -> bool:
	var n := 0
	for l: String in _card:
		n += l.length()
	return _card_n >= n

func bars(on: bool) -> void:
	_bars_to = 1.0 if on else 0.0

func black(alpha: float, secs := 0.0) -> void:
	_black_from = _black
	_black_to = alpha
	_black_len = secs
	_black_t = 0.0
	if secs <= 0.0:
		_black = alpha
		_black_t = 1.0

func is_black() -> bool:
	return _black > 0.99

func flash(color: Color, secs := 0.6) -> void:
	_flash = color
	_flash_t = secs
	_flash_len = maxf(secs, 0.01)

func big(text: String, secs := 3.0) -> void:
	_big = text
	_big_t = secs
	_big_len = maxf(secs, 0.01)

func note(text: String, secs := 3.5) -> void:
	_note = text
	_note_t = secs

func loss(text: String) -> void:
	_losses.append({"text": text, "t": 0.0})

func hint(text: String) -> void:
	_hint = text

## Everything off at once (a scene was skipped, or the game is leaving).
func reset() -> void:
	clear_lines()
	_card_on = false
	_big_t = 0.0
	_note_t = 0.0
	_flash_t = 0.0
	_hint = ""

# ---------------------------------------------------------------- frame
func _process(delta: float) -> void:
	size = get_viewport_rect().size
	var g := Game.inst
	# The pause menu and the map draw under this layer: step aside for them.
	var hidden: bool = g != null and (g.pause_view.visible or g.map_view.visible)
	visible = not hidden
	if get_tree().paused:
		queue_redraw()
		return
	_time += delta
	if not _lines.is_empty():
		_line_t += delta
		if _line_t >= float(_lines[0].len):
			_lines.pop_front()
			_line_t = 0.0
	if _card_on:
		_card_n += delta * TYPE_RATE
	_card_a = move_toward(_card_a, 1.0 if _card_on else 0.0, delta * 2.5)
	_bars = move_toward(_bars, _bars_to, delta * 2.2)
	if _black_t < 1.0:
		_black_t = minf(_black_t + delta / maxf(_black_len, 0.001), 1.0)
		_black = lerpf(_black_from, _black_to, smoothstep(0.0, 1.0, _black_t))
	_flash_t = maxf(_flash_t - delta, 0.0)
	_big_t = maxf(_big_t - delta, 0.0)
	_note_t = maxf(_note_t - delta, 0.0)
	for l in _losses:
		l.t += delta
	while not _losses.is_empty() and float(_losses[0].t) > LOSS_LIFE:
		_losses.pop_front()
	queue_redraw()

func _txt(pos: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, px, col)

func _wrap(text: String, px: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" "):
		var next := word if cur == "" else cur + " " + word
		if font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out

func _draw() -> void:
	var sz := size
	var c := sz / 2.0
	if _black > 0.001:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, _black))
	if _flash_t > 0.0:
		var k := _flash_t / _flash_len
		draw_rect(Rect2(Vector2.ZERO, sz), Color(_flash.r, _flash.g, _flash.b, _flash.a * k * k))
	var bar_h := sz.y * 0.115 * smoothstep(0.0, 1.0, _bars)
	if bar_h > 0.5:
		draw_rect(Rect2(0, 0, sz.x, bar_h), Color.BLACK)
		draw_rect(Rect2(0, sz.y - bar_h, sz.x, bar_h), Color.BLACK)
	# ---- the ledger card: left of centre, typed line by line ----
	if _card_a > 0.01 and not _card.is_empty():
		var w := minf(sz.x * 0.62, 760.0)
		var h := 74.0 + _card.size() * 30.0
		var r := Rect2(c.x - w / 2.0, c.y - h / 2.0, w, h)
		if _card_side == "l":
			w = minf(w, sz.x * 0.5)
			r = Rect2(sz.x * 0.04, sz.y * 0.86 - h, w, h)
		draw_rect(r, Color(0.01, 0.05, 0.04, 0.86 * _card_a))
		draw_rect(r, Color(LEDGER, 0.7 * _card_a), false, 1.5)
		draw_rect(Rect2(r.position, Vector2(w, 34)), Color(LEDGER, 0.16 * _card_a))
		_txt(r.position + Vector2(18, 24), S.LEDGER_TITLE, 17, Color(LEDGER, _card_a))
		var left := int(_card_n)
		var y := r.position.y + 66.0
		for i in _card.size():
			var l: String = _card[i]
			if left <= 0:
				break
			var shown := l.substr(0, left)
			left -= l.length()
			var head := i == 0
			_txt(Vector2(r.position.x + 22, y), shown, 22 if head else 19, Color(LEDGER, _card_a) if head else Color(0.86, 0.96, 0.88, _card_a))
			if left <= 0 and _card_typed and fmod(_time, 0.5) < 0.25:
				var tw := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 22 if head else 19).x
				draw_rect(Rect2(r.position.x + 26 + tw, y - 16, 9, 18), Color(LEDGER, 0.9 * _card_a))
			y += 30.0
	# ---- the big words ----
	if _big_t > 0.0:
		var a := clampf(minf((_big_len - _big_t) / 0.5, _big_t / 0.9), 0.0, 1.0)
		var px := int(clampf(sz.y * 0.12, 48.0, 96.0))
		var jit := Vector2(sin(_time * 31.0), cos(_time * 27.0)) * 1.6
		_txt(Vector2(0, c.y - sz.y * 0.16) + jit + Vector2(3, 3), _big, px, Color(0, 0, 0, 0.7 * a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, c.y - sz.y * 0.16) + jit, _big, px, Color(S.COLORS[S.KING], a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	# ---- a small centred notice ----
	if _note_t > 0.0:
		var a := clampf(_note_t, 0.0, 1.0)
		_txt(Vector2(0, sz.y * 0.24 + 2), _note, 26, Color(0, 0, 0, 0.6 * a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, sz.y * 0.24), _note, 26, Color(0.96, 0.9, 0.78, a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	# ---- what the fire took ----
	# High on the screen: the ledger card takes the centre a moment later.
	var ly := sz.y * 0.11
	for l in _losses:
		var a := clampf(float(l.t) / 0.25, 0.0, 1.0) * clampf(LOSS_LIFE - float(l.t), 0.0, 1.0)
		_txt(Vector2(0, ly + 1.5), str(l.text), 21, Color(0, 0, 0, 0.6 * a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, ly), str(l.text), 21, Color(1.0, 0.32, 0.2, a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		ly += 27.0
	# ---- the spoken line ----
	if not _lines.is_empty():
		var l: Dictionary = _lines[0]
		var a := clampf(minf(_line_t / 0.2, (float(l.len) - _line_t) / 0.3), 0.0, 1.0)
		var w := minf(sz.x * 0.78, 860.0)
		var rows := _wrap(str(l.text), 21, w - 44.0)
		var h := 44.0 + rows.size() * 27.0
		var base := sz.y - 28.0 - 160.0 if bar_h < 1.0 else sz.y - bar_h - 14.0
		var r := Rect2(c.x - w / 2.0, base - h, w, h)
		var col: Color = S.COLORS.get(l.who, TEAL)
		draw_rect(r, Color(0.02, 0.04, 0.06, 0.8 * a))
		draw_rect(Rect2(r.position, Vector2(4, h)), Color(col, a))
		_txt(r.position + Vector2(20, 24), str(l.who), 15, Color(col, a))
		var y := r.position.y + 52.0
		for row in rows:
			_txt(Vector2(r.position.x + 20, y), row, 21, Color(0.95, 0.96, 0.97, a))
			y += 27.0
	if _hint != "":
		_txt(Vector2(0, sz.y - 22), _hint, 14, Color(0.8, 0.84, 0.88, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 30)
