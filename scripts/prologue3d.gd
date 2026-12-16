extends Node
## The prologue (CLAUDE PROPOSAL, built on Tom's spec; Tom edits):
##  1. Crusader transport in orbit (tutorial): the Order has hired the hunter
##     to bring back Brother Caddoc, who fled aboard to confess to the
##     Crusaders. Docking bay -> cargo hold -> service duct -> chapel deck ->
##     engine gallery -> reactor. One lesson per room, each with a payoff.
##  2. Reactor: the chaplains wake the Thurible; Caddoc escapes by pod; the
##     chaplains' charges blow the reactor (the cover-up). 5:00 escape back
##     to the gunship.
##  3. The hunter follows the pod down to the Order's cloister on the planet,
##     sneaks into the inner sanctum, sees the ritual and the weapon, is
##     struck down, loses most powers, wakes in the ruins.
## ALL DIALOGUE IS A DRAFT for Tom to edit (LINES below).

const LINES := {
	"arrive": [
		["WARDEN OSSORY", "Hunter. The Order thanks you for coming so far."],
		["WARDEN OSSORY", "Brother Caddoc fled our cloister with things that are not his, and hid himself aboard a Crusader transport."],
		["WARDEN OSSORY", "The Crusaders are our allies. We cannot take him by force. You can take him quietly."],
		["WARDEN OSSORY", "Bring him back to us. Alive, if heaven allows. Our chaplains aboard will not hinder you."],
	],
	"hold": [["WARDEN OSSORY", "Specimen cages, opened from outside. Someone wanted the crew kept behind locked doors."]],
	"deck": [
		["SHIP PA", "All hands remain in sealed compartments. Containment teams are... [static]"],
		["WARDEN OSSORY", "Those are our brothers, hunter. There has been a misunderstanding. Keep moving."],
	],
	"orders": [["WARDEN OSSORY", "...You were not meant to read that. Find Caddoc. Nothing else is your concern."]],
	"core": [
		["BROTHER CADDOC", "So they sent a hunter. Of course they did."],
		["BROTHER CADDOC", "You think you work for priests. Go and look at what they feed their furnaces. Then decide who you work for."],
		["CHAPLAIN", "Brother Caddoc goes nowhere. Wake the censer."],
	],
	"blast": [
		["SHIP PA", "Warning. Reactor containment failure. All hands abandon ship."],
		["BROTHER CADDOC", "There it is. No witnesses. Not the crew, not you."],
		["BROTHER CADDOC", "They are not furnaces, hunter. Remember that."],
	],
	"away": [
		["WARDEN OSSORY", "Caddoc's pod is falling toward the cloister. Follow him down."],
		["WARDEN OSSORY", "As for the transport: a tragedy. The enemy will answer for it."],
	],
	"yard": [
		["WARDEN OSSORY", "His pod came down inside the cloister walls. He is hiding among us."],
		["WARDEN OSSORY", "Search the yard. Do not enter the inner sanctum. It is consecrated ground."],
	],
	"ritual": [
		["HIERARCH", "Brothers. We have burned the false images of a hundred worlds."],
		["HIERARCH", "We have cleansed the stars of idols, as we were commanded."],
		["ACOLYTES", "As we were commanded."],
		["HIERARCH", "Now feed the fire that cleanses. Let it take the last of the old things."],
		["???", "MORE."],
		["HIERARCH", "Soon, great one. The Crusaders will gather every ship they have. Our allies will stand beside them."],
		["HIERARCH", "And we will bring only this."],
		["???", "A WHOLE WORLD... BURNING."],
		["HIERARCH", "A whole world. An offering worthy of you."],
	],
	"seen": [
		["???", "A WATCHER."],
		["HIERARCH", "The hunter?! Kill it!"],
	],
}
const KIT_START := ["pulse", "morph", "missile", "grapple", "bomb", "varia", "scan", "charge"]
const KIT_AFTER := ["pulse", "scan"]
const ESCAPE_TIME := 300.0
const CORE_ENTRY := Vector3(-400, 4.0, -133)
const GUNSHIP := Vector3(-400, 0, 12.5)

