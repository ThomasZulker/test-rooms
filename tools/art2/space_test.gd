extends Node3D
## Review rig for Space2 in the art viewer (the viewer cannot set properties, so they come from the environment):
##   SPACE_BURN=0.85 SPACE_SPIN=0 SPACE_PDIR=0.25,-0.38,1 godot --path . --rendering-driver opengl3 \
##     res://tools/art2/view.tscn -- --script=res://tools/art2/space_test.gd --out=/tmp/space_v "0,1.7,31.3,180,0"
## SPACE_SILL=1 adds a stand-in for the hangar: the sill under the bay mouth and the pointed arch round it.
## SPACE_INFO=1 prints texture formats and VRAM bytes.
func _ready() -> void:
	var s := Space2.new()
	s.name = "Space"
	if OS.has_environment("SPACE_PDIR"):
		var f := OS.get_environment("SPACE_PDIR").split(",")
		s.planet_dir = Vector3(float(f[0]), float(f[1]), float(f[2]))
	if OS.has_environment("SPACE_SUN"):
		var f := OS.get_environment("SPACE_SUN").split(",")
		s.sun_dir = Vector3(float(f[0]), float(f[1]), float(f[2]))
	if OS.has_environment("SPACE_BURN"):
		s.burn = float(OS.get_environment("SPACE_BURN"))
	if OS.has_environment("SPACE_SPIN"):
		s.spin = float(OS.get_environment("SPACE_SPIN"))
	if OS.has_environment("SPACE_DIST"):
		s.planet_dist = float(OS.get_environment("SPACE_DIST"))
	add_child(s)
	print("SPACE sun_dir=", s.sun_dir, " planet_dir=", s.planet_dir)
	if OS.get_environment("SPACE_SILL") == "1":
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.02, 0.025, 0.035)
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for b: Array in [[Vector3(0, -2.6, 39.25), Vector3(60, 4.8, 0.5)], [Vector3(-16, 6, 39.25), Vector3(8, 22, 0.5)], [Vector3(16, 6, 39.25), Vector3(8, 22, 0.5)]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = b[1]
			mi.mesh = bm
			mi.position = b[0]
			mi.material_override = dark
			add_child(mi)
	if OS.get_environment("SPACE_INFO") == "1":
		var total := 0
		for n in ["sky", "planet_face", "planet_clouds", "sun", "fire"]:
			var t: Texture2D = load("res://assets/art2/space/%s.png" % n)
			var img := t.get_image()
			var real := img.get_data().size()
			var rgba := 0
			var w := img.get_width()
			var h := img.get_height()
			while true:
				rgba += w * h * 4
				if w == 1 and h == 1:
					break
				w = maxi(1, w >> 1)
				h = maxi(1, h >> 1)
			total += rgba
			print("TEX %s %dx%d format=%d mipmaps=%s bytes=%d as_rgba8_with_mips=%d" % [n, img.get_width(), img.get_height(), img.get_format(), img.has_mipmaps(), real, rgba])
		print("TEX total as RGBA8 with mipmaps: %d bytes (%.1f MB)" % [total, total / 1048576.0])
