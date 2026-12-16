extends CharacterBody3D
## First-person player with Prime 1/2-style controls.
## Classic scheme (default on a controller): left stick moves forward/back and TURNS.
##   Hold L (left trigger) to lock on and strafe/circle-strafe. Hold R (right trigger) to free-aim in place.
## Right stick selects beams (C-stick style). Mouse/touch look for non-pad play.
## Keyboard and mouse always play dual-stick style.

const WALK := 7.0
const ACCEL := 45.0
const AIR_ACCEL := 24.0
# Jump: Prime 1's firm gravity and speed cap (speedrun wiki "Jumping", 60 fps:
# 0.583 u/frame^2 = 35 u/s^2, cap 11.667 u/s), with height set by how long B is
# held (Tom's choice): a tap launches at JUMP_MIN_V; holding keeps lifting for
# up to LIFT_TIME until the cap. Tap ~0.75 m, full hold ~3.5 m.
const GRAVITY := 35.0
const JUMP_V := 11.667      # vertical speed cap at the end of lift-off
const JUMP_MIN_V := 7.0     # launch speed of a tap
const LIFT_TIME := 0.14
const LIFT_ACCEL := 33.3    # (JUMP_V - JUMP_MIN_V) / LIFT_TIME
const MAX_FALL := 30.0
const FREE_LOOK_PULL := 0.9       # 1/s: free look drifting back level, stick at rest (~1.1 s to a third)
const FREE_LOOK_PULL_HELD := 0.25 # 1/s: the same pull while you hold the stick against it
const PITCH_RETURN := 6.0   # rad/s the view levels at after free aim
# Damage: each touch takes energy, knocks you back and gives a short window of
# invincibility, so touching an enemy hurts on a beat rather than every frame.
const HURT_INVULN := 0.8
const KNOCKBACK := 5.5
const SCAN_TIME := 1.0       # seconds of holding LT on an object to scan it
const STUN := 0.25           # seconds the stick can't fight the knockback
const BALL_GRAVITY := 24.2  # morph ball keeps its old gravity (bomb jumps tuned to it)
const TURN_SPEED := 2.5
const AIM_SPEED := 1.9
const LOOK_SPEED := 3.0
const MOUSE_SENS := 0.0025
const PITCH_LIMIT := 1.2
const EYE := 1.6
const LOCK_RANGE := 45.0
const LOCK_CONE := 0.6
const DASH_SPEED := 14.0
const BALL_R := 0.4
const BALL_SPEED := 9.5
const BALL_ACCEL := 16.0
const BALL_CAM_D := 4.0     # resting distance of the towed ball camera
const BALL_CAM_MIN := 3.2   # closer than this, it backs away
const BALL_CAM_MAX := 4.4   # further than this, the "strings" pull it along
const BALL_CAM_H := 1.5
const BALL_CAM_PULL := 6.0  # how fast the strings catch up (higher = stiffer)
const FIRE_COOLDOWN := 0.16
## Placeholder beams, selected with the right stick: up, right, down, left.
const BEAMS := [
	{"name": "PULSE", "color": Color(1.0, 0.85, 0.35), "dmg": 1, "speed": 75.0, "r": 0.12, "turn": 0.0},
	{"name": "ARC", "color": Color(0.8, 0.45, 1.0), "dmg": 1, "speed": 60.0, "r": 0.14, "turn": 4.0},
	{"name": "FROST", "color": Color(0.55, 0.9, 1.0), "dmg": 1, "speed": 55.0, "r": 0.14, "turn": 0.0},
	{"name": "EMBER", "color": Color(1.0, 0.4, 0.15), "dmg": 2, "speed": 65.0, "r": 0.16, "turn": 0.0},
]
const CHARGE_TIME := 0.9

