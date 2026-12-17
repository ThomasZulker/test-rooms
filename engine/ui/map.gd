extends Control
## The map (RB, or the Map page of the pause screen): the rooms of this area
## that you have been in, seen from above, drawn from their walls and
## platforms (State.map_boxes). Brighter is higher. Doors are blue (any beam)
## or orange (missile) with a lock mark while their story flag is not set.
## Stick pans, RT / LT zoom in and out. It opens fitted to the area.

const HS := preload("res://engine/ui/hud_plain.gd")
const Kit := preload("res://engine/ui/ui_kit.gd")
const TOP := 124.0            # height of the band the title sits on
const BOTTOM := 84.0          # height of the band the legend sits on

var embedded := false         # inside the pause screen, which handles B
var zoom := 4.0               # pixels per metre
var pan := Vector2.ZERO       # world x, z shown at the middle of the view
var fit_zoom := 4.0
var area := ""
var frames_drawn := 0

var _boxes: Array = []        # this area's [center, size, room id], lowest top first
var _doors: Array = []        # RoomDB door entries with a visited side in this area
var _labels: Array = []       # [room id, NAME, Rect2 in world x, z, width of the name at 20 px]
var _lo := Vector2.ZERO
var _hi := Vector2.ZERO
var _y_lo := 0.0
var _y_hi := 1.0
var _mid := Vector2.ZERO
var _t := 0.0
var _tri := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var skin := {}
var c_main: Color
var c_text: Color
var c_dim: Color
var c_danger: Color
var f_text: Font
var f_title: Font
var f_label: FontVariation
var c_accent: Color
var _hud_was := true
var _hid_hud := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	skin = Kit.palette()
	c_main = skin.main
	c_text = skin.text
	c_dim = skin.dim
	c_danger = skin.danger
	c_accent = skin.accent
	f_text = HS.font_of(skin, "font")
	var ft := FontVariation.new()
	ft.base_font = HS.font_of(skin, "font_title")
	ft.spacing_glyph = 4
	f_title = ft
	f_label = FontVariation.new()
	f_label.base_font = f_text
	f_label.spacing_glyph = 2

func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED:
		return
	if is_visible_in_tree():
		refresh()
	if embedded:
		return                # the pause screen has hidden the HUD already
	# The map covers the view: the HUD (and its glass pass) need not be drawn under it.
	var g := Game.inst
	if g and g.hud:
		if visible and not _hid_hud:
			_hid_hud = true
			_hud_was = g.hud.visible
			g.hud.visible = false
		elif not visible and _hid_hud:
			_hid_hud = false
			g.hud.visible = _hud_was

## Collect this area's rooms and doors and fit the view to them.
func refresh() -> void:
	var g := Game.inst
	if g == null or g.world == null:
		return
	area = RoomDB.area(g.current)
	_boxes.clear()
	_doors.clear()
	_labels.clear()
	_lo = Vector2(INF, INF)
	_hi = Vector2(-INF, -INF)
	_y_lo = INF
	_y_hi = -INF
	for b: Array in State.map_boxes:
		if b.size() >= 3 and RoomDB.area(b[2]) != area:
			continue
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		_boxes.append(b)
		_lo = _lo.min(Vector2(c.x - s.x * 0.5, c.z - s.z * 0.5))
		_hi = _hi.max(Vector2(c.x + s.x * 0.5, c.z + s.z * 0.5))
		_y_lo = minf(_y_lo, c.y + s.y * 0.5)
		_y_hi = maxf(_y_hi, c.y + s.y * 0.5)
	_boxes.sort_custom(func(a, b): return a[0].y + a[1].y * 0.5 < b[0].y + b[1].y * 0.5)
	for id: String in State.visited:
		if RoomDB.area(id) != area:
			continue
		var m := RoomDB.meta(id)
		var r := Rect2()
		var any := false
		for box: AABB in m.get("bounds", []):
			var br := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			r = r.merge(br) if any else br
			any = true
		if any:
			var nm := str(m.get("name", id)).to_upper()
			_labels.append([id, nm, r, f_label.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x])
			if _boxes.is_empty():
				_lo = _lo.min(r.position)
				_hi = _hi.max(r.end)
	for d: Dictionary in RoomDB.doors.values():
		if _here(d.a) or _here(d.b):
			_doors.append(d)
	if _lo.x == INF:
		var p := g.player.global_position
		_lo = Vector2(p.x - 10.0, p.z - 10.0)
		_hi = Vector2(p.x + 10.0, p.z + 10.0)
	if _y_lo == INF:
		_y_lo = 0.0
		_y_hi = 1.0
	fit()

