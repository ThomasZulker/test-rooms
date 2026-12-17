class_name HudSkin
## The look of the HUD and the menu screens in one place: every colour, font
## and optional texture they use. Screens read HudSkin.current() when they
## start and never hard-code a colour.
##
## Art changes the look without touching engine code: if
## res://scripts/art/hud_skin.gd exists and has
##     static func skin() -> Dictionary
## its values replace the defaults below, key by key. Fonts and textures may
## be given as resources or as res:// paths; colours as Color or "#rrggbbaa".
## Unknown keys and wrong types are skipped with a warning. Every key is
## described in docs/ENGINE.md, "HUD skin".

const ART := "res://scripts/art/hud_skin.gd"

const DEFAULTS := {
	# ---- fonts (null = the engine's fallback font)
	"font": null,                 # labels, messages, body text
	"font_num": null,             # numbers: energy, missiles, timer
	"font_title": null,           # headings: scan title, menu titles
	"font_scale": 1.0,            # multiplies every text size
	# ---- colours
	"main": Color(0.45, 0.95, 0.9),             # the visor's own colour: frame, energy, reticle, selection
	"text": Color(0.88, 0.95, 0.95),            # body text
	"dim": Color(0.56, 0.72, 0.74),             # small labels, secondary text
	"accent": Color(1.0, 0.76, 0.42),           # speaker names, headings inside panels
	"warn": Color(1.0, 0.62, 0.18),             # warnings, timer, out of range, changed values
	"danger": Color(1.0, 0.28, 0.2),            # low energy, no missiles, the last 30 seconds
	"lock": Color(1.0, 0.56, 0.16),             # lock-on ring and candidate brackets
	"scan": Color(0.4, 0.7, 1.0),               # scan visor: zone, brackets, bar, result panel
	"scan_tint": Color(0.15, 0.35, 0.8, 0.12),  # wash over the view in the scan visor
	"scan_marker": Color(1.0, 0.6, 0.15),       # ordinary scan point
	"scan_critical": Color(1.0, 0.25, 0.2),     # scan point that does something
	"ball": Color(1.0, 0.62, 0.2),              # morph ball meters
	"message": Color(0.78, 1.0, 0.88),          # the message / room name line
	"panel_bg": Color(0.02, 0.07, 0.1, 0.62),   # plate behind each HUD cluster
	"panel_border": Color(0.45, 0.95, 0.9, 0.3),
	"frame": Color(0.45, 0.95, 0.9, 0.34),      # helmet frame lines
	"hurt": Color(1.0, 0.14, 0.05),             # flash when hit
	"drain": Color(1.0, 0.5, 0.1),              # pulse at the screen edge while heat or acid drains
	"shade": Color(0.01, 0.03, 0.05, 0.9),      # backdrop of the pause screen, map and title
	"door_beam": Color(0.3, 0.65, 1.0),         # map: door any beam opens
	"door_missile": Color(1.0, 0.5, 0.15),      # map: door that needs a missile
	"vignette": 0.3,                            # darkness of the helmet edge, 0 = none
	# ---- textures (null = drawn in code)
	"tex_frame": null,            # helmet frame, stretched over the whole view, sways with the helmet
	"tex_reticle": null,          # idle reticle, drawn centred at its own size, tinted "main"
	"tex_lock": null,             # lock-on ring, centred on the target, scaled to the ring, tinted "lock"
}

static var _current := {}

## The skin in use: the defaults with the art file's values on top. Built once.
static func current() -> Dictionary:
	if _current.is_empty():
		_current = overlay(DEFAULTS, _art())
	return _current

## Forget the cached skin (after the art file changed).
static func reload() -> void:
	_current = {}

static func _art() -> Dictionary:
	if not ResourceLoader.exists(ART):
		return {}
	var scr = load(ART)
	if not (scr is Script):
		return {}
	for m: Dictionary in scr.get_script_method_list():
		if m.name == "skin":
			var d = scr.call("skin")
			if d is Dictionary:
				return d
			push_warning("HudSkin: skin() in %s must return a Dictionary" % ART)
	return {}

## base with the values of over on top. Paths are loaded, types are checked.
static func overlay(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in over:
		if not base.has(k):
			push_warning("HudSkin: unknown key '%s'" % k)
			continue
		var v = over[k]
		var was = DEFAULTS.get(k)
		var ok := false
		if str(k).begins_with("tex_"):
			if v is String:
				v = load(v) if ResourceLoader.exists(v) else false
			ok = v == null or v is Texture2D
		elif was == null:      # a font
			if v is String:
				v = load(v) if ResourceLoader.exists(v) else false
			ok = v == null or v is Font
		elif was is Color:
			if v is String and Color.html_is_valid(v):
				v = Color.html(v)
			ok = v is Color
		elif was is float:
			ok = v is float or v is int
			if ok:
				v = float(v)
		if ok:
			out[k] = v
		else:
			push_warning("HudSkin: bad value for '%s'" % k)
	return out

## A font of the skin; "font" (and then the engine's fallback) stands in for a missing one.
static func font_of(skin: Dictionary, key := "font") -> Font:
	var f = skin.get(key)
	if f is Font:
		return f
	f = skin.get("font")
	return f if f is Font else ThemeDB.fallback_font

## A flat panel look. cut: size of the cut corners (top left and bottom right).
static func box(bg: Color, border: Color, border_w := 1, cut := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.corner_detail = 1
	sb.corner_radius_top_left = cut
	sb.corner_radius_bottom_right = cut
	sb.anti_aliasing = cut > 0
	return sb
