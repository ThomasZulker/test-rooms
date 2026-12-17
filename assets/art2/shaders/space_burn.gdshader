shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, cull_front, depth_draw_never;
// Art v2 re-entry fire: a sphere round the camera, its pole at the point the ship is falling toward. The
// mesh UV is (around the fall axis, bow to wake), so two scrolling reads of one streak tile give plasma that
// pours out of the bow point and past the window. 2 texture reads. Hidden when burn is 0.
uniform sampler2D fire_map : filter_linear_mipmap, repeat_enable;
uniform float burn = 0.0;

void vertex() {
	vec3 v = mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * VERTEX);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	float t = TIME;
	vec3 a = texture(fire_map, vec2(UV.x * 4.0, UV.y * 1.6 - t * 0.62)).rgb;
	vec3 b = texture(fire_map, vec2(UV.x * 9.0 + 0.37, UV.y * 3.1 - t * 1.45)).rgb;
	float k = burn * burn;
	float bow = exp(-UV.y * 7.0);                                   // white-hot where the flow starts
	float wake = smoothstep(1.0, 0.55, UV.y);
	float pulse = 0.88 + 0.12 * sin(t * 9.1) * sin(t * 5.3 + 1.0);
	// streaks: only the strongest at first, then more and more of the sky
	float th = 1.0 - 0.72 * burn;
	float streak = smoothstep(th, th + 0.6, a.r * 0.62 + b.r * 0.62 + 0.22 * a.b);
	streak *= streak;
	float heat = streak * (0.45 + 1.6 * k) * wake;
	heat += k * k * (0.03 + 0.20 * a.b) * wake;                     // the glow that fills the gaps
	heat += smoothstep(0.85, 1.0, burn) * (0.22 + 0.35 * a.b);      // the last moments: nothing but plasma
	heat = (heat + bow * k * 1.1) * pulse;
	vec3 col = vec3(1.0, 0.34, 0.06) * heat + vec3(0.85, 0.60, 0.28) * heat * heat * 0.40 + vec3(0.5, 0.65, 0.8) * heat * heat * heat * 0.05;
	col += vec3(1.0, 0.70, 0.36) * b.g * wake * k * 1.2;            // embers
	ALBEDO = col;
	ALPHA = 1.0;
}
