shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never;
// Star field on the inside of a big sphere (CLAUDE PROPOSAL look). burn: 0 =
// calm orbit, 1 = the ship is falling through the air and the sky is fire.
uniform float burn = 0.0;
varying vec3 dir;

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
void vertex() {
	dir = normalize(VERTEX);
}
void fragment() {
	vec3 d = normalize(dir);
	vec3 col = vec3(0.003, 0.005, 0.011);
	for (int k = 0; k < 2; k++) {
		float sc = k == 0 ? 170.0 : 90.0;
		vec3 p = d * sc;
		vec3 ip = floor(p);
		vec3 fp = fract(p) - 0.5;
		float h = hash(ip + float(k) * 13.0);
		float star = step(k == 0 ? 0.994 : 0.9975, h) * smoothstep(k == 0 ? 0.22 : 0.3, 0.0, length(fp));
		col += star * mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.86, 0.7), fract(h * 131.0)) * (0.5 + 1.2 * fract(h * 917.0));
	}
	float band = smoothstep(0.42, 0.0, abs(d.y * 0.85 + d.x * 0.35 - 0.1));
	col += vec3(0.05, 0.06, 0.11) * band * noise(d * 4.0) * noise(d * 9.0 + 4.0);
	if (burn > 0.001) {
		float streak = noise(vec3(d.x * 3.0, d.y * 3.0 - TIME * 3.0, d.z * 14.0)) * noise(vec3(d.x * 9.0, d.y * 2.0 - TIME * 5.0, d.z * 30.0));
		vec3 fire = mix(vec3(0.9, 0.22, 0.04), vec3(1.0, 0.75, 0.35), streak * 1.6);
		col = mix(col, fire * (0.45 + 1.6 * streak), burn * (0.55 + 0.45 * noise(d * 2.0 + TIME * 0.7)));
	}
	ALBEDO = col;
}
