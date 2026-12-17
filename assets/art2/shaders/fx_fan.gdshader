// Fx2 vent fans: every fan of a room in one MultiMesh. The quad stands still and the
// blade texture turns in it; eight samples along the sweep give the blur of speed.
// Instance: basis = orientation * diameter, COLOR = tint, CUSTOM = (rpm, phase).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D blades : source_color, filter_linear_mipmap, repeat_disable;
uniform float clock = 0.0;
varying vec2 spin;
varying vec3 tint;

void vertex() {
	spin = vec2(INSTANCE_CUSTOM.x * 0.1047198, INSTANCE_CUSTOM.y * 6.2831853);
	tint = COLOR.rgb;
}

void fragment() {
	vec2 p = UV - 0.5;
	float a0 = clock * spin.x + spin.y;
	float blur = clamp(abs(spin.x) / 70.0, 0.0, 0.45);
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		float a = a0 + blur * (float(i) / 7.0 - 0.5);
		float c = cos(a);
		float s = sin(a);
		vec4 tx = texture(blades, vec2(p.x * c - p.y * s, p.x * s + p.y * c) + 0.5);
		sum += vec4(tx.rgb * tx.a, tx.a);
	}
	sum *= 0.125;
	ALBEDO = sum.rgb / max(sum.a, 0.001) * tint;
	ALPHA = sum.a;
}
