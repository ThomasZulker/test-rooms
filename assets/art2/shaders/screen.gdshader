// Terminal screen for props (console, console_wall): rows of invented glyphs
// that scroll up a line at a time while the newest line types itself out, a
// header bar, a side gauge and scanlines. No viewport, no texture.
// used = 1: the job is done, the screen dims and holds one steady line.
// Faces with UV.x > 1.5 are the status lamp (slow blink; steady once used).
shader_type spatial;
render_mode unshaded;
uniform vec4 color : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float energy = 1.7;
uniform float used = 0.0;
uniform float seed = 0.0;
uniform float rows = 10.0;
uniform float cols = 26.0;
uniform float speed = 1.1;      // lines per second

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed * 0.137);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// One letter of a script that does not exist: a 3 x 5 dot matrix picked by hash.
float glyph(vec2 id, vec2 f) {
	vec2 g = floor(f * vec2(4.0, 7.0));
	if (g.x > 2.5 || g.y > 4.5 || g.y < -0.5) {
		return 0.0;
	}
	float spine = step(g.x, 0.5) * step(0.4, h21(id + 9.7));
	float bar = step(abs(g.y - floor(h21(id + 2.3) * 5.0)), 0.5) * step(0.45, h21(id + 5.1));
	float dots = step(0.62, h21(id + g * 0.37 + 3.1));
	return max(max(spine, bar), dots);
}

void fragment() {
	vec2 uv = UV;
	vec3 c = color.rgb;
	if (uv.x > 1.5) {
		float pulse = 0.5 - 0.5 * cos(TIME * 2.4 + seed);
		float lamp = mix(0.25 + 0.75 * pulse * pulse, 0.55, used);
		ALBEDO = c * energy * 1.5 * lamp * COLOR.rgb;
	} else {
		float t = TIME * speed + seed * 7.0;
		float line_t = fract(t);
		float scroll = floor(t);
		float v = 0.0;
		// header: a solid title bar, a block that blinks
		float head = step(0.045, uv.y) * step(uv.y, 0.115);
		v += head * step(0.05, uv.x) * step(uv.x, 0.52) * 0.85;
		v += head * step(0.86, uv.x) * step(uv.x, 0.95) * step(0.5, fract(TIME * 0.7 + seed));
		v += step(abs(uv.y - 0.15), 0.004) * step(0.05, uv.x) * step(uv.x, 0.95) * 0.5;
		// side gauge: a column of segments that fills and empties
		float gy = (uv.y - 0.2) / 0.72;
		float seg = step(0.25, fract(gy * 12.0));
		float fill = step(1.0 - (0.45 + 0.4 * sin(TIME * 0.31 + seed * 3.0)), gy);
		v += step(0.05, uv.x) * step(uv.x, 0.085) * step(0.0, gy) * step(gy, 1.0) * seg * mix(0.18, 0.8, fill);
		// text rows
		vec2 tuv = vec2((uv.x - 0.13) / 0.82, (uv.y - 0.2) / 0.72);
		if (tuv.x > 0.0 && tuv.x < 1.0 && tuv.y > 0.0 && tuv.y < 1.0) {
			float row = floor(tuv.y * rows);
			float line = row + scroll;                      // which line of the log this row shows
			float last = step(rows - 1.5, row);             // the bottom row is still being typed
			float len = floor(cols * (0.3 + 0.7 * h21(vec2(line, 1.7))));
			len *= step(0.12, h21(vec2(line, 4.2)));          // some lines are blank
			float indent = floor(3.0 * step(0.7, h21(vec2(line, 8.8))));
			float ci = floor(tuv.x * cols);
			vec2 f = fract(vec2(tuv.x * cols, tuv.y * rows));
			float shown = mix(len, min(len, floor(line_t * cols * 1.6)), last);
			float on = step(indent, ci) * step(ci, indent + shown - 0.5);
			float bright = mix(0.75, 1.0, step(0.8, h21(vec2(line, 6.1))));
			v += glyph(vec2(ci, line), f) * on * bright;
			float cur = last * step(abs(ci - (indent + shown)), 0.5) * step(0.5, fract(TIME * 2.0)) * step(f.y, 0.75);
			v += cur;
		}
		// used: everything fades back, one steady line stays
		float steady = step(abs(uv.y - 0.55), 0.012) * step(0.1, uv.x) * step(uv.x, 0.9);
		v = mix(v, v * 0.16 + steady, used);
		float scan = 0.82 + 0.18 * sin(uv.y * 3.14159 * rows * 14.0);
		float vig = 1.0 - 0.55 * pow(length((uv - 0.5) * vec2(1.0, 1.15)) * 1.25, 2.5);
		float flick = 0.97 + 0.03 * sin(TIME * 37.0 + seed);
		float glow = mix(0.085, 0.045, used);                // the glass is never black
		ALBEDO = c * energy * (glow + v * mix(1.0, 0.75, used)) * scan * vig * flick;
	}
}
