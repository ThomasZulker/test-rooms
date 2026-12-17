extends Control
## The "visor" look of the HUD: the art team's helmet (HudSkin,
## scripts/art/hud_skin.gd) fed with the real game values. hud.gd owns every
## value, timer and queue; this file only draws. hud.gd loads it by path and
## only when the art files are there (UiKit.art()), so nothing else may name
## this script or HudSkin directly.
##
## Three pieces, in draw order:
##   glass          HudSkin.glass(), first child of the HUD: one full-screen
##                  shader pass (tint, dust, hit flash, low energy, scan, alarm,
##                  charge glow)
##   draw_world()   called from the HUD's own _draw: marks that sit on the
##                  world (reticles, lock, scan points). They never sway.
##   this Control   the helmet layer: gauges, messages, panels. Its position
##                  is the helmet sway.
##   frame          HudSkin.frame(), last: the rim in front of the display
##
## HudSkin has no helper for: the lock brackets and lock-in, the orbit point
## ring, free-look and sidestep marks, the scan zone, "out of range", the
## energy just lost, bomb pips, radar blips, radio time and queue, tips and
## messages too long for one line. Those are drawn here from the skin's
## colours, fonts and atlas sprites.

const RADIO_PX := 22
const RADAR_RANGE := 34.0      # metres from the player to the top of the radar arch
const P_DAMAGE := &"damage"
const P_LOW := &"low_energy"
const P_SCAN := &"scan"
const P_CHARGE := &"charge"
const P_ALARM := &"alarm"
const P_BEAM := &"beam_color"
const P_FLICKER := &"flicker"

var hud: Hud
var glass: ColorRect
var frame: Control
var element: ShaderMaterial
var frames_drawn := 0

var _gmat: ShaderMaterial
var _led_a: CanvasItem
var _led_b: CanvasItem
var _g := [-1.0, -1.0, -1.0, -1.0, -1.0, -1.0]   # last values sent to the shaders
var _g_beam := -1
var _scan_k := 0.0            # 0 combat visor .. 1 scan visor
var _low_k := 0.0
var _alarm_k := 0.0
var _alarm_room := false
var _slow := 0.0
var _owned: Array = [true, true, true, true]
var _twist := 0.0             # what is left of the muzzle's turn after a beam switch
var _beam_was := -1
var _room := ""
var _alarm_flag := ""
var _doors: Array = []        # RoomDB's door entries of the room we are in
var _door_beam: Color
var _door_missile: Color
var _para := TextParagraph.new()
# What was last laid out, so text is measured once and not every frame.
var _msg_seen := ""
var _msg_area := false
var _msg_a := ""
var _msg_b := ""
var _tip_seen := ""
var _tip_a := ""
var _tip_b := ""
var _tip_w := 0.0
var _radio_seen := ""
var _radio_who := ""
var _radio_fit := 0
var _radio_pages: PackedStringArray = []
var _radio_sw := 0.0
var _scan_seen_t := ""
var _scan_seen_b := ""
var _scan_t := ""
var _scan_b := ""
var _scan_c := ""

func _init() -> void:
	name = "VisorLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	use_parent_material = true

## Make the helmet's nodes. Called once by the HUD after adding this layer.
func build() -> void:
	glass = HudSkin.glass()
	hud.add_child(glass)
	hud.move_child(glass, 0)
	_gmat = glass.material
	frame = HudSkin.frame()
	hud.add_child(frame)
	_led_a = frame.get_node_or_null("LedA")
	_led_b = frame.get_node_or_null("LedB")
	element = HudSkin.element_material()
	var pal: Dictionary = hud.skin
	_door_beam = pal.door_beam
	_door_missile = pal.door_missile

## Show or hide the whole helmet (the HUD switches between its two looks).
func show_look(on: bool) -> void:
	visible = on
	glass.visible = on
	frame.visible = on
	hud.material = element if on else null
	position = Vector2.ZERO

func _param(i: int, key: StringName, v: float, mat: ShaderMaterial) -> void:
	if absf(_g[i] - v) > 0.002 or (v == 0.0 and _g[i] != 0.0):
		_g[i] = v
		mat.set_shader_parameter(key, v)

