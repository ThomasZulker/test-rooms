extends Area3D
## Superheated air. Without the Varia suit it burns energy steadily; with it
## the HUD notes that the suit is protecting you. Embers drift up through it.

var size := Vector3(6, 3, 20)
var dps := 8.0
var _acc := 0.0
var _player: Node = null
var _told := false

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	body_entered.connect(func(b): if b.has_method("has_power"): _player = b)
	body_exited.connect(func(b): if b == _player: _player = null)
	var pts := PackedVector3Array()
	for i in 10:
		pts.append(Vector3((randf() - 0.5) * size.x, -size.y / 2.0, (randf() - 0.5) * size.z))
	BeamFX.emitter(self, Vector3.ZERO, pts, "spark", 40, 1.6, Vector3(0, 1.4, 0), Vector2(0.03, 0.06),
		PackedColorArray([Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.5, 0.15, 1.0), Color(0.8, 0.2, 0.05, 0.0)]))

func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if _player.has_power("varia"):
		if not _told and _player.hud:
			_player.hud.message("SUPERHEATED AREA: VARIA SUIT PROTECTING")
			_told = true
		return
	_acc += dps * delta
	if _acc >= 1.0:
		var n := int(_acc)
		_acc -= n
		_player.energy = maxi(_player.energy - n, 1)
		if _player.hud and not _told:
			_player.hud.message("WARNING: SUPERHEATED AREA")
			_told = true
