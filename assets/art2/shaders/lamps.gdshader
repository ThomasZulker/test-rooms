// Signal lamps whose colour a script owns (door lamp rings, status rails).
// The mesh is a copy of a textured strip, a few millimetres proud of it, with
// the same UVs: this draws only the lamp glass (the texture's emission mask)
// in one flat colour, so a door can turn its lamps blue, orange or red
// without a second texture. Material name: lamps_<theme>_<texture>.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;   // G = emission mask
uniform vec4 color : source_color = vec4(1.0, 0.82, 0.55, 1.0);
uniform float energy = 1.6;
uniform float breathe = 0.0;     // slow swell, 0 .. 0.3
uniform float chase = 0.0;       // 0 steady .. 1 bands of light climbing the mesh (model +Y)
uniform float gap = 0.0;         // 1: every second lamp is dark
uniform float lamps_per_u = 16.0; // lamps across one U of the texture
uniform float chase_len = 2.2;   // metres between two bands
uniform float chase_speed = 7.0; // metres per second

varying float h;

void vertex() {
	h = VERTEX.y;
}

void fragment() {
	float m = texture(mask_tex, UV).g;
	float on = mix(1.0, step(0.5, fract(floor(UV.x * lamps_per_u) * 0.5)), gap);
	float w = 0.5 + 0.5 * sin((h - TIME * chase_speed) * 6.2832 / chase_len);
	float k = mix(1.0 + breathe * sin(TIME * 1.7), 0.18 + 1.6 * w * w * w, chase);
	ALBEDO = color.rgb * energy * k;
	ALPHA = smoothstep(0.2, 0.55, m) * on;
}
