class_name Enemy
extends CharacterBody3D
## Base of every enemy kind (docs/ENEMIES.md lists them). A kind is a short
## script that extends this and gives three things:
##
##   _init()   its stats and its state table:  max_hp = 5 ... ai(AI, "patrol")
##   _look()   its collision shape and generated look (parts go under `look`)
##   st_<state>_enter() / st_<state>(delta) / st_<state>_exit()   what a state does
##
## The state machine is Prime's (docs/PRIME_REFERENCE.md, "Enemy AI"): named
## states, and for each state a list of transitions. A transition is
## [next_state, trigger, trigger, ...]; a trigger is [name] or [name, number];
## all triggers of a transition must hold; the first transition that holds is
## taken, at most one per tick, and each state entry rolls a fresh `rnd`.
##
##   const AI := {
##       "patrol": [["rear", ["see", 10.0], ["level", 2.0]]],
##       "rear":   [["charge", ["timer", 0.45]]],
##       "charge": [["patrol", ["touched"]], ["patrol", ["out_of_range", 12.0]]],
##   }
##
## Triggers are methods t_<name>(number) -> bool, so a kind adds its own by
## writing one; "!name" means "not". Built in: timer, in_range, out_of_range,
## see, lost_sight, level, hit, hit_charged, hp_below, random, locked, done,
## touched, slot.
##
## Rule for every kind: damage only comes out of a state that was entered
## through a visible wind-up of at least 0.35 s (`tell(k)` ramps the glow).
## Body contact only hurts while `contact_on` is set by such a state.
##
## The base does the rest: hit points, the damage table, hit flash, stagger
## and freeze, death and the orb, lock-on and scan data, senses, contact
## damage, and standing still while the hunter is in a cutscene or down.

const Shot := preload("res://engine/enemies/enemy_shot.gd")
const SENSE_EVERY := 0.2      # seconds between line-of-sight rays (five a second per enemy)
const EDGE_EVERY := 0.1       # seconds between floor-ahead rays while walking
const LAYER := 4              # physics layer 3: shots, blasts and lock-on rays hit it, the hunter does not stand on it
const WORLD := 1              # layer 1: rooms, doors, the hunter
const FLASH_TIME := 0.12

# ---- what a kind sets in _init() (a room may override any of it as a prop)
var kind := ""                # type name: art file, docs
var max_hp := 3
## Damage multiplier per hit kind; a kind not listed counts as 1 ("other" sets
## the default), 0 is immune. "charged" multiplies on top for charged shots.
var vuln: Dictionary = {}
var stagger: Dictionary = {}  # hit kind (or "charged") -> seconds it reels
var after_stagger := &""      # state entered after reeling ("" = the same one again)
var freeze_time := 2.5        # seconds a Frost hit holds it still (0 = cannot be frozen)
var contact_dmg := 0          # body contact, only while contact_on
var contact_r := 0.7
var contact_push := 1.0
var drop_chance := 0.8        # chance of an energy orb on death
var sense_range := 0.0        # how far it sees (0 = it does not look)
var sense_cone := 360.0       # degrees, around the way the model faces
var gravity := 0.0            # ground kinds: 35
var eye_h := 0.0              # aim point (and eye) above the origin
var foot_h := 0.0             # origin above the soles (floor-ahead check)
var solid := false            # true: the hunter cannot walk through it (it is on the world layer too)
var slot_name := ""           # kinds that share attack slots name them the same
var sets_vel := false         # the kind keeps `vel` itself (the swarm: its nearest member's)
var die_color := Color(1.0, 0.55, 0.2)
var die_size := 2.5

# ---- props every kind takes
var home := Vector3.INF       # where it lives (default: where it was placed)
var scannable := true
var scan_name := ""
var scan_text := ""
var log_cat := "Creatures"

