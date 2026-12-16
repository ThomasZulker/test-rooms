extends OmniLight3D
## Candle flicker: small, slow wobble of energy (no shadows).
var base := -1.0
var t := 0.0
func _process(d: float) -> void:
	if base < 0.0:
		base = light_energy
	t += d
	light_energy = base * (0.85 + 0.1 * sin(t * 7.3) + 0.05 * sin(t * 17.1 + 1.3))
