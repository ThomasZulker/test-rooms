extends Node
## Autoload "T": every feel value in one place, the way Prime keeps its
## "tweaks". Source tags: [P2] = Prime 2's own tuning tables, [P1] = Prime 1
## logic/constants from the decompilation, [TOM] = a value or rule Tom asked
## for or approved, [PICK] = Claude's choice (no source). See
## docs/PRIME_REFERENCE.md. Distances are metres; our hunter is 1.8 m tall
## where Prime's is 2.7 units, so Prime distances are scaled by U where used.
##
## Values marked in TUNABLE can be changed live from the pause menu's Tuning
## page; overrides are saved in user://tweaks.cfg.

const U := 2.0 / 3.0          # metres per Prime unit, by body height [PICK]
const FILE := "user://tweaks.cfg"
var file := FILE               # where tuned values are kept; tests point this elsewhere (TestBase)

# ---- body
var height := 1.8
var radius := 0.4
var eye := 1.6
var step_up := 0.45            # ledges this low are walked up [PICK]

# ---- walking
var walk_speed := 7.0          # [TOM] (Prime 2: 16.5 units/s for a 2.7-unit body)
var walk_accel := 45.0
var walk_full_at := 0.6        # share of the stick's forward travel that already gives full speed [TOM 2026-12-18: turning must not slow the walk]
var air_accel := 24.0
var strafe_speed := 7.0
var turn_speed := 2.5          # rad/s at full stick [P2 RotationMaxSpeed]
var turn_accel := 22.0         # rad/s^2: how fast a turn starts and stops [PICK]
var free_look_turn := 1.9      # rad/s body turn while holding free look [TOM v10]

# ---- jump: height follows how long the button is held [TOM]
var gravity := 35.0            # [P2 GravitationalAccel]
var jump_min_v := 7.0          # launch speed of a tap
var jump_max_v := 11.667       # [P1 max upward speed]
var jump_lift_time := 0.14
var max_fall := 30.0
var coyote := 0.1
var jump_buffer := 0.12
# No view tilt during a jump or fall [TOM 2026-12-18: the view tipping down on a held jump was awful and is gone].

# ---- free look: the stick sets a target angle and the view eases to it [P1]
var look_max_deg := 80.0       # [P2 FreeLookMaxZ is 70; TOM 2026-12-18: free look was too restrictive]
var look_full_at := 0.8        # share of the stick's travel that already gives the full angle [PICK]
var look_speed_deg := 100.0    # [P2 FreeLookSpeed]
var look_snap_deg := 200.0     # [P2 FreeLookSnapSpeed] stick relaxed: back to the horizon
var look_dampen := 80.0        # [P2 FreeLookDampenFactor] camera smoothing, 1/s
var look_fire_recentres := false   # Prime recentres the view while firing in free look; off so you can shoot what you look at [PICK]
var look_return := 6.0         # rad/s the view levels at when free look ends [TOM]
var mouse_sens := 0.0025
var pitch_limit := 1.45

# ---- lock-on (Prime calls it orbit) [P1 logic, P2 numbers]
var lock_range := 45.0         # [TOM-era value; Prime 2: 100 units]
var lock_zone_x := 0.5625      # ellipse half-width, share of half the screen [P2 180/320]
var lock_zone_y := 0.80        # [P2 180/224]
var scan_zone_x := 0.55        # scan visor: a box [P2: 126/320 = 0.39; widened, TOM 2026-12-18: scanning was too hard]
var scan_zone_y := 0.50        # [P2: 44/224 = 0.20; widened, same reason]
var lock_near_tie := 2.0 * U   # within this of the nearest, the one nearer the reticle wins [P2]
var los_slack := 0.6           # m: a wall this close in front of a lock or scan point does not hide it [PICK]
var lock_seek_every := 0.1     # s between looks for a target while LT is held with none (0 = only on the press) [PICK]
var lock_cam_speed_deg := 360.0   # [P2 OrbitCameraSpeed]
var lock_max_elev_deg := 70.0  # [P2 OrbitUpperAngle / LowerAngle]
var lock_break_deg := 45.0     # [P2 OrbitHorizAngle]
var aim_assist_deg := 5.0      # unlocked shots bend this far to a target [P2]
var dash_speed := 14.0         # [TOM-era]
var dash_time := 0.3
var dash_hop := 5.0
var dash_stick := 0.4          # [P2 OrbitDashStickThreshold]

# ---- weapons
var fire_cooldown := 0.111     # [P2 Power Beam cooldown]
var charge_time := 0.9
var charge_pull_range := 14.0  # [TOM] charge draws pickups in
var missile_speed := 34.0

# ---- energy and damage [TOM]
var base_energy := 99
var tank_energy := 100         # [Prime: Energy Tank]
var hurt_invuln := 0.8
var hurt_stun := 0.25
var knockback := 5.5
var low_energy := 30

# ---- scan visor
var scan_time := 1.0           # [P2 fast download time; TOM "about a second"]
var scan_time_slow := 3.0      # [P2 slow]
var scan_range := 33.0         # [P2 ScanDistance 50 units]
var scan_target_range := 45.0

# ---- Morph Ball
var ball_radius := 0.4
var ball_speed := 9.5
var ball_accel := 16.0
var ball_gravity := 24.2
var ball_cam_dist := 4.0
var ball_cam_min := 3.2
var ball_cam_max := 4.4
var ball_cam_height := 1.5
var ball_cam_pull := 6.0
var bomb_jump_v := 7.6
var bomb_max := 3              # [Prime: three bombs at a time]
var boost_min := 0.25          # [P2 BoostBallMinChargeTime]
var boost_max := 1.0           # [P2 BoostBallMaxChargeTime]
var boost_base := 7.0
var boost_gain := 9.0

