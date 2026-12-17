// Fx2 console screens: every screen of a room in one MultiMesh (one draw call).
// Rows of invented data glyphs that type out and scroll (Claude proposal), or bars,
// or a scope trace. Instance: basis = orientation * (w, h), COLOR.rgb = phosphor colour,
// CUSTOM = (phase, kind 0 text / 1 bars / 2 wave, alert 0/1, aspect w/h).
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D glyphs : filter_linear_mipmap, repeat_disable;
uniform float clock = 0.0;
varying vec4 cd;
varying vec3 tint;

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	cd = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
}

void fragment() {
	float t = clock + cd.x * 50.0;
	float alert = step(0.5, cd.z);
	vec3 c = mix(tint, vec3(1.0, 0.16, 0.08), alert);
	float lum = 0.0;
	float rows = 11.0;
	float cols = floor(rows * cd.w / 0.62);
	vec2 m = UV * 1.08 - 0.04;                               // margin
	float inb = step(0.0, m.x) * step(m.x, 1.0) * step(0.0, m.y) * step(m.y, 1.0);
	if (cd.y < 0.5) {
		float rate = mix(1.3, 4.0, alert);
		float sc = floor(t * rate);
		float fr = fract(t * rate);
		vec2 g = vec2(m.x * cols, m.y * rows);
		float row = floor(g.y) + sc;
		float col = floor(g.x);
		float len = 2.0 + floor(h1(row * 3.17 + cd.x * 91.0) * (cols - 3.0));
		float ind = floor(h1(row * 1.73) * 2.5);
		float last = step(rows - 1.5, floor(g.y));
		float shown = mix(len, floor(fr * (len + 2.0)), last);
		float gi = 1.0 + floor(h1(row * 17.3 + col * 7.1) * 14.99);
		gi *= step(0.16, h1(row * 5.1 + col * 3.3));           // word gaps
		vec2 f = fract(g);
		vec2 guv = (vec2(mod(gi, 4.0), floor(gi / 4.0)) + vec2(0.08 + f.x * 0.84, 0.06 + f.y * 0.88)) * 0.25;
		float on = step(ind, col) * step(col, ind + shown - 1.0);
		lum = texture(glyphs, guv).r * on;
		float cur = last * step(abs(col - (ind + shown)), 0.5) * step(0.5, fract(t * 2.5)) * step(0.12, f.x) * step(f.x, 0.88) * step(0.1, f.y) * step(f.y, 0.9);
		lum = max(lum, cur * 0.9);
		lum *= 0.55 + 0.45 * step(0.75, h1(row * 2.9));          // some rows brighter
	} else if (cd.y < 1.5) {
		float nb = floor(cols * 0.6);
		float b = floor(m.x * nb);
		float hgt = 0.15 + 0.75 * abs(sin(t * (0.6 + h1(b) * 1.7) + b * 1.9)) * (0.5 + 0.5 * h1(b * 3.1 + floor(t * 1.5)));
		float seg = step(0.18, fract(m.y * 16.0));
		lum = step(1.0 - m.y, hgt) * step(0.15, fract(m.x * nb)) * seg * (0.6 + 0.4 * step(0.8, 1.0 - m.y));
	} else {
		float y = 0.5 + 0.28 * sin(m.x * 11.0 + t * 3.0) * sin(m.x * 3.1 - t * 1.1) + 0.04 * sin(m.x * 47.0 + t * 9.0);
		lum = exp(-pow((m.y - y) * 38.0, 2.0));
		vec2 gr = abs(fract(m * vec2(8.0, 6.0)) - 0.5);
		lum += 0.12 * step(0.46, max(gr.x, gr.y));
	}
	lum *= inb;
	float scan = 0.82 + 0.18 * sin(UV.y * rows * 6.2831853 * 4.0);
	float vig = 1.0 - 0.55 * dot(UV - 0.5, UV - 0.5) * 2.0;
	float flick = 0.94 + 0.06 * sin(t * 37.0) * sin(t * 5.3);
	float flash = mix(1.0, 0.55 + 0.45 * step(0.5, fract(t * 1.2)), alert);
	ALBEDO = c * ((0.07 + lum * 1.7) * scan * vig * flick * flash);
}
