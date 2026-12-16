shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
// The planet from orbit (CLAUDE PROPOSAL look): ochre deserts, one dark sea,
// green belts, ice caps, cloud bands, a thin blue rim of air, and on the
// night side a small ember glow where the furnaces never go out.
uniform vec3 sun_dir = vec3(0.5, 0.25, 0.83);
uniform vec3 ember_dir = vec3(-0.62, -0.1, 0.35);
uniform float burn = 0.0;
varying vec3 n_obj;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 4.1);
		a *= 0.5;
	}
	return s;
}
void vertex() {
	n_obj = normalize(VERTEX);
}
void fragment() {
	vec3 n = normalize(n_obj);
	float lat = abs(n.y);
	vec3 desert = mix(vec3(0.5, 0.33, 0.19), vec3(0.8, 0.64, 0.42), fbm(n * 5.0 + 2.0));
	vec3 col = desert;
	float green = smoothstep(0.5, 0.62, fbm(n * 3.2 + 7.0)) * (1.0 - smoothstep(0.45, 0.75, lat));
	col = mix(col, vec3(0.16, 0.27, 0.14), green * 0.85);
	float sea = smoothstep(0.585, 0.615, fbm(n * 1.5 + vec3(-2.0, 0.4, 1.3))) * smoothstep(0.75, 0.2, distance(n, normalize(vec3(0.35, -0.25, 0.9))));
	col = mix(col, vec3(0.03, 0.1, 0.2), sea);
	col = mix(col, vec3(0.9, 0.94, 0.98), smoothstep(0.74, 0.86, lat + 0.14 * fbm(n * 6.0)));
	float cl = fbm(vec3(n.x * 3.0, n.y * 7.0, n.z * 3.0) + vec3(TIME * 0.004, 0.0, 0.0));
	float storm = fbm(n * 9.0 + cl * 2.0);
	col = mix(col, vec3(1.0, 0.98, 0.95), smoothstep(0.5, 0.75, cl * 0.6 + storm * 0.5) * 0.85);
	float ndl = dot(n, normalize(sun_dir));
	float day = smoothstep(-0.12, 0.3, ndl);
	vec3 lit = col * (0.012 + day * 1.05);
	lit += vec3(1.0, 0.45, 0.2) * smoothstep(0.25, 0.0, abs(ndl)) * 0.12 * (0.4 + col.r);
	float ember = smoothstep(0.965, 0.997, dot(n, normalize(ember_dir))) * (1.0 - day);
	lit += vec3(1.0, 0.28, 0.06) * ember * (1.2 + 0.5 * noise(n * 80.0 + TIME * 0.5));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	lit += vec3(0.3, 0.52, 0.95) * rim * (0.08 + 0.9 * day);
	lit = mix(lit, vec3(1.0, 0.45, 0.12) * (0.6 + rim), burn * 0.55);
	ALBEDO = lit;
}
