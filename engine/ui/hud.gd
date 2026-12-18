class_name Hud
extends Control
## The HUD. Game creates it with `player` set.
##
## What other code may call is the "HUD API" of docs/ENGINE.md:
##   message(text)                 a line for 3 seconds (room names, pickups);
##                                 a different line posted meanwhile waits its turn
##   tip = "..."                   lesson box, stays until set to ""
##   radio(speaker, text, seconds) comms box; calls queue up. clear_radio()
##   start_timer(seconds, label, on_zero), stop_timer()
##                                 a countdown the HUD runs down; on_zero is
##                                 called once when it gets to zero
##   timer, timer_label            the countdown in seconds (< 0 hides it); a
##                                 script with its own clock may write it
##   show_boss(title, who), set_boss(frac), hide_boss()
##                                 boss bar at the top: follows who.hp / who.max_hp
##                                 and goes away by itself when it dies
##   hurt(), drain()               hit flash, heat/acid pulse at the screen edge
##   warn(text)                    warning line while called every frame
##   show_scan(title, body), hide_scan(), scan_title
##   alarm = true                  the rim sweeps amber (also while the timer runs)
##   set_look("visor" | "plain")   which of the two looks draws (see below)
##
## This file is the game side: which state, which values, timing, queues. It
## has two looks (docs/ENGINE.md, "HUD looks"):
##   "visor"  the art team's helmet (HudSkin), drawn by engine/ui/hud_visor.gd
##   "plain"  drawn here in code from UiKit.palette(); the fallback when the
##            art files are missing, and the player's choice "Visor: Plain"
## set_look() switches; the choice is kept by UiKit (user://settings.cfg).
## Two layers in both: marks that sit on the world (reticle, lock ring, scan
## points) are drawn where they are; everything else is the helmet and lags a
## little behind turning and landing (T.hud_lag, 0 = off).

const HS := preload("res://engine/ui/hud_plain.gd")
const Kit := preload("res://engine/ui/ui_kit.gd")
const VISOR := "res://engine/ui/hud_visor.gd"

const DIG := ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
const DIRS := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]      # up, right, down, left
const CORNERS := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
const M := 28.0               # margin of the clusters from the screen edge
const MSG_TIME := 3.0
const MSG_MIN := 1.0          # a line is up at least this long before a waiting one takes over
const MSG_WAITING := 3        # lines that may wait; older ones are dropped
const WARN_HOLD := 0.12       # a warning stays full this long after the last warn() call
const WARN_FADE := 0.3        # then fades out
const HURT_TIME := 0.35

# ---------------------------------------------------------------- API
var player: Player
var tip := "":                # tutorial prompt: stays until the lesson is done
	set(v):
		if v != tip:
			tip = v
			_tip_dirty = true
var timer := -1.0             # countdown in seconds (< 0: hidden)
var timer_label := "REACTOR CRITICAL"
var scan_title := ""          # "" = no scan result showing
var scan_body := ""
var scan_cat := ""            # logbook category of the scan result ("" = none)
var scan_new := false         # the scan result is a new logbook entry
var alarm := false            # an alarm is on: the visor's rim sweeps amber
var boss_name := ""           # "" = no boss bar
var boss_frac := 1.0          # what the bar shows, 0..1
var boss_trail := 1.0         # the pale part that runs down after a hit

# ---- state other code and tests may read
var msg := ""                 # the last line given to message()
var msg_shown := ""           # the line on screen ("" = none)
var msg_t := 0.0              # seconds left of the line on screen
var msg_queue: Array[String] = []   # lines waiting their turn
var radio_queue: Array = []   # waiting lines: [speaker, text, seconds]
var radio_speaker := ""
var radio_text := ""
var radio_t := 0.0            # seconds left of the line that is showing
var radio_rev := 0            # goes up when another comms line starts (the looks lay text out again)
var radio_pages: PackedStringArray = []   # the comms line cut to the box of the look that draws it
var radio_page_i := 0         # the page showing now
var warn_text := ""
var hurt_flash := 0.0
var sway := Vector2.ZERO      # helmet offset in pixels
var reticle := ""             # what the middle of the view shows: idle, hover, lock, lock_rigid, orbit, scan, scan_hover, scan_lock, ball
var scan_markers := 0         # scan points drawn last frame
var out_of_range := false     # the locked scan target is too far to read
var frames_drawn := 0         # counts completed _draw calls
var spin := 0.0               # the HUD's clock
var look := "plain"           # the look that is drawing: "visor" or "plain"
var visor: Control            # the visor look's layer (hud_visor.gd), made when first wanted (never freed: switching back is free)
var timer_total := 0.0        # where the running countdown started
var timer_running := false    # start_timer() is running it down
var e_total := 0              # energy as the gauges show it: reserve tanks,
var e_full := 0               # how many of them are full,
var e_cur := 0                # and what is in the tank in use
var m_cur := 0                # missiles as the counter shows them,
var m_max := 0                # and how many fit
var beam_i := 0               # the beam the dial marks
var cost_on := false          # tests: add up the time spent in _process and _draw (both looks)
var cost_usec := 0            # all of it
var cost_frame_usec := 0      # of that, _process (values, timers, what to repaint)
var cost_world_usec := 0      # of that, the HUD's own _draw (plain: everything; visor: the marks on the world)

# ---- skin, copied into fields so drawing does no dictionary lookups
var skin := {}
var c_main: Color
var c_text: Color
var c_dim: Color
var c_accent: Color
var c_warn: Color
var c_danger: Color
var c_lock: Color
var c_scan: Color
var c_scan_tint: Color
var c_marker: Color
var c_critical: Color
var c_ball: Color
var c_message: Color
var c_panel: Color
var c_border: Color
var c_frame: Color
var c_hurt: Color
var c_drain: Color
var c_gap: Color
var f_text: Font
var f_num: Font
var f_title: Font
var f_label: FontVariation    # spaced capitals for small labels
var f_body: FontVariation     # body text with a little more line spacing
var tex_frame: Texture2D
var tex_reticle: Texture2D
var tex_lock: Texture2D
var z_label := 16
var z_small := 16
var z_text := 20
var z_title := 28
var z_energy := 46
var z_ammo := 36
var z_timer := 40
var _plate: StyleBoxFlat
var _box_tip: StyleBoxFlat
var _box_radio: StyleBoxFlat
var _box_scan: StyleBoxFlat
var _box_timer: StyleBoxFlat
var _dw := {}                 # digit width by font size

# ---- internals
var _vig: EdgeGlow
var _hurt_fx: EdgeGlow
var _drain_fx: EdgeGlow
var _beam_power: Array[String] = []
var _beam_label: Array[String] = []
var _beam_col: Array[Color] = []
var _msg_seen := ""           # plain look: the message last laid out
var _msg_a := ""
var _msg_b := ""
var _msg_w := 0.0
var _warn_t := 0.0
var _warn_seen := ""
var _warn_w := 0.0
var _rp_rev := -1             # what radio_pages was last cut for
var _rp_font: Font
var _rp_px := 0
var _rp_w := 0.0
var _rp_fit := 0
var _rp_lines := PackedInt32Array()   # lines on each page
var _para := TextParagraph.new()
var _drain_t := 0.0
var _tip_dirty := true
var _tip_h := 0.0
var _radio_len := 1.0
var _radio_k := 0.0
var _scan_dirty := false
var _scan_h := 0.0
var _scan_k := 0.0
var _scan_nodes: Array[Node] = []
var _seen := {}                # scan point (instance id) -> [a scan would reach it from here, frame of that check]
var _scan_refresh := 0.0
var _lock_id := 0
var _lock_k := 0.0            # 0 while the view swings on .. 1 once it holds rigidly
var _lock_in := 0.0           # 1 at the moment of locking, falls to 0
var _lock_rot := 0.0
var _e_trail := 1.0           # where the energy bar was before the last hits
var _e_tanks := -1
var _timer_zero := Callable()
var _boss: Node = null        # the thing the boss bar follows (null: set_boss drives it)
var _boss_follow := false     # the bar was given a thing to follow (it may be gone by now)
var _boss_gone := 0.0         # seconds the emptied bar has left on screen
var _last_pitch := 0.0
var _off := Vector2.ZERO      # the helmet offset this frame, whole pixels
var _book_n := 0              # logbook entries at the last frame (a larger count on show_scan = a new entry)

