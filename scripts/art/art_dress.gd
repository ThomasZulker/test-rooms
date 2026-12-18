class_name ArtDress
## Swaps a greybox room's static look for its art version, if one exists:
## assets/art2/rooms/<room>[_alarm].glb with its baked lightmap, made offline by
## tools/art2/rooms/<room>.py (loader: Art2). Collision, doors, panels, enemies
## and every scripted node are untouched: only plain static meshes (the room
## builder's merged surfaces, set dressing) are hidden, and the room's static
## lights stop lighting baked meshes (that light is already in the lightmap).
## Scripted objects that have a model (crates, lockers, grates) get it from
## ArtEnts; doors from door() below.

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

## Dress one room: assets/art2/rooms/<room>[_alarm].glb. The alarm state is its
## own model (rooms change shape when the ship goes down).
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
	_prewarm_room2.call_deferred(room_root)
	return true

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
## Scripted objects that have a model (crates, lockers, grates: ArtEnts) get it
## in every room, dressed or not.
static func dress(room_id: String, room_root: Node3D, alarm := false) -> bool:
	if enabled and Art2.has_room(room_id):
		var tree := Engine.get_main_loop() as SceneTree
		var game: Node = tree.get_first_node_in_group("game") if tree else null
		var esc: bool = alarm or (game != null and game.has_method("flag") and game.flag("lv_escape"))
		var ok := dress2(room_id, room_root, esc)
		ArtEnts.dress(room_root)
		return ok
	if enabled:
		ArtEnts.dress(room_root)
	return false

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
