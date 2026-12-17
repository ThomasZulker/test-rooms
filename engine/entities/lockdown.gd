extends Node3D
## Holds doors shut until a room is dealt with. It only ever locks while the
## player is in its room, so it cannot lock you out. Once lifted it stays
## lifted if it has a `sets` flag or a key; otherwise it comes back with the
## room (and its enemies).
##   doors   [door ids]
##   until   "clear": no living enemy left in the room; or a story flag name
##   sets    story flag set when it lifts ("" = none)

const Kit := preload("res://engine/entities/kit.gd")
const POLL := 0.2              # seconds between looks: enemy counting is a group scan

var doors: Array = []
var until := "clear"
var sets := ""
var persist_key := ""
var room_id := ""
var lifted := false
var holding := false
var _t := 0.0

func _ready() -> void:
	lifted = (sets != "" and State.flag(sets)) or (persist_key != "" and State.is_taken(persist_key))
	if until != "clear":
		add_to_group("flag_listeners")

func on_flag(name: String, value: bool) -> void:
	if name == until and value:
		_t = 0.0               # look again on the next tick

func met() -> bool:
	if until == "clear":
		return Game.inst.world.enemies_in(room_id).is_empty()
	return State.flag(until)

func _physics_process(delta: float) -> void:
	if lifted or Game.inst == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = POLL
	if met():
		_lift()
	elif Game.inst.world.current == room_id:
		_hold(true)            # every look: cheap, and a door made since is held too
	elif holding:
		_hold(false)           # only what we locked: another script's lock is left alone

func _hold(on: bool) -> void:
	holding = on
	var held: Dictionary = Game.inst.world.doors
	for id in doors:
		if held.has(id):
			held[id].locked = on

func _lift() -> void:
	lifted = true
	if holding:
		_hold(false)
	Perf.note("lockdown lifted")
	if persist_key != "":
		State.take(persist_key)
	if sets != "":
		State.set_flag(sets)
	if Game.inst.world.current == room_id:
		Kit.message("DOORS UNLOCKED")

func on_room_active(on: bool) -> void:
	if not on:
		_let_go()

func _exit_tree() -> void:
	_let_go()

func _let_go() -> void:
	if holding and Game.inst and Game.inst.world:
		_hold(false)
