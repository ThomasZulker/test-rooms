shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never;
// Art v2 sky dome (CLAUDE PROPOSAL look): one baked equirect map of the star-cloud band, its dust lanes and
// emission knots. 1 texture read. The dome is centred on the camera here, so the node never has to follow it.
uniform sampler2D sky_map : source_color, filter_linear_mipmap, repeat_enable;
uniform float gain = 1.0;
uniform float burn = 0.0;

void vertex() {
	vec3 v = mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * VERTEX);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	ALBEDO = texture(sky_map, UV).rgb * gain * (1.0 - 0.7 * burn);
}