## A soft glow round the edge of the screen (helmet shadow, hurt flash, drain
## pulse). Built once as one mesh; only its colour changes afterwards.
class EdgeGlow extends Control:
	var inner := 0.86         # where the glow starts, as a share of the half screen

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		show_behind_parent = true

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		if c.x < 1.0 or c.y < 1.0:
			return
		var n := 48
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		for i in n + 1:
			var a := TAU * i / n
			var d := Vector2(cos(a) * c.x, sin(a) * c.y)
			pts.append(c + d * inner)
			cols.append(Color(1, 1, 1, 0))
			pts.append(c + d * inner * 1.3)
			cols.append(Color(1, 1, 1, 0.3))
			pts.append(c + d * inner * 1.8)
			cols.append(Color(1, 1, 1, 1))
		for i in n:
			var b := i * 3
			idx.append_array([b, b + 1, b + 4, b, b + 4, b + 3, b + 1, b + 2, b + 5, b + 1, b + 5, b + 4])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig = EdgeGlow.new()
	add_child(_vig)
	_drain_fx = EdgeGlow.new()
	_drain_fx.inner = 0.7
	_drain_fx.visible = false
	add_child(_drain_fx)
	_hurt_fx = EdgeGlow.new()
	_hurt_fx.inner = 0.6
	_hurt_fx.visible = false
	add_child(_hurt_fx)
	for b: Dictionary in Player.BEAMS:
		_beam_power.append(str(b.name).to_lower())
		_beam_label.append(str(b.name))
		_beam_col.append(b.color)
	apply_skin()
	set_look("plain" if Kit.hud_plain() else "visor")

## Choose how the HUD is drawn: "visor" (the art team's helmet) or "plain".
## "visor" becomes "plain" when the art files are not there.
func set_look(want: String) -> void:
	var v := want == "visor" and Kit.art() != null
	if v and visor == null:
		visor = Control.new()
		visor.set_script(load(VISOR))
		visor.hud = self
		add_child(visor)
		visor.build()
	look = "visor" if v else "plain"
	if visor:
		visor.show_look(v)
	_vig.visible = not v and float(skin.vignette) > 0.0
	_hurt_fx.visible = false
	queue_redraw()

## Energy is low: under T.low_energy with no full tank left.
func energy_low() -> bool:
	return player.energy < T.low_energy and player.energy < maxi(T.tank_energy, 1)

## Take the plain look from a skin dictionary (default: UiKit.palette()).
func apply_skin(s := {}) -> void:
	skin = Kit.palette() if s.is_empty() else s
	c_main = skin.main
	c_text = skin.text
	c_dim = skin.dim
	c_accent = skin.accent
	c_warn = skin.warn
	c_danger = skin.danger
	c_lock = skin.lock
	c_scan = skin.scan
	c_scan_tint = skin.scan_tint
	c_marker = skin.scan_marker
	c_critical = skin.scan_critical
	c_ball = skin.ball
	c_message = skin.message
	c_panel = skin.panel_bg
	c_border = skin.panel_border
	c_frame = skin.frame
	c_hurt = skin.hurt
	c_drain = skin.drain
	c_gap = Color(c_panel.r, c_panel.g, c_panel.b, 0.9)
	f_text = HS.font_of(skin, "font")
	f_num = HS.font_of(skin, "font_num")
	f_title = HS.font_of(skin, "font_title")
	f_label = FontVariation.new()
	f_label.base_font = f_text
	f_label.spacing_glyph = 2
	f_body = FontVariation.new()
	f_body.base_font = f_text
	f_body.spacing_bottom = 4
	tex_frame = skin.tex_frame
	tex_reticle = skin.tex_reticle
	tex_lock = skin.tex_lock
	var k: float = skin.font_scale
	z_label = maxi(roundi(14 * k), 16)      # nothing under 16 px: it has to read on a handheld
	z_small = maxi(roundi(16 * k), 16)
	z_text = roundi(20 * k)
	z_title = roundi(28 * k)
	z_energy = roundi(46 * k)
	z_ammo = roundi(36 * k)
	z_timer = roundi(40 * k)
	_dw.clear()
	_plate = HS.box(c_panel, c_border, 1, 12)
	_box_timer = HS.box(c_panel, Color(c_warn, 0.5), 1, 12)
	_box_tip = HS.box(Color(c_panel, 0.8), Color(c_main, 0.65), 1, 10)
	_box_radio = HS.box(Color(c_panel, 0.84), Color(c_accent, 0.55), 1, 10)
	_box_scan = HS.box(Color(c_panel.r, c_panel.g, c_panel.b + 0.03, 0.94), c_scan, 2, 18)
	_vig.modulate = Color(0, 0, 0, float(skin.vignette))
	_vig.visible = float(skin.vignette) > 0.0 and look == "plain"
	_relayout()

## Sizes or fonts changed: every cached text layout is measured again.
func _relayout() -> void:
	_tip_dirty = true
	_scan_dirty = true
	_msg_seen = ""
	_warn_seen = ""
	_rp_rev = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_relayout()

# ---------------------------------------------------------------- API calls
## A line for MSG_TIME seconds. A different line given while one is up waits
## until that one has had MSG_MIN seconds; the same line again just stays up.
func message(text: String) -> void:
	msg = text
	if text == "":
		return
	if msg_t <= 0.0 or msg_shown == "":
		msg_shown = text
		msg_t = MSG_TIME
	elif text == msg_shown and msg_queue.is_empty():
		msg_t = maxf(msg_t, MSG_TIME - 0.3)      # no second fade-in
	elif msg_queue.is_empty() or msg_queue.back() != text:
		msg_queue.append(text)
		if msg_queue.size() > MSG_WAITING:
			msg_queue.pop_front()

## A line from someone on the comms. Lines wait their turn.
func radio(speaker: String, text: String, seconds := 4.0) -> void:
	radio_queue.append([speaker, text, maxf(seconds, 0.3)])

## Start the countdown at `seconds`. The HUD runs it down by itself (not
## while the game is paused); at zero it stays at zero and on_zero is called,
## once. stop_timer() hides it.
func start_timer(seconds: float, label := "", on_zero := Callable()) -> void:
	timer = maxf(seconds, 0.0)
	timer_total = timer
	if label != "":
		timer_label = label
	timer_running = true
	_timer_zero = on_zero

## Hide the countdown and forget its callback.
func stop_timer() -> void:
	timer = -1.0
	timer_running = false
	_timer_zero = Callable()

## Boss bar: the name over a bar across the top of the view. Prime shows a
## boss's name and energy on the visor [UI: Space Ape "UI Breakdown: Metroid
## Prime"]; where exactly was not found in a source, the top middle is a pick.
## With `who` (any node with `hp` and `max_hp`, such as an engine enemy) the
## bar follows it and takes itself away shortly after it reaches zero or the
## node is freed. Without, call set_boss() yourself and hide_boss() at the end.
func show_boss(title: String, who: Node = null) -> void:
	boss_name = title
	_boss = who
	_boss_follow = who != null
	_boss_gone = 0.0
	boss_frac = 1.0
	_boss_read()
	boss_trail = boss_frac

