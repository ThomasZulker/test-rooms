extends Node
## Room-local guard for the undercroft (lv_crawl). A ball bomb that goes off
## within its blast radius of a conduit grate always breaks it.
## Why: scripts/bomb3d.gd looks at the first 16 shapes its blast touches and
## no more. Inside the conduit ten or so wall boxes are in reach of every
## bomb, so a grate could be left out of that list and never break: a dead
## end. This watches the room's bombs and makes good any grate one missed.

const BLAST := 1.6

var grates: Array = []      # [[node, half_size], ...]
var _bombs := {}            # bomb instance id -> where it was last seen

func _physics_process(_delta: float) -> void:
	var live := {}
	for b in get_tree().get_nodes_in_group("bombs"):
		if not b.is_queued_for_deletion():
			live[b.get_instance_id()] = b.global_position
	for id in _bombs:
		if not live.has(id):
			_blast(_bombs[id])
	_bombs = live

func _blast(p: Vector3) -> void:
	for e in grates:
		if not is_instance_valid(e[0]):
			continue
		var n: Node3D = e[0]
		if n.is_queued_for_deletion():
			continue
		var half: Vector3 = e[1]
		var d: Vector3 = p - n.global_position
		var near := Vector3(clampf(d.x, -half.x, half.x), clampf(d.y, -half.y, half.y), clampf(d.z, -half.z, half.z))
		if d.distance_to(near) < BLAST:
			n.hit(2, "bomb")
