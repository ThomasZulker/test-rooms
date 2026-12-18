class_name Player
extends CharacterBody3D
## The hunter, first person, with Prime 1/2's control model on Tom's button
## layout (A fire, B jump, Y ball, X missile, LT lock/strafe, RT free look,
## right stick beams, D-pad left scan visor). The left stick walks and TURNS;
## hold LT to lock on and circle; hold RT to look around in place.
## Every number lives in T (engine/tweaks.gd) with its source; the rules that
## come from Prime's code are noted where they are applied.
## Keyboard and mouse (and touch) play dual-stick style for desk testing.

## Placeholder beams, selected with the right stick: up, right, down, left.
const BEAMS := [
	{"name": "PULSE", "color": Color(1.0, 0.85, 0.35), "dmg": 1, "speed": 75.0, "r": 0.12, "turn": 0.0},
	{"name": "ARC", "color": Color(0.8, 0.45, 1.0), "dmg": 1, "speed": 60.0, "r": 0.14, "turn": 4.0},
	{"name": "FROST", "color": Color(0.55, 0.9, 1.0), "dmg": 1, "speed": 55.0, "r": 0.14, "turn": 0.0},
	{"name": "EMBER", "color": Color(1.0, 0.4, 0.15), "dmg": 2, "speed": 65.0, "r": 0.16, "turn": 0.0},
]
## Names shown on screen (Claude proposals; none of them is a Metroid name).
const POWER_NAMES := {"pulse": "PULSE BEAM", "arc": "ARC BEAM", "frost": "FROST BEAM", "ember": "EMBER BEAM",
	"charge": "CHARGE BEAM", "missile": "MISSILE LAUNCHER", "morph": "BALL FORM", "bomb": "BALL BOMBS",
	"boost": "BALL BOOST", "scan": "SCAN VISOR", "grapple": "GRAPPLE LINE", "varia": "THERMAL PLATING",
	"deep": "DEEP SUIT", "double_jump": "VAULT BOOTS"}
const ShotScript := preload("res://engine/player/shot.gd")
const BombScript := preload("res://engine/player/bomb.gd")

# ---- view
var yaw := 0.0
var pitch := 0.0
var cam: Camera3D
var gun: Arm3D
var gun_tip_mat: StandardMaterial3D
var muzzle: Node3D
var ball_mesh: BallModel
var stand_shape: CollisionShape3D
var ball_shape: CollisionShape3D
var turn_v := 0.0           # current turn rate, rad/s
var cam_blend := 0.0        # 0 first person .. 1 ball camera
var bob := 0.0
var land_dip := 0.0
var recoil := 0.0
var _shake_amp := 0.0
var _shake_t := 0.0
var _shake_len := 0.0

# ---- state other code reads
var morphed := false
var locking := false          # LT held
var lock_target: Node3D = null
var hover_target: Node3D = null   # what LT would lock on to
var orbit_on := false         # locked on a bare point (the target died): Prime's "carcass orbit"
var orbit_pt := Vector3.ZERO
var _lock_pos := Vector3.ZERO  # where the locked target was last seen
var lock_rigid := false       # the view has finished swinging onto the target
var view_lock := false        # LT pressed during free look: hold that view until LT is released [TOM]
var free_look := false
var visor := "combat"         # "combat" or "scan"
var charge := 0.0
var charging := false
var cooldown := 0.0
var beam := 0
var missiles := 10
var max_missiles := 10
var energy := 99
var max_energy := 99
var tanks := 0
var hurt_t := 0.0             # invincibility left after a hit
var stun_t := 0.0
var dead := false
var cutscene := false         # a cutscene has control: no player input
var fire_block_t := 0.0       # the A press that leaves the scan visor must not fire
var denied_t := 0.0
var boost := 0.0
var grappling := false
var grapple_len := 0.0          # the line's length while swinging
var grapple_axis := Vector3.FORWARD   # level unit vector: the way the swing carries you (from where you latched, past the point)
var grapple_amp := 0.0          # how far the swing goes each side of straight down (radians)
var grapple_t := 0.0            # seconds on the line
var grapple_ph := 0.0           # where in the swing you joined it (radians of phase; 0 = the near end)
var _grapple_from := Vector3.ZERO     # where the eye was when the line latched: the pull starts here
var _grapple_pull := 0.0        # seconds the pull onto the swing takes
var _grapple_off := 0.0         # seconds the swing has been blocked by something solid
var _grapple_cool := 0.0        # after letting go: seconds before the same point takes the line again
var _grapple_last: Node3D = null
var _flung := false             # in the air after letting go of the line: the throw is kept until you land
var water: Node = null        # the water volume we are in (set by it)
var spawn := Vector3.ZERO
var hud: Node
## Suit abilities. Story takes some away and gives them back.
var powers := {"pulse": true, "arc": true, "frost": true, "ember": true, "charge": true,
	"missile": true, "morph": true, "bomb": true, "boost": true, "scan": true, "grapple": true, "varia": true,
	"deep": false, "double_jump": false}

# ---- internals
var dash_t := 0.0
var dash_vel := Vector3.ZERO
var lock_r := 0.0             # circle-strafe radius: kept while only strafing
var coyote := 0.0
var jump_buffer := 0.0
var lift_t := 0.0             # time left in the jump's lift-off phase
var jump_held := false
var _air_jumps := 0
var _prev_lock: Node3D = null
var _prev_lock_t := 0.0
var _seek_t := 0.0             # until the next look for a target while LT is held with none
var scan_done_on: Node3D      # object just scanned: LT must be released before scanning again
var _scan_obj: Node3D
var ball_yaw := 0.0           # heading of the camera->ball line (derived from ball_cam)
var ball_cam := Vector3.ZERO  # towed morph-ball camera position (world)
var mouse_delta := Vector2.ZERO
var touch_look := Vector2.ZERO
var _rope: MeshInstance3D

