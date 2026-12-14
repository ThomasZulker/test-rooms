extends Node3D
## Headless check: contact damage on a beat with knockback + invincibility,
## energy orb drop / charge-beam pull / expiry, and LT holding the free-aim view.
var frame := 0
var p
var d
var hits: Array = []
var last_e := 99
var orb: Node3D
var pitch0 := 0.0
var pulling := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.using_pad = true
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(200, 1, 200)
	cs.shape = bx
	floor.add_child(cs)
	floor.position.y = -0.5
	add_child(floor)
	p = CharacterBody3D.new()
	p.set_script(preload("res://scripts/player3d.gd"))
	p.position = Vector3(0, 0.1, 0)
	add_child(p)
	d = StaticBody3D.new()
	d.set_script(preload("res://scripts/target3d.gd"))
	d.center = Vector3(0, 1.0, -2.5)
	d.position = d.center
	d.bob = 0.0
	d.drop_chance = 1.0
	add_child(d)

func _physics_process(_d: float) -> void:
	frame += 1
	if frame == 10:
		Input.action_press("move_forward")
	if frame > 10 and frame <= 250:
		if p.energy < last_e:
			hits.append([frame, last_e - p.energy, Vector2(p.velocity.x, p.velocity.z).length()])
		last_e = p.energy
	if frame == 250:
		Input.action_release("move_forward")
		print("CONTACT 4 s walking into a drone: ", hits.size(), " hits, energy ", p.energy)
		for h in hits:
			print("  hit at %.2f s  -%d  knockback speed %.1f" % [h[0] / 60.0, h[1], h[2]])
		d.hit(99, "pulse")
	if frame == 252:
		for c in get_children():
			if c.get_script() == preload("res://scripts/orb3d.gd"):
				orb = c
		print("DROP: drone gone=", not is_instance_valid(d) or d.is_queued_for_deletion(), " orb=", orb != null)
		if orb:
			p.global_position = orb.global_position + Vector3(0, -1, 8)
			p.energy = 50
	if frame == 260 and orb:
		pulling = true
		p.charging = true
		p.charge = 1.0
	if pulling and not is_instance_valid(orb):
		pulling = false
		print("PULL: orb reached player after %.2f s, energy now %d" % [(frame - 260) / 60.0, p.energy])
		orb = null
		p.charging = false
		p.charge = 0.0
	if frame == 400:
		var o := Node3D.new()
		o.set_script(preload("res://scripts/orb3d.gd"))
		o.position = p.global_position + Vector3(10, 1, 0)
		add_child(o)
		orb = o
	if frame == 400 + 60 * 6 + 5:
		print("EXPIRE: unpulled orb gone after 6 s = ", not is_instance_valid(orb))
		# Free-aim view lock.
		Input.action_press("free_aim")
	if frame == 770:
		Input.action_press("move_back", 1.0)   # inverted: pull down = look up
	if frame == 790:
		Input.action_release("move_back")
		pitch0 = p.pitch
		Input.action_press("lock")
	if frame == 795:
		Input.action_release("free_aim")
	if frame == 860:
		print("VIEW LOCK: pitch at LT %.1f deg, 1 s after RT released %.1f deg (want same)" % [rad_to_deg(pitch0), rad_to_deg(p.pitch)])
		Input.action_release("lock")
	if frame == 920:
		print("LT released: pitch %.1f deg (want back to ~0)" % rad_to_deg(p.pitch))
		print("HEALTH TEST DONE")
		get_tree().quit()
