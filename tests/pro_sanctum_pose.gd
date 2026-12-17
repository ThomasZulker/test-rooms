extends Node
## TEMPORARY (builder's tool, not a test): poses the ritual in the Furnace
## Sanctum and saves pictures of each stage.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/pro_sanctum_pose.tscn -- /tmp/shots_sanctum [stage ...]
## With no stage names it takes all of them.
const P := preload("res://scripts/prologue/pro_rooms.gd")
var g: Node
var pl: Node
var rit: Node
var out := "/tmp/shots_sanctum"
var want: PackedStringArray = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		want = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	g = load("res://room3d.tscn").instantiate()
	g.current = "ba_sanctum"
	add_child(g)
	pl = g.player
	await get_tree().create_timer(1.0).timeout
	pl.cutscene = true
	g.hud.visible = false
	rit = g.rooms["ba_sanctum"].get_node("Ritual")
	var o: Vector3 = P.BASTION
	var bal: Vector3 = o + P.PT.sanctum_balcony + Vector3(0, 0.1, 0)
	var eye: Vector3 = bal + Vector3(0, 1.6, 0)

	# ---- from the balcony ----
	await shot("form00", bal, 0, -12, 1.5)
	await shot("form00_wide", bal + Vector3(0, 0, 2.0), 0, 2, 0.2)
	await shot("bell_up", bal + Vector3(0, 0, -1.2), 0, 48, 0.2)
	await shot("down", bal + Vector3(0, 0, -1.4), 0, -34, 0.2)
	if on("surge"):
		rit.surge()
	await shot("surge", bal, 0, -12, 0.35)
	rit.form(0.4, 0.0)
	await shot("form04", bal, 0, -8, 4.0)
	rit.form(0.7, 0.0)
	await shot("form07", bal, 0, -2, 4.0)
	rit.form(1.0, 0.0)
	await shot("form10", bal, 0, 0, 4.0)
	await shot("form10_wide", bal + Vector3(0, 0, 2.2), 0, 6, 0.2)
	rit.turn_to(eye)
	await shot("turned", bal, 0, 0, 5.0)
	await shot("turned_wide", bal + Vector3(0, 0, 2.2), 0, 6, 0.2)
	if on("toll"):
		rit.toll(1.0)
	await shot("toll", bal, 0, 22, 1.2)
	if on("blast"):
		rit.blast_at(bal + Vector3(1.6, 0.2, -0.6), func(): print("blast done"))
	await shot("blast", bal + Vector3(-1.5, 0, 1.2), -8, 2, 0.5)
	# ---- from the floor (the player never stands here: for the builder) ----
	await shot("floor_south", o + Vector3(2.5, -39.9, -36.5), 12, 32, 1.5)
	await shot("floor_west", o + Vector3(12.5, -39.9, -43), 78, 22, 0.3)
	await shot("floor_niches", o + Vector3(-3, -39.9, -37), 55, 14, 0.3)
	await shot("floor_back", o + Vector3(0, -39.3, -55), 180, 24, 0.3)
	await shot("niche_close", o + Vector3(-7, -39.9, -52), 62, 18, 0.3)
	rit.form(0.0, 0.0)
	await shot("floor_back_clear", o + Vector3(0, -39.3, -55), 180, 24, 1.0)
	await shot("floor_up", o + Vector3(9, -39.9, -40), 300, 62, 0.3)
	# ---- the fall ----
	rit.form(1.0, 0.0)
	if on("collapse"):
		rit.collapse_balcony()
	await shot("collapse", bal + Vector3(5.2, 0, 0.4), 62, -24, 0.45)
	get_tree().quit()

func on(stage: String) -> bool:
	return want.is_empty() or stage in want

func shot(stage: String, pos: Vector3, yaw_deg: float, pitch_deg: float, wait: float) -> void:
	if not on(stage):
		return
	var t := 0.0
	var n := 0
	while t < wait or n < 6:
		pl.global_position = pos
		pl.velocity = Vector3.ZERO
		pl.yaw = deg_to_rad(yaw_deg)
		pl.pitch = deg_to_rad(pitch_deg)
		await get_tree().process_frame
		t += get_process_delta_time()
		n += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("%s.png" % stage))
	print("POSE ", stage, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
