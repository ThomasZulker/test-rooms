// Fx2 air field: the film that holds the air in across an open bay mouth.
// (Claude proposal.) One quad; everything outside the pointed-arch opening is cut.
// Nearly invisible straight on, brighter at grazing angles, a bright thread along the
// arch and the sill, slow ripple interference in a hex lattice, a pulse now and then.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D hex : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(10.0, 8.0);     // quad width, height (m)
uniform float span = 10.0;               // arch opening width
uniform float spring = 4.0;              // springing height above the quad's bottom edge
uniform float rise = 4.0;                // apex height above the springing
uniform vec4 color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform float strength = 1.0;
uniform float cell = 0.16;               // hex side (m)
uniform float clock = 0.0;
varying vec2 pm;

void vertex() {
	pm = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y);
}

void fragment() {
	float axm = abs(pm.x);
	float hw = span * 0.5;
	float c = max((rise * rise - hw * hw) / span, 0.0);
	float r = hw + c;
	float d = min(hw - axm, pm.y);
	if (pm.y > spring) {
		d = min(d, r - length(vec2(axm + c, pm.y - spring)));
	}
	float inside = smoothstep(0.0, 0.015, d);
	float t = clock;
	float graze = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float hx = texture(hex, pm / (cell * vec2(1.7320508, 3.0))).r;
	float r1 = sin(length(pm - vec2(sin(t * 0.13) * span * 0.4, spring * 0.6 + cos(t * 0.11) * 1.5)) * 4.0 - t * 1.3);
	float r2 = sin(length(pm - vec2(cos(t * 0.09) * span * 0.3, spring * 1.3)) * 2.9 + t * 0.9);
	float rip = 0.5 + 0.25 * (r1 + r2);
	// a pulse that climbs the field, and one that crosses it
	float py = fract(t / 7.0) * (size.y * 1.8) - size.y * 0.2;
	float px = (fract(t / 11.0 + 0.4) - 0.5) * size.x * 2.2;
	float pulse = exp(-pow((pm.y - py) / 0.35, 2.0)) + 0.7 * exp(-pow((pm.x - px + pm.y * 0.3) / 0.3, 2.0));
	float line = exp(-d * 26.0) + 0.3 * exp(-d * 4.0);
	float g2 = graze * graze;
	float a = (0.003 + 0.10 * g2) * (0.4 + 0.6 * rip)
		+ hx * (0.006 + 0.16 * g2) * rip
		+ hx * pulse * 0.10
		+ line * (0.32 + 0.16 * rip) + pulse * line * 0.4;
	float dist = length(VERTEX);
	ALBEDO = color.rgb * (a * inside * strength * smoothstep(0.15, 1.2, dist));
}
