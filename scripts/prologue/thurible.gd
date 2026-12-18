extends Node3D
## THE THURIBLE (CLAUDE PROPOSAL). A war censer of the Order of the Plain
## Word, the size of a gunship, hung on the reactor's own lifting chains in
## the well of the Crossing (scripts/prologue/rooms/lv_reactor.gd), holding
## the containment open so that the ship will burn. The prologue's boss.
##
## This node sits at the centre of the well at ring-floor height. The censer
## itself (`bob`) is slung from three chains and hauled to and fro across the
## ring along a line through the centre. The line turns slowly toward the
## player, so you can read where it will pass next; where a buttress pier
## stands in the way (the diagonals) the swing stops short of it.
##
##  asleep   hangs over the well, dark, vents shut. wake() starts the fight
##           (two seconds of warning). On its own it also wakes when the
##           player walks within WAKE_R of the centre (auto_wake).
##  phase 1  the shell turns every weapon. At each end of a swing it stops,
##           turns one of its three vents to face you and breathes out a fan
##           of slow bolts; all its vents stand open for three seconds: shoot
##           them then. After every second breath it stops over the well,
##           sinks to the floor and slams: a ring of fire runs out across the
##           ring floor. Jump it.
##  phase 2  all three vents broken: the shell splits open like a flower and
##           the ember core can be locked and hit at any time. Faster.
##  death    explosions, the chains part, it falls into the well. Orbs.
##           Sets the flag lv_boss_dead, then emits `died`.
##
## NO LOCKOUT: door DL6 (the way in) is held shut only while the fight runs
## AND the player is inside the arena, worked out afresh every physics frame.
## If the player leaves the arena or is put back at the checkpoint the
## Thurible goes back to sleep (it keeps its damage) and wakes when the
## player comes within WAKE_R again.

signal died

const P := preload("res://scripts/prologue/pro_rooms.gd")
const Kit := preload("res://scripts/prologue/kit.gd")
const Fx := preload("res://scripts/prologue/lv_reactor_fx.gd")
const Shot := preload("res://engine/enemies/enemy_shot.gd")
const EntKit := preload("res://engine/entities/kit.gd")

const VENT_HP := 30          # the engine's beam does 1 a shot at nine shots a second; a missile counts MISSILE_X
const CORE_HP := 240
const MISSILE_X := 3          # a missile's 3 damage counts three times on an open vent or the bare core
const SWING_DMG := 15         # the censer swings into you
const SLAM_DMG := 12          # the ring of fire reaches you on the ground
const BOLT_DMG := 7
const WAKE_T := 2.0           # warning before the first swing
const WAKE_R := 9.0           # the player this close to the centre wakes it
const ARENA_IN := 3.0         # "inside the arena" = this far inside door DL6
const DOOR := "DL6"
const ROOM := "lv_reactor"

const A_FULL := 10.6          # reach of the swing from the centre, across the four bays
const A_PIER := 7.1           # ... and where a buttress pier stands in the way
const H_REST := 4.6           # height of the censer's middle: asleep,
const H_SWING := 3.45         # crossing the well and the rail,
const DIP := 0.95             # (it swoops this much lower over the ring floor)
const H_SLAM := 1.6           # and sunk for the slam
const PIVOT_Y := 25.0         # it hangs as if from here
const CHAIN_DEG := [30.0, 150.0, 270.0]     # the winches on the crown ring (the room builds them)
const CHAIN_R := 3.4
const CHAIN_Y := 23.6
const YOKE_R := 1.25
const YOKE_Y := 3.12
const HINGE := Vector3(0.62, -1.5, 0)
const RING_FROM := 6.0        # the fire ring only burns outside the well

# Timings, [phase 1, phase 2].
const T_SWING := [2.4, 1.9]          # end to end
const T_BREATHE := [3.4, 2.2]        # the stop at each end (vents open 0.2 .. T - 0.2 in phase 1)
const T_BOLT := [1.0, 0.8]           # into the stop, the bolts leave: the tell is the vents opening
const TURN := [0.2, 0.3]             # rad/s the swing line turns toward you
const BOLTS := [3, 5]
const BOLT_SPEED := [10.0, 12.0]
const T_SINK := [1.0, 0.8]           # the slam's tell: it sinks, then shudders for T_HOLD
const T_HOLD := 0.25
const RING_SPEED := [9.5, 11.0]

