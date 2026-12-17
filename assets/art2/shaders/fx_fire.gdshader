// Fx2 fire: flame sheets that turn to the eye about the vertical. All sheets of a room
// are one MultiMesh (one draw call); a fire is three sheets with different phases.
// Instance: origin = base centre, |basis x| = width, basis y = up * height, CUSTOM.x = phase,
// CUSTOM.y = depth offset toward the eye (m), COLOR.rgb = tint * energy.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float far = 40.0;
varying vec3 tint;
varying float ph;

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 ov = (VIEW_MATRIX * vec4(org, 1.0)).xyz;
	vec3 upv = mat3(VIEW_MATRIX) * up;
	vec3 to_cam = normalize(-ov);
	vec3 right = normalize(cross(normalize(upv), to_cam));
	float d = length(ov);
	ph = INSTANCE_CUSTOM.x;
	tint = COLOR.rgb * smoothstep(0.4, 1.4, d) * (1.0 - smoothstep(far * 0.75, far, d));
	VERTEX = ov + right * VERTEX.x * w + upv * VERTEX.y + to_cam * INSTANCE_CUSTOM.y;
}

void fragment() {
	float h = 1.0 - UV.y;                                  // 0 at the base, 1 at the tip
	float t = clock;
	float n1 = texture(noise, vec2(UV.x * 0.8 + ph * 3.1, h * 0.55 - t * 0.62 + ph)).r;
	float n2 = texture(noise, vec2(UV.x * 1.7 - ph * 1.3, h * 1.25 - t * 1.25)).g;
	float x = (UV.x - 0.5) * 2.0 + (n2 - 0.5) * 0.7 * h + (n1 - 0.5) * 0.25;
	float wide = 0.92 * (1.0 - 0.7 * h) * smoothstep(-0.3, 0.14, h);       // broad base, narrowing column
	float body = 1.0 - smoothstep(0.25, 1.0, abs(x) / max(wide, 0.001));
	float i = clamp((n1 * 0.65 + n2 * 0.35 + 0.42 - h * 1.25) * 2.4, 0.0, 1.0) * body;
	vec3 c = mix(vec3(0.85, 0.10, 0.015), vec3(1.0, 0.42, 0.06), smoothstep(0.08, 0.45, i));
	c = mix(c, vec3(1.0, 0.8, 0.38), smoothstep(0.55, 1.0, i));
	ALBEDO = tint * c * (smoothstep(0.02, 0.3, i) * smoothstep(0.0, 0.07, h));
}
