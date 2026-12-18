extends Enemy
## THE CORE LEECH (CLAUDE PROPOSAL): the prologue's boss. A siege machine the
## boarders left clamped on top of the reactor core, in the middle of the
## well, draining it. The hunter walks the ring round the well, so the fight
## is a circle: lock on, keep moving, shoot the eye.
##
## BUILT TO TOM'S PLAYTEST NOTES ON THE THURIBLE (v29, 2026-12-18): the first
## boss must be EASY and must explain itself without a word on the screen.
##  * One weak point, and it is never closed: the big lit eye on its head.
##    The head turns to follow you, so the eye always faces you, and a lock
##    always aims at it. There are no vents to wait for and nothing to time.
##    Shots on the armour spark grey and do nothing.
##  * Two attacks, both slow bolts with a long tell (the eye swells and turns
##    white for 0.9 s). Above half health: one bolt at where you stand, every
##    2.8 s. Below half: a fan of three, every 2.3 s. A hunter who keeps
##    strafing is never hit. Standing behind a pier stops it firing at all.
##  * A health bar (the engine's hud.show_boss) from the moment it wakes.
##  * Missiles count double, and nothing says so: the bar shows it.
## Numbers: 80 hit points. Beam 1, charged 4, missile 6. A bolt costs 8 energy
## of 99. Reference for the shape of the fight: Prime 1's Parasite Queen, which
## the Omega Metroid walkthrough says exists to teach circle strafing and
## lock-on, with a save station next door (/mnt/project-files/reference/).
##
## The room adds it as node "Leech" at the centre of the well, ring height.
## wake() starts the fight (the director calls it after its entrance shot; on
## its own it wakes when it sees the hunter on the ring). When it dies it sets
## the story flag lv_boss_dead and the director starts the escape.

const Lore := preload("res://scripts/prologue/lore.gd")

const RANGE := 30.0
const WAKE_RANGE := 10.8       # auto_wake: the hunter has stepped out of the hatch bay onto the ring (the director's BOSS_LINE)
const WAKE_TIME := 1.6         # the eye comes up; nothing is fired
const REST_1 := 2.8            # seconds between attacks, first half
const REST_2 := 2.3            # second half
const CHARGE_TIME := 0.9       # the tell
const SHOT_SPEED := 11.0
const SHOT_DMG := 8
const FAN_DEG := 13.0
const HEAD_Y := 2.1            # the head's centre above the ring floor
const HEAD_R := 1.0
const TURN_RATE := 3.2
const AI := {
	"sleep": [["wake", ["awake"]]],
	"wake": [["watch", ["timer", WAKE_TIME]]],
	"watch": [["charge", ["rested"], ["see", RANGE]]],
	"charge": [["fire", ["timer", CHARGE_TIME]]],
	"fire": [["watch", ["timer", 0.0]]],
}
const VULN := {"pulse": 1.0, "arc": 1.0, "frost": 1.0, "ember": 1.0, "missile": 2.0, "bomb": 0.0, "charged": 1.0, "other": 0.0}

var awake := false
var auto_wake := true          # the director turns this off while its entrance shot plays
var shots := 0                 # bolts fired so far (tests)
var _head: Node3D
var _eye: Node3D
var _cracked := false
var _rouse := 0.0              # 0..1: how far the eye has come up since wake()

func _init() -> void:
	kind = "leech"
	max_hp = 80
	vuln = VULN
	freeze_time = 0.0
	drop_chance = 0.0
	sense_range = RANGE
	eye_h = HEAD_Y
	die_size = 9.0
	die_color = Color(1.0, 0.7, 0.3)
	scan_name = Lore.FOES.boss[0]
	scan_text = Lore.FOES.boss[1]
	ai(AI, "sleep")

func _look() -> void:
	add_sphere(HEAD_R, Vector3(0, HEAD_Y, 0))
	add_box(Vector3(3.0, 2.6, 3.0), Vector3(0, -0.1, 0))
	var armour := EnemyLook.mat("leech_armour", Color(0.2, 0.21, 0.24), 0.5, 0.55)
	var dark := EnemyLook.mat("leech_dark", Color(0.1, 0.1, 0.12), 0.3, 0.8)
	part(EnemyLook.mesh("leech_body", _body), armour)
	part(EnemyLook.mesh("leech_legs", _legs), dark)
	_head = joint("Head", Vector3(0, HEAD_Y, 0))
	part(EnemyLook.mesh("leech_head", _head_mesh), armour, Vector3.ZERO, _head)
	_eye = joint("Eye", Vector3(0, 0, -0.82), _head)
	part(EnemyLook.mesh("leech_eye", _eye_mesh), own_glow(Color(0.25, 0.05, 0.03), Color(1.0, 0.92, 0.8)), Vector3.ZERO, _eye, false)
	# What it is doing here: a feed line down into the core, lit.
	part(EnemyLook.mesh("leech_feed", _feed), EnemyLook.glow("leech_feed", Color(0.3, 0.95, 0.85), 2.0), Vector3.ZERO, null, false)

func _bind() -> void:
	_head = bone("Head")
	_eye = bone("Eye")
	tell(0.0)

static func _body(st: SurfaceTool) -> void:
	var up := Basis(Vector3.RIGHT, -PI / 2.0)      # lathe axis -> Y
	MeshGen.lathe(st, Transform3D(up, Vector3(0, -1.3, 0)), [Vector2(0, 0), Vector2(1.7, 0), Vector2(1.9, 0.5), Vector2(1.75, 1.6), Vector2(1.2, 2.3), Vector2(0.7, 2.5), Vector2(0.55, 2.9), Vector2(0, 2.9)], 10)
	for i in 5:                                     # armour ribs up the drum
		var a := TAU * i / 5.0 + 0.3
		EnemyLook.box(st, Vector3(cos(a) * 1.75, -0.45, sin(a) * 1.75), Vector3(0.5, 1.7, 0.5), Vector3(0, -rad_to_deg(a), 0))

