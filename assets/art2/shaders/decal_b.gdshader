// Painted markings, stains and leaks: alpha quads 4 mm off the wall, lit by the
// same lightmap as the room.
shader_type spatial;
render_mode blend_mix, depth_draw_never, ambient_light_disabled, cull_back;
#define LIGHT_B
#include "decal_core.gdshaderinc"
