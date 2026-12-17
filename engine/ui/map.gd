extends Control
## Pause-screen map (RB). Top-down view of every room visited so far, drawn from
## its walls and platforms, fitted to the screen.
## Brighter = higher. Shows the player, breakable doors (items stay hidden).

const TEAL := Color(0.45, 0.95, 0.9)
var font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font

func _process(_d: float) -> void:
	size = get_viewport_rect().size
	if visible:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.05, 0.92))
	var room := Game.inst
	var area: String = RoomDB.area(room.current)
	var list: Array = State.map_boxes.filter(func(b): return b.size() < 3 or RoomDB.area(b[2]) == area)
	if list.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for bx in list:
		var c: Vector3 = bx[0]
		var s: Vector3 = bx[1]
		lo = lo.min(Vector2(c.x - s.x / 2.0, c.z - s.z / 2.0))
		hi = hi.max(Vector2(c.x + s.x / 2.0, c.z + s.z / 2.0))
	var span := hi - lo
	var k := minf(size.x * 0.9 / span.x, size.y * 0.72 / span.y)
	var origin := size / 2.0 - (lo + hi) / 2.0 * k
	var to_map := func(p: Vector3) -> Vector2: return origin + Vector2(p.x, p.z) * k
	# Walls and platforms, low to high so higher ones draw on top.
	list.sort_custom(func(a, b): return a[0].y + a[1].y / 2.0 < b[0].y + b[1].y / 2.0)
	for bx in list:
		var c: Vector3 = bx[0]
		var s: Vector3 = bx[1]
		var top := c.y + s.y / 2.0
		var shade := clampf(0.18 + top / 30.0, 0.18, 0.85)
		var r := Rect2(to_map.call(c - s / 2.0), Vector2(s.x, s.z) * k)
		draw_rect(r, Color(0.2 * shade, 0.75 * shade, 0.8 * shade))
		draw_rect(r, Color(TEAL, 0.5), false, 1.0)
	for d: Dictionary in RoomDB.doors.values():
		if (State.visited.has(d.a) and RoomDB.area(d.a) == area) or (State.visited.has(d.b) and RoomDB.area(d.b) == area):
			var dc := Color(1.0, 0.5, 0.15) if d.kind == "missile" else Color(0.3, 0.65, 1.0)
			var ext := Vector2(0.6, 3.0) if d.axis == "x" else Vector2(3.0, 0.6)
			draw_rect(Rect2(to_map.call(d.pos) - ext * k / 2.0, ext * k), dc)
	for b in get_tree().get_nodes_in_group("breakables"):
		var col := Color(1.0, 0.5, 0.15) if b.need == "missile" else Color(0.95, 0.85, 0.3)
		draw_circle(to_map.call(b.global_position), 6, col)
	var pl: Node3D = room.player
	var pp: Vector2 = to_map.call(pl.global_position)
	var yaw: float = pl.ball_yaw if pl.morphed else pl.yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(PackedVector2Array([pp + fwd * 14, pp - fwd * 8 + side * 8, pp - fwd * 8 - side * 8]), Color(1, 1, 1))
	draw_string(font, Vector2(0, 50), "MAP  -  " + room.room_name().to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, TEAL)
	draw_string(font, Vector2(0, size.y - 24), "Brighter = higher.  Blue: door   Orange: missiles only   Yellow: bomb block.   RB / B / M: close", HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(0.75, 0.8, 0.85))
