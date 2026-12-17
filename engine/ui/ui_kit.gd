## Shared by every screen (HUD, pause, map, title): which HUD look is chosen,
## the art team's skin when its files are there, the palette the screens draw
## with, and the pieces they have in common (panels, rules, button hints).
##
## The art skin (class HudSkin, scripts/art/hud_skin.gd) is reached through
## art(), never by name, so every screen still loads and draws in the plain
## look when that file or its assets are missing.

const ART_SCRIPT := "res://scripts/art/hud_skin.gd"
const ART_FILES := [
	"res://assets/art2/hud/hud_atlas.png",
	"res://assets/art2/hud/visor_glass.png",
	"res://assets/art2/hud/panel_info.png",
	"res://assets/art2/hud/panel_tip.png",
	"res://assets/art2/hud/visor_frame_top.png",
	"res://assets/art2/hud/visor_frame_bottom.png",
	"res://assets/art2/hud/visor_frame_side_top.png",
	"res://assets/art2/hud/visor_frame_side_bottom.png",
	"res://assets/art2/hud/fonts/Rajdhani-SemiBold.ttf",
	"res://assets/art2/hud/fonts/ShareTechMono-Regular.ttf",
	"res://assets/art2/shaders/visor_glass.gdshader",
	"res://assets/art2/shaders/visor_element.gdshader",
]
const ART_META := "res://assets/art2/hud/hud_atlas.json"
const HINT_PX := 20

static var _art: GDScript
static var _art_checked := false
static var _art_off := false
static var _palette := {}
static var _plain := false
static var _plain_loaded := false
static var _pills := {}
static var _flat := {}

# ---------------------------------------------------------------- the art skin
## The art team's HudSkin script, or null when it or one of its files is
## missing (then everything draws in the plain look).
static func art() -> GDScript:
	if _art_off:
		return null
	if not _art_checked:
		_art_checked = true
		var ok := ResourceLoader.exists(ART_SCRIPT) and FileAccess.file_exists(ART_META)
		for f: String in ART_FILES:
			ok = ok and ResourceLoader.exists(f)
		if ok:
			_art = load(ART_SCRIPT) as GDScript
	return _art

## Tests: behave as if the art files were missing (true) or look again (false).
static func set_art_off(off: bool) -> void:
	_art_off = off
	_palette = {}

## Colours and fonts for every screen: HudPlain's defaults, with the art
## skin's fonts and colours on top while it is there.
static func palette() -> Dictionary:
	if _palette.is_empty():
		var a := art()
		if a == null:
			_palette = HudPlain.use({})
		else:
			_palette = HudPlain.use({
				"font": a.font("ui"), "font_num": a.font("ui"), "font_title": a.font("ui"), "font_body": a.font("mono"),
				"font_scale": 1.2,
				"main": a.NORMAL, "text": a.TEXT, "dim": Color(0.5, 0.78, 0.88), "accent": a.GOLD,
				"warn": a.WARN, "danger": a.DANGER, "lock": a.WARN, "scan": a.SCAN,
				"scan_tint": Color(a.SCAN, 0.1), "scan_marker": a.WARN, "scan_critical": a.DANGER,
				"ball": a.WARN, "message": a.TEXT,
				"panel_bg": Color(0.012, 0.05, 0.07, 0.72), "panel_border": Color(a.NORMAL, 0.35),
				"frame": Color(a.GOLD, 0.4), "hurt": a.DANGER, "drain": a.WARN,
				"shade": Color(0.004, 0.02, 0.032, 0.92),
			})
	return _palette

# ---------------------------------------------------------------- the HUD look setting
## True when the player chose the plain HUD ("Visor: Plain"). Kept in the
## settings file (Controls.settings_file, user://settings.cfg), section
## "video", key "hud_plain". Read once, on first use.
static func hud_plain() -> bool:
	if not _plain_loaded:
		_plain_loaded = true
		_plain = false
		var cfg := ConfigFile.new()
		if cfg.load(Controls.settings_file) == OK:
			_plain = bool(cfg.get_value("video", "hud_plain", false))
	return _plain

static func set_hud_plain(on: bool) -> void:
	_plain_loaded = true
	_plain = on
	var cfg := ConfigFile.new()
	cfg.load(Controls.settings_file)
	cfg.set_value("video", "hud_plain", on)
	cfg.save(Controls.settings_file)

## Forget what was read: the next hud_plain() reads the settings file again.
static func reload_settings() -> void:
	_plain_loaded = false

## Choose the look and switch the running HUD (if a game is on) to it.
static func choose_hud_plain(on: bool) -> void:
	set_hud_plain(on)
	if Game.inst and Game.inst.hud and Game.inst.hud.has_method("set_look"):
		Game.inst.hud.set_look("plain" if on else "visor")

## What the Options row and the title button say.
static func hud_look_name() -> String:
	return "PLAIN" if (hud_plain() or art() == null) else "FULL"

# ---------------------------------------------------------------- pieces
static func _flat_box(bg: Color, border: Color, cut: int) -> StyleBoxFlat:
	var key := [bg, border, cut]
	if not _flat.has(key):
		_flat[key] = HudPlain.box(bg, border, 1, cut)
	return _flat[key]