# ---------------------------------------------------------------- frame
## Once per unpaused frame, from the HUD: drive the glass, the lights in the
## rim and the sway.
func tick(delta: float) -> void:
	var p := hud.player
	var scanning := p.visor == "scan" and not p.morphed
	var low := hud.energy_low()
	_scan_k = move_toward(_scan_k, 1.0 if scanning else 0.0, delta / 0.2)
	_low_k = move_toward(_low_k, 1.0 if low else 0.0, delta / 0.25)
	var alarm := hud.timer >= 0.0 or hud.alarm or _alarm_room
	_alarm_k = move_toward(_alarm_k, 1.0 if alarm else 0.0, delta / 0.5)
	_param(0, P_DAMAGE, clampf(hud.hurt_flash / hud.HURT_TIME, 0.0, 1.0), _gmat)
	_param(1, P_LOW, _low_k, _gmat)
	_param(2, P_SCAN, _scan_k, _gmat)
	_param(3, P_CHARGE, clampf(p.charge / maxf(T.charge_time, 0.01), 0.0, 1.0), _gmat)
	_param(4, P_ALARM, _alarm_k, _gmat)
	_param(5, P_FLICKER, clampf(hud.hurt_flash / hud.HURT_TIME, 0.0, 1.0), element)
	if p.beam != _g_beam:
		_g_beam = p.beam
		_gmat.set_shader_parameter(P_BEAM, Player.BEAMS[p.beam].color)
	if _led_b:
		_led_b.modulate = HudSkin.DANGER if (low or alarm) and fmod(hud.spin, 0.6) < 0.3 else HudSkin.WARN
	if _led_a:
		_led_a.modulate = HudSkin.SCAN if scanning else HudSkin.NORMAL
	# The muzzle on the glass turns a third with the cannon on a beam switch.
	if p.beam != _beam_was:
		if _beam_was >= 0:
			_twist -= TAU / 3.0
		_beam_was = p.beam
	_twist = lerpf(_twist, 0.0, minf(1.0, delta * 12.0))
	# The read-outs trail the view a little (half the plain look's sway: the rim stays put).
	position = (hud.sway * (hud.size.y / 720.0) * 0.5).round()
	# Things that change rarely: twice a second is plenty.
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		for i in 4:
			_owned[i] = p.has_power(hud._beam_power[i])
		var g := Game.inst
		if g and g.world:
			if g.world.current != _room:
				_room = g.world.current
				_doors.clear()
				for id in RoomDB.doors_of(_room):
					_doors.append(RoomDB.doors[id])
				_alarm_flag = RoomDB.meta(_room).get("alarm_flag", "")
			_alarm_room = _alarm_flag != "" and State.flag(_alarm_flag)

func _line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.5) -> void:
	ci.draw_line(a, b, Color(HudSkin.SHADOW, HudSkin.SHADOW.a * col.a), w + 3.0, true)
	ci.draw_line(a, b, col, w, true)

func _arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, w := 2.0) -> void:
	ci.draw_arc(c, r, a0, a1, 10, Color(HudSkin.SHADOW, HudSkin.SHADOW.a * col.a), w + 3.0, true)
	ci.draw_arc(c, r, a0, a1, 10, col, w, true)

## Four corner marks round p.
func _corners(ci: CanvasItem, p: Vector2, hx: float, hy: float, arm: float, col: Color, w := 1.5) -> void:
	for k: Vector2 in hud.CORNERS:
		var o := p + Vector2(k.x * hx, k.y * hy)
		_line(ci, o, o - Vector2(k.x * arm, 0.0), col, w)
		_line(ci, o, o - Vector2(0.0, k.y * arm), col, w)

# ---------------------------------------------------------------- on the world
## Drawn by the HUD itself (ci is the HUD), under the helmet layer.
func draw_world(ci: Hud) -> void:
	var p := ci.player
	if p.morphed:
		ci.reticle = "ball"
		return
	var c := ci.size * 0.5
	if p.visor == "scan":
		_world_scan(ci, p, c)
	else:
		_world_combat(ci, p, c)

