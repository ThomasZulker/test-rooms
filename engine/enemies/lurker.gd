extends Enemy
## Pitmaw (type "lurker"): an ambusher rooted in the floor, or the ceiling
## with `ceiling = true`. It waits sealed under an armoured cap that nothing
## hurts. When the hunter passes it rises on its stalk, coils back with its
## throat glowing (the tell), and strikes in a straight line at where the
## hunter was. After a strike it hangs stretched out for a moment, then draws
## back and coils again; left alone it seals itself in again.
## The node is the head; the stalk is drawn from it back to `home`.

const WAKE_RANGE := 4.5       # hunter this close (along the ground): it comes out
const KEEP_RANGE := 6.5       # it keeps striking while the hunter is within this
const RISE := 1.3             # metres the head stands out of the surface
const SUNK := 0.25            # metres the head sits inside the surface while hidden
const CAP_SHOWS := 0.2        # metres of the cap that stand out of the surface then (the cap is 0.45 tall)
const EMERGE_TIME := 0.5
const COIL_TIME := 0.45       # the tell
const LUNGE_SPEED := 16.0
const REACH := 4.5            # longest strike from a floor
const CEIL_REACH := 7.0       # ...and from a ceiling
const HANG_TIME := 0.4        # stretched out after a strike
const RETRACT_SPEED := 6.0
const BORED := 3.0            # seconds with nobody near before it seals itself in
const BURROW_TIME := 0.6
const AI := {
	"hidden": [["emerge", ["timer", 1.0], ["near", WAKE_RANGE]]],
	"emerge": [["coil", ["timer", EMERGE_TIME]]],
	"poised": [["coil", ["timer", 0.5], ["near", KEEP_RANGE]], ["burrow", ["timer", BORED]]],
	"coil": [["lunge", ["timer", COIL_TIME]]],
	"lunge": [["recover", ["touched"]], ["recover", ["done"]]],
	"recover": [["poised", ["done"]]],
	"burrow": [["hidden", ["timer", BURROW_TIME]]],
}
const VULN := {"pulse": 1.0, "arc": 1.0, "frost": 1.0, "ember": 2.0, "missile": 1.0, "bomb": 2.0, "charged": 1.0}
const STAGGER := {"charged": 0.5, "missile": 0.6}

var ceiling := false          # rooted in the ceiling: it hangs down and strikes downward
var reach := 0.0              # longest strike, metres (0: REACH, or CEIL_REACH from a ceiling)

var exposed := false          # out of its cap: can be hurt and locked on to
var _up := Vector3.UP         # out of the surface, into the room
var _rest := Vector3.ZERO     # where the raised head holds
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _head: Node3D
var _stalk: Node3D

func _init() -> void:
	kind = "lurker"
	max_hp = 6
	vuln = VULN
	stagger = STAGGER
	after_stagger = &"recover"
	freeze_time = 2.0
	contact_dmg = 14
	contact_r = 0.55
	die_color = Color(1.0, 0.4, 0.3)
	scan_name = "PITMAW"
	scan_text = "Ambush predator. It seals itself into rock under an armoured cap and waits for footsteps; while the cap is shut no weapon harms it. Its throat glows as it coils to strike, and after a miss it hangs stretched out for a moment. The neck behind the jaws is soft: Ember Beam hits and bomb blasts do double damage."
	ai(AI, "hidden")

func _look() -> void:
	_up = Vector3.DOWN if ceiling else Vector3.UP
	if reach <= 0.0:
		reach = CEIL_REACH if ceiling else REACH
	_rest = home + _up * RISE
	position = home - _up * SUNK
	add_sphere(0.45)
	_head = joint("Head")
	part(EnemyLook.mesh("lurker_cap", _cap), EnemyLook.mat("lurker_cap", Color(0.2, 0.19, 0.18), 0.1, 0.9), Vector3.ZERO, _head)
	part(EnemyLook.mesh("lurker_jaw", _jaw), EnemyLook.mat("lurker_flesh", Color(0.5, 0.2, 0.25), 0.0, 0.6), Vector3.ZERO, _head)
	part(EnemyLook.mesh("lurker_throat", _throat), own_glow(Color(0.35, 0.08, 0.05), Color(1.0, 0.7, 0.3)), Vector3.ZERO, _head, false)
	_stalk = joint("Stalk")
	part(EnemyLook.mesh("lurker_stalk", _stalk_mesh), EnemyLook.mat("lurker_flesh", Color(0.5, 0.2, 0.25), 0.0, 0.6), Vector3.ZERO, _stalk)
	_stalk.visible = false
	_aim_head(Vector3.FORWARD)

func _bind() -> void:
	_head = bone("Head")
	_stalk = bone("Stalk")

static func _cap(st: SurfaceTool) -> void:
	var up := Basis(Vector3.RIGHT, -PI / 2.0)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0.52, 0.02), Vector2(0.5, 0.12), Vector2(0.36, 0.3), Vector2(0.14, 0.42), Vector2(0, 0.45)], 8)
	MeshGen.lathe(st, Transform3D(up, Vector3.ZERO), [Vector2(0, 0.02), Vector2(0.52, 0.02)], 8)

