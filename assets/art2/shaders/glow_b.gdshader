// Lamp glass on a switched circuit: glow.gdshader, dimmed to a dull ember by
// the room's circuit level where it stands (zone_tex, see world_core.gdshaderinc).
shader_type spatial;
render_mode unshaded;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 3.0;
uniform float rim = 0.35;
uniform float off_level = 0.035;   // what is left of the glass when the circuit is dead
uniform sampler2D zone_tex : filter_linear, repeat_disable;
uniform vec4 zone_map = vec4(0.0, 0.0, 1.0, 0.0);
varying float zone_u;
void vertex() {
	zone_u = dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, zone_map.xyz) + zone_map.w;
}
void fragment() {
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.6);
	float zl = texture(zone_tex, vec2(zone_u, 0.5)).r;
	ALBEDO = color.rgb * energy * mix(1.0 - rim, 1.0, f) * mix(off_level, 1.0, zl) * COLOR.rgb;
}
