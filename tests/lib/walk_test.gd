extends TestBase
## TestBase plus a pair of hands: tests that play the game through the real
## input actions (stick, A, B, X, Y) instead of placing the player.
##   walk_to(point)        turn and walk there, the way the stick does it
##   jump_to(point)        running jump from where you stand to a ledge
##   roll_to(point)        the same in ball form (camera-relative stick)
##   aim(point)            face a point (sets yaw and pitch: the one shortcut)
##   shoot_door(id)        fire real shots (or a missile) until the hatch opens
##   ents(room, type)      the entities of one type in a loaded room
##   errs.errors           every engine or script error since watch_errors()

## Collects engine and script errors (not warnings) while a test runs.
class ErrLog extends Logger:
	var errors: Array[String] = []
	var script_errors := 0
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			script_errors += 1
		errors.append("%s:%d %s: %s %s" % [file.get_file(), line, function, code, rationale])

var errs := ErrLog.new()
var _watching := false

func watch_errors() -> void:
	if not _watching:
		OS.add_logger(errs)
		_watching = true
	errs.errors.clear()
	errs.script_errors = 0

func _exit_tree() -> void:
	if _watching:
		OS.remove_logger(errs)

# ---------------------------------------------------------------- looking things up
func ents(room: String, type: String) -> Array:
	var scr := Ent.script_of(type)
	var out := []
	var root := game.world.room_root(room)
	if root:
		for c in root.get_children():
			if c.get_script() == scr and not c.is_queued_for_deletion():
				out.append(c)
	return out

func loaded() -> String:
	var ids: Array = game.world.rooms.keys()
	ids.sort()
	return str(ids)

func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ---------------------------------------------------------------- the stick
func stick(x: float, y: float) -> void:
	# x > 0 right, y > 0 forward. Strengths are raw axis values (dead zone and all).
	_axis("move_left", "move_right", x)
	_axis("move_back", "move_forward", y)

func _axis(neg: String, pos: String, v: float) -> void:
	if v > 0.0:
		Input.action_release(neg)
		Input.action_press(pos, minf(v, 1.0))
	elif v < 0.0:
		Input.action_release(pos)
		Input.action_press(neg, minf(-v, 1.0))
	else:
		Input.action_release(neg)
		Input.action_release(pos)

## How far the stick must be pushed sideways to turn at `rate` rad/s (the
## player turns at stick squared times T.turn_speed, past the dead zone).
func _turn_stick(rate: float) -> float:
	return Controls.DEADZONE + (1.0 - Controls.DEADZONE) * sqrt(clampf(rate / T.turn_speed, 0.0, 1.0))

## One tick of walking toward a point: turn onto it, push forward once it is
## roughly ahead. Returns the heading error (radians).
func _steer(target: Vector3, forward := true) -> float:
	var p := game.player
	var to := target - p.global_position
	var err := wrapf(atan2(-to.x, -to.z) - p.yaw, -PI, PI)
	var x := 0.0
	if absf(err) > 0.02:
		x = _turn_stick(absf(err) * 6.0) * (-1.0 if err > 0.0 else 1.0)   # yaw grows to the left
	stick(x, 1.0 if forward and absf(err) < 0.3 else 0.0)
	return err

## Turn on the spot until the point is dead ahead.
func turn_to(target: Vector3, max_frames := 240) -> bool:
	for i in max_frames:
		if absf(_steer(target, false)) < 0.03 and absf(game.player.turn_v) < 0.2:
			break
		await get_tree().physics_frame
	stick(0, 0)
	await frames(2)
	var to := target - game.player.global_position
	return absf(wrapf(atan2(-to.x, -to.z) - game.player.yaw, -PI, PI)) < 0.08

## Walk to a point on the same level. Something knee-high in the way is jumped
## (hold_jump = seconds B is held when stuck, 0 = never jump).
func walk_to(target: Vector3, tol := 0.5, max_frames := 900, hold_jump := 0.0) -> bool:
	var p := game.player
	var stuck := 0
	var jump_left := 0
	for i in max_frames:
		if flat(p.global_position, target) <= tol:
			break
		var err := _steer(target)
		var hs := Vector2(p.velocity.x, p.velocity.z).length()
		stuck = stuck + 1 if (absf(err) < 0.3 and hs < 1.0 and p.is_on_floor()) else 0
		if hold_jump > 0.0 and stuck > 8 and jump_left <= 0:
			Input.action_press("jump")
			jump_left = maxi(2, int(hold_jump * 60.0))
			stuck = 0
		if jump_left > 0:
			jump_left -= 1
			if jump_left == 0:
				Input.action_release("jump")
		await get_tree().physics_frame
	stick(0, 0)
	Input.action_release("jump")
	return flat(p.global_position, target) <= tol

## A running jump to a ledge (its top at target.y): face it, run, hold B, steer
## in the air and let go of the stick in time to come down on the point.
func jump_to(target: Vector3, tol := 1.0, max_frames := 300) -> bool:
	var p := game.player
	await turn_to(target)
	Input.action_press("jump")
	var left_floor := false
	for i in max_frames:
		var d := flat(p.global_position, target)
		var hs := Vector2(p.velocity.x, p.velocity.z).length()
		# Braking in the air takes hs^2 / (2 * air_accel) metres.
		var brake := hs * hs / (2.0 * T.air_accel)
		_steer(target, d > brake + 0.15)
		if not p.is_on_floor():
			left_floor = true
		if p.velocity.y < 0.0:
			Input.action_release("jump")
		if left_floor and p.is_on_floor():
			break
		await get_tree().physics_frame
	stick(0, 0)
	Input.action_release("jump")
	await frames(2)
	return p.is_on_floor() and flat(p.global_position, target) <= tol and absf(p.global_position.y - target.y) < 0.4

## One tick of pushing the ball toward a point. The stick is read against the
## towed camera.
func roll_step(target: Vector3, k := 1.0) -> void:
	var p := game.player
	var to := target - p.global_position
	to.y = 0.0
	var local := Basis(Vector3.UP, p.ball_yaw).inverse() * to.normalized()
	stick(local.x * k, -local.z * k)

## Roll the ball to a point.
func roll_to(target: Vector3, tol := 0.4, max_frames := 600) -> bool:
	var p := game.player
	for i in max_frames:
		var d := flat(p.global_position, target)
		if d <= tol:
			break
		# Ease off near the point so the ball does not roll through it.
		roll_step(target, clampf(d / 1.5, 0.45, 1.0))
		await get_tree().physics_frame
	stick(0, 0)
	return flat(p.global_position, target) <= tol

## Face a point exactly (the stick cannot look up and down without RT).
func aim(target: Vector3) -> void:
	var p := game.player
	var to := target - p.eye_pos()
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	p.turn_v = 0.0

## Stand facing a hatch and fire at it until it opens (a missile for orange).
func shoot_door(id: String, max_shots := 4) -> bool:
	var w := game.world
	if not w.doors.has(id):
		return false
	var d: Node = w.doors[id]
	aim(d.aim_pos())
	await frames(3)
	for i in max_shots:
		await tap("missile" if d.kind == "missile" else "fire")
		if await until(func(): return d.is_open or d.pending, 40):
			break
	return await until(func(): return d.is_open, 600)