var yaw := 0.0
var pitch := 0.0
var cam: Camera3D
var gun: Arm3D
var gun_tip_mat: StandardMaterial3D
var muzzle: Node3D
var ball_mesh: BallModel
var stand_shape: CollisionShape3D
var ball_shape: CollisionShape3D
var morphed := false
var locking := false
var lock_target: Node3D = null
var hover_target: Node3D = null
var charge := 0.0
var charging := false
var cooldown := 0.0
var missiles := 10
var max_missiles := 10
var dash_t := 0.0
var lock_r := 0.0          # circle-strafe radius: kept while only strafing
var dash_vel := Vector3.ZERO
var cam_blend := 0.0
var ball_yaw := 0.0        # heading of the camera->ball line (derived from ball_cam)
var ball_cam := Vector3.ZERO  # towed morph-ball camera position (world)
var ball_frame := 0.0      # yaw the stick is read against
var ball_stick_ang := 0.0  # last stick angle, to see how the stick moves
var ball_steering := false
var boost := 0.0
## Suit abilities. The prologue takes some away; act 1 gives them back.
var powers := {"pulse": true, "arc": true, "frost": true, "ember": true, "charge": true,
	"missile": true, "morph": true, "bomb": true, "boost": true, "scan": true, "grapple": true, "varia": true}
const GRAPPLE_RANGE := 16.0
var grappling := false
var grapple_len := 0.0
var _rope: MeshInstance3D
var cutscene := false    # a cutscene has control: no player input
var bob := 0.0
var land_dip := 0.0
var recoil := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var lift_t := 0.0          # time left in the jump's lift-off phase
var energy := 99
var max_energy := 99
var hurt_t := 0.0          # invincibility left after a hit
var stun_t := 0.0
var view_lock := false     # LT pressed during free aim: hold that view until LT is released
var visor := "combat"      # "combat" or "scan"
var scan_t := 0.0          # progress of the current scan
var scan_done_on: Node3D   # object just scanned: LT must be released before scanning again
var fire_block_t := 0.0    # the A press that leaves the scan visor must not fire
var mouse_delta := Vector2.ZERO
var touch_look := Vector2.ZERO
var spawn := Vector3.ZERO
var hud: Node
var denied_t := 0.0
var beam := 0
var jump_held := false

func _ready() -> void:
	add_to_group("player")
	spawn = global_position
	stand_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	stand_shape.shape = cap
	stand_shape.position.y = 0.9
	add_child(stand_shape)
	ball_shape = CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = BALL_R
	ball_shape.shape = sph
	ball_shape.position.y = BALL_R
	ball_shape.disabled = true
	add_child(ball_shape)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)

	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 78.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()

	# Arm cannon (scripts/arm3d.gd), parented to the camera.
	gun_tip_mat = Util.glow(Color(0.4, 0.9, 1.0), 1.0)
	gun = Arm3D.new(gun_tip_mat)
	gun.position = Vector3(0.25, -0.25, -0.44)
	gun.rotation.y = 0.07          # angled slightly in toward the reticle
	gun.scale = Vector3.ONE * 0.85
	cam.add_child(gun)
	muzzle = gun.muzzle

	# Morph ball model (scripts/ball_model3d.gd).
	ball_mesh = BallModel.new(BALL_R)
	ball_mesh.position.y = BALL_R
	ball_mesh.visible = false
	add_child(ball_mesh)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not Controls.touch_active:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			mouse_delta += event.relative
	if event is InputEventMouseButton and event.pressed and not Controls.touch_active:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func eye_pos() -> Vector3:
	return global_position + Vector3(0, EYE, 0)

func classic() -> bool:
	return Controls.classic_3d and Controls.using_pad

func _draw_rope(anchor: Vector3) -> void:
	if _rope == null:
		_rope = BeamFX.sprite(get_parent(), Color(0.45, 0.85, 1.0), 1.0, "beam")
		_rope.top_level = true
	_rope.visible = grappling
	if not grappling:
		return
	var a := muzzle.global_position
	var len := a.distance_to(anchor)
	if len < 0.05:
		return
	var xf := Transform3D(Basis(), (a + anchor) / 2.0).looking_at(anchor, Vector3.UP if absf((anchor - a).normalized().y) < 0.95 else Vector3.RIGHT)
	_rope.global_transform = xf.scaled_local(Vector3(0.14, 0.14, len))

