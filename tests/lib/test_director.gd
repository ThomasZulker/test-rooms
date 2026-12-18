extends Node
## A director for tests: notes that it started and how often it was told of a restore.
var game: Game
var restores := 0

func _ready() -> void:
	game.restored.connect(func(_pt): restores += 1)
