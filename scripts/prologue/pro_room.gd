extends RoomDef
## Base of the prologue's room files. The engine finds a room by its file in
## res://world/<area>/<id>.gd; for the prologue each of those is one line,
##   extends "res://scripts/prologue/pro_room.gd"
## and everything else comes from the prologue's own contract
## (scripts/prologue/pro_rooms.gd: doors, bounds, flags) and the room's
## builder (scripts/prologue/rooms/<id>.gd, built with the ship kit).
const P := preload("res://scripts/prologue/pro_rooms.gd")

func room_id() -> String:
	return str(get_script().resource_path).get_file().get_basename()

func meta() -> Dictionary:
	return P.meta(room_id())

func build(b: RoomBuilder) -> void:
	if b.dry:          # layout export without nodes: the kit needs the room root
		return
	P.build(b, room_id())
