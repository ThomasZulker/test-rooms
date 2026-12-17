extends Node3D
## THE HOLD AMBUSH (CLAUDE PROPOSAL): room-local logic of lv_hold, node
## "HoldFight". Stepping up to the opened crate sets lv_hold_trap; the Readers
## lock the hold down from the bridge and three waves follow, each starting
## when at most one foe of the wave before is left:
##   1  four ash mites out of the small red crates (lock on, fire)
##   2  three thurifers down from the crane onto circuits round the opened
##      crate: two low (they ram), one high and wide (strafe, charged shots)
##   3  one deck sentry wakes on its plinth: missiles only
## When every foe is dead: lv_hold_clear, "LOCKDOWN LIFTED".
##
## NO LOCKOUTS. The doors are held only while the fight runs AND the player is
## down in the pit, worked out afresh every physics frame and never stored:
## knocked or climbed out of the pit, you can leave. Rebuilt with lv_hold_trap
## set but not lv_hold_clear, the fight waits for the trigger and starts again
## from wave 1. When this node leaves the tree both doors are released.
##
## Foes never start or stray within 8 m of a door and always start 6 m or more
## from the player: mites are leashed to the pit, thurifers start on the far
## side of their circuit, and of the two sentries the further one wakes.

const T := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")

signal wave_started(n: int)     # 1, 2, 3
signal cleared                  # every foe is dead (lv_hold_clear has just been set)

## Local frame (P.SHIP). The trigger: the deck in front of the opened crate,
## around PT hold_pit.
const TRIGGER := AABB(Vector3(-22.0, -6.6, -33.2), Vector3(2.6, 3.6, 4.4))
## "In the pit": anywhere in the hold below y -3 (pit floor, 1-stack tops).
const PIT_BOX := AABB(Vector3(-33.0, -8.0, -48.0), Vector3(24.0, 5.0, 34.0))
## Mites keep to this part of the pit floor, and this far from both doors.
const LEASH_X := Vector2(-31.4, -10.9)
const LEASH_Z := Vector2(-40.0, -23.0)
const DOOR_KEEP := 8.2
const DOOR_IDS := ["DL2", "DL3"]
## Thurifers circle the opened crate: [radius, height, speed, angle from the far side, start height].
const ORBIT := Vector3(-23.3, 0.0, -30.0)
const CIRCUITS := [[4.1, -4.7, 1.15, 0.9, 1.0], [4.1, -4.7, 1.15, -0.9, 1.0], [4.8, -2.2, -0.8, 0.0, 1.6]]

## Stands in for the room's kit when things.gd is asked for an enemy.
class Stub:
	var o := Vector3.ZERO
	var root: Node

var g: Node                  # the game (room3d.gd)
var o := Vector3.ZERO        # the room's origin
var room: Node3D             # the room root: foes are added to it
var off := false             # alarm state: nothing ever starts
var wave := 0                # 0 = not begun; 1..3 = the wave running (stays 3 once cleared)
var fighting := false
var hatches: Array = []      # {crate, at, dir, beat, lid}: where the mites come out
var plinths: Array = []      # {at, dummy}: the sentry plinths

var _stub: Stub
var _foes: Array = []        # every foe of this fight, dead ones too
var _tells: Array = []       # spawns that have been announced: {t, wave, kind, ...}
var _doors: Array = []       # local positions of DL2 and DL3

func _ready() -> void:
	_stub = Stub.new()
	_stub.o = o
	_stub.root = room
	for d in P.DOORS:
		if d.id in DOOR_IDS:
			_doors.append(d.pos - o)

## Living foes.
func foes() -> Array:
	var out := []
	for f in _foes:
		if _alive(f):
			out.append(f)
	return out

func in_pit(local: Vector3) -> bool:
	return PIT_BOX.has_point(local)

static func _alive(f: Variant) -> bool:
	return is_instance_valid(f) and not f.is_queued_for_deletion() and f.hp > 0

func _physics_process(delta: float) -> void:
	var pl: Node3D = g.player if is_instance_valid(g) else null
	var hold := false
	if is_instance_valid(pl):
		var p: Vector3 = pl.global_position - o
		if not off and not fighting and not g.flag("lv_hold_clear") and TRIGGER.has_point(p):
			_begin(p)
		if fighting:
			_run(delta, p)
		hold = fighting and in_pit(p)
	_lock(hold)

func _exit_tree() -> void:
	_lock(false)

func _lock(hold: bool) -> void:
	if not is_instance_valid(g):
		return
	for id: String in DOOR_IDS:
		var d: Variant = g.doors.get(id)
		if is_instance_valid(d):
			d.locked = hold

func _msg(text: String) -> void:
	if is_instance_valid(g.hud):
		g.hud.message(text)

# ---------------- the fight ----------------
func _begin(p: Vector3) -> void:
	fighting = true
	_foes.clear()
	_tells.clear()
	g.set_flag("lv_hold_trap")
	_msg("HOLD LOCKED DOWN FROM THE BRIDGE")
	_start_wave(1, p)

func _start_wave(n: int, p: Vector3) -> void:
	wave = n
	match n:
		1:
			for h: Dictionary in hatches:
				_burst(h)
		2:
			_censers(p)
		3:
			_wake_sentry(p)
	wave_started.emit(n)

