// Moving / scripted things (ships, crates, consoles, enemies): same textures
// as the rooms, but lit by real-time lights and ambient. Vertex colour = tint
// x baked ambient occlusion; alpha = emission gain. Sheen as in world.gdshader.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;      // R gloss, G emission, B cavity
uniform sampler2D env_tex : source_color, filter_linear, repeat_disable; // sphere map
uniform vec4 tint : source_color = vec4(1.0);
uniform float emit_energy = 3.0;
uniform float sheen = 0.5;
uniform float metal = 0.35;
uniform float normal_depth = 1.0;

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * COLOR.rgb * tint.rgb;
	vec3 m = texture(mask_tex, UV).rgb;
	vec3 nm = texture(normal_tex, UV).rgb;
	ALBEDO = a;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(0.95, 0.32, m.r);
	SPECULAR = 0.5 * m.r;
	METALLIC = metal * m.r;
	vec3 nt = nm * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	vec3 r = reflect(-VIEW, n);
	float k = 2.0 * sqrt(r.x * r.x + r.y * r.y + (r.z + 1.0) * (r.z + 1.0)) + 0.0001;
	vec3 env = texture(env_tex, vec2(r.x / k + 0.5, 0.5 - r.y / k)).rgb;
	float g = m.r * m.r;
	EMISSION = env * g * sheen * mix(vec3(1.0), a * 2.2, 0.65) * dot(COLOR.rgb, vec3(0.333)) + a * m.g * emit_energy * COLOR.a;
}