## Shell profile (radius, height above the censer's middle), bowl then lid.
const SHELL := [Vector2(0.62, -1.5), Vector2(1.05, -1.2), Vector2(1.55, -0.7), Vector2(1.8, -0.2), Vector2(1.85, 0.1), Vector2(1.78, 0.45),
	Vector2(1.6, 0.75), Vector2(1.66, 0.8), Vector2(1.66, 0.95), Vector2(1.5, 1.0), Vector2(1.32, 1.45), Vector2(1.0, 1.95), Vector2(0.66, 2.35), Vector2(0.42, 2.6)]

# ---- public ----
var active := false          # the fight is running
var phase := 1
var dead := false
var hp := CORE_HP            # the ember core
var vents: Array = []        # the vents not yet broken
var auto_wake := true        # the director may clear this to hold it until it calls wake()
var woken := false           # has been woken at least once (then it always wakes itself again)

# ---- state ----
var state := "rest"          # rest wake out across breathe in sink hold rise split return dying fall
var st_t := 0.0
var t := 0.0
var theta := PI / 2.0        # heading of the swing line
var side := 1.0              # which end it is at, or going to
var s := 0.0                 # where it is along the line
var h := H_REST
var s_from := 0.0
var h_from := H_REST
var breaths := 0
var fired := false
var drum_yaw := 0.0
var aim_vent: Node3D
var awake := 0.0             # 0 dark .. 1 lit
var petal_open := 0.0
var hit_t := 0.0
var booms := 0
var fall_v := 0.0
var ring_on := false
var ring_r := 0.0
var ring_hit := false
var g: Node
var _door_at := Vector3.ZERO
var _last_p := Vector3.INF
var _hinted := false

var bob: Node3D
var body: StaticBody3D
var drum: Node3D
var hinges: Array = []
var chains: Array = []
var core_m: StandardMaterial3D
var slit_m: StandardMaterial3D
var bronze: StandardMaterial3D
var light: OmniLight3D
var embers: CPUParticles3D
var smoke: CPUParticles3D
var ring: Node3D
var ring_m: StandardMaterial3D
var body_shape: CollisionShape3D

## The censer's body: what glances shots off in phase 1, the ember core in
## phase 2, and what the scan visor marks.
class Body extends StaticBody3D:
	var boss: Node
	var scannable := true
	var scan_name := "THE THURIBLE"
	var scan_text := ""
	var lore_id := "thurible"
	var log_cat := "Iconoclast Logs"
	var vel := Vector3.ZERO
	func _ready() -> void:
		add_to_group("lockable")
		add_to_group("scannable")
	func is_lockable() -> bool:
		if boss.dead:
			return false
		var p := get_tree().get_first_node_in_group("player")
		if p != null and p.visor == "scan":
			return true
		return boss.active and boss.phase == 2
	## The scan visor marks the lid (no vent can stand in front of it); the
	## weapons lock on the ember core once the shell has split.
	func aim_pos() -> Vector3:
		return global_position if boss.phase == 2 else global_position + global_basis.y * 2.2
	func hit(d: int, kind: String) -> void:
		boss.body_hit(d, kind)