func has_power(p: String) -> bool:
	return powers.get(p, false)

## Switch an ability on/off; notify shows "X ONLINE" / "X OFFLINE" on the HUD.
func set_power(p: String, on: bool, notify := true) -> void:
	powers[p] = on
	if not on:
		if p == BEAMS[beam].name.to_lower():
			beam = 0
			gun_tip_mat.albedo_color = BEAMS[0].color
			gun_tip_mat.emission = BEAMS[0].color
			ball_mesh.set_color(BEAMS[0].color)
		if p == "morph" and morphed:
			_toggle_morph()
		if p == "scan" and visor == "scan":
			visor = "combat"
	if notify and hud:
		var names := {"pulse": "PULSE BEAM", "arc": "ARC BEAM", "frost": "FROST BEAM", "ember": "EMBER BEAM", "charge": "CHARGE BEAM",
			"missile": "MISSILE LAUNCHER", "morph": "MORPH BALL", "bomb": "MORPH BALL BOMBS", "boost": "BOOST BALL", "scan": "SCAN VISOR",
			"grapple": "GRAPPLE BEAM", "varia": "VARIA SUIT"}
		hud.message("%s %s" % [names.get(p, p.to_upper()), "ONLINE" if on else "OFFLINE"])

func _physics_process(delta: float) -> void:
	if cutscene:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = maxf(velocity.y - 30.0 * delta, -MAX_FALL) if not is_on_floor() else 0.0
		move_and_slide()
		return
	cooldown -= delta
	denied_t -= delta
	hurt_t -= delta
	stun_t -= delta
	fire_block_t -= delta
	_visor_input()
	if Input.is_action_just_pressed("morph") and (morphed or has_power("morph")):
		_toggle_morph()
	if morphed:
		_ball(delta)
	else:
		_stand(delta)
	mouse_delta = Vector2.ZERO
	touch_look = Vector2.ZERO
	if global_position.y < -20.0:
		global_position = spawn
		velocity = Vector3.ZERO

func _process(delta: float) -> void:
	_camera(delta)

