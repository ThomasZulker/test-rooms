extends Node
## Keeps the player on the sanctum balcony (node "BalconyHold") without a
## wall. The brief asked for an invisible k.blocker above the parapet line,
## but a collision shape there also stops the lock-on and scan rays
## (player3d.find_target and the test harness's sees() cast physics rays), so
## nothing below could be scanned from the balcony. This holds the player's
## position instead: while they are at balcony height they cannot pass the
## parapet line. Shots are not stopped: they fly on into the sanctum.
## The bay's side walls are real masonry; only the front needs this.

var front_z := 0.0        # world z of the parapet line (the player stays on the +z side of it)
var floor_y := 0.0        # world y of the balcony floor
var x_min := -INF
var x_max := INF
var enabled := true

func _ready() -> void:
	process_physics_priority = 100      # after the player has moved

func _physics_process(_delta: float) -> void:
	if not enabled:
		return
	var g := get_tree().get_first_node_in_group("game")
	if g == null or not is_instance_valid(g.player):
		return
	var pl: CharacterBody3D = g.player
	var p := pl.global_position
	if p.y < floor_y - 1.2 or p.y > floor_y + 14.0 or p.x < x_min or p.x > x_max or p.z > front_z + 6.0:
		return
	if p.z < front_z:
		p.z = front_z
		pl.global_position = p
		if pl.velocity.z < 0.0:
			pl.velocity.z = 0.0