## One of the three vents round the belly. Built facing local +x.
class Vent extends StaticBody3D:
	var boss: Node
	var hp := 6
	var ang := 0.0           # where it sits round the drum (radians)
	var is_open := false
	var broken := false
	var open := 0.0          # 0 shut .. 1 open, follows is_open
	var hit_t := 0.0
	var vel := Vector3.ZERO
	var scannable := false
	var scan_name := "BURNER VENT"
	var scan_text := "One of the Thurible's three vents. Shut, it turns weapon fire. It opens when the Thurible breathes."
	var glow_m: StandardMaterial3D
	var jaw_m: StandardMaterial3D
	var jaws: Array = []
	var halo: MeshInstance3D
	var leak: CPUParticles3D
	func _ready() -> void:
		add_to_group("lockable")
		collision_layer = 4
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.55
		cs.shape = sh
		cs.position = Vector3(0.1, 0, 0)
		add_child(cs)
		var frame := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.6
		cm.bottom_radius = 0.74
		cm.height = 0.4
		cm.radial_segments = 12
		frame.mesh = cm
		frame.rotation.z = -PI / 2.0
		frame.material_override = Props.dark_mat()
		add_child(frame)
		glow_m = Util.glow(Color(0.5, 0.12, 0.04), 1.0)
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.5
		dm.bottom_radius = 0.5
		dm.height = 0.05
		dm.radial_segments = 12
		disc.mesh = dm
		disc.rotation.z = -PI / 2.0
		disc.position = Vector3(0.19, 0, 0)
		disc.material_override = glow_m
		add_child(disc)
		jaw_m = Util.mat(Color(0.2, 0.17, 0.15), 0.0, false)
		jaw_m.metallic = 0.7
		jaw_m.roughness = 0.4
		for sy: float in [1.0, -1.0]:
			var j := Util.part(self, Vector3(0.24, sy * 0.24, 0), Vector3(0.07, 0.47, 1.0), jaw_m)
			j.set_meta("sy", sy)
			jaws.append(j)
		halo = BeamFX.sprite(self, Color(1.0, 0.5, 0.12, 0.85), 0.01, "sprite", true)
		halo.position = Vector3(0.45, 0, 0)
	func is_lockable() -> bool:
		return not broken and boss.active and boss.phase == 1
	func aim_pos() -> Vector3:
		return global_position
	func hit(d: int, kind: String) -> void:
		boss.vent_hit(self, d, kind)
	func tick(delta: float, lit: float) -> void:
		hit_t -= delta
		open = move_toward(open, 1.0 if is_open and not broken else 0.0, delta * 4.0)
		for j: MeshInstance3D in jaws:
			j.position.y = j.get_meta("sy") * (0.24 + 0.5 * open)
		jaw_m.albedo_color = Color(1, 1, 1) if hit_t > 0.0 else Color(0.2, 0.17, 0.15)
		if broken:
			return
		var flick := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02 + ang * 5.0)
		glow_m.albedo_color = Color(0.5, 0.12, 0.04).lerp(Color(1.0, 0.72, 0.3), open) if hit_t <= 0.0 else Color(1, 1, 1)
		glow_m.emission = glow_m.albedo_color
		glow_m.emission_energy_multiplier = (0.3 + 0.9 * lit) * (1.0 - open) + 6.0 * open * flick
		halo.scale = Vector3.ONE * maxf(0.01, 2.6 * open * flick)
	func break_open() -> void:
		broken = true
		is_open = false
		collision_layer = 0                  # no longer in the way of a shot at the core
		for j: MeshInstance3D in jaws:
			j.visible = false
		halo.visible = false
		glow_m.albedo_color = Color(0.08, 0.03, 0.02)
		glow_m.emission_energy_multiplier = 0.0
		# A broken vent leaks fire.
		leak = BeamFX.emitter(self, Vector3(0.3, 0, 0), PackedVector3Array([Vector3.ZERO, Vector3(0, 0.2, 0.15), Vector3(0, -0.15, -0.2)]), "spark", 16, 0.55, Vector3(2.6, 1.2, 0), Vector2(0.35, 0.7),
			PackedColorArray([Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.4, 0.08, 0.02, 0.0)]))
		leak.preprocess = 0.0

func _ready() -> void:
	g = get_tree().get_first_node_in_group("game")
	for d in P.DOORS:
		if d.id == DOOR:
			_door_at = d.pos
	_build()
	_pose(0.0)