# ---------------- standing / first person ----------------
func _stand(delta: float) -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down") + touch_look
	var was_locking := locking
	locking = Input.is_action_pressed("lock")
	hover_target = find_target("scannable" if visor == "scan" else "lockable") if not lock_target else null
	if locking and not was_locking:
		# LT pressed while free-aiming (RT) holds the view where it is instead
		# of locking on, until LT is released (whatever RT does meanwhile).
		view_lock = Input.is_action_pressed("free_aim") and classic()
		lock_target = null if view_lock else hover_target
	if not locking:
		view_lock = false
	if not locking or (lock_target and (not is_instance_valid(lock_target) or not lock_target.is_lockable())):
		lock_target = null
	_scan(delta)
	var free_aim := Input.is_action_pressed("free_aim") and not locking and classic()
	var strafe := 0.0
	var fwd := -mv.y

	var hv := Vector2(velocity.x, velocity.z)
	if lock_target and grappling:
		# Swinging: face the way you are swinging (not back at the anchor), so
		# the stick pumps the swing and you land facing forward on release.
		if hv.length() > 1.5 and hv.dot(Vector2(-sin(yaw), -cos(yaw))) > -0.2:
			yaw = lerp_angle(yaw, atan2(-hv.x, -hv.y), 1.0 - exp(-4.0 * delta))
		pitch = lerpf(pitch, 0.15, 1.0 - exp(-4.0 * delta))
		strafe = mv.x
	elif lock_target:
		var to := tpos(lock_target) - eye_pos()
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-14.0 * delta))
		pitch = lerpf(pitch, atan2(to.y, Vector2(to.x, to.z).length()), 1.0 - exp(-10.0 * delta))
		strafe = mv.x
		# Circle-strafe (Prime: "as long as you remain locked-on, you will turn in
		# circles around your target"): strafing alone keeps the same distance;
		# walking forward/back changes it.
		var r := Vector2(to.x, to.z).length()
		if absf(fwd) > 0.2 or lock_r <= 0.0:
			lock_r = r
		elif absf(strafe) > 0.2 and r > 0.5:
			fwd += clampf((r - lock_r) * 1.5, -0.6, 0.6)
	elif locking:
		strafe = mv.x
		if not view_lock:
			pitch = lerpf(pitch, 0.0, 1.0 - exp(-6.0 * delta))
	elif free_aim:
		yaw -= mv.x * AIM_SPEED * delta
		pitch += mv.y * AIM_SPEED * delta * (1.0 if Controls.invert_y else -1.0)
		# The view leans back toward the horizon over time (Tom's spec): a soft
		# pull you can hold against with the stick, stronger once you let go.
		var pull := FREE_LOOK_PULL if absf(mv.y) < 0.15 else FREE_LOOK_PULL_HELD
		pitch = lerpf(pitch, 0.0, 1.0 - exp(-pull * delta))
		fwd = 0.0
	elif classic():
		yaw -= mv.x * TURN_SPEED * absf(mv.x) * delta * 1.4
		# Letting go of R snaps the view back level (Prime-style), quickly but
		# not in a single frame.
		if look.length() < 0.1:
			pitch = move_toward(pitch, 0.0, PITCH_RETURN * delta)
	else:
		strafe = mv.x
	if not lock_target:
		lock_r = 0.0
		yaw -= look.x * LOOK_SPEED * delta
		pitch -= look.y * LOOK_SPEED * 0.75 * delta
		yaw -= mouse_delta.x * MOUSE_SENS
		pitch -= mouse_delta.y * MOUSE_SENS
	pitch = clampf(pitch, -PITCH_LIMIT, PITCH_LIMIT)

	var basis := Basis(Vector3.UP, yaw)
	var wish := basis * Vector3(strafe, 0, -fwd)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var on_floor := is_on_floor()
	var acc := ACCEL if on_floor else AIR_ACCEL
	if stun_t > 0.0:
		acc = 0.0
	if free_aim and not on_floor:
		acc = 0.0   # RT in mid-air keeps the jump's momentum (as in Prime), so you can aim while platforming
	# Grapple (Prime-style): in mid-air, lock on to a grapple point in range
	# and the beam latches on; you swing on it until LT is released.
	var gp: Node3D = lock_target if lock_target and lock_target.has_method("grapple_point") else null
	if gp and has_power("grapple") and not on_floor and not grappling and gp.grapple_point().distance_to(eye_pos()) < GRAPPLE_RANGE:
		grappling = true
		grapple_len = clampf(gp.grapple_point().distance_to(eye_pos()), 3.0, GRAPPLE_RANGE)
		Perf.note("grapple")
	if grappling and (gp == null or on_floor):
		grappling = false
	var swing_v := velocity
	velocity.x = move_toward(velocity.x, wish.x * WALK, acc * delta)
	velocity.z = move_toward(velocity.z, wish.z * WALK, acc * delta)
	if dash_t > 0.0:
		dash_t -= delta
		velocity.x = dash_vel.x
		velocity.z = dash_vel.z
	if on_floor:
		coyote = 0.1
	else:
		coyote -= delta
	if lift_t > 0.0 and not Input.is_action_pressed("jump"):
		lift_t = 0.0   # B released: stop lifting, gravity takes over
	if lift_t > 0.0:
		lift_t -= delta
		velocity.y = minf(velocity.y + LIFT_ACCEL * delta, JUMP_V)
		if is_on_ceiling() or velocity.y >= JUMP_V:
			lift_t = 0.0
	elif not on_floor:
		velocity.y = maxf(velocity.y - GRAVITY * delta, -MAX_FALL)
	jump_held = Input.is_action_pressed("jump")
	jump_buffer -= delta
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.12
	if jump_buffer > 0.0 and coyote > 0.0:
		jump_buffer = 0.0
		coyote = 0.0
		if locking and absf(mv.x) > 0.35:
			# Lock-on dash: a quick sideways hop.
			dash_vel = basis * Vector3(signf(mv.x), 0, 0) * DASH_SPEED
			dash_t = 0.3
			velocity.y = 5.0
		else:
			velocity.y = maxf(velocity.y, JUMP_MIN_V)
			lift_t = LIFT_TIME
			Perf.note("jump")
	if grappling:
		lift_t = 0.0
		velocity = swing_v + Vector3(0, -GRAVITY, 0) * delta + wish * 10.0 * delta
	var vy := velocity.y
	move_and_slide()
	if grappling:
		var anchor: Vector3 = gp.grapple_point()
		var d := eye_pos() - anchor
		if d.length() > grapple_len:
			var n := d.normalized()
			global_position += anchor + n * grapple_len - eye_pos()
			var rv := velocity.dot(n)
			if rv > 0.0:
				velocity -= n * rv
		grapple_len = move_toward(grapple_len, minf(grapple_len, 6.0), delta * 1.5)   # reel in a little
	_draw_rope(gp.grapple_point() if grappling else Vector3.ZERO)
	if is_on_floor() and not on_floor:
		land_dip = clampf(-vy * 0.012, 0.0, 0.2)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 0.5:
		bob += delta * hspeed * 1.5

	# Beam: tap to fire, hold to charge.
	var can_fire := visor == "combat" and fire_block_t <= 0.0
	if can_fire and Input.is_action_just_pressed("fire"):
		if cooldown <= 0.0:
			_shoot(false)
		charging = true
		charge = 0.0
	if charging and has_power("charge") and Input.is_action_pressed("fire"):
		charge = minf(charge + delta, CHARGE_TIME)
	if Input.is_action_just_released("fire"):
		if charge >= CHARGE_TIME:
			_shoot(true)
		charging = false
		charge = 0.0
	if can_fire and has_power("missile") and Input.is_action_just_pressed("missile"):
		_missile()
	for i in 4:
		if Input.is_action_just_pressed(["beam_up", "beam_right", "beam_down", "beam_left"][i]) and i != beam and has_power(BEAMS[i].name.to_lower()):
			beam = i
			charge = 0.0
			charging = false
			Util.flash(get_parent(), muzzle.global_position, BEAMS[i].color, 0.4, 0.15)
			gun_tip_mat.albedo_color = BEAMS[i].color
			gun_tip_mat.emission = BEAMS[i].color
			ball_mesh.set_color(BEAMS[i].color)
			gun.switch_beam()
	gun_tip_mat.emission_energy_multiplier = 1.0 + 5.0 * (charge / CHARGE_TIME)
	gun.tick(delta, clampf(charge / CHARGE_TIME, 0.0, 1.0))
	recoil = move_toward(recoil, 0.0, delta * 0.6)

