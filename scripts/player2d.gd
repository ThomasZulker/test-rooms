extends CharacterBody2D
## Side-scrolling player in the Super Metroid / Zero Mission / Fusion tradition.
## Run, variable-height jump, spin jump + wall jump, 8-way aim, charge beam,
## missiles (hold RB + fire), crouch, Morph Ball (down twice), bombs and bomb jumps.

const RUN := 230.0
const GROUND_ACCEL := 2200.0
const AIR_ACCEL := 1500.0
const GRAVITY := 1500.0
const JUMP_V := 700.0
const MAX_FALL := 720.0
const BALL_SPEED := 200.0
const CHARGE_TIME := 0.9
const STAND := Vector2(20, 44)
const CROUCH := Vector2(20, 30)
const BALL := Vector2(20, 20)

enum Pose { STAND, CROUCH, BALL }
var pose := Pose.STAND
var facing := 1.0
var aim := Vector2.RIGHT
var spinning := false
var spin_angle := 0.0
var roll := 0.0
var charge := 0.0
var charging := false
var missiles := 10
var max_missiles := 10
var control_lock := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var shape: RectangleShape2D
var cs: CollisionShape2D
var hud: Node
var spawn := Vector2.ZERO
var flash_t := 0.0
var land_squash := 0.0

func _ready() -> void:
	add_to_group("player")
	spawn = global_position
	cs = CollisionShape2D.new()
	shape = RectangleShape2D.new()
	cs.shape = shape
	add_child(cs)
	_set_size(STAND)
	floor_snap_length = 6.0

func _set_size(s: Vector2) -> void:
	shape.size = s
	cs.position = Vector2(0, -s.y / 2.0)

