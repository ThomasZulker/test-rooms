extends Node3D
## Art for the Crusader supply crate (assets/art2/props/crate.glb, 1.1 m, and
## crate_small.glb, 0.62 m). Art2.load_prop() attaches this to the prop's root.
##   var art := Art2.load_prop("crate")     # origin: centre of the base, on the floor
##   add_child(art)
##   art.burst()     # the crate breaks: its panels fly off, tumble and are gone in 0.8 s
## burst() parents the debris to the crate's own parent, so the crate node (and
## this art with it) can be freed in the same frame.
const LIFE := 0.8
## Turn each crate a different way (by where it stands) so the stencil numbers vary.
var vary_facing := true
var _shards: Array[MeshInstance3D] = []
var _homes: Array = []
var _done := false

func _ready() -> void:
	_homes = Art2.sidecar(scene_file_path.get_file().get_basename(), "props").get("shards", [])
	for i in range(1, 17):
		var s := find_child("Shard%d" % i, true, false) as MeshInstance3D
		if s == null:
			break
		s.visible = false
		_shards.append(s)
	if vary_facing:
		var p := global_position
		rotation.y += floorf(fposmod(p.x * 7.3 + p.z * 3.1 + p.y, 4.0)) * PI / 2.0

func burst() -> void:
	if _done or not is_inside_tree():
		return
	_done = true
	var host: Node = get_parent()
	if host and host.get_parent():
		host = host.get_parent()
	if host == null:
		host = get_tree().current_scene
	var holder := Node3D.new()
	holder.name = "CrateDebris"
	host.add_child(holder)
	holder.global_transform = global_transform
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tw := holder.create_tween().set_parallel(true)
	for i in _shards.size():
		var s := _shards[i]
		var h: Array = _homes[i] if i < _homes.size() else [0.0, 0.5, 0.0, 0.0, 1.0, 0.0]
		var home := Vector3(h[0], h[1], h[2])
		var n := Vector3(h[3], h[4], h[5])
		s.get_parent().remove_child(s)
		holder.add_child(s)
		s.position = home
		s.visible = true
		var vel := n * rng.randf_range(1.6, 3.0) + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(1.8, 3.4), rng.randf_range(-0.9, 0.9))
		var spin := Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0))
		tw.tween_method(_fly.bind(s, home, vel, spin), 0.0, LIFE, LIFE)
	tw.chain().tween_callback(holder.queue_free)
	visible = false

## Static on purpose: the tween must not depend on this node, which is freed
## with the crate while the panels are still in the air.
static func _fly(t: float, s: Node3D, p0: Vector3, v: Vector3, w: Vector3) -> void:
	var p := p0 + v * t + Vector3(0.0, -9.8, 0.0) * 0.5 * t * t
	p.y = maxf(p.y, 0.03)
	s.position = p
	s.rotation = w * t
	s.scale = Vector3.ONE * clampf((LIFE - t) / 0.2, 0.0, 1.0)
