extends Node3D
## Mock of the whole visor HUD, built ONLY from HudSkin (CLAUDE PROPOSAL), over a
## live 3D view of the proof corridor with the real arm cannon.
##
##   godot --path . --rendering-driver opengl3 res://tools/art2/hud_preview.tscn -- --state=combat --out=/tmp/visor
##
##   --state=combat | scan | scaninfo | damage | low | escape | enter | all
##   --out=DIR      saves DIR/visor_<state>.png and quits (without it: runs live)
##   --white        white backdrop instead of the corridor (worst case for readability)
##   --bare         no HUD at all (for before / after shots)
##
## MockHud below is the part to copy: it is a stand-in for scripts/hud3d.gd and
## shows how each game value reaches the skin.

const STATES := ["combat", "scan", "scaninfo", "damage", "low", "escape", "enter"]

## Same shape as Player3D.BEAMS.
const BEAMS := [
	{"name": "PULSE", "color": Color(1.0, 0.85, 0.35)},
	{"name": "ARC", "color": Color(0.8, 0.45, 1.0)},
	{"name": "FROST", "color": Color(0.55, 0.9, 1.0)},
	{"name": "EMBER", "color": Color(1.0, 0.4, 0.15)},
]


class MockHud extends Control:
	var cam: Camera3D
	var glass: ColorRect
	var frame: Control
	var state := "combat"
	var t := 0.0

	# ---- the values the real HUD reads from the player / game ----
	var energy := 287
	var max_energy := 399
	var missiles := 7
	var max_missiles := 10
	var beam := 0
	var charge := 0.0          # 0..1
	var hurt := 0.0            # 1 on a hit, decays
	var scan_visor := false
	var alarm := false
	var timer := -1.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		glass = HudSkin.glass()              # first: draws behind this Control's _draw
		add_child(glass)
		frame = HudSkin.frame()              # last: the rim is in front of the display
		add_child(frame)
		material = HudSkin.element_material()    # optional: white-hot line cores

	func set_state(s: String) -> void:
		state = s
		energy = 287
		charge = 0.0
		hurt = 0.0
		scan_visor = false
		alarm = false
		timer = -1.0
		beam = 0
		match s:
			"combat":
				charge = 0.62
			"scan", "scaninfo":
				scan_visor = true
			"damage":
				energy = 141
				hurt = 0.9
				beam = 3
			"low":
				energy = 17
			"escape":
				alarm = true
				timer = 277.52
				energy = 164
				beam = 1
			"enter":
				beam = 2
				charge = 1.0

	func _process(delta: float) -> void:
		t += delta
		var low := energy < 30
		var m: ShaderMaterial = glass.material
		m.set_shader_parameter("damage", hurt)
		m.set_shader_parameter("low_energy", 1.0 if low else 0.0)
		m.set_shader_parameter("scan", 1.0 if scan_visor else 0.0)     # fade it over ~0.2 s in the game
		m.set_shader_parameter("charge", charge)
		m.set_shader_parameter("alarm", 1.0 if alarm else 0.0)
		m.set_shader_parameter("beam_color", BEAMS[beam].color)
		(material as ShaderMaterial).set_shader_parameter("flicker", hurt)
		frame.get_node("LedB").modulate = HudSkin.DANGER if (low or alarm) and fmod(t, 0.6) < 0.3 else HudSkin.WARN
		queue_redraw()

	func _at(world: Vector3) -> Vector2:
		return cam.unproject_position(world)

	func _draw() -> void:
		var sz := size
		var c := sz * 0.5
		var low := energy < 30

		# ---- always on ----
		HudSkin.draw_energy(self, sz, energy, max_energy, t, low)
		HudSkin.draw_missiles(self, sz, missiles, max_missiles, false, t)
		HudSkin.draw_beam(self, sz, BEAMS, beam, [true, true, true, state != "combat"], charge, 0.0, t)
		var radar := HudSkin.draw_radar_frame(self, sz)
		HudSkin.begin(self, radar)                       # blips: x right, y down, player at 0,0
		HudSkin.sprite(self, "dot", Vector2(-22, -48), HudSkin.WARN)
		HudSkin.sprite(self, "dot", Vector2(31, -30), HudSkin.WARN)
		HudSkin.sprite(self, "dot", Vector2(8, -71), Color(HudSkin.NORMAL, 0.7), 0.0, 0.7)
		HudSkin.end(self)

		match state:
			"combat":
				var tgt := _at(Vector3(-0.9, 2.2, -9.0))
				HudSkin.draw_reticle(self, "lock", tgt, t)
				HudSkin.draw_range(self, tgt, 8.4)
				HudSkin.draw_reticle(self, "hover", _at(Vector3(1.5, 1.2, -6.5)), t)
				HudSkin.draw_reticle(self, "idle", c, t, charge, BEAMS[beam].color)
				HudSkin.draw_tip(self, sz, "Hold A to charge, release for a powerful shot")
			"scan", "scaninfo":
				HudSkin.draw_scan_marker(self, _at(Vector3(-2.3, 1.5, -4.2)), "new", t)
				HudSkin.draw_scan_marker(self, _at(Vector3(2.3, 1.3, -6.6)), "action", t)
				HudSkin.draw_scan_marker(self, _at(Vector3(0.0, 2.9, -11.8)), "done", t)
				HudSkin.draw_mode(self, sz, "SCAN VISOR")
				if state == "scan":
					HudSkin.draw_scan_target(self, c + Vector2(0, -8), 46.0, 0.64, true, t)
					HudSkin.draw_tip(self, sz, "Hold LT on a marker to scan it")
				else:
					HudSkin.draw_scan_panel(self, sz, "CAPTAIN'S LOG: THE REFUGEE", "CRUSADER RECORDS",
						"A brother of the Order came aboard at the last supply stop and asked for sanctuary. He says he has something the High Command must hear, and that he will say it to no one else. Our chaplains want him handed over.",
						true, "RELEASE LT")
			"damage":
				HudSkin.draw_reticle(self, "idle", c, t)
				HudSkin.draw_warning(self, sz, "EXTREME HEAT", 0.7, t)
			"low":
				HudSkin.draw_reticle(self, "idle", c, t)
				HudSkin.draw_message(self, sz, "ENERGY LOW", 1.0, HudSkin.DANGER)
				HudSkin.draw_radio(self, sz, "WARDEN OSSORY", "Those are our brothers, hunter. There has been a misunderstanding. Keep moving.", 1.0, t)
			"escape":
				HudSkin.draw_timer(self, sz, timer, 300.0, "REACTOR CRITICAL", t)
				HudSkin.draw_reticle(self, "free", c + Vector2(40, -30), t, 0.0, BEAMS[beam].color)
				HudSkin.draw_radio(self, sz, "SHIP PA", "All hands remain in sealed compartments. Containment teams are... [static]", 1.0, t)
			"enter":
				HudSkin.draw_area_name(self, sz, "AFT CARGO NAVE", "TROOPSHIP PALMER  /  DECK 3", 1.0)
				HudSkin.draw_reticle(self, "grapple", _at(Vector3(1.7, 3.0, -5.0)), t)
				HudSkin.draw_reticle(self, "idle", c, t, charge, BEAMS[beam].color)
				HudSkin.draw_boost(self, sz, 0.45)


