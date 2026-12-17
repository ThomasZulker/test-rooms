## Shared drawing for the menu screens (pause, map, title): button hints and
## the screen backdrop. Colours and fonts come from HudPlain.

static var _pills := {}

static func _pill(col: Color) -> StyleBoxFlat:
	if not _pills.has(col):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col, 0.12)
		sb.border_color = col
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(64)
		sb.anti_aliasing = true
		_pills[col] = sb
	return _pills[col]

## What to press for a menu job on the device in use. kind: ok, back, adjust,
## move, zoom_in, zoom_out, map, pause.
static func key(kind: String) -> String:
	if Controls.using_pad or Controls.touch_active:
		match kind:
			"ok": return "A"
			"back": return "B"
			"adjust": return "<>"
			"move": return "STICK"
			"zoom_out": return "LT"
			"zoom_in": return "RT"
			"map": return "RB"
			"pause": return "START"
	match kind:
		"ok": return "ENTER"
		"back": return "SPACE"
		"adjust": return "<>"
		"move": return "WASD"
		"zoom_out": return "SHIFT"
		"zoom_in": return "F"
		"map": return "M"
		"pause": return "ESC"
	return kind

## One button shape with its name in it. "<>" draws two arrows. Returns its width.
static func glyph(ci: CanvasItem, font: Font, pos: Vector2, name: String, col: Color, px := 15) -> float:
	var h := px + 10.0
	var arrows := name == "<>"
	var tw := 22.0 if arrows else font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var w := maxf(h, tw + 16.0)
	var r := Rect2(pos.x, pos.y - h * 0.5, w, h)
	ci.draw_style_box(_pill(col), r)
	if arrows:
		var c := r.get_center()
		for s: float in [-1.0, 1.0]:
			var tip := c + Vector2(s * 10.0, 0)
			ci.draw_line(tip, tip + Vector2(-s * 6.0, -5.0), col, 2.0, true)
			ci.draw_line(tip, tip + Vector2(-s * 6.0, 5.0), col, 2.0, true)
	else:
		ci.draw_string(font, Vector2(r.position.x, pos.y + px * 0.36), name, HORIZONTAL_ALIGNMENT_CENTER, w, px, col)
	return w

## A row of hints, "(A) Select  (B) Back", ending at right.x, centred on right.y.
## items: [[key name, label], ...]
static func hints(ci: CanvasItem, font: Font, right: Vector2, items: Array, col: Color, text_col: Color, px := 15) -> void:
	var h := px + 10.0
	var total := 0.0
	for it: Array in items:
		var arrows: bool = it[0] == "<>"
		var gw := maxf(h, (22.0 if arrows else font.get_string_size(it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 16.0)
		total += gw + 8.0 + font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0
	var x := right.x - total + 26.0
	for it: Array in items:
		x += glyph(ci, font, Vector2(x, right.y), it[0], col, px) + 8.0
		ci.draw_string(font, Vector2(x, right.y + px * 0.36), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, text_col)
		x += font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0

## The dark backdrop of a full screen page with its corner marks.
static func backdrop(ci: CanvasItem, size: Vector2, shade: Color, line: Color) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), shade)
	var f := 20.0
	var l := 46.0
	var col := Color(line, 0.45)
	for k: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var o := Vector2(f if k.x > 0 else size.x - f, f if k.y > 0 else size.y - f)
		ci.draw_line(o, o + Vector2(l * k.x, 0), col, 2.0)
		ci.draw_line(o, o + Vector2(0, l * k.y), col, 2.0)

## Seconds as h:mm:ss.
static func clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