func _here(id: String) -> bool:
	return State.visited.has(id) and RoomDB.area(id) == area

## The rooms on the map: the ones of this area that have been visited.
func room_ids() -> Array:
	return _labels.map(func(e: Array) -> String: return e[0])

## The doors on the map (RoomDB's entries): those with a visited side.
func door_ids() -> Array:
	return _doors.map(func(d: Dictionary) -> String: return d.id)

## A door's colour: by what opens it.
func door_color(d: Dictionary) -> Color:
	return skin.door_missile if d.kind == "missile" else skin.door_beam

## True while a door's story flag keeps it shut (it gets the lock mark).
func door_locked(d: Dictionary) -> bool:
	return d.lock != "" and not State.flag(d.lock)

## Show the whole area.
func fit() -> void:
	var span := (_hi - _lo).max(Vector2(8, 8))
	var room := (size - Vector2(160, 262)).max(Vector2(100, 100))
	fit_zoom = minf(room.x / span.x, room.y / span.y)
	zoom = fit_zoom
	pan = (_lo + _hi) * 0.5

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var pad := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if pad.length_squared() > mv.length_squared():
		mv = pad
	pan += mv * (560.0 / zoom) * delta
	pan = pan.clamp(_lo, _hi)
	var z := Input.get_action_strength("free_aim") - Input.get_action_strength("lock")
	zoom = clampf(zoom * exp(z * 1.8 * delta), fit_zoom * 0.5, fit_zoom * 8.0)
	queue_redraw()

func _at(x: float, z: float) -> Vector2:
	return _mid + (Vector2(x, z) - pan) * zoom

