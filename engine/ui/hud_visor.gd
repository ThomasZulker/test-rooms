extends Control
## The "visor" look of the HUD: the art team's helmet (HudSkin,
## scripts/art/hud_skin.gd) fed with the real game values. hud.gd owns every
## value, timer and queue; this file only draws. hud.gd loads it by path and
## only when the art files are there (UiKit.art()), so nothing else may name
## this script or HudSkin directly.
##
## The pieces, in draw order:
##   glass          HudSkin.glass(), first child of the HUD: the one full-screen
##                  shader pass (tint, dust, hit flash, low energy, scan, alarm,
##                  charge glow)
##   draw_world()   called from the HUD's own _draw: marks that sit on the
##                  world (reticles, lock, scan points). They never sway.
##   this Control   the helmet layer. Its position is the helmet sway. It
##                  draws nothing itself; its four parts do:
##     energy       the energy gauge
##     weapons      missiles, the beam dial
##     fixtures     radar frame, visor / ball form read-outs, the lesson line
##     panels       radar blips, countdown, warning, message, comms, scan result
##   frame          HudSkin.frame(), last: the rim in front of the display
##
## A part keeps its picture until refresh() sees that something it shows has
## changed (or is animating), so a quiet HUD is not drawn again every frame.
## Text is laid out when it changes, never per frame.
##
## HudSkin has no helper for: the lock brackets and lock-in, the orbit point
## ring, free-look and sidestep marks, the scan zone, "out of range", the
## energy just lost, bombs, radar blips, tips and messages too long for one
## line. Two of its helpers are not used: draw_radio (ours has a backing
## plate, pages, the time left and the queue) and draw_range (ours sits clear
## of the lock brackets). Those are drawn here from the skin's colours, fonts
## and atlas sprites.

const RADIO_PX := 22
const RADIO_Y := -212.0        # top of the comms header, from the bottom arc
const RADIO_LIFT := 30.0       # how much higher it sits over a lesson of two lines
const PLATE := Color(0.012, 0.05, 0.07, 0.76)   # backing plate (under 0.8, so the element shader leaves it dark)
const RADAR_RANGE := 34.0      # metres from the player to the top of the radar arch
const CORNER_ROT := [0.0, PI * 0.5, PI, -PI * 0.5]   # the corner piece turned for Hud.CORNERS: top left, top right, bottom right, bottom left
const P_DAMAGE := &"damage"
const P_LOW := &"low_energy"
const P_SCAN := &"scan"
const P_CHARGE := &"charge"
const P_ALARM := &"alarm"
const P_BEAM := &"beam_color"
const P_FLICKER := &"flicker"

## A piece of the helmet layer: painted by a function of the layer, and only
## when the layer asks for it.
class Part extends Control:
	var paint: Callable
	var hud: Hud
	var drawn := 0            # times painted
	var usec := 0             # time spent painting while hud.cost_on

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		use_parent_material = true

	func _draw() -> void:
		if hud.cost_on:
			var t0 := Time.get_ticks_usec()
			paint.call(self)
			var dt := Time.get_ticks_usec() - t0
			usec += dt
			hud.cost_usec += dt
		else:
			paint.call(self)
		drawn += 1

var hud: Hud
var glass: ColorRect
var frame: Control
var element: ShaderMaterial
var energy: Part
var weapons: Part
var fixtures: Part
var panels: Part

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
var _doors_rev := 0
var _door_beam: Color
var _door_missile: Color
var _para := TextParagraph.new()
# What each part last showed (refresh() compares, a difference repaints it).
var _gk := PackedInt64Array()
var _pk := PackedInt64Array()
var _dirty := false
var _live_was := false
var _tip_key := ""
var _scan_key := ""
# Values worked out once a frame in refresh() and used when painting.
var _e_total := 0
var _e_full := 0
var _e_cur := 0
var _e_lit := 0
var _e_was := 0
var _e_low := false
var _charge := 0.0
var _radar_xf := Transform2D.IDENTITY
# What was last laid out, so text is measured once and not every frame.
var _msg_seen := ""
var _msg_area := false
var _msg_a := ""
var _msg_b := ""
var _tip_seen := ""
var _tip_a := ""
var _tip_b := ""
var _tip_w := 0.0
var _radio_rev := -1
var _radio_page := -1
var _radio_fit := 0
var _radio_w := 0.0
var _radio_sw := 0.0
var _radio_para := TextParagraph.new()
var _range_seen := -1
var _range_s := ""
var _range_w := 0.0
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
	_gk.resize(11)
	_pk.resize(8)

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
	# Pieces of the rim that share a texture next to each other: they go to the
	# screen in one draw call a texture (the lights stay last, on top).
	var pieces := frame.get_children()
	pieces.sort_custom(func(a: Node, b: Node) -> bool: return _piece_order(a) < _piece_order(b))
	for i in pieces.size():
		frame.move_child(pieces[i], i)
	element = HudSkin.element_material()
	var pal: Dictionary = hud.skin
	_door_beam = pal.door_beam
	_door_missile = pal.door_missile
	energy = _part("Energy", _paint_energy)
	weapons = _part("Weapons", _paint_weapons)
	fixtures = _part("Fixtures", _paint_fixtures)
	panels = _part("Panels", _paint_panels)

