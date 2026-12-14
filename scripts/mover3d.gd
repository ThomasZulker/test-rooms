extends AnimatableBody3D
## Moving platform: glides between a and b and back, easing at each end.
## The player rides it (CharacterBody3D picks up platform motion).

var a := Vector3.ZERO
var b := Vector3.ZERO
var period := 5.0
var t := 0.0
var powered := true
var lit: StandardMaterial3D   # its material: glows while powered
var scannable := true    # off: no scan marker, cannot be scanned
var scan_name := "LIFT PLATFORM"
var scan_text := ""

func set_powered(on: bool) -> void:
	powered = on
	if lit:
		lit.emission_enabled = on
	scan_text = "Magnetic transit platform. Status: online." if on else "Magnetic transit platform. Status: offline, no power. A relay nearby may restore it."

func is_lockable() -> bool:
	return true

func _ready() -> void:
	sync_to_physics = true
	if scannable:
		add_to_group("scannable")
	position = a
	set_powered(powered)

func _physics_process(delta: float) -> void:
	if not powered:
		return
	t += delta
	position = a.lerp(b, 0.5 - 0.5 * cos(t * TAU / period))