func _ready() -> void:
	add_to_group("player")
	spawn = global_position
	energy = T.base_energy
	max_energy = T.base_energy
	stand_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = T.radius
	cap.height = T.height
	stand_shape.shape = cap
	stand_shape.position.y = T.height / 2.0
	add_child(stand_shape)
	ball_shape = CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = T.ball_radius
	ball_shape.shape = sph
	ball_shape.position.y = T.ball_radius
	ball_shape.disabled = true
	add_child(ball_shape)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)

	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = T.fov
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), eye_pos())

	# Arm cannon (scripts/arm3d.gd), parented to the camera.
	gun_tip_mat = Util.glow(Color(0.4, 0.9, 1.0), 1.0)
	gun = Arm3D.new(gun_tip_mat)
	gun.position = Vector3(0.25, -0.25, -0.44)
	gun.rotation.y = 0.07          # angled slightly in toward the reticle
	gun.scale = Vector3.ONE * 0.85
	cam.add_child(gun)
	muzzle = gun.muzzle
	gun_tip_mat.albedo_color = BEAMS[0].color
	gun_tip_mat.emission = BEAMS[0].color

	# Morph ball model (scripts/ball_model3d.gd).
	ball_mesh = BallModel.new(T.ball_radius)
	ball_mesh.position.y = T.ball_radius
	ball_mesh.visible = false
	add_child(ball_mesh)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not Controls.touch_active:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			mouse_delta += event.relative
	if event is InputEventMouseButton and event.pressed and not Controls.touch_active:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- small API
func eye_pos() -> Vector3:
	return global_position + Vector3(0, T.eye, 0)

func body_center() -> Vector3:
	return global_position + Vector3(0, T.ball_radius if morphed else T.height / 2.0, 0)

## Where to aim at a target: its aim_pos() if it has one (doors, turrets), else its origin.
func tpos(t: Node3D) -> Vector3:
	return t.aim_pos() if t.has_method("aim_pos") else t.global_position

func classic() -> bool:
	return Controls.classic_3d and Controls.using_pad

func has_power(p: String) -> bool:
	return powers.get(p, false)

## Switch an ability on/off; notify shows "X ONLINE" / "X OFFLINE" on the HUD.
func set_power(p: String, on: bool, notify := true) -> void:
	powers[p] = on
	if not on:
		if p == BEAMS[beam].name.to_lower():
			_set_beam(0, false)
		if p == "morph" and morphed:
			_toggle_morph()
		if p == "scan" and visor == "scan":
			visor = "combat"
	if notify and hud:
		hud.message("%s %s" % [POWER_NAMES.get(p, p.to_upper()), "ONLINE" if on else "OFFLINE"])

func in_water() -> bool:
	return water != null and is_instance_valid(water)

## Slowed by water: in it, without the Deep Suit.
func wading() -> bool:
	return in_water() and not has_power("deep")

## The locked / candidate target, or null. Screens must use these (a target
## can be freed between a physics tick and the next draw).
func locked() -> Node3D:
	return lock_target if is_instance_valid(lock_target) else null

func hovered() -> Node3D:
	return hover_target if is_instance_valid(hover_target) else null

func clear_targets() -> void:
	lock_target = null
	hover_target = null
	orbit_on = false
	lock_rigid = false
	_scan_obj = null
	grappling = false

func reset_camera() -> void:
	turn_v = 0.0
	if morphed:
		ball_yaw = yaw
		ball_cam = global_position + Vector3(0, T.ball_radius + 0.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, T.ball_cam_height, T.ball_cam_dist)

func add_shake(strength: float, seconds: float) -> void:
	if strength >= _shake_amp * (_shake_t / maxf(_shake_len, 0.01)):
		_shake_amp = strength
		_shake_t = seconds
		_shake_len = seconds

func warm_mats() -> Array:
	var out: Array = []
	out.append_array(gun.mats)
	out.append_array(ball_mesh.mats)
	for b in BEAMS:
		out.append(BeamFX.mat(b.color))
		out.append(BeamFX.mat(b.color, "streak"))
	return out

func to_save() -> Dictionary:
	return {"energy": energy, "max_energy": max_energy, "tanks": tanks, "missiles": missiles,
		"max_missiles": max_missiles, "powers": powers.duplicate(), "beam": beam}

func from_save(d: Dictionary) -> void:
	energy = int(d.get("energy", energy))
	max_energy = int(d.get("max_energy", max_energy))
	tanks = int(d.get("tanks", 0))
	missiles = int(d.get("missiles", missiles))
	max_missiles = int(d.get("max_missiles", max_missiles))
	var pw: Dictionary = d.get("powers", {})
	for k in pw:
		powers[k] = bool(pw[k])
	if cam:
		_set_beam(int(d.get("beam", 0)) if has_power(BEAMS[int(d.get("beam", 0)) % 4].name.to_lower()) else 0, false)

# ---------------------------------------------------------------- frame
func _physics_process(delta: float) -> void:
	if cutscene or dead:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = maxf(velocity.y - 30.0 * delta, -T.max_fall) if not is_on_floor() else 0.0
		move_and_slide()
		locking = false
		lock_target = null
		hover_target = null
		orbit_on = false
		charging = false
		charge = 0.0
		mouse_delta = Vector2.ZERO
		touch_look = Vector2.ZERO
		return
	cooldown -= delta
	denied_t -= delta
	hurt_t -= delta
	stun_t -= delta
	fire_block_t -= delta
	_prev_lock_t -= delta
	_visor_input()
	if Input.is_action_just_pressed("morph") and (morphed or has_power("morph")):
		_toggle_morph()
	if morphed:
		_ball(delta)
	else:
		_stand(delta)
	mouse_delta = Vector2.ZERO
	touch_look = Vector2.ZERO

func _process(delta: float) -> void:
	# Targets can be freed between physics ticks; the HUD must never see a dead reference.
	if lock_target != null and not is_instance_valid(lock_target):
		lock_target = null
		if locking and visor == "combat" and not morphed:
			orbit_on = true
			orbit_pt = _lock_pos
	if hover_target != null and not is_instance_valid(hover_target):
		hover_target = null
	_camera(delta)
	_draw_rope()

