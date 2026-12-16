extends Node
## Lives in a dressed room: when the alarm flag flips while the room is loaded,
## swaps the baked meshes to the matching lightmap (and light-strip colour).
var room_id := ""
var art: Node

func _ready() -> void:
	add_to_group("flag_listeners")

func on_flag(name: String, value: bool) -> void:
	if name == "sh_escape" and art:
		ArtDress.apply_lighting(art, room_id, value)