# ---------------- building ----------------
func _build() -> void:
	var iron: Material = Props.dark_mat()
	bob = Node3D.new()
	bob.name = "Bob"
	add_child(bob)
	body = Body.new()
	body.name = "Body"
	body.boss = self
	if LoreDB.has("thurible"):
		body.scan_name = LoreDB.entry("thurible").title.to_upper()
		body.scan_text = LoreDB.entry("thurible").text
	body.collision_layer = 4
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.78
	cs.shape = sh
	body.add_child(cs)
	body_shape = cs
	bob.add_child(body)
	# The ember core.
	core_m = Util.glow(Color(0.25, 0.07, 0.03), 0.6)
	Util.part(bob, Vector3.ZERO, Vector3.ONE, core_m, 1.05)
	# Spine: foot, rod, neck and the three-armed yoke the chains hold.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
	MeshGen.lathe(st, up, [Vector2(0.0, -1.95), Vector2(0.7, -1.95), Vector2(0.95, -1.75), Vector2(0.9, -1.6), Vector2(0.64, -1.46), Vector2(0.3, -1.2), Vector2(0.14, -0.9), Vector2(0.14, 2.5)], 12)
	MeshGen.lathe(st, up, [Vector2(0.44, 2.5), Vector2(0.36, 2.9), Vector2(0.52, 3.0), Vector2(0.52, 3.14), Vector2(0.2, 3.32), Vector2(0.0, 3.36)], 12)
	for k in 3:
		var a := deg_to_rad(CHAIN_DEG[k])
		var dir := Vector3(cos(a), 0, sin(a))
		MeshGen.box(st, Transform3D(Basis(Vector3.UP, -a), dir * (YOKE_R * 0.5) + Vector3(0, 3.07, 0)), Vector3(YOKE_R, 0.16, 0.22))
		MeshGen.box(st, Transform3D(Basis(Vector3.UP, -a), dir * YOKE_R + Vector3(0, YOKE_Y, 0)), Vector3(0.3, 0.34, 0.3))
	st.generate_tangents()
	var spine := MeshInstance3D.new()
	spine.mesh = st.commit()
	spine.material_override = iron
	bob.add_child(spine)
	# The shell: three petals (bowl and pierced lid in one), hinged at the foot.
	bronze = Shrine.bronze().duplicate()
	bronze.cull_mode = BaseMaterial3D.CULL_DISABLED
	slit_m = Util.glow(Color(0.12, 0.04, 0.02), 0.2)
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), -HINGE)
	var half := deg_to_rad(58.0)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, xf, SHELL, 10, -half, half)
	st.generate_tangents()
	var shell_mesh := st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, xf, [Vector2(1.69, 0.76), Vector2(1.69, 0.99)], 10, -half, half)
	MeshGen.lathe(st, xf, [Vector2(1.84, -0.28), Vector2(1.89, 0.1), Vector2(1.84, 0.36)], 10, -half, half)
	MeshGen.lathe(st, xf, [Vector2(0.46, 2.52), Vector2(0.46, 2.66)], 10, -half, half)
	st.generate_tangents()
	var band_mesh := st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 9:
		var a := deg_to_rad(-48.0 + j * 12.0)
		MeshGen.lathe(st, xf, [Vector2(1.36, 1.42), Vector2(1.04, 1.92), Vector2(0.74, 2.28)], 1, a - 0.055, a + 0.055)
	for j in 6:
		var a := deg_to_rad(-45.0 + j * 18.0 + (9.0 if j >= 3 else 0.0))
		if absf(a) > 0.42:                                   # clear of the vent
			MeshGen.lathe(st, xf, [Vector2(1.58, -0.72), Vector2(1.83, -0.2)], 1, a - 0.04, a + 0.04)
	var slit_mesh := st.commit()
	drum = Node3D.new()
	bob.add_child(drum)
	for k in 3:
		var ang := k * TAU / 3.0
		var pivot := Node3D.new()
		pivot.rotation.y = -ang
		drum.add_child(pivot)
		var hinge := Node3D.new()
		hinge.position = HINGE
		pivot.add_child(hinge)
		hinges.append(hinge)
		for part: Array in [[shell_mesh, bronze], [band_mesh, Shrine.gold()], [slit_mesh, slit_m]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = part[1]
			hinge.add_child(mi)
		var v := Vent.new()
		v.boss = self
		v.hp = VENT_HP
		v.ang = ang
		v.position = Vector3(1.93, 0.05, 0) - HINGE
		hinge.add_child(v)
		vents.append(v)
	# Chains up to the winches on the crown.
	for k in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = Fx.chain_mesh()
		mi.material_override = Kit.mat("iron")
		add_child(mi)
		chains.append(mi)
	# Its own light, the ember sparks and the incense smoke it trails.
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.15)
	light.light_energy = 0.0
	light.omni_range = 11.0
	light.shadow_enabled = false
	bob.add_child(light)
	embers = BeamFX.emitter(bob, Vector3(0, -0.4, 0), PackedVector3Array([Vector3(1.6, 0, 0), Vector3(-0.8, 0, 1.4), Vector3(-0.8, 0, -1.4), Vector3(0, 1.9, 0.9), Vector3(0, -1.3, 0)]), "spark", 30, 1.5, Vector3(0, 0.6, 0), Vector2(0.08, 0.24),
		PackedColorArray([Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.5, 0.12, 0.9), Color(0.5, 0.1, 0.02, 0.0)]))
	embers.spread = 70.0
	embers.gravity = Vector3(0, -1.4, 0)
	embers.emitting = false
	smoke = BeamFX.emitter(bob, Vector3(0, 2.5, 0), PackedVector3Array([Vector3(0.5, 0, 0), Vector3(-0.3, 0, 0.4), Vector3(-0.2, 0, -0.5)]), "smoke", 26, 3.0, Vector3(0, 0.45, 0), Vector2(0.8, 1.9),
		PackedColorArray([Color(0.5, 0.42, 0.38, 0.0), Color(0.42, 0.36, 0.33, 0.34), Color(0.3, 0.27, 0.27, 0.0)]))
	smoke.spread = 25.0
	smoke.emitting = false
	# The ring of fire.
	ring = Node3D.new()
	ring.visible = false
	add_child(ring)
	ring_m = Util.glow(Color(1.0, 0.5, 0.12), 4.0)
	ring_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, up, [Vector2(1.0, 0.0), Vector2(1.0, 0.22), Vector2(0.985, 0.6)], 48)
	MeshGen.lathe(st, up, [Vector2(1.0, 0.05), Vector2(0.9, 0.05)], 48)
	var rmi := MeshInstance3D.new()
	rmi.mesh = st.commit()
	rmi.material_override = ring_m
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(rmi)