func set_boss(frac: float) -> void:
	boss_frac = clampf(frac, 0.0, 1.0)

func hide_boss() -> void:
	boss_name = ""
	_boss = null
	_boss_follow = false
	_boss_gone = 0.0

func _boss_read() -> void:
	if not _boss_follow:
		return
	if not is_instance_valid(_boss) or _boss.is_queued_for_deletion():
		_boss = null
		boss_frac = 0.0
		return
	var hp = _boss.get("hp")
	var top = _boss.get("max_hp")
	if hp != null and top != null:
		boss_frac = clampf(float(hp) / maxf(float(top), 1.0), 0.0, 1.0)

## Drop the comms line that is showing and every line waiting.
func clear_radio() -> void:
	radio_queue.clear()
	radio_speaker = ""
	radio_text = ""
	radio_t = 0.0

func hurt() -> void:
	hurt_flash = HURT_TIME

## Energy is leaking away (heat, acid): a pulse at the screen edge.
func drain() -> void:
	_drain_t = 0.5

## A warning line ("HEAT DAMAGE"). Call it every frame while it applies; it
## fades out (WARN_FADE) shortly after the last call.
func warn(text: String) -> void:
	warn_text = text
	_warn_t = WARN_HOLD + WARN_FADE

## 0..1: how visible the warning line is right now.
func warn_alpha() -> float:
	return clampf(_warn_t / WARN_FADE, 0.0, 1.0)

## The scan result. category: its logbook heading; left out, it is looked up
## in the logbook by title, and is_new is true when the logbook has just grown.
func show_scan(title: String, body: String, category := "", is_new := false) -> void:
	scan_title = title
	scan_body = body
	scan_cat = category
	scan_new = is_new
	if category == "":
		for id in State.logbook:
			var e: Dictionary = State.logbook[id]
			if e.get("title", "") == title:
				scan_cat = str(e.get("cat", ""))
				scan_new = State.logbook.size() > _book_n
				break
	_book_n = State.logbook.size()
	_scan_k = 0.0
	_scan_dirty = true

func hide_scan() -> void:
	scan_title = ""

# ---------------------------------------------------------------- text that both looks lay out
## Where to break a line in two: at a clause break ("   ", ". ", ": ", ", ") or
## else a space, whichever is nearest the middle.
static func split_point(s: String) -> int:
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

## s set in two lines no wider than max_w: broken at a clause break when both
## halves fit, else at the space nearest the middle. A half that still does
## not fit is cut short with "...".
static func two_lines(s: String, font: Font, px: int, max_w: float) -> PackedStringArray:
	var cut := split_point(s)
	var a := s.substr(0, cut).strip_edges()
	var b := s.substr(cut).strip_edges()
	if maxf(font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) > max_w:
		var mid := s.length() / 2
		var best := -1
		var i := s.find(" ")
		while i >= 0:
			if best < 0 or absi(i - mid) < absi(best - mid):
				best = i
			i = s.find(" ", i + 1)
		if best > 0:
			a = s.substr(0, best).strip_edges()
			b = s.substr(best).strip_edges()
	return PackedStringArray([fit_line(a, font, px, max_w), fit_line(b, font, px, max_w)])

