extends Node
## Title-menu entry for the art showcase: starts the game in the Sandfall Ruins
## showcase room (Sunward Court) instead of the Landing Hall.
func _ready() -> void:
	var game: Node = load("res://room3d.tscn").instantiate()
	game.current = "sunward"
	add_child(game)
	game.player.global_position = SunwardCourt.SPAWN
	game.player.spawn = SunwardCourt.SPAWN
	game.player.yaw = 0.0
	game.hud.message("SANDFALL RUINS: SUNWARD COURT (ART SHOWCASE)")
	ArtDress.prewarm(get_tree(), SunwardCourt.warm_mats())
