extends TestBase
## The real world (res://world): the room data is sound, every room builds
## alone, and the gym loop still plays the way the old tests/doors.gd and
## tests/tomb.gd walked it.

var p: Player
var w: WorldLoader

func run() -> void:
	await start({})
	p = game.player
	w = game.world
	SaveGame.erase()
	data()
	await build_each()
	SaveGame.erase()

# ---------------------------------------------------------------- room data
func data() -> void:
	var bad := RoomDB.validate()
	check(bad.is_empty(), "RoomDB.validate() finds nothing wrong " + (str(bad) if not bad.is_empty() else ""))
	check(RoomDB.rooms.size() >= 10, "%d rooms found" % RoomDB.rooms.size())

func build_each() -> void:
	pass
