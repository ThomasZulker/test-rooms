extends Node
## Calls `then` once when `who` (an engine enemy) has DIED, then frees itself.
## Rooms use it to set a story flag when a particular enemy dies: the
## engine's enemies have no signal for it. An enemy that only leaves with its
## room (the room was unloaded or rebuilt) has not died, and nothing is called.

var who: Node
var then := Callable()
var _died := false

func _ready() -> void:
	if who != null and is_instance_valid(who):
		who.tree_exiting.connect(_leaving)

func _leaving() -> void:
	_died = is_instance_valid(who) and who.dead

func _physics_process(_delta: float) -> void:
	var here: bool = who != null and is_instance_valid(who)
	if here and not who.dead:
		return
	set_physics_process(false)
	if (here or _died) and then.is_valid():
		then.call()
	queue_free()
