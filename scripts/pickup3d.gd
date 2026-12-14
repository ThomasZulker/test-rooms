extends Area3D
## Missile expansion pickup.

var amount := 5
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
	mesh.material_override = Util.glow(Color(0.3, 1.0, 0.6), 2.5)
	add_child(mesh)
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 1.0, 0.6)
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
		b.add_missiles(amount)
		Util.flash(get_parent(), global_position, Color(0.3, 1.0, 0.6), 2.0, 0.4)
		if on_gone.is_valid():
			on_gone.call()
		queue_free()
