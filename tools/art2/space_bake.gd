extends SceneTree
## Offline: turns the star catalogue (tools/art2/space_stars.txt, written by tex_space.py) into
## assets/art2/space/stars.res: one mesh, a quad per star, read by space_stars.gdshader.
##   godot --headless --path . --script res://tools/art2/space_bake.gd
const R := 2900.0

func _init() -> void:
	var f := FileAccess.open("res://tools/art2/space_stars.txt", FileAccess.READ)
	f.get_line()
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var n := 0
	while not f.eof_reached():
		var l := f.get_csv_line()
		if l.size() < 8:
			continue
		var d := Vector3(float(l[0]), float(l[1]), float(l[2])).normalized() * R
		var c := Color(pow(float(l[5]), 2.2), pow(float(l[6]), 2.2), pow(float(l[7]), 2.2))     # tint, linear
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(d)
			uv.append(corner)
			uv2.append(Vector2(float(l[3]), float(l[4])))
			col.append(c)
		idx.append_array([n * 4, n * 4 + 1, n * 4 + 2, n * 4, n * 4 + 2, n * 4 + 3])
		n += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-R, -R, -R), Vector3(R, R, R) * 2.0)
	DirAccess.make_dir_recursive_absolute("res://assets/art2/space")
	var err := ResourceSaver.save(m, "res://assets/art2/space/stars.res")
	print("stars.res: ", n, " stars, ", n * 2, " triangles, save=", err)
	quit()
