extends Node3D
## The "Fx2" holder of one room (made by Fx2.spawn). Keeps the effect clock running,
## drives the few real lights that follow an effect (spark flashes, beacons, fire and
## lamp flicker) and switches lights off when the camera is far away.

var alarm := false
var group_nodes := {}
var kinds := {}
var screens: Array = []        # {mm: MultiMesh, cus: PackedColorArray}
var clocked: Array = []        # per-room materials that need the clock (air fields)
var flickers: Array = []       # {l: light, e: energy, f: amount, s: seed}
var flashes: Array = []        # {l, s: emitter seed, p: period, e: energy}   (sparks)
var beacons: Array = []        # {l, ph: phase, p: period, e: energy}
var zones := {}                # zone -> {inst: [[MultiMesh, index, colour]], lights: [{l, e, d}], nodes: [shaft meshes]}  (Fx2.set_zone)
var _cull_t := 0.0
var _lights: Array[Light3D] = []

func _ready() -> void:
	for gn: Node in group_nodes.values():
		for n in gn.get_children():
			if n is Light3D:
				_lights.append(n)

func _process(delta: float) -> void:
	Fx2.tick(delta)
	if not is_visible_in_tree():
		return
	var t := Fx2.clock
	for m: ShaderMaterial in clocked:
		m.set_shader_parameter("clock", t)
	for d: Dictionary in flickers:
		var l: Light3D = d.l
		var s: float = d.s
		l.light_energy = d.e * (1.0 - d.f * (0.5 + 0.5 * sin(t * 11.0 + s) * sin(t * 7.3 + s * 1.7)))
	for d: Dictionary in flashes:      # same burst clock as fx_particle.gdshader mode 2
		var x: float = t / d.p + d.s
		var age: float = fposmod(x, 1.0) * d.p - fposmod((floorf(x) + 1.0) * 0.618034 + d.s, 1.0) * 0.45 * d.p
		var k := 0.0
		if age >= 0.0:
			k = exp(-age * 16.0)
		if age >= 0.16:
			k += 0.7 * exp(-(age - 0.16) * 16.0)
		var l: Light3D = d.l
		l.light_energy = d.e * k
	for d: Dictionary in beacons:      # brightest as each of the two beams comes round
		var l: Light3D = d.l
		l.light_energy = d.e * (0.3 + 0.7 * pow(absf(cos(TAU * (t / d.p + d.ph))), 4.0))
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.3
		var cam := get_viewport().get_camera_3d()
		if cam:
			var cp := cam.global_position
			for l in _lights:
				l.visible = l.global_position.distance_to(cp) < Fx2.FAR + (l as OmniLight3D).omni_range
