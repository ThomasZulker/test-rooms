extends Node
## Temporary: poses the Thurible mid-fight and saves pictures (the shots tool
## cannot). godot --path . res://tests/pro_reactor_pose.tscn -- /tmp/out
const P := preload("res://scripts/prologue/pro_rooms.gd")
var g: Node
var b: Node
var pl: Node
var out := "/tmp/shots_reactor_boss"
var n := 0
var cam_at := Vector3.ZERO

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	ArtDress.enabled = false
	g = load("res://room3d.tscn").instantiate()
	g.current = "lv_reactor"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.hud.visible = false
	pl = g.player
	pl.cutscene = true
	b = g.rooms["lv_reactor"].get_node("Thurible")
	var o: Vector3 = P.SHIP
	cam_at = o + Vector3(1.5, 0.1, -88.5)
	hold()
	await get_tree().physics_frame
	await get_tree().physics_frame
	b.wake()
	await until(func(): return b.state == "wake" and b.st_t > 1.5)
	await snap("wake")
	await until(func(): return b.state == "breathe" and b.st_t > 0.8)
	await snap("vents_open")
	await until(func(): return b.state == "breathe" and b.st_t > 1.22)
	await snap("bolts")
	# the swing coming at the camera
	await until(func(): return b.state == "across" and b.st_t > 1.75)
	await snap("swing")
	await until(func(): return b.state == "breathe" and b.st_t > 1.15)
	await snap("breathe_near")
	await until(func(): return b.state == "hold")
	await snap("slam_tell")
	await until(func(): return b.ring_on and b.ring_r > 8.5)
	await snap("slam_ring")
	# phase 2
	await until(func(): return b.state == "breathe" and b.st_t > 0.5)
	for v in b.vents.duplicate():
		v.hit(6, "pulse")
	await until(func(): return b.state == "split" and b.st_t > 1.0)
	await snap("split")
	await until(func(): return b.state == "breathe" and b.st_t > 0.95)
	await snap("phase2_bolts")
	await until(func(): return b.state == "across" and b.st_t > 1.2)
	b.body.hit(40, "pulse")
	await until(func(): return b.state == "dying" and b.st_t > 0.9)
	await snap("dying")
	await until(func(): return b.state == "fall" and b.st_t > 0.45)
	await snap("fall")
	print("POSE DONE flag=", g.flag("lv_boss_dead"))
	get_tree().quit()

func hold() -> void:
	pl.global_position = cam_at
	pl.velocity = Vector3.ZERO
	pl.energy = 99
	pl.hurt_t = 0.0
	b._last_p = cam_at

func until(cond: Callable, max_s := 30.0) -> void:
	var k := int(max_s * 60.0)
	while k > 0 and is_instance_valid(b) and not cond.call():
		k -= 1
		hold()
		await get_tree().physics_frame
	if k <= 0:
		print("  (timed out, state ", b.state, ")")

func snap(label: String) -> void:
	hold()
	var to: Vector3 = b.bob.global_position - pl.eye_pos()
	pl.yaw = atan2(-to.x, -to.z)
	pl.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()) * 0.8, -0.5, 0.7)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("%02d_%s.png" % [n, label]))
	print("SNAP ", n, " ", label, " state=", b.state, " phase=", b.phase, " s=%.1f h=%.1f" % [b.s, b.h])
	n += 1