static func _jaw(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3(0, -0.12, -0.02), Vector3(0.36, 0.26, 0.42), 8, 4)
	for sx: float in [-1.0, 1.0]:
		EnemyLook.tube(st, Vector3(sx * 0.2, -0.16, -0.32), Vector3(sx * 0.1, -0.2, -0.62), 0.07, 0.01, 4)   # fangs

static func _throat(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3(0, -0.14, -0.36), Vector3(0.15, 0.12, 0.1), 6, 3)

## One metre of stalk along -Z; stretched each tick from the head back to the root.
static func _stalk_mesh(st: SurfaceTool) -> void:
	EnemyLook.tube(st, Vector3.ZERO, Vector3(0, 0, -1), 0.16, 0.24, 6)

# ---------------------------------------------------------------- rules
func is_lockable() -> bool:
	# Sealed in, only the Scan Visor picks it out.
	return not dead and (exposed or (pl != null and pl.visor == "scan"))

func _vulnerable() -> bool:
	return exposed

## Sealed in, the head sits SUNK below the surface: the scan marker (and the
## scan visor's line of sight) go to the part of the cap that shows above it.
func aim_pos() -> Vector3:
	return global_position if exposed else home + _up * CAP_SHOWS * 0.5

## The hunter is within `a` metres along the ground and inside its strike reach in height.
func t_near(a: float) -> bool:
	var d := pl.body_center() - home
	var h := d.dot(_up)
	return h > -1.0 and h < reach + 1.0 and (d - _up * h).length() <= a

# ---------------------------------------------------------------- states
func st_hidden_enter() -> void:
	exposed = false
	global_position = home - _up * SUNK
	tell(0.0)
	if _stalk:
		_stalk.visible = false

func st_emerge_enter() -> void:
	exposed = true
	if _stalk:
		_stalk.visible = true

func st_emerge(delta: float) -> void:
	var k := smoothstep(0.0, 1.0, state_t / EMERGE_TIME)
	global_position = (home - _up * SUNK).lerp(_rest, k)
	_watch(delta)

func st_poised(delta: float) -> void:
	global_position = global_position.move_toward(_rest, RETRACT_SPEED * delta)
	_watch(delta)

## The tell: the head draws back from the hunter and the throat brightens.
func st_coil(delta: float) -> void:
	var k := state_t / COIL_TIME
	tell(k)
	var away := -to_pl.normalized()
	global_position = global_position.move_toward(_rest + (away - _up * away.dot(_up)) * 0.4 * k, 3.0 * delta)
	_watch(delta)

## Commits to where the hunter is now, as far as the stalk reaches and no
## farther than the first wall on that line (one ray, here).
func st_lunge_enter() -> void:
	contact_on = true
	_from = global_position
	var dir := (pl.body_center() - _from).normalized()
	var length := minf(_from.distance_to(pl.body_center()) + 1.0, reach)
	_skip.append(pl.get_rid())
	var r := ray(_from, _from + dir * (length + 0.5))
	_skip.pop_back()
	if not r.is_empty():
		length = maxf(_from.distance_to(r.position) - 0.5, 0.0)
	_to = _from + dir * length
	_aim_head(dir)

func st_lunge(delta: float) -> void:
	global_position = global_position.move_toward(_to, LUNGE_SPEED * delta)
	_draw_stalk()
	done = global_position.distance_squared_to(_to) < 0.0001

func st_lunge_exit() -> void:
	contact_on = false

## Hangs where the strike ended, then draws back to where it stands.
func st_recover_enter() -> void:
	tell(0.0)

func st_recover(delta: float) -> void:
	if state_t > HANG_TIME:
		global_position = global_position.move_toward(_rest, RETRACT_SPEED * delta)
		done = global_position.distance_squared_to(_rest) < 0.0001
	_draw_stalk()

func st_burrow(delta: float) -> void:
	var k := smoothstep(0.0, 1.0, state_t / BURROW_TIME)
	global_position = _rest.lerp(home - _up * SUNK, k)
	_draw_stalk()

## Raised and watching: the head follows the hunter round.
func _watch(delta: float) -> void:
	var flat := to_pl - _up * to_pl.dot(_up)
	if flat.length_squared() > 0.01 and _head:
		var want := Basis.looking_at(flat, _up)
		_head.basis = _head.basis.slerp(want, 1.0 - exp(-8.0 * delta)).orthonormalized()
	_draw_stalk()

func _aim_head(dir: Vector3) -> void:
	if _head:
		var hint := _up if absf(dir.dot(_up)) < 0.95 else Vector3.FORWARD
		_head.basis = Basis.looking_at(dir, hint)

func _draw_stalk() -> void:
	if _stalk == null:
		return
	var back := home - global_position
	var length := back.length()
	if length < 0.05:
		return
	var hint := Vector3.UP if absf(back.y) < length * 0.95 else Vector3.FORWARD
	_stalk.basis = Basis.looking_at(back, hint).scaled_local(Vector3(1, 1, length))
