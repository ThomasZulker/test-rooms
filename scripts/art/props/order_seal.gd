extends Node3D
## Visual of an Order seal (CLAUDE PROPOSAL): red sealing-glass poured into an
## iron collar over one iron bar. Model: tools/art2/props/order_seal.py.
## Attached by Art2.load_prop("order_seal") / ("order_seal_iron"). Faces +Z.
## It is only the look: collision, scanning and the hit logic stay in
## scripts/prologue/order_seal.gd, which calls:
##
##   pulse = 0.0 .. 1.0   how hard the glass smoulders (0 = resting glow)
##   shatter()            the glass bursts: Glass goes at once, the Bar (and the
##                        Bands of the iron-bound seal) drop away, 10 to 14 red
##                        shards fly and are gone in under a second. The Collar
##                        stays on the door with a few teeth of glass in it.
##   broken               true after shatter()

const SMOULDER := 3.0       # glass emission at pulse 0 (the mask keeps it low)
const PULSE_GAIN := 2.4     # extra at pulse 1
const SHARD_GLOW := 4.5     # shards flare for the instant they exist

var broken := false
var pulse := 0.0:
	set(v):
		pulse = clampf(v, 0.0, 1.0)
		if _glass_mat:
			_glass_mat.set_shader_parameter("emit_energy", SMOULDER * (1.0 + PULSE_GAIN * pulse))

var _glass_mat: ShaderMaterial

func _ready() -> void:
	var g := get_node_or_null("Glass") as MeshInstance3D
	if g and g.mesh and g.mesh.get_surface_count() > 0:
		var m := g.get_surface_override_material(0) as ShaderMaterial
		if m:
			# own copy: the trim-sheet material is shared by every Order prop
			_glass_mat = m.duplicate()
			g.set_surface_override_material(0, _glass_mat)
	var s := get_node_or_null("Shard") as Node3D
	if s:
		s.visible = false
	var t := get_node_or_null("Teeth") as Node3D
	if t:
		# modelled away from the seal (clean ambient occlusion): put it on the collar
		t.position = Vector3.ZERO
		t.visible = broken
	pulse = pulse

func shatter() -> void:
	if broken:
		return
	broken = true
	var g := get_node_or_null("Glass") as Node3D
	if g:
		g.visible = false
	var t := get_node_or_null("Teeth") as Node3D
	if t:
		t.visible = true
	if not is_inside_tree():
		for nm: String in ["Bar", "Bands"]:
			var n := get_node_or_null(nm) as Node3D
			if n:
				n.visible = false
		return
	var down := global_basis.inverse() * Vector3.DOWN
	_drop(get_node_or_null("Bar") as Node3D, down, 0.0)
	_drop(get_node_or_null("Bands") as Node3D, down, 0.04)
	_burst(down)

## The iron falls off the door: a short tumble, then hidden.
func _drop(n: Node3D, down: Vector3, delay: float) -> void:
	if n == null:
		return
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(_fall.bind(n, n.position, down, randf_range(-5.0, 5.0)), 0.0, 1.0, 0.45)
	tw.tween_callback(n.hide)

static func _fall(t: float, n: Node3D, p0: Vector3, down: Vector3, spin: float) -> void:
	if not is_instance_valid(n):
		return
	var time := t * 0.45
	n.position = p0 + Vector3(0, 0, 1.6) * time + down * (4.9 * time * time)
	n.basis = Basis(Vector3.BACK, spin * time) * Basis(Vector3.RIGHT, 3.0 * time)
	n.scale = Vector3.ONE * maxf(1.0 - t * t * t, 0.001)

func _burst(down: Vector3) -> void:
	var src := get_node_or_null("Shard") as MeshInstance3D
	if src == null or src.mesh == null:
		return
	# The shards live on the seal's parent (the room), so they finish their
	# flight even if the seal itself is freed in the same frame.
	var host: Node = get_parent()
	if host and host.get_parent() is Node3D:
		host = host.get_parent()
	if host == null:
		host = self
	var holder := Node3D.new()
	holder.name = "SealShards"
	host.add_child(holder)
	holder.global_transform = global_transform
	var base := _glass_mat if _glass_mat else (src.get_surface_override_material(0) as ShaderMaterial)
	var mat: ShaderMaterial = base.duplicate() if base else null
	if mat:
		mat.set_shader_parameter("emit_energy", SHARD_GLOW)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tw := holder.create_tween().set_parallel(true)
	for i in rng.randi_range(10, 14):
		var sh := MeshInstance3D.new()
		sh.mesh = src.mesh
		if mat:
			sh.set_surface_override_material(0, mat)
		sh.layers = src.layers
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(sh)
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.32
		var p0 := Vector3(cos(a) * r, sin(a) * r, 0.2)
		var out := rng.randf_range(0.5, 2.6)
		var v := Vector3(cos(a) * out, sin(a) * out, rng.randf_range(1.8, 4.6)) - down * rng.randf_range(0.0, 1.5)
		var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var life := rng.randf_range(0.45, 0.85)
		var size := Vector3(rng.randf_range(0.5, 1.5), rng.randf_range(0.5, 1.5), rng.randf_range(0.6, 1.8))    # no two alike
		tw.tween_method(_fly.bind(sh, p0, v, down * 9.8, axis, rng.randf_range(6.0, 18.0), size, life), 0.0, 1.0, life)
	tw.finished.connect(holder.queue_free)

## One shard: thrown out of the wall, falls, spins and shrinks to nothing
## (no alpha fade: the Compatibility renderer ignores per-instance transparency).
static func _fly(t: float, sh: MeshInstance3D, p0: Vector3, v: Vector3, g: Vector3, axis: Vector3, spin: float, size: Vector3, life: float) -> void:
	if not is_instance_valid(sh):
		return
	var time := t * life
	sh.position = p0 + v * time + g * (0.5 * time * time)
	sh.basis = Basis(axis, spin * time) * Basis.from_scale(size * maxf(1.0 - t * t, 0.001))
