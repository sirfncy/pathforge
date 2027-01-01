// Tufts of grass over the whole meadow. They take the colour of the ground they stand on, sway
// in the wind, and lie down where there is a path, water, ore or a building.
// COLOR.r = height along the blade, COLOR.g = 1 on flowers, which have INSTANCE_CUSTOM for colour.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;

#include "ground.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D terrain_mask : filter_linear, repeat_disable;
uniform vec2 second_rift = vec2(0.0);  // its column, and how far it has opened: 0 = not at all

varying vec3 glow;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	vec2 q = wander(at);
	vec4 m = soft_mask(mask, q);
	vec4 t = soft_mask(terrain_mask, q);
	float bare = max(max(m.r * 1.15, max(m.g, m.b)), max(m.a, max(max(t.r, t.g * 1.5), max(t.b * 1.5, t.a))));
	float grow = 1.0 - smoothstep(0.1, 0.36, max(bare, scorched(at, second_rift)));
	VERTEX *= grow;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lean = wind(world.xz) * COLOR.r * COLOR.r * 0.07;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(lean, 0.0, lean * 0.7);
	float fine = textureLod(noise, at * 0.57 + 0.71, 0.0).r;
	vec3 col = meadow(at, fine, textureLod(noise, at * MOSS.x + MOSS.y, 0.0).r) * mix(0.8, 1.35, COLOR.r);
	col.r *= 1.0 + 0.12 * COLOR.r;
	col = soaked(mix(col, INSTANCE_CUSTOM.rgb * COLOR.r * COLOR.r, COLOR.g));
	vec2 beyond = max(-at, at - map_size);
	COLOR.rgb = col * mix(1.0, 0.5, smoothstep(-0.12, 0.3, max(beyond.x, beyond.y))) * cloud_shade(at);
	glow = lamplight(vec3(at.x, 0.0, at.y), vec3(0.0, 1.0, 0.0));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * glow;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;  // lit like the ground, from both sides
	ROUGHNESS = 1.0;
}
