shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, cull_front, depth_draw_never;
// Art v2 atmosphere: a shell just larger than the planet, back faces only, so the planet's own depth leaves
// nothing to shade but the thin ring outside the limb. No texture reads.
uniform vec3 sun_dir = vec3(0.44, 0.9, 0.04);
uniform vec3 air_color : source_color = vec3(0.46, 0.70, 1.0);
uniform float inner = 0.9662;      // planet radius / shell radius
uniform float burn = 0.0;
varying vec3 c_view;               // planet centre, view space
varying vec3 s_view;
varying float shell_r;

void vertex() {
	c_view = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	s_view = mat3(VIEW_MATRIX) * sun_dir;
	shell_r = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 d = normalize(VERTEX);
	vec3 q = d * dot(c_view, d) - c_view;          // where this ray passes closest to the planet's centre
	float b = length(q);
	float h = clamp((b / shell_r - inner) / (1.0 - inner), 0.0, 1.0);    // 0 at the limb, 1 at the top of the air
	float glow = exp(-h * 7.0) * (1.0 - h) * 0.8;
	float ndl = dot(q / max(b, 0.001), s_view);
	float air_lit = smoothstep(-0.22, 0.22, ndl);
	vec3 air = mix(vec3(1.0, 0.42, 0.16) * 0.55, air_color, smoothstep(-0.12, 0.3, ndl)) * air_lit * 1.25;
	air = mix(air, vec3(1.0, 0.55, 0.2) * 2.2, burn * burn * 0.7);
	ALBEDO = air;
	ALPHA = glow;
}