func _part(part_name: String, paint: Callable) -> Part:
	var part := Part.new()
	part.name = part_name
	part.hud = hud
	part.paint = paint
	add_child(part)
	return part

static func _piece_order(n: Node) -> String:
	var t := n as TextureRect
	if t == null or t.texture == null or t.texture.resource_path == "":
		return "~" + str(n.get_index())           # the lights and anything unknown: last, in their own order
	return t.texture.resource_path + str(n.get_index())

## Show or hide the whole helmet (the HUD switches between its two looks).
func show_look(on: bool) -> void:
	visible = on
	glass.visible = on
	frame.visible = on
	hud.material = element if on else null
	position = Vector2.ZERO
	if on and hud.player and is_instance_valid(hud.player):
		_gk.fill(-1)
		_pk.fill(-1)
		refresh()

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
				_doors_rev += 1
				for id in RoomDB.doors_of(_room):
					_doors.append(RoomDB.doors[id])
				_alarm_flag = RoomDB.meta(_room).get("alarm_flag", "")
			_alarm_room = _alarm_flag != "" and State.flag(_alarm_flag)

func _gkey(i: int, v: int) -> void:
	if _gk[i] != v:
		_gk[i] = v
		_dirty = true

func _pkey(i: int, v: int) -> void:
	if _pk[i] != v:
		_pk[i] = v
		_dirty = true