# ---- live state (read by states, triggers and tests)
var hp := 0
var dead := false
var vel := Vector3.ZERO       # for the hunter's lead aim
var pl: Player                # the hunter, looked up on the first tick
var to_pl := Vector3.ZERO     # from the eye to the hunter's body centre, this tick
var pl_dist := INF
var seen := false             # sees the hunter within sense_range right now
var unseen_t := 0.0           # seconds since it last did
var state := &""
var state_t := 0.0
var rnd := 0.0                # 0..1, rolled on every state entry
var done := false             # a state sets it; trigger "done"
var was_hit := false          # hurt since the state began
var hit_charged := false      # ...by a charged shot
var touched := false          # its contact hurt the hunter since the state began
var contact_on := false
var blocked := false          # walk() was stopped by a ledge or a wall this tick
var hit_t := 0.0
var frozen_t := 0.0
var stagger_t := 0.0
var model: Node3D             # turns to face things; holds `look` and the art model
var look: Node3D              # the generated look
var art: Node3D               # res://assets/art2/enemies/<kind>.tscn when it exists
var tell_mat: StandardMaterial3D   # this enemy's own glow, driven by tell()
var tell_dim := Color(0.5, 0.2, 0.1)
var tell_hot := Color(1.0, 0.8, 0.45)

var _ai: Dictionary = {}
var _cur: Array = []          # compiled record of the current state
var _start := &""
var _parts: Array[MeshInstance3D] = []
var _part_mats: Array[Material] = []
var _anim: AnimationPlayer
var _skip: Array[RID] = []
var _los_t := 0.0
var _los_ok := false
var _edge_t := 0.0
var _edge_ok := true
var _edge_dir := Vector3.ZERO
var _grounded := false
var _rest_t := 0.0
var _stagger_len := 0.0
var _slot_key := ""
var _held := false

static var _tables := {}      # Script -> compiled state table (shared by every enemy of the kind)
static var _art := {}         # kind -> PackedScene or null
static var _slots := {}       # "name@room" -> how many hold it
static var _ray: PhysicsRayQueryParameters3D
static var _born := 0
static var _tink_ms := 0

# ---------------------------------------------------------------- for kinds to override
## Collision shape and generated look. Parts go under `look` (use part()).
func _look() -> void:
	pass

## Called after the look (or the art model) is in place: fetch joints here.
func _bind() -> void:
	pass

## Every tick before the state runs, whatever the state (a drone's orbit).
func tick(_delta: float) -> void:
	pass

## Just took `dmg` and is still alive.
func _hurt(_dmg: int, _kind: String) -> void:
	pass

## Can it be hurt at all right now (a hidden lurker cannot)?
func _vulnerable() -> bool:
	return true

func is_lockable() -> bool:
	return not dead

func aim_pos() -> Vector3:
	return global_position + Vector3(0, eye_h, 0)

# ---------------------------------------------------------------- set-up
func _ready() -> void:
	collision_layer = LAYER | WORLD if solid else LAYER
	collision_mask = WORLD
	if home.is_finite():
		position = home
	else:
		home = position
	hp = max_hp
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	look = Node3D.new()
	look.name = "Look"
	model.add_child(look)
	_look()
	_load_art()
	_bind()
	add_to_group("enemies")
	add_to_group("lockable")
	if scannable:
		add_to_group("scannable")
	_skip = [get_rid()]
	# Spread the sight rays of a room full of enemies over different frames.
	_los_t = SENSE_EVERY * float(_born % 6) / 6.0
	_edge_t = EDGE_EVERY * float(_born % 3) / 3.0
	_born += 1
	if slot_name != "":
		_slot_key = "%s@%d" % [slot_name, get_parent().get_instance_id()]
	state = _start

func _exit_tree() -> void:
	free_slot()

func _load_art() -> void:
	if kind == "":
		return
	if not _art.has(kind):
		var path := "res://assets/art2/enemies/%s.tscn" % kind
		_art[kind] = load(path) if ResourceLoader.exists(path) else null
	var scene: PackedScene = _art[kind]
	if scene:
		_use_art(scene)

