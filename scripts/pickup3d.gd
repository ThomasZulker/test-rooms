extends Area3D
## Missile expansion pickup.

var amount := 5
var flag := ""            # story flag set when taken
var kind := "missile"     # "relic": a martyr's relic (placeholder upgrade)
var mesh: MeshInstance3D
var on_gone := Callable()   # set by the room so a taken pickup stays taken
var scannable := true    # off: no scan marker, cannot be scanned
var scan_name := "MISSILE EXPANSION"
var scan_text := "Ordnance module. Increases missile capacity by 5."

func _ready() -> void:
	add_to_group("pickups")
	if scannable:
		add_to_group("scannable")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.8
	cs.shape = sh
	add_child(cs)
	mesh = MeshInstance3D.new()
	var bm := PrismMesh.new()
	bm.size = Vector3(0.5, 0.7, 0.5)
	mesh.mesh = bm
	var col := Color(1.0, 0.82, 0.45) if kind == "relic" else Color(0.3, 1.0, 0.6)
	if kind == "relic":
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.6
		sm.radial_segments = 6
		sm.rings = 2
		mesh.mesh = sm
	mesh.material_override = Util.glow(col, 2.5)
	add_child(mesh)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.5
	l.omni_range = 5.0
	add_child(l)
	body_entered.connect(_on_body)

func is_lockable() -> bool:
	return true

func _process(delta: float) -> void:
	mesh.rotation.y += delta * 2.0
	mesh.position.y = sin(Time.get_ticks_msec() * 0.003) * 0.15

func _on_body(b: Node) -> void:
	Perf.note("pickup")
	if b.has_method("add_missiles"):
		if kind == "relic":
			var game := get_tree().get_first_node_in_group("game")
			if game and flag != "":
				game.set_flag(flag)
			if b.hud:
				b.hud.message("MARTYR'S RELIC RECOVERED  (upgrade placeholder)")
		else:
			b.add_missiles(amount)
		Util.flash(get_parent(), global_position, Color(0.3, 1.0, 0.6), 2.0, 0.4)
		if on_gone.is_valid():
			on_gone.call()
		queue_free()