## Where to aim at a target: its aim_pos() if it has one (doors, turrets), else its origin.
func tpos(t: Node3D) -> Vector3:
	return t.aim_pos() if t.has_method("aim_pos") else t.global_position

func find_target(group := "lockable") -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var fwd := -cam.global_basis.z
	var eye := eye_pos()
	for t in get_tree().get_nodes_in_group(group):
		if not t.is_lockable():
			continue
		var to: Vector3 = tpos(t) - eye
		var dist := to.length()
		if dist > LOCK_RANGE:
			continue
		var ang := fwd.angle_to(to)
		# Grapple points sit overhead: you could never look up at one while
		# holding LT (LT+RT is view lock), so they get a much wider cone.
		var cone := 1.25 if t.has_method("grapple_point") else LOCK_CONE
		if ang > cone:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, tpos(t))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.collider != t:
			continue
		var score := ang + dist * 0.004
		if score < best_score:
			best_score = score
			best = t
	return best

## Where to aim so a shot of the given speed meets the locked target (leads moving targets).
func _lead_point(from: Vector3, speed: float) -> Vector3:
	var p: Vector3 = tpos(lock_target)
	var v: Vector3 = lock_target.vel if "vel" in lock_target else Vector3.ZERO
	var d := p - from
	var a := v.dot(v) - speed * speed
	var b := 2.0 * v.dot(d)
	var c := d.dot(d)
	var t := d.length() / speed
	if absf(a) > 0.001:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var s := sqrt(disc)
			var t1 := (-b - s) / (2.0 * a)
			var t2 := (-b + s) / (2.0 * a)
			t = minf(t1, t2) if minf(t1, t2) > 0.0 else maxf(t1, t2)
			t = maxf(t, 0.0)
	return p + v * t