## Every frame the HUD draws, from the HUD (also while a scan result holds the
## game): repaint the parts whose content changed or is moving.
func refresh() -> void:
	var p := hud.player
	var sz := size
	var ball := p.morphed
	var scanning := p.visor == "scan"
	var size_key := int(sz.x) * 8192 + int(sz.y)

	# ---- energy (low energy pulses with the clock)
	_dirty = false
	var segs := HudSkin.ENERGY_SEGS
	_e_total = hud.e_total
	_e_full = hud.e_full
	_e_cur = mini(hud.e_cur, HudSkin.TANK - 1)
	_e_low = hud.energy_low()
	_e_lit = ceili(_e_cur / float(HudSkin.TANK) * segs - 0.001)
	_e_was = mini(ceili(hud._e_trail * T.base_energy / float(HudSkin.TANK) * segs - 0.001), segs)
	_gkey(0, size_key)
	_gkey(1, (_e_total * 64 + _e_full) * 128 + _e_cur)
	_gkey(2, maxi(_e_was, _e_lit) * 2 + int(_e_low))
	if _dirty or _e_low:
		energy.queue_redraw()

	# ---- weapons (a refused missile and a full charge flicker)
	_dirty = false
	_charge = clampf(p.charge / maxf(T.charge_time, 0.01), 0.0, 1.0)
	var denied := p.denied_t > 0.0
	var owned := 0
	for i in 4:
		if _owned[i]:
			owned |= 1 << i
	_gkey(3, size_key)
	_gkey(4, (hud.m_cur * 4096 + hud.m_max) * 4 + int(p.has_power("missile")) * 2 + int(denied))
	_gkey(5, (hud.beam_i * 16 + owned) * 2 + int(ball))
	_gkey(6, roundi(_charge * 255.0))
	_gkey(7, roundi(_twist * 400.0))
	if _dirty or ((denied or _charge >= 0.999) and not ball):
		weapons.queue_redraw()

	# ---- fixtures
	_dirty = false
	_gkey(8, size_key)
	_gkey(9, 2 if ball else int(scanning))
	if ball:
		var bombs := get_tree().get_node_count_in_group("bombs") if p.has_power("bomb") else -1
		var boost := roundi(clampf(p.boost / maxf(T.boost_max, 0.01), 0.0, 1.0) * 560.0) if p.has_power("boost") else -1
		_gkey(10, boost * 16 + bombs)
	if hud.tip != _tip_key:
		_tip_key = hud.tip
		_dirty = true
	if _dirty:
		fixtures.queue_redraw()

	# ---- panels
	_dirty = false
	var here := p.global_position
	var yaw := p.ball_yaw if ball else p.yaw
	_pkey(0, size_key)
	_pkey(1, roundi(here.x * 4.0) * 65536 + roundi(here.z * 4.0))
	_pkey(2, roundi(yaw * 180.0))
	var tg := p.locked()
	if tg == null:
		tg = p.hovered()
	if tg:
		var tp := p.tpos(tg)
		_pkey(3, tg.get_instance_id())
		_pkey(4, roundi(tp.x * 4.0) * 65536 + roundi(tp.z * 4.0))
	elif p.orbit_on:
		_pkey(3, 1)
		_pkey(4, roundi(p.orbit_pt.x * 4.0) * 65536 + roundi(p.orbit_pt.z * 4.0))
	else:
		_pkey(3, 0)
	_pkey(5, _doors_rev * 2 + int(scanning))
	var reading := 0 if hud.scan_title == "" else (1 if hud._scan_k < 1.0 else 2)
	_pkey(6, (reading * 2 + int(Controls.using_pad)) * 2 + int(Controls.touch_active))
	_pkey(7, (hash(hud.boss_name) % 1000000) * 1000000 + roundi(hud.boss_frac * 900.0) * 1000 + roundi(hud.boss_trail * 900.0) if hud.boss_name != "" else 0)
	if hud.scan_title != _scan_key:
		_scan_key = hud.scan_title
		_dirty = true
	# The countdown, a warning, a message, comms and an opening panel move every
	# frame (not while a scan result holds the game: then only the panel moves).
	var live := reading == 1 or (reading == 0 and (hud.timer >= 0.0 or hud.warn_alpha() > 0.0 \
		or (hud.msg_t > 0.0 and hud.msg_shown != "") or (hud._radio_k > 0.0 and hud.radio_text != "")))
	if _dirty or live or _live_was:
		panels.queue_redraw()
	_live_was = live

func _arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, w := 2.0) -> void:
	ci.draw_arc(c, r, a0, a1, 10, Color(HudSkin.SHADOW, HudSkin.SHADOW.a * col.a), w + 3.0, true)
	ci.draw_arc(c, r, a0, a1, 10, col, w, true)

## Four corner marks round p, their angles hx and hy out: the skin's corner
## piece (four sprites of the atlas, where lines would be sixteen strokes).
func _corners(ci: CanvasItem, p: Vector2, hx: float, hy: float, arm: float, col: Color) -> void:
	var s := arm / 22.0                       # the piece's arms are 22 px long
	for i in 4:
		var k: Vector2 = hud.CORNERS[i]
		var rot: float = CORNER_ROT[i]
		# The angle of the piece is 11 px up and left of its middle.
		HudSkin.sprite(ci, "corner", p + Vector2(k.x * hx, k.y * hy) + Vector2(11.0, 11.0).rotated(rot) * s, col, rot, s, false, 0.5)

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
				var h := lerpf(84.0, 68.0, ci._lock_k)
				if ci._lock_k > 0.0:
					_corners(ci, sp, h, h, 16.0, Color(HudSkin.WARN, ci._lock_k))
				_range(ci, sp, h, wp.distance_to(p.eye_pos()))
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

## The distance to the lock, on a flag off the top right corner of the
## brackets. Near the right or the top of the view it flips to the other side.
func _range(ci: Hud, sp: Vector2, h: float, metres: float) -> void:
	var dm := roundi(metres * 10.0)
	if dm != _range_seen:
		_range_seen = dm
		_range_s = "%d.%d m" % [dm / 10, dm % 10]
		_range_w = HudSkin.text_width(_range_s, 20, "mono")
	var sx := -1.0 if sp.x + h + _range_w + 22.0 > ci.size.x - 48.0 else 1.0
	var sy := 1.0 if sp.y - h - 30.0 < 96.0 else -1.0
	var k := sp + Vector2(sx * h, sy * h)
	HudSkin.line(ci, k, k + Vector2(sx * (_range_w + 16.0), 0.0), Color(HudSkin.WARN, 0.8))
	var tx := k.x + 10.0 if sx > 0.0 else k.x - 10.0 - _range_w
	HudSkin.text(ci, _range_s, Vector2(tx, k.y - 7.0 if sy < 0.0 else k.y + 21.0), 20, HudSkin.WARN, "mono")

