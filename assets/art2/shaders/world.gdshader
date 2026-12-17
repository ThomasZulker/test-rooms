// World surface for v2 art rooms. Light is baked (UV2 lightmap, sqrt-encoded);
// the texture already has its relief painted in; a sphere-mapped sheen on
// glossy texels gives metal a moving highlight as the camera turns; lamps in
// the mask's green channel glow. Real-time lights (shots, explosions) add on
// top through ALBEDO; ambient is off because it is in the lightmap.
shader_type spatial;
render_mode ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;      // R gloss, G emission, B cavity
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform sampler2D env_tex : source_color, filter_linear, repeat_disable; // sphere map
uniform float light_scale = 8.0;
uniform float exposure = 1.0;
uniform float emit_energy = 3.0;
uniform float sheen = 0.6;
uniform vec3 alarm_tint = vec3(1.0);     // multiplies baked light (alarm pulse)
uniform float emit_scroll = 0.0;         // U speed of the emission mask (conduits)
uniform float normal_depth = 1.0;

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * COLOR.rgb;
	vec3 m = texture(mask_tex, UV).rgb;
	vec3 nm = texture(normal_tex, UV).rgb;
	vec3 lm = texture(light_tex, UV2).rgb;
	lm = lm * lm * light_scale * exposure * alarm_tint;
	ALBEDO = a;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(0.95, 0.35, m.r);
	SPECULAR = 0.5 * m.r;
	vec3 nt = nm * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	vec3 r = reflect(-VIEW, n);
	float k = 2.0 * sqrt(r.x * r.x + r.y * r.y + (r.z + 1.0) * (r.z + 1.0)) + 0.0001;
	vec3 env = texture(env_tex, vec2(r.x / k + 0.5, 0.5 - r.y / k)).rgb;
	float lum = dot(lm, vec3(0.3, 0.5, 0.2));
	float g = m.r * m.r;
	vec3 refl = env * g * sheen * (0.06 + min(lum, 2.5)) * mix(vec3(1.0), a * 2.2, 0.65);
	float e = m.g;
	if (emit_scroll != 0.0) {
		e *= 0.55 + 0.45 * texture(mask_tex, UV + vec2(TIME * emit_scroll, 0.0)).g;
	}
	EMISSION = a * lm + refl + a * e * emit_energy * COLOR.a;
}