func _aim_dir(from: Vector3, speed := 60.0) -> Vector3:
	if lock_target:
		return (_lead_point(from, speed) - from).normalized()
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(eye, eye + fwd * 200.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var point: Vector3 = hit.position if hit else eye + fwd * 200.0
	return (point - from).normalized()

func _spawn_shot(kind: String, dmg: int, radius: float, speed: float, color: Color, homing: Node3D, turn := 6.0) -> void:
	var p := Node3D.new()
	p.set_script(preload("res://scripts/projectile3d.gd"))
	var from := muzzle.global_position
	p.dir = _aim_dir(from, speed)
	p.kind = kind
	p.dmg = dmg
	p.speed = speed
	p.color = color
	p.homing = homing
	p.turn = turn
	p.exclude.append(get_rid())
	get_parent().add_child(p)
	p.global_position = from
	p.setup(radius)
	BeamFX.muzzle(muzzle, color, clampf(radius * 4.0, 0.35, 1.2))

func _shoot(charged: bool) -> void:
	Perf.note("charged shot" if charged else "shot")
	cooldown = FIRE_COOLDOWN
	var b: Dictionary = BEAMS[beam]
	var kind: String = b.name.to_lower()
	if charged:
		_spawn_shot(kind, b.dmg * 4, b.r * 2.6, b.speed * 0.85, b.color, lock_target, 6.0)
		recoil = 0.12
		gun.fire(true)
	else:
		_spawn_shot(kind, b.dmg, b.r, b.speed, b.color, lock_target if b.turn > 0.0 else null, b.turn)
		recoil = 0.05
		gun.fire(false)

func _missile() -> void:
	if missiles <= 0:
		denied_t = 0.4
		return
	missiles -= 1
	Perf.note("missile")
	_spawn_shot("missile", 3, 0.14, 34.0, Color(1.0, 0.45, 0.2), lock_target)
	recoil = 0.15
	gun.fire(true)

func add_missiles(n: int) -> void:
	max_missiles += n
	missiles = max_missiles
	if hud:
		hud.message("MISSILE EXPANSION  (capacity +%d)" % n)

## Ammo from crates and drops: refills up to capacity (no expansion).
func refill_missiles(n: int) -> void:
	missiles = mini(missiles + n, max_missiles)

# ---------------- Morph Ball ----------------
func _toggle_morph() -> void:
	Perf.note("morph")
	lift_t = 0.0
	visor = "combat"
	scan_t = 0.0
	if not morphed:
		morphed = true
		stand_shape.disabled = true
		ball_shape.disabled = false
		ball_yaw = yaw
		ball_cam = global_position + Vector3(0, BALL_R + 0.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, BALL_CAM_H, BALL_CAM_D)
		ball_steering = false
		ball_mesh.visible = true
		lock_target = null
		charging = false
		charge = 0.0
		return
	# Need headroom to stand back up.
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = stand_shape.shape
	q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.95, 0))
	q.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		denied_t = 0.4
		if hud:
			hud.message("No room to stand up")
		return
	morphed = false
	stand_shape.disabled = false
	ball_shape.disabled = true
	ball_mesh.visible = false
	yaw = ball_yaw
	pitch = 0.0

