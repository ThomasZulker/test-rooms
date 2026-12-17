extends Node
## WORKAROUND for a shared file (scripts/player3d.gd), kept inside the
## Whitewall rooms because they are the only ones that need it.
##
## player3d.gd ends its _physics_process with a hard-coded floor:
##     if global_position.y < -20.0: global_position = spawn; velocity = ZERO
## Whitewall is built down to y -47 (door DB1 is at y -30), so below y -20
## the player is put back on its spawn point and stopped on every frame.
## The room's own kill_y (pro_rooms.info, -80 here) is already handled by
## room3d.gd, so that line is not needed for these rooms.
##
## While a Whitewall room is loaded and the player is below WATCH_Y, this node
## switches the player's own physics tick off and runs the same steps itself,
## without that last test. Above WATCH_Y the player runs untouched.
##
## DELETE THIS FILE (and the two M.keepers() calls that add it) once
## player3d.gd uses the room's kill_y instead of -20. If player3d.gd's
## _physics_process gains a step, copy it into _tick() below.

const WATCH_Y := -17.0       # 3 m above the hard-coded floor: a fall covers 0.5 m a frame

var _driving := false

func _ready() -> void:
	add_to_group("ba_deep")
	process_physics_priority = -100      # before the player, so the hand-over loses no frame

func _player() -> Node:
	var g := get_tree().get_first_node_in_group("game")
	return g.player if g and is_instance_valid(g.player) else null

func _physics_process(delta: float) -> void:
	var pl := _player()
	if pl == null:
		return
	# Two Whitewall rooms can be loaded at once: only the first keeper drives.
	if get_tree().get_first_node_in_group("ba_deep") != self:
		_driving = false
		return
	var deep: bool = pl.global_position.y < WATCH_Y
	if deep != _driving:
		_driving = deep
		pl.set_physics_process(not deep)
	if _driving:
		_tick(pl, delta)

## player3d.gd's _physics_process, minus the y < -20 reset.
func _tick(pl: Node, delta: float) -> void:
	if pl.cutscene:
		pl.velocity.x = 0.0
		pl.velocity.z = 0.0
		pl.velocity.y = maxf(pl.velocity.y - 30.0 * delta, -pl.MAX_FALL) if not pl.is_on_floor() else 0.0
		pl.move_and_slide()
		return
	pl.cooldown -= delta
	pl.denied_t -= delta
	pl.hurt_t -= delta
	pl.stun_t -= delta
	pl.fire_block_t -= delta
	pl._visor_input()
	if Input.is_action_just_pressed("morph") and (pl.morphed or pl.has_power("morph")):
		pl._toggle_morph()
	if pl.morphed:
		pl._ball(delta)
	else:
		pl._stand(delta)
	pl.mouse_delta = Vector2.ZERO
	pl.touch_look = Vector2.ZERO

func _exit_tree() -> void:
	# Hand the player back (another keeper, if one is loaded, takes over next frame).
	var pl := _player()
	if pl:
		pl.set_physics_process(true)
