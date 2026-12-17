extends Enemy
## Iconoclast warden: foot soldier in crude counterfeit armour. Stands guard
## until it sees the hunter, then keeps its distance and fires its bolt-caster
## in bursts of three; the muzzle glows for half a second before each burst
## (the tell). It sidesteps while the hunter is locked on to it, backs off if
## they close in, and shoves them away if they get adjacent (it draws its arm
## back first). A charged shot or a missile makes it reel.

const SEE_RANGE := 20.0
const SEE_CONE := 140.0
const FIRE_RANGE := 22.0
const WALK_SPEED := 3.0
const BACK_SPEED := 3.2
const STRAFE_SPEED := 3.5
const STRAFE_FLIP := 1.4      # seconds a sidestep lasts before it turns back
const NEAR := 5.0             # hunter closer than this: it backs off
const FAR := 13.0             # farther than this: it advances
const ALERT_TIME := 0.4
const BURST_EVERY := 1.6      # seconds of manoeuvring between bursts
const AIM_TIME := 0.5         # the tell before a burst
const BURST := 3
const BURST_GAP := 0.16
const BOLT_SPEED := 20.0
const BOLT_DMG := 8
const SHOVE_RANGE := 2.2
const SHOVE_TELL := 0.4       # the tell before a shove
const SHOVE_REACH := 2.6
const SHOVE_DMG := 10
const SHOVE_PUSH := 1.6
const MAX_FIRING := 2         # wardens of one room that may aim or fire at once
const AI := {
	"guard": [["alert", ["see", SEE_RANGE]], ["alert", ["hit"]]],
	"alert": [["fight", ["timer", ALERT_TIME]]],
	"fight": [
		["wind", ["in_range", SHOVE_RANGE], ["timer", 0.3]],
		["aim", ["timer", BURST_EVERY], ["see", FIRE_RANGE], ["slot", MAX_FIRING]],
		["guard", ["lost_sight", 5.0]],
	],
	"aim": [["burst", ["timer", AIM_TIME]]],
	"burst": [["fight", ["done"]]],
	"wind": [["shove", ["timer", SHOVE_TELL]]],
	"shove": [["fight", ["timer", 0.5]]],
}
const VULN := {"pulse": 1.0, "arc": 2.0, "frost": 1.0, "ember": 1.0, "missile": 1.0, "bomb": 1.0, "charged": 1.0}
const STAGGER := {"charged": 0.7, "missile": 0.9}

var _arm: Node3D
var _side := 1.0
var _side_t := 0.0
var _fired := 0
var _t := 0.0

func _init() -> void:
	kind = "warden"
	max_hp = 10
	vuln = VULN
	stagger = STAGGER
	after_stagger = &"fight"
	freeze_time = 1.5
	solid = true
	drop_chance = 0.9
	sense_range = FIRE_RANGE
	sense_cone = SEE_CONE
	gravity = 35.0
	eye_h = 1.3
	slot_name = "warden_fire"
	scan_name = "ICONOCLAST WARDEN"
	scan_text = "Foot soldier of the Iconoclast order, in armour hammered out as a rough copy of the hunter's own. The muzzle of its bolt-caster glows before each burst of three, it sidesteps when it is being tracked, and it shoves anything that gets within arm's reach. The counterfeit plating does not ground a current: Arc Beam hits do double damage, and a charged shot makes it reel."
	ai(AI, "guard")

func _look() -> void:
	add_capsule(0.45, 1.9, Vector3(0, 0.95, 0))
	part(EnemyLook.mesh("warden_plate", _plate), EnemyLook.mat("warden_plate", Color(0.42, 0.36, 0.22), 0.25, 0.55))
	part(EnemyLook.mesh("warden_under", _under), EnemyLook.mat("warden_under", Color(0.13, 0.13, 0.15), 0.2, 0.7))
	part(EnemyLook.mesh("warden_visor", _visor), EnemyLook.glow("warden_visor", Color(0.7, 1.0, 0.3), 2.5), Vector3.ZERO, null, false)
	_arm = joint("ArmR", Vector3(0.42, 1.4, 0))
	part(EnemyLook.mesh("warden_caster", _caster), EnemyLook.mat("warden_plate", Color(0.42, 0.36, 0.22), 0.25, 0.55), Vector3.ZERO, _arm)
	var muzzle := joint("Muzzle", Vector3(0, -0.1, -0.72), _arm)
	part(EnemyLook.mesh("warden_muzzle", _muzzle), own_glow(Color(0.5, 0.25, 0.05), Color(1.0, 0.85, 0.45)), Vector3.ZERO, muzzle, false)

func _bind() -> void:
	_arm = bone("ArmR")

static func _plate(st: SurfaceTool) -> void:
	EnemyLook.box(st, Vector3(0, 1.22, 0), Vector3(0.62, 0.56, 0.38))                        # chest
	EnemyLook.box(st, Vector3(0, 1.3, -0.2), Vector3(0.36, 0.3, 0.08), Vector3(-12, 0, 0))   # chest plate
	EnemyLook.box(st, Vector3(0, 0.84, 0), Vector3(0.5, 0.22, 0.32))                         # hips
	EnemyLook.ball(st, Vector3(0, 1.72, 0), Vector3(0.2, 0.23, 0.22), 8, 4, Basis(Vector3.RIGHT, -PI / 2.0))   # helmet
	for sx: float in [-1.0, 1.0]:
		EnemyLook.ball(st, Vector3(sx * 0.44, 1.5, 0), Vector3(0.25, 0.22, 0.25), 6, 3, Basis(Vector3.RIGHT, -PI / 2.0))   # shoulder
		EnemyLook.box(st, Vector3(sx * 0.17, 0.56, 0), Vector3(0.21, 0.4, 0.25))            # thigh
		EnemyLook.box(st, Vector3(sx * 0.17, 0.2, 0.02), Vector3(0.19, 0.4, 0.23))          # shin
		EnemyLook.box(st, Vector3(sx * 0.17, 0.04, -0.1), Vector3(0.2, 0.08, 0.2))          # toe
	EnemyLook.tube(st, Vector3(-0.44, 1.42, 0), Vector3(-0.5, 0.95, -0.08), 0.1, 0.08, 5)   # left arm
	EnemyLook.box(st, Vector3(-0.5, 0.86, -0.1), Vector3(0.14, 0.16, 0.14))                 # left fist