var game: Node
var player: Node
var cs: Cutscene
var state := "intro"
var lesson := ""
var _t := 0.0
var _lt := 0.0              # time in the current lesson
var _seen := {}             # one-time beats already played
var _told_chant := false
var _fade: ColorRect
var _sun: DirectionalLight3D
var _env: Environment
var _blast_hit := false
var _boss: Node = null
var _radio: Array = []
var _radio_t := 0.0
var _boom_t := 2.0
var timer := -1.0
var _start_pos := Vector3.ZERO
var _crates0 := {}

func _ready() -> void:
	player = game.player
	cs = Cutscene.new()
	cs.player = player
	add_child(cs)
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	for c in game.world.get_children():
		if c is DirectionalLight3D:
			_sun = c
		if c is WorldEnvironment:
			_env = c.environment
	_night(true)
	for p in player.powers:
		player.powers[p] = p in KIT_START
	player.missiles = 6
	player.yaw = 0.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.5)
	_arrive()

func _night(on: bool) -> void:
	if _sun:
		_sun.light_energy = 0.4 if on else 0.45
		_sun.light_color = Color(0.6, 0.7, 1.0) if on else Color(0.65, 0.8, 0.95)
	if _env:
		_env.ambient_light_energy = 0.5 if on else 0.55

func _say(key: String, t := 3.4) -> Array:
	var out := []
	for l in LINES[key]:
		out.append({"say": l[1], "who": l[0], "t": t})
	return out

## Radio chatter during play (no cutscene): one line at a time on the HUD.
func radio(key: String) -> void:
	for l in LINES[key]:
		_radio.append("%s: %s" % [l[0], l[1]])

func _radio_tick(delta: float) -> void:
	_radio_t -= delta
	if _radio_t <= 0.0 and not _radio.is_empty() and not cs.running:
		player.hud.msg = _radio.pop_front()
		player.hud.msg_t = 4.5
		_radio_t = 4.6

func _tip(text: String) -> void:
	player.hud.tip = text
	_lt = 0.0

# ---------------- part 1: the transport ----------------
func _arrive() -> void:
	var p: Vector3 = player.global_position
	_start_pos = p
	var steps: Array = [{"cam": [Vector3(-392, 9, 17), GUNSHIP + Vector3(0, 2, 0)]},
		{"move": [Vector3(-406, 5, 2), p + Vector3(0, 1.5, -6)], "t": 6.0}]
	steps.append_array(_say("arrive"))
	await cs.play(steps)
	player.hud.message("OBJECTIVE: FIND BROTHER CADDOC")
	state = "ship"
	lesson = "move"
	_tip("Left stick: walk and turn.   Hold RT: free aim")

func _physics_process(delta: float) -> void:
	_t += delta
	_lt += delta
	if player == null or player.hud == null:
		return
	_radio_tick(delta)
	match state:
		"ship":
			_lessons()
			_ship_beats()
		"escape":
			_escape(delta)
		"explore":
			var pp: Vector3 = player.global_position
			if not _told_chant and pp.z < -12.0 and pp.x > 300.0 and game.current == "pro_yard":
				_told_chant = true
				player.hud.message("Chanting echoes from somewhere below the sanctum...")
			if game.current == "pro_ritual" and pp.z < -41.0:
				state = "ritual"
				_ritual()
		"act":
			if player.recoil > 0.04 or _t > 10.0:
				state = "fall"
				_fall()

