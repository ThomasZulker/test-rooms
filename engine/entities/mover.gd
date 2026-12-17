extends AnimatableBody3D
## Moving platform: glides between a and b and back, easing at each end. The
## player rides it (a CharacterBody3D picks up the platform's motion).
##   power   a State key ("room:name"). Until a panel sets it the platform is
##           dark and still. "" = always running.

const Kit := preload("res://engine/entities/kit.gd")

var a := Vector3.ZERO
var b := Vector3.ZERO
var size := Vector3(3, 0.5, 3)
var period := 5.0
var power := ""
var powered := true
var t := 0.0
var scannable := true
var scan_name := "LIFT PLATFORM"
var scan_text := ""
var _mi: MeshInstance3D

static var _mats := {}     # "lit" glows, "dark" does not

static func mats() -> Dictionary:
	if _mats.is_empty():
		# Same shader for both (emission on, at 0 when dark): no compile when the power comes on.
		for k: String in ["lit", "dark"]:
			var m := Util.mat(Color(0.55, 0.42, 0.32), 0.0)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.2)
			m.emission_energy_multiplier = 0.5 if k == "lit" else 0.0
			_mats[k] = m
	return _mats

func _ready() -> void:
	sync_to_physics = true
	add_to_group("powered")
	if scannable:
		add_to_group("scannable")
	if a == Vector3.ZERO and b == Vector3.ZERO:
		a = position           # placed with pos only: it stays there
		b = position
	position = a
	period = maxf(period, 0.1)
	_mi = Kit.box(self, Vector3.ZERO, size, mats().lit, true)
	set_powered(power == "" or State.is_taken(power))

func set_powered(on: bool) -> void:
	powered = on
	if _mi:
		_mi.material_override = mats().lit if on else mats().dark
	scan_text = "Magnetic transit platform. Status: online." if on else "Magnetic transit platform. Status: offline, no power. A relay nearby may restore it."

func is_lockable() -> bool:
	return scannable

func _physics_process(delta: float) -> void:
	if not powered:
		return
	t += delta
	position = a.lerp(b, 0.5 - 0.5 * cos(t * TAU / period))
