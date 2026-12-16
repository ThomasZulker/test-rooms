// Falling sand: a ribbon of streaks scrolling down, soft at the edges.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D streaks : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.95, 0.78, 0.52, 1.0);
uniform float speed = 1.4;
uniform float bright = 1.0;
void fragment() {
	float s = texture(streaks, vec2(UV.x * 1.3, UV.y * 0.6 - TIME * speed)).r;
	float s2 = texture(streaks, vec2(UV.x * 0.7 + 0.37, UV.y * 0.35 - TIME * speed * 0.7)).r;
	float edge = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float ends = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = color.rgb * bright * (0.8 + 0.3 * s2);
	ALPHA = clamp((s * 0.8 + s2 * 0.5) * edge * ends, 0.0, 0.92);
}