## The tutorial: each tip stays until you have done the thing.
func _lessons() -> void:
	var pp: Vector3 = player.global_position
	match lesson:
		"move":
			if pp.distance_to(_start_pos) > 4.0 or _lt > 20.0:
				lesson = "fire"
				_tip("A: fire (hold A to charge).   Shoot the supply crates: they hold energy and missiles")
		"fire":
			if _broken_crates("sh_dock") > 0 or _lt > 20.0:
				lesson = "jump"
				_tip("B: jump. Tap for a short hop, hold for a high jump. Climb to the hatch gantry")
		"jump":
			if pp.y > 2.7 and game.current == "sh_dock":
				lesson = "scan"
				_tip("The hatch is sealed.   D-pad left: scan visor.   Hold LT on the orange panel to scan it")
		"scan":
			if game.flag("sh_hatch"):
				lesson = "door"
				_tip("Hatch released.   D-pad up or A: combat visor.   Shoot the hatch to open it")
		"door":
			if game.current == "sh_hold":
				lesson = "lock"
				_tip("LT: lock on.   Hold LT and move the stick to strafe around your target.   A: fire")
		"lock":
			var foes := _hold_foes()
			if foes.size() <= 3 or _lt > 40.0:
				lesson = "charge"
				_tip("Hold A to charge, release for a powerful shot.   Locked on, tap B while strafing to dash")
		"charge":
			var foes := _hold_foes()
			if foes.size() == 1 and foes[0].scan_name == "BULWARK TURRET":
				lesson = "missile"
				_tip("Beam fire bounces off the turret's shell.   X: fire a missile")
			elif foes.is_empty():
				lesson = "duct"
				_tip("")
		"missile":
			if _hold_foes().is_empty():
				lesson = "duct"
				_tip("")
		"duct":
			if game.current == "sh_duct":
				lesson = "morph"
				_tip("Y: Morph Ball.   Roll under the collapsed bulkhead")
		"morph":
			if pp.z < -46.0:
				lesson = "bomb"
				_tip("In Morph Ball, A: lay a bomb.   Blast the grate")
		"bomb":
			if game.taken.has("sh_duct:sh_grate"):
				lesson = "bombjump"
				_tip("Lay a bomb and stay on it: the blast throws you up onto the ledge")
		"bombjump":
			if pp.y > 3.85 and pp.z < -53.5:
				lesson = "stand"
				_tip("Y: stand up (where there is room)")
		"stand":
			if game.current == "sh_deck":
				lesson = "logs"
				_tip("Scan the terminals (scan visor, hold LT) to read logs.   Start: Logbook")
		"logs":
			if _lt > 12.0 or pp.z < -74.0:
				lesson = "grapple"
				_tip("Hull breach.   Jump, then hold LT on the grapple point to swing.   Release LT to let go")
		"grapple":
			if pp.z < -86.0 and pp.y > 3.0:
				lesson = "heat"
				_tip("")
		"heat":
			if game.current == "sh_engine":
				lesson = "boss"
				_tip("")

func _broken_crates(room: String) -> int:
	if not game.rooms.has(room):
		return 0
	var n := 0
	for c in game.rooms[room].get_children():
		if c.get("look") != null:
			n += 1
	if not _crates0.has(room):
		_crates0[room] = n
	return _crates0[room] - n

func _hold_foes() -> Array:
	var out := []
	if not game.rooms.has("sh_hold") or game.flag("sh_hold_clear"):
		return out
	for c in game.rooms["sh_hold"].get_children():
		if c.get("scan_name") in ["SCUTTLER", "SKYRAY", "BULWARK TURRET"] and c.get("hp") != null and c.hp > 0:
			out.append(c)
	return out

## Story beats on the ship, each played once.
func _ship_beats() -> void:
	var pp: Vector3 = player.global_position
	# Lockdown: only once you are well inside (never as you step through the
	# door), and the door behind you only stays locked while you are in the
	# hold, so you can never be locked OUT.
	var in_hold: bool = game.current == "sh_hold" and pp.z < -14.5
	if in_hold and not _seen.has("hold"):
		_seen.hold = true
		player.hud.message("CONTAINMENT BREACH: HOLD LOCKED DOWN")
		radio("hold")
	if game.doors.has("DS1"):
		game.doors["DS1"].locked = _seen.has("hold") and not game.flag("sh_hold_clear") and game.current == "sh_hold"
	if _seen.has("hold") and not game.flag("sh_hold_clear") and game.current == "sh_hold" and _hold_foes().is_empty():
		game.set_flag("sh_hold_clear")
		player.hud.message("LOCKDOWN LIFTED")
	if game.current == "sh_deck" and not _seen.has("deck"):
		_seen.deck = true
		radio("deck")
	if game.logbook.has("icon_orders_1") and not _seen.has("orders"):
		_seen.orders = true
		radio("orders")
	if game.current == "sh_core" and pp.z < -133.5 and not _seen.has("core"):
		_seen.core = true
		_core()