## The art team's model replaces the generated one (docs/ENEMIES.md, "Art
## models"). If it has an AnimationPlayer, the animation named like the state
## is played on entry; if its root has set_tell(k), wind-ups call it with
## 0..1; its meshes flash white when hit and turn pale when frozen like the
## generated parts do.
func _use_art(scene: PackedScene) -> void:
	var inst := scene.instantiate()
	art = inst as Node3D
	if art == null:
		inst.free()
		return
	model.add_child(art)
	look.visible = false
	_anim = art.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var meshes := art.find_children("*", "MeshInstance3D", true, false)
	if art is MeshInstance3D:
		meshes.append(art)
	for mi: MeshInstance3D in meshes:
		_parts.append(mi)
		_part_mats.append(mi.material_override)

func add_sphere(r: float, at := Vector3.ZERO) -> CollisionShape3D:
	var sh := SphereShape3D.new()
	sh.radius = r
	return _add_shape(sh, at)

func add_box(size: Vector3, at := Vector3.ZERO) -> CollisionShape3D:
	var sh := BoxShape3D.new()
	sh.size = size
	return _add_shape(sh, at)

func add_capsule(r: float, height: float, at := Vector3.ZERO) -> CollisionShape3D:
	var sh := CapsuleShape3D.new()
	sh.radius = r
	sh.height = height
	return _add_shape(sh, at)

