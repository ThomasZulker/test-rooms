// Shared body of world.gdshader and world_b.gdshader (LIGHT_B: a second, switched layer of baked light).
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
#ifdef LIGHT_B
// A second layer of baked light: the lamps of one switched circuit, baked alone
// (<room>_bus_lm.webp). zone_tex is a strip of levels along the room, written
// by Art2.set_zone, so a circuit can come up bay by bay.
uniform sampler2D light_tex_b : filter_linear, repeat_disable;
uniform sampler2D zone_tex : filter_linear, repeat_disable;
uniform vec4 zone_map = vec4(0.0, 0.0, 1.0, 0.0);   // strip u = dot(world position, xyz) + w
uniform float emit_zone = 0.0;                      // 1: this surface's lamps are on the circuit
varying float zone_u;

void vertex() {
	zone_u = dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, zone_map.xyz) + zone_map.w;
}
#endif

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * COLOR.rgb;
	vec3 m = texture(mask_tex, UV).rgb;
	vec3 nm = texture(normal_tex, UV).rgb;
	vec3 lm = texture(light_tex, UV2).rgb;
	lm = lm * lm;
#ifdef LIGHT_B
	float zl = texture(zone_tex, vec2(zone_u, 0.5)).r;
	vec3 lb = texture(light_tex_b, UV2).rgb;
	lm += lb * lb * zl;
#endif
	lm *= light_scale * exposure * alarm_tint;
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
#ifdef LIGHT_B
	e *= mix(1.0, zl, emit_zone);
#endif
	if (emit_scroll != 0.0) {
		e *= 0.55 + 0.45 * texture(mask_tex, UV + vec2(TIME * emit_scroll, 0.0)).g;
	}
	EMISSION = a * lm + refl + a * e * emit_energy * COLOR.a;
}