func _core() -> void:
	state = "boss"
	_tip("")
	if game.doors.has("DS5"):
		game.doors["DS5"].locked = true
	_boss = game.rooms["sh_core"].get_node_or_null("Boss")
	var pod := Vector3(-394, 11.5, -167)
	var steps: Array = [{"cam": [Vector3(-398, 7, -156), pod]}, {"move": [Vector3(-390, 9, -158), pod], "t": 3.0, "say": LINES.core[0][1], "who": LINES.core[0][0]}]
	steps.append({"say": LINES.core[1][1], "who": LINES.core[1][0], "t": 5.0})
	steps.append({"cam": [Vector3(-400, 6, -138), Vector3(-400, 14, -150)], "say": LINES.core[2][1], "who": LINES.core[2][0], "t": 3.0})
	if _boss:
		steps.append({"move": [Vector3(-404, 5, -136), Vector3(-391, 8, -150)], "t": 2.5})
	await cs.play(steps)
	if _boss:
		_boss.active = true
		_boss.died.connect(_boss_down)
		_tip("Lock on to the glowing vents (LT).   Jump the ring of fire")
		_watch_boss()
	else:
		_boss_down()

func _watch_boss() -> void:
	while is_instance_valid(_boss) and _boss.phase == 1:
		await get_tree().process_frame
	if is_instance_valid(_boss):
		_tip("The core is exposed.   Charged shots (hold A) and missiles (X) hit hardest")

func _boss_down() -> void:
	_tip("")
	game.set_flag("sh_boss_dead")
	await get_tree().create_timer(1.2).timeout
	var react := Vector3(-400, 10, -150)
	var pod: Node3D = game.rooms["sh_core"].get_node_or_null("Pod")
	var steps: Array = [{"cam": [Vector3(-388, 6, -140), react]}]
	steps.append({"call": _reactor_blasts})
	steps.append({"say": LINES.blast[0][1], "who": LINES.blast[0][0], "t": 3.0})
	steps.append({"cam": [Vector3(-398, 8, -158), Vector3(-394, 11, -167)], "say": LINES.blast[1][1], "who": LINES.blast[1][0], "t": 3.4})
	steps.append({"say": LINES.blast[2][1], "who": LINES.blast[2][0], "t": 3.4})
	steps.append({"call": func(): _launch_pod(pod)})
	steps.append({"move": [Vector3(-398, 6, -160), Vector3(-394, 26, -167)], "t": 2.0})
	await cs.play(steps)
	if is_instance_valid(pod):
		pod.queue_free()
	game.set_flag("sh_pod_gone")
	game.set_flag("sh_escape")
	_alarm_lights()
	if game.doors.has("DS5"):
		game.doors["DS5"].locked = false
	timer = ESCAPE_TIME
	player.hud.timer = timer
	player.hud.message("REACTOR CRITICAL: RETURN TO YOUR GUNSHIP")
	_tip("Get back to the docking bay!")
	state = "escape"

func _reactor_blasts() -> void:
	var react := Vector3(-400, 10, -150)
	for i in 3:
		Util.flash(game.world, react + Vector3(randf_range(-2, 2), randf_range(-6, 6), randf_range(-2, 2)), Color(1.0, 0.4, 0.15), 4.0, 0.6)

