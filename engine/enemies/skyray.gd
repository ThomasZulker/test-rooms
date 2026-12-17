extends Enemy
## Skyray: flying kamikaze. Hovers near its roost; when it sees the hunter its
## sac and wings glow up and the wings sweep back (a smooth tell, no jitter),
## then it dives in a straight line at where the hunter was and bursts on
## impact: on the hunter, or on whatever it hits if they sidestep. It never
## returns to the roost [Tom].

const SEE_RANGE := 16.0
const REST := 1.5             # seconds at the roost before it may attack
const WINDUP := 0.7           # the tell
const DIVE_SPEED := 15.0
const BLAST_R := 2.2          # the burst hurts the hunter within this distance
const BLAST_DMG := 15
const AI := {
	"roost": [["windup", ["timer", REST], ["see", SEE_RANGE]]],
	"windup": [["dive", ["timer", WINDUP]]],
	"dive": [],
}
const VULN := {"pulse": 1.0, "arc": 1.0, "frost": 1.0, "ember": 1.0, "missile": 1.0, "bomb": 1.0, "charged": 1.0}

var t := 0.0
var dive_to := Vector3.ZERO
var _wings: Array[Node3D] = []

func _init() -> void:
	kind = "skyray"
	max_hp = 2
	vuln = VULN
	sense_range = SEE_RANGE
	die_color = Color(0.5, 0.8, 1.0)
	scan_name = "SKYRAY"
	scan_text = "Volatile airborne organism. Its body sac glows brightly and its wings fold back a moment before it dives at prey and ruptures explosively on impact. It cannot turn once committed: sidestep when it glows. Fragile: two beam hits."
	ai(AI, "roost")

func _look() -> void:
	add_sphere(0.6)
	part(EnemyLook.mesh("skyray_body", _body), EnemyLook.mat("skyray_body", Color(0.3, 0.35, 0.42)))
	var glow := own_glow(Color(0.16, 0.36, 0.5), Color(0.75, 1.0, 1.0))
	part(EnemyLook.mesh("skyray_sac", _sac), glow, Vector3.ZERO, null, false)
	for side: float in [-1.0, 1.0]:
		var w := joint("WingL" if side < 0.0 else "WingR", Vector3(side * 0.9, 0.05, 0.1))
		part(EnemyLook.mesh("skyray_wing_l" if side < 0.0 else "skyray_wing_r", _wing.bind(side)), glow, Vector3.ZERO, w, false)

func _bind() -> void:
	_wings = [bone("WingL"), bone("WingR")]

static func _body(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.35, 0.22, 0.65), 8, 4)
	EnemyLook.tube(st, Vector3(0, 0.02, 0.55), Vector3(0, 0.1, 1.15), 0.08, 0.01, 4)       # tail spine
	EnemyLook.box(st, Vector3(0, 0.2, 0.1), Vector3(0.06, 0.14, 0.6))                        # back keel

static func _sac(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3(0, -0.14, 0.05), Vector3(0.24, 0.17, 0.36), 6, 3)

## A swept wing plate, 1.4 m span, origin at its middle; side -1 = left.
static func _wing(st: SurfaceTool, side: float) -> void:
	EnemyLook.plate(st, Vector3.ZERO, PackedVector2Array([
		Vector2(-0.7 * side, 0.4), Vector2(0.1 * side, 0.3), Vector2(0.7 * side, -0.25),
		Vector2(0.55 * side, -0.4), Vector2(-0.7 * side, -0.35)]), 0.06)

## The lazy figure it flies at the roost.
func st_roost(delta: float) -> void:
	t += delta
	global_position = home + Vector3(sin(t * 0.9) * 1.2, sin(t * 1.7) * 0.3, cos(t * 0.7) * 1.2)
	face(to_pl, 4.0, delta)

## The tell: glow ramps up, wings sweep back, it holds still and turns to the hunter.
func st_windup(delta: float) -> void:
	var k := state_t / WINDUP
	tell(k)
	_sweep(k)
	face(to_pl, 8.0, delta)

## Commits to where the hunter is now, a little past it so it sweeps through.
## One ray finds what it will hit on that line; no steering after this.
func st_dive_enter() -> void:
	tell(1.0)
	_sweep(1.0)
	var aim := pl.body_center()
	var dir := (aim - global_position).normalized()
	dive_to = aim + dir * 2.0
	_skip.append(pl.get_rid())      # the wall behind the hunter, not the hunter
	var r := ray(global_position, dive_to + dir * 0.6)
	_skip.pop_back()
	if not r.is_empty():
		dive_to = r.position - dir * 0.3

func st_dive(delta: float) -> void:
	global_position = global_position.move_toward(dive_to, DIVE_SPEED * delta)
	face(dive_to - global_position, 14.0, delta)
	if Util.touching(pl, global_position, 0.6) or global_position.distance_squared_to(dive_to) < 0.01:
		explode()

func _sweep(k: float) -> void:
	for i in _wings.size():
		var w := _wings[i]
		if w == null:
			continue
		var side := -1.0 if i == 0 else 1.0
		w.position.x = side * lerpf(0.9, 0.6, k)
		w.position.z = lerpf(0.1, 0.45, k)
		w.rotation.y = -side * lerpf(0.0, 0.6, k)

## Ruptures: a burst that hurts the hunter if close, then it is gone (no orb).
func explode() -> void:
	if dead:
		return
	if pl and pl.body_center().distance_to(global_position) < BLAST_R:
		pl.hurt(BLAST_DMG, global_position)
	die_color = Color(0.6, 0.9, 1.0)
	die_size = 3.0
	die(false)