func _add_shape(sh: Shape3D, at: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.position = at
	add_child(cs)
	return cs

## One piece of the look. Pieces that flash white when hit and turn pale when
## frozen (the body) keep `flashes`; glowing bits pass false.
func part(mesh: Mesh, mat: Material, at := Vector3.ZERO, parent: Node3D = null, flashes := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else look).add_child(mi)
	if flashes:
		_parts.append(mi)
		_part_mats.append(mat)
	return mi

## A named pivot in the generated look (a head, a wing, an arm).
func joint(jname: String, at := Vector3.ZERO, parent: Node3D = null) -> Node3D:
	var j := Node3D.new()
	j.name = jname
	j.position = at
	(parent if parent else look).add_child(j)
	return j

## The node the code animates under that name: the art model's if it has
## one, else the generated look's.
func bone(jname: String) -> Node3D:
	var j: Node = art.find_child(jname, true, false) if art else null
	if not (j is Node3D):
		j = look.find_child(jname, true, false)
	return j as Node3D

## Change the normal material of a flashing part (a cracked shell).
func set_part_mat(mi: MeshInstance3D, mat: Material) -> void:
	var i := _parts.find(mi)
	if i >= 0:
		_part_mats[i] = mat
		_tint()

func own_glow(dim: Color, hot: Color) -> StandardMaterial3D:
	tell_dim = dim
	tell_hot = hot
	tell_mat = EnemyLook.new_glow(dim, 1.0)
	return tell_mat

## Wind-up glow, k = 0 (rest) .. 1 (about to strike). Smooth: call it every
## tick of the wind-up with the share of the time that has passed.
func tell(k: float) -> void:
	if tell_mat:
		var c := tell_dim.lerp(tell_hot, k)
		tell_mat.albedo_color = c
		tell_mat.emission = c
		tell_mat.emission_energy_multiplier = 1.0 + 5.0 * k
	if art and art.has_method("set_tell"):
		art.set_tell(k)

# ---------------------------------------------------------------- state machine
func ai(table: Dictionary, start: String) -> void:
	var scr: Script = get_script()
	if not _tables.has(scr):
		_tables[scr] = _compile(table)
	_ai = _tables[scr]
	_start = StringName(start)
	state = _start

## State table -> {state: [enter, update, exit, [[next, trigger, arg, wanted, ...], ...]]}
func _compile(table: Dictionary) -> Dictionary:
	var out := {}
	for s: String in table:
		var rec: Array = [&"", &"", &"", []]
		var names := ["st_%s_enter" % s, "st_" + s, "st_%s_exit" % s]
		for i in 3:
			if has_method(names[i]):
				rec[i] = StringName(names[i])
		for tr: Array in table[s]:
			if not table.has(tr[0]):
				push_error("Enemy %s: state '%s' goes to unknown state '%s'" % [kind, s, tr[0]])
				continue
			var c: Array = [StringName(tr[0])]
			for j in range(1, tr.size()):
				var trig: Array = tr[j]
				var tname: String = trig[0]
				var method := "t_" + tname.trim_prefix("!")
				if not has_method(method):
					push_error("Enemy %s: unknown trigger '%s'" % [kind, tname])
					continue
				c.append(StringName(method))
				c.append(float(trig[1]) if trig.size() > 1 else 0.0)
				c.append(not tname.begins_with("!"))
			rec[3].append(c)
		out[StringName(s)] = rec
	return out

func goto(s: StringName) -> void:
	if not _ai.has(s):
		push_error("Enemy %s: no state '%s'" % [kind, s])
		return
	if not _cur.is_empty() and _cur[2] != &"":
		call(_cur[2])
	state = s
	_cur = _ai[s]
	state_t = 0.0
	rnd = randf()
	done = false
	was_hit = false
	hit_charged = false
	touched = false
	if _cur[0] != &"":
		call(_cur[0])
	if _anim and _anim.has_animation(s):
		_anim.play(s)

func _run_ai(delta: float) -> void:
	if _cur.is_empty():
		if _ai.is_empty():
			return
		goto(_start)
	state_t += delta
	for tr: Array in _cur[3]:
		var ok := true
		var i := 1
		var n := tr.size()
		while i < n:
			if bool(call(tr[i], tr[i + 1])) != tr[i + 2]:
				ok = false
				break
			i += 3
		if ok:
			goto(tr[0])
			break
	if _cur[1] != &"":
		call(_cur[1], delta)

# ---- triggers
func t_timer(a: float) -> bool:
	return state_t >= a

func t_in_range(a: float) -> bool:
	return pl_dist <= a

func t_out_of_range(a: float) -> bool:
	return pl_dist > a

## Sees the hunter (within `a` metres if given, else anywhere in sense_range).
func t_see(a: float) -> bool:
	return seen and (a <= 0.0 or pl_dist <= a)

func t_lost_sight(a: float) -> bool:
	return unseen_t >= a

## The hunter is within `a` metres of its own height (same floor).
func t_level(a: float) -> bool:
	return absf(pl.global_position.y - (global_position.y - foot_h)) <= a

func t_hit(_a: float) -> bool:
	return was_hit

func t_hit_charged(_a: float) -> bool:
	return hit_charged

func t_hp_below(a: float) -> bool:
	return hp <= max_hp * a

func t_random(a: float) -> bool:
	return rnd < a

func t_locked(_a: float) -> bool:
	return pl.lock_target == self

func t_done(_a: float) -> bool:
	return done

func t_touched(_a: float) -> bool:
	return touched

## Fewer than `a` enemies of this room hold the attack slot (or it holds one).
func t_slot(a: float) -> bool:
	return _held or int(_slots.get(_slot_key, 0)) < int(a)

func take_slot() -> void:
	if not _held and _slot_key != "":
		_held = true
		_slots[_slot_key] = int(_slots.get(_slot_key, 0)) + 1

func free_slot() -> void:
	if _held:
		_held = false
		_slots[_slot_key] = int(_slots.get(_slot_key, 1)) - 1

# ---------------------------------------------------------------- frame
func _physics_process(delta: float) -> void:
	if dead:
		return
	if pl == null or not is_instance_valid(pl):
		pl = Ent.player()
		if pl == null:
			return
	if hit_t > 0.0:               # the hit flash ends even if a cutscene has begun
		hit_t -= delta
		if hit_t <= 0.0:
			_tint()
	if pl.cutscene or pl.dead:
		vel = Vector3.ZERO
		return
	var before := global_position
	to_pl = pl.body_center() - aim_pos()
	pl_dist = to_pl.length()
	if sense_range > 0.0:
		_los_t -= delta
		seen = sees_player(sense_range, sense_cone)
		unseen_t = 0.0 if seen else unseen_t + delta
	if frozen_t > 0.0:
		frozen_t -= delta
		if frozen_t <= 0.0:
			_tint()
		if gravity > 0.0:
			walk(Vector3.ZERO, delta)
	elif stagger_t > 0.0:
		stagger_t -= delta
		model.rotation.x = 0.35 * sin(PI * clampf(stagger_t / _stagger_len, 0.0, 1.0))
		if gravity > 0.0:
			walk(Vector3.ZERO, delta)
		if stagger_t <= 0.0:
			model.rotation.x = 0.0
			goto(after_stagger if after_stagger != &"" else state)
	else:
		tick(delta)
		_run_ai(delta)
		if dead:
			return
		if contact_on and contact_dmg > 0 and pl.hurt_t <= 0.0 and Util.touching(pl, global_position, contact_r):
			pl.hurt(contact_dmg, global_position, contact_push)
			touched = true
	if not sets_vel:
		vel = (global_position - before) / delta

# ---------------------------------------------------------------- senses
func dist_to_player() -> float:
	var p := Ent.player()
	return p.body_center().distance_to(aim_pos()) if p else INF

## The hunter is within `rng` metres, inside a cone of `cone_deg` degrees
## around the way the model faces, with nothing solid between. The ray is
## cast at most once every SENSE_EVERY seconds; between casts the last answer
## stands.
func sees_player(rng: float, cone_deg := 360.0) -> bool:
	if pl == null:
		pl = Ent.player()
		if pl == null:
			return false
	var to := pl.body_center() - aim_pos()
	var d := to.length()
	if d > rng:
		return false
	if cone_deg < 360.0 and d > 0.01 and facing().angle_to(to) > deg_to_rad(cone_deg * 0.5):
		return false
	if _los_t <= 0.0:
		_los_t = SENSE_EVERY
		var r := ray(aim_pos(), pl.body_center())
		_los_ok = r.is_empty() or r.collider == pl
	return _los_ok

## A ray against the rooms and the hunter (not other enemies), ignoring itself.
func ray(from: Vector3, to: Vector3, mask := WORLD) -> Dictionary:
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
	_ray.from = from
	_ray.to = to
	_ray.collision_mask = mask
	_ray.exclude = _skip
	return get_world_3d().direct_space_state.intersect_ray(_ray)

## Unit vector the model faces along the ground.
func facing() -> Vector3:
	var a := rotation.y + model.rotation.y
	return Vector3(-sin(a), 0, -cos(a))

# ---------------------------------------------------------------- moving
## Turn the model toward a direction, easing (rate: higher is snappier).
func face(dir: Vector3, rate: float, delta: float) -> void:
	if dir.x * dir.x + dir.z * dir.z > 0.0001:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z) - rotation.y, 1.0 - exp(-rate * delta))