func _world_combat(ci: Hud, p: Player, c: Vector2) -> void:
	var cam := p.cam
	var t := ci.spin
	var lt := p.locked()
	var hv := p.hovered() if lt == null else null
	ci.reticle = "idle"
	if p.orbit_on and lt == null:
		# The target is gone; the lock holds the spot until LT is let go.
		if not cam.is_position_behind(p.orbit_pt):
			var op := cam.unproject_position(p.orbit_pt)
			for i in 3:
				var a := i * TAU / 3.0 + t * 0.6
				_arc(ci, op, 26.0, a, a + 1.1, Color(HudSkin.WARN, 0.6))
			HudSkin.sprite(ci, "dot", op, Color(HudSkin.WARN, 0.7), 0.0, 0.6)
		ci.reticle = "orbit"
	if hv:
		var wp := p.tpos(hv)
		if not cam.is_position_behind(wp):
			HudSkin.draw_reticle(ci, "grapple" if hv.has_method("grapple_point") else "hover", cam.unproject_position(wp), t)
			ci.reticle = "hover"
	if lt:
		var wp := p.tpos(lt)
		if not cam.is_position_behind(wp):
			var sp := cam.unproject_position(wp)
			if lt.has_method("grapple_point"):
				HudSkin.draw_reticle(ci, "grapple", sp, t)
			else:
				# The ring drops on from a little larger, then four marks close in once the view holds.
				var s := 1.0 + 0.45 * ci._lock_in
				HudSkin.begin(ci, Transform2D(0.0, Vector2(s, s), 0.0, sp))
				HudSkin.draw_reticle(ci, "lock", Vector2.ZERO, t)
				HudSkin.end(ci)
				if ci._lock_k > 0.0:
					var h := lerpf(84.0, 68.0, ci._lock_k)
					_corners(ci, sp, h, h, 14.0, Color(HudSkin.WARN, ci._lock_k), 2.0)
				HudSkin.draw_range(ci, sp, wp.distance_to(p.eye_pos()))
		ci.reticle = "lock_rigid" if p.lock_rigid else "lock"

	# The reticle itself, in the beam's colour, with the charge arcs round it.
	var bcol: Color = ci._beam_col[p.beam]
	var charge := clampf(p.charge / maxf(T.charge_time, 0.01), 0.0, 1.0)
	if p.free_look or p.view_lock:
		HudSkin.draw_reticle(ci, "free", c, t, charge, bcol)
		HudSkin.sprite(ci, "chevron", c + Vector2(0.0, -58.0), Color(HudSkin.GOLD, 0.9), -PI * 0.5, 1.0, false, 0.6)
		HudSkin.sprite(ci, "chevron", c + Vector2(0.0, 58.0), Color(HudSkin.GOLD, 0.9), PI * 0.5, 1.0, false, 0.6)
		if p.view_lock:
			HudSkin.text(ci, "VIEW HELD", Vector2(c.x - 120.0, c.y + 96.0), 20, HudSkin.GOLD, "label", HORIZONTAL_ALIGNMENT_CENTER, 240.0)
	else:
		HudSkin.draw_reticle(ci, "idle", c, t, charge, bcol)
		if p.locking and lt == null and not p.orbit_on:
			# LT with nothing to lock: sidestep.
			HudSkin.sprite(ci, "chevron", c + Vector2(-40.0, 0.0), Color(HudSkin.NORMAL, 0.8), 0.0, 1.0, true, 0.6)
			HudSkin.sprite(ci, "chevron", c + Vector2(40.0, 0.0), Color(HudSkin.NORMAL, 0.8), 0.0, 1.0, false, 0.6)

