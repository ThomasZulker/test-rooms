// World surface for v2 art rooms. Light is baked (UV2 lightmap, sqrt-encoded);
// the texture already has its relief painted in; a sphere-mapped sheen on
// glossy texels gives metal a moving highlight as the camera turns; lamps in
// the mask's green channel glow. Real-time lights (shots, explosions) add on
// top through ALBEDO; ambient is off because it is in the lightmap.
shader_type spatial;
render_mode ambient_light_disabled;

#include "world_core.gdshaderinc"