func _ball(delta: float) -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down") + touch_look
	var center := global_position + Vector3(0, BALL_R + 0.3, 0)
	# Manual look (mouse / touch) swings the towed camera round the ball.
	var spin := look.x * 2.5 * delta + mouse_delta.x * MOUSE_SENS
	if spin != 0.0:
		var off := ball_cam - center
		ball_cam = center + off.rotated(Vector3.UP, -spin)
		_ball_cam_yaw(center)
	# Stick steering is read against the camera's current facing every frame. Holding
	# left/right keeps the ball turning for as long as it's held (the towed camera
	# swings round behind it). Rolling toward the camera doesn't turn it, because the
	# camera backs straight up (see _ball_tow), so "back" stays back.
	ball_frame = ball_yaw
	var basis := Basis(Vector3.UP, ball_frame)
	var wish := basis * Vector3(mv.x, 0, mv.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var acc := BALL_ACCEL if is_on_floor() else BALL_ACCEL * 0.4
	if stun_t > 0.0:
		acc = 0.0
	velocity.x = move_toward(velocity.x, wish.x * BALL_SPEED, acc * delta)
	velocity.z = move_toward(velocity.z, wish.z * BALL_SPEED, acc * delta)
	if not is_on_floor():
		velocity.y = maxf(velocity.y - BALL_GRAVITY * delta, -MAX_FALL)
	var hv := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	_ball_tow(delta)
	if hv.length() > 0.05:
		var axis := Vector3.UP.cross(hv.normalized())
		ball_mesh.roll(axis, hv.length() * delta / BALL_R)
	ball_mesh.tick(delta, clampf(hv.length() / BALL_SPEED, 0.0, 1.0))
	# Bombs (fire) and boost (hold jump, release).
	if has_power("bomb") and Input.is_action_just_pressed("fire") and get_tree().get_nodes_in_group("bombs").size() < 3:
		var b := Node3D.new()
		b.set_script(preload("res://scripts/bomb3d.gd"))
		b.player = self
		b.add_to_group("bombs")
		get_parent().add_child(b)
		b.global_position = global_position + Vector3(0, 0.25, 0)
		ball_mesh.pop(0.6)
	if has_power("boost") and Input.is_action_pressed("jump"):
		boost = minf(boost + delta, 1.0)
	if Input.is_action_just_released("jump"):
		if boost > 0.25 and is_on_floor():
			var d := hv.normalized() if hv.length() > 0.5 else basis * Vector3(0, 0, -1)
			velocity += d * (7.0 + 9.0 * boost)
			ball_mesh.pop(boost)
		boost = 0.0

# Towed camera: like a parachute on springy strings tied to the ball. It only
# swings round as far as the ball actually rolls, lags a little, then catches up.
func _ball_tow(delta: float) -> void:
	var center := global_position + Vector3(0, BALL_R + 0.3, 0)
	var off := Vector2(ball_cam.x - center.x, ball_cam.z - center.z)
	var dist := off.length()
	if dist < 0.05:
		off = Vector2(sin(ball_yaw), cos(ball_yaw))
		dist = 0.05
	var want_d := clampf(dist, BALL_CAM_MIN, BALL_CAM_MAX)
	if dist < BALL_CAM_MIN:
		want_d = BALL_CAM_D
	var dir := off / dist
	var want := Vector3(center.x + dir.x * want_d, center.y + BALL_CAM_H, center.z + dir.y * want_d)
	var k := 1.0 - exp(-BALL_CAM_PULL * delta)
	ball_cam.x = lerpf(ball_cam.x, want.x, k)
	ball_cam.z = lerpf(ball_cam.z, want.z, k)
	ball_cam.y = lerpf(ball_cam.y, want.y, 1.0 - exp(-8.0 * delta))
	# Rolling back toward the camera: it backs straight up, rigidly, at whatever speed
	# the ball comes at it. It is never overtaken, so it never flips round and "back"
	# on the stick keeps meaning back on screen.
	var now := Vector2(ball_cam.x - center.x, ball_cam.z - center.z)
	if now.length() < BALL_CAM_MIN:
		var nd := now.normalized() if now.length() > 0.01 else dir
		ball_cam.x = center.x + nd.x * BALL_CAM_MIN
		ball_cam.z = center.z + nd.y * BALL_CAM_MIN
	_ball_cam_yaw(center)

func _ball_cam_yaw(center: Vector3) -> void:
	var to := center - ball_cam
	if Vector2(to.x, to.z).length() > 0.01:
		ball_yaw = atan2(-to.x, -to.z)

# ---------------- visors ----------------
## D-pad left: Scan Visor. D-pad up, or A, goes back to the Combat Visor
## (that A press does not fire). No weapons while scanning, as in Prime.
func _visor_input() -> void:
	if visor == "combat" and has_power("scan") and Input.is_action_just_pressed("visor_scan") and not morphed:
		visor = "scan"
		charging = false
		charge = 0.0
		lock_target = null
		scan_t = 0.0
	elif visor == "scan" and (Input.is_action_just_pressed("visor_combat") or (Input.is_action_just_pressed("fire") and fire_block_t <= 0.0)):
		visor = "combat"
		lock_target = null
		scan_t = 0.0
		fire_block_t = 0.15

## Hold LT on a scannable object; when the bar fills the game pauses and shows
## what was learned. Already-scanned objects scan faster.
func _scan(delta: float) -> void:
	if visor != "scan" or lock_target == null:
		scan_t = 0.0
		if not locking:
			scan_done_on = null
		return
	if lock_target == scan_done_on:
		return
	var g := get_tree().get_first_node_in_group("game")
	var need := SCAN_TIME
	if g and g.scanned.has(lock_target.scan_name):
		need *= 0.3
	scan_t += delta
	if scan_t >= need:
		scan_t = 0.0
		scan_done_on = lock_target
		if g:
			g.scan_complete(lock_target)

func scan_progress() -> float:
	if lock_target == null:
		return 0.0
	var g := get_tree().get_first_node_in_group("game")
	var need := SCAN_TIME * (0.3 if g and g.scanned.has(lock_target.scan_name) else 1.0)
	return clampf(scan_t / need, 0.0, 1.0)

# ---------------- energy ----------------
func body_center() -> Vector3:
	return global_position + Vector3(0, BALL_R if morphed else 0.9, 0)

func hurt(dmg: int, from: Vector3) -> void:
	if hurt_t > 0.0 or dmg <= 0:
		return
	Perf.note("hurt")
	energy = maxi(energy - dmg, 0)
	hurt_t = HURT_INVULN
	stun_t = STUN
	lift_t = 0.0
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.05:
		away = Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	away = away.normalized()
	velocity.x = away.x * KNOCKBACK
	velocity.z = away.z * KNOCKBACK
	velocity.y = maxf(velocity.y, 2.5)
	if hud:
		hud.hurt()
	if energy <= 0:
		energy = max_energy
		global_position = spawn
		velocity = Vector3.ZERO
		if hud:
			hud.message("ENERGY DEPLETED")

func heal(n: int) -> void:
	energy = mini(energy + n, max_energy)

func bomb_jump() -> void:
	velocity.y = 7.6

# ---------------- camera ----------------
func _camera(delta: float) -> void:
	cam_blend = move_toward(cam_blend, 1.0 if morphed else 0.0, delta * 3.5)
	var t := smoothstep(0.0, 1.0, cam_blend)
	land_dip = move_toward(land_dip, 0.0, delta * 0.8)
	var bob_y := sin(bob * 2.0) * 0.035 if is_on_floor() else 0.0
	var eye := global_position + Vector3(0, EYE - land_dip + bob_y, 0)
	var fp := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), eye)
	var center := global_position + Vector3(0, BALL_R + 0.3, 0)
	var want := ball_cam
	var q := PhysicsRayQueryParameters3D.create(center, want)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		want = hit.position + (center - want).normalized() * 0.3
	var tp := fp
	var look := center - want
	# looking_at fails if the camera is straight above/below the ball (or not
	# placed yet): keep the first-person view in that case.
	if look.length() > 0.05 and absf(look.normalized().y) < 0.98:
		tp = Transform3D(Basis(), want).looking_at(center, Vector3.UP)
	cam.global_transform = fp.interpolate_with(tp, t)
	gun.visible = cam_blend < 0.4
	gun.position = Vector3(0.25 + sin(bob) * 0.012, -0.25 + absf(cos(bob)) * 0.01 - land_dip * 0.3, -0.44 + recoil)