func _world_scan(ci: Hud, p: Player, c: Vector2) -> void:
	var cam := p.cam
	var t := ci.spin
	var sz := ci.size
	# The zone a scan target must be in (the tweak values are shares of a 4:3 screen).
	var h := sz.y * 0.5
	_corners(ci, c, T.scan_zone_x * (4.0 / 3.0) * h, T.scan_zone_y * h, 18.0, Color(HudSkin.SCAN, 0.7))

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
		if not ci.marker_seen(node, wp):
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
				if ci.scan_title != "":
					# The result is up: closed jaws only (the gauge would show through the panel).
					HudSkin.draw_scan_target(ci, sp, 40.0, 1.0, false, 0.0)
				elif ci.out_of_range:
					HudSkin.draw_scan_target(ci, sp, 40.0, 0.0, false, t)
					HudSkin.text(ci, "OUT OF RANGE", Vector2(sp.x - 120.0, sp.y + 84.0), 20, HudSkin.WARN, "label", HORIZONTAL_ALIGNMENT_CENTER, 240.0)
				else:
					HudSkin.draw_scan_target(ci, sp, 40.0, 1.0 if lt == p.scan_done_on else p.scan_progress(), true, t)
			return
	HudSkin.draw_reticle(ci, "idle", c, t, 0.0, HudSkin.SCAN)

# ---------------------------------------------------------------- on the helmet
## The energy part: HudSkin's gauge, plus the part just lost.
func _paint_energy(ci: CanvasItem) -> void:
	var sz := size
	HudSkin.draw_energy(ci, sz, _e_full * HudSkin.TANK + _e_cur, _e_total * HudSkin.TANK + HudSkin.TANK - 1, hud.spin, _e_low)
	if _e_was > _e_lit:
		HudSkin.begin(ci, HudSkin.left_anchor(sz))
		for i in range(_e_lit, _e_was):
			HudSkin.sprite(ci, "seg_full", Vector2(68.0 + i * HudSkin.SEG_PITCH, 25.0), Color(HudSkin.DANGER, 0.9))
		HudSkin.end(ci)

## The weapons part: missiles and the beam dial (neither shows in ball form).
func _paint_weapons(ci: CanvasItem) -> void:
	var p := hud.player
	if p == null or not is_instance_valid(p) or p.morphed:
		return
	var sz := size
	if p.has_power("missile"):
		HudSkin.draw_missiles(ci, sz, hud.m_cur, hud.m_max, p.denied_t > 0.0, hud.spin)
	HudSkin.draw_beam(ci, sz, Player.BEAMS, hud.beam_i, _owned, _charge, _twist, hud.spin)

## The fixtures part: what stands still until the visor, the form or the lesson changes.
func _paint_fixtures(ci: CanvasItem) -> void:
	var p := hud.player
	if p == null or not is_instance_valid(p):
		return
	var sz := size
	_radar_xf = HudSkin.draw_radar_frame(ci, sz)
	if p.morphed:
		_ball(ci, p, sz)
	elif p.visor == "scan":
		HudSkin.draw_mode(ci, sz, "SCAN VISOR")
	if hud.tip != "":
		_tip(ci, sz)

## The panels part: what comes and goes, and the marks on the radar.
func _paint_panels(ci: CanvasItem) -> void:
	var p := hud.player
	if p == null or not is_instance_valid(p):
		return
	var sz := size
	var t := hud.spin
	_radar(ci, p)
	if hud.timer >= 0.0:
		HudSkin.draw_timer(ci, sz, hud.timer, hud.timer_total, hud.timer_label, t)
	if hud.boss_name != "":
		_boss(ci, sz)
	var warn := hud.warn_alpha()
	if warn > 0.0:
		HudSkin.draw_warning(ci, sz, hud.warn_text, warn, t)
	if hud.msg_t > 0.0 and hud.msg_shown != "":
		_message(ci, sz, warn > 0.0 or hud.timer >= 0.0)
	if hud._radio_k > 0.0 and hud.radio_text != "":
		var tip_rows := _tip_lines(sz) if hud.tip != "" else 0
		_radio(ci, sz, t, 3 if tip_rows == 0 else 2, RADIO_LIFT if tip_rows == 2 else 0.0)
	if hud.scan_title != "":
		_scan_panel(ci, sz)