## s, or s cut short with "..." so that it is no wider than max_w.
static func fit_line(s: String, font: Font, px: int, max_w: float) -> String:
	if font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= max_w:
		return s
	var n := s.length()
	while n > 4 and font.get_string_size(s.substr(0, n).strip_edges() + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_w:
		n -= 2
	return s.substr(0, n).strip_edges() + "..."

## The page of the comms line to show now. The look that draws gives its font,
## text size, box width and how many lines fit; the line is cut into pages
## (radio_pages) again only when it or one of those changes. Each page gets an
## equal share of the line's seconds.
func radio_page(font: Font, px: int, width: float, fit: int) -> String:
	fit = maxi(fit, 1)
	if _rp_rev != radio_rev or _rp_font != font or _rp_px != px or _rp_w != width or _rp_fit != fit:
		_rp_rev = radio_rev
		_rp_font = font
		_rp_px = px
		_rp_w = width
		_rp_fit = fit
		radio_pages.clear()
		_rp_lines.clear()
		_para.clear()
		_para.width = width
		_para.add_string(radio_text, font, px)
		var n := _para.get_line_count()
		var i := 0
		while i < n:
			var last := mini(i + fit, n) - 1
			var from := _para.get_line_range(i).x
			var to := _para.get_line_range(last).y
			radio_pages.append(radio_text.substr(from, to - from).strip_edges())
			_rp_lines.append(last - i + 1)
			i += fit
		if radio_pages.is_empty():
			radio_pages.append(radio_text)
			_rp_lines.append(1)
	var pages := radio_pages.size()
	radio_page_i = clampi(int((1.0 - radio_left()) * pages), 0, pages - 1)
	return radio_pages[radio_page_i]

## Lines of text on the comms page that is showing.
func radio_page_lines() -> int:
	return _rp_lines[radio_page_i] if radio_page_i < _rp_lines.size() else 1

## Pages of this comms line still to come, plus the lines waiting behind it.
func radio_waiting() -> int:
	return maxi(radio_pages.size() - 1 - radio_page_i, 0) + radio_queue.size()

## 0..1: how much of the comms line's time is left.
func radio_left() -> float:
	return clampf(radio_t / maxf(_radio_len, 0.01), 0.0, 1.0)

# ---------------------------------------------------------------- frame
func _process(delta: float) -> void:
	if cost_on:
		var t0 := Time.get_ticks_usec()
		_frame(delta)
		cost_frame_usec += Time.get_ticks_usec() - t0
		cost_usec += Time.get_ticks_usec() - t0
	else:
		_frame(delta)

func _frame(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var frozen := get_tree().paused
	if frozen and scan_title == "":
		return                # under the pause screen or the map: keep the last picture
	spin += delta
	_scan_k = minf(_scan_k + delta / 0.14, 1.0) if scan_title != "" else 0.0
	if not frozen:
		_tick(delta)
	queue_redraw()
	if look == "visor":
		visor.refresh()

func _tick(delta: float) -> void:
	if msg_shown == "" and msg_t > 0.0 and msg != "":
		msg_shown = msg           # a script wrote msg and msg_t itself (old code did)
	msg_t = maxf(msg_t - delta, 0.0)
	if not msg_queue.is_empty() and msg_t <= MSG_TIME - MSG_MIN:
		msg_shown = msg_queue.pop_front()
		msg_t = MSG_TIME
	elif msg_t <= 0.0:
		msg_shown = ""
	hurt_flash = maxf(hurt_flash - delta, 0.0)
	_drain_t = maxf(_drain_t - delta, 0.0)
	_warn_t = maxf(_warn_t - delta, 0.0)
	_book_n = State.logbook.size()
	if timer_running:
		if timer < 0.0:
			timer_running = false      # hidden by a script that wrote timer itself
		else:
			timer = maxf(timer - delta, 0.0)
			if timer <= 0.0:
				timer_running = false
				var at_zero := _timer_zero
				_timer_zero = Callable()
				if at_zero.is_valid():
					at_zero.call()
	if timer < 0.0:
		timer_total = 0.0
	elif timer > timer_total:
		timer_total = timer
	if boss_name != "":
		_boss_read()
		boss_trail = maxf(boss_frac, boss_trail - delta * 0.3)
		# A followed boss that is gone: the empty bar stays a moment, then goes.
		if _boss_follow and boss_frac <= 0.0:
			_boss_gone += delta
			if _boss_gone > 1.5:
				hide_boss()
	# Comms: one line at a time, each for its own seconds.
	if radio_t > 0.0:
		radio_t -= delta
		if radio_t <= 0.0:
			radio_speaker = ""
			radio_text = ""
	if radio_t <= 0.0 and not radio_queue.is_empty():
		var e: Array = radio_queue.pop_front()
		radio_speaker = e[0]
		radio_text = e[1]
		radio_t = e[2]
		_radio_len = e[2]
		_radio_k = 0.0
		radio_rev += 1
	_radio_k = move_toward(_radio_k, 1.0 if radio_text != "" else 0.0, delta / 0.15)
	# Helmet sway: the frame trails the view a little.
	var want := Vector2.ZERO
	if T.hud_lag > 0.0:
		var dp := clampf((player.pitch - _last_pitch) / maxf(delta, 0.001), -3.0, 3.0)
		want = Vector2(clampf(player.turn_v, -4.0, 4.0) * 4.5, player.land_dip * 70.0 + dp * 3.0) * T.hud_lag
	_last_pitch = player.pitch
	sway = sway.lerp(want, 1.0 - exp(-9.0 * delta))
	if want == Vector2.ZERO and sway.length_squared() < 0.04:
		sway = Vector2.ZERO
	# Lock ring: spins while the view swings on, tightens once it holds.
	var lt := player.locked()
	var id := lt.get_instance_id() if lt else 0
	if id != _lock_id:
		_lock_id = id
		_lock_k = 0.0
		_lock_in = 1.0 if id != 0 else 0.0
	_lock_in = maxf(_lock_in - delta / 0.16, 0.0)
	_lock_k = move_toward(_lock_k, 1.0 if (lt and player.lock_rigid) else 0.0, delta / 0.14)
	_lock_rot = fmod(_lock_rot + delta * lerpf(7.0, 0.8, _lock_k), TAU)
	m_cur = player.missiles
	m_max = player.max_missiles
	beam_i = player.beam
	# Energy as the gauges show it; the part just lost lingers for a moment.
	var per := maxi(T.tank_energy, 1)
	var e := maxi(player.energy, 0)
	e_total = maxi(player.tanks, (player.max_energy - T.base_energy) / per)
	e_full = mini(e / per, e_total)
	e_cur = e - e_full * per
	var frac := clampf(e_cur / maxf(T.base_energy, 1.0), 0.0, 1.0)
	if e_full != _e_tanks or frac >= _e_trail:
		_e_tanks = e_full
		_e_trail = frac
	else:
		_e_trail = maxf(frac, _e_trail - delta * 0.45)
	# Scan points: the list is refreshed four times a second, not every frame.
	if player.visor == "scan" and not player.morphed:
		_scan_refresh -= delta
		if _scan_refresh <= 0.0:
			_scan_refresh = 0.25
			_scan_nodes = get_tree().get_nodes_in_group("scannable")
	elif _scan_refresh != 0.0:
		_scan_refresh = 0.0
		_scan_nodes.clear()
		_seen.clear()
	# Edge glows (the visor look shows a hit on its glass instead).
	_hurt_fx.visible = hurt_flash > 0.0 and look == "plain"
	if hurt_flash > 0.0:
		_hurt_fx.modulate = Color(c_hurt, hurt_flash / HURT_TIME * 0.85)
	_drain_fx.visible = _drain_t > 0.0
	if _drain_t > 0.0:
		_drain_fx.modulate = Color(c_drain, _drain_t / 0.5 * (0.5 + 0.3 * sin(spin * 10.0)))
	if look == "visor":
		visor.tick(delta)

# ---------------------------------------------------------------- drawing helpers
func _txt(font: Font, pos: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, px, col)

## Text with a dark edge, for lines that sit straight on the view.
func _txt_o(font: Font, pos: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string_outline(font, pos, s, align, width, px, 5, Color(0, 0.02, 0.04, 0.6 * col.a))
	draw_string(font, pos, s, align, width, px, col)

func _digit_w(px: int) -> float:
	if not _dw.has(px):
		_dw[px] = f_num.get_char_size(48, px).x
	return _dw[px]

## A whole number in fixed-width cells (no string is built). Returns the x after it.
func _num(pos: Vector2, value: int, digits: int, px: int, col: Color) -> float:
	var w := _digit_w(px)
	var div := 1
	for i in digits - 1:
		div *= 10
	var v := clampi(value, 0, div * 10 - 1)
	var x := pos.x
	for i in digits:
		draw_char(f_num, Vector2(x, pos.y), DIG[(v / div) % 10], px, col)
		x += w
		div = maxi(div / 10, 1)
	return x

func _digits(v: int) -> int:
	return 3 if v >= 100 else (2 if v >= 10 else 1)

## A 1-pixel outline that lands on whole pixels.
func _outline(r: Rect2, col: Color, w := 1.0) -> void:
	draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), col, false, w)

func _brackets(p: Vector2, hx: float, hy: float, arm: float, col: Color, w: float) -> void:
	for k: Vector2 in CORNERS:
		var o := p + Vector2(k.x * hx, k.y * hy)
		draw_line(o, o - Vector2(k.x * arm, 0), col, w)
		draw_line(o, o - Vector2(0, k.y * arm), col, w)

## An arrow head at p pointing along d.
func _chevron(p: Vector2, d: Vector2, s: float, col: Color, w := 2.0) -> void:
	var n := Vector2(-d.y, d.x)
	var tip_p := p + d * s * 0.5
	draw_line(tip_p, p - d * s * 0.5 + n * s, col, w, true)
	draw_line(tip_p, p - d * s * 0.5 - n * s, col, w, true)

## A square stood on its corner, centred on p (p is in helmet space).
func _diamond(p: Vector2, r: float, col: Color, filled: bool, w := 1.5) -> void:
	draw_set_transform(_off + p, PI * 0.25)
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), col, filled, -1.0 if filled else w)
	draw_set_transform(_off)

## Where a world point is on screen: x, y in pixels, z > 0 when in front.
func _screen(cam: Camera3D, p: Vector3) -> Vector3:
	var sp := Targeting.screen_pos(cam, p)
	var h := size.y * 0.5
	return Vector3(size.x * 0.5 + sp.x * h, h - sp.y * h, sp.z)

# ---------------------------------------------------------------- draw
func _draw() -> void:
	if cost_on:
		var t0 := Time.get_ticks_usec()
		_paint()
		cost_world_usec += Time.get_ticks_usec() - t0
		cost_usec += Time.get_ticks_usec() - t0
	else:
		_paint()

func _paint() -> void:
	if player == null or not is_instance_valid(player) or player.cam == null:
		return
	if look == "visor":
		visor.draw_world(self)       # the helmet layer draws itself, on top
		frames_drawn += 1
		return
	var sz := size
	var c := sz * 0.5
	var cam := player.cam
	var scanning := player.visor == "scan"
	var ball := player.morphed
	_off = (sway * (sz.y / 720.0)).round()

	# ---- on the world
	if scanning and not ball:
		draw_rect(Rect2(Vector2.ZERO, sz), c_scan_tint)
	if hurt_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(c_hurt, hurt_flash / HURT_TIME * 0.16))
	if ball:
		reticle = "ball"
	elif scanning:
		_draw_scan(c, cam)
	else:
		_draw_combat(c, cam)

	# ---- on the helmet
	draw_set_transform(_off)
	_draw_frame(sz, c)
	_draw_energy()
	if player.has_power("missile"):
		_draw_missiles(sz)
	if ball:
		_draw_ball(sz, c)
	else:
		_draw_visors(Vector2(M + 76.0, sz.y - M - 80.0), scanning)
		_draw_beams(Vector2(sz.x - M - 76.0, sz.y - M - 80.0))
	if timer >= 0.0:
		_draw_timer(c)
	if boss_name != "":
		_draw_boss(c, M + (212.0 if timer >= 0.0 else 0.0))
	var two_lines := false
	if msg_t > 0.0 and msg_shown != "":
		two_lines = _draw_message(c)
	if _warn_t > 0.0:
		_draw_warn(c, M + 166.0 + (z_text + 10.0 if two_lines else 0.0))
	var floor_y := sz.y - M - 64.0
	if tip != "":
		floor_y = _draw_tip(c, floor_y) - 10.0
	if _radio_k > 0.0 and radio_text != "":
		_draw_radio(c, floor_y)

	# ---- over everything
	draw_set_transform(Vector2.ZERO)
	if scan_title != "":
		_draw_scan_panel(sz, c)
	frames_drawn += 1

