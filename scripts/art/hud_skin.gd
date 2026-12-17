class_name HudSkin
## The Hunter's visor: the look of the HUD (CLAUDE PROPOSAL until Tom approves).
##
## This file holds NO game logic. It is the skin the HUD script draws with:
##   - colours, fonts, the icon atlas, panel styles
##   - the arc layout (where things sit on the curved glass)
##   - factories for the two nodes of the helmet itself:
##         HudSkin.glass()   one full-screen ColorRect: the glass (tint, dust,
##                           reflection, damage / low energy / scan / alarm / charge)
##         HudSkin.frame()   the inside of the helmet rim round the screen edge
##   - draw_* helpers: call them from a Control's _draw() and pass `self`
##
## Layout is in REFERENCE pixels (1280x720, the project's canvas size; the
## window stretch mode canvas_items scales it to the screen). Every helper takes
## the Control's real `size`, so wider or taller screens just get more glass.
##
## Art: tools/art2/tex_hud.py  ->  assets/art2/hud/.  Demo of every piece:
## tools/art2/hud_preview.tscn (read tools/art2/hud_preview.gd, copy from it).
##
## Identity: three-fold shapes (the arm cannon's three plates), slanted strands
## (its coil), engraved rulers. Cyan light for information, thin gold for
## structure, amber / red-orange for danger. Nothing here is taken from another
## game's HUD.

const DIR := "res://assets/art2/hud/"
const GLASS_SHADER := "res://assets/art2/shaders/visor_glass.gdshader"
const ELEMENT_SHADER := "res://assets/art2/shaders/visor_element.gdshader"
const REF := Vector2(1280.0, 720.0)

# ---- colours ---------------------------------------------------------------
const NORMAL := Color("4fe3ff")              ## information: the Hunter's cyan
const TEXT := Color("d9f7ff")                ## numerals and body text (cyan-white)
const DIM := Color(0.31, 0.89, 1.0, 0.38)    ## empty segments, inactive marks
const GOLD := Color("ecc572")                ## structure: labels, brackets, rules
const WARN := Color("ffb14a")                ## amber: caution, lock-on, new scan
const DANGER := Color("ff5a36")              ## red-orange: low energy, hazard, action
const SCAN := Color("93b4ff")                ## scan visor line work (cooler than NORMAL)
const SHADOW := Color(0.0, 0.02, 0.04, 0.5)      ## dark halo that keeps the display readable on white
const PANEL_FILL := Color(0.012, 0.05, 0.07, 0.6)

# ---- fonts -----------------------------------------------------------------
# Rajdhani SemiBold: numbers and labels. Share Tech Mono: data text. Both SIL OFL
# (licences next to the files). Sizes in reference px; nothing the player must
# read is under 20.
const PX_TIMER := 58
const PX_ENERGY := 50
const PX_COUNT := 38
const PX_TITLE := 34
const PX_HEAD := 30
const PX_BODY := 21
const PX_TIP := 23
const PX_LABEL := 17
const PX_SMALL := 15

# ---- arc layout ------------------------------------------------------------
# Two big circles stand for the curve of the glass: gauges along the top sit on
# an arc that drops toward the corners, the bottom row on one that rises. A
# widget is placed by its distance from the screen centre along the arc and is
# rotated to the arc's tangent there (about 6 degrees in the corners).
enum { TOP, BOTTOM }
const ARC_RADIUS := 5200.0
const ARC_TOP_Y := 30.0        ## the top arc at the centre line, px below the top edge
const ARC_BOTTOM_Y := 34.0     ## the bottom arc at the centre line, px above the bottom edge
const SIDE_INSET := 64.0       ## corner widgets start this far from the left / right edge

const TANK := 100              ## energy per reserve tank (0..99 shown as the number)
const ENERGY_SEGS := 20        ## strands in the energy bar
const SEG_PITCH := 8.0

static var _meta := {}
static var _atlas: Texture2D
static var _fonts := {}
static var _icons := {}
static var _boxes := {}
static var _base := Transform2D.IDENTITY


## Transform of a point on a glass arc: origin on the arc `dx` px right of the
## screen centre (negative = left), x axis along the arc, y axis down the glass.
static func on_arc(size: Vector2, band: int, dx: float) -> Transform2D:
	var sag := ARC_RADIUS - sqrt(ARC_RADIUS * ARC_RADIUS - dx * dx)
	var ang := asin(dx / ARC_RADIUS)
	if band == TOP:
		return Transform2D(ang, Vector2(size.x * 0.5 + dx, ARC_TOP_Y + sag))
	return Transform2D(-ang, Vector2(size.x * 0.5 + dx, size.y - ARC_BOTTOM_Y - sag))


## Arc transforms of the two corner clusters (energy on the left, weapons on the right).
static func left_anchor(size: Vector2) -> Transform2D:
	return on_arc(size, TOP, -(size.x * 0.5 - SIDE_INSET))


static func right_anchor(size: Vector2) -> Transform2D:
	return on_arc(size, TOP, size.x * 0.5 - SIDE_INSET)