# ---- grapple
var grapple_range := 25.0      # how far away a point takes the line [P2 GrappleDistance 25; was 16 until v30, TOM: points were past the line's reach]
var grapple_min_flat := 2.0    # the point must be further than this on the level [DECOMP: 2.0]
var grapple_len := 10.0        # longest line while swinging; further away, you are pulled in to it [P2 beam length 10]
var grapple_len_min := 3.0     # [PICK]
var grapple_clear := 0.4       # the feet pass this far over anything under the swing; the line is taken in until they do [PICK]
var grapple_reel := 6.0        # m/s the line takes itself in when something is in the way of the swing [PICK]
var grapple_period := 3.3      # seconds for a swing out and back [P2 swing time 3.3]
var grapple_amp_min := 50.0    # degrees each side of straight down, at least [PICK]
var grapple_amp_gain := 12.0   # the swing goes this many degrees further out than where you joined it [PICK]
var grapple_amp_max := 65.0    # and at most [PICK: with length 10 and period 3.3 the bottom of the swing is 21.6 m/s; P2 max velocity is 23]
var grapple_turn := 1.2        # rad/s the stick turns the plane of the swing [PICK]
var grapple_pull_speed := 22.0 # m/s of the pull onto the swing [PICK]
var grapple_pull_min := 0.15   # seconds the pull takes, at least
var grapple_pull_max := 0.6    # and at most
var grapple_max_speed := 40.0
var grapple_jump := 13.0       # size of the push when you let go [P2 jump force 13]
var grapple_jump_fwd := 0.5    # share of it along the swing [PICK]
var grapple_jump_up := 0.45    # share of it upward [PICK]
var grapple_throw_max := 15.0  # most level speed you leave the line with, m/s [PICK; P2 max velocity on the line is 23]
var grapple_release := 0.35    # seconds before the point you left takes the line again [PICK; P2's release time is 1.0]

# ---- camera
var fov := 78.0
var bob_x := 0.07 * U * 0.5    # [P2 CameraBobExtentX], halved: our view is wider [PICK]
var bob_y := 0.14 * U * 0.5
var bob_period := 0.39         # [P2 CameraBobPeriod]
var gun_bob := 0.22            # [P2 GunBobMagnitude]
var hud_lag := 1.0             # helmet/HUD sway strength (0 = off)
var death_hold := 1.4           # seconds the ENERGY DEPLETED card stays up before you are put back [PICK]

# ---- water (normal suit) [world design numbers, Claude proposal]
var water_walk := 3.0
var water_accel := 12.0
var water_air_accel := 6.0
var water_gravity := 14.0
var water_max_fall := 5.0
var water_jump_min := 4.0
var water_jump_max := 6.5
var water_ball_speed := 4.0

## Shown on the Tuning page: [property, label, min, max, step].
const TUNABLE := [
	["walk_speed", "Walk speed (m/s)", 4.0, 14.0, 0.5],
	["turn_speed", "Turn speed (rad/s)", 1.5, 4.5, 0.1],
	["turn_accel", "Turn snap (rad/s2)", 6.0, 60.0, 2.0],
	["jump_max_v", "Jump power, full hold", 8.0, 14.0, 0.333],
	["jump_min_v", "Jump power, tap", 4.0, 10.0, 0.5],
	["gravity", "Gravity", 20.0, 50.0, 1.0],
	["look_max_deg", "Free look: max angle", 40.0, 85.0, 5.0],
	["look_speed_deg", "Free look: speed", 50.0, 250.0, 10.0],
	["look_snap_deg", "Free look: return speed", 0.0, 400.0, 20.0],
	["lock_range", "Lock-on range (m)", 20.0, 80.0, 5.0],
	["aim_assist_deg", "Aim assist (deg)", 0.0, 10.0, 1.0],
	["dash_speed", "Dash speed", 8.0, 22.0, 1.0],
	["knockback", "Knockback when hurt", 0.0, 10.0, 0.5],
	["ball_speed", "Ball speed", 6.0, 16.0, 0.5],
	["fov", "Field of view", 55.0, 95.0, 1.0],
	["bob_y", "View bob", 0.0, 0.1, 0.005],
	["hud_lag", "Helmet sway", 0.0, 2.0, 0.1],
]

var _defaults := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for row in TUNABLE:
		_defaults[row[0]] = get(row[0])
	# Automated tests always run on the defaults, whatever was tuned on the device.
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/"):
			return
	var cfg := ConfigFile.new()
	if cfg.load(file) == OK:
		for row in TUNABLE:
			if cfg.has_section_key("tweaks", row[0]):
				set(row[0], float(cfg.get_value("tweaks", row[0])))

func default_of(prop: String) -> float:
	return _defaults.get(prop, get(prop))

func tune(prop: String, value: float) -> void:
	set(prop, value)
	_save()

func reset_all() -> void:
	for k in _defaults:
		set(k, _defaults[k])
	_save()

func _save() -> void:
	var cfg := ConfigFile.new()
	for row in TUNABLE:
		if not is_equal_approx(get(row[0]), _defaults[row[0]]):
			cfg.set_value("tweaks", row[0], get(row[0]))
	cfg.save(file)
