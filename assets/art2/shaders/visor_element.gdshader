shader_type canvas_item;
// Optional look for the HUD line art and text (CLAUDE PROPOSAL): put it on the Control that
// draws the HUD. The art is white with a soft halo baked into alpha; this turns the solid
// part of every stroke white-hot and leaves the halo in the tint colour, like a lit display.
// `flicker` (0..1) makes the whole display stutter (use on damage); `raster` adds faint rows.
uniform float hot : hint_range(0.0, 1.0) = 0.35;
uniform float flicker : hint_range(0.0, 1.0) = 0.0;
uniform float raster : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = COLOR;
	c.rgb = mix(c.rgb, vec3(1.0), smoothstep(0.80, 1.0, c.a) * hot);
	float f = 1.0 - flicker * step(0.55, fract(sin(floor(TIME * 24.0) * 91.7) * 4375.85)) * 0.35;
	f *= 1.0 - raster * 0.25 * step(2.0, mod(FRAGCOORD.y, 3.0));
	c.a *= f;
	COLOR = c;
}