# ---------------------------------------------------------------- on foot
func _stand(delta: float) -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down") + touch_look
	var pad := classic()
	var rt := Input.is_action_pressed("free_aim") and pad
	var was_locking := locking
	locking = Input.is_action_pressed("lock")

	# ---- lock-on (Prime: "orbit")
	if locking and not was_locking:
		# LT locks on to what is in the zone, also while free-looking (that is
		# how you reach a target high up). With nothing there, LT during free
		# look holds the view where it is until LT is released [TOM].
		var found := Targeting.pick(self, visor == "scan", _prev_lock if _prev_lock_t > 0.0 and is_instance_valid(_prev_lock) else null)
		view_lock = rt and found == null
		if not view_lock:
			_set_lock(found)
		_seek_t = T.lock_seek_every
	if not locking:
		if lock_target:
			_prev_lock = lock_target
			_prev_lock_t = 0.6
		view_lock = false
		lock_target = null
		orbit_on = false
		lock_rigid = false
	_check_lock()
	# LT held with nothing locked: take the first target that comes into the
	# zone, so a lock does not depend on pressing at the exact moment [PICK].
	if locking and lock_target == null and not orbit_on and not view_lock and T.lock_seek_every > 0.0:
		_seek_t -= delta
		if _seek_t <= 0.0:
			_seek_t = T.lock_seek_every
			var late := Targeting.pick(self, visor == "scan")
			if late and late != scan_done_on:
				_set_lock(late)
	hover_target = null if (lock_target or orbit_on or view_lock) else Targeting.pick(self, visor == "scan")
	_scan(delta)
	free_look = rt and not locking

	var strafe := 0.0
	# Full walking speed from walk_full_at of the stick's travel: steering while
	# walking (stick forward and a little to one side) must not slow you [TOM].
	var fwd := clampf(-mv.y / T.walk_full_at, -1.0, 1.0)
	var turn_want := 0.0
	var hv := Vector2(velocity.x, velocity.z)
	if lock_target and grappling:
		# On the line: look the way the swing carries you (not up at the
		# anchor), on the way out and on the way back, so the far side stays
		# in view and you land facing forward when you let go.
		yaw = lerp_angle(yaw, atan2(-grapple_axis.x, -grapple_axis.z), 1.0 - exp(-6.0 * delta))
		pitch = lerpf(pitch, 0.1, 1.0 - exp(-5.0 * delta))
	elif lock_target or orbit_on:
		var tp := tpos(lock_target) if lock_target else orbit_pt
		_face(tp, delta)
		strafe = mv.x
		# Circle-strafe (Prime: "as long as you remain locked-on, you will turn in
		# circles around your target"): strafing alone keeps the same distance;
		# walking forward/back changes it.
		var to := tp - eye_pos()
		var r := Vector2(to.x, to.z).length()
		if absf(fwd) > 0.2 or lock_r <= 0.0:
			lock_r = r
		elif absf(strafe) > 0.2 and r > 0.5:
			fwd += clampf((r - lock_r) * 1.5, -0.6, 0.6)
	elif locking:
		strafe = mv.x
		if not view_lock:
			pitch = move_toward(pitch, 0.0, T.look_return * delta)
	elif free_look:
		# Prime's free look: the stick sets a target ANGLE, not a speed. The
		# view eases toward it and, with the stick relaxed, eases back to the
		# horizon by itself. Left/right turns the body.
		turn_want = -mv.x * T.free_look_turn
		var up := clampf(mv.y / T.look_full_at, -1.0, 1.0) * (1.0 if Controls.invert_y else -1.0)
		var held := absf(mv.y) >= 0.1 or absf(mv.x) >= 0.1
		var target := up * deg_to_rad(T.look_max_deg)
		if T.look_fire_recentres and Input.is_action_pressed("fire"):
			target = 0.0
		pitch = Targeting.ease_angle(pitch, target, deg_to_rad(T.look_speed_deg if held else T.look_snap_deg) * delta)
		fwd = 0.0
	elif pad:
		turn_want = -mv.x * absf(mv.x) * T.turn_speed
		# Letting go of RT levels the view again, quickly but not in one frame [TOM].
		if look.length() < 0.1 and mouse_delta == Vector2.ZERO:
			pitch = move_toward(pitch, 0.0, T.look_return * delta)
	else:
		strafe = mv.x
	turn_v = move_toward(turn_v, turn_want, T.turn_accel * delta)
	yaw += turn_v * delta
	if not (lock_target or orbit_on):
		lock_r = 0.0
		yaw -= look.x * 3.0 * delta
		pitch -= look.y * 2.25 * delta
		yaw -= mouse_delta.x * T.mouse_sens
		pitch -= mouse_delta.y * T.mouse_sens
	pitch = clampf(pitch, -T.pitch_limit, T.pitch_limit)

	# ---- moving
	var wet := wading()
	var basis := Basis(Vector3.UP, yaw)
	var wish := basis * Vector3(strafe, 0, -fwd)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var on_floor := is_on_floor()
	var speed: float = T.water_walk if wet else T.walk_speed
	var acc: float = (T.water_accel if wet else T.walk_accel) if on_floor else (T.water_air_accel if wet else T.air_accel)
	if stun_t > 0.0:
		acc = 0.0
	if free_look and not on_floor:
		acc = 0.0   # RT in mid-air keeps the jump's momentum (as in Prime), so you can aim while platforming
	# Grapple line (Prime's rules, docs/PRIME_REFERENCE.md "Grapple"): hold LT
	# on a grapple point in range, standing or in the air, and the line fires.
	# No jump is needed [DECOMP: nothing in the grapple code asks whether the
	# hunter is on the ground; TOM, playtest v29: having to jump while locking
	# "just didn't work"].
	_grapple_cool = maxf(_grapple_cool - delta, 0.0)
	var gp: Node3D = lock_target if lock_target and lock_target.has_method("grapple_point") else null
	if grappling and gp == null:
		_grapple_end(not locking)       # LT let go: jump off. The lock was lost another way (line of sight): just drop.
	elif not grappling and gp and _can_grapple(gp):
		_grapple_begin(gp)
	if grappling:
		_grapple_move(gp, mv, delta)
		_weapons(delta)
		return
	if on_floor or wet:
		_flung = false
	if _flung:
		# Thrown off the grapple line: the throw is not braked in the air. The
		# stick steers it, and cannot push it faster than it already is.
		var hv2 := Vector2(velocity.x, velocity.z)
		var top := maxf(hv2.length(), speed)
		hv2 = (hv2 + Vector2(wish.x, wish.z) * (acc * 0.5 * delta)).limit_length(top)
		velocity.x = hv2.x
		velocity.z = hv2.y
	else:
		velocity.x = move_toward(velocity.x, wish.x * speed, acc * delta)
		velocity.z = move_toward(velocity.z, wish.z * speed, acc * delta)
	if in_water() and water.get("current") is Vector3:
		var push: Vector3 = water.current * (0.35 if has_power("deep") else 1.0)
		velocity.x += push.x * delta
		velocity.z += push.z * delta
	if dash_t > 0.0:
		dash_t -= delta
		velocity.x = dash_vel.x
		velocity.z = dash_vel.z
	if on_floor:
		coyote = T.coyote
		_air_jumps = 0
	else:
		coyote -= delta
	var grav: float = T.water_gravity if wet else T.gravity
	var fall_cap: float = T.water_max_fall if wet else T.max_fall
	var j_min: float = T.water_jump_min if wet else T.jump_min_v
	var j_max: float = T.water_jump_max if wet else T.jump_max_v
	if lift_t > 0.0 and not Input.is_action_pressed("jump"):
		lift_t = 0.0   # B released: stop lifting, gravity takes over
	if lift_t > 0.0:
		lift_t -= delta
		velocity.y = minf(velocity.y + (j_max - j_min) / T.jump_lift_time * delta, j_max)
		if is_on_ceiling() or velocity.y >= j_max:
			lift_t = 0.0
	elif not on_floor:
		velocity.y = maxf(velocity.y - grav * delta, -fall_cap)
	jump_held = Input.is_action_pressed("jump")
	jump_buffer -= delta
	if Input.is_action_just_pressed("jump"):
		jump_buffer = T.jump_buffer
	var can_air_jump := not on_floor and coyote <= 0.0 and has_power("double_jump") and _air_jumps < 1
	if jump_buffer > 0.0 and (coyote > 0.0 or can_air_jump):
		jump_buffer = 0.0
		if coyote <= 0.0:
			_air_jumps += 1
		coyote = 0.0
		if locking and absf(mv.x) > T.dash_stick and not view_lock and on_floor:
			# Lock-on dash: a quick sideways hop.
			dash_vel = basis * Vector3(signf(mv.x), 0, 0) * T.dash_speed
			dash_t = T.dash_time
			velocity.y = T.dash_hop
			Perf.note("dash")
		else:
			velocity.y = maxf(velocity.y, j_min)
			lift_t = T.jump_lift_time
			Perf.note("jump")
	var vy := velocity.y
	var pre := global_position
	move_and_slide()
	if on_floor and wish.length() > 0.2 and dash_t <= 0.0:
		_step_up(pre, wish, speed, delta)
	if is_on_floor() and not on_floor:
		land_dip = clampf(-vy * 0.012, 0.0, 0.2)
		if vy < -24.0:
			add_shake(0.12, 0.3)   # a hard landing rattles the view (Prime shakes after a long drop)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 0.5:
		bob += delta * TAU / T.bob_period * clampf(hspeed / T.walk_speed, 0.3, 1.2)

	_weapons(delta)