# ---- boss bar: the name over a bar on the top arc (under the countdown, and under a warning too, when a countdown runs)
func _boss(ci: CanvasItem, sz: Vector2) -> void:
	var w := 460.0
	var x := -w * 0.5
	var down := 0.0
	if hud.timer >= 0.0:
		down = 150.0 if hud.warn_alpha() > 0.0 else 100.0
	HudSkin.begin(ci, HudSkin.on_arc(sz, HudSkin.TOP, 0.0) * Transform2D(0.0, Vector2(0.0, down)))
	HudSkin.smoke(ci, Rect2(x - 50.0, -20.0, w + 100.0, 84.0), 0.5)
	HudSkin.text(ci, hud.boss_name, Vector2(x, 16.0), HudSkin.PX_LABEL, HudSkin.GOLD, "label", HORIZONTAL_ALIGNMENT_CENTER, w)
	var r := Rect2(x, 28.0, w, 9.0)
	ci.draw_rect(r, Color(HudSkin.DANGER, 0.16))
	if hud.boss_trail > hud.boss_frac:
		ci.draw_rect(Rect2(r.position, Vector2(w * hud.boss_trail, r.size.y)), Color(HudSkin.TEXT, 0.75))
	ci.draw_rect(Rect2(r.position, Vector2(w * hud.boss_frac, r.size.y)), HudSkin.DANGER)
	HudSkin.ruler(ci, Vector2(x, 42.0), Vector2(x + w, 42.0), HudSkin.DANGER, 11.5, 5, 1.0, hud.boss_frac)
	HudSkin.end(ci)

# ---- radar: the way out (doors of this room) and the thing locked or in the sights
func _radar(ci: CanvasItem, p: Player) -> void:
	HudSkin.begin(ci, _radar_xf)
	var yaw := p.ball_yaw if p.morphed else p.yaw
	var here := p.global_position
	for d: Dictionary in _doors:
		_blip(ci, d.pos, here, yaw, "pip", _door_missile if d.kind == "missile" else _door_beam, 0.7)
	var tg := p.locked()
	if tg == null:
		tg = p.hovered()
	if tg and not tg.has_method("grapple_point") and p.visor != "scan":
		_blip(ci, p.tpos(tg), here, yaw, "dot", HudSkin.WARN, 1.0)
	elif p.orbit_on:
		_blip(ci, p.orbit_pt, here, yaw, "dot", Color(HudSkin.WARN, 0.5), 0.8)
	HudSkin.end(ci)

## One mark in the radar's own frame: the player at the origin, forward up.
## Things beyond the range sit on the rim, so the way to them still shows.
func _blip(ci: CanvasItem, wp: Vector3, here: Vector3, yaw: float, icon: String, col: Color, scale: float) -> void:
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
	HudSkin.sprite(ci, icon, q, col, 0.0, scale)

# ---- ball form: its name on the lip; above it one row, the bombs ready and the boost charge
func _ball(ci: CanvasItem, p: Player, sz: Vector2) -> void:
	HudSkin.draw_mode(ci, sz, "BALL FORM", HudSkin.WARN)
	var has_boost := p.has_power("boost")
	var has_bomb := p.has_power("bomb")
	if not has_boost and not has_bomb:
		return
	var n: int = T.bomb_max if has_bomb else 0
	var bombs_w := n * 26.0 + (12.0 if has_boost and n > 0 else 0.0)
	var x := -(bombs_w + (136.0 if has_boost else 0.0)) * 0.5
	HudSkin.begin(ci, HudSkin.on_arc(sz, HudSkin.BOTTOM, 0.0))
	if has_bomb:
		var ready := maxi(n - get_tree().get_node_count_in_group("bombs"), 0)
		HudSkin.smoke(ci, Rect2(x - 14.0, -70.0, n * 26.0 + 28.0, 36.0), 0.4)
		for i in n:
			var q := Vector2(x + 13.0 + i * 26.0, -53.0)
			if i < ready:
				HudSkin.sprite(ci, "beam_pulse", q, HudSkin.WARN, 0.0, 0.8, false, 0.6)
			else:
				HudSkin.sprite(ci, "marker_done", q, Color(HudSkin.WARN, 0.4), 0.0, 0.9)
	if has_boost:
		HudSkin.draw_gauge(ci, Vector2(x + bombs_w, -62.0), 136.0, clampf(p.boost / maxf(T.boost_max, 0.01), 0.0, 1.0), HudSkin.WARN)
	HudSkin.end(ci)

