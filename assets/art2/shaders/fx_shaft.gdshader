// Fx2 light shafts: a soft cone of lit air. All shafts of a room are one mesh (one draw
// call). Each cone is an open hull whose brightness follows the facing ratio, which is
// the length of the view ray inside a round beam, so it reads as a volume from any side.
// Vertex: UV = (around, along), UV2 = (length m, seed), COLOR.rgb = colour * strength.
// The same shader spins beacon beams (MultiMesh, CUSTOM = (phase, period)): about local y.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float far = 40.0;
varying vec3 tint;
varying vec2 dim;

void vertex() {
	if (INSTANCE_CUSTOM.y > 0.0) {
		float a = 6.2831853 * (clock / INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
		float c = cos(a);
		float s = sin(a);
		VERTEX = vec3(VERTEX.x * c + VERTEX.z * s, VERTEX.y, -VERTEX.x * s + VERTEX.z * c);
		NORMAL = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, -NORMAL.x * s + NORMAL.z * c);
	}
	tint = COLOR.rgb;
	dim = UV2;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = UV.y;
	float body = smoothstep(0.0, 0.04, along) * pow(1.0 - along, 1.25);
	// rays: streaks that run the length of the beam; dust: broad patches drifting down it
	float rays = texture(noise, vec2(UV.x * 3.0 + dim.y * 7.0 + clock * 0.004, along * 0.07 + dim.y)).b;
	float dust = texture(noise, vec2(UV.x * 2.0 + dim.y * 3.0 - clock * 0.006, along * dim.x * 0.11 - clock * 0.02)).r;
	float d = length(VERTEX);
	float fade = smoothstep(0.3, 2.0, d) * (1.0 - smoothstep(far * 0.75, far, d));
	ALBEDO = tint * (4.0 * pow(facing, 1.35) * body * (0.62 + 0.4 * rays + 0.5 * dust * rays) * fade);
}
