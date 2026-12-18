extends Node3D
## An invisible box that notices the player walking in (body centre).
##   flag       story flag set on entry ("" = none)
##   on_enter   Callable run on entry, no arguments (set by the room file)
##   once       true: fires a single time. With a key it stays fired for
##              good; without one it is fresh again when the room is rebuilt.

const Kit := preload("res://engine/entities/kit.gd")

var size := Vector3(4, 3, 4)
var flag := ""
var once := true
var on_enter := Callable()
var persist_key := ""
var inside := false
var done := false
var fired := 0                 # times it has fired since the room was built
var _inv := Transform3D.IDENTITY
var _half := Vector3.ZERO

func _ready() -> void:
	_inv = global_transform.affine_inverse()
	_half = size / 2.0
	if once and persist_key != "" and State.is_taken(persist_key):
		done = true
		set_physics_process(false)

func _physics_process(_delta: float) -> void:
	var p := Kit.player()
	if p == null:
		return
	var now := Kit.in_box(_inv, _half, p.body_center())
	if now and not inside and not p.dead:
		_fire()
	inside = now

func _fire() -> void:
	fired += 1
	if once:
		done = true
		set_physics_process(false)
		if persist_key != "":
			State.take(persist_key)
	Perf.note("trigger")
	if flag != "":
		State.set_flag(flag)
	if on_enter.is_valid():
		on_enter.call()