# ---- message line: a room or area name gets the title treatment
func _message(ci: CanvasItem, sz: Vector2, top_busy: bool) -> void:
	if hud.msg_shown != _msg_seen:
		_msg_seen = hud.msg_shown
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
		var max_w := minf(sz.x - 360.0, 940.0)
		if not _msg_area and HudSkin.text_width(_msg_seen, 26, "label") > max_w:
			var two := Hud.two_lines(_msg_seen, HudSkin.font("label"), 26, max_w)
			_msg_a = two[0]
			_msg_b = two[1]
	var a := clampf(hud.msg_t / 0.5, 0.0, 1.0) * clampf((hud.MSG_TIME - hud.msg_t) / 0.3, 0.0, 1.0)
	if _msg_area:
		# Under the countdown or a warning the name sits a little lower.
		HudSkin.begin(ci, Transform2D(0.0, Vector2(0.0, 44.0 if top_busy else 0.0)))
		HudSkin.draw_area_name(ci, sz, _msg_a, _msg_b, a)
		HudSkin.end(ci)
	elif _msg_b == "":
		HudSkin.draw_message(ci, sz, _msg_a, a)
	else:
		# Two lines: the second where one line would be, the first above it
		# (below it is where a lock shows its range).
		HudSkin.begin(ci, Transform2D(0.0, Vector2(0.0, -34.0)))
		HudSkin.draw_message(ci, sz, _msg_a, a)
		HudSkin.end(ci)
		HudSkin.draw_message(ci, sz, _msg_b, a)

# ---- lesson line
## Lay the lesson line out (once per text). Returns how many lines it takes.
func _tip_lines(sz: Vector2) -> int:
	if hud.tip != _tip_seen:
		_tip_seen = hud.tip
		_tip_a = _tip_seen
		_tip_b = ""
		_tip_w = HudSkin.text_width(_tip_seen, HudSkin.PX_TIP)
		if _tip_w > sz.x * 0.8 - 8.0:
			var two := Hud.two_lines(_tip_seen, HudSkin.font("ui"), HudSkin.PX_TIP, sz.x * 0.8)
			_tip_a = two[0]
			_tip_b = two[1]
			_tip_w = maxf(HudSkin.text_width(_tip_a, HudSkin.PX_TIP), HudSkin.text_width(_tip_b, HudSkin.PX_TIP))
	return 1 if _tip_b == "" else 2

func _tip(ci: CanvasItem, sz: Vector2) -> void:
	if _tip_lines(sz) == 1:
		HudSkin.draw_tip(ci, sz, _tip_a)
		return
	# Too long for HudSkin's one-line plate: the same plate, two lines tall.
	HudSkin.begin(ci, HudSkin.on_arc(sz, HudSkin.BOTTOM, 0.0))
	var r := Rect2(-_tip_w * 0.5 - 40.0, -140.0, _tip_w + 80.0, 68.0)
	HudSkin.draw_panel(ci, "tip", r)
	HudSkin.sprite(ci, "chevron", r.position + Vector2(20.0, 34.0), HudSkin.GOLD)
	HudSkin.sprite(ci, "chevron", Vector2(r.end.x - 20.0, r.position.y + 34.0), HudSkin.GOLD, 0.0, 1.0, true)
	HudSkin.text(ci, _tip_a, Vector2(-_tip_w * 0.5, r.position.y + 28.0), HudSkin.PX_TIP, HudSkin.TEXT, "ui", HORIZONTAL_ALIGNMENT_CENTER, _tip_w)
	HudSkin.text(ci, _tip_b, Vector2(-_tip_w * 0.5, r.position.y + 56.0), HudSkin.PX_TIP, HudSkin.TEXT, "ui", HORIZONTAL_ALIGNMENT_CENTER, _tip_w)
	HudSkin.end(ci)

