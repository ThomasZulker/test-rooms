// Fx2 sprites: lamp halos, indicator blinkers, beacon flashes, fire glows and
// spark flashes of a room, all in ONE MultiMesh (one draw call).
// Instance: origin = position, basis = orientation * size, COLOR.rgb = colour * energy,
// COLOR.a = cone (0 = seen from everywhere, 1 = only from the front, along basis z),
// CUSTOM = (phase, period, duty, mode): 0 halo, 1 blink, 2 beacon flash (spin axis = basis y),
// 3 flicker (fire glow), 4 spark flash (phase = emitter seed, same timing as fx_particle).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float clock = 0.0;
uniform float far = 40.0;
varying vec3 tint;

void vertex() {
	vec3 cw = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 cv = (VIEW_MATRIX * vec4(cw, 1.0)).xyz;
	float dist = max(length(cv), 0.0001);
	vec3 to_cam = -cv / dist;
	float mode = floor(INSTANCE_CUSTOM.w + 0.5);
	float phase = INSTANCE_CUSTOM.x;
	float period = max(INSTANCE_CUSTOM.y, 0.001);
	float k = 1.0;
	if (mode == 1.0) {                       // blink: on for duty of every period, soft edges
		float f = fract(clock / period + phase);
		float e = 0.04 / period;
		k = smoothstep(0.0, e, f) * (1.0 - smoothstep(INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.z + e * 3.0, f));
	} else if (mode == 2.0) {                // beacon: flash when a beam sweeps past the eye
		float a = 6.2831853 * (clock / period + phase);
		vec3 beam = normalize(MODEL_MATRIX[0].xyz) * cos(a) - normalize(MODEL_MATRIX[2].xyz) * sin(a);
		float al = abs(dot(mat3(VIEW_MATRIX) * beam, to_cam));
		k = 0.3 + 2.2 * pow(al, 10.0);
	} else if (mode == 3.0) {                // fire glow
		k = 0.78 + 0.14 * sin(clock * 11.0 + phase * 40.0) * sin(clock * 7.3 + phase * 17.0) + 0.08 * sin(clock * 23.0 + phase * 9.0);
	} else if (mode == 4.0) {                // spark flash: see fx_particle mode 2
		float x = clock / period + phase;
		float n = floor(x);
		float age = fract(x) * period - fract((n + 1.0) * 0.618034 + phase) * 0.45 * period;
		k = step(0.0, age) * exp(-age * 16.0) + 0.7 * step(0.16, age) * exp(-(age - 0.16) * 16.0);
	}
	float cone = COLOR.a;
	if (cone > 0.0) {
		float facing = dot(mat3(VIEW_MATRIX) * normalize(MODEL_MATRIX[2].xyz), to_cam);
		k *= mix(1.0, pow(clamp(facing, 0.0, 1.0), 1.5), cone);
	}
	k *= smoothstep(0.3, 1.4, dist) * (1.0 - smoothstep(far * 0.75, far, dist));
	// Pull toward the eye so the quad does not cut into the lamp or the wall behind it.
	float lift = min(size * 0.4, dist * 0.5);
	float s = size * (dist - lift) / dist;
	tint = COLOR.rgb * k;
	VERTEX = cv + to_cam * lift + vec3(VERTEX.xy * s, 0.0);
}

void fragment() {
	float g = texture(atlas, UV * 0.5).r;
	ALBEDO = tint * g * g;
}
