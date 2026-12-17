extends RefCounted
## What the placeable things share: the player, the loose layer, cached box
## meshes and shapes, the point-in-box test the volumes use, and who holds the
## environment override. No class_name on purpose; scripts take it with
##   const Kit := preload("res://engine/entities/kit.gd")

static var _box_meshes := {}     # size -> BoxMesh
static var _box_shapes := {}     # size -> BoxShape3D
static var _env_owner := 0       # instance id of the volume that tinted the world

static func player() -> Player:
	return Game.inst.player if Game.inst else null

## Parent for effects and dropped things: they must outlive a hidden room.
static func fx(from: Node = null) -> Node:
	if Game.inst and Game.inst.world:
		return Game.inst.world.fx
	return from.get_parent() if from else null

static func flash(from: Node, pos: Vector3, color: Color, size := 0.6, time := 0.25) -> void:
	var parent := fx(from)
	if parent:
		Util.flash(parent, pos, color, size, time)

static func message(text: String) -> void:
	if Game.inst and Game.inst.hud:
		Game.inst.hud.message(text)

## An orb at a point, in the loose layer (crates, anything that drops one).
static func orb(at: Vector3, kind := "energy", amount := 10) -> Node:
	if Game.inst == null or Game.inst.world == null:
		return null
	return Ent.loose("orb", at, {"kind": kind, "amount": amount})

static func box_mesh(size: Vector3) -> BoxMesh:
	if not _box_meshes.has(size):
		var bm := BoxMesh.new()
		bm.size = size
		_box_meshes[size] = bm
	return _box_meshes[size]

static func box_shape(size: Vector3) -> BoxShape3D:
	if not _box_shapes.has(size):
		var sh := BoxShape3D.new()
		sh.size = size
		_box_shapes[size] = sh
	return _box_shapes[size]

## A box mesh under parent, with a matching collision shape when parent is a body.
static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh(size)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		cs.shape = box_shape(size)
		cs.position = pos
		parent.add_child(cs)
	return mi

static func mesh(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Volumes: inv is the volume's inverse global transform (kept from _ready),
## half its half size. No allocation, so it can run every physics tick.
static func in_box(inv: Transform3D, half: Vector3, p: Vector3) -> bool:
	var l := inv * p
	return absf(l.x) <= half.x and absf(l.y) <= half.y and absf(l.z) <= half.z

## Standing on a round pad (elevator, save point): within r of its middle and
## no more than a body's height above it.
static func on_pad(p: Node3D, pad: Vector3, r: float, h := 2.2) -> bool:
	var d := p.global_position - pad
	return d.y > -0.4 and d.y < h and d.x * d.x + d.z * d.z < r * r

## One volume at a time may lay a look over the room's (under water, in the
## dark). Releasing is ignored unless you are the one holding it.
static func env_take(who: Object, look: Dictionary) -> void:
	if Game.inst == null or Game.inst.world == null:
		return
	_env_owner = who.get_instance_id()
	Game.inst.world.set_env_override(look)

static func env_release(who: Object) -> void:
	if _env_owner != who.get_instance_id():
		return
	_env_owner = 0
	if Game.inst and Game.inst.world:
		Game.inst.world.set_env_override({})

static func env_held_by(who: Object) -> bool:
	return _env_owner == who.get_instance_id()
