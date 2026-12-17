shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never;
// Art v2 stars: one mesh, a camera-facing quad per star, sized in screen pixels so every star is a crisp point
// at any field of view (a star map at this density would need 4096 texels and still smear at the screen edge).
// No texture reads. VERTEX = direction * dome radius, UV = corner (-1..1), UV2 = (half size px at 720p, peak),
// COLOR = tint.
uniform float gain = 1.0;
uniform float burn = 0.0;
varying vec3 tint;
varying float px;

void vertex() {
	vec3 v = mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * VERTEX);
	vec4 clip = PROJECTION_MATRIX * vec4(v, 1.0);
	px = UV2.x * max(VIEWPORT_SIZE.y / 720.0, 0.75);
	clip.xy += UV * (px * 2.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
	tint = COLOR.rgb * UV2.y * gain * (1.0 - 0.62 * burn);
}

void fragment() {
	vec2 d = UV * px;                       // pixels from the star's centre
	float r2 = dot(d, d);
	float big = smoothstep(2.6, 6.0, px);   // only the bright ones get a halo and spikes
	float core = exp(-r2 / (0.78 + 1.1 * big));
	float halo = big * 0.10 * exp(-r2 / (px * px * 0.16));
	vec2 a = abs(d);
	float spikes = big * 0.34 * (exp(-a.x * 0.75 - a.y * a.y * 1.6) + exp(-a.y * 0.75 - a.x * a.x * 1.6));
	float edge = 1.0 - smoothstep(0.6, 1.0, max(abs(UV.x), abs(UV.y)));
	ALBEDO = tint;
	ALPHA = (core + (halo + spikes) * edge);
}
