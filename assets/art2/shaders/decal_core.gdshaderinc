// Shared body of decal.gdshader and decal_b.gdshader.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float light_scale = 8.0;
uniform float exposure = 1.0;
uniform vec3 alarm_tint = vec3(1.0);
#ifdef LIGHT_B
uniform sampler2D light_tex_b : filter_linear, repeat_disable;
uniform sampler2D zone_tex : filter_linear, repeat_disable;
uniform vec4 zone_map = vec4(0.0, 0.0, 1.0, 0.0);
varying float zone_u;
#endif
void vertex() {
#ifdef LIGHT_B
	zone_u = dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, zone_map.xyz) + zone_map.w;
#endif
	// pull toward the camera a little more with distance: no z-fighting far away
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_pos *= 1.0 - 0.0015;
	POSITION = PROJECTION_MATRIX * vec4(view_pos, 1.0);
}
void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 lm = texture(light_tex, UV2).rgb;
	lm = lm * lm;
#ifdef LIGHT_B
	vec3 lb = texture(light_tex_b, UV2).rgb;
	lm += lb * lb * texture(zone_tex, vec2(zone_u, 0.5)).r;
#endif
	lm *= light_scale * exposure * alarm_tint;
	ALBEDO = t.rgb * COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	EMISSION = t.rgb * COLOR.rgb * lm;
	ALPHA = t.a * COLOR.a;
}
