extends Enemy
## Scuttler: ground scavenger. Walks a short beat; when it sees the hunter on
## its own level it stops, rears up with its eye strip brightening (the tell),
## then charges. A charge that connects ends: it has to rear again before the
## next. It never walks off a ledge.

const PATROL_SPEED := 2.5
const CHARGE_SPEED := 4.5
const SEE_RANGE := 10.0
const LEVEL := 2.0            # only reacts to a hunter within this height of its feet
const REAR_TIME := 0.45       # the tell
const REAR_ANGLE := 0.45      # radians the front lifts at the end of the tell
const HIND_FOOT := Vector2(0.4, 0.52)   # hind feet: metres below the origin, metres behind it
const AI := {
	"patrol": [["rear", ["timer", 0.6], ["see", SEE_RANGE], ["level", LEVEL]]],
	"rear": [["charge", ["timer", REAR_TIME]]],
	"charge": [
		["patrol", ["touched"]],
		["patrol", ["out_of_range", SEE_RANGE + 2.0]],
		["patrol", ["!level", LEVEL], ["timer", 1.0]],
	],
}
const VULN := {"pulse": 1.0, "arc": 1.0, "frost": 1.0, "ember": 1.0, "missile": 5.0, "bomb": 1.0, "charged": 1.0}

var patrol_dir := Vector3(1, 0, 0)   # walks home +/- patrol_dir * patrol_dist
var patrol_dist := 4.0
var heading := 1.0

func _init() -> void:
	kind = "scuttler"
	max_hp = 5
	vuln = VULN
	contact_dmg = 10
	contact_r = 0.75
	gravity = 35.0
	foot_h = 0.4
	sense_range = SEE_RANGE
	die_color = Color(1.0, 0.6, 0.2)
	scan_name = "SCUTTLER"
	scan_text = "Ground-dwelling scavenger. It patrols a short beat and charges anything that enters its territory, but will not leave solid ground to give chase. Soft carapace: five beam hits, or a single missile."
	ai(AI, "patrol")

func _look() -> void:
	add_box(Vector3(1.2, 0.8, 1.2))
	part(EnemyLook.mesh("scuttler_shell", _shell), EnemyLook.mat("scuttler_shell", Color(0.45, 0.36, 0.3)))
	part(EnemyLook.mesh("scuttler_legs", _legs), EnemyLook.mat("scuttler_legs", Color(0.25, 0.22, 0.2)))
	part(EnemyLook.mesh("scuttler_eye", _eye), own_glow(Color(0.75, 0.55, 0.1), Color(1.0, 0.95, 0.6)), Vector3.ZERO, null, false)

static func _shell(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3(0, 0.05, 0), Vector3(0.55, 0.35, 0.65), 8, 4)
	EnemyLook.box(st, Vector3(0, 0.3, 0.15), Vector3(0.5, 0.12, 0.7))                       # back ridge
	for sx: float in [-1.0, 1.0]:
		EnemyLook.box(st, Vector3(sx * 0.2, -0.05, -0.68), Vector3(0.1, 0.1, 0.3), Vector3(0, sx * -18.0, 0))   # jaws

static func _legs(st: SurfaceTool) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-0.4, 0.0, 0.4]:
			EnemyLook.tube(st, Vector3(sx * 0.4, -0.05, sz), Vector3(sx * 0.78, -0.02, sz * 1.25), 0.07, 0.05, 4)
			EnemyLook.tube(st, Vector3(sx * 0.78, -0.02, sz * 1.25), Vector3(sx * 0.85, -0.4, sz * 1.3), 0.05, 0.03, 4)

static func _eye(st: SurfaceTool) -> void:
	EnemyLook.box(st, Vector3(0, 0.15, -0.6), Vector3(0.6, 0.12, 0.1))

func st_patrol_enter() -> void:
	tell(0.0)

func st_patrol(delta: float) -> void:
	var along := (global_position - home).dot(patrol_dir)
	if along > patrol_dist:
		heading = -1.0
	elif along < -patrol_dist:
		heading = 1.0
	var want := patrol_dir * heading * PATROL_SPEED
	walk(want, delta)
	if blocked:
		heading = -heading
	_pose(want, 0.0, delta)

## The tell: it stops, rears up to face the hunter and its eye strip brightens.
func st_rear(delta: float) -> void:
	var k := state_t / REAR_TIME
	tell(k)
	walk(Vector3.ZERO, delta)
	_pose(to_pl, REAR_ANGLE * sin(k * PI * 0.5), delta)

func st_charge_enter() -> void:
	contact_on = true

func st_charge(delta: float) -> void:
	var want := Vector3(to_pl.x, 0, to_pl.z).normalized() * CHARGE_SPEED
	walk(want, delta)
	_pose(want, 0.0, delta)

func st_charge_exit() -> void:
	contact_on = false

## Rearing turns the model about its hind feet (0.52 m behind the origin,
## 0.4 m below it), so they stay on the floor instead of sinking into it.
func _pose(dir: Vector3, rear: float, delta: float) -> void:
	face(dir, 10.0, delta)
	var a := move_toward(model.rotation.x, rear, delta * 3.0)
	model.rotation.x = a
	model.position.y = HIND_FOOT.y * sin(a) - HIND_FOOT.x * (1.0 - cos(a)) if a != 0.0 else 0.0