func _world_scan(ci: Hud, p: Player, c: Vector2) -> void:
	var cam := p.cam
	var t := ci.spin
	var sz := ci.size
	# The zone a scan target must be in (the tweak values are shares of a 4:3 screen).
	var h := sz.y * 0.5
	_corners(ci, c, T.scan_zone_x * (4.0 / 3.0) * h, T.scan_zone_y * h, 16.0, Color(HudSkin.SCAN, 0.6))

	var eye := cam.global_position
	var far2 := T.scan_target_range * T.scan_target_range
	var count := 0
	for n in ci._scan_nodes:
		if not is_instance_valid(n):
			continue
		var node := n as Node3D
		if node == null or not node.is_inside_tree() or not node.is_visible_in_tree() or not node.is_lockable():
			continue
		var wp := p.tpos(node)
		if wp.distance_squared_to(eye) > far2 or cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		if sp.x < -20.0 or sp.x > sz.x + 20.0 or sp.y < -20.0 or sp.y > sz.y + 20.0:
			continue
		count += 1
		if State.scanned.has(node.get("scan_name")):
			HudSkin.draw_scan_marker(ci, sp, "done", t)
		elif node.has_method("scan_done"):
			HudSkin.draw_scan_marker(ci, sp, "action", t)
		else:
			HudSkin.draw_scan_marker(ci, sp, "new", t)
	ci.scan_markers = count

	var lt := p.locked()
	var tgt := lt if lt else p.hovered()
	ci.reticle = "scan"
	ci.out_of_range = false
	if tgt:
		var tp := p.tpos(tgt)
		if not cam.is_position_behind(tp):
			var sp := cam.unproject_position(tp)
			if lt == null:
				HudSkin.draw_scan_target(ci, sp, 40.0, 0.0, false, t)
				ci.reticle = "scan_hover"
			else:
				ci.reticle = "scan_lock"
				ci.out_of_range = tp.distance_to(p.eye_pos()) > T.scan_range
				if ci.out_of_range:
					HudSkin.draw_scan_target(ci, sp, 40.0, 0.0, false, t)
					HudSkin.text(ci, "OUT OF RANGE", Vector2(sp.x - 120.0, sp.y + 84.0), 20, HudSkin.WARN, "label", HORIZONTAL_ALIGNMENT_CENTER, 240.0)
				else:
					HudSkin.draw_scan_target(ci, sp, 40.0, 1.0 if lt == p.scan_done_on else p.scan_progress(), true, t)
			return
	HudSkin.draw_reticle(ci, "idle", c, t, 0.0, HudSkin.SCAN)

# ---------------------------------------------------------------- on the helmet
func _draw() -> void:
	if hud == null or hud.player == null or not is_instance_valid(hud.player):
		return
	var p := hud.player
	var sz := size
	var t := hud.spin
	var ball := p.morphed
	var scanning := p.visor == "scan" and not ball

	_energy(p, sz, t)
	if not ball:
		if p.has_power("missile"):
			HudSkin.draw_missiles(self, sz, p.missiles, p.max_missiles, p.denied_t > 0.0, t)
		HudSkin.draw_beam(self, sz, Player.BEAMS, p.beam, _owned, clampf(p.charge / maxf(T.charge_time, 0.01), 0.0, 1.0), _twist, t)
	_radar(p, sz)
	if ball:
		_ball(p, sz)
	elif scanning:
		HudSkin.draw_mode(self, sz, "SCAN VISOR")
	if hud.timer >= 0.0:
		HudSkin.draw_timer(self, sz, hud.timer, hud.timer_total, hud.timer_label, t)
	var warn := hud.warn_alpha()
	if warn > 0.0:
		HudSkin.draw_warning(self, sz, hud.warn_text, warn, t)
	if hud.msg_t > 0.0 and hud.msg != "":
		_message(sz, warn > 0.0 or hud.timer >= 0.0)
	var tip_lines := 0
	if hud.tip != "":
		tip_lines = _tip(sz)
	if hud._radio_k > 0.0 and hud.radio_text != "":
		_radio(sz, t, 3 - tip_lines)
	if hud.scan_title != "":
		_scan_panel(sz)
	frames_drawn += 1

# ---- energy: HudSkin's gauge, plus the part just lost
func _energy(p: Player, sz: Vector2, t: float) -> void:
	var per := maxi(T.tank_energy, 1)
	var e := maxi(p.energy, 0)
	var total := maxi(p.tanks, (p.max_energy - T.base_energy) / per)
	var full := mini(e / per, total)
	var cur := mini(e - full * per, HudSkin.TANK - 1)
	HudSkin.draw_energy(self, sz, full * HudSkin.TANK + cur, total * HudSkin.TANK + HudSkin.TANK - 1, t, hud.energy_low())
	var n := HudSkin.ENERGY_SEGS
	var lit := ceili(cur / float(HudSkin.TANK) * n - 0.001)
	var was := mini(ceili(hud._e_trail * T.base_energy / float(HudSkin.TANK) * n - 0.001), n)
	if was > lit:
		HudSkin.begin(self, HudSkin.left_anchor(sz))
		for i in range(lit, was):
			HudSkin.sprite(self, "seg_full", Vector2(68.0 + i * HudSkin.SEG_PITCH, 25.0), Color(HudSkin.DANGER, 0.9))
		HudSkin.end(self)

