// Baked-light surface for art rooms (Prime-style: world light is painted into
// a lightmap offline, so the GPU pays for one texture read, not for lights).
// UV  = tiling material texture (albedo + normal), UV2 = the room's lightmap.
// The lightmap stores sqrt(light / light_scale) for precision in the shadows.
// Real-time lights (shots, explosions) still add on top; ambient light does not
// (it is already in the lightmap), and the sun skips these meshes (cull mask).
shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float light_scale = 4.0;
uniform vec3 sun_dir = vec3(0.5, -0.75, -0.45);   // direction the sunlight travels (world)
uniform float relief = 0.9;        // how much the normal map shapes the baked sunlight
uniform float waterline = -1000.0; // world height of the flood line (stone only)
uniform float sway = 0.0;          // foliage wind (metres)
uniform float roughness = 0.92;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		float s = sin(TIME * 1.1 + world.x * 0.35 + world.z * 0.27) + 0.4 * sin(TIME * 2.3 + world.y * 0.9);
		VERTEX.xz += vec2(s, s * 0.6) * sway;
	}
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * tint.rgb * COLOR.rgb;
	vec3 nm = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	vec3 lm = texture(light_tex, UV2).rgb;
	lm = lm * lm * light_scale;
	// Relief: tilt the baked sunlight by the normal map, only where sun falls.
	vec3 n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
	vec3 to_sun = normalize((VIEW_MATRIX * vec4(-sun_dir, 0.0)).xyz);
	float sunlit = smoothstep(0.45, 1.4, dot(lm, vec3(0.333)));
	lm *= 1.0 + clamp(dot(n, to_sun) - dot(NORMAL, to_sun), -0.6, 0.6) * relief * sunlit;
	if (waterline > -999.0) {
		vec2 guv = vec2(world.x + world.z, world.y) * vec2(0.23, 0.11);
		float g = texture(grime_tex, guv).r;
		float h = world.y - waterline + (g - 0.5) * 0.5;
		float line = smoothstep(0.22, 0.0, abs(h)) * 0.45;
		float below = smoothstep(0.1, -0.4, h) * (0.12 + 0.22 * g);
		vec3 silt = vec3(0.42, 0.36, 0.3);
		a = mix(a, a * silt * 1.4, below);
		a *= 1.0 - line;
	}
	ALBEDO = a;
	NORMAL_MAP = nm * 0.5 + 0.5;
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
	EMISSION = a * lm;
}
