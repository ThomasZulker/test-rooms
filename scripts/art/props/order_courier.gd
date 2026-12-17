extends Node3D
## The Order's courier (CLAUDE PROPOSAL): a windowless black iron coffin of a
## ship with one polished brass sounding bell under the keel. No lamps, no
## markings. Model: tools/art2/props/order_courier.py. Attached by Art2.load_prop.
##
##   embers   0..1 (and above): glow of the two engine-throat grilles. 0 = cold.
##   hangers  show the drop links from the lifting eyes up to the cradle
##            (y = 3.8 in prop space). Set false when the ship leaves the cradle
##            or when the roof cradle reaches down to the eyes itself.
## Nothing else moves. The bell is its own node ("Bell", pivot at the hang
## point) in case a scene wants to swing it.

const EMBER_ENERGY := 2.4      # emission at embers = 1 (dull: well under a lamp)

var embers := 1.0:
	set(v):
		embers = v
		_apply()
var hangers := true:
	set(v):
		hangers = v
		var h := get_node_or_null("Hangers") as Node3D
		if h:
			h.visible = v

var _mat: ShaderMaterial
var _t := 0.0

func _ready() -> void:
	var e := get_node_or_null("Embers") as MeshInstance3D
	if e and e.mesh and e.mesh.get_surface_count() > 0:
		var m := e.get_surface_override_material(0) as ShaderMaterial
		if m:
			# own copy: the trim sheet material is shared with every other Order prop
			_mat = m.duplicate()
			e.set_surface_override_material(0, _mat)
	hangers = hangers
	_apply()

func _process(delta: float) -> void:
	if _mat == null or embers <= 0.0:
		return
	_t += delta
	_apply()

func _apply() -> void:
	if _mat == null:
		return
	# embers breathe a little; they never flicker like a lamp
	var breath := 0.88 + 0.08 * sin(_t * 1.3) + 0.04 * sin(_t * 3.1 + 1.7)
	_mat.set_shader_parameter("emit_energy", EMBER_ENERGY * maxf(embers, 0.0) * breath)