## A panel behind a block of text. lit: the panel the pad is working in.
static func pane(ci: CanvasItem, r: Rect2, lit := false) -> void:
	var a := art()
	var p := palette()
	if a == null:
		ci.draw_style_box(_flat_box(p.panel_bg, p.main if lit else p.panel_border, 16), r)
		return
	a.draw_panel(ci, "info", r, Color(1, 1, 1, 1.0 if lit else 0.8))
	var gold: Color = p.accent
	a.sprite(ci, "corner", r.position + Vector2(3, 3), Color(gold, 1.0 if lit else 0.7))
	a.sprite(ci, "corner", r.end - Vector2(3, 3), Color(gold, 1.0 if lit else 0.7), PI)

## A strip along the bottom of a screen (legend, hints).
static func strip(ci: CanvasItem, r: Rect2) -> void:
	var a := art()
	var p := palette()
	if a == null:
		ci.draw_style_box(_flat_box(p.panel_bg, p.panel_border, 10), r)
	else:
		a.draw_panel(ci, "tip", r)

## The highlight of the chosen row of a list.
static func select(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var a := art()
	if a == null:
		ci.draw_style_box(_flat_box(Color(col, 0.13), Color(col, 0.0), 8), r)
		ci.draw_rect(Rect2(r.position.x, r.position.y + 8.0, 4.0, r.size.y - 8.0), col)
		return
	a.draw_chip(ci, "solid", r, Color(col, 0.14))
	a.draw_chip(ci, "line", r, Color(col, 0.85))
	a.sprite(ci, "chevron", Vector2(r.position.x + 16.0, r.get_center().y), col)

## The rule under a screen title: an engraved ruler, then a thin line.
static func rule(ci: CanvasItem, from: Vector2, to_x: float, col: Color, main: Color) -> void:
	var a := art()
	if a == null:
		ci.draw_line(from, Vector2(to_x, from.y), Color(main, 0.25), 1.0)
		ci.draw_line(from, from + Vector2(120, 0), main, 3.0)
		return
	a.ruler(ci, from, from + Vector2(140.0, 0.0), col, 7.0, 5, 1.0)
	a.line(ci, from + Vector2(140.0, 0.0), Vector2(to_x, from.y), Color(col, 0.55))

## A thin dividing line inside a panel.
static func divider(ci: CanvasItem, a_: Vector2, b_: Vector2, col: Color) -> void:
	var a := art()
	if a == null:
		ci.draw_line(a_, b_, Color(col, 0.25), 1.0)
	else:
		a.line(ci, a_, b_, Color(col, 0.4))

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

static func _glyph_w(font: Font, name: String, px: int) -> float:
	var h := px + 10.0
	var tw := 22.0 if name == "<>" else font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return maxf(h, tw + 18.0)

## One button shape with its name in it. "<>" draws two arrows. pos is the
## left end of its middle line. Returns its width.
static func glyph(ci: CanvasItem, font: Font, pos: Vector2, name: String, col: Color, px := HINT_PX) -> float:
	var h := px + 10.0
	var w := _glyph_w(font, name, px)
	var r := Rect2(pos.x, pos.y - h * 0.5, w, h)
	var a := art()
	if a == null:
		ci.draw_style_box(_pill(col), r)
	else:
		a.draw_chip(ci, "solid", r, Color(col, 0.14))
		a.draw_chip(ci, "line", r, col)
	if name == "<>":
		var c := r.get_center()
		for s: float in [-1.0, 1.0]:
			var tip := c + Vector2(s * 10.0, 0)
			ci.draw_line(tip, tip + Vector2(-s * 6.0, -5.0), col, 2.0, true)
			ci.draw_line(tip, tip + Vector2(-s * 6.0, 5.0), col, 2.0, true)
	else:
		ci.draw_string(font, Vector2(r.position.x, pos.y + px * 0.34), name, HORIZONTAL_ALIGNMENT_CENTER, w, px, col)
	return w

## A row of hints, "(A) Select  (B) Back", ending at right.x, centred on right.y.
## items: [[key name, label], ...]
static func hints(ci: CanvasItem, font: Font, right: Vector2, items: Array, col: Color, text_col: Color, px := HINT_PX) -> void:
	var total := 0.0
	for it: Array in items:
		total += _glyph_w(font, it[0], px) + 8.0 + font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0
	var x := right.x - total + 26.0
	for it: Array in items:
		x += glyph(ci, font, Vector2(x, right.y), it[0], col, px) + 8.0
		ci.draw_string(font, Vector2(x, right.y + px * 0.34), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, text_col)
		x += font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0

## How wide a row of hints is.
static func hints_width(font: Font, items: Array, px := HINT_PX) -> float:
	var total := 0.0
	for it: Array in items:
		total += _glyph_w(font, it[0], px) + 8.0 + font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0
	return total - 26.0

## The dark backdrop of a full screen page with its corner marks.
static func backdrop(ci: CanvasItem, size: Vector2, shade: Color, line: Color) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), shade)
	corners(ci, size, line)

## The four corner marks of a full screen page.
static func corners(ci: CanvasItem, size: Vector2, line: Color) -> void:
	var a := art()
	var f := 20.0
	if a != null:
		var gold: Color = palette().accent
		a.sprite(ci, "corner", Vector2(f + 16.0, f + 16.0), Color(gold, 0.8))
		a.sprite(ci, "corner", Vector2(size.x - f - 16.0, f + 16.0), Color(gold, 0.8), PI * 0.5)
		a.sprite(ci, "corner", Vector2(size.x - f - 16.0, size.y - f - 16.0), Color(gold, 0.8), PI)
		a.sprite(ci, "corner", Vector2(f + 16.0, size.y - f - 16.0), Color(gold, 0.8), -PI * 0.5)
		return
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
