// Light strips and screens: plain emissive colour (they are the light sources
// the bake used, so they must look bright).
shader_type spatial;
render_mode unshaded;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 2.2;
void fragment() {
	ALBEDO = color.rgb * energy;
}