# ---- radar: the way out (doors of this room) and the thing locked or in the sights
func _radar(p: Player, sz: Vector2) -> void:
	var xf := HudSkin.draw_radar_frame(self, sz)
	HudSkin.begin(self, xf)
	var yaw := p.ball_yaw if p.morphed else p.yaw
	var here := p.global_position
	for d: Dictionary in _doors:
		_blip(d.pos, here, yaw, "pip", _door_missile if d.kind == "missile" else _door_beam, 0.7)
	var tg := p.locked()
	if tg == null:
		tg = p.hovered()
	if tg and not tg.has_method("grapple_point") and p.visor != "scan":
		_blip(p.tpos(tg), here, yaw, "dot", HudSkin.WARN, 1.0)
	elif p.orbit_on:
		_blip(p.orbit_pt, here, yaw, "dot", Color(HudSkin.WARN, 0.5), 0.8)
	HudSkin.end(self)

## One mark in the radar's own frame: the player at the origin, forward up.
## Things beyond the range sit on the rim, so the way to them still shows.
func _blip(wp: Vector3, here: Vector3, yaw: float, icon: String, col: Color, scale: float) -> void:
	var dx := wp.x - here.x
	var dz := wp.z - here.z
	var right := dx * cos(yaw) - dz * sin(yaw)
	var fwd := -dx * sin(yaw) - dz * cos(yaw)
	if fwd < 0.5:
		return
	var k := 92.0 / RADAR_RANGE
	var q := Vector2(right * k, -fwd * k)
	var centre := Vector2(0.0, -22.0)        # the arch is a circle round this point
	var off := q - centre
	if off.length() > 68.0:
		q = centre + off.normalized() * 68.0
		col.a *= 0.6
	if q.y > -6.0 or absf(q.x) > 64.0:
		return
	HudSkin.sprite(self, icon, q, col, 0.0, scale)

# ---- morph ball: bombs ready (three pips), boost charge
func _ball(p: Player, sz: Vector2) -> void:
	var has_boost := p.has_power("boost")
	if has_boost:
		HudSkin.draw_boost(self, sz, clampf(p.boost / maxf(T.boost_max, 0.01), 0.0, 1.0))
	if not p.has_power("bomb"):
		return
	var ready := maxi(T.bomb_max - get_tree().get_node_count_in_group("bombs"), 0)
	HudSkin.begin(self, HudSkin.on_arc(sz, HudSkin.BOTTOM, 0.0))
	var x0 := -(T.bomb_max - 1) * 13.0
	var y := -16.0                # the lip row, under the boost gauge and clear of the lesson line
	HudSkin.smoke(self, Rect2(x0 - 40.0, y - 18.0, -x0 * 2.0 + 80.0, 36.0), 0.4)
	for i in T.bomb_max:
		var q := Vector2(x0 + i * 26.0, y)
		if i < ready:
			HudSkin.sprite(self, "dot", q, HudSkin.WARN, 0.0, 1.0, false, 0.6)
		else:
			HudSkin.sprite(self, "dot", q, Color(HudSkin.DIM, 0.3), 0.0, 0.7)
	HudSkin.end(self)

# ---- message line: a room or area name gets the title treatment
func _message(sz: Vector2, top_busy: bool) -> void:
	if hud.msg != _msg_seen:
		_msg_seen = hud.msg
		_msg_area = false
		_msg_a = _msg_seen
		_msg_b = ""
		var g := Game.inst
		if g and g.world and g.world.current != "":
			var room := g.world.room_name().to_upper()
			var area := RoomDB.area_name(RoomDB.area(g.world.current)).to_upper()
			if room != "" and _msg_seen == room:
				_msg_area = true
				_msg_b = area if area != room else ""
			elif area != "" and _msg_seen == area:
				_msg_area = true
		if not _msg_area and HudSkin.text_width(_msg_seen, 26, "label") > minf(sz.x - 360.0, 940.0):
			var cut := _split(_msg_seen)
			_msg_a = _msg_seen.substr(0, cut).strip_edges()
			_msg_b = _msg_seen.substr(cut).strip_edges()
	var a := clampf(hud.msg_t / 0.5, 0.0, 1.0) * clampf((hud.MSG_TIME - hud.msg_t) / 0.3, 0.0, 1.0)
	if _msg_area:
		# Under the countdown or a warning the name sits a little lower.
		HudSkin.begin(self, Transform2D(0.0, Vector2(0.0, 44.0 if top_busy else 0.0)))
		HudSkin.draw_area_name(self, sz, _msg_a, _msg_b, a)
		HudSkin.end(self)
	elif _msg_b == "":
		HudSkin.draw_message(self, sz, _msg_a, a)
	else:
		HudSkin.begin(self, Transform2D(0.0, Vector2(0.0, -16.0)))
		HudSkin.draw_message(self, sz, _msg_a, a)
		HudSkin.begin(self, Transform2D(0.0, Vector2(0.0, 18.0)))
		HudSkin.draw_message(self, sz, _msg_b, a)
		HudSkin.end(self)