var hud: MockHud
var gun: Arm3D
var cam: Camera3D


func _ready() -> void:
	var state := "combat"
	var out := ""
	var white := false
	var bare := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--state="):
			state = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--white":
			white = true
		elif a == "--bare":
			bare = true

	# the world: same setup as tools/art2/view.gd
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.93, 0.9) if white else Color(0.004, 0.006, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.42, 0.5)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = not white
	env.fog_light_color = Color(0.05, 0.09, 0.13)
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if not white:
		add_child(Art2.load_room("proof"))
	Fx2.spawn(self, Art2.sidecar("proof"), false)
	cam = Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.position = Vector3(0.0, 1.6, -0.6)
	add_child(cam)
	cam.make_current()
	# the real arm cannon, mounted exactly as Player3D mounts it
	gun = Arm3D.new(Util.glow(Color(0.4, 0.9, 1.0), 1.0))
	gun.position = Vector3(0.25, -0.25, -0.44)
	gun.rotation.y = 0.07
	gun.scale = Vector3.ONE * 0.85
	cam.add_child(gun)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = MockHud.new()
	hud.cam = cam
	hud.visible = not bare
	layer.add_child(hud)

	if out == "":
		hud.set_state(state if state != "all" else "combat")
		return
	DirAccess.make_dir_recursive_absolute(out)
	for s: String in (STATES if state == "all" else [state]):
		hud.set_state(s)
		_tint_gun()
		hud.t = 1.3                      # the same moment of every animation in every shot
		for k in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/visor_%s.png" % [out, s])
		print("SAVED ", s, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" 2d_draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()


func _tint_gun() -> void:
	var col: Color = BEAMS[hud.beam].color
	gun.tip_mat.albedo_color = col
	gun.tip_mat.emission = col


func _process(delta: float) -> void:
	if gun:
		gun.tick(delta, hud.charge)