# ---------------------------------------------------------------- grapple line
## Whether LT on this grapple point fires the line now.
func _can_grapple(gp: Node3D) -> bool:
	if not has_power("grapple") or morphed or visor != "combat" or stun_t > 0.0:
		return false
	if _grapple_cool > 0.0 and gp == _grapple_last:
		return false
	var to: Vector3 = gp.grapple_point() - eye_pos()
	if to.length() > T.grapple_range:
		return false
	# [DECOMP] the point must be more than 2 units away measured on the level:
	# from right underneath there is no way to swing.
	return Vector2(to.x, to.z).length() > T.grapple_min_flat

## The line latches. The swing is a pendulum drawn by the engine, not left to
## the physics: its plane runs from where you are through the point, its
## length is T.grapple_len or as much of that as the space allows
## (_grapple_fit). You are pulled onto it at your own distance out from the
## point, already moving outward, and it swings a little further out on the
## far side than where you joined (never less than T.grapple_amp_min), so a
## late or a close latch still carries across.
## [DECOMP: pulled onto the swing, a pendulum on a fixed period, the stick
## turns its plane. P2DATA: length 10, period 3.3 s. The amplitude rule and
## the pull are ours: that part of Prime's code was not read.]
func _grapple_begin(gp: Node3D) -> void:
	var a: Vector3 = gp.grapple_point()
	var e := eye_pos()
	var to := a - e
	var flat := Vector3(to.x, 0.0, to.z)
	grapple_axis = flat.normalized()
	# The line is let out as far as the space allows, whatever way you latched
	# (standing, walking off an edge, late in a jump), so one point always
	# gives the same swing from the same side.
	var amax := deg_to_rad(T.grapple_amp_max)
	grapple_amp = amax
	grapple_len = _grapple_fit(a, gp, T.grapple_len, flat.length())
	# You join it at your own distance out from the point (at its near end if
	# you are further out than that), already moving outward.
	var out := asin(clampf(flat.length() / grapple_len, 0.0, sin(amax)))
	grapple_amp = clampf(out + deg_to_rad(T.grapple_amp_gain), deg_to_rad(T.grapple_amp_min), amax)
	grapple_ph = acos(clampf(out / grapple_amp, 0.0, 1.0))
	grapple_t = 0.0
	_grapple_from = e
	_grapple_pull = clampf(e.distance_to(_grapple_at(a, 0.0)) / T.grapple_pull_speed, T.grapple_pull_min, T.grapple_pull_max)
	_grapple_off = 0.0
	_grapple_last = gp
	grappling = true
	lift_t = 0.0
	dash_t = 0.0
	jump_buffer = 0.0
	Perf.note("grapple")

## The longest line, up to len, whose whole swing fits the space it hangs in:
## nothing cuts the line between the point and you anywhere on the swing, and
## your feet stay T.grapple_clear above whatever is under it (the ledge you
## left, the ledge you are going to, the floor of the gap, a platform in it).
## So from the ground the line lifts you off it, a swing between two ledges
## of one height stays above them, and a swing from a high walkway down to a
## low deck is let out all the way [PICK].
func _grapple_fit(a: Vector3, gp: Node3D, len: float, own_flat: float) -> float:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	if gp is CollisionObject3D:
		ex.append(gp.get_rid())
	var body: float = T.eye + T.grapple_clear
	for _pass in 8:
		var worst := 0.0
		for i in 18:
			# 17 places along the swing, and the place you will join it.
			var th := grapple_amp * (i / 8.0 - 1.0) if i < 17 else -asin(clampf(own_flat / len, 0.0, sin(grapple_amp)))
			var dir := grapple_axis * sin(th) + Vector3.DOWN * cos(th)
			var e := a + dir * len
			# The line: from just clear of the point's mounting out to the eye.
			var q := PhysicsRayQueryParameters3D.create(a + dir * 0.6, e)
			q.exclude = ex
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				worst = maxf(worst, len - a.distance_to(hit.position) + 0.5)
				continue
			# The body under the eye.
			q = PhysicsRayQueryParameters3D.create(e, e + Vector3.DOWN * body)
			q.exclude = ex
			hit = space.intersect_ray(q)
			if not hit.is_empty():
				worst = maxf(worst, (body - (e.y - hit.position.y)) / maxf(cos(th), 0.3) + 0.02)
		if worst <= 0.0:
			break
		len -= worst
		if len <= T.grapple_len_min:
			return T.grapple_len_min
	return len