# ---- comms: speaker plate and up to three lines on a dark plate, above the
# lesson line. A longer line is shown a page at a time (fewer lines a page
# while a lesson line is up, and the box a row higher over a lesson of two
# lines, so the two never meet). The rule beside the name burns down with the
# time left; a mark stands for each page or line to come.
func _radio(ci: CanvasItem, sz: Vector2, t: float, fit: int, lift: float) -> void:
	var w := minf(sz.x * 0.58, 760.0)
	var mono := HudSkin.font("mono")
	var page := hud.radio_page(mono, RADIO_PX, w - 36.0, fit)
	if hud.radio_rev != _radio_rev or hud.radio_page_i != _radio_page or fit != _radio_fit or w != _radio_w:
		_radio_rev = hud.radio_rev
		_radio_page = hud.radio_page_i
		_radio_fit = fit
		_radio_w = w
		_radio_sw = HudSkin.text_width(hud.radio_speaker, 20, "label") + 22.0
		_radio_para.clear()
		_radio_para.width = w - 36.0
		_radio_para.add_string(page, mono, RADIO_PX)
	var a := hud._radio_k
	var gold := Color(HudSkin.GOLD, a)
	var o := Vector2(-w * 0.5, RADIO_Y - lift)
	var text_at := o + Vector2(36.0, 31.0)
	HudSkin.begin(ci, HudSkin.on_arc(sz, HudSkin.BOTTOM, 0.0))
	var plate := Rect2(o.x - 14.0, o.y - 10.0, w + 28.0, 41.0 + _radio_para.get_size().y + 10.0)
	HudSkin.draw_chip(ci, "solid", plate, Color(PLATE, PLATE.a * a))
	HudSkin.draw_chip(ci, "line", plate, Color(HudSkin.NORMAL, 0.3 * a))
	HudSkin.sprite(ci, "radio", o + Vector2(15.0, 13.0), gold, 0.0, 0.9 + 0.06 * sin(t * 9.0))
	HudSkin.draw_chip(ci, "line", Rect2(o.x + 36.0, o.y, _radio_sw, 27.0), gold)
	HudSkin.text(ci, hud.radio_speaker, o + Vector2(47.0, 20.5), 20, gold, "label")
	var x0 := o.x + 36.0 + _radio_sw + 8.0
	var x1 := o.x + w
	var y := o.y + 13.5
	HudSkin.line(ci, Vector2(x0, y), Vector2(x1, y), Color(gold, 0.35 * a))
	HudSkin.line(ci, Vector2(x0, y), Vector2(lerpf(x0, x1, hud.radio_left()), y), Color(HudSkin.GOLD, 0.9 * a), 1.5)
	for i in mini(hud.radio_waiting(), 6):
		HudSkin.sprite(ci, "pip", Vector2(x1 - 6.0 - i * 9.0, y - 11.0), Color(HudSkin.GOLD, 0.85 * a), 0.0, 0.8)
	var rid := ci.get_canvas_item()
	_radio_para.draw_outline(rid, text_at, 5, Color(HudSkin.SHADOW, HudSkin.SHADOW.a * a))
	_radio_para.draw(rid, text_at, Color(HudSkin.TEXT, a))
	HudSkin.end(ci)

# ---- scan result: the game is paused while this is up
func _scan_panel(ci: CanvasItem, sz: Vector2) -> void:
	var w := minf(sz.x * 0.62, 800.0)
	if hud.scan_title != _scan_seen_t or hud.scan_body != _scan_seen_b:
		_scan_seen_t = hud.scan_title
		_scan_seen_b = hud.scan_body
		_scan_t = _scan_seen_t.to_upper()
		_scan_b = _scan_seen_b
		_scan_c = hud.scan_cat.to_upper()
		# The title must fit its row; the category plate shares that row when there is room.
		var room := w - 60.0
		_scan_t = Hud.fit_line(_scan_t, HudSkin.font("label"), HudSkin.PX_HEAD, room)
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
	ci.draw_rect(Rect2(-60.0, -60.0, sz.x + 120.0, sz.y + 120.0), Color(0.0, 0.02, 0.05, 0.5 * k))
	var prompt := "RELEASE LT" if Controls.using_pad else ("RELEASE LOCK" if Controls.touch_active else "RELEASE SHIFT")
	# The panel opens from its middle line.
	var ky := maxf(k, 0.02)
	HudSkin.begin(ci, Transform2D(0.0, Vector2(1.0, ky), 0.0, Vector2(-position.x, sz.y * 0.5 * (1.0 - ky) - position.y)))
	HudSkin.draw_scan_panel(ci, sz, _scan_t, _scan_c, _scan_b, hud.scan_new, prompt)
	HudSkin.end(ci)
