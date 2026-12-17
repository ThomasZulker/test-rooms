shader_type canvas_item;
// The Hunter's visor glass (CLAUDE PROPOSAL). ONE full-screen pass on one ColorRect,
// drawn over the 3D view and under the HUD line art (see scripts/art/hud_skin.gd).
//   - no screen read: everything is either added (reflection, glows) or a
//     darkening (vignette, dust), mixed in a single premultiplied-alpha blend
//   - 1 texture read in normal play, 2 while `damage` > 0 (the static)
// Output: COLOR.rgb is ADDED to the view, COLOR.a DARKENS it.
render_mode blend_premul_alpha, unshaded;

// R fine scratches, G dust specks, B smudge (all tiling), A white noise for static
uniform sampler2D glass_tex : repeat_enable, filter_linear;

uniform float damage : hint_range(0.0, 1.0) = 0.0;      // 1 on a hit, decay to 0 in ~0.4 s
uniform float low_energy : hint_range(0.0, 1.0) = 0.0;  // 1 while energy is low (edges pulse)
uniform float scan : hint_range(0.0, 1.0) = 0.0;        // 0 combat visor .. 1 scan visor (fade ~0.2 s)
uniform float charge : hint_range(0.0, 1.0) = 0.0;      // beam charge 0..1 (glow near the cannon)
uniform float alarm : hint_range(0.0, 1.0) = 0.0;       // 1 during an alarm / escape sequence
uniform vec3 beam_color : source_color = vec3(0.31, 0.89, 1.0);
uniform vec3 scan_color : source_color = vec3(0.44, 0.60, 1.0);
uniform float dirt : hint_range(0.0, 2.0) = 1.0;        // scratches, dust and reflection strength
uniform float shade : hint_range(0.0, 1.0) = 1.0;       // vignette strength

const vec3 CYAN = vec3(0.31, 0.89, 1.0);
const vec3 HOT = vec3(1.0, 0.33, 0.10);

void fragment() {
	vec2 uv = UV;
	float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;      // width / height
	vec2 p = (uv - 0.5) * vec2(asp, 1.0);                       // square units, +-0.5 high
	vec2 q = abs(uv - 0.5) * 2.0;                               // 0 centre .. 1 edge
	// how close to the rim: 0 over most of the glass, 1 at the edge, corners first
	float q4 = dot(q * q, q * q);
	float rim = smoothstep(0.30, 1.25, q4 + 0.55 * q.x * q.x * q.y * q.y);
	float edge = max(q.x * q.x * q.x, q.y * q.y);               // tighter band right at the border
	edge = edge * edge;

	vec4 g = texture(glass_tex, p * 1.55 + vec2(0.31, 0.17));

	// tinted, slightly smoked glass toward the edges; darker behind the gauges at the top
	float a = shade * (0.50 * rim + 0.10 * smoothstep(0.34, 0.0, uv.y) + 0.06 * smoothstep(0.72, 1.0, uv.y));
	vec3 add = CYAN * (0.030 * rim);

	// a faint reflection of the lit interior: one soft band curving across the upper glass
	float rd = length(p - vec2(0.12, 1.62));
	float band = exp(-pow((rd - 1.86) * 13.0, 2.0)) + 0.35 * exp(-pow((rd - 1.99) * 30.0, 2.0));
	band *= smoothstep(1.05, 0.15, abs(p.x - 0.10)) * (0.45 + 0.9 * g.b);
	add += vec3(0.62, 0.80, 0.92) * band * 0.030 * dirt;
	// scratches glint inside that band; everywhere else scratches and dust only dim what is
	// behind them, so they show against bright areas and vanish against dark ones
	add += vec3(0.75, 0.90, 1.0) * g.r * band * 0.16 * dirt;
	a += (g.r * 0.11 + g.g * 0.17 + g.b * 0.025) * dirt;

	// charged beam lighting the glass from the cannon side (bottom right)
	if (charge > 0.001) {
		float cd = length((uv - vec2(0.80, 1.04)) * vec2(asp, 1.0));
		float flick = 0.88 + 0.12 * sin(TIME * 43.0) * step(0.99, charge);
		add += beam_color * (exp(-cd * 3.4) * charge * charge * 0.55 * flick);
	}

	// scan visor: cooler, flatter picture, a fine line sweeping down, corner brackets
	if (scan > 0.001) {
		a += 0.20 * scan;
		add += scan_color * (0.085 * scan);
		float y0 = fract(TIME * 0.21) * 1.2 - 0.1;
		float dy = (uv.y - y0) / SCREEN_PIXEL_SIZE.y;           // pixels below the line
		float line = clamp(1.0 - abs(dy) / 1.4, 0.0, 1.0) + 0.16 * smoothstep(-90.0, 0.0, dy) * step(dy, 0.0);
		// fine raster, one dark row in three
		a += 0.035 * scan * step(2.0, mod(FRAGCOORD.y, 3.0));
		vec2 c = abs(p) - vec2(0.5 * asp - 0.265, 0.5 - 0.235);    // corner of the bracket
		vec2 px = c / SCREEN_PIXEL_SIZE.y;                         // in pixels
		float len = 0.045 / SCREEN_PIXEL_SIZE.y;
		float arm_x = clamp(1.6 - abs(px.y), 0.0, 1.0) * step(-len, px.x) * step(px.x, 1.6);
		float arm_y = clamp(1.6 - abs(px.x), 0.0, 1.0) * step(-len, px.y) * step(px.y, 1.6);
		add += scan_color * scan * (line * 0.34 + max(arm_x, arm_y) * 0.75);
	}

	// low energy: the rim breathes red
	if (low_energy > 0.001) {
		float beat = 0.5 + 0.5 * sin(TIME * 5.2);
		add += vec3(1.0, 0.12, 0.06) * (low_energy * (0.10 + 0.34 * beat * beat) * (rim + edge));
	}

	// alarm: an amber sweep running round the rim, like a beacon turning somewhere behind you
	if (alarm > 0.001) {
		float sw = 0.5 + 0.5 * sin(TIME * 3.3 - uv.x * 4.2 + uv.y * 1.3);
		add += vec3(1.0, 0.36, 0.06) * (alarm * (0.05 + 0.26 * sw * sw * sw) * (rim + 0.6 * edge));
	}

	// damage: red-orange flash from the edges, static, a few torn rows
	if (damage > 0.001) {
		float tick = floor(TIME * 30.0);
		// the noise is stretched sideways, so the static comes out as short dashes
		float n = texture(glass_tex, uv * vec2(asp * 0.55, 3.4) + vec2(tick * 0.37, tick * 0.71)).a;
		float row = fract(sin(floor(uv.y * 120.0) * 12.9898 + tick * 78.233) * 43758.5453);
		float tear = step(0.965, row);
		// hugs the rim, leaves the middle clear; the smudge map keeps it from being an even ring
		vec2 q8 = q * q;
		q8 *= q8;
		q8 *= q8;                                                  // q^8: only the last tenth of the screen
		float tight = max(q8.x, q8.y);
		float hit = (rim * rim * 0.35 + tight) * (0.55 + 0.9 * g.b);
		float fl = damage * (hit + 0.025);
		add += HOT * fl * 0.50;
		add += vec3(1.0, 0.75, 0.55) * damage * (smoothstep(0.72, 0.86, n) * (0.03 + 0.55 * hit) + tear * (0.04 + 0.22 * rim));
		a += fl * 0.25;
	}

	COLOR = vec4(add, clamp(a, 0.0, 1.0));
}