# ---- combat visor: reticle, candidate, lock ring
func _draw_combat(c: Vector2, cam: Camera3D) -> void:
	var lt := player.locked()
	var hv := player.hovered() if lt == null else null
	reticle = "idle"
	if player.orbit_on and lt == null:
		# The target is gone; the lock holds the spot until LT is let go.
		var sp := _screen(cam, player.orbit_pt)
		if sp.z > 0.0:
			var op := Vector2(sp.x, sp.y)
			for i in 6:
				var a := i * TAU / 6.0 + _lock_rot * 0.3
				draw_arc(op, 24.0, a, a + 0.5, 6, Color(c_lock, 0.4), 2.0, true)
		reticle = "orbit"
	if hv:
		var sp := _screen(cam, player.tpos(hv))
		if sp.z > 0.0:
			var s := 25.0 + 2.0 * sin(spin * 5.0)
			_brackets(Vector2(sp.x, sp.y), s, s, 9.0, Color(c_lock, 0.75), 2.0)
			reticle = "hover"
	if lt:
		var sp := _screen(cam, player.tpos(lt))
		if sp.z > 0.0:
			_draw_lock(Vector2(sp.x, sp.y))
		reticle = "lock_rigid" if player.lock_rigid else "lock"

	# The reticle itself.
	var bcol: Color = _beam_col[player.beam]
	if tex_reticle:
		draw_texture(tex_reticle, c - tex_reticle.get_size() * 0.5, c_main)
	else:
		var rc := Color(c_main, 0.55 if lt else 0.95)
		draw_circle(c, 1.8, rc)
		if lt == null:
			draw_arc(c, 11.0, -0.8, 0.8, 10, rc, 1.6, true)
			draw_arc(c, 11.0, PI - 0.8, PI + 0.8, 10, rc, 1.6, true)
			draw_line(c + Vector2(0, -19), c + Vector2(0, -14), rc, 1.6)
			draw_line(c + Vector2(0, 14), c + Vector2(0, 19), rc, 1.6)
	if player.charge > 0.03:
		var k := clampf(player.charge / T.charge_time, 0.0, 1.0)
		draw_arc(c, 25.0, 0.0, TAU, 40, Color(bcol, 0.16), 3.0, true)
		if k >= 1.0:
			draw_arc(c, 25.0, 0.0, TAU, 40, Color(bcol.lightened(0.35), 0.8 + 0.2 * sin(spin * 18.0)), 4.0, true)
			draw_arc(c, 30.0 + 2.0 * sin(spin * 18.0), 0.0, TAU, 40, Color(bcol, 0.35), 1.5, true)
		else:
			draw_arc(c, 25.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, bcol, 3.0, true)
	if player.free_look or player.view_lock:
		# Free look: arrows above and below the reticle.
		var fc := Color(c_main, 0.85)
		_chevron(c + Vector2(0, -36), Vector2(0, -1), 7.0, fc)
		_chevron(c + Vector2(0, 36), Vector2(0, 1), 7.0, fc)
		_txt_o(f_label, Vector2(c.x - 100, c.y + 66), "VIEW HELD" if player.view_lock else "FREE LOOK", z_label, fc, HORIZONTAL_ALIGNMENT_CENTER, 200)
	elif player.locking and lt == null and not player.orbit_on:
		# LT with nothing to lock: sidestep.
		var fc := Color(c_main, 0.7)
		_chevron(c + Vector2(-36, 0), Vector2(-1, 0), 7.0, fc)
		_chevron(c + Vector2(36, 0), Vector2(1, 0), 7.0, fc)

func _draw_lock(p: Vector2) -> void:
	var r := lerpf(40.0, 27.0, _lock_k) * (1.0 + 0.7 * _lock_in)
	var col := Color(c_lock, 1.0 - 0.6 * _lock_in)
	if tex_lock:
		var s := r * 2.4 / maxf(tex_lock.get_width(), 1.0)
		draw_set_transform(p, _lock_rot, Vector2(s, s))
		draw_texture(tex_lock, -tex_lock.get_size() * 0.5, col)
		draw_set_transform(Vector2.ZERO)
		return
	for i in 3:
		var a := _lock_rot + i * TAU / 3.0
		draw_arc(p, r, a, a + 1.35, 12, col, 3.0, true)
	if _lock_k > 0.0:
		# Held rigidly: four teeth close on the target.
		var tc := Color(c_lock, _lock_k)
		for d: Vector2 in DIRS:
			draw_line(p + d * (r - 4.0), p + d * (r - 4.0 - 9.0 * _lock_k), tc, 2.5, true)
	draw_circle(p, 2.5, col)

# ---- scan visor: zone, scan points, the one being read
func _draw_scan(c: Vector2, cam: Camera3D) -> void:
	var h := size.y * 0.5
	var hw := T.scan_zone_x * (4.0 / 3.0) * h
	var hh := T.scan_zone_y * h
	_brackets(c, hw, hh, 22.0, Color(c_scan, 0.9), 2.0)      # the zone a scan target must be in
	draw_line(c + Vector2(-7, 0), c + Vector2(7, 0), Color(c_scan, 0.8), 1.5)
	draw_line(c + Vector2(0, -7), c + Vector2(0, 7), Color(c_scan, 0.8), 1.5)

	var eye := cam.global_position
	var far2 := T.scan_target_range * T.scan_target_range
	var pulse := 1.0 + 0.1 * sin(spin * 4.0)
	var count := 0
	for n in _scan_nodes:
		if not is_instance_valid(n):
			continue
		var t := n as Node3D
		if t == null or not t.is_inside_tree() or not t.is_visible_in_tree() or not t.is_lockable():
			continue
		var wp := player.tpos(t)
		if wp.distance_squared_to(eye) > far2:
			continue
		var sp := _screen(cam, wp)
		if sp.z <= 0.0 or sp.x < -20.0 or sp.x > size.x + 20.0 or sp.y < -20.0 or sp.y > size.y + 20.0:
			continue
		if not marker_seen(t, wp):
			continue
		var critical := t.has_method("scan_done")
		var known: bool = State.scanned.has(t.get("scan_name"))
		var col := c_critical if critical else c_marker
		count += 1
		draw_set_transform(Vector2(sp.x, sp.y), PI * 0.25, Vector2.ONE if known else Vector2(pulse, pulse))
		if known:
			draw_rect(Rect2(-6.5, -6.5, 13, 13), Color(col, 0.45), false, 1.5)
		else:
			draw_rect(Rect2(-4.5, -4.5, 9, 9), col)
			draw_rect(Rect2(-8.5, -8.5, 17, 17), Color(col, 0.9), false, 1.5)
		if critical:
			draw_rect(Rect2(-12.5, -12.5, 25, 25), Color(col, 0.3 if known else 0.6), false, 1.5)
	draw_set_transform(Vector2.ZERO)
	scan_markers = count

	var lt := player.locked()
	var tgt := lt if lt else player.hovered()
	reticle = "scan"
	out_of_range = false
	if tgt == null:
		return
	var tp := player.tpos(tgt)
	var sp := _screen(cam, tp)
	if sp.z <= 0.0:
		return
	var p := Vector2(sp.x, sp.y)
	if lt == null:
		var s := 28.0 + 2.0 * sin(spin * 5.0)
		_brackets(p, s, s, 9.0, Color(c_scan, 0.7), 2.0)
		reticle = "scan_hover"
		return
	reticle = "scan_lock"
	_brackets(p, 28.0, 28.0, 12.0, c_scan, 2.5)
	var bar := Rect2(p.x - 56.0, p.y + 42.0, 112.0, 7.0)
	out_of_range = tp.distance_to(player.eye_pos()) > T.scan_range
	if out_of_range:
		draw_rect(bar, Color(c_warn, 0.22))
		_txt_o(f_label, Vector2(p.x - 150, bar.end.y + 22), "OUT OF RANGE", z_label, c_warn, HORIZONTAL_ALIGNMENT_CENTER, 300)
		return
	var done: bool = lt == player.scan_done_on
	var pr := 1.0 if done else player.scan_progress()
	draw_rect(bar, Color(c_scan, 0.25))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * pr, bar.size.y)), c_scan)
	_outline(bar.grow(2.0), Color(c_scan, 0.6))
	_txt_o(f_label, Vector2(p.x - 150, bar.end.y + 22), "SCAN COMPLETE" if done else "SCANNING", z_label, c_scan, HORIZONTAL_ALIGNMENT_CENTER, 300)