func _fits(s: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = s - Vector2(2, 2)
	q.shape = r
	q.transform = Transform2D(0, global_position + Vector2(0, -s.y / 2.0 - 1))
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()

func _physics_process(delta: float) -> void:
	var x := Input.get_axis("p2_left", "p2_right")
	var up := Input.is_action_pressed("p2_up")
	var down := Input.is_action_pressed("p2_down")
	var on_floor := is_on_floor()
	control_lock -= delta
	flash_t -= delta

	# Pose changes.
	if Input.is_action_just_pressed("p2_down") and on_floor:
		if pose == Pose.STAND and absf(x) < 0.5:
			pose = Pose.CROUCH
			_set_size(CROUCH)
		elif pose == Pose.CROUCH:
			pose = Pose.BALL
			_set_size(BALL)
			spinning = false
	if Input.is_action_just_pressed("p2_up"):
		if pose == Pose.BALL and _fits(CROUCH):
			pose = Pose.CROUCH
			_set_size(CROUCH)
		elif pose == Pose.CROUCH and _fits(STAND):
			pose = Pose.STAND
			_set_size(STAND)
	if pose == Pose.CROUCH and absf(x) > 0.5 and _fits(STAND):
		pose = Pose.STAND
		_set_size(STAND)

	# Horizontal movement.
	var speed := BALL_SPEED if pose == Pose.BALL else RUN
	if pose == Pose.CROUCH:
		speed = 0.0
	if absf(x) > 0.2 and pose != Pose.CROUCH:
		facing = signf(x)
	if control_lock <= 0.0:
		var acc := GROUND_ACCEL if on_floor else AIR_ACCEL
		velocity.x = move_toward(velocity.x, x * speed, acc * delta)
	if pose == Pose.CROUCH and absf(x) > 0.2:
		facing = signf(x)

	# Gravity and jumping.
	if on_floor:
		coyote = 0.08
	else:
		coyote -= delta
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	jump_buffer -= delta
	if Input.is_action_just_pressed("p2_jump"):
		jump_buffer = 0.1
	if jump_buffer > 0.0 and pose != Pose.BALL:
		if coyote > 0.0:
			if pose == Pose.CROUCH and _fits(STAND):
				pose = Pose.STAND
				_set_size(STAND)
			velocity.y = -JUMP_V
			jump_buffer = 0.0
			coyote = 0.0
			spinning = absf(x) > 0.3
		elif spinning or not on_floor:
			var wall := 0.0
			if test_move(global_transform, Vector2(6, 0)):
				wall = 1.0
			elif test_move(global_transform, Vector2(-6, 0)):
				wall = -1.0
			if wall != 0.0 and spinning:
				velocity.y = -JUMP_V * 0.92
				velocity.x = -wall * RUN
				facing = -wall
				control_lock = 0.14
				jump_buffer = 0.0
				Util2D.puff(get_parent(), global_position + Vector2(wall * 10, -20), Color(0.8, 0.9, 1.0))
	if Input.is_action_just_released("p2_jump") and velocity.y < 0.0:
		velocity.y *= 0.45

	# Aim.
	var angle := Input.is_action_pressed("p2_angle")
	aim = Vector2(facing, 0)
	if pose == Pose.BALL:
		aim = Vector2.ZERO
	elif angle:
		aim = Vector2(facing, 1).normalized() if down else Vector2(facing, -1).normalized()
	elif up and absf(x) > 0.3:
		aim = Vector2(facing, -1).normalized()
	elif up:
		aim = Vector2(0, -1)
	elif down and not on_floor:
		aim = Vector2(0, 1)
	if angle or up or (down and not on_floor) or charging:
		spinning = false

	var vy_before := velocity.y
	move_and_slide()
	if is_on_floor() and not on_floor:
		spinning = false
		land_squash = clampf(vy_before / 900.0, 0.0, 0.35)
	if pose != Pose.BALL and not is_on_floor() and absf(velocity.x) < 20.0 and velocity.y > 0.0:
		spinning = false
	land_squash = move_toward(land_squash, 0.0, delta * 2.0)
	spin_angle += delta * 22.0 if spinning else 0.0
	roll += velocity.x * delta / 10.0

	# Weapons.
	if pose == Pose.BALL:
		if Input.is_action_just_pressed("p2_fire") and get_tree().get_nodes_in_group("bombs2d").size() < 3:
			var b := Node2D.new()
			b.set_script(preload("res://scripts/bomb2d.gd"))
			b.player = self
			b.add_to_group("bombs2d")
			get_parent().add_child(b)
			b.global_position = global_position + Vector2(0, -10)
	else:
		var missile_mode := Input.is_action_pressed("p2_missile")
		if Input.is_action_just_pressed("p2_fire"):
			if missile_mode:
				if missiles > 0:
					missiles -= 1
					_shot("missile", 3, 520.0, Color(1.0, 0.5, 0.2), 6.0)
				else:
					flash_t = 0.3
			else:
				_shot("beam", 1, 620.0, Color(1.0, 0.9, 0.4), 4.0)
				charging = true
				charge = 0.0
		if charging and Input.is_action_pressed("p2_fire"):
			charge = minf(charge + delta, CHARGE_TIME)
		if Input.is_action_just_released("p2_fire"):
			if charging and charge >= CHARGE_TIME:
				_shot("charge", 4, 560.0, Color(0.55, 0.95, 1.0), 11.0)
			charging = false
			charge = 0.0
	if global_position.y > 2000.0:
		global_position = spawn
		velocity = Vector2.ZERO
	queue_redraw()

func muzzle() -> Vector2:
	var h := -30.0 if pose == Pose.STAND else -18.0
	if aim == Vector2(0, -1):
		return Vector2(facing * 5, h - 22)
	if aim == Vector2(0, 1):
		return Vector2(0, -4)
	return Vector2(aim.x * 20, h + aim.y * 12)

func _shot(kind: String, dmg: int, speed: float, color: Color, r: float) -> void:
	var p := Node2D.new()
	p.set_script(preload("res://scripts/projectile2d.gd"))
	p.dir = aim
	p.kind = kind
	p.dmg = dmg
	p.speed = speed
	p.color = color
	p.radius = r
	p.exclude.append(get_rid())
	get_parent().add_child(p)
	p.global_position = global_position + muzzle()
	spinning = false

func bomb_jump() -> void:
	velocity.y = -430.0

func add_missiles(n: int) -> void:
	max_missiles += n
	missiles = max_missiles
	if hud:
		hud.message("MISSILE EXPANSION  (capacity +%d)" % n)

func _draw() -> void:
	var suit := Color(0.95, 0.55, 0.15)
	var dark := Color(0.55, 0.28, 0.1)
	var visor := Color(0.4, 1.0, 0.75)
	if pose == Pose.BALL:
		draw_circle(Vector2(0, -10), 10, suit)
		var a := roll
		draw_line(Vector2(0, -10) + Vector2(cos(a), sin(a)) * 9, Vector2(0, -10) - Vector2(cos(a), sin(a)) * 9, dark, 3)
		draw_circle(Vector2(0, -10), 3, visor)
		return
	if spinning:
		draw_set_transform(Vector2(0, -22), spin_angle, Vector2.ONE)
		draw_rect(Rect2(-12, -12, 24, 24), suit)
		draw_rect(Rect2(-6, -6, 12, 12), dark)
		draw_set_transform(Vector2.ZERO)
		return
	var h := STAND.y if pose == Pose.STAND else CROUCH.y
	var sq := land_squash * 10.0
	draw_rect(Rect2(-10 - sq / 2, -h + sq, 20 + sq, h - sq), suit)
	draw_rect(Rect2(-10 - sq / 2, -h * 0.35, 20 + sq, 4), dark)
	draw_rect(Rect2(-9, -h + sq, 18, 12), dark)
	draw_rect(Rect2(facing * 1 - 1 + (2 if facing > 0 else -8), -h + 3 + sq, 7, 5), visor)
	var m := muzzle()
	var base := Vector2(facing * 4, m.y - aim.y * 10)
	var cannon := Color(0.75, 0.75, 0.8) if flash_t <= 0.0 else Color(1, 0.3, 0.2)
	draw_line(base, m, cannon, 7)
	if charge > 0.1:
		draw_circle(m, 3 + 6 * charge / CHARGE_TIME, Color(0.6, 1.0, 1.0, 0.8))