# ---- resources -------------------------------------------------------------
static func meta() -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open(DIR + "hud_atlas.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		_meta = d if d is Dictionary else {"scale": 2.0, "icons": {}}
	return _meta


static func atlas() -> Texture2D:
	if _atlas == null:
		_atlas = load(DIR + "hud_atlas.png")
	return _atlas


## kind: "ui" (Rajdhani), "mono" (Share Tech Mono), "label" (Rajdhani, letter-spaced
## capitals), "title" (wider spacing still).
static func font(kind := "ui") -> Font:
	if not _fonts.has(kind):
		match kind:
			"mono":
				_fonts[kind] = load(DIR + "fonts/ShareTechMono-Regular.ttf")
			"label", "title":
				var fv := FontVariation.new()
				fv.base_font = font("ui")
				fv.spacing_glyph = 2 if kind == "label" else 5
				_fonts[kind] = fv
			_:
				_fonts[kind] = load(DIR + "fonts/Rajdhani-SemiBold.ttf")
	return _fonts[kind]


static func has_icon(name: String) -> bool:
	return meta().icons.has(name)


## Region of an icon in the atlas, in texels.
static func region(name: String) -> Rect2:
	var r: Array = meta().icons.get(name, [0, 0, 4, 4])
	return Rect2(r[0], r[1], r[2], r[3])


## Size of an icon on the reference canvas.
static func icon_size(name: String) -> Vector2:
	return region(name).size / float(meta().scale)


## An icon as a texture (for TextureRect / Sprite2D nodes). It is white: tint it
## with modulate. Its pixel size is scale x the reference size (see icon_size).
static func icon(name: String) -> AtlasTexture:
	if not _icons.has(name):
		var at := AtlasTexture.new()
		at.atlas = atlas()
		at.region = region(name)
		_icons[name] = at
	return _icons[name]


## 9-slice panel for Control nodes: "info" (scan / logbook / popup) or "tip".
## (draw_panel() draws the same panels from _draw at double resolution.)
static func panel(kind := "info") -> StyleBoxTexture:
	return _box("panel_" + kind, false)


static func _box(name: String, hi: bool) -> StyleBoxTexture:
	var key := name + ("@2" if hi else "")
	if not _boxes.has(key):
		var sb := StyleBoxTexture.new()
		var k := float(meta().scale) if hi else 1.0
		if meta().get("panels", {}).has(name):
			var p: Dictionary = meta().panels[name]
			sb.texture = load(DIR + name + (".png" if hi else "_1x.png"))
			var m: Array = p.margin
			sb.texture_margin_left = m[0] * k
			sb.texture_margin_top = m[1] * k
			sb.texture_margin_right = m[2] * k
			sb.texture_margin_bottom = m[3] * k
			sb.set_expand_margin_all(p.expand * k)
			sb.set_content_margin_all(22.0 * k)
		else:                                   # a chip inside the atlas (always 2x)
			sb.texture = atlas()
			sb.region_rect = region(name)
			var m: Array = meta().slices[name]
			sb.texture_margin_left = m[0]
			sb.texture_margin_top = m[1]
			sb.texture_margin_right = m[2]
			sb.texture_margin_bottom = m[3]
			sb.set_expand_margin_all(4.0 * k)
		_boxes[key] = sb
	return _boxes[key]


## The glass: add it FIRST to the HUD Control (it draws behind the Control's own
## _draw because show_behind_parent is on). Drive it with
##   glass.material.set_shader_parameter("damage" | "low_energy" | "scan" | "charge" | "alarm", 0..1)
##   glass.material.set_shader_parameter("beam_color", Color)
static func glass() -> ColorRect:
	var g := ColorRect.new()
	g.name = "VisorGlass"
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = load(GLASS_SHADER)
	m.set_shader_parameter("glass_tex", load(DIR + "visor_glass.png"))
	g.material = m
	return g


## Optional material for the Control that draws the HUD: white-hot stroke cores.
static func element_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(ELEMENT_SHADER)
	return m


## The helmet rim: add it LAST (it sits in front of the display). Children "LedA"
## and "LedB" are the two status lights in the left cheek: set their modulate.
static func frame() -> Control:
	var root := Control.new()
	root.name = "VisorFrame"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm: Dictionary = meta().get("frame", {"top_h": 88, "bottom_h": 112, "tail_w": 64, "tail_h": 200, "leds": []})
	var tail_x: float = fm.tail_w / REF.x
	for right in [false, true]:
		var x0 := 0.5 if right else 0.0
		var x1 := 1.0 if right else 0.5
		_piece(root, "visor_frame_top", right, x0, x1, 0.0, 0.0, 0.0, fm.top_h)
		_piece(root, "visor_frame_bottom", right, x0, x1, 1.0, 1.0, -fm.bottom_h, 0.0)
		var t0 := 1.0 - tail_x if right else 0.0
		var t1 := 1.0 if right else tail_x
		_piece(root, "visor_frame_side_top", right, t0, t1, 0.0, 0.0, fm.top_h, fm.top_h + fm.tail_h)
		_piece(root, "visor_frame_side_bottom", right, t0, t1, 1.0, 1.0, -fm.bottom_h - fm.tail_h, -fm.bottom_h)
	var cols := [NORMAL, WARN]
	for i in fm.leds.size():
		var led := TextureRect.new()
		led.name = "Led" + "AB"[i]
		led.texture = icon("led")
		led.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		led.mouse_filter = Control.MOUSE_FILTER_IGNORE
		led.modulate = cols[i % 2]
		var ax: float = fm.leds[i][0] / REF.x
		led.anchor_left = ax
		led.anchor_right = ax
		led.anchor_top = 1.0
		led.anchor_bottom = 1.0
		led.offset_left = -13.0
		led.offset_right = 13.0
		led.offset_top = -fm.leds[i][1] - 13.0
		led.offset_bottom = -fm.leds[i][1] + 13.0
		root.add_child(led)
	return root


static func _piece(root: Control, tex: String, flip: bool, ax0: float, ax1: float, ay0: float, ay1: float, top: float, bottom: float) -> void:
	var t := TextureRect.new()
	t.texture = load(DIR + tex + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.flip_h = flip
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.anchor_left = ax0
	t.anchor_right = ax1
	t.anchor_top = ay0
	t.anchor_bottom = ay1
	t.offset_top = top
	t.offset_bottom = bottom
	root.add_child(t)


# ---- drawing primitives ----------------------------------------------------
## Start drawing a widget in the local frame `xf` (from on_arc); end() resets it.
static func begin(ci: CanvasItem, xf := Transform2D.IDENTITY) -> void:
	_base = xf
	ci.draw_set_transform_matrix(xf)


static func end(ci: CanvasItem) -> void:
	begin(ci)


## An atlas icon centred on `pos` (local frame), tinted, optionally turned / scaled / mirrored.
## `shadow` (0..1) first lays the same shape down dark, so the icon keeps an edge on a white wall.
static func sprite(ci: CanvasItem, name: String, pos: Vector2, col := Color.WHITE, rot := 0.0, scale := 1.0, flip_h := false, shadow := 0.0) -> void:
	var r := region(name)
	var sz := r.size / float(meta().scale)
	ci.draw_set_transform_matrix(_base * Transform2D(rot, Vector2(-scale if flip_h else scale, scale), 0.0, pos))
	if shadow > 0.0:
		var k := 1.12
		ci.draw_texture_rect_region(atlas(), Rect2(-sz * 0.5 * k, sz * k), r, Color(SHADOW.r, SHADOW.g, SHADOW.b, shadow * col.a))
	ci.draw_texture_rect_region(atlas(), Rect2(-sz * 0.5, sz), r, col)
	ci.draw_set_transform_matrix(_base)


## A soft dark patch behind a read-out, for scenery that may be bright (lamps, white rooms).
static func smoke(ci: CanvasItem, rect: Rect2, a := 0.5) -> void:
	ci.draw_texture_rect_region(atlas(), rect, region("smoke"), Color(SHADOW.r, SHADOW.g, SHADOW.b, a))


## Text with a dark halo (stays readable over a white wall) and a faint glow.
## `pos` is the left end of the baseline; with `width` >= 0 the text is aligned inside it.
static func text(ci: CanvasItem, s: String, pos: Vector2, px: int, col := TEXT, kind := "ui", align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := font(kind)
	ci.draw_string_outline(f, pos, s, align, width, px, 6, Color(SHADOW, SHADOW.a * col.a))
	ci.draw_string_outline(f, pos, s, align, width, px, 2, Color(col.r, col.g, col.b, 0.2 * col.a))
	ci.draw_string(f, pos, s, align, width, px, col)


static func text_width(s: String, px: int, kind := "ui") -> float:
	return font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Numbers that do not jiggle: every digit gets the width of "0". `anchor` 0 left,
## 0.5 centre, 1 right of the string sits on pos.x. Returns the width drawn.
static func digits(ci: CanvasItem, s: String, pos: Vector2, px: int, col := TEXT, anchor := 0.0) -> float:
	var f := font("ui")
	var cell := f.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var widths: Array[float] = []
	var total := 0.0
	for i in s.length():
		var w := cell if s[i].is_valid_int() else f.get_string_size(s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(w)
		total += w
	var x := pos.x - total * anchor
	for i in s.length():
		var cw := f.get_string_size(s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		text(ci, s[i], Vector2(x + (widths[i] - cw) * 0.5, pos.y), px, col)
		x += widths[i]
	return total


## A thin line with a soft glow under it.
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	ci.draw_line(a, b, Color(col.r, col.g, col.b, col.a * 0.16), w + 3.0, true)
	ci.draw_line(a, b, col, w, true)


## An engraved ruler from a to b: base line plus ticks every `step` px, a longer
## one every `major`. `side` +1 / -1 picks which side the ticks stand on.
## `lit` (0..1) brightens the part of the ruler up to that fraction.
static func ruler(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, step := 7.0, major := 5, side := 1.0, lit := 1.0) -> void:
	var dir := (b - a).normalized()
	var nrm := Vector2(-dir.y, dir.x) * side
	var n := int(round(a.distance_to(b) / step))
	ci.draw_line(a, b, Color(col.r, col.g, col.b, col.a * 0.5), 1.0, true)
	for i in n + 1:
		var p := a + dir * (i * step)
		var big := i % major == 0
		var on := float(i) / maxf(n, 1) <= lit + 0.001
		var k := (0.95 if big else 0.6) * (1.0 if on else 0.35)
		ci.draw_line(p, p + nrm * (6.0 if big else 3.0), Color(col.r, col.g, col.b, col.a * k), 1.0, true)


## 9-slice panel ("info" or "tip") at double resolution. rect in the local frame.
static func draw_panel(ci: CanvasItem, kind: String, rect: Rect2, tint := Color.WHITE) -> void:
	_draw_box(ci, "panel_" + kind, rect, tint)


## Small tintable label plate: "line" (outline) or "solid".
static func draw_chip(ci: CanvasItem, kind: String, rect: Rect2, tint: Color) -> void:
	_draw_box(ci, "chip_" + kind, rect, tint)


static func _draw_box(ci: CanvasItem, name: String, rect: Rect2, tint: Color) -> void:
	var sb := _box(name, true)
	var k := float(meta().scale)
	sb.modulate_color = tint
	ci.draw_set_transform_matrix(_base * Transform2D(0.0, Vector2(1.0 / k, 1.0 / k), 0.0, rect.position))
	ci.draw_style_box(sb, Rect2(Vector2.ZERO, rect.size * k))
	ci.draw_set_transform_matrix(_base)


## Bar of slanted strands with a ruler under it (scan progress, boost, any 0..1 value).
static func draw_gauge(ci: CanvasItem, pos: Vector2, width: float, v: float, col := NORMAL) -> void:
	var n := int(width / SEG_PITCH)
	var lit := int(ceil(clampf(v, 0.0, 1.0) * n - 0.001))
	smoke(ci, Rect2(pos + Vector2(-14.0, -8.0), Vector2(n * SEG_PITCH + 28.0, 36.0)), 0.4)
	for i in n:
		var p := pos + Vector2(4.0 + i * SEG_PITCH, 8.0)
		sprite(ci, "seg_full" if i < lit else "seg_empty", p, col if i < lit else Color(col.r, col.g, col.b, 0.22))
	ruler(ci, pos + Vector2(0.0, 19.0), pos + Vector2(n * SEG_PITCH, 19.0), col, SEG_PITCH, 5, 1.0, v)


# ---- widgets: top left -----------------------------------------------------
## Energy: the number is what is left in the tank being drained (0..99), the bar
## of strands shows the same on a ruler, the coil under it is the reserve tanks
## (one turn each, lit while full). `low` turns it red and makes it pulse.
static func draw_energy(ci: CanvasItem, size: Vector2, energy: int, max_energy: int, t := 0.0, low := false) -> void:
	var tanks := max_energy / TANK
	var full := mini(energy / TANK, tanks)
	var cur := energy - full * TANK
	var col := NORMAL
	var num := TEXT
	if low:
		var beat := 0.5 + 0.5 * sin(t * 5.2)
		col = DANGER.lerp(WARN, 0.35 * beat)
		num = DANGER.lerp(Color.WHITE, 0.25 + 0.3 * beat)
	begin(ci, left_anchor(size))
	smoke(ci, Rect2(-26.0, -14.0, 290.0, 96.0), 0.42)
	digits(ci, "%02d" % cur, Vector2(0.0, 46.0), PX_ENERGY, num)
	var x0 := 64.0
	var x1 := x0 + ENERGY_SEGS * SEG_PITCH
	var lit := int(ceil(cur / float(TANK) * ENERGY_SEGS - 0.001))
	for i in ENERGY_SEGS:
		var p := Vector2(x0 + 4.0 + i * SEG_PITCH, 25.0)
		sprite(ci, "seg_full" if i < lit else "seg_empty", p, col if i < lit else Color(col.r, col.g, col.b, 0.22))
	ruler(ci, Vector2(x0, 36.0), Vector2(x1, 36.0), col, SEG_PITCH, 5, 1.0, cur / float(TANK))
	line(ci, Vector2(x0 - 5.0, 14.0), Vector2(x0 - 5.0, 44.0), Color(GOLD, 0.8))      # gold end stops, like a caliper
	line(ci, Vector2(x1 + 3.0, 14.0), Vector2(x1 + 3.0, 36.0), Color(GOLD, 0.8))
	sprite(ci, "caret", Vector2(x0 + cur / float(TANK) * ENERGY_SEGS * SEG_PITCH, 9.5), GOLD)
	for i in tanks:                                   # the reserve coil
		var p := Vector2(x0 + 8.0 + i * 12.0, 57.0)
		if i < tanks - 1:
			ci.draw_line(p + Vector2(2.8, -7.0), p + Vector2(9.2, 7.0), Color(col.r, col.g, col.b, 0.3), 1.0, true)
		sprite(ci, "tank_full" if i < full else "tank_empty", p, col if i < full else Color(col.r, col.g, col.b, 0.6))
	end(ci)


# ---- widgets: top right ----------------------------------------------------
## Missiles: dart icon, count, capacity. `denied` (fire pressed with none left) flashes amber.
static func draw_missiles(ci: CanvasItem, size: Vector2, count: int, capacity: int, denied := false, t := 0.0) -> void:
	var col := NORMAL
	var num := TEXT
	if denied:
		col = WARN if fmod(t, 0.2) < 0.1 else DANGER
		num = col
	elif count == 0:
		col = Color(NORMAL, 0.45)
		num = Color(TEXT, 0.5)
	begin(ci, right_anchor(size))
	smoke(ci, Rect2(-270.0, -14.0, 296.0, 110.0), 0.42)
	sprite(ci, "missile", Vector2(-222.0, 27.0), col)
	var w := digits(ci, "%02d" % count, Vector2(-192.0, 41.0), PX_COUNT, num)
	text(ci, "/%d" % capacity, Vector2(-190.0 + w, 41.0), 21, Color(col.r, col.g, col.b, col.a * 0.7))
	ruler(ci, Vector2(-244.0, 49.0), Vector2(-104.0, 49.0), Color(col.r, col.g, col.b, col.a * 0.8), 7.0, 5, 1.0, float(count) / maxf(capacity, 1))
	end(ci)


## Current beam: the muzzle seen end-on. The three plates light one after another
## as the beam charges and spread when it is full; `twist` (radians) turns them,
## feed it the same 120 degree twist the 3D cannon makes on a beam switch.
## `beams` is the player's BEAMS array ({"name", "color"}), `slot` the selected
## one, `owned` which of them the player has (the four marks of the dial).
static func draw_beam(ci: CanvasItem, size: Vector2, beams: Array, slot: int, owned: Array, charge01 := 0.0, twist := 0.0, t := 0.0) -> void:
	var col: Color = beams[slot].color
	var nm: String = beams[slot].name
	begin(ci, right_anchor(size))
	var c := Vector2(-36.0, 36.0)
	var full := charge01 >= 0.999
	for k in 3:
		var rot := twist + k * TAU / 3.0
		var lit := clampf(charge01 * 3.0 - k, 0.0, 1.0)
		var out := Vector2(0.0, -1.0).rotated(rot) * (2.5 * charge01 + (0.8 * sin(t * 40.0 + k) if full else 0.0))
		sprite(ci, "plate_fill", c + out, Color(col.r, col.g, col.b, 0.14 + 0.86 * lit), rot)
		sprite(ci, "plate_line", c + out, Color(col.r, col.g, col.b, 0.75), rot)
	sprite(ci, "muzzle_core", c, Color(col.r, col.g, col.b, 0.9), twist)
	var glyph := "beam_" + nm.to_lower()
	sprite(ci, glyph if has_icon(glyph) else "beam_pulse", c, col.lerp(Color.WHITE, 0.35))
	text(ci, nm, Vector2(-244.0, 77.0), 21, col, "label", HORIZONTAL_ALIGNMENT_RIGHT, 162.0)
	# the dial: one mark per beam, in stick order; the selected one stands tall
	var px0 := -82.0 - text_width(nm, 21, "label") - 14.0 - (beams.size() - 1) * 9.0
	for i in beams.size():
		var p := Vector2(px0 + i * 9.0, 69.5)
		var bc: Color = beams[i].color
		if i == slot:
			sprite(ci, "pip", p + Vector2(0.0, -1.5), bc, 0.0, 1.45)
		elif owned[i]:
			sprite(ci, "pip", p, Color(bc.r, bc.g, bc.b, 0.6))
		else:
			sprite(ci, "pip", p, Color(DIM.r, DIM.g, DIM.b, 0.18))
	end(ci)


# ---- widgets: top centre ---------------------------------------------------
## Escape countdown. `total` is the full time (for the two rulers that burn down
## toward the digits). Turns red and blinks under a minute.
static func draw_timer(ci: CanvasItem, size: Vector2, seconds: float, total: float, label: String, t := 0.0) -> void:
	var urgent := seconds < 60.0
	var col := WARN
	if urgent:
		col = DANGER if fmod(t, 0.5) < 0.3 else DANGER.lerp(Color.WHITE, 0.45)
	begin(ci, on_arc(size, TOP, 0.0))
	smoke(ci, Rect2(-300.0, -22.0, 600.0, 120.0), 0.55)
	text(ci, label, Vector2(-240.0, 14.0), PX_LABEL, Color(col.r, col.g, col.b, 0.95), "label", HORIZONTAL_ALIGNMENT_CENTER, 480.0)
	var s := maxf(seconds, 0.0)
	var main := "%02d:%02d" % [int(s) / 60, int(s) % 60]
	var w := digits(ci, main, Vector2(-14.0, 66.0), PX_TIMER, col.lerp(Color.WHITE, 0.25), 0.5)
	digits(ci, ".%02d" % (int(s * 100.0) % 100), Vector2(-14.0 + w * 0.5 + 2.0, 66.0), 30, Color(col.r, col.g, col.b, 0.85))
	var frac := clampf(seconds / maxf(total, 1.0), 0.0, 1.0)
	for sgn in [-1.0, 1.0]:
		ruler(ci, Vector2(sgn * 120.0, 44.0), Vector2(sgn * 260.0, 44.0), col, 7.0, 5, sgn, frac)
	end(ci)


## Hazard / threat warning: icon, label and a short level ruler, under the timer slot.
static func draw_warning(ci: CanvasItem, size: Vector2, label: String, level01 := 1.0, t := 0.0) -> void:
	var col := DANGER.lerp(WARN, 0.5 + 0.5 * sin(t * 7.0))
	var tw := text_width(label, 22, "label")
	var w := tw + 62.0
	begin(ci, on_arc(size, TOP, 0.0))
	var y := 104.0
	draw_chip(ci, "solid", Rect2(-w * 0.5, y, w, 34.0), Color(DANGER.r, DANGER.g, DANGER.b, 0.16))
	draw_chip(ci, "line", Rect2(-w * 0.5, y, w, 34.0), col)
	sprite(ci, "hazard", Vector2(-w * 0.5 + 23.0, y + 17.0), col, 0.0, 0.8)
	text(ci, label, Vector2(-w * 0.5 + 46.0, y + 25.0), 22, col.lerp(Color.WHITE, 0.3), "label")
	ruler(ci, Vector2(-w * 0.5 + 2.0, y + 40.0), Vector2(w * 0.5 - 6.0, y + 40.0), col, 7.0, 5, 1.0, level01)
	end(ci)


# ---- widgets: centre -------------------------------------------------------
## Reticles. kind: "idle" (dot), "free" (free aim), "hover" (lockable in view),
## "lock" (locked on), "grapple" (grapple point). `charge01` adds the three
## charge arcs round the idle / free reticle.
static func draw_reticle(ci: CanvasItem, kind: String, pos: Vector2, t := 0.0, charge01 := 0.0, col := NORMAL) -> void:
	match kind:
		"free":
			sprite(ci, "reticle_free", pos, Color(col.r, col.g, col.b, 0.95), 0.0, 1.0, false, 0.6)
		"hover":
			sprite(ci, "reticle_hover", pos, WARN, t * 0.5, 1.0, false, 0.6)
		"lock":
			sprite(ci, "reticle_lock", pos, WARN, t * 1.3, 1.0 + 0.035 * sin(t * 6.0), false, 0.6)
		"grapple":
			sprite(ci, "reticle_grapple", pos, col, -t * 1.1, 1.0, false, 0.6)
		_:
			sprite(ci, "reticle_idle", pos, Color(col.r, col.g, col.b, 0.95), 0.0, 1.0, false, 0.6)
	if charge01 > 0.02 and (kind == "idle" or kind == "free"):
		var r := 14.5 if kind == "idle" else 30.0
		for k in 3:
			var lit := clampf(charge01 * 3.0 - k, 0.0, 1.0)
			if lit > 0.0:
				var a0 := -PI / 2.0 + k * TAU / 3.0 - deg_to_rad(44.0)
				ci.draw_arc(pos, r, a0, a0 + deg_to_rad(88.0) * lit, 12, Color(SHADOW, 0.45), 6.0, true)
				ci.draw_arc(pos, r, a0, a0 + deg_to_rad(88.0) * lit, 12, col.lerp(Color.WHITE, 0.4), 2.2, true)


## Distance read-out beside a lock (optional flourish).
static func draw_range(ci: CanvasItem, pos: Vector2, metres: float) -> void:
	line(ci, pos + Vector2(40.0, -32.0), pos + Vector2(58.0, -46.0), Color(WARN, 0.8))
	line(ci, pos + Vector2(58.0, -46.0), pos + Vector2(118.0, -46.0), Color(WARN, 0.8))
	text(ci, "%.1f m" % metres, Vector2(pos.x + 62.0, pos.y - 52.0), 20, WARN, "mono")


## Scan visor: marker on something scannable. kind "new", "action" (does something), "done".
static func draw_scan_marker(ci: CanvasItem, pos: Vector2, kind := "new", t := 0.0) -> void:
	match kind:
		"action":
			sprite(ci, "marker_action", pos, DANGER, 0.0, 1.0 + 0.08 * sin(t * 5.0), false, 0.7)
		"done":
			sprite(ci, "marker_done", pos, Color(SCAN.r, SCAN.g, SCAN.b, 0.75), 0.0, 1.0, false, 0.5)
		_:
			sprite(ci, "marker_scan", pos, WARN, t * 0.8, 1.0, false, 0.7)


## Scan visor: caliper jaws round the object under the reticle. They close from
## `half` + 18 to `half` px as `progress` goes 0..1; `locked` = LT is held on it.
static func draw_scan_target(ci: CanvasItem, pos: Vector2, half: float, progress: float, locked: bool, t := 0.0) -> void:
	var col := SCAN if locked else Color(SCAN.r, SCAN.g, SCAN.b, 0.6)
	var ease := 1.0 - pow(1.0 - clampf(progress, 0.0, 1.0), 2.0)
	var gap := half + 18.0 * (1.0 - ease) + (0.0 if locked else 2.0 * sin(t * 3.0))
	sprite(ci, "scan_jaw", pos + Vector2(-gap, 0.0), col, 0.0, 1.0, false, 0.6)
	sprite(ci, "scan_jaw", pos + Vector2(gap, 0.0), col, 0.0, 1.0, true, 0.6)
	if locked:
		draw_gauge(ci, pos + Vector2(-64.0, 56.0), 128.0, progress, SCAN)
		text(ci, "SCAN %d%%" % int(progress * 100.0), Vector2(pos.x - 80.0, pos.y + 102.0), 20, SCAN.lerp(Color.WHITE, 0.3), "label", HORIZONTAL_ALIGNMENT_CENTER, 160.0)


## Area name on entering a room. `a` 0..1 fades it and draws out the rule.
static func draw_area_name(ci: CanvasItem, size: Vector2, title: String, subtitle := "", a := 1.0) -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.25)
	var tw := text_width(title, PX_TITLE, "title")
	var half := (tw * 0.5 + 46.0) * (0.3 + 0.7 * a)
	var gold := Color(GOLD.r, GOLD.g, GOLD.b, a)
	smoke(ci, Rect2(c.x - half - 60.0, c.y - 62.0, half * 2.0 + 120.0, 140.0), 0.5 * a)
	text(ci, title, Vector2(c.x - 400.0, c.y), PX_TITLE, Color(TEXT.r, TEXT.g, TEXT.b, a), "title", HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	line(ci, c + Vector2(-half, 13.0), c + Vector2(-9.0, 13.0), gold)
	line(ci, c + Vector2(9.0, 13.0), c + Vector2(half, 13.0), gold)
	sprite(ci, "dot", c + Vector2(0.0, 13.0), gold, 0.0, 0.7)
	for sgn in [-1.0, 1.0]:
		ruler(ci, c + Vector2(sgn * half, 13.0), c + Vector2(sgn * (half - 35.0), 13.0), gold, 7.0, 5, -sgn)
	if subtitle != "":
		text(ci, subtitle, Vector2(c.x - 400.0, c.y + 40.0), 20, Color(GOLD.r, GOLD.g, GOLD.b, 0.9 * a), "mono", HORIZONTAL_ALIGNMENT_CENTER, 800.0)


## One-line notice ("MISSILE EXPANSION", "ARC BEAM ONLINE"). `a` 0..1 fades it.
static func draw_message(ci: CanvasItem, size: Vector2, s: String, a := 1.0, col := NORMAL) -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.36)
	var tw := text_width(s, 26, "label")
	smoke(ci, Rect2(c.x - tw * 0.5 - 70.0, c.y - 46.0, tw + 140.0, 72.0), 0.5 * a)
	text(ci, s, Vector2(c.x - 500.0, c.y), 26, Color(col.lerp(Color.WHITE, 0.35), a), "label", HORIZONTAL_ALIGNMENT_CENTER, 1000.0)
	sprite(ci, "chevron", c + Vector2(-tw * 0.5 - 20.0, -9.0), Color(GOLD, a))
	sprite(ci, "chevron", c + Vector2(tw * 0.5 + 20.0, -9.0), Color(GOLD, a), 0.0, 1.0, true)


## Scan result / logbook / item panel. Returns the panel's rect (reference px).
## `category` goes on the plate in the top right corner, `is_new` adds the
## "NEW LOGBOOK ENTRY" tag, `prompt` is the line that says how to close it.
static func draw_scan_panel(ci: CanvasItem, size: Vector2, title: String, category: String, body: String, is_new := false, prompt := "") -> Rect2:
	var w := minf(size.x * 0.62, 800.0)
	var mono := font("mono")
	var body_h := mono.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, PX_BODY).y
	var h := 76.0 + body_h + 52.0
	var r := Rect2((size.x - w) * 0.5, maxf(size.y * 0.5 - h * 0.5 + 6.0, 120.0), w, h)
	var o := r.position
	draw_panel(ci, "info", r)
	sprite(ci, "corner", o + Vector2(3.0, 3.0), GOLD)
	sprite(ci, "corner", r.end - Vector2(3.0, 3.0), GOLD, PI)
	text(ci, title, o + Vector2(30.0, 44.0), PX_HEAD, TEXT, "label")
	if category != "":
		var cw := text_width(category, PX_LABEL, "label") + 24.0
		draw_chip(ci, "solid", Rect2(r.end.x - 30.0 - cw, o.y + 20.0, cw, 26.0), SCAN)
		ci.draw_string(font("label"), Vector2(r.end.x - 30.0 - cw + 11.0, o.y + 39.0), category, HORIZONTAL_ALIGNMENT_LEFT, -1, PX_LABEL, Color(0.02, 0.07, 0.12))
	ruler(ci, o + Vector2(30.0, 58.0), o + Vector2(30.0 + 70.0, 58.0), GOLD, 7.0, 5, 1.0)
	line(ci, o + Vector2(100.0, 58.0), Vector2(r.end.x - 30.0, o.y + 58.0), Color(GOLD, 0.55))
	var by := o.y + 58.0 + 34.0
	ci.draw_multiline_string_outline(mono, Vector2(o.x + 30.0, by), body, HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, PX_BODY, -1, 5, Color(SHADOW, 0.5))
	ci.draw_multiline_string(mono, Vector2(o.x + 30.0, by), body, HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, PX_BODY, -1, Color("d5eaf4"))
	var fy := r.end.y - 22.0
	if is_new:
		sprite(ci, "log", Vector2(o.x + 42.0, fy - 6.0), WARN, 0.0, 0.85)
		text(ci, "NEW LOGBOOK ENTRY", Vector2(o.x + 62.0, fy), 20, WARN, "label")
	if prompt != "":
		text(ci, prompt, Vector2(r.end.x - 452.0, fy), 20, Color(NORMAL, 0.9), "label", HORIZONTAL_ALIGNMENT_RIGHT, 400.0)
		sprite(ci, "chevron", Vector2(r.end.x - 38.0, fy - 7.0), NORMAL)
	return r


# ---- widgets: bottom -------------------------------------------------------
## Tutorial prompt: one line on a plate, bottom centre.
static func draw_tip(ci: CanvasItem, size: Vector2, s: String) -> void:
	var tw := minf(text_width(s, PX_TIP), size.x * 0.8)
	begin(ci, on_arc(size, BOTTOM, 0.0))
	var r := Rect2(-tw * 0.5 - 40.0, -112.0, tw + 80.0, 40.0)
	draw_panel(ci, "tip", r)
	sprite(ci, "chevron", r.position + Vector2(20.0, 20.0), GOLD)
	sprite(ci, "chevron", Vector2(r.end.x - 20.0, r.position.y + 20.0), GOLD, 0.0, 1.0, true)
	text(ci, s, Vector2(-tw * 0.5, r.position.y + 28.0), PX_TIP, TEXT, "ui", HORIZONTAL_ALIGNMENT_CENTER, tw)
	end(ci)


## Radio / dialogue: speaker plate and up to three lines, above the tip slot.
static func draw_radio(ci: CanvasItem, size: Vector2, speaker: String, s: String, a := 1.0, t := 0.0) -> void:
	var w := minf(size.x * 0.58, 760.0)
	var gold := Color(GOLD.r, GOLD.g, GOLD.b, a)
	begin(ci, on_arc(size, BOTTOM, 0.0))
	var o := Vector2(-w * 0.5, -206.0)
	var sw := text_width(speaker, 20, "label") + 22.0
	smoke(ci, Rect2(o.x - 40.0, o.y - 22.0, w + 80.0, 120.0), 0.5 * a)
	sprite(ci, "radio", o + Vector2(15.0, 13.0), gold, 0.0, 0.9 + 0.06 * sin(t * 9.0))
	draw_chip(ci, "line", Rect2(o.x + 36.0, o.y, sw, 27.0), gold)
	text(ci, speaker, o + Vector2(36.0 + 11.0, 20.5), 20, gold, "label")
	line(ci, o + Vector2(36.0 + sw + 8.0, 13.5), o + Vector2(w, 13.5), Color(gold, 0.35 * a))
	var mono := font("mono")
	var p := o + Vector2(36.0, 52.0)
	ci.draw_multiline_string_outline(mono, p, s, HORIZONTAL_ALIGNMENT_LEFT, w - 36.0, 22, 3, 6, Color(SHADOW, SHADOW.a * a))
	ci.draw_multiline_string(mono, p, s, HORIZONTAL_ALIGNMENT_LEFT, w - 36.0, 22, 3, Color(TEXT.r, TEXT.g, TEXT.b, a))
	end(ci)


## Radar / minimap window, bottom left (frame art only). Returns the transform of
## its pivot: x right, y down, the player is at the origin and forward is up.
## The window is `radar_half_width()` wide each side and about 90 px tall; clip
## whatever you draw in it to radar_rect().
static func draw_radar_frame(ci: CanvasItem, size: Vector2, col := NORMAL) -> Transform2D:
	var xf := on_arc(size, BOTTOM, -(size.x * 0.5 - 152.0)) * Transform2D(0.0, Vector2(0.0, -8.0))
	begin(ci, xf)
	var rd: Dictionary = meta().radar
	var sz := icon_size("radar_line")
	var off := Vector2(-rd.pivot[0], -rd.pivot[1])
	ci.draw_texture_rect_region(atlas(), Rect2(off, sz), region("radar_fill"), PANEL_FILL)
	ci.draw_texture_rect_region(atlas(), Rect2(off, sz), region("radar_line"), Color(col.r, col.g, col.b, 0.9))
	end(ci)
	return xf


## The radar window in its own frame (see draw_radar_frame): x +-half width, y up to the arch.
static func radar_rect() -> Rect2:
	var rd: Dictionary = meta().radar
	return Rect2(-rd.half_width, rd.arch_top, rd.half_width * 2.0, -rd.arch_top - 4.0)


## Visor mode label on the bottom lip ("SCAN VISOR").
static func draw_mode(ci: CanvasItem, size: Vector2, label: String, col := SCAN) -> void:
	var tw := text_width(label, 19, "label")
	begin(ci, on_arc(size, BOTTOM, 0.0))
	text(ci, label, Vector2(-200.0, -8.0), 19, col, "label", HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	for sgn in [-1.0, 1.0]:
		ruler(ci, Vector2(sgn * (tw * 0.5 + 16.0), -14.0), Vector2(sgn * (tw * 0.5 + 100.0), -14.0), col, 7.0, 5, sgn)
	end(ci)


## Morph ball boost charge (0..1), bottom centre.
static func draw_boost(ci: CanvasItem, size: Vector2, v: float) -> void:
	begin(ci, on_arc(size, BOTTOM, 0.0))
	draw_gauge(ci, Vector2(-70.0, -62.0), 140.0, v, WARN)
	end(ci)