# ---- helmet frame
func _draw_frame(sz: Vector2, c: Vector2) -> void:
	if tex_frame:
		draw_texture_rect(tex_frame, Rect2(-20, -20, sz.x + 40, sz.y + 40), false)
		return
	var f := 12.0
	_corner(Vector2(f, f), 1.0, 1.0, 340.0, 120.0)
	_corner(Vector2(sz.x - f, f), -1.0, 1.0, 224.0, 120.0)
	_corner(Vector2(f, sz.y - f), 1.0, -1.0, 170.0, 150.0)
	_corner(Vector2(sz.x - f, sz.y - f), -1.0, -1.0, 170.0, 150.0)
	# Brow and chin.
	var hi := Color(c_frame, c_frame.a * 0.7)
	draw_line(Vector2(c.x - 120, f), Vector2(c.x - 104, f + 8), hi, 1.5, true)
	draw_line(Vector2(c.x - 104, f + 8), Vector2(c.x + 104, f + 8), hi, 1.5)
	draw_line(Vector2(c.x + 104, f + 8), Vector2(c.x + 120, f), hi, 1.5, true)
	draw_line(Vector2(c.x - 70, sz.y - f), Vector2(c.x + 70, sz.y - f), hi, 1.5)
	# Level marks at the sides.
	for i in range(-2, 3):
		var l := 14.0 if i == 0 else 7.0
		var y := c.y + i * 22.0
		draw_line(Vector2(f, y), Vector2(f + l, y), hi, 1.5)
		draw_line(Vector2(sz.x - f, y), Vector2(sz.x - f - l, y), hi, 1.5)

func _corner(o: Vector2, sx: float, sy: float, lx: float, ly: float) -> void:
	var a := o + Vector2(0, ly * sy)
	var b := o + Vector2(0, 18 * sy)
	var c := o + Vector2(18 * sx, 0)
	draw_line(a, b, c_frame, 1.5)
	draw_line(b, c, c_frame, 1.5, true)
	draw_line(c, o + Vector2(lx * sx, 0), c_frame, 1.5)
	draw_line(c, o + Vector2(70 * sx, 0), Color(c_frame, minf(c_frame.a * 2.2, 1.0)), 3.0)

# ---- energy: number and bar for the tank in use, one square per tank
func _draw_energy() -> void:
	var total := e_total
	var full := e_full
	var cur := e_cur
	var frac := clampf(cur / maxf(T.base_energy, 1.0), 0.0, 1.0)
	var low := energy_low()
	var blink := low and fmod(spin, 0.5) < 0.25
	var col := c_danger if low else c_main
	var r := Rect2(M, M, 326, 80)
	draw_style_box(_plate, r)
	if low:
		_outline(r, Color(c_danger, 0.9 if blink else 0.3), 2.0)
	_txt(f_label, Vector2(M + 16, M + 25), "ENERGY", z_label, c_dim)
	_num(Vector2(M + 14, M + 68), mini(cur, 99), 2, z_energy, Color(col, 0.45) if low and not blink else col)
	var bx := M + 96.0
	var by := M + 46.0
	var bw := 214.0
	var bh := 13.0
	draw_rect(Rect2(bx, by, bw, bh), Color(col, 0.16))
	if _e_trail > frac:
		draw_rect(Rect2(bx + bw * frac, by, bw * (_e_trail - frac), bh), Color(c_danger, 0.85))
	draw_rect(Rect2(bx, by, bw * frac, bh), col)
	for i in range(1, 10):
		draw_rect(Rect2(bx + bw * i / 10.0 - 1.0, by, 2.0, bh), c_gap)
	if low:
		if blink:
			_txt(f_label, Vector2(bx + 6.0, M + 25), "LOW", z_label, c_danger)      # reads on from the ENERGY label
		return
	if total > 0:
		var step := minf(18.0, (bw + 5.0) / total)
		var s := maxf(step - 5.0, 3.0)
		for i in total:
			var tr := Rect2(bx + i * step, M + 14.0, s, s)
			if i < full:
				draw_rect(tr, c_main)
			else:
				draw_rect(tr, Color(c_main, 0.14))
				_outline(tr, Color(c_main, 0.6))

# ---- missiles
func _draw_missiles(sz: Vector2) -> void:
	var x0 := sz.x - M - 210.0
	var denied := player.denied_t > 0.0
	var flash := denied and fmod(spin, 0.12) < 0.06
	var empty := m_cur <= 0
	var col := c_danger if (flash or (empty and not denied)) else (c_warn if denied else c_main)
	var r := Rect2(x0, M, 210, 80)
	draw_style_box(_plate, r)
	if denied:
		_outline(r, Color(c_danger, 0.9 if flash else 0.4), 2.0)
		x0 += 3.0 * sin(spin * 70.0)
	_txt(f_label, Vector2(x0 + 16, M + 25), "MISSILES", z_label, c_dim)
	var dg := _digits(m_max)
	var x := _num(Vector2(x0 + 14, M + 66), m_cur, maxi(dg, 2), z_ammo, col)
	draw_char(f_num, Vector2(x + 6, M + 66), "/", z_text, c_dim)
	_num(Vector2(x + 6 + _digit_w(z_text) * 0.75, M + 66), m_max, dg, z_text, c_dim)
	# Capacity strip.
	var bx := x0 + 122.0
	var bw := 72.0
	var k := clampf(m_cur / maxf(m_max, 1.0), 0.0, 1.0)
	draw_rect(Rect2(bx, M + 16, bw, 7), Color(col, 0.16))
	draw_rect(Rect2(bx, M + 16, bw * k, 7), col)