## Where the eye is on the swing t seconds after latching.
func _grapple_at(anchor: Vector3, t: float) -> Vector3:
	var th := -grapple_amp * cos(TAU * t / T.grapple_period + grapple_ph)
	return anchor + grapple_axis * (sin(th) * grapple_len) + Vector3(0, -cos(th) * grapple_len, 0)

func _grapple_move(gp: Node3D, mv: Vector2, delta: float) -> void:
	var a: Vector3 = gp.grapple_point()
	grapple_t += delta
	# The stick turns the plane of the swing round the point [DECOMP].
	if absf(mv.x) > 0.15:
		grapple_axis = grapple_axis.rotated(Vector3.UP, -mv.x * T.grapple_turn * delta)
	var want := _grapple_at(a, grapple_t)
	if grapple_t < _grapple_pull:
		want = _grapple_from.lerp(want, smoothstep(0.0, 1.0, grapple_t / _grapple_pull))
	# Carried there as a velocity, so walls and floors still stop the body.
	velocity = ((want - eye_pos()) / delta).limit_length(T.grapple_max_speed)
	move_and_slide()
	if grapple_t <= _grapple_pull:
		return
	# Feet on a floor on the far half of the swing: you have landed.
	if is_on_floor() and grapple_swing() > 0.3:
		lock_target = null
		_grapple_end(false)
		return
	# Something solid in the way (a moving platform, a step): the line takes
	# itself in to lift you over it, and only lets go if that does not help.
	if eye_pos().distance_to(want) > 0.35 or is_on_floor():
		grapple_len = maxf(grapple_len - T.grapple_reel * delta, T.grapple_len_min)
		_grapple_off += delta
		if _grapple_off > 0.8:
			lock_target = null
			_grapple_end(false)
	else:
		_grapple_off = 0.0

## Where you are on the swing: -1 the near end, 0 the bottom, +1 the far end.
func grapple_swing() -> float:
	return -cos(TAU * grapple_t / T.grapple_period + grapple_ph) if grappling else 0.0

## How fast the swing is turning, radians a second (+ = outward).
func grapple_rate() -> float:
	return grapple_amp * TAU / T.grapple_period * sin(TAU * grapple_t / T.grapple_period + grapple_ph) if grappling else 0.0

## Off the line. jump: let go on purpose, so you leave with the swing's speed
## and at least a push along it and upward [DECOMP: releasing gives a jump
## impulse along the swing; P2DATA jump force 13, used here as the size of
## that push].
func _grapple_end(jump: bool) -> void:
	if not grappling:
		return
	grappling = false
	_grapple_cool = T.grapple_release
	var w := TAU / T.grapple_period
	var th := -grapple_amp * cos(w * grapple_t + grapple_ph)
	var rate := grapple_amp * w * sin(w * grapple_t + grapple_ph)   # radians a second, + = outward
	var along := grapple_axis * cos(th) + Vector3.UP * sin(th)   # the way the swing moves when rate > 0
	var v := along * (rate * grapple_len)
	if grapple_t < _grapple_pull:
		v = velocity.limit_length(T.walk_speed)                   # still being pulled in: no swing to leave with
	elif jump:
		# The push tops the swing's own speed up to a least speed along and
		# up; it is not added on top of a fast swing. So letting go carries
		# you about as far whenever you do it [PICK; added on top, a let-go
		# in mid swing threw you 9 m into the far wall of the first real room].
		var side := signf(rate) if absf(rate) > 0.15 else signf(th)
		var fwd := v.dot(grapple_axis) * side
		var least: float = T.grapple_jump * T.grapple_jump_fwd
		if fwd < least:
			v += grapple_axis * (side * (least - fwd))
		v.y = maxf(v.y, T.grapple_jump * T.grapple_jump_up)
	# The throw is capped on the level, so letting go at the bottom of a long
	# swing does not fire you across the room.
	var flat_v := Vector2(v.x, v.z).limit_length(T.grapple_throw_max)
	velocity = Vector3(flat_v.x, v.y, flat_v.y)
	coyote = 0.0
	_flung = true
	Perf.note("grapple off")

## Walk up a low ledge instead of stopping dead against it.
func _step_up(pre: Vector3, wish: Vector3, speed: float, delta: float) -> void:
	if not is_on_wall():
		return
	var moved := global_position - pre
	moved.y = 0.0
	var want := wish * speed * delta
	if moved.length() > want.length() * 0.6:
		return
	var up := Vector3(0, T.step_up, 0)
	var xf := global_transform
	if test_move(xf, up):
		return
	xf.origin += up
	var ahead := wish.normalized() * maxf(want.length(), 0.08)
	if test_move(xf, ahead):
		return
	xf.origin += ahead
	var col := KinematicCollision3D.new()
	if not test_move(xf, -up * 1.05, col):
		return
	if col.get_normal().y < cos(floor_max_angle):
		return
	global_position = xf.origin + col.get_travel()
	velocity.y = 0.0

func _weapons(delta: float) -> void:
	# Beam: tap to fire, hold to charge.
	var can_fire := visor == "combat" and fire_block_t <= 0.0
	if can_fire and Input.is_action_just_pressed("fire"):
		if cooldown <= 0.0:
			_shoot(false)
		charging = true
		charge = 0.0
	if charging and has_power("charge") and Input.is_action_pressed("fire"):
		charge = minf(charge + delta, T.charge_time)
	if Input.is_action_just_released("fire"):
		if charge >= T.charge_time:
			_shoot(true)
		charging = false
		charge = 0.0
	if can_fire and has_power("missile") and Input.is_action_just_pressed("missile"):
		_missile()
	for i in 4:
		if Input.is_action_just_pressed(["beam_up", "beam_right", "beam_down", "beam_left"][i]) and i != beam and has_power(BEAMS[i].name.to_lower()):
			_set_beam(i, true)
	gun_tip_mat.emission_energy_multiplier = 1.0 + 5.0 * (charge / T.charge_time)
	gun.tick(delta, clampf(charge / T.charge_time, 0.0, 1.0))
	recoil = move_toward(recoil, 0.0, delta * 0.6)