## Where to break a line in two: at a clause break ("   ", ". ", ": ") or else a
## space, whichever is nearest the middle.
static func _split(s: String) -> int:
	var mid := s.length() / 2
	var best := -1
	for sep: String in ["   ", ". ", ": ", ", ", " "]:
		var i := s.find(sep)
		while i >= 0:
			var at := i + (0 if sep == "   " or sep == " " else sep.length() - 1)
			if best < 0 or absi(at - mid) < absi(best - mid):
				best = at
			i = s.find(sep, i + 1)
		if best >= 0 and absi(best - mid) < s.length() / 4:
			break
	return best if best > 0 else mid

# ---- lesson line. Returns how many lines it took.
func _tip(sz: Vector2) -> int:
	if hud.tip != _tip_seen:
		_tip_seen = hud.tip
		_tip_a = _tip_seen
		_tip_b = ""
		_tip_w = HudSkin.text_width(_tip_seen, HudSkin.PX_TIP)
		if _tip_w > sz.x * 0.8 - 8.0:
			var cut := _split(_tip_seen)
			_tip_a = _tip_seen.substr(0, cut).strip_edges()
			_tip_b = _tip_seen.substr(cut).strip_edges()
			_tip_w = minf(maxf(HudSkin.text_width(_tip_a, HudSkin.PX_TIP), HudSkin.text_width(_tip_b, HudSkin.PX_TIP)), sz.x * 0.8)
	if _tip_b == "":
		HudSkin.draw_tip(self, sz, _tip_a)
		return 1
	# Too long for HudSkin's one-line plate: the same plate, two lines tall.
	HudSkin.begin(self, HudSkin.on_arc(sz, HudSkin.BOTTOM, 0.0))
	var r := Rect2(-_tip_w * 0.5 - 40.0, -140.0, _tip_w + 80.0, 68.0)
	HudSkin.draw_panel(self, "tip", r)
	HudSkin.sprite(self, "chevron", r.position + Vector2(20.0, 34.0), HudSkin.GOLD)
	HudSkin.sprite(self, "chevron", Vector2(r.end.x - 20.0, r.position.y + 34.0), HudSkin.GOLD, 0.0, 1.0, true)
	HudSkin.text(self, _tip_a, Vector2(-_tip_w * 0.5, r.position.y + 28.0), HudSkin.PX_TIP, HudSkin.TEXT, "ui", HORIZONTAL_ALIGNMENT_CENTER, _tip_w)
	HudSkin.text(self, _tip_b, Vector2(-_tip_w * 0.5, r.position.y + 56.0), HudSkin.PX_TIP, HudSkin.TEXT, "ui", HORIZONTAL_ALIGNMENT_CENTER, _tip_w)
	HudSkin.end(self)
	return 2