# ---- visor and beam selectors (D-pad and right stick, laid out as on the pad)
func _draw_visors(o: Vector2, scanning: bool) -> void:
	draw_circle(o, 52.0, c_panel)
	draw_arc(o, 52.0, 0.0, TAU, 48, c_border, 1.0, true)
	draw_line(o + Vector2(0, -18), o + Vector2(0, 18), Color(c_main, 0.22), 6.0)
	draw_line(o + Vector2(-18, 0), o + Vector2(18, 0), Color(c_main, 0.22), 6.0)
	var has_scan := player.has_power("scan")
	_slot(o + Vector2(0, -30), c_main, true, not scanning)
	_slot(o + Vector2(-30, 0), c_scan, has_scan, scanning)
	draw_circle(o + Vector2(30, 0), 2.0, Color(c_dim, 0.4))
	draw_circle(o + Vector2(0, 30), 2.0, Color(c_dim, 0.4))
	_txt_o(f_label, Vector2(o.x - 80, o.y + 72), "SCAN VISOR" if scanning else "COMBAT VISOR", z_label, c_scan if scanning else c_main, HORIZONTAL_ALIGNMENT_CENTER, 160)

func _draw_beams(o: Vector2) -> void:
	draw_circle(o, 52.0, c_panel)
	draw_arc(o, 52.0, 0.0, TAU, 48, c_border, 1.0, true)
	draw_arc(o, 11.0, 0.0, TAU, 20, Color(c_main, 0.3), 1.5, true)
	var b := beam_i
	for i in 4:
		var d: Vector2 = DIRS[i]
		_slot(o + d * 30.0, _beam_col[i], player.has_power(_beam_power[i]), i == b)
	# The stick, pushed toward the beam in use.
	draw_circle(o + DIRS[b] * 5.0, 4.5, _beam_col[b])
	_txt_o(f_label, Vector2(o.x - 80, o.y + 72), _beam_label[b], z_label, _beam_col[b], HORIZONTAL_ALIGNMENT_CENTER, 160)

func _slot(p: Vector2, col: Color, owned: bool, selected: bool) -> void:
	if not owned:
		_diamond(p, 6.0, Color(c_dim, 0.3), false, 1.0)
	elif selected:
		_diamond(p, 8.0, col, true)
		_diamond(p, 12.0, Color(1, 1, 1, 0.85), false, 1.5)
	else:
		_diamond(p, 6.5, Color(col, 0.4), true)
		_diamond(p, 6.5, Color(col, 0.9), false, 1.0)

# ---- ball form: its name where the visor's is, bombs ready, boost charge
func _draw_ball(sz: Vector2, c: Vector2) -> void:
	_txt_o(f_label, Vector2(M - 4.0, sz.y - M - 8.0), "BALL FORM", z_label, c_ball, HORIZONTAL_ALIGNMENT_CENTER, 160)
	var has_bomb := player.has_power("bomb")
	var has_boost := player.has_power("boost")
	if not has_bomb and not has_boost:
		return
	var w := 420.0 if (has_bomb and has_boost) else 230.0
	var r := Rect2(c.x - w * 0.5, sz.y - M - 52.0, w, 52.0)
	draw_style_box(_plate, r)
	var x := r.position.x + 18.0
	var y := r.position.y
	if has_bomb:
		var ready := maxi(T.bomb_max - get_tree().get_node_count_in_group("bombs"), 0)
		_txt(f_label, Vector2(x, y + 20), "BOMBS", z_label, c_dim)
		for i in T.bomb_max:
			var p := Vector2(x + 9.0 + i * 24.0, y + 36.0)
			if i < ready:
				draw_circle(p, 7.0, c_ball)
			else:
				draw_arc(p, 6.5, 0.0, TAU, 16, Color(c_ball, 0.45), 1.5, true)
		x += 130.0
	if has_boost:
		var bw := r.end.x - 18.0 - x
		var k := clampf(player.boost / maxf(T.boost_max, 0.01), 0.0, 1.0)
		var live := player.boost > T.boost_min       # below this a release does nothing
		var bar := Rect2(x, y + 29.0, bw, 12.0)
		_txt(f_label, Vector2(x, y + 20), "BOOST", z_label, c_ball if live else c_dim)
		draw_rect(bar, Color(c_ball, 0.16))
		var fill := c_ball if live else Color(c_ball, 0.4)
		if k >= 1.0:
			fill = c_ball.lightened(0.3 + 0.3 * sin(spin * 16.0))
		draw_rect(Rect2(bar.position, Vector2(bw * k, bar.size.y)), fill)
		var tx := x + bw * clampf(T.boost_min / maxf(T.boost_max, 0.01), 0.0, 1.0)
		draw_line(Vector2(tx, bar.position.y - 3.0), Vector2(tx, bar.end.y + 3.0), Color(c_text, 0.8), 1.5)

# ---- countdown: mm:ss.t
func _draw_timer(c: Vector2) -> void:
	var urgent := timer < 30.0
	var beat := 0.5 + 0.5 * sin(spin * 12.0)
	var col := Color(c_danger, 0.7 + 0.3 * beat) if urgent else c_warn
	var r := Rect2(c.x - 124.0, M, 248.0, 80.0)
	draw_style_box(_box_timer, r)
	if urgent:
		_outline(r, Color(c_danger, 0.35 + 0.65 * beat), 2.0)
	_txt(f_label, Vector2(r.position.x, M + 25), timer_label, z_label, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var tenths := int(timer * 10.0)
	var w := _digit_w(z_timer)
	var gap := w * 0.5
	var x := c.x - (w * 5.0 + gap * 2.0) * 0.5
	var y := M + 68.0
	x = _num(Vector2(x, y), tenths / 600, 2, z_timer, col)
	draw_char(f_num, Vector2(x + gap * 0.22, y - 2.0), ":", z_timer, col)
	x = _num(Vector2(x + gap, y), (tenths / 10) % 60, 2, z_timer, col)
	draw_char(f_num, Vector2(x + gap * 0.22, y), ".", z_timer, col)
	_num(Vector2(x + gap, y), tenths % 10, 1, z_timer, col)

# ---- boss bar: top middle (under the countdown, the message and the warning when a countdown runs too)
func _draw_boss(c: Vector2, top: float) -> void:
	var w := clampf(size.x - 2.0 * (M + 350.0), 240.0, 520.0)
	var x := c.x - w * 0.5
	_txt(f_label, Vector2(x, top + 20.0), boss_name, z_label, c_text, HORIZONTAL_ALIGNMENT_CENTER, w)
	var r := Rect2(x, top + 30.0, w, 12.0)
	draw_rect(r, Color(c_panel, 0.85))
	if boss_trail > boss_frac:
		draw_rect(Rect2(r.position, Vector2(w * boss_trail, r.size.y)), Color(c_text, 0.7))
	draw_rect(Rect2(r.position, Vector2(w * boss_frac, r.size.y)), c_danger)
	_outline(r.grow(2.0), Color(c_danger, 0.7), 1.5)

# ---- message line (room names, pickups)
# A line too long for the screen is broken in two. Returns true when it was.
func _draw_message(c: Vector2) -> bool:
	if msg_shown != _msg_seen:
		_msg_seen = msg_shown
		_msg_a = msg_shown
		_msg_b = ""
		var room := size.x - 360.0
		_msg_w = f_label.get_string_size(_msg_a, HORIZONTAL_ALIGNMENT_LEFT, -1, z_text).x
		if _msg_w > room:
			var two := two_lines(msg_shown, f_label, z_text, room)
			_msg_a = two[0]
			_msg_b = two[1]
			_msg_w = maxf(f_label.get_string_size(_msg_a, HORIZONTAL_ALIGNMENT_LEFT, -1, z_text).x,
				f_label.get_string_size(_msg_b, HORIZONTAL_ALIGNMENT_LEFT, -1, z_text).x)
	var a := clampf(msg_t / 0.5, 0.0, 1.0) * clampf((MSG_TIME - msg_t) / 0.15, 0.0, 1.0)
	var y := M + 126.0
	var col := Color(c_message, a)
	_txt_o(f_label, Vector2(40, y), _msg_a, z_text, col, HORIZONTAL_ALIGNMENT_CENTER, size.x - 80)
	var step := z_text + 10.0
	if _msg_b != "":
		_txt_o(f_label, Vector2(40, y + step), _msg_b, z_text, col, HORIZONTAL_ALIGNMENT_CENTER, size.x - 80)
	var hw := _msg_w * 0.5 + 18.0
	var ly := y - 7.0 + (step * 0.5 if _msg_b != "" else 0.0)
	var lc := Color(c_message, a * 0.6)
	draw_line(Vector2(c.x - hw - 60.0, ly), Vector2(c.x - hw, ly), lc, 1.5)
	draw_line(Vector2(c.x + hw, ly), Vector2(c.x + hw + 60.0, ly), lc, 1.5)
	return _msg_b != ""

# ---- warning line (heat, acid): shows while warn() keeps being called
func _draw_warn(c: Vector2, y: float) -> void:
	var a := warn_alpha() * (0.85 + 0.15 * sin(spin * 9.0))
	var col := Color(c_danger, a)
	if warn_text != _warn_seen:
		_warn_seen = warn_text
		_warn_w = f_label.get_string_size(warn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, z_text).x
	_txt_o(f_label, Vector2(40, y), warn_text, z_text, col, HORIZONTAL_ALIGNMENT_CENTER, size.x - 80)
	var hw := _warn_w * 0.5 + 26.0
	for sx: float in [-1.0, 1.0]:
		var p := Vector2(c.x + sx * hw, y - 6.0)
		draw_line(p + Vector2(-8, 6), p + Vector2(0, -8), col, 2.0, true)
		draw_line(p + Vector2(0, -8), p + Vector2(8, 6), col, 2.0, true)
		draw_line(p + Vector2(8, 6), p + Vector2(-8, 6), col, 2.0, true)

# ---- lesson box. Returns its top edge.
## Whether a scan marker belongs on `t` right now: only when a scan would
## reach it from here (the line-of-sight rule LT uses), so no marker sits on a
## thing behind a wall or under a stair [TOM, playtest v29; PICK]. Each marker
## is checked a few times a second, spread over the frames.
func marker_seen(t: Node3D, wp: Vector3) -> bool:
	var id := t.get_instance_id()
	var f := Engine.get_process_frames()
	var e = _seen.get(id)
	if e == null:
		e = [Targeting.sees(player, t, wp), f - id % 8]
		_seen[id] = e
	elif f - e[1] >= 8:
		e[0] = Targeting.sees(player, t, wp)
		e[1] = f
	return e[0]

func _draw_tip(c: Vector2, bottom: float) -> float:
	var w := minf(size.x - 440.0, 820.0)
	if _tip_dirty:
		_tip_dirty = false
		_tip_h = f_body.get_multiline_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, w - 64.0, z_text).y
	var r := Rect2(c.x - w * 0.5, bottom - _tip_h - 20.0, w, _tip_h + 20.0)
	draw_style_box(_box_tip, r)
	draw_rect(Rect2(r.position.x, r.position.y + 10.0, 4.0, r.size.y - 10.0), c_main)
	draw_multiline_string(f_body, Vector2(r.position.x + 32.0, r.position.y + 10.0 + f_body.get_ascent(z_text)), tip, HORIZONTAL_ALIGNMENT_CENTER, w - 64.0, z_text, -1, c_text)
	return r.position.y

