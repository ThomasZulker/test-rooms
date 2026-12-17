extends Node3D
## Viewer helper for the ship door (not shipped in game):
##   tools/art2/view.tscn --studio --script=res://tools/art2/props/door_debug.gd
## Stands doors side by side, 8 m apart along x from x = 0, each in one state,
## inside a plain dark wall so the porch reads as it does in a room.
## Options: environment variable DOOR_DEBUG, comma separated:
##   states=shut,missile,locked,pending,half,open   which doors to stand up (default: all six)
##   at=x,y,z     where the first door stands (default 0,0,0)
##   solids       show the collision boxes of the porch
##   nowall       leave the wall out
##   bark         call deny() on every door just before the pictures
func _ready() -> void:
	var states := ["shut", "missile", "locked", "pending", "half", "open"]
	var at := Vector3.ZERO
	var solids := false
	var wall := true
	var bark := false
	for a in OS.get_environment("DOOR_DEBUG").split(";", false):
		if a.begins_with("states="):
			states = Array(a.substr(7).split(","))
		elif a.begins_with("at="):
			var f := a.substr(3).split(",")
			at = Vector3(float(f[0]), float(f[1]), float(f[2]))
		elif a == "solids":
			solids = true
		elif a == "nowall":
			wall = false
		elif a == "bark":
			bark = true
	var sc := Art2.sidecar("door_cr", "props")
	var d := float(sc.get("half_depth_m", 1.0))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.22, 0.26)
	wm.roughness = 0.85
	var i := 0
	for st: String in states:
		var door := Art2.load_prop("door_cr")
		door.position = at + Vector3(8.0 * i, 0, 0)
		add_child(door)
		match st:
			"missile":
				door.kind = "missile"
				door.sync(false, false, false)
			"locked":
				door.sync(true, false, false)
			"pending":
				door.sync(false, true, false)
			"half":
				door.sync(false, false, true)
				door.open_t = 0.8
				door.set_process(false)
			"open":
				door.sync(false, false, true)
			_:
				door.sync(false, false, false)
		if bark:
			door.deny()
		if wall:
			# the wall round the 6 x 6 hole: two piers and a lintel
			for b in [[Vector3(-3.5, 4.0, 0), Vector3(1.0, 8.0, 2 * d)], [Vector3(3.5, 4.0, 0), Vector3(1.0, 8.0, 2 * d)], [Vector3(0, 7.0, 0), Vector3(6.0, 2.0, 2 * d)]]:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = b[1]
				mi.mesh = bm
				mi.material_override = wm
				mi.position = door.position + b[0]
				add_child(mi)
		if solids:
			for b: Array in sc.get("solids", []):
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(b[3], b[4], b[5])
				mi.mesh = bm
				mi.position = door.position + Vector3(b[0], b[1], b[2])
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(1, 0.1, 0.5, 0.3)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mi.material_override = m
				add_child(mi)
		i += 1