func _run(delta: float, p: Vector3) -> void:
	for i in range(_tells.size() - 1, -1, -1):
		var t: Dictionary = _tells[i]
		t.t -= delta
		if t.t <= 0.0:
			_tells.remove_at(i)
			if t.kind == "mite":
				_mite(t.h)
			else:
				_sentry(t.at)
	_leash(delta)
	var left := 0
	for f in _foes:
		if _alive(f) and f.get_meta("wave") == wave:
			left += 1
	for t: Dictionary in _tells:
		if t.wave == wave:
			left += 1
	if wave < 3:
		if left <= 1:
			_start_wave(wave + 1, p)
	elif left == 0 and foes().is_empty():
		fighting = false
		g.set_flag("lv_hold_clear")
		_msg("LOCKDOWN LIFTED")
		cleared.emit()

## Wave 1 tell: the lid blows off a small red crate; the mite is out a moment later.
func _burst(h: Dictionary) -> void:
	Util.flash(room, o + h.crate, Color(1.0, 0.45, 0.2), 1.6, 0.35)
	var lid: Variant = h.get("lid")
	if is_instance_valid(lid):
		var away: Vector3 = (h.crate - h.at) * Vector3(1, 0, 1)
		var tw: Tween = lid.create_tween().set_parallel(true)
		tw.tween_property(lid, "position", lid.position + away.normalized() * 1.4 + Vector3(0, 2.4, 0), 0.5).set_ease(Tween.EASE_OUT)
		tw.tween_property(lid, "rotation", Vector3(2.2, 0.7, 1.3), 0.5)
		tw.chain().tween_callback(lid.queue_free)
		h.lid = null
	_tells.append({"t": 0.55, "wave": 1, "kind": "mite", "h": h})

func _mite(h: Dictionary) -> void:
	var m: Node = T.mite(_stub, h.at, h.dir, 2.5)
	m.home = o + h.beat          # it walks to a beat inside the pit once it is out
	m.set_meta("wave", 1)
	Util.flash(room, o + h.at, Color(1.0, 0.6, 0.2), 0.9, 0.25)
	_foes.append(m)

## Wave 2: thurifers flash in under the crane, on the far side of the crate
## from the player, and come down onto their circuits.
func _censers(p: Vector3) -> void:
	var away := Vector2(ORBIT.x - p.x, ORBIT.z - p.z)
	var far := atan2(away.y, away.x) if away.length() > 0.5 else PI
	for c: Array in CIRCUITS:
		var ang: float = far + c[3]
		var t: Node = T.thurifer(_stub, Vector3(ORBIT.x, c[4], ORBIT.z), c[0], c[2])
		t.t = ang / c[2]
		t.global_position = t.center + Vector3(cos(ang), 0, sin(ang)) * c[0]
		t.set_meta("wave", 2)
		t.set_meta("low", o.y + c[1])
		Util.flash(room, t.global_position, Color(1.0, 0.5, 0.2), 1.6, 0.4)
		_foes.append(t)

## Wave 3: of the two sentries on standby, the one further from the player wakes.
func _wake_sentry(p: Vector3) -> void:
	var best: Dictionary = plinths[0]
	for pl: Dictionary in plinths:
		if Vector2(pl.at.x - p.x, pl.at.z - p.z).length() > Vector2(best.at.x - p.x, best.at.z - p.z).length():
			best = pl
	g.taken["lv_hold:sentry"] = plinths.find(best)
	Util.flash(room, o + best.at + Vector3(0, 0.9, 0), Color(1.0, 0.3, 0.2), 1.4, 0.5)
	if is_instance_valid(best.dummy):
		best.dummy.queue_free()
	best.dummy = null
	_tells.append({"t": 0.5, "wave": 3, "kind": "sentry", "at": best.at})
	_msg("DECK SENTRY AWAKE")

func _sentry(at: Vector3) -> void:
	var s: Node = T.sentry(_stub, at)
	s.set_meta("wave", 3)
	_foes.append(s)

## Thurifers settle onto their circuits; mites are kept to the pit floor and
## away from the doors (they chase, and the stairs would take them up).
func _leash(delta: float) -> void:
	for f in _foes:
		if not _alive(f):
			continue
		if f.has_meta("low"):
			f.center.y = move_toward(f.center.y, f.get_meta("low"), 3.4 * delta)
		elif f is CharacterBody3D:
			var q: Vector3 = f.global_position - o
			var c := q
			c.x = clampf(c.x, LEASH_X.x, LEASH_X.y)
			c.z = clampf(c.z, LEASH_Z.x, LEASH_Z.y)
			for d: Vector3 in _doors:
				var dv := c - d
				if dv.length() < DOOR_KEEP:
					var need := sqrt(maxf(DOOR_KEEP * DOOR_KEEP - dv.y * dv.y, 0.0))
					var hv := Vector2(dv.x, dv.z)
					hv = hv.normalized() * need if hv.length() > 0.01 else Vector2(-need, 0)
					c.x = d.x + hv.x
					c.z = d.z + hv.y
			if not c.is_equal_approx(q):
				f.global_position = o + c