func _draw() -> void:
	var g := Game.inst
	if g == null or g.world == null:
		return
	var sz := size
	_mid = Vector2(sz.x * 0.5, sz.y * 0.5 + 20.0)
	var shade := Color(skin.shade, 1.0)
	draw_rect(Rect2(Vector2.ZERO, sz), shade)
	var view := Rect2(0.0, TOP, sz.x, sz.y - TOP - BOTTOM)      # the part the map shows in

	# Ground grid, 10 m (50 m when zoomed far out).
	var cell := 10.0 if zoom * 10.0 >= 28.0 else 50.0
	var gc := Color(c_main, 0.06)
	var x0 := floorf((pan.x - _mid.x / zoom) / cell) * cell
	var x := x0
	while (x - pan.x) * zoom + _mid.x < sz.x:
		var sx := roundf(_mid.x + (x - pan.x) * zoom) + 0.5
		draw_line(Vector2(sx, 0), Vector2(sx, sz.y), gc, 1.0)
		x += cell
	var z := floorf((pan.y - _mid.y / zoom) / cell) * cell
	while (z - pan.y) * zoom + _mid.y < sz.y:
		var sy := roundf(_mid.y + (z - pan.y) * zoom) + 0.5
		draw_line(Vector2(0, sy), Vector2(sz.x, sy), gc, 1.0)
		z += cell

	# Walls and platforms, low to high, the room you are in brightest.
	var cur: String = g.current
	var span := maxf(_y_hi - _y_lo, 0.01)
	for b: Array in _boxes:
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		var r := Rect2(_at(c.x - s.x * 0.5, c.z - s.z * 0.5), Vector2(s.x, s.z) * zoom)
		if not view.intersects(r):
			continue
		var here: bool = b.size() >= 3 and b[2] == cur
		var k := lerpf(0.16, 0.8, clampf((c.y + s.y * 0.5 - _y_lo) / span, 0.0, 1.0)) * (1.0 if here else 0.55)
		draw_rect(r, Color(c_main.r * k * 0.55, c_main.g * k, c_main.b * k))
		if r.size.x > 4.0 and r.size.y > 4.0:
			draw_rect(r, Color(c_main, 0.55 if here else 0.22), false, 1.0)

	# Room outlines and names.
	var pulse := 0.6 + 0.4 * sin(_t * 3.0)
	for e: Array in _labels:
		var wr: Rect2 = e[2]
		var r := Rect2(_at(wr.position.x, wr.position.y), wr.size * zoom)
		if not view.intersects(r):
			continue
		var here: bool = e[0] == cur
		if here:
			draw_rect(r.grow(3.0), Color(c_main, 0.5 + 0.5 * pulse), false, 2.0)
		# The room's name, where the room is wide enough to hold it. It stays
		# in view while the top of the room is above the view.
		var nm: String = e[1]
		var px := 20 if e[3] < r.size.x - 12.0 else 16
		var ny := maxf(r.position.y + 12.0, TOP + 8.0) + px
		if (px == 20 or e[3] * 0.8 < r.size.x - 12.0) and ny < r.end.y - 6.0:
			draw_string_outline(f_label, Vector2(r.position.x, ny), nm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, 5, Color(0, 0.02, 0.04, 0.85))
			draw_string(f_label, Vector2(r.position.x, ny), nm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, c_text if here else Color(c_dim, 0.9))

	# Doors.
	for d: Dictionary in _doors:
		var dp: Vector3 = d.pos
		var p := _at(dp.x, dp.z)
		var ext := (Vector2(1.6, 6.0) if d.axis == "x" else Vector2(6.0, 1.6)) * zoom
		ext = ext.max(Vector2(5, 5))
		var dr := Rect2(p - ext * 0.5, ext)
		draw_rect(dr, door_color(d))
		draw_rect(dr.grow(1.0), Color(1, 1, 1, 0.5), false, 1.0)
		if door_locked(d):
			_lock_mark(p)

	# You.
	var pl := g.player
	var pp := _at(pl.global_position.x, pl.global_position.z)
	var yaw: float = pl.ball_yaw if pl.morphed else pl.yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	draw_arc(pp, 17.0 + 5.0 * pulse, 0.0, TAU, 32, Color(1, 1, 1, 0.5 - 0.35 * pulse), 1.5, true)
	_tri[0] = pp + fwd * 14.0
	_tri[1] = pp - fwd * 8.0 + side * 8.5
	_tri[2] = pp - fwd * 8.0 - side * 8.5
	draw_colored_polygon(_tri, Color(1, 1, 1))
	draw_polyline(_tri, Color(0, 0.05, 0.08), 1.5, true)
	draw_line(_tri[2], _tri[0], Color(0, 0.05, 0.08), 1.5, true)

	# The title and the legend sit on bands of their own: a map that is zoomed
	# in or panned never runs under their text.
	draw_rect(Rect2(0.0, 0.0, sz.x, TOP), shade)
	draw_rect(Rect2(0.0, sz.y - BOTTOM, sz.x, BOTTOM), shade)
	Kit.corners(self, sz, c_main)

	# Names.
	draw_string(f_label, Vector2(72, 54), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_accent)
	draw_string(f_title, Vector2(72, 96), RoomDB.area_name(area).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, c_main)
	draw_string(f_label, Vector2(72, 96), g.world.room_name().to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 144, 22, c_text)
	Kit.rule(self, Vector2(72, 112), sz.x - 72, c_accent, c_main)

	# Legend and what the buttons do.
	var y := sz.y - 50.0
	Kit.strip(self, Rect2(56, y - 24, sz.x - 112, 48))
	var lx := 84.0
	draw_rect(Rect2(lx, y - 4, 22, 8), skin.door_beam)
	lx = _legend(lx + 30, y, "Door")
	draw_rect(Rect2(lx, y - 4, 22, 8), skin.door_missile)
	lx = _legend(lx + 30, y, "Missile door")
	_lock_mark(Vector2(lx + 9, y))
	lx = _legend(lx + 26, y, "Locked")
	var keys := [[Kit.key("move"), "Pan"], [Kit.key("zoom_out"), "Out"], [Kit.key("zoom_in"), "In"],
		[Kit.key("back"), "Back" if embedded else "Close"]]
	if lx + 190.0 < sz.x - 84.0 - Kit.hints_width(f_text, keys):
		draw_string(f_text, Vector2(lx, y + 7), "Brighter is higher", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_dim)
	Kit.hints(self, f_text, Vector2(sz.x - 84, y), keys, c_main, c_text)
	frames_drawn += 1

func _legend(x: float, y: float, s: String) -> float:
	draw_string(f_text, Vector2(x, y + 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c_text)
	return x + f_text.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26.0

## A small padlock: this door will not open yet.
func _lock_mark(p: Vector2) -> void:
	draw_circle(p, 11.0, Color(0, 0.03, 0.05, 0.85))
	draw_arc(p + Vector2(0, -2), 4.0, PI, TAU, 10, c_danger, 2.0, true)
	draw_rect(Rect2(p.x - 6, p.y - 2, 12, 9), c_danger)
