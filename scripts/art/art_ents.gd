class_name ArtEnts
## Models for the game's own scripted objects (CLAUDE PROPOSAL looks): supply
## crates, wall lockers (arms / aid / muster stations), duct grates and the
## hold's sleeping sentries. Called
## by ArtDress.dress() for every room once it is built. Nothing in the objects'
## own files changes: their generated meshes are hidden (never freed), a model
## from assets/art2/props is hung on them, and their collision, scan data and
## logic stay exactly as they are. With ArtDress.enabled false (every test)
## nothing here runs.
const CRATE := "res://engine/entities/crate.gd"
const BREAKABLE := "res://engine/entities/breakable.gd"
const STATION := "res://scripts/prologue/station.gd"
const DYN := "res://scripts/prologue/dyn.gd"     # the prologue's moving set pieces: dressed by node name
const TAG := "art_ent"

static func dress(room_root: Node3D) -> void:
	if room_root == null:
		return
	for n in room_root.get_children():
		var s: Script = n.get_script()
		if s == null or n.has_meta(TAG) or not n.is_node_ready():
			continue
		match s.resource_path:
			CRATE:
				_crate(n, room_root)
			BREAKABLE:
				_breakable(n, room_root)
			STATION:
				_station(n)
			DYN:
				if String(n.name).begins_with("SentryStandby"):
					_standby_sentry(n)

## Hide what the object drew for itself (collision shapes and lights stay).
static func _hide(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.visible = false

static func _crate(c: Node3D, room_root: Node3D) -> void:
	if str(c.get("look")) != "crate":
		return
	var size: Vector3 = c.get("size")
	var prop := "crate_small" if maxf(size.x, size.z) < 0.85 else "crate"
	if not Art2.has_prop(prop):
		return
	c.set_meta(TAG, prop)
	_hide(c)
	var art := Art2.load_prop(prop)
	var s0: float = Art2.sidecar(prop, "props").get("size", 1.1)
	art.scale = size / s0
	c.add_child(art)
	art.arm(c, room_root)

static func _breakable(b: Node3D, room_root: Node3D) -> void:
	var size: Vector3 = b.get("size")
	var prop := ""
	match str(b.get("need")):
		"bomb":
			# a grate: thin one way, about a metre the other two
			if minf(size.x, size.z) <= 0.4 and maxf(size.x, size.z) <= 2.4 and size.y <= 2.4:
				prop = "grate_cr"
	if prop == "" or not Art2.has_prop(prop):
		return
	b.set_meta(TAG, prop)
	_hide(b)
	var art := Art2.load_prop(prop)
	var sc: Dictionary = Art2.sidecar(prop, "props")
	var w0: float = sc.get("width", 1.2)
	var h0: float = sc.get("height", 1.1)
	if size.x < size.z:        # the model is thin along z
		art.rotation.y = PI / 2.0
		art.scale = Vector3(size.z / w0, size.y / h0, 1.0)
	else:
		art.scale = Vector3(size.x / w0, size.y / h0, 1.0)
	b.add_child(art)
	art.arm(b, room_root)

static func _station(s: Node3D) -> void:
	if not Art2.has_prop("locker_cr"):
		return
	s.set_meta(TAG, "locker_cr")
	_hide(s)
	var art := Art2.load_prop("locker_cr")
	art.set("kind", str(s.get("kind")))
	s.add_child(art)

## A deck sentry asleep on its plinth (the hold): the sentry model, head down
## in its collar and shutter shut. Its collision and its scan point stay.
static func _standby_sentry(n: Node3D) -> void:
	if not Art2.has_prop("sentry_cr"):
		return
	n.set_meta(TAG, "sentry_cr")
	_hide(n)
	var art := Art2.load_prop("sentry_cr")
	art.set("standby", true)
	n.add_child(art)