# ---- comms. HudSkin shows three lines at most: longer lines are shown a page
# at a time (fewer lines a page while a lesson line is up, so they never meet).
func _radio(sz: Vector2, t: float, fit: int) -> void:
	var w := minf(sz.x * 0.58, 760.0)
	fit = maxi(fit, 1)
	if hud.radio_text != _radio_seen or hud.radio_speaker != _radio_who or fit != _radio_fit:
		_radio_seen = hud.radio_text
		_radio_who = hud.radio_speaker
		_radio_fit = fit
		_radio_sw = HudSkin.text_width(_radio_who, 20, "label") + 22.0
		_radio_pages.clear()
		_para.clear()
		_para.width = w - 36.0
		_para.add_string(_radio_seen, HudSkin.font("mono"), RADIO_PX)
		var n := _para.get_line_count()
		var i := 0
		while i < n:
			var from := _para.get_line_range(i).x
			var to := _para.get_line_range(mini(i + fit, n) - 1).y
			_radio_pages.append(_radio_seen.substr(from, to - from).strip_edges())
			i += fit
		if _radio_pages.is_empty():
			_radio_pages.append(_radio_seen)
	var pages := _radio_pages.size()
	var left := clampf(hud.radio_t / maxf(hud._radio_len, 0.01), 0.0, 1.0)
	var page := clampi(int((1.0 - left) * pages), 0, pages - 1)
	var a := hud._radio_k
	HudSkin.draw_radio(self, sz, _radio_who, _radio_pages[page], a, t)
	# Ours: the time this line has left (the rule burns down), and a mark for
	# each page or line still to come.
	HudSkin.begin(self, HudSkin.on_arc(sz, HudSkin.BOTTOM, 0.0))
	var x0 := -w * 0.5 + 36.0 + _radio_sw + 8.0
	var x1 := w * 0.5
	var y := -206.0 + 13.5
	HudSkin.line(self, Vector2(x0, y), Vector2(lerpf(x0, x1, left), y), Color(HudSkin.GOLD, 0.9 * a), 1.5)
	var more := mini(pages - 1 - page + hud.radio_queue.size(), 6)
	for i in more:
		HudSkin.sprite(self, "pip", Vector2(x1 - 6.0 - i * 9.0, y - 11.0), Color(HudSkin.GOLD, 0.85 * a), 0.0, 0.8)
	HudSkin.end(self)

# ---- scan result: the game is paused while this is up
func _scan_panel(sz: Vector2) -> void:
	var w := minf(sz.x * 0.62, 800.0)
	if hud.scan_title != _scan_seen_t or hud.scan_body != _scan_seen_b:
		_scan_seen_t = hud.scan_title
		_scan_seen_b = hud.scan_body
		_scan_t = _scan_seen_t.to_upper()
		_scan_b = _scan_seen_b
		_scan_c = hud.scan_cat.to_upper()
		# The title must fit its row; the category plate shares that row when there is room.
		var room := w - 60.0
		while _scan_t.length() > 4 and HudSkin.text_width(_scan_t, HudSkin.PX_HEAD, "label") > room:
			_scan_t = _scan_t.substr(0, _scan_t.length() - 4).strip_edges() + "..."
		if _scan_c != "" and HudSkin.text_width(_scan_t, HudSkin.PX_HEAD, "label") + HudSkin.text_width(_scan_c, HudSkin.PX_LABEL, "label") + 24.0 + 28.0 > room:
			_scan_c = ""
		# The body must fit the screen: HudSkin's panel grows with it and never scrolls.
		var mono := HudSkin.font("mono")
		_para.clear()
		_para.width = w - 60.0
		_para.add_string(_scan_b, mono, HudSkin.PX_BODY)
		var fit := maxi(int((sz.y - 120.0 - 76.0 - 52.0 - 28.0) / mono.get_height(HudSkin.PX_BODY)), 1)
		if _para.get_line_count() > fit:
			_scan_b = _scan_b.substr(0, maxi(_para.get_line_range(fit - 1).y - 4, 0)).strip_edges() + "..."
	var k := 1.0 - (1.0 - hud._scan_k) * (1.0 - hud._scan_k)
	draw_rect(Rect2(-60.0, -60.0, sz.x + 120.0, sz.y + 120.0), Color(0.0, 0.02, 0.05, 0.5 * k))
	var prompt := "RELEASE LT" if Controls.using_pad else ("RELEASE LOCK" if Controls.touch_active else "RELEASE SHIFT")
	# The panel opens from its middle line.
	var ky := maxf(k, 0.02)
	HudSkin.begin(self, Transform2D(0.0, Vector2(1.0, ky), 0.0, Vector2(-position.x, sz.y * 0.5 * (1.0 - ky) - position.y)))
	HudSkin.draw_scan_panel(self, sz, _scan_t, _scan_c, _scan_b, hud.scan_new, prompt)
	HudSkin.end(self)