# ---------------- public ----------------
## Start (or restart) the fight: two seconds of warning, then the first swing.
func wake() -> void:
	if dead or active:
		return
	active = true
	woken = true
	var p := _player()
	if p != null:
		_last_p = p.global_position
	h_from = h
	_go("wake")
	Perf.note("thurible wakes")

## Go idle: back over the well, dark. It keeps the damage done to it.
func sleep() -> void:
	if dead or not active:
		return
	active = false
	ring_on = false
	ring.visible = false
	s_from = s
	h_from = h
	_go("return")

## A shot on the shell (phase 1) or on the ember core (phase 2).
func body_hit(d: int, _kind: String) -> void:
	if dead:
		return
	if phase < 2 or not active:
		_glance(bob.global_position)
		return
	hp -= d * (MISSILE_X if _kind == "missile" else 1)
	hit_t = 0.12
	if hp <= 0:
		_die()

func vent_hit(v: Node, d: int, _kind: String) -> void:
	if dead or v.broken or not active or phase != 1:
		return
	if not v.is_open:
		_glance(v.global_position)
		return
	v.hp -= d * (MISSILE_X if _kind == "missile" else 1)
	v.hit_t = 0.12
	if v.hp <= 0:
		_vent_lost(v)

# ---------------- the fight ----------------
func _player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D

func _go(to: String) -> void:
	state = to
	st_t = 0.0
	fired = false
	if to != "breathe":
		for v in vents:
			v.is_open = false
	if to == "out" or to == "across":
		aim_vent = null

func _bearing(p: Node3D) -> float:
	if p == null:
		return PI / 2.0
	return atan2(p.global_position.z - global_position.z, p.global_position.x - global_position.x)

## How far the swing reaches along heading a: short where a pier stands.
static func reach(a: float) -> float:
	var d := absf(wrapf(a - PI / 4.0, -PI / 4.0, PI / 4.0))
	return lerpf(A_PIER, A_FULL, smoothstep(0.33, 0.47, d))

func _swing_h() -> float:
	return H_SWING - DIP * smoothstep(6.8, 9.4, absf(s))

func _turn(p: Node3D, delta: float) -> void:
	if p == null:
		return
	var d := wrapf(_bearing(p) - theta, -PI / 2.0, PI / 2.0)      # the line has two ends: never more than a quarter turn
	var w: float = TURN[phase - 1]
	theta += clampf(d, -w * delta, w * delta)

## Turn the drum so that one living vent faces the player.
func _aim_drum(p: Node3D, delta: float, rate: float) -> void:
	if phase == 2 or p == null or vents.is_empty():
		drum_yaw += 0.5 * delta
		return
	var bp := bob.global_position
	var psi := atan2(p.global_position.z - bp.z, p.global_position.x - bp.x)
	if aim_vent == null or aim_vent.broken:
		var best := INF
		for v in vents:
			var dv := absf(wrapf(psi - v.ang - drum_yaw, -PI, PI))
			if dv < best:
				best = dv
				aim_vent = v
	var d := wrapf(psi - aim_vent.ang - drum_yaw, -PI, PI)
	drum_yaw += clampf(d, -rate * delta, rate * delta)

