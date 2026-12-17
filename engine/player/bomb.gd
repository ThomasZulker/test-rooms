extends Node3D
## Morph Ball bomb: ticks, then explodes. Breaks bomb blocks, hurts drones,
## and launches the ball upward if it is close (bomb jump).

var fuse := 0.9
var player: Node3D
var mat: StandardMaterial3D

func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	mat = Util.glow(Color(1.0, 0.9, 0.4), 3.0)
	mi.material_override = mat
	add_child(mi)

func _process(delta: float) -> void:
	fuse -= delta
	var blink := int(fuse * 12.0) % 2 == 0
	mat.albedo_color = Color(1.0, 0.9, 0.4) if blink else Color(1.0, 0.3, 0.1)
	if fuse <= 0.0:
		_explode()

func _explode() -> void:
	Perf.note("bomb")
	Util.flash(get_parent(), global_position, Color(1.0, 0.75, 0.3), 3.2, 0.35)
	var skip: Array[RID] = []
	if player:
		skip.append(player.get_rid())
	Hit.blast(get_world_3d(), global_position, 1.6, 2, "bomb", player, skip)
	if player and player.morphed:
		# Only a bomb going off under the ball launches it. A bomb level with the
		# ball's centre or above it does not push it up.
		var ball: Vector3 = player.global_position + Vector3(0, T.ball_radius, 0)
		var below := ball.y - global_position.y
		var flat := Vector2(ball.x - global_position.x, ball.z - global_position.z).length()
		if below > 0.05 and below < 1.5 and flat < 1.2:
			player.bomb_jump()
	queue_free()