func _set_beam(i: int, show: bool) -> void:
	beam = i
	charge = 0.0
	charging = false
	gun_tip_mat.albedo_color = BEAMS[i].color
	gun_tip_mat.emission = BEAMS[i].color
	ball_mesh.set_color(BEAMS[i].color)
	if show:
		Util.flash(get_parent(), muzzle.global_position, BEAMS[i].color, 0.4, 0.15)
		gun.switch_beam()

# ---------------------------------------------------------------- lock-on
func _set_lock(t: Node3D) -> void:
	lock_target = t
	if t:
		_lock_pos = tpos(t)
	orbit_on = false
	lock_rigid = false
	lock_r = 0.0

## Keep, degrade or drop the lock (Prime's rules).
func _check_lock() -> void:
	if not locking or lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_lockable():
		# The target died: keep circling the spot until LT is released ("carcass orbit").
		if visor == "combat":
			orbit_pt = _lock_pos
			orbit_on = true
		lock_target = null
		return
	var p := tpos(lock_target)
	_lock_pos = p
	var d := p.distance_to(eye_pos())
	if d > T.lock_range * 1.15:
		lock_target = null
		return
	# A combat lock survives the target going behind cover; a scan or a
	# grapple needs a clear line.
	if (visor == "scan" or lock_target.has_method("grapple_point")) and not Targeting.sees(self, lock_target, p):
		lock_target = null          # a line that is out goes with it (_stand sees the lock gone)

## Swing the view onto a point at a fixed rate, then hold it rigidly (Prime).
func _face(tp: Vector3, delta: float) -> void:
	var to := tp - eye_pos()
	var flat := Vector2(to.x, to.z).length()
	if flat < 0.3:
		return
	var lim := deg_to_rad(T.lock_max_elev_deg)
	var want_yaw := atan2(-to.x, -to.z)
	var want_pitch := clampf(atan2(to.y, flat), -lim, lim)
	if lock_rigid:
		yaw = want_yaw
		pitch = want_pitch
		return
	var dy := wrapf(want_yaw - yaw, -PI, PI)
	var dp := want_pitch - pitch
	var ang := sqrt(dy * dy + dp * dp)
	var step := deg_to_rad(T.lock_cam_speed_deg) * delta
	if ang <= step or ang < 0.014:
		yaw = want_yaw
		pitch = want_pitch
		lock_rigid = true
	else:
		yaw += dy / ang * step
		pitch += dp / ang * step

# ---------------------------------------------------------------- shooting
## Where to aim so a shot of the given speed meets the locked target (leads moving targets).
func _lead_point(from: Vector3, speed: float, t: Node3D) -> Vector3:
	var p: Vector3 = tpos(t)
	var v: Vector3 = t.vel if "vel" in t else Vector3.ZERO
	var d := p - from
	var a := v.dot(v) - speed * speed
	var b := 2.0 * v.dot(d)
	var c := d.dot(d)
	var tt := d.length() / speed
	if absf(a) > 0.001:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var s := sqrt(disc)
			var t1 := (-b - s) / (2.0 * a)
			var t2 := (-b + s) / (2.0 * a)
			tt = minf(t1, t2) if minf(t1, t2) > 0.0 else maxf(t1, t2)
			tt = maxf(tt, 0.0)
	return p + v * tt

## The unlocked shot bends a few degrees to a target near the reticle (Prime's aim assist).
func _assist_target() -> Node3D:
	if T.aim_assist_deg <= 0.0:
		return null
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var best: Node3D = null
	var best_a := deg_to_rad(T.aim_assist_deg)
	for t in get_tree().get_nodes_in_group("lockable"):
		if not (t is Node3D) or not t.is_visible_in_tree() or not t.can_process() or not t.is_lockable():
			continue
		var to: Vector3 = tpos(t) - eye
		if to.length() > T.lock_range:
			continue
		var a := fwd.angle_to(to)
		if a < best_a and Targeting.sees(self, t, tpos(t)):
			best_a = a
			best = t
	return best

