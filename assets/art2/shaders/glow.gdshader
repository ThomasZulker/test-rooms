// Lamp glass, windows, screens: plain emissive colour with a soft view falloff
// so a lamp reads as a lit volume, not a flat sticker.
shader_type spatial;
render_mode unshaded;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 3.0;
uniform float rim = 0.35;      // darkening toward grazing angles
uniform float flicker = 0.0;
uniform float breathe = 0.0;   // slow swell (status lights that a script owns)
uniform float strobe = 0.0;    // fast even pulse (a lock waiting on something)
void fragment() {
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.6);
	float fl = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 13.0 + sin(TIME * 5.3) * 4.0)) * step(0.6, fract(sin(floor(TIME * 3.0)) * 43758.5));
	fl *= 1.0 + breathe * sin(TIME * 1.7) - strobe * (0.5 + 0.5 * sin(TIME * 20.0)) * 0.7;
	ALBEDO = color.rgb * energy * mix(1.0 - rim, 1.0, f) * fl * COLOR.rgb;
}
