extends Node
## The prologue: the hunter arrives at the Iconoclast cloister at night,
## hired to find a rogue brother; sneaks into the inner sanctum, witnesses the
## ritual and the weapon, opens fire, is struck down, loses most of the suit's
## powers and falls. Wakes in the ruins (Landing Hall): act 1 begins.
## ALL DIALOGUE IS A DRAFT for Tom to edit (LINES below).

const LINES := {
	"intro": [
		["WARDEN OSSORY", "Hunter. You came quietly. Good. The Order thanks you for coming so far."],
		["WARDEN OSSORY", "One of our brothers has strayed. Brother Caddoc fled the cloister three nights ago, carrying things that are not his."],
		["WARDEN OSSORY", "Find him and bring him back to us. Alive, if heaven allows. The reward stands either way."],
		["WARDEN OSSORY", "Rest in the yard until morning prayers. Do not enter the inner sanctum. It is consecrated ground."],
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
const KIT_START := ["pulse", "morph", "missile", "grapple", "bomb", "varia", "scan"]
const KIT_AFTER := ["pulse", "scan"]

var game: Node
var player: Node
var cs: Cutscene
var state := "intro"
var _t := 0.0
var _told_chant := false
var _fade: ColorRect
var _sun: DirectionalLight3D
var _env: Environment
var _blast_hit := false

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
	player.yaw = 0.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.5)
	_intro()

func _night(on: bool) -> void:
	if _sun:
		_sun.light_energy = 0.4 if on else 0.45
		_sun.light_color = Color(0.6, 0.7, 1.0) if on else Color(0.65, 0.8, 0.95)
	if _env:
		_env.ambient_light_energy = 0.5 if on else 0.55

func _say(key: String) -> Array:
	var out := []
	for l in LINES[key]:
		out.append({"say": l[1], "who": l[0], "t": 3.2})
	return out

func _intro() -> void:
	var p: Vector3 = player.global_position
	# Inside the yard: a slow drift from the far corner down to the hunter.
	var steps: Array = [{"cam": [Vector3(314, 8, -14), Vector3(298, 1, 10)]},
		{"move": [Vector3(304, 3, 18), p + Vector3(0, 1.5, -10)], "t": 6.0}]
	steps.append_array(_say("intro"))
	await cs.play(steps)
	player.hud.message("OBJECTIVE: FIND BROTHER CADDOC")
	state = "explore"

func _physics_process(delta: float) -> void:
	_t += delta
	match state:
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
	player.hud.message("COMMS: NO SIGNAL")
	Perf.note("prologue done")
