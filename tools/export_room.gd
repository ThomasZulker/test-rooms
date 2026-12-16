extends Node
## Dumps rooms' static look (meshes as world-space triangles, with a material
## tag) and static lights to JSON, for tools/dress_blender.py.
## godot --headless --path . res://tools/export_room.tscn -- out_dir room1,room2 [flag=value ...]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	var ids: PackedStringArray = args[1].split(",")
	ArtDress.enabled = false
	var game: Node = load("res://room3d.tscn").instantiate()
	add_child(game)
	for a in args.slice(2):
		var kv := a.split("=")
		game.flags[kv[0]] = kv[1] == "true"
	var tags := {}
	for k in game.builder.m:
		tags[game.builder.m[k]] = k
	for k in ["rock", "floor", "metal", "boulder", "sandstone", "sand"]:
		tags[Looks.room(k)] = k
	tags[Props.dark_mat()] = "dark"
	for id in ids:
		for r in game.rooms.keys():
			game.unload_room(r)
		await get_tree().process_frame
		game.load_room(id)
		var root: Node3D = game.rooms[id]
		var st := ArtDress.statics(root)
		var meshes := []
		for mi: MeshInstance3D in st.meshes:
			if root.get_node_or_null("Gunship") and root.get_node("Gunship").is_ancestor_of(mi):
				continue   # replaced by the gunship model, not baked
			var m: Material = mi.material_override
			var tag: String = mi.get_meta("tag", tags.get(m, ""))   # kit meshes carry their tag
			if tag == "" and m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				tag = ("glow_" if sm.emission_enabled or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else "color_") + sm.albedo_color.to_html(false)
			var x := mi.global_transform
			if mi.mesh is BoxMesh:
				meshes.append({"box": true, "size": _v(mi.mesh.size), "origin": _v(x.origin), "basis": [_v(x.basis.x), _v(x.basis.y), _v(x.basis.z)], "tag": tag})
			else:
				var tris := []
				for s in mi.mesh.get_surface_count():
					var arr: Array = mi.mesh.surface_get_arrays(s)
					var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var idx = arr[Mesh.ARRAY_INDEX]
					var order: Array = range(v.size()) if idx == null or idx.is_empty() else Array(idx)
					for i in order:
						var p: Vector3 = x * v[i]
						tris.append_array([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)])
				meshes.append({"box": false, "tris": tris, "tag": tag})
		var lights := []
		for l: Light3D in st.lights:
			lights.append({"pos": _v(l.global_position), "color": _v(Vector3(l.light_color.r, l.light_color.g, l.light_color.b)), "energy": l.light_energy, "range": l.get("omni_range") if l is OmniLight3D else l.get("spot_range")})
		var info: Dictionary = game.Rooms.info(id) if false else load("res://scripts/rooms3d.gd").info(id)
		var sp: AABB = info.space[0]
		var f := FileAccess.open(out_dir.path_join(id + ".json"), FileAccess.WRITE)
		# Prologue kit rooms also record what each piece is ("elements") and where
		# hand-made things should go ("anchors"): see scripts/prologue/kit.gd.
		f.store_string(JSON.stringify({"room": id, "space": [_v(sp.position), _v(sp.size)], "meshes": meshes, "lights": lights,
			"elements": root.get_meta("elements", []), "anchors": root.get_meta("anchors", [])}))
		print("EXPORTED ", id, " meshes=", meshes.size(), " lights=", lights.size())
	get_tree().quit()

func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
