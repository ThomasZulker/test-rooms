class_name ArtDress
## Swaps a greybox room's static look for its baked art version, if one exists:
## assets/rooms/<room>[_alarm].glb (+ lightmap PNGs next to it), made offline by
## tools/export_room.tscn -> tools/dress_blender.py. Collision, doors, panels,
## enemies and every scripted node are untouched: only plain static meshes
## (Util.box visuals, merged set dressing) are hidden, and the room's static
## lights stop lighting baked meshes (that light is already in the lightmap).

const BAKED_LAYER := 2
static var enabled := true   # tools/export_room turns it off to read the greybox

## True for meshes/lights that belong to the room's static look: no node
## between it and the room root carries a script.
static func is_static(n: Node, room_root: Node) -> bool:
	var p := n
	while p != null and p != room_root:
		if p.get_script() != null:
			return false
		p = p.get_parent()
	return p == room_root

static func statics(room_root: Node) -> Dictionary:
	var out := {"meshes": [], "lights": []}
	var stack: Array[Node] = [room_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n == room_root or not is_static(n, room_root):
			continue
		if n is MeshInstance3D and n.visible:
			out.meshes.append(n)
		elif n is OmniLight3D or n is SpotLight3D:
			out.lights.append(n)
	return out

## The room's lightmap: the alarm bake (red lights) when the alarm is on and one exists.
static func lightmap_for(room_id: String, alarm: bool) -> String:
	var p := "res://assets/rooms/%s_alarm_lm.png" % room_id
	if alarm and ResourceLoader.exists(p):
		return p
	return "res://assets/rooms/%s_lm.png" % room_id

## The art for one of the engine's doors (engine/entities/door.gd calls this at
## the end of its _ready and keeps the result). When a door model exists for
## the rooms on either side (Art2.door_prop), the door's generated look is
## hidden, its collision and all of its logic stay, the model is hung on it
## (turned to the wall) and returned; null means no art: the generated door
## stays as it is. The model's porch stands in front of the engine's own slab,
## so its sidecar lists a few collision boxes ("solids") that are added to the
## door body: the stepped jambs and the arch crown.
static func door(d: Node3D) -> Node3D:
	if not enabled:
		return null
	var prop := Art2.door_prop(str(d.get("a")), str(d.get("b")))
	if prop == "":
		return null
	for c in d.get_children():
		if c is Node3D and not c is CollisionShape3D:
			c.visible = false
	var art := Art2.load_prop(prop)
	var turn := PI / 2.0 if str(d.get("axis")) == "x" else 0.0
	art.rotation.y = turn
	art.set("kind", str(d.get("kind")))
	d.add_child(art)
	if d is CollisionObject3D:
		var rot := Basis(Vector3.UP, turn)
		for b: Array in Art2.sidecar(prop, "props").get("solids", []):
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(b[3], b[4], b[5])
			cs.shape = sh
			cs.transform = Transform3D(rot, rot * Vector3(b[0], b[1], b[2]))
			d.add_child(cs)
	return art

## Level (0 dead .. 1 full) of zone i of a room's switched light circuit, e.g.
## one bay of the nave's main bus; i = -1 sets every zone. Called by the room's
## own script whenever a level changes (and it may be called before the art is
## loaded: the levels are kept on the room and applied by dress2).
static func zone(room_root: Node, i: int, level: float) -> void:
	if room_root == null:
		return
	var lv: Dictionary = room_root.get_meta("zone_levels", {})
	lv[i] = level
	room_root.set_meta("zone_levels", lv)
	Art2.set_zone(room_root.get_node_or_null("Art2"), i, level)
	Fx2.set_zone(room_root.get_node_or_null("Fx2") as Node3D, i, level)

## v2 art (tools/art2, scripts/art/art2.gd): assets/art2/rooms/<room>[_alarm].glb.
## The alarm state is its own model (rooms change shape when the ship goes down).
static func dress2(room_id: String, room_root: Node3D, alarm: bool) -> bool:
	var name := room_id + "_alarm" if alarm and Art2.has_room(room_id + "_alarm") else room_id
	var st := statics(room_root)
	for mi: MeshInstance3D in st.meshes:
		mi.visible = mi.has_meta("art_keep")
	for l: Light3D in st.lights:
		l.light_cull_mask &= ~(1 << (BAKED_LAYER - 1))
	var art := Art2.load_room(name)
	room_root.add_child(art)
	# Scripted set pieces with a v2 model (ships): the model replaces their stand-in meshes.
	for nn: String in Art2.PROP_NODES:
		var holder := room_root.get_node_or_null(nn)
		var prop: String = Art2.PROP_NODES[nn]
		if holder == null or not Art2.has_prop(prop):
			continue
		var have := holder.get_node_or_null(prop)
		for mi in holder.find_children("*", "MeshInstance3D", true, false):
			if have == null or not have.is_ancestor_of(mi):
				mi.visible = false
		if have == null:
			holder.add_child(Art2.load_prop(prop))
	var fx := Fx2.spawn(room_root, Art2.sidecar(name), alarm)
	# A switched light circuit starts dead; the room's script may already have set levels.
	Fx2.set_zone(fx, -1, 0.0)
	var lv: Dictionary = room_root.get_meta("zone_levels", {})
	for zi: int in lv:
		Art2.set_zone(art, zi, lv[zi])
		Fx2.set_zone(fx, zi, lv[zi])
	# The old game has no per-room environment table of its own: set the room's look here.
	# (The reworked engine asks ArtEnv.preset() itself.)
	if not ResourceLoader.exists("res://engine/world/world.gd") and room_root.is_inside_tree():
		_env2.call_deferred(room_root, room_id, alarm)
	_prewarm_room2.call_deferred(room_root)
	return true

static func _env2(room_root: Node3D, room_id: String, alarm: bool) -> void:
	if not is_instance_valid(room_root) or not room_root.is_inside_tree():
		return
	var we: WorldEnvironment = null
	var sun: DirectionalLight3D = null
	for c in room_root.get_tree().root.find_children("*", "WorldEnvironment", true, false):
		we = c
	if we == null:
		return
	for c in we.get_parent().get_children():
		if c is DirectionalLight3D:
			sun = c
	ArtEnv.apply(we.environment, sun, room_id, alarm)

static func _prewarm_room2(room_root: Node3D) -> void:
	if not is_instance_valid(room_root) or not room_root.is_inside_tree():
		return
	var baked: Array = []
	var live: Array = []
	for m: ShaderMaterial in Art2.made:
		if m.shader and m.shader.resource_path.ends_with("prop.gdshader"):
			live.append(m)
		else:
			baked.append(m)
	prewarm(room_root.get_tree(), baked, BAKED_LAYER)
	prewarm(room_root.get_tree(), live, 1)

## Call after a room is built. Returns true if an art version was applied.
static func dress(room_id: String, room_root: Node3D, alarm := false) -> bool:
	if enabled and Art2.has_room(room_id):
		var tree := Engine.get_main_loop() as SceneTree
		var game: Node = tree.get_first_node_in_group("game") if tree else null
		var esc: bool = alarm or (game != null and game.has_method("flag") and game.flag("lv_escape"))
		return dress2(room_id, room_root, esc)
	var p := "res://assets/rooms/%s.glb" % room_id
	if not enabled or not ResourceLoader.exists(p):
		return false
	var st := statics(room_root)
	for mi: MeshInstance3D in st.meshes:
		mi.visible = false
	for l: Light3D in st.lights:
		l.light_cull_mask &= ~(1 << (BAKED_LAYER - 1))
	var art: Node3D = load(p).instantiate()
	room_root.add_child(art)
	var ship := room_root.get_node_or_null("Gunship")
	if ship:
		ship.add_child(gunship())
	apply_lighting(art, room_id, alarm)
	var sw := Node.new()
	sw.set_script(preload("res://scripts/art/alarm_swap.gd"))
	sw.room_id = room_id
	sw.art = art
	room_root.add_child(sw)
	# Make the other lighting variant's materials now too, so the alarm swap
	# does not compile shaders mid-cutscene.
	var other := lightmap_for(room_id, not alarm)
	for k in _kinds(art):
		mat(k, other, not alarm)
	# Deferred: on the first room of a session the player (and its camera)
	# is created right after the room is built.
	_prewarm_room.call_deferred(room_root)
	return true

static func _prewarm_room(room_root: Node3D) -> void:
	if not is_instance_valid(room_root) or not room_root.is_inside_tree():
		return
	prewarm(room_root.get_tree(), _mats.values(), BAKED_LAYER)
	prewarm(room_root.get_tree(), _ship_mats, 1)

## The hunter's gunship model (tools/gunship_blender.py), hull in the arm
## cannon's enamel. Lit in real time (it is not part of the room bake).
static func gunship() -> Node3D:
	if Art2.has_prop("gunship"):       # v2 model (tools/art2/props/gunship.py)
		return Art2.load_prop("gunship")
	var g: Node3D = load("res://assets/props/gunship.glb").instantiate()
	var hull := StandardMaterial3D.new()
	hull.albedo_texture = load("res://textures/armor_albedo.png")
	hull.normal_enabled = true
	hull.normal_texture = load("res://textures/armor_normal.png")
	hull.albedo_color = Color(0.95, 0.5, 0.18)
	hull.metallic = 0.45
	hull.roughness = 0.35
	hull.uv1_triplanar = true
	hull.uv1_scale = Vector3.ONE * 0.5
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			if src and src.resource_name == "hull":
				mi.set_surface_override_material(i, hull)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m and not _ship_mats.has(m):
				_ship_mats.append(m)
	return g

static var _ship_mats: Array = []   # gunship materials, for the prewarm

## (Re)assign the baked materials: normal or alarm lightmap.
static func apply_lighting(art: Node, room_id: String, alarm: bool) -> void:
	_apply(art, lightmap_for(room_id, alarm), alarm)

static func _kinds(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		_kinds(c, out)
	if n is MeshInstance3D:
		for i in n.mesh.get_surface_count():
			var src: Material = n.mesh.surface_get_material(i)
			var k := src.resource_name if src else "panel"
			if not out.has(k):
				out.append(k)
	return out

static var _mats := {}

static func mat(kind: String, lightmap: String, alarm := false) -> Material:
	var key := kind + "|" + lightmap + ("|alarm" if alarm and kind == "glow_light" else "")
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var glow := kind.begins_with("glow")
	if glow:
		m.shader = preload("res://assets/rooms/glow.gdshader")
		var c := Color.from_string(kind.get_slice("_", 1), Color(0.75, 0.92, 1.0))
		if kind == "glow_light" and alarm:
			c = Color(1.0, 0.18, 0.12)
		m.set_shader_parameter("color", c)
	else:
		m.shader = preload("res://assets/sunward/baked.gdshader")
		m.set_shader_parameter("albedo_tex", load("res://assets/rooms/tex_%s_albedo.png" % kind))
		m.set_shader_parameter("normal_tex", load("res://assets/rooms/tex_%s_normal.png" % kind))
		m.set_shader_parameter("light_tex", load(lightmap))
		m.set_shader_parameter("relief", 0.0)
		m.set_shader_parameter("roughness", 0.55)
		m.set_shader_parameter("light_scale", 8.0)
	_mats[key] = m
	Looks.made.append(m)
	return m

static func _apply(n: Node, lm: String, alarm: bool) -> void:
	for c in n.get_children():
		_apply(c, lm, alarm)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.layers = 1 << (BAKED_LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var kind := src.resource_name if src else "panel"
			mi.set_surface_override_material(i, mat(kind, lm, alarm))

## Draw every material once, tiny, right in front of the player's camera, so
## their shaders compile while the room loads instead of the first time each
## comes into view (that first-sight compile is a visible hitch on the Flip).
static func prewarm(tree: SceneTree, mats: Array, layer := 1) -> void:
	var p := tree.get_first_node_in_group("player")
	var cam: Camera3D = p.get("cam") if p else null
	if cam == null:
		return
	var root := Node3D.new()
	cam.add_child(root)
	root.position = Vector3(0, 0, -0.3)
	var q := QuadMesh.new()
	q.size = Vector2(0.002, 0.002)
	var i := 0
	for m in mats:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.layers = 1 << (layer - 1)   # same lights as the real meshes = same shader variant
		mi.position = Vector3((i % 10) * 0.0025, (i / 10) * 0.0025, 0)
		root.add_child(mi)
		i += 1
	tree.create_timer(0.4).timeout.connect(root.queue_free)