func _physics_process(delta: float) -> void:
	var p := _player()
	_watch(p)
	t += delta
	st_t += delta
	hit_t -= delta
	var ph := phase - 1
	match state:
		"rest":
			s = 0.0
			h = H_REST + 0.05 * sin(t * 0.9)
		"return":
			var u := clampf(st_t / 1.6, 0.0, 1.0)
			s = lerpf(s_from, 0.0, smoothstep(0.0, 1.0, u))
			h = lerpf(h_from, H_REST, smoothstep(0.0, 1.0, u))
			if u >= 1.0:
				_go("rest")
		"wake":
			var u := clampf(st_t / WAKE_T, 0.0, 1.0)
			s = sin(st_t * 3.3) * 0.9 * u * u
			h = lerpf(h_from, H_SWING, smoothstep(0.0, 1.0, u))
			if u >= 1.0:
				theta = _bearing(p) + PI / 2.0      # the first swing goes out to the side of you, not at you
				side = 1.0
				s_from = s
				breaths = 0
				_go("out")
		"out":
			_turn(p, delta)
			var u := clampf(st_t / (T_SWING[ph] * 0.5), 0.0, 1.0)
			s = lerpf(s_from, side * reach(theta), sin(u * PI / 2.0))
			h = _swing_h()
			if u > 0.4:
				_aim_drum(p, delta, 2.2)
			if u >= 1.0:
				_go("breathe")
		"across":
			_turn(p, delta)
			var u := clampf(st_t / T_SWING[ph], 0.0, 1.0)
			s = lerpf(s_from, side * reach(theta), 0.5 - 0.5 * cos(u * PI))
			h = _swing_h()
			if u > 0.5:
				_aim_drum(p, delta, 2.2)
			if u >= 1.0:
				_go("breathe")
		"breathe":
			s = side * reach(theta)
			h = _swing_h() + 0.06 * sin(st_t * 2.4)
			var open: bool = phase == 1 and st_t >= 0.2 and st_t < T_BREATHE[ph] - 0.2
			for v in vents:
				v.is_open = open
			_aim_drum(p, delta, 1.2)
			if not fired and st_t >= T_BOLT[ph]:
				fired = true
				_breathe_out(p)
			if st_t >= T_BREATHE[ph]:
				breaths += 1
				s_from = s
				if breaths >= 2:
					breaths = 0
					_go("in")
				else:
					side = -side
					_go("across")
		"in":
			_turn(p, delta)
			var u := clampf(st_t / (T_SWING[ph] * 0.55), 0.0, 1.0)
			s = lerpf(s_from, 0.0, 0.5 - 0.5 * cos(u * PI))
			h = _swing_h()
			if u >= 1.0:
				_go("sink")
		"sink":
			var u := clampf(st_t / T_SINK[ph], 0.0, 1.0)
			s = 0.0
			h = lerpf(H_SWING, H_SLAM, u * u)
			if u >= 1.0:
				_go("hold")
		"hold":
			s = 0.0
			h = H_SLAM + 0.05 * sin(st_t * 70.0)
			if st_t >= T_HOLD:
				_slam()
				_go("rise")
		"rise":
			var u := clampf(st_t / 0.7, 0.0, 1.0)
			s = 0.0
			h = lerpf(H_SLAM, H_SWING, smoothstep(0.0, 1.0, u))
			if u >= 1.0:
				side = -side
				s_from = 0.0
				_go("out")
		"split":
			h = _swing_h() + 0.08 * sin(st_t * 40.0) * (1.0 - st_t / 1.2)
			if st_t >= 1.2:
				side = -side
				s_from = s
				breaths = 1
				_go("across")
		"dying":
			var u := clampf(st_t / 1.6, 0.0, 1.0)
			s = lerpf(s_from, 0.0, smoothstep(0.0, 1.0, u))
			h = lerpf(h_from, 4.2, smoothstep(0.0, 1.0, u)) + 0.07 * sin(st_t * 50.0)
			while booms < 7 and booms < int(st_t / 0.24) + 1:
				booms += 1
				var off := Vector3(randf_range(-1.6, 1.6), randf_range(-1.2, 2.2), randf_range(-1.6, 1.6))
				Util.flash(get_parent(), bob.global_position + off, Color(1.0, 0.55, 0.2), 2.0 + booms * 0.4, 0.5)
			if u >= 1.0:
				for c: MeshInstance3D in chains:
					c.visible = false
				Util.flash(get_parent(), bob.global_position + Vector3(0, 3.0, 0), Color(1.0, 0.8, 0.5), 3.0, 0.4)
				fall_v = 0.0
				_go("fall")
		"fall":
			fall_v += 26.0 * delta
			h -= fall_v * delta
			drum_yaw += 3.0 * delta
			if h < -11.0:
				_end(p)
				return
	_pose(delta)
	_ring(delta, p)
	if active and p != null and state in ["out", "across", "in", "breathe", "split"] and _touching(p):
		p.hurt(SWING_DMG, bob.global_position)

## Arena, door and sleep / wake rules: worked out afresh every physics frame.
func _watch(p: CharacterBody3D) -> void:
	var inside := false
	if p != null and not dead:
		inside = in_arena(p)
		var jumped := _last_p != Vector3.INF and p.global_position.distance_to(_last_p) > 2.5      # put back at a checkpoint
		_last_p = p.global_position
		if active and (not inside or jumped):
			sleep()
		elif not active and inside and not jumped and (auto_wake or woken) and not p.cutscene and p.is_on_floor():
			var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
			if d.length() < WAKE_R and absf(p.global_position.y - global_position.y) < 3.0:
				wake()
	_lock_door(active and not dead and inside)