static func _under(st: SurfaceTool) -> void:
	EnemyLook.tube(st, Vector3(0, 0.9, 0), Vector3(0, 1.0, 0), 0.2, 0.22, 6)                # waist
	EnemyLook.tube(st, Vector3(0, 1.48, 0), Vector3(0, 1.58, 0), 0.1, 0.1, 6)               # neck
	EnemyLook.box(st, Vector3(0, 1.73, -0.17), Vector3(0.3, 0.1, 0.1))                      # visor recess

static func _visor(st: SurfaceTool) -> void:
	EnemyLook.box(st, Vector3(0, 1.73, -0.215), Vector3(0.24, 0.045, 0.03))

## The right arm, from the shoulder pivot: upper arm, then the bolt-caster pointing forward.
static func _caster(st: SurfaceTool) -> void:
	EnemyLook.tube(st, Vector3.ZERO, Vector3(0.02, -0.12, -0.2), 0.1, 0.09, 5)
	EnemyLook.tube(st, Vector3(0.02, -0.1, -0.15), Vector3(0, -0.1, -0.7), 0.13, 0.1, 6)
	EnemyLook.box(st, Vector3(0, 0.02, -0.4), Vector3(0.06, 0.1, 0.3))                      # sight rail

static func _muzzle(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.09, 0.09, 0.06), 6, 3)

# ---------------------------------------------------------------- states
## At its post (walks back to it if it was drawn away), looking slowly left and right.
func st_guard_enter() -> void:
	tell(0.0)
	_pose(0.0)

func st_guard(delta: float) -> void:
	_t += delta
	var back := home - global_position
	back.y = 0.0
	if back.length_squared() > 0.6:
		back = back.normalized() * WALK_SPEED
		walk(back, delta)
		face(back, 6.0, delta)
	else:
		walk(Vector3.ZERO, delta)
		model.rotation.y += cos(_t * 0.7) * 0.5 * delta

func st_alert(delta: float) -> void:
	walk(Vector3.ZERO, delta)
	face(to_pl, 10.0, delta)

func st_fight_enter() -> void:
	free_slot()
	tell(0.0)
	_pose(0.0)

## Keeps the hunter at medium range; sidesteps while they hold a lock on it.
func st_fight(delta: float) -> void:
	face(to_pl, 8.0, delta)
	var toward := Vector3(to_pl.x, 0, to_pl.z).normalized()
	var want := Vector3.ZERO
	if pl_dist < NEAR:
		want = -toward * BACK_SPEED
	elif pl_dist > FAR:
		want = toward * WALK_SPEED
	if pl.lock_target == self:
		_side_t += delta
		want += toward.cross(Vector3.UP) * (_side * STRAFE_SPEED)
	walk(want, delta)
	if blocked or _side_t > STRAFE_FLIP:
		_side = -_side
		_side_t = 0.0

func st_aim_enter() -> void:
	take_slot()

## The tell: it plants its feet, levels the caster, and the muzzle brightens.
func st_aim(delta: float) -> void:
	walk(Vector3.ZERO, delta)
	face(to_pl, 10.0, delta)
	tell(state_t / AIM_TIME)

func st_burst_enter() -> void:
	_fired = 0

## Three bolts, each along the line to where the hunter is at that moment (no lead).
func st_burst(delta: float) -> void:
	walk(Vector3.ZERO, delta)
	face(to_pl, 6.0, delta)
	if _fired < BURST and state_t >= _fired * BURST_GAP:
		_fired += 1
		var from := global_position + Vector3(0, 1.3, 0) + facing() * 0.8
		shoot(from, pl.body_center() - from, BOLT_SPEED, BOLT_DMG, Color(1.0, 0.6, 0.2))
	done = _fired >= BURST and state_t >= BURST * BURST_GAP

## The tell before a shove: the caster arm is drawn back and up, glowing.
func st_wind(delta: float) -> void:
	walk(Vector3.ZERO, delta)
	face(to_pl, 10.0, delta)
	var k := state_t / SHOVE_TELL
	tell(k)
	_pose(k)

## One swing: hurts and throws the hunter back if they are still in front and in reach.
func st_shove_enter() -> void:
	_pose(-0.3)
	if pl_dist <= SHOVE_REACH and facing().angle_to(Vector3(to_pl.x, 0, to_pl.z)) < deg_to_rad(60.0):
		pl.hurt(SHOVE_DMG, global_position, SHOVE_PUSH)

func st_shove(delta: float) -> void:
	walk(Vector3.ZERO, delta)

## Arm pose: 0 level, 1 drawn back for a shove, below 0 swung through.
func _pose(k: float) -> void:
	if _arm:
		_arm.rotation.x = 1.5 * k
