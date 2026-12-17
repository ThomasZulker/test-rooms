// Fx2 particles: every moving mote of a room in ONE MultiMesh (one draw call).
// Stateless: each quad's place is a function of the clock, so nothing is simulated on the CPU.
// Premultiplied alpha: additive kinds write alpha 0, vapour and smoke write coverage.
// Instance: origin = spawn point, basis x = velocity / travel, basis y = acceleration,
// basis z = a spare vector (plane normal, base radius), COLOR = colour (a = opacity),
// CUSTOM = (phase or emitter seed, life s, period s, mode + size/4):
//   0 dust mote   1 steam puff   2 spark   3 falling drop   4 splash ring   5 ember   6 smoke puff
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float clock = 0.0;
uniform float far = 40.0;
varying vec4 tint;
varying vec2 auv;

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
vec3 h3(float n) { return fract(sin(vec3(n * 12.9898, n * 78.233, n * 37.719)) * 43758.5453); }

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 acc = MODEL_MATRIX[1].xyz;
	vec3 ax = MODEL_MATRIX[2].xyz;
	float mode = floor(INSTANCE_CUSTOM.w + 0.002);
	float k = fract(INSTANCE_CUSTOM.w + 0.002) * 4.0;
	float phase = INSTANCE_CUSTOM.x;
	float life = max(INSTANCE_CUSTOM.y, 0.01);
	float per = INSTANCE_CUSTOM.z;
	float id = float(INSTANCE_ID);
	float rnd = h1(id * 1.37 + 0.11);
	vec3 p = org;
	vec3 col = COLOR.rgb;
	float vis = 0.0;        // brightness / opacity 0..1
	float cov = 0.0;        // 0 = additive, 1 = alpha blended
	vec2 hs = vec2(0.02);   // quad size (across, along)
	float rot = 0.0;
	vec3 vel = vec3(0.0);
	float kind = 0.0;       // 0 billboard, 1 stretched along vel, 2 flat in the plane normal to ax
	vec2 cell = vec2(0.5, 0.5);
	float near0 = 0.2;
	float near1 = 0.8;
	float far1 = far;
	if (mode == 0.0) {                               // ---- dust
		float x = clock / life + phase;
		float u = fract(x);
		float n = floor(x);
		p += (h3(n * 7.13 + id * 0.731) - 0.5) * 0.6 + v0 * (u * life)
			+ vec3(sin(clock * 0.5 + id), sin(clock * 0.37 + id * 1.7), cos(clock * 0.43 + id * 2.3)) * 0.05;
		vis = sin(u * 3.14159) * (0.45 + 0.55 * sin(clock * (1.2 + 2.0 * rnd) + id * 4.1));
		col *= 2.2;
		hs = vec2(0.05 * k * (0.5 + rnd));
		far1 = min(far, 16.0);
		near1 = 0.6;
	} else if (mode == 1.0 || mode == 6.0) {         // ---- steam jet / smoke column
		float x = clock / life + phase;
		float u = fract(x);
		float n = floor(x);
		float on = 1.0;
		if (mode == 1.0 && per > 0.0) {              // puffs: the valve opens for part of every period
			float gx = (n - phase) * life / per + h1(dot(org, vec3(1.3, 7.1, 3.7)));
			on = step(fract(gx), 0.3 + 0.25 * h1(floor(gx) * 3.3));
		}
		vec3 r = h3(n * 3.7 + id * 0.917) - 0.5;
		float s = 1.0 - (1.0 - u) * (1.0 - u);
		float len = length(v0);
		if (mode == 1.0) {
			p += v0 * s + r * len * 0.42 * u + acc * (u * life) * (u * life) * 0.5;
			hs = vec2(len * (0.10 + 0.34 * u) * k);
			vis = on * smoothstep(0.0, 0.12, u) * (1.0 - u);
		} else {
			float rad = length(ax);
			p += r * vec3(rad, 0.1, rad) * 2.0 + v0 * (u * life) + r * len * life * 0.25 * u
				+ acc * (u * life) * (u * life) * 0.5 + vec3(sin(clock * 0.4 + id), 0.0, cos(clock * 0.33 + id * 1.3)) * 0.15 * u;
			hs = vec2(rad * (1.3 + 3.2 * u) * k);
			vis = smoothstep(0.0, 0.22, u) * pow(1.0 - u, 1.2);
			col += vec3(0.55, 0.17, 0.03) * per * (1.0 - smoothstep(0.0, 0.4, u));   // lit from below by the fire
		}
		rot = rnd * 6.28 + u * (rnd - 0.5) * 2.5;
		cov = 1.0;
		cell = vec2(0.5, 0.0);
		near1 = 1.6;
	} else if (mode == 2.0) {                        // ---- sparks: a burst (and an after-burst) every period
		float x = clock / per + phase;
		float n = floor(x);
		float late = mod(id, 2.0) * 0.16;
		float age = fract(x) * per - fract((n + 1.0) * 0.618034 + phase) * 0.45 * per - late;
		float pl = life * (0.4 + 0.6 * rnd);
		float u = clamp(age / pl, 0.0, 1.0);
		vec3 v = v0 + (h3(n * 1.31 + id * 0.77) - 0.5) * (length(v0) * 1.5 + 1.0);
		float dr = 1.8;
		p += v * (1.0 - exp(-dr * age)) / dr + acc * age * age * 0.5;
		vel = v * exp(-dr * age) + acc * age;
		vis = step(0.0, age) * step(age, pl) * (1.0 - u * u);
		col = mix(vec3(1.0, 0.95, 0.8), col, smoothstep(0.0, 0.5, u)) * (3.6 - 2.2 * u);
		hs = vec2(0.026 * k, 0.026 * k + length(vel) * 0.034);
		kind = 1.0;
	} else if (mode == 3.0 || mode == 4.0) {         // ---- drip: bead, fall, splash ring
		float x = clock / per + phase;
		float n = floor(x);
		float a = fract(x) * per - fract((n + 1.0) * 0.618034 + phase) * 0.3 * per;
		float fall = length(v0);
		float tf = sqrt(fall / 4.9);
		if (mode == 3.0) {
			float t = max(a - 0.6, 0.0);
			p += v0 / fall * min(4.9 * t * t, fall);
			vel = v0 / fall * (9.8 * t + 0.01);
			vis = step(0.0, a) * step(a, 0.6 + tf) * smoothstep(0.0, 0.5, a);
			hs = vec2(0.012 * k, 0.014 * k + 9.8 * t * 0.012);
			kind = 1.0;
		} else {
			float u = clamp((a - 0.6 - tf) / 0.7, 0.0, 1.0);
			p += v0 - v0 / fall * 0.012;
			vis = step(0.6 + tf, a) * step(a, 1.3 + tf) * pow(1.0 - u, 1.5);
			hs = vec2((0.05 + 0.24 * sqrt(u)) * k);
			kind = 2.0;
			cell = vec2(0.0, 0.5);
		}
	} else if (mode == 5.0) {                        // ---- embers rising from a fire
		float x = clock / life + phase;
		float u = fract(x);
		float n = floor(x);
		float rad = length(ax);
		vec3 r = h3(n * 5.3 + id * 0.613) - 0.5;
		p += r * vec3(rad, 0.0, rad) * 2.0 + v0 * (u * life) * (0.6 + 0.8 * rnd)
			+ vec3(sin(clock * 2.1 + id * 3.0), 0.0, cos(clock * 1.7 + id * 2.0)) * 0.12 * u;
		vis = smoothstep(0.0, 0.08, u) * (1.0 - u) * (0.6 + 0.4 * sin(clock * 9.0 + id * 5.0));
		col = mix(vec3(1.0, 0.8, 0.35), vec3(1.0, 0.2, 0.03), u) * 1.6;
		hs = vec2(0.02 * k * (0.6 + rnd));
	}
	vec3 pv = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec2 q = VERTEX.xy;
	if (kind == 2.0) {
		vec3 nrm = normalize(ax);
		vec3 e1 = normalize(cross(nrm, abs(nrm.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 e2 = cross(nrm, e1);
		pv = (VIEW_MATRIX * vec4(p + (e1 * q.x + e2 * q.y) * hs.x, 1.0)).xyz;
	} else if (kind == 1.0) {
		vec2 a2 = (mat3(VIEW_MATRIX) * vel).xy;
		float sp = length(a2);
		a2 = sp > 0.0001 ? a2 / sp : vec2(0.0, 1.0);
		pv.xy += a2 * q.y * hs.y + vec2(-a2.y, a2.x) * q.x * hs.x;
	} else {
		float cs = cos(rot);
		float sn = sin(rot);
		pv.xy += vec2(q.x * cs - q.y * sn, q.x * sn + q.y * cs) * hs.x;
	}
	float dist = length(pv);
	vis *= smoothstep(near0, near1, dist) * (1.0 - smoothstep(far1 * 0.7, far1, dist));
	float a = COLOR.a * vis;
	tint = vec4(col * a, a * cov);
	auv = cell + UV * 0.5;
	VERTEX = pv;
}

void fragment() {
	float g = texture(atlas, auv).r;
	g *= g;
	ALBEDO = tint.rgb * g;
	ALPHA = tint.a * g;
}