## Is the player in the fight's arena: in this room, more than ARENA_IN inside the door.
func in_arena(p: Node3D) -> bool:
	if g == null:
		return true
	if g.current != ROOM:
		return false
	var into := global_position - _door_at
	into.y = 0.0
	return (p.global_position - _door_at).dot(into.normalized()) > ARENA_IN

func _lock_door(on: bool) -> void:
	if g != null and is_instance_valid(g) and g.world.doors.has(DOOR) and is_instance_valid(g.world.doors[DOOR]):
		g.world.doors[DOOR].locked = on

func _exit_tree() -> void:
	_lock_door(false)
	if dead and g != null and is_instance_valid(g) and not g.flag("lv_boss_dead"):
		g.flags["lv_boss_dead"] = true       # the room went away in the middle of its fall: it is still dead

## The censer against the player's capsule (or ball): the belly and the bowl under it.
func _touching(p: Node3D) -> bool:
	var c := bob.global_position
	var low := c - bob.global_basis.y * 0.9
	for sp: Array in [[c, 1.8], [low, 1.15]]:
		var at: Vector3 = sp[0]
		var close: Vector3
		if p.morphed:
			close = p.global_position + Vector3(0, 0.4, 0)
		else:
			close = Vector3(p.global_position.x, clampf(at.y, p.global_position.y + 0.4, p.global_position.y + 1.4), p.global_position.z)
		if close.distance_to(at) < sp[1] + 0.45:
			return true
	return false

func _glance(at: Vector3) -> void:
	var p := _player()
	var n := Vector3.UP
	var where := at
	if p != null:
		n = (p.eye_pos() - bob.global_position).normalized()
		if at == bob.global_position:
			where = at + n * 1.85
	BeamFX.impact(get_parent(), where, n, Color(1.0, 0.85, 0.6), 0.7)
	if not _hinted and p != null and p.hud != null and active:
		_hinted = true
		p.hud.message("The shell turns weapon fire. Shoot the vents when they open.")

func _breathe_out(p: Node3D) -> void:
	if p == null:
		return
	var ph := phase - 1
	var from := bob.global_position
	if phase == 1 and aim_vent != null and not aim_vent.broken:
		from = aim_vent.global_position
	var to: Vector3 = (p.body_center() - from).normalized()
	from += to * (0.7 if phase == 1 else 1.3)
	Util.flash(get_parent(), from, Color(1.0, 0.6, 0.2), 1.6, 0.3)
	var ex := [body.get_rid()]
	for k in 3:
		ex.append(hinges[k].get_child(3).get_rid())
	var n: int = BOLTS[ph]
	for i in n:
		var b := Node3D.new()
		b.set_script(Shot)
		b.dir = to.rotated(Vector3.UP, (i - (n - 1) / 2.0) * 0.24)
		b.speed = BOLT_SPEED[ph]
		b.dmg = BOLT_DMG
		b.exclude = ex
		b.color = Color(1.0, 0.5, 0.15)
		b.position = from
		EntKit.fx(self).add_child(b)

func _slam() -> void:
	ring_on = true
	ring_r = 1.5
	ring_hit = false
	ring.visible = true
	Util.flash(get_parent(), global_position + Vector3(0, 0.8, 0), Color(1.0, 0.55, 0.18), 5.0, 0.45)
	Perf.note("thurible slam")

func _ring(delta: float, p: CharacterBody3D) -> void:
	if not ring_on:
		return
	ring_r += RING_SPEED[phase - 1] * delta
	ring.scale = Vector3(ring_r, 1.0, ring_r)
	ring_m.albedo_color.a = clampf((16.5 - ring_r) / 3.0, 0.0, 1.0)
	if p != null and not ring_hit and ring_r >= RING_FROM and active:
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if absf(d - ring_r) < 0.45 and p.is_on_floor() and p.global_position.y < global_position.y + 0.6:
			ring_hit = true
			p.hurt(SLAM_DMG, global_position)
	if ring_r > 16.5:
		ring_on = false
		ring.visible = false

func _vent_lost(v: Node) -> void:
	Util.flash(get_parent(), v.global_position, Color(1.0, 0.6, 0.2), 2.6, 0.4)
	v.break_open()
	vents.erase(v)
	hit_t = 0.3
	Perf.note("thurible vent")
	if vents.is_empty():
		phase = 2
		Perf.note("thurible phase 2")
		Util.flash(get_parent(), bob.global_position, Color(1.0, 0.7, 0.3), 5.0, 0.5)
		var p := _player()
		if p != null and p.hud != null:
			p.hud.message("The shell has split. The ember core is open.")
		_go("split")

