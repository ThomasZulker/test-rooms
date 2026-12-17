extends Enemy
## Picket drone: a slow target that circles a fixed post. It does not chase or
## shoot. When the hunter comes close its ring spins up and brightens (the
## tell), and from then on touching it hurts. Three beam hits destroy it.

const ARM_RANGE := 3.5        # hunter this close: the ring starts to spin up
const ARM_TIME := 0.4         # the tell, before contact can hurt
const CALM_RANGE := 5.0       # hunter this far again: it calms down
const AI := {
	"orbit": [["arm", ["in_range", ARM_RANGE]]],
	"arm": [["live", ["timer", ARM_TIME]]],
	"live": [["orbit", ["out_of_range", CALM_RANGE], ["timer", 0.5]]],
}
const VULN := {"pulse": 1.0, "arc": 1.0, "frost": 1.0, "ember": 1.0, "missile": 1.0, "bomb": 1.0, "charged": 1.0}

var center := Vector3.INF     # middle of its circle (default: where it was placed)
var radius := 0.0             # circle radius, metres (0: it hovers on the spot)
var speed := 0.0              # radians per second round the circle
var bob := 0.4                # metres it rises and sinks
var phase := 0.0              # where on the circle it starts, radians

var t := 0.0
var _spin := 0.0
var _heat := 0.0
var _ring: Node3D

func _init() -> void:
	kind = "drone"
	max_hp = 3
	vuln = VULN
	contact_dmg = 10
	contact_r = 0.7
	scan_name = "PICKET DRONE"
	scan_text = "Autonomous security unit. It circles a fixed post and rams anything that comes close. Thin armor plating: any beam damages it. Three solid hits will disable it."
	ai(AI, "orbit")

func _look() -> void:
	if not center.is_finite():
		center = position
	t = phase
	add_sphere(0.7)
	part(EnemyLook.mesh("drone_shell", _shell), EnemyLook.mat("drone_shell", Color(0.35, 0.33, 0.38), 0.3, 0.45))
	part(EnemyLook.mesh("drone_eye", _eye), EnemyLook.glow("drone_eye", Color(1.0, 0.25, 0.15), 3.0), Vector3.ZERO, null, false)
	# The ring is not under the model: it tumbles on its own while the body watches the hunter.
	_ring = Node3D.new()
	_ring.name = "Ring"
	add_child(_ring)
	part(EnemyLook.mesh("drone_ring", _ring_mesh), own_glow(Color(0.8, 0.3, 0.06), Color(1.0, 0.85, 0.5)), Vector3.ZERO, _ring, false)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.35, 0.15)
	l.light_energy = 0.8
	l.omni_range = 4.0
	l.shadow_enabled = false
	add_child(l)
	global_position = _orbit_pos()

## The generated ring is not under `look`, so an art model has to put it away
## itself; if the model has a Node3D called "Ring", that is tumbled instead.
func _bind() -> void:
	if art:
		_ring.visible = false
		var r := art.find_child("Ring", true, false) as Node3D
		if r:
			_ring = r

static func _shell(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.55, 0.55, 0.55), 8, 5)
	EnemyLook.box(st, Vector3(0, 0.5, 0.1), Vector3(0.12, 0.3, 0.5))       # fins, top and bottom
	EnemyLook.box(st, Vector3(0, -0.5, 0.1), Vector3(0.12, 0.25, 0.4))

static func _eye(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3(0, 0, -0.45), Vector3(0.22, 0.22, 0.22), 6, 3)

static func _ring_mesh(st: SurfaceTool) -> void:
	EnemyLook.ring(st, Vector3.ZERO, 0.82, 0.075, 14)

func _orbit_pos() -> Vector3:
	return center + Vector3(cos(t * speed) * radius, sin(t * 1.7) * bob, sin(t * speed) * radius)

func tick(delta: float) -> void:
	t += delta
	global_position = _orbit_pos()
	face(to_pl, 12.0, delta)
	_spin += delta * (1.0 + 3.0 * _heat)
	_ring.rotation = Vector3(_spin * 2.0, 0.0, _spin * 1.3)

func st_orbit(delta: float) -> void:
	_set_heat(move_toward(_heat, 0.0, delta * 2.5))

func st_arm(_delta: float) -> void:
	_set_heat(maxf(_heat, state_t / ARM_TIME))

func st_live_enter() -> void:
	contact_on = true
	_set_heat(1.0)

func st_live_exit() -> void:
	contact_on = false

func _set_heat(k: float) -> void:
	if k != _heat:
		_heat = k
		tell(k)
