shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never;
// Art v2 sun: one additive glare sprite, always facing the camera, at a fixed direction. 1 texture read.
uniform sampler2D flare : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir = vec3(0.44, 0.9, 0.04);
uniform float dist = 2800.0;
uniform float size = 620.0;
uniform float gain = 2.6;
uniform float burn = 0.0;

void vertex() {
	vec3 c = mat3(VIEW_MATRIX) * sun_dir * dist;
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	ALBEDO = texture(flare, UV).rgb * vec3(1.0, 0.95, 0.86) * gain * (1.0 - 0.5 * burn);
	ALPHA = 1.0;
}
