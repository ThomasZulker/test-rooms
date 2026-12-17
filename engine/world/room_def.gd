class_name RoomDef
extends RefCounted
## Base class of a room file. One room = one script in res://world/<area>/<id>.gd
## (the file name is the room id, the folder is its area unless meta says
## otherwise). RoomDB finds them by scanning the folder: there is no central
## list to edit.
##
## meta() keys (all optional except bounds):
##   name       shown when you walk in ("Landing Hall")
##   area       region key (default: the folder name)
##   bounds     [AABB, ...] the room's volume, world space: "which room am I in"
##   kill_y     falling below this puts you back at the room entry (default -20)
##   doors      [{id, pos, axis: "x"|"z", kind: "beam"|"missile", to: "<room id>",
##               lock: "<flag>"}]  declare each door once, in either room
##   env        environment preset name, or a Dictionary of overrides
##   alarm_flag story flag that switches the room's art to its alarm variant
##   variants_on [flag or counter names]: the room is rebuilt when one changes
##   spawn      {pos, yaw} where "start here" puts the player (menus, tests)
##
## build(b) describes the room through the RoomBuilder. It can run long before
## the player walks in (neighbouring rooms are built in the background and kept
## hidden), so it must not assume the player is inside and must only touch its
## own nodes.

func meta() -> Dictionary:
	return {}

func build(_b: RoomBuilder) -> void:
	pass
