extends Control
## The prologue's own layer over the visor (v3: SILENT). The letterbox of a
## scene, blackouts and flashes, a small notice, and the list of what the
## blast broke. Nothing here speaks: Tom's rule after the v29 playtest is
## that nobody talks to the player, so the comms box, the bounty ledger card
## and the big words of v2 are gone. A notice is the suit's own readout
## ("HULL LOST"), never a voice.
##
##   bars(on)             letterbox
##   black(alpha, secs)   blackout (0 = clear), eased; is_black()
##   flash(color, secs)   a flash that fades
##   note(text, secs)     a small centred line
##   loss(text)           add a line to the list of what was lost
##   hint(text)           bottom right, e.g. "Hold B: skip"
##   reset()              notices, flashes and the hint off at once

const LOSS_LIFE := 7.0

var font: Font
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
var _note := ""
var _note_t := 0.0
var _losses: Array = []        # [{text, t}]
var _hint := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font

# ---------------------------------------------------------------- API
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

func note(text: String, secs := 3.5) -> void:
	_note = text
	_note_t = secs

func loss(text: String) -> void:
	_losses.append({"text": text, "t": 0.0})

func losses() -> int:
	return _losses.size()

func hint(text: String) -> void:
	_hint = text

## Everything but the blackout and the bars off at once (a scene was skipped).
func reset() -> void:
	_note_t = 0.0
	_flash_t = 0.0
	_losses.clear()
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
	_bars = move_toward(_bars, _bars_to, delta * 2.2)
	if _black_t < 1.0:
		_black_t = minf(_black_t + delta / maxf(_black_len, 0.001), 1.0)
		_black = lerpf(_black_from, _black_to, smoothstep(0.0, 1.0, _black_t))
	_flash_t = maxf(_flash_t - delta, 0.0)
	_note_t = maxf(_note_t - delta, 0.0)
	for l in _losses:
		l.t += delta
	while not _losses.is_empty() and float(_losses[0].t) > LOSS_LIFE:
		_losses.pop_front()
	queue_redraw()

func _txt(pos: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, px, col)

func _draw() -> void:
	var sz := size
	if _black > 0.001:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, _black))
	if _flash_t > 0.0:
		var k := _flash_t / _flash_len
		draw_rect(Rect2(Vector2.ZERO, sz), Color(_flash.r, _flash.g, _flash.b, _flash.a * k * k))
	var bar_h := sz.y * 0.115 * smoothstep(0.0, 1.0, _bars)
	if bar_h > 0.5:
		draw_rect(Rect2(0, 0, sz.x, bar_h), Color.BLACK)
		draw_rect(Rect2(0, sz.y - bar_h, sz.x, bar_h), Color.BLACK)
	# ---- a small centred notice ----
	if _note_t > 0.0:
		var a := clampf(_note_t, 0.0, 1.0)
		_txt(Vector2(0, sz.y * 0.24 + 2), _note, 26, Color(0, 0, 0, 0.6 * a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, sz.y * 0.24), _note, 26, Color(0.96, 0.9, 0.78, a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	# ---- what the blast broke: the suit's own damage list, in the middle ----
	var ly := sz.y * 0.36
	for l in _losses:
		var a := clampf(float(l.t) / 0.25, 0.0, 1.0) * clampf(LOSS_LIFE - float(l.t), 0.0, 1.0)
		_txt(Vector2(0, ly + 1.5), str(l.text), 22, Color(0, 0, 0, 0.6 * a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, ly), str(l.text), 22, Color(1.0, 0.32, 0.2, a), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		ly += 29.0
	if _hint != "":
		_txt(Vector2(0, sz.y - 22), _hint, 14, Color(0.8, 0.84, 0.88, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 30)
