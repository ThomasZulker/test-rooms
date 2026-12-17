// Painted markings, stains and leaks: alpha quads 4 mm off the wall, lit by the
// same lightmap as the room.
shader_type spatial;
render_mode blend_mix, depth_draw_never, ambient_light_disabled, cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float light_scale = 8.0;
uniform float exposure = 1.0;
uniform vec3 alarm_tint = vec3(1.0);
void vertex() {
	// pull toward the camera a little more with distance: no z-fighting far away
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_pos *= 1.0 - 0.0015;
	POSITION = PROJECTION_MATRIX * vec4(view_pos, 1.0);
}
void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 lm = texture(light_tex, UV2).rgb;
	lm = lm * lm * light_scale * exposure * alarm_tint;
	ALBEDO = t.rgb * COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	EMISSION = t.rgb * COLOR.rgb * lm;
	ALPHA = t.a * COLOR.a;
}
