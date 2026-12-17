class_name Fx2
## Effects for v2 art rooms, spawned from the "fx" anchors in a room's sidecar
## JSON (tools/art2: Kit.anchor(kind, pos, dir, **params)).
## STUB: only "lamp" (a real-time light for moving things; the room itself is baked).

static func spawn(room_root: Node3D, sidecar: Dictionary, alarm := false) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Fx2"
	room_root.add_child(holder)
	for fx: Dictionary in sidecar.get("fx", []):
		var p := Vector3(fx.pos[0], fx.pos[1], fx.pos[2])
		match fx.kind:
			"lamp":
				var l := OmniLight3D.new()
				l.position = p
				l.light_color = Color(fx.color[0], fx.color[1], fx.color[2])
				l.light_energy = fx.get("energy", 1.0)
				l.omni_range = fx.get("range", 8.0)
				l.shadow_enabled = false
				l.light_cull_mask = 1      # dynamic things only: the room's own light is baked
				holder.add_child(l)
	return holder