func _die() -> void:
	dead = true
	active = false
	ring_on = false
	ring.visible = false
	_lock_door(false)
	s_from = s
	h_from = h
	booms = 0
	Perf.note("thurible dead")
	_go("dying")

## It has gone into the well: the last blast, the orbs, the flag, the signal.
func _end(p: Node3D) -> void:
	var par: Node = get_parent()
	Util.flash(par, global_position + Vector3(0, -2.0, 0), Color(1.0, 0.75, 0.4), 9.0, 0.8)
	var base := _bearing(p)
	for i in 6:
		var a := base + (i - 2.5) * 0.24
		var at := global_position + Vector3(cos(a) * (7.7 + 0.7 * (i % 2)), 0.9, sin(a) * (7.7 + 0.7 * (i % 2)))
		EntKit.orb(at, "energy", 20)                 # loose: they outlive a rebuild of the room
		Util.flash(par, at, Color(1.0, 0.8, 0.3), 0.7, 0.3)
	for i in 3:
		var a := base + (i - 1) * 0.3
		EntKit.orb(global_position + Vector3(cos(a) * 12.5, 0.9, sin(a) * 12.5), "missile", 3)
	if g != null and is_instance_valid(g):
		g.set_flag("lv_boss_dead")
	died.emit()
	queue_free()

# ---------------- pose and dress ----------------
func _pose(delta: float) -> void:
	var before := bob.global_position
	var dir := Vector3(cos(theta), 0, sin(theta))
	var pos := dir * s + Vector3(0, h, 0)
	var up := (Vector3(0, PIVOT_Y, 0) - pos).normalized()
	if state == "fall":
		up = Vector3(0.25 * sin(t * 5.0), 1.0, 0.25 * cos(t * 4.0)).normalized()
	var x := (Vector3.RIGHT - up * up.x).normalized()
	bob.transform = Transform3D(Basis(x, up, x.cross(up)), pos)
	drum.rotation.y = -drum_yaw
	var v := (bob.global_position - before) / delta if delta > 0.0 else Vector3.ZERO
	body.vel = v
	for k in 3:
		var a := deg_to_rad(CHAIN_DEG[k])
		Fx.span(chains[k], bob.transform * Vector3(cos(a) * YOKE_R, YOKE_Y + 0.15, sin(a) * YOKE_R), Vector3(cos(a) * CHAIN_R, CHAIN_Y, sin(a) * CHAIN_R))
	if delta <= 0.0:
		return
	# Lit or dark, the core, the lid's piercings, the vents, the petals.
	awake = move_toward(awake, 1.0 if (active or dead) else 0.0, delta / 1.4)
	var build := 0.0                      # the slam's wind-up
	if state == "sink":
		build = clampf(st_t / T_SINK[phase - 1], 0.0, 1.0)
	elif state == "hold":
		build = 1.0
	var pulse := 0.85 + 0.15 * sin(t * 7.0)
	var hot := Color(1.0, 0.35, 0.1) if phase == 1 else Color(1.0, 0.5, 0.16)
	core_m.albedo_color = Color.WHITE if hit_t > 0.0 else Color(0.25, 0.07, 0.03).lerp(hot, awake).lerp(Color(1.0, 0.85, 0.6), build * 0.7)
	core_m.emission = core_m.albedo_color
	core_m.emission_energy_multiplier = 0.6 + awake * (2.0 if phase == 1 else 4.0) * pulse + 5.0 * build
	slit_m.albedo_color = Color(0.12, 0.04, 0.02).lerp(Color(1.0, 0.5, 0.14), awake * (0.7 + 0.3 * pulse)).lerp(Color(1.0, 0.9, 0.7), build)
	slit_m.emission = slit_m.albedo_color
	slit_m.emission_energy_multiplier = 0.2 + awake * 2.2 + 5.0 * build
	light.light_energy = awake * (1.5 if phase == 1 else 2.2) * pulse + 3.0 * build
	embers.emitting = awake > 0.3
	smoke.emitting = awake > 0.3 and state != "fall"
	petal_open = move_toward(petal_open, 0.58 if phase == 2 else 0.0, delta * 1.1)
	var flutter := 0.03 * sin(t * 9.0) * awake if phase == 2 else 0.0
	for k in 3:
		hinges[k].rotation.z = -(petal_open + flutter)
		var vent: Node = hinges[k].get_child(3)
		vent.vel = v
		vent.tick(delta, awake)
	bronze.albedo_color = Color(0.62, 0.42, 0.22).lerp(Color(0.5, 0.26, 0.16), petal_open / 0.58)
	body_shape.shape.radius = 1.78 if phase == 1 else 1.2