# ---- comms box
# A line too long for the box is shown a page at a time, so the box never
# climbs over the middle of the view.
func _draw_radio(c: Vector2, bottom: float) -> void:
	var w := minf(size.x - 440.0, 760.0)
	var line := f_body.get_height(z_text)
	# Two lines a page at least (one reads badly); three while the box stays clear of the reticle.
	var fit := clampi(int((bottom - (c.y + 76.0) - 46.0) / line), 2, 3)
	var page := radio_page(f_body, z_text, w - 56.0, fit)
	var h := (radio_page_lines() * line + 46.0) * _radio_k
	var r := Rect2(c.x - w * 0.5, bottom - h, w, h)
	draw_style_box(_box_radio, r)
	if _radio_k < 1.0:
		return
	var x := r.position.x + 28.0
	draw_rect(Rect2(r.position.x, r.position.y + 10.0, 4.0, r.size.y - 10.0), c_accent)
	# Signal bars that move while the line is up.
	for i in 4:
		var bh := 4.0 + 8.0 * absf(sin(spin * (5.0 + i * 1.7) + i))
		draw_rect(Rect2(x + i * 5.0, r.position.y + 25.0 - bh, 3.0, bh), c_accent)
	_txt(f_label, Vector2(x + 28.0, r.position.y + 25.0), radio_speaker, z_label, c_accent)
	draw_multiline_string(f_body, Vector2(x, r.position.y + 33.0 + f_body.get_ascent(z_text)), page, HORIZONTAL_ALIGNMENT_LEFT, w - 56.0, z_text, fit, c_text)
	# Time left, and a mark for each page or line still to come.
	draw_rect(Rect2(x, r.end.y - 6.0, (w - 56.0) * radio_left(), 2.0), Color(c_accent, 0.6))
	for i in mini(radio_waiting(), 6):
		draw_rect(Rect2(r.end.x - 34.0 - i * 10.0, r.position.y + 15.0, 6.0, 10.0), Color(c_accent, 0.8))

# ---- scan result: the game is paused while this is up
func _draw_scan_panel(sz: Vector2, c: Vector2) -> void:
	var w := minf(sz.x * 0.72, 880.0)
	var tw := w - 72.0
	if _scan_dirty:
		_scan_dirty = false
		_scan_h = f_body.get_multiline_string_size(scan_body, HORIZONTAL_ALIGNMENT_LEFT, tw, z_text).y
	var line := f_body.get_height(z_text)
	var body_h := minf(_scan_h, floorf((sz.y - 230.0) / line) * line)
	var h := 92.0 + body_h + 62.0
	var k := 1.0 - (1.0 - _scan_k) * (1.0 - _scan_k)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.0, 0.02, 0.05, 0.45 * k))
	var r := Rect2(c.x - w * 0.5, c.y - h * 0.5 * k, w, h * k)
	draw_style_box(_box_scan, r)
	if _scan_k < 1.0:
		return
	var x := r.position.x + 36.0
	var y := r.position.y
	draw_rect(Rect2(x, y + 20.0, 10.0, 10.0), c_scan)
	_txt(f_label, Vector2(x + 20.0, y + 31.0), "SCAN COMPLETE", z_label, c_dim)
	if scan_cat != "":
		_txt(f_label, Vector2(x, y + 31.0), scan_cat.to_upper(), z_label, c_scan, HORIZONTAL_ALIGNMENT_RIGHT, tw)
	_txt(f_title, Vector2(x, y + 68.0), scan_title, z_title, c_scan, HORIZONTAL_ALIGNMENT_LEFT, tw)
	draw_line(Vector2(x, y + 82.0), Vector2(r.end.x - 36.0, y + 82.0), Color(c_scan, 0.45), 1.5)
	draw_multiline_string(f_body, Vector2(x, y + 98.0 + f_body.get_ascent(z_text)), scan_body, HORIZONTAL_ALIGNMENT_LEFT, tw, z_text, int(body_h / line), c_text)
	var hint := "Release LT to continue" if Controls.using_pad else ("Release LOCK to continue" if Controls.touch_active else "Release Shift to continue")
	if scan_new:
		_txt(f_label, Vector2(x, r.end.y - 22.0), "NEW LOGBOOK ENTRY", z_label, c_warn)
	_txt(f_text, Vector2(x, r.end.y - 22.0), hint, z_small, c_dim, HORIZONTAL_ALIGNMENT_RIGHT if scan_new else HORIZONTAL_ALIGNMENT_CENTER, tw)
