extends Control
## Visor HUD for the 3D room, drawn with simple shapes.

const TEAL := Color(0.45, 0.95, 0.9)
const ORANGE := Color(1.0, 0.55, 0.15)

var player: Node
var font: Font
var msg := ""
var msg_t := 0.0
var spin := 0.0
var hurt_flash := 0.0
var scan_title := ""
var scan_body := ""
const SCAN_BLUE := Color(0.35, 0.65, 1.0)
var tip := ""            # tutorial prompt: stays until the lesson is done
var timer := -1.0        # escape countdown in seconds (< 0: hidden)
var timer_label := "REACTOR CRITICAL"

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font

func show_scan(title: String, body: String) -> void:
	scan_title = title
	scan_body = body

func hide_scan() -> void:
	scan_title = ""

func hurt() -> void:
	hurt_flash = 0.35

func message(text: String) -> void:
	msg = text
	msg_t = 3.0

func _process(delta: float) -> void:
	size = get_viewport_rect().size
	msg_t -= delta
	spin += delta
	hurt_flash -= delta
	queue_redraw()

## Scan visor: an orange marker on everything scannable in view (red for
## panels that do something), brackets + progress bar on the one held with LT.
func _draw_scan(c: Vector2, cam: Camera3D) -> void:
	draw_arc(c, 22, 0, TAU, 32, Color(SCAN_BLUE, 0.6), 1.5)
	for t in get_tree().get_nodes_in_group("scannable"):
		var n := t as Node3D
		if n == null or not n.is_lockable() or cam.is_position_behind(player.tpos(n)):
			continue
		if player.tpos(n).distance_to(cam.global_position) > 30.0:
			continue
		var p := cam.unproject_position(player.tpos(n))
		var known: bool = get_tree().get_first_node_in_group("game").scanned.has(n.scan_name)
		var col := Color(1.0, 0.25, 0.2) if n.has_method("scan_done") else ORANGE
		if known:
			col = Color(col, 0.45)
		var d := 7.0
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]), col)
	var tgt: Node3D = player.lock_target if player.lock_target else player.hover_target
	if tgt and is_instance_valid(tgt) and not cam.is_position_behind(player.tpos(tgt)):
		var p := cam.unproject_position(player.tpos(tgt))
		var s := 30.0
		var bc := SCAN_BLUE if player.lock_target else Color(SCAN_BLUE, 0.5)
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var o: Vector2 = p + k * s
			draw_line(o, o - Vector2(k.x * 10, 0), bc, 2.0)
			draw_line(o, o - Vector2(0, k.y * 10), bc, 2.0)
		if player.lock_target:
			var pr: float = player.scan_progress()
			draw_rect(Rect2(p.x - 40, p.y + s + 10, 80, 6), Color(SCAN_BLUE, 0.25))
			draw_rect(Rect2(p.x - 40, p.y + s + 10, 80 * pr, 6), SCAN_BLUE)
			_txt(Vector2(p.x - 100, p.y + s + 34), "SCANNING %d%%" % int(pr * 100), 14, SCAN_BLUE, HORIZONTAL_ALIGNMENT_CENTER, 200)
	_txt(Vector2(c.x - 200, size.y - 98), "SCAN VISOR", 18, SCAN_BLUE, HORIZONTAL_ALIGNMENT_CENTER, 400)

func _txt(pos: Vector2, s: String, size := 16, col := TEAL, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, size, col)

