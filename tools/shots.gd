extends Node
## Screenshot tool: starts the art showcase, then saves views to /tmp/shots.
## godot --path . res://tools/shots.tscn -- "x,y,z,yaw_deg,pitch_deg" ...
var game: Node
func _ready() -> void:
	game = load("res://showcase.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(1.0).timeout
	var g: Node = game.get_child(0)
	g.player.cutscene = true
	g.hud.visible = false
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	var views := OS.get_cmdline_user_args()
	var i := 0
	for v in views:
		var f := v.split(",")
		g.player.global_position = Vector3(float(f[0]), float(f[1]), float(f[2]))
		g.player.velocity = Vector3.ZERO
		g.player.yaw = deg_to_rad(float(f[3]))
		g.player.pitch = deg_to_rad(float(f[4]))
		for k in 25:
			g.player.global_position = Vector3(float(f[0]), float(f[1]), float(f[2]))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/shots/shot_%d.png" % i)
		print("SHOT ", i, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()