func _aim_dir(from: Vector3, speed := 60.0) -> Vector3:
	if lock_target:
		return (_lead_point(from, speed, lock_target) - from).normalized()
	var near := _assist_target()
	if near:
		return (_lead_point(from, speed, near) - from).normalized()
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(eye, eye + fwd * 200.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var point: Vector3 = hit.position if hit else eye + fwd * 200.0
	if point.distance_to(from) < 1.0:
		return fwd
	return (point - from).normalized()

func _spawn_shot(kind: String, dmg: int, radius: float, speed: float, color: Color, homing: Node3D, turn := 6.0, charged := false) -> Node3D:
	var p := Node3D.new()
	p.set_script(ShotScript)
	var from := muzzle.global_position
	p.dir = _aim_dir(from, speed)
	p.kind = kind
	p.dmg = dmg
	p.speed = speed
	p.color = color
	p.homing = homing
	p.turn = turn
	p.charged = charged
	p.source = self
	p.exclude.append(get_rid())
	Game.inst.world.fx.add_child(p)
	p.global_position = from
	p.setup(radius)
	BeamFX.muzzle(muzzle, color, clampf(radius * 4.0, 0.35, 1.2))
	return p

func _shoot(charged: bool) -> void:
	Perf.note("charged shot" if charged else "shot")
	cooldown = T.fire_cooldown
	var b: Dictionary = BEAMS[beam]
	var kind: String = b.name.to_lower()
	if charged:
		_spawn_shot(kind, b.dmg * 4, b.r * 2.6, b.speed * 0.85, b.color, lock_target, 6.0, true)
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
	_spawn_shot("missile", 3, 0.14, T.missile_speed, Color(1.0, 0.45, 0.2), lock_target)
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

func add_energy_tank() -> void:
	tanks += 1
	max_energy = T.base_energy + tanks * T.tank_energy
	energy = max_energy
	if hud:
		hud.message("ENERGY TANK  (capacity %d)" % max_energy)

## The line itself, from the arm cannon to the point. Drawn once per shown
## frame, after the camera is placed: the cannon rides on the camera, so its
## place is only right then (drawn in the physics step it trailed a frame
## behind, and at low frame rates started behind the view).
func _draw_rope() -> void:
	var on := grappling and not morphed and is_instance_valid(lock_target) and lock_target.has_method("grapple_point")
	if _rope == null:
		if not on:
			return
		_rope = BeamFX.sprite(self, Color(0.45, 0.85, 1.0), 1.0, "beam")
		_rope.top_level = true
	_rope.visible = on
	if not on:
		return
	var anchor: Vector3 = lock_target.grapple_point()
	var a := muzzle.global_position
	var len := a.distance_to(anchor)
	if len < 0.05:
		return
	var xf := Transform3D(Basis(), (a + anchor) / 2.0).looking_at(anchor, Vector3.UP if absf((anchor - a).normalized().y) < 0.95 else Vector3.RIGHT)
	_rope.global_transform = xf.scaled_local(Vector3(0.14, 0.14, len))

# ---------------------------------------------------------------- Morph Ball
func _toggle_morph() -> void:
	Perf.note("morph")
	lift_t = 0.0
	visor = "combat"
	_scan_obj = null
	if not morphed:
		morphed = true
		stand_shape.disabled = true
		ball_shape.disabled = false
		ball_yaw = yaw
		ball_cam = global_position + Vector3(0, T.ball_radius + 0.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, T.ball_cam_height, T.ball_cam_dist)
		ball_mesh.visible = true
		clear_targets()
		locking = false
		free_look = false
		charging = false
		charge = 0.0
		turn_v = 0.0
		return
	# Need headroom to stand back up.
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = stand_shape.shape
	q.transform = Transform3D(Basis(), global_position + Vector3(0, T.height / 2.0 + 0.05, 0))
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
	boost = 0.0

func _ball(delta: float) -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down") + touch_look
	var center := global_position + Vector3(0, T.ball_radius + 0.3, 0)
	# Manual look (mouse / touch) swings the towed camera round the ball.
	var spin := look.x * 2.5 * delta + mouse_delta.x * T.mouse_sens
	if spin != 0.0:
		var off := ball_cam - center
		ball_cam = center + off.rotated(Vector3.UP, -spin)
		_ball_cam_yaw(center)
	# Stick steering is read against the camera's current facing every frame. Holding
	# left/right keeps the ball turning for as long as it's held (the towed camera
	# swings round behind it). Rolling toward the camera doesn't turn it, because the
	# camera backs straight up (see _ball_tow), so "back" stays back. [TOM v10]
	var basis := Basis(Vector3.UP, ball_yaw)
	var wish := basis * Vector3(mv.x, 0, mv.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var wet := wading()
	var top: float = T.water_ball_speed if wet else T.ball_speed
	var acc: float = T.ball_accel if is_on_floor() else T.ball_accel * 0.4
	if stun_t > 0.0:
		acc = 0.0
	velocity.x = move_toward(velocity.x, wish.x * top, acc * delta)
	velocity.z = move_toward(velocity.z, wish.z * top, acc * delta)
	if in_water() and water.get("current") is Vector3:
		var push: Vector3 = water.current * (0.35 if has_power("deep") else 1.0)
		velocity.x += push.x * delta
		velocity.z += push.z * delta
	if not is_on_floor():
		velocity.y = maxf(velocity.y - (T.water_gravity if wet else T.ball_gravity) * delta, -(T.water_max_fall if wet else T.max_fall))
	var hv := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	_ball_tow(delta)
	if hv.length() > 0.05:
		var axis := Vector3.UP.cross(hv.normalized())
		ball_mesh.roll(axis, hv.length() * delta / T.ball_radius)
	ball_mesh.tick(delta, clampf(hv.length() / T.ball_speed, 0.0, 1.0))
	# Bombs (fire) and boost (hold jump, release).
	if has_power("bomb") and Input.is_action_just_pressed("fire") and fire_block_t <= 0.0 and get_tree().get_nodes_in_group("bombs").size() < T.bomb_max:
		var b := Node3D.new()
		b.set_script(BombScript)
		b.player = self
		b.add_to_group("bombs")
		Game.inst.world.fx.add_child(b)
		b.global_position = global_position + Vector3(0, 0.25, 0)
		ball_mesh.pop(0.6)
	if has_power("boost") and Input.is_action_pressed("jump"):
		boost = minf(boost + delta, T.boost_max)
	if Input.is_action_just_released("jump"):
		if boost > T.boost_min and is_on_floor():
			var d := hv.normalized() if hv.length() > 0.5 else basis * Vector3(0, 0, -1)
			velocity += d * (T.boost_base + T.boost_gain * boost / T.boost_max)
			ball_mesh.pop(boost)
			Perf.note("boost")
		boost = 0.0

# Towed camera: like a parachute on springy strings tied to the ball. It only
# swings round as far as the ball actually rolls, lags a little, then catches up.
func _ball_tow(delta: float) -> void:
	var center := global_position + Vector3(0, T.ball_radius + 0.3, 0)
	var off := Vector2(ball_cam.x - center.x, ball_cam.z - center.z)
	var dist := off.length()
	if dist < 0.05:
		off = Vector2(sin(ball_yaw), cos(ball_yaw))
		dist = 0.05
	var want_d := clampf(dist, T.ball_cam_min, T.ball_cam_max)
	if dist < T.ball_cam_min:
		want_d = T.ball_cam_dist
	var dir := off / dist
	var want := Vector3(center.x + dir.x * want_d, center.y + T.ball_cam_height, center.z + dir.y * want_d)
	var k := 1.0 - exp(-T.ball_cam_pull * delta)
	ball_cam.x = lerpf(ball_cam.x, want.x, k)
	ball_cam.z = lerpf(ball_cam.z, want.z, k)
	ball_cam.y = lerpf(ball_cam.y, want.y, 1.0 - exp(-8.0 * delta))
	# Rolling back toward the camera: it backs straight up, rigidly, at whatever speed
	# the ball comes at it. It is never overtaken, so it never flips round and "back"
	# on the stick keeps meaning back on screen.
	var now := Vector2(ball_cam.x - center.x, ball_cam.z - center.z)
	if now.length() < T.ball_cam_min:
		var nd := now.normalized() if now.length() > 0.01 else dir
		ball_cam.x = center.x + nd.x * T.ball_cam_min
		ball_cam.z = center.z + nd.y * T.ball_cam_min
	_ball_cam_yaw(center)

func _ball_cam_yaw(center: Vector3) -> void:
	var to := center - ball_cam
	if Vector2(to.x, to.z).length() > 0.01:
		ball_yaw = atan2(-to.x, -to.z)

func bomb_jump() -> void:
	velocity.y = T.bomb_jump_v

# ---------------------------------------------------------------- visors
## D-pad left: Scan Visor. D-pad up, or A, goes back to the Combat Visor
## (that A press does not fire). No weapons while scanning, as in Prime.
func _visor_input() -> void:
	if visor == "combat" and has_power("scan") and Input.is_action_just_pressed("visor_scan") and not morphed:
		visor = "scan"
		charging = false
		charge = 0.0
		clear_targets()
	elif visor == "scan" and (Input.is_action_just_pressed("visor_combat") or (Input.is_action_just_pressed("fire") and fire_block_t <= 0.0)):
		visor = "combat"
		clear_targets()
		fire_block_t = 0.15

func _scan_need(t: Node3D) -> float:
	if State.scanned.has(t.scan_name):
		return 0.15   # Prime: a finished scan comes straight back up
	return T.scan_time_slow if t.get("scan_slow") == true else T.scan_time

## Hold LT on a scannable object; when the bar fills the game pauses and shows
## what was learned. Progress on a half-read object is kept (Prime's scan
## retention), so looking away does not start it over.
func _scan(delta: float) -> void:
	if not locking:
		scan_done_on = null
	if visor != "scan" or lock_target == null or lock_target == scan_done_on:
		_scan_obj = null
		return
	_scan_obj = lock_target
	if tpos(lock_target).distance_to(eye_pos()) > T.scan_range:
		return
	var key: String = lock_target.scan_name
	var p: float = State.scan_progress.get(key, 0.0) + delta / _scan_need(lock_target)
	if p >= 1.0:
		scan_done_on = lock_target
		_scan_obj = null
		Game.inst.scan_complete(lock_target)
	else:
		State.scan_progress[key] = p

func scan_progress() -> float:
	if _scan_obj == null or not is_instance_valid(_scan_obj):
		return 0.0
	return clampf(State.scan_progress.get(_scan_obj.scan_name, 0.0), 0.0, 1.0)

# ---------------------------------------------------------------- energy
## Take damage. Each touch costs energy, knocks you back and gives a short
## window of invincibility, so contact hurts on a beat, not every frame [TOM].
## push: 0 = no knockback (heat, acid), 1 = normal.
func hurt(dmg: int, from: Vector3, push := 1.0) -> void:
	if hurt_t > 0.0 or dmg <= 0 or dead or cutscene:
		return
	Perf.note("hurt")
	energy = maxi(energy - dmg, 0)
	hurt_t = T.hurt_invuln
	if push > 0.0:
		stun_t = T.hurt_stun
		lift_t = 0.0
		var away := global_position - from
		away.y = 0.0
		if away.length() < 0.05:
			away = Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		away = away.normalized()
		velocity.x = away.x * T.knockback * push
		velocity.z = away.z * T.knockback * push
		velocity.y = maxf(velocity.y, 2.5 * push)
		add_shake(0.05 + 0.004 * dmg, 0.2)
	if hud:
		hud.hurt()
	if energy <= 0:
		_die()

## Damage over time from the place itself (heat, acid): no knockback, no
## invincibility beat, taken in whole points as they add up.
var _drain := 0.0
func drain(per_second: float, delta: float) -> void:
	if dead or cutscene:
		return
	_drain += per_second * delta
	if _drain >= 1.0:
		var n := int(_drain)
		_drain -= n
		energy = maxi(energy - n, 0)
		if hud and hud.has_method("drain"):
			hud.drain()
		if energy <= 0:
			_die()

func _die() -> void:
	if dead:
		return
	dead = true
	clear_targets()
	if Game.inst:
		Game.inst.player_died()
	else:
		revive()
		global_position = spawn

func revive() -> void:
	dead = false
	energy = max_energy
	hurt_t = 1.0
	stun_t = 0.0
	velocity = Vector3.ZERO
	if morphed:
		morphed = false
		stand_shape.disabled = false
		ball_shape.disabled = true
		ball_mesh.visible = false

func heal(n: int) -> void:
	energy = mini(energy + n, max_energy)

# ---------------------------------------------------------------- camera
func _camera(delta: float) -> void:
	cam.fov = T.fov
	cam_blend = move_toward(cam_blend, 1.0 if morphed else 0.0, delta * 3.5)
	var t := smoothstep(0.0, 1.0, cam_blend)
	land_dip = move_toward(land_dip, 0.0, delta * 0.8)
	var walking := is_on_floor() and not morphed
	var bx := sin(bob) * T.bob_x if walking else 0.0
	var by := sin(bob * 2.0) * T.bob_y if walking else 0.0
	var view := Basis.from_euler(Vector3(pitch, yaw, 0))
	var eye := global_position + Vector3(0, T.eye - land_dip + by, 0) + view.x * bx
	if _shake_t > 0.0:
		_shake_t -= delta
		var k := _shake_amp * clampf(_shake_t / maxf(_shake_len, 0.01), 0.0, 1.0)
		eye += Vector3(randf_range(-k, k), randf_range(-k, k), randf_range(-k, k)) * 0.5
		view = view * Basis.from_euler(Vector3(randf_range(-k, k), randf_range(-k, k), randf_range(-k, k)) * 0.15)
	var fp := Transform3D(view, eye)
	var center := global_position + Vector3(0, T.ball_radius + 0.3, 0)
	var want := ball_cam
	var tp := fp
	if t > 0.0:
		var q := PhysicsRayQueryParameters3D.create(center, want)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			want = hit.position + (center - want).normalized() * 0.3
		var look := center - want
		# looking_at fails if the camera is straight above/below the ball (or not
		# placed yet): keep the first-person view in that case.
		if look.length() > 0.05 and absf(look.normalized().y) < 0.98:
			tp = Transform3D(Basis(), want).looking_at(center, Vector3.UP)
	cam.global_transform = fp.interpolate_with(tp, t) if t > 0.0 else fp
	gun.visible = cam_blend < 0.4
	var sway := sin(bob) * T.gun_bob * 0.055
	gun.position = Vector3(0.25 + sway, -0.25 + absf(cos(bob)) * T.gun_bob * 0.045 - land_dip * 0.3, -0.44 + recoil)