func _draw() -> void:
	if not player:
		return
	var sz := size
	var c := sz / 2.0
	var cam: Camera3D = player.cam
	# Visor frame corners.
	var m := 28.0
	var l := 70.0
	var fc := Color(TEAL, 0.35)
	for corner in [Vector2(m, m), Vector2(sz.x - m, m), Vector2(m, sz.y - m), Vector2(sz.x - m, sz.y - m)]:
		var sx := 1.0 if corner.x < c.x else -1.0
		var sy := 1.0 if corner.y < c.y else -1.0
		draw_line(corner, corner + Vector2(l * sx, 0), fc, 2.0)
		draw_line(corner, corner + Vector2(0, l * sy), fc, 2.0)
	var scanning: bool = player.visor == "scan"
	if scanning:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.15, 0.35, 0.8, 0.13))
	if hurt_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.15, 0.05, hurt_flash * 0.6))
	_txt(Vector2(m + 12, m + 96), "VISOR  " + ("SCAN" if scanning else "COMBAT"), 15, SCAN_BLUE if scanning else Color(TEAL, 0.7))
	# Top bar: energy (number + bar), missiles.
	var low: bool = player.energy < 30
	var ec := Color(1.0, 0.3, 0.2) if low and fmod(spin, 0.6) < 0.3 else TEAL
	_txt(Vector2(m + 12, m + 30), "ENERGY  %02d" % player.energy, 22, ec)
	draw_rect(Rect2(m + 12, m + 40, 200, 8), Color(TEAL, 0.2))
	draw_rect(Rect2(m + 12, m + 40, 200.0 * player.energy / player.max_energy, 8), ec)
	if player.has_power("missile"):
		_txt(Vector2(m + 12, m + 72), "MISSILES  %d / %d" % [player.missiles, player.max_missiles], 18, ORANGE if player.denied_t > 0.0 else TEAL)
	# Beam selector, laid out like the C-stick: up, right, down, left.
	var bc := Vector2(sz.x - m - 70, m + 70)
	var offs := [Vector2(0, -26), Vector2(26, 0), Vector2(0, 26), Vector2(-26, 0)]
	for i in 4:
		var b: Dictionary = player.BEAMS[i]
		var sel: bool = i == player.beam
		var r := Rect2(bc + offs[i] - Vector2(10, 10), Vector2(20, 20))
		if player.has_power(b.name.to_lower()):
			draw_rect(r, Color(b.color, 0.9 if sel else 0.25))
		else:
			draw_rect(r, Color(0.5, 0.5, 0.5, 0.25), false, 1.0)
		if sel:
			draw_rect(r.grow(3), TEAL, false, 2.0)
	_txt(Vector2(bc.x - 100, bc.y + 62), player.BEAMS[player.beam].name + " BEAM", 15, player.BEAMS[player.beam].color, HORIZONTAL_ALIGNMENT_CENTER, 200)
	if player.morphed:
		_txt(Vector2(c.x - 200, sz.y - m - 70), "MORPH BALL", 18, ORANGE, HORIZONTAL_ALIGNMENT_CENTER, 400)
		if player.boost > 0.25:
			draw_rect(Rect2(c.x - 60, sz.y - m - 58, 120 * player.boost, 6), ORANGE)
	elif scanning:
		_draw_scan(c, cam)
	else:
		# Crosshair.
		draw_arc(c, 10, 0, TAU, 24, Color(TEAL, 0.8), 1.5)
		draw_circle(c, 2, TEAL)
		if player.charge > 0.05:
			draw_arc(c, 18, -PI / 2, -PI / 2 + TAU * player.charge / player.CHARGE_TIME, 32, Color(0.6, 1.0, 1.0), 3.0)
		# Lock-on reticle.
		var lt = player.lock_target if is_instance_valid(player.lock_target) else null
		var tgt = lt if lt else (player.hover_target if is_instance_valid(player.hover_target) else null)
		if tgt and not cam.is_position_behind(player.tpos(tgt)):
			var p := cam.unproject_position(player.tpos(tgt))
			if player.lock_target:
				var r := 34.0
				for i in 4:
					var a := spin * 2.0 + i * PI / 2
					draw_arc(p, r, a, a + 0.9, 8, ORANGE, 3.0)
				draw_circle(p, 3, ORANGE)
			else:
				draw_arc(p, 26, 0, TAU, 24, Color(ORANGE, 0.45), 1.5)
		elif player.locking:
			_txt(Vector2(c.x - 100, c.y + 60), "STRAFE", 16, Color(TEAL, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 200)
	if tip != "":
		var tw := minf(sz.x * 0.8, 820.0)
		var tr := Rect2(c.x - tw / 2.0, sz.y - m - 150, tw, 40)
		draw_rect(tr, Color(0.02, 0.08, 0.1, 0.75))
		draw_rect(tr, Color(TEAL, 0.6), false, 1.5)
		_txt(Vector2(tr.position.x, tr.position.y + 27), tip, 19, TEAL, HORIZONTAL_ALIGNMENT_CENTER, tw)
	if timer >= 0.0:
		var urgent := timer < 60.0 and fmod(spin, 0.5) < 0.25
		var tc := Color(1.0, 0.3, 0.2) if urgent else ORANGE
		_txt(Vector2(0, m + 30), timer_label, 16, tc, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, m + 62), "%02d:%02d" % [int(timer) / 60, int(timer) % 60], 30, tc, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	if msg_t > 0.0:
		_txt(Vector2(40, c.y - 120), msg, 20, Color(0.5, 1.0, 0.7, clampf(msg_t, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, sz.x - 80)
	if scan_title != "":
		var w := minf(sz.x * 0.7, 760.0)
		var r := Rect2(c.x - w / 2.0, c.y - 120, w, 240)
		draw_rect(r, Color(0.02, 0.06, 0.12, 0.92))
		draw_rect(r, SCAN_BLUE, false, 2.0)
		_txt(Vector2(r.position.x + 24, r.position.y + 44), scan_title, 24, SCAN_BLUE)
		draw_multiline_string(font, Vector2(r.position.x + 24, r.position.y + 86), scan_body, HORIZONTAL_ALIGNMENT_LEFT, w - 48, 18, -1, Color(0.85, 0.92, 1.0))
		_txt(Vector2(r.position.x, r.end.y - 18), "Release LT: continue", 14, Color(SCAN_BLUE, 0.8), HORIZONTAL_ALIGNMENT_CENTER, w)
	# Help line.
	var help := ""
	if Controls.using_pad:
		if scanning:
			help = "Hold LT on an orange marker: scan   D-pad up or A: combat visor   Stick: walk + turn   RT: free aim"
		elif player.morphed:
			help = "Stick: roll   A: bomb (bomb jump)   Hold/release B: boost   Y: stand up   RB: map"
		else:
			help = "Stick: walk + turn   LT: lock-on/strafe (B while strafing = dash)   RT: free aim   A: fire (hold = charge)   B: jump   X: missile   Y: morph   Right stick: beams   D-pad left: scan visor   RB: map"
	elif Controls.touch_active:
		help = "Left pad: move   Drag right side: look   Buttons: fire, jump, lock, missile, morph"
	else:
		help = "WASD: move   Mouse: look (click to capture)   LMB: fire (hold = charge)   RMB/Shift: lock-on   Q/E: missile   Space: jump   C: morph   1-4: beams   M: map   Esc: menu"
	_txt(Vector2(40, sz.y - 14), help, 13, Color(0.75, 0.8, 0.85, 0.75), HORIZONTAL_ALIGNMENT_CENTER, sz.x - 80)
