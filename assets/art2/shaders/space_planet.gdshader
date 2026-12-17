shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
// Art v2 planet (CLAUDE PROPOSAL look). 3 texture reads: the face map (albedo with baked relief light,
// alpha = night emission) and the drifting cloud tile twice. The mesh is a hemisphere whose +Y pole points at
// the viewer; the face map is its orthographic view, so its UV is just normal.xz.
uniform sampler2D face_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.44, 0.9, 0.04);       // world, toward the sun
uniform vec3 air_color : source_color = vec3(0.46, 0.70, 1.0);
uniform vec2 citadel_uv = vec2(0.526, 0.382);
uniform vec2 cloud_a = vec2(0.0016, -0.0007);       // drift of the two cloud layers, face-map units per second
uniform vec2 cloud_b = vec2(0.0009, 0.0004);
uniform float burn = 0.0;
varying vec3 n_world;
varying vec2 face_uv;

void vertex() {
	face_uv = VERTEX.xz * 0.5 + 0.5;
	n_world = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(n_world);
	float ndl = dot(n, sun_dir);
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec4 face = texture(face_map, face_uv);
	vec3 ca = texture(cloud_map, face_uv * 1.31 + cloud_a * TIME).rgb;
	vec3 cb = texture(cloud_map, face_uv * 0.83 + vec2(0.37, 0.61) + cloud_b * TIME).rgb;
	vec2 cd = face_uv - citadel_uv;
	float open_eye = smoothstep(0.0022, 0.0075, dot(cd, cd));      // no cloud ever crosses the sea
	float cloud = clamp(ca.r + 0.55 * cb.r * (1.0 - ca.r) + 0.12 * cb.b, 0.0, 1.0) * open_eye;
	float shade = max(ca.g, 0.55 * cb.g) * (1.0 - cloud) * open_eye;
	vec3 col = face.rgb * (1.0 - 0.5 * shade);
	col = mix(col, vec3(0.90, 0.92, 0.95), cloud * 0.88);
	// sunlight: a soft terminator that goes amber, then red, before it goes out
	float day = smoothstep(-0.07, 0.20, ndl);
	vec3 sun = mix(vec3(1.0, 0.34, 0.12), vec3(1.0, 0.96, 0.90), smoothstep(-0.03, 0.15, ndl));
	vec3 lit = col * sun * day * mix(0.62, 1.0, sqrt(ndv)) * 1.12;
	// night: only the rift's red line and one cold white point
	float em = (1.0 - face.a) * 1.275;
	vec3 em_col = mix(vec3(1.0, 0.16, 0.035) * 0.55, vec3(0.75, 0.9, 1.0) * 1.6, step(dot(cd, cd), 0.00004));
	lit += em_col * em * (1.0 - day * 0.92) * (1.0 - 0.7 * cloud);
	// air: thin at the centre of the disc, thick along the limb; lit side only, amber near the terminator
	float haze = 1.0 - exp(-0.045 / max(ndv, 0.03));
	float air_lit = smoothstep(-0.22, 0.22, ndl);
	vec3 air = mix(vec3(1.0, 0.42, 0.16) * 0.55, air_color, smoothstep(-0.12, 0.3, ndl)) * air_lit;
	lit = mix(lit, air * 1.25, haze);
	// re-entry: the fire warms the whole face and lights the air along the limb
	lit = lit * mix(vec3(1.0), vec3(1.15, 0.80, 0.55), burn) + vec3(1.0, 0.48, 0.14) * burn * burn * (0.05 + 1.5 * haze);
	ALBEDO = lit;
}
