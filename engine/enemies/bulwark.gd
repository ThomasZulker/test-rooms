extends Enemy
## Bulwark turret: armored emplacement. Its head tracks the hunter and fires a
## slow bolt every 2.2 s; the eye swells and brightens for half a second
## before each one (the tell). The shell shrugs off beams and bombs: only
## missiles damage it (the scan says so).

const RANGE := 25.0
const FIRE_EVERY := 2.2
const CHARGE_TIME := 0.5      # the tell
const FIRST_SHOT := 1.0       # seconds after waking before the first bolt
const SHOT_SPEED := 12.0
const SHOT_DMG := 8
const AI := {
	"watch": [["charge", ["timer", FIRE_EVERY - CHARGE_TIME], ["see", RANGE]]],
	"charge": [["watch", ["!see", RANGE]], ["fire", ["timer", CHARGE_TIME]]],
	"fire": [["watch", ["timer", 0.0]]],
}
const VULN := {"pulse": 0.0, "arc": 0.0, "frost": 0.0, "ember": 0.0, "missile": 1.0, "bomb": 0.0, "charged": 1.0, "other": 0.0}

var _head: Node3D
var _eye: Node3D
var _shell: MeshInstance3D
var _first := true

func _init() -> void:
	kind = "bulwark"
	max_hp = 6                # missiles do 3: two missiles
	vuln = VULN
	freeze_time = 0.0
	solid = true
	sense_range = RANGE
	eye_h = 1.1               # lock-on and scan aim at the head, not the base
	die_size = 3.0
	scan_name = "BULWARK TURRET"
	scan_text = "Automated emplacement. Its armored shell deflects beam fire completely. Weak point: the shell cracks under concussive force. Two missile impacts will destroy it. Fires slow energy bolts that can be dodged."
	ai(AI, "watch")

func _look() -> void:
	add_box(Vector3(1.4, 1.6, 1.4), Vector3(0, 0.8, 0))
	part(EnemyLook.mesh("bulwark_base", _base), EnemyLook.mat("bulwark_base", Color(0.3, 0.32, 0.36), 0.3, 0.7), Vector3.ZERO, null, false)
	_head = joint("Head", Vector3(0, 1.1, 0))
	_shell = part(EnemyLook.mesh("bulwark_shell", _shell_mesh), EnemyLook.mat("bulwark_shell", Color(0.55, 0.5, 0.42), 0.3, 0.45), Vector3.ZERO, _head)
	_eye = joint("Eye", Vector3(0, 0, -0.55), _head)
	part(EnemyLook.mesh("bulwark_eye", _eye_mesh), own_glow(Color(0.7, 0.15, 0.1), Color(1.0, 0.75, 0.5)), Vector3.ZERO, _eye, false)

func _bind() -> void:
	_head = bone("Head")
	_eye = bone("Eye")

static func _base(st: SurfaceTool) -> void:
	var up := Basis(Vector3.RIGHT, -PI / 2.0)      # lathe axis -> Y
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0, 0), Vector2(0.95, 0), Vector2(0.95, 0.15), Vector2(0.62, 0.6), Vector2(0.4, 0.62), Vector2(0.34, 0.85), Vector2(0, 0.85)], 8)

static func _shell_mesh(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.6, 0.45, 0.6), 8, 4)
	EnemyLook.box(st, Vector3(0, 0.22, -0.38), Vector3(0.7, 0.14, 0.45))                    # brow plate
	EnemyLook.tube(st, Vector3(0, -0.12, -0.3), Vector3(0, -0.12, -0.95), 0.12, 0.09, 6)   # barrel

static func _eye_mesh(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.17, 0.17, 0.12), 6, 3)

func tick(delta: float) -> void:
	if seen and _head:
		_head.rotation.y = lerp_angle(_head.rotation.y, atan2(-to_pl.x, -to_pl.z) - rotation.y, 1.0 - exp(-5.0 * delta))

func st_watch_enter() -> void:
	_glow(0.0)
	if _first:
		_first = false
		state_t = FIRE_EVERY - FIRST_SHOT

func st_charge(_delta: float) -> void:
	_glow(state_t / CHARGE_TIME)

## The bolt leaves along the line to where the hunter is now: no lead, so a
## strafing hunter is missed.
func st_fire_enter() -> void:
	var from := aim_pos()
	var dir := (pl.body_center() - from).normalized()
	shoot(from + dir * 0.8, dir, SHOT_SPEED, SHOT_DMG)
	_glow(0.0)

func _glow(k: float) -> void:
	tell(k)
	if _eye:
		_eye.scale = Vector3.ONE * (1.0 + 0.6 * k)

## Half its hit points gone: the shell shows it.
func _hurt(_dmg: int, _kind: String) -> void:
	if hp * 2 <= max_hp and _shell:
		set_part_mat(_shell, EnemyLook.mat("bulwark_cracked", Color(0.75, 0.4, 0.3), 0.3, 0.5))