## Ground movement for kinds with gravity: heads for the wanted velocity,
## falls, and will not walk off a ledge (`blocked` says it was stopped).
## Standing still on the floor costs nothing.
func walk(want: Vector3, delta: float, accel := 20.0) -> void:
	blocked = false
	var moving := want.x != 0.0 or want.z != 0.0
	if moving and _grounded:
		_edge_t -= delta
		var dir := Vector3(want.x, 0, want.z).normalized()
		if _edge_t <= 0.0 or dir.dot(_edge_dir) < 0.8:
			_edge_t = EDGE_EVERY
			_edge_dir = dir
			# From 0.4 m above the soles to 0.6 m below them. It must start above
			# the floor: a ray that starts on or in a surface does not hit it
			# (a kind whose origin is at its soles never found the floor).
			var from := global_position + dir * 0.9 + Vector3(0, 0.4 - foot_h, 0)
			_edge_ok = not ray(from, from + Vector3(0, -1.0, 0)).is_empty()
		if not _edge_ok:
			want = Vector3.ZERO
			blocked = true
	elif _grounded and velocity.x == 0.0 and velocity.z == 0.0:
		_rest_t -= delta
		if _rest_t > 0.0:
			return
		_rest_t = 0.5
	velocity.y = -0.5 if _grounded else maxf(velocity.y - gravity * delta, -30.0)
	velocity.x = move_toward(velocity.x, want.x, accel * delta)
	velocity.z = move_toward(velocity.z, want.z, accel * delta)
	move_and_slide()
	_grounded = is_on_floor()
	if moving and is_on_wall():
		blocked = true

