extends Area3D
## Walk through it and this becomes the place you are put back if you fall or
## your energy runs out. at = where to stand (world); size = trigger box.
var size := Vector3(4, 4, 4)
var at := Vector3.ZERO
var yaw := 0.0
var on_enter := Callable()
var once := false
var _done := false

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	body_entered.connect(_in)

func _in(b: Node) -> void:
	if not b.is_in_group("player") or (once and _done):
		return
	_done = true
	if at != Vector3.ZERO:
		b.spawn = at
		var gm := Game.inst
		if gm:               # also where the engine puts you back after a fall or a death
			gm.check = {"room": gm.world.current, "pos": at, "yaw": b.yaw}
	if on_enter.is_valid():
		on_enter.call()
