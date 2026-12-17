class_name Ent
## The list of things a room can place: type name -> script. Rooms call
## b.spawn("type", {props}); nothing else in the game needs to know the path.
## Other code can add its own types with Ent.register (or hand b.spawn a
## script path / Script directly).
##
## What every entity can rely on and offer (all optional, duck-typed):
##   persist_key   "room:key", set by the builder when the room gives a key.
##                 Call State.take(persist_key) when used up for good.
##   const ONCE    true: the builder does not create it at all once taken.
##   is_lockable() / aim_pos() / hit(dmg, kind)   lock-on and weapons (see Hit)
##   scannable, scan_name, scan_text, lore_id, log_cat, scan_done()
##   groups: "lockable", "scannable", "flag_listeners" (on_flag(name, value)),
##           "count_listeners" (on_count(name, value)), "powered" (set_powered)
##   on_room_active(on)   the room was shown / hidden

const TYPES := {
	# world objects
	"pickup": "res://engine/entities/pickup.gd",
	"orb": "res://engine/entities/orb.gd",
	"breakable": "res://engine/entities/breakable.gd",
	"crate": "res://engine/entities/crate.gd",
	"mover": "res://engine/entities/mover.gd",
	"panel": "res://engine/entities/panel.gd",
	"lore": "res://engine/entities/lore.gd",
	"gate": "res://engine/entities/gate.gd",
	"elevator": "res://engine/entities/elevator.gd",
	"savepoint": "res://engine/entities/savepoint.gd",
	"hazard": "res://engine/entities/hazard.gd",
	"water": "res://engine/entities/water.gd",
	"lockdown": "res://engine/entities/lockdown.gd",
	"trigger": "res://engine/entities/trigger.gd",
	"grapple": "res://engine/entities/grapple_point.gd",
	"mirror": "res://engine/entities/mirror.gd",
	"sunbeam": "res://engine/entities/sunbeam.gd",
	"seal": "res://engine/entities/seal.gd",
	# enemies
	"drone": "res://engine/enemies/drone.gd",
	"scuttler": "res://engine/enemies/scuttler.gd",
	"skyray": "res://engine/enemies/skyray.gd",
	"bulwark": "res://engine/enemies/bulwark.gd",
	"warden": "res://engine/enemies/warden.gd",
	"lurker": "res://engine/enemies/lurker.gd",
	"swarm": "res://engine/enemies/swarm.gd",
}

static var _extra := {}     # registered at runtime: type -> path or Script
static var _scripts := {}   # cache: type -> Script

static func register(type: String, script) -> void:
	_extra[type] = script
	_scripts.erase(type)

static func has(type: String) -> bool:
	return _extra.has(type) or TYPES.has(type) or type.begins_with("res://")

static func script_of(type) -> Script:
	if type is Script:
		return type
	if _scripts.has(type):
		return _scripts[type]
	var src = _extra.get(type, TYPES.get(type, type if str(type).begins_with("res://") else ""))
	var scr: Script = src if src is Script else (load(src) if src != "" and ResourceLoader.exists(src) else null)
	if scr:
		_scripts[type] = scr
	return scr

## A new, unparented node of that type (its script decides the node class).
static func make(type) -> Node:
	var scr := script_of(type)
	if scr == null:
		push_error("Ent: unknown entity type '%s'" % str(type))
		return null
	var n: Node = ClassDB.instantiate(scr.get_instance_base_type())
	n.set_script(scr)
	return n

## Spawn something at runtime (shots, orbs, effects) into the world's loose
## layer; it is cleared when the player travels to another area.
static func loose(type, pos: Vector3, props := {}) -> Node:
	var n := make(type)
	if n == null:
		return null
	for k in props:
		n.set(k, props[k])
	if n is Node3D:
		n.position = pos
	Game.inst.world.fx.add_child(n)
	return n

static func player() -> Player:
	return Game.inst.player if Game.inst else null
