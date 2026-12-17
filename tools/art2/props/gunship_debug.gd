extends Node3D
## Viewer helper for the gunship (not shipped in game): tools/art2/view.tscn --script=res://tools/art2/props/gunship_debug.gd
## Options come from the environment variable GUNSHIP_DEBUG, comma separated:
##   boxes (collision overlay), hangar (dark floor, cold key from behind, warm fill, the heirloom lamp light),
##   thrust=0..1, ramp=0..1, gear=0..1
func _ready() -> void:
	var boxes := false
	var hangar := false
	var thrust := -1.0
	var rampv := -1.0
	var gearv := -1.0
	for a in OS.get_environment("GUNSHIP_DEBUG").split(",", false):
		if a == "boxes":
			boxes = true
		elif a == "hangar":
			hangar = true
		elif a.begins_with("thrust="):
			thrust = float(a.substr(7))
		elif a.begins_with("ramp="):
			rampv = float(a.substr(5))
		elif a.begins_with("gear="):
			gearv = float(a.substr(5))
	var ship := get_parent().get_node_or_null("gunship")
	if ship:
		if thrust >= 0.0:
			ship.set_meta("thrust", thrust)
		if rampv >= 0.0:
			ship.ramp = rampv
		if gearv >= 0.0:
			ship.gear = gearv
	if boxes:
		for b in [[Vector3(0, 1.9, -0.3), Vector3(3.4, 2.6, 8.6)], [Vector3(0, 1.5, 1.2), Vector3(7.6, 0.5, 3.2)]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = b[1]
			mi.mesh = bm
			mi.position = b[0]
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1, 0.1, 0.5, 0.28)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = m
			add_child(mi)
	if hangar:
		var fl := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(80, 80)
		fl.mesh = pm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.07, 0.075, 0.085)
		fm.roughness = 0.55
		fm.metallic = 0.2
		fl.material_override = fm
		add_child(fl)
		# cold key from behind and above (the bay mouth / planet light), warm low fill from the hangar side
		for l in [[Vector3(-3, 7, 13), Color(0.62, 0.8, 1.0), 3.4, 34.0], [Vector3(7, 2.2, -4), Color(1.0, 0.7, 0.42), 1.5, 20.0],
				[Vector3(-8, 3, -6), Color(1.0, 0.76, 0.5), 0.8, 22.0]]:
			var o := OmniLight3D.new()
			o.position = l[0]
			o.light_color = l[1]
			o.light_energy = l[2]
			o.omni_range = l[3]
			o.omni_attenuation = 0.8
			add_child(o)
		var lamp := OmniLight3D.new()            # the scripted heirloom lamp on the shelf (prologue adds this in game)
		lamp.position = Vector3(0.9, 1.9, 4.2)
		lamp.light_color = Color(1.0, 0.7, 0.4)
		lamp.light_energy = 0.5
		lamp.omni_range = 3.0
		add_child(lamp)