func _fly(ship: Node3D) -> void:
	if not is_instance_valid(ship):
		return
	var tw := create_tween()
	tw.tween_property(ship, "position", ship.position + Vector3(0, 2.5, 0), 1.2)
	tw.tween_property(ship, "position", ship.position + Vector3(0, 3.5, 40), 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func _launch_pod(pod: Node3D) -> void:
	if not is_instance_valid(pod):
		return
	Util.flash(game.world, pod.global_position, Color(0.5, 0.85, 1.0), 3.0, 0.5)
	var tw := create_tween()
	tw.tween_property(pod, "global_position", pod.global_position + Vector3(0, 30, 0), 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

## Rooms built from now on read sh_escape; recolour the lights already loaded.
func _alarm_lights() -> void:
	for id in game.rooms:
		for c in game.rooms[id].get_children():
			if c is OmniLight3D and c.light_color.b > 0.8:
				c.light_color = Color(1.0, 0.22, 0.15)

func _escape(delta: float) -> void:
	if cs.running or game.get_tree().paused:
		return
	timer -= delta
	player.hud.timer = maxf(timer, 0.0)
	_lt = 0.0
	# Explosions somewhere in the room around you.
	_boom_t -= delta
	if _boom_t <= 0.0:
		_boom_t = randf_range(1.2, 2.6)
		var at: Vector3 = player.global_position + Vector3(randf_range(-9, 9), randf_range(2, 6), randf_range(-9, 9))
		Util.flash(game.world, at, Color(1.0, 0.45, 0.15), 2.5, 0.5)
	if timer <= 0.0:
		state = "timeout"
		_timeout()
		return
	if game.current == "sh_dock" and player.global_position.distance_to(GUNSHIP) < 7.0:
		state = "away"
		_away()

func _timeout() -> void:
	player.hud.timer = -1.0
	var tw := create_tween()
	tw.tween_property(_fade, "color", Color(1, 0.9, 0.8, 1), 0.4)
	await tw.finished
	player.hud.message("THE TRANSPORT WAS DESTROYED. TRY AGAIN.")
	player.energy = player.max_energy
	game.travel("sh_core", CORE_ENTRY, 0.0, "REACTOR CORE")
	await get_tree().create_timer(0.7).timeout
	_fade.color = Color(0, 0, 0, 0)
	timer = ESCAPE_TIME
	player.hud.timer = timer
	state = "escape"

func _away() -> void:
	player.hud.timer = -1.0
	_tip("")
	var ship: Node3D = game.rooms["sh_dock"].get_node_or_null("Gunship")
	var steps: Array = [{"cam": [Vector3(-390, 4, 4), GUNSHIP + Vector3(0, 2, 0)]}]
	steps.append({"call": func(): player.visible = false})
	steps.append({"call": func(): _fly(ship)})
	steps.append({"move": [Vector3(-400, 6, -4), Vector3(-400, 5, 30)], "t": 2.8})
	steps.append({"call": func(): Util.flash(game.world, Vector3(-400, 6, -5), Color(1.0, 0.8, 0.55), 12.0, 1.2)})
	steps.append({"wait": 0.6})
	await cs.play(steps)
	player.visible = true
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color", Color(0, 0, 0, 1), 0.6)
	await tw2.finished
	to_planet()

# ---------------- part 2: the planet ----------------
## Also the test entry point for the planet half.
func to_planet() -> void:
	state = "landing"
	player.hud.timer = -1.0
	for id in game.rooms.keys():
		game.unload_room(id)
	await get_tree().process_frame
	game.load_room("pro_yard")
	game.current = "pro_yard"
	player.global_position = Vector3(300, 0.1, 15)
	player.velocity = Vector3.ZERO
	player.spawn = player.global_position
	player.yaw = 0.0
	player.energy = player.max_energy
	player.missiles = player.max_missiles
	await get_tree().create_timer(0.5).timeout
	create_tween().tween_property(_fade, "color:a", 0.0, 1.5)
	var p: Vector3 = player.global_position
	var steps: Array = []
	steps.append_array(_say("away"))
	steps.append({"cam": [Vector3(314, 8, -14), Vector3(292, 1, 6)]})
	steps.append({"move": [Vector3(304, 3, 18), p + Vector3(0, 1.5, -10)], "t": 5.0})
	steps.append_array(_say("yard"))
	await cs.play(steps)
	player.hud.message("OBJECTIVE: FIND BROTHER CADDOC")
	state = "explore"

func ritual_node() -> Node:
	return game.rooms["pro_ritual"].get_node("Ritual")

func _ritual() -> void:
	var r := ritual_node()
	var c: Vector3 = r.global_position
	var steps: Array = [
		{"cam": [c + Vector3(14, 6, 14), c + Vector3(0, 2, 0)]},
		{"move": [c + Vector3(-10, 4, 12), c + Vector3(0, 3, 0)], "t": 6.0, "say": LINES.ritual[0][1], "who": LINES.ritual[0][0]},
	]
	for i in range(1, 3):
		steps.append({"say": LINES.ritual[i][1], "who": LINES.ritual[i][0], "t": 3.0})
	steps.append({"call": func(): r.surge()})
	steps.append({"say": LINES.ritual[3][1], "who": LINES.ritual[3][0], "t": 3.2})
	steps.append({"cam": [c + Vector3(0, 2.0, 15), c + Vector3(0, 9, 0)], "call": func(): r.form(0.7, 4.0)})
	steps.append({"wait": 2.5})
	steps.append({"say": LINES.ritual[4][1], "who": LINES.ritual[4][0], "t": 2.5})
	steps.append({"say": LINES.ritual[5][1], "who": LINES.ritual[5][0], "t": 4.0})
	steps.append({"cam": [c + Vector3(10, 3, 4), c + Vector3(0, 6, -13)], "call": func(): r.raise_weapon(5.0)})
	steps.append({"say": LINES.ritual[6][1], "who": LINES.ritual[6][0], "t": 5.0})
	steps.append({"cam": [c + Vector3(0, 3, 13), c + Vector3(0, 10, 0)], "call": func(): r.form(1.0, 2.0)})
	steps.append({"say": LINES.ritual[7][1], "who": LINES.ritual[7][0], "t": 3.0})
	steps.append({"say": LINES.ritual[8][1], "who": LINES.ritual[8][0], "t": 3.0})
	await cs.play(steps)
	r.form(1.0, 0.1)
	r.raise_weapon(0.1)
	player.hud.message("STOP THEM")
	_t = 0.0
	state = "act"

func _fall() -> void:
	var r := ritual_node()
	var pp: Vector3 = player.global_position
	r.turn_to(pp)
	var c: Vector3 = r.global_position
	var steps: Array = [{"cam": [c + Vector3(3, 6, 9), c + Vector3(0, 10, 0)], "say": LINES.seen[0][1], "who": LINES.seen[0][0], "t": 2.5}]
	steps.append({"say": LINES.seen[1][1], "who": LINES.seen[1][0], "t": 2.0})
	await cs.play(steps)
	_blast_hit = false
	r.blast_at(pp + Vector3(0, 1.0, 0), func(): _blast_hit = true)
	while not _blast_hit:
		await get_tree().process_frame
	player.hurt(1, pp + Vector3(0, 0, -3))
	player.energy = 9
	for p in player.powers.keys():
		if not p in KIT_AFTER and player.powers[p]:
			player.set_power(p, false)
			await get_tree().create_timer(0.7).timeout
	var bal: Node = game.rooms["pro_ritual"].find_child("Balcony", true, false)
	if bal:
		Util.flash(game.world, bal.global_position, Color(0.8, 0.6, 0.4), 4.0, 0.6)
		bal.queue_free()
	await get_tree().create_timer(0.9).timeout
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	await tw.finished
	_wake()

func _wake() -> void:
	state = "done"
	_night(false)
	for id in game.rooms.keys():
		game.unload_room(id)
	game.load_room("hall")
	game.current = "hall"
	game.set_flag("ev_sandstorm")
	player.global_position = Vector3(0, 0.1, 14)
	player.velocity = Vector3.ZERO
	player.spawn = player.global_position
	player.yaw = 0.0
	player.energy = 30
	await get_tree().create_timer(1.0).timeout
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 2.5)
	player.hud.message("SUIT INTEGRITY CRITICAL. MOST SYSTEMS LOST.")
	await get_tree().create_timer(3.5).timeout
	player.hud.message("GUNSHIP: NO SIGNAL.   COMMS: NO SIGNAL")
	Perf.note("prologue done")