static func _legs(st: SurfaceTool) -> void:
	for i in 3:                                     # three clamps gripping the core's rim
		var a := TAU * i / 3.0 + 0.5
		var o := Vector3(cos(a), 0, sin(a))
		EnemyLook.tube(st, o * 1.5 + Vector3(0, -0.2, 0), o * 3.4 + Vector3(0, 0.5, 0), 0.34, 0.26, 6)
		EnemyLook.tube(st, o * 3.4 + Vector3(0, 0.5, 0), o * 4.3 + Vector3(0, -2.2, 0), 0.26, 0.2, 6)
		EnemyLook.box(st, o * 4.3 + Vector3(0, -2.3, 0), Vector3(0.7, 0.5, 0.7), Vector3(0, -rad_to_deg(a), 0))

static func _head_mesh(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(HEAD_R, 0.85, HEAD_R), 10, 5)
	EnemyLook.box(st, Vector3(0, 0.55, -0.55), Vector3(1.5, 0.22, 0.9))                # brow plate
	for sx: float in [-1.0, 1.0]:
		EnemyLook.box(st, Vector3(sx * 0.85, 0.0, -0.35), Vector3(0.22, 0.9, 1.0))      # cheek plates
	EnemyLook.ring(st, Vector3(0, 0, -0.8), 0.62, 0.14, 12)                             # the socket round the eye

static func _eye_mesh(st: SurfaceTool) -> void:
	EnemyLook.ball(st, Vector3.ZERO, Vector3(0.5, 0.5, 0.28), 10, 4)

static func _feed(st: SurfaceTool) -> void:
	EnemyLook.tube(st, Vector3(0, -1.3, 0), Vector3(0, -4.2, 0), 0.5, 0.75, 8)

# ---------------------------------------------------------------- the fight
## Start the fight: the eye comes up and the health bar appears.
func wake() -> void:
	if awake or dead:
		return
	awake = true
	if Game.inst and Game.inst.hud:
		Game.inst.hud.show_boss(scan_name, self)

func t_awake(_a: float) -> bool:
	return awake

func t_rested(_a: float) -> bool:
	return state_t >= (REST_2 if hp * 2 <= max_hp else REST_1)

func tick(_delta: float) -> void:
	if not awake and auto_wake and seen and pl_dist <= WAKE_RANGE:
		wake()

## The eye coming up and the head turning are drawn here, not in the state
## machine: the engine holds every enemy still while a scene plays, and the
## director's entrance shot is exactly when this has to be seen.
func _process(delta: float) -> void:
	if not awake or dead:
		return
	if _rouse < 1.0:
		_rouse = minf(_rouse + delta / WAKE_TIME, 1.0)
		if state == &"sleep" or state == &"wake":
			_glow(0.35 * _rouse)
	if _head and pl != null and is_instance_valid(pl):
		var d: Vector3 = pl.body_center() - aim_pos()
		_head.rotation.y = lerp_angle(_head.rotation.y, atan2(-d.x, -d.z) - rotation.y, 1.0 - exp(-TURN_RATE * delta))

func st_watch_enter() -> void:
	_glow(0.35)

func st_charge(_delta: float) -> void:
	_glow(0.35 + 0.65 * clampf(state_t / CHARGE_TIME, 0.0, 1.0))

## The bolts leave along the line to where the hunter is now: no lead, so a
## strafing hunter is missed. Below half health: a fan of three.
func st_fire_enter() -> void:
	var from := aim_pos()
	var dir := pl.body_center() - from
	dir = dir.normalized()
	var fan := [0.0] if hp * 2 > max_hp else [-FAN_DEG, 0.0, FAN_DEG]
	for deg: float in fan:
		var d := dir.rotated(Vector3.UP, deg_to_rad(deg))
		shoot(from + d * (HEAD_R + 0.5), d, SHOT_SPEED, SHOT_DMG, Color(1.0, 0.45, 0.25))
		shots += 1
	_glow(0.35)

func _glow(k: float) -> void:
	tell(k)
	if _eye:
		_eye.scale = Vector3.ONE * (1.0 + 0.35 * k)

## Only the eye can be hurt: a hit has to land on the head.
func _vulnerable() -> bool:
	return awake and Hit.pos.distance_to(aim_pos()) <= HEAD_R + 0.45

func is_lockable() -> bool:
	return not dead

## Half its hit points gone: the armour shows it.
func _hurt(_dmg: int, _kind: String) -> void:
	if not _cracked and hp * 2 <= max_hp:
		_cracked = true
		for mi in _parts:
			set_part_mat(mi, EnemyLook.mat("leech_cracked", Color(0.42, 0.24, 0.18), 0.4, 0.6))
		Util.flash(fx(), aim_pos(), Color(1.0, 0.6, 0.3), 3.0, 0.4)
		if Game.inst:
			Game.inst.shake(0.2, 0.5)

func die(_drop := true) -> void:
	if dead:
		return
	Perf.note("boss_dead")
	if Game.inst:
		Game.inst.set_flag("lv_boss_dead")
		Game.inst.shake(0.4, 1.4)
	for i in 4:
		Util.flash(fx(), aim_pos() + Vector3(randf_range(-1.5, 1.5), randf_range(-2.0, 0.5), randf_range(-1.5, 1.5)), die_color, 4.0 + i, 0.5 + 0.15 * i)
	super.die(false)
