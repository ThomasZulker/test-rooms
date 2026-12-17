extends StaticBody3D
## A lockable, scannable, shootable box for tests.
var hp := 3
var dead := false
var hits: Array = []        # [dmg, kind, charged]
var vel := Vector3.ZERO
var scannable := true
var scan_name := "TEST TARGET"
var scan_text := "A box that takes hits."
var scan_slow := false
var as_enemy := true

func _ready() -> void:
	add_to_group("lockable")
	add_to_group("scannable")
	if as_enemy:
		add_to_group("enemies")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.8, 0.8, 0.8)
	cs.shape = sh
	add_child(cs)

func is_lockable() -> bool:
	return not dead

func hit(dmg: int, kind: String) -> void:
	hits.append([dmg, kind, Hit.charged])
	hp -= dmg
	if hp <= 0:
		dead = true
		queue_free()