# ---------------------------------------------------------------- hits and death
func hit(dmg: int, hit_kind: String) -> void:
	if dead:
		return
	var m: float = vuln.get(hit_kind, vuln.get("other", 1.0))
	if Hit.charged:
		m *= float(vuln.get("charged", 1.0))
	if m <= 0.0 or dmg <= 0 or not _vulnerable():
		no_effect()
		return
	var d := maxi(1, roundi(dmg * m))
	hp -= d
	was_hit = true
	hit_charged = hit_charged or Hit.charged
	unseen_t = 0.0
	if hp <= 0:
		die()
		return
	_hurt(d, hit_kind)
	if art and art.has_method("set_hurt"):      # the model shows its wounds: 0 whole .. 1 nearly gone
		art.set_hurt(1.0 - float(hp) / max_hp)
	hit_t = FLASH_TIME
	if hit_kind == "frost" and freeze_time > 0.0:
		frozen_t = freeze_time
	_tint()
	var reel: float = stagger.get("charged" if Hit.charged else hit_kind, 0.0)
	if reel > 0.0 and frozen_t <= 0.0:
		stagger_t = reel
		_stagger_len = reel
		free_slot()

## The hit did nothing: a grey spark where it landed, and that is all.
func no_effect() -> void:
	var now := Time.get_ticks_msec()
	if now - _tink_ms < 80:
		return
	_tink_ms = now
	var at := Hit.pos if Hit.pos.distance_squared_to(aim_pos()) < 9.0 else aim_pos()
	Util.flash(fx(), at, Color(0.7, 0.7, 0.7), 0.5, 0.15)

## Gone: effect, maybe an orb, out of every group, freed.
func die(drop := true) -> void:
	if dead:
		return
	dead = true
	hp = mini(hp, 0)
	free_slot()
	for g in ["enemies", "lockable", "scannable"]:
		if is_in_group(g):
			remove_from_group(g)
	Util.flash(fx(), aim_pos(), die_color, die_size, 0.45)
	if drop and randf() < drop_chance and Game.inst and Ent.script_of("orb") != null:
		Ent.loose("orb", aim_pos(), {"amount": 20 if randf() < 0.25 else 10, "kind": "energy"})
	queue_free()

func _tint() -> void:
	var over: Material = EnemyLook.flash_mat() if hit_t > 0.0 else (EnemyLook.frozen_mat() if frozen_t > 0.0 else null)
	for i in _parts.size():
		_parts[i].material_override = over if over else _part_mats[i]

## Where loose things go (shots, flashes): the world's, not the room's.
func fx() -> Node:
	return Game.inst.world.fx if Game.inst and Game.inst.world else get_parent()

## Fire a slow bolt (engine/enemies/enemy_shot.gd).
func shoot(from: Vector3, dir: Vector3, speed: float, dmg: int, color := Color(1.0, 0.35, 0.25)) -> Node3D:
	var s := Node3D.new()
	s.set_script(Shot)
	s.dir = dir.normalized()
	s.speed = speed
	s.dmg = dmg
	s.color = color
	s.exclude = _skip
	s.position = from
	fx().add_child(s)
	return s
