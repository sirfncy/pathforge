// Darkness that swallows the forest around the playfield: transparent over the map,
// fading to black a few tiles outside it, so the world has no hard edge.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec2 map_size = vec2(40.0, 60.0);
uniform float fade_start = 1.5;   // tiles outside the map where darkening begins
uniform float fade_end = 10.0;    // fully black from here

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 outside = max(max(-p, p - map_size), vec2(0.0));
	float d = length(outside);
	float a = smoothstep(fade_start, fade_end, d);
	ALBEDO = vec3(0.16, 0.14, 0.22);  // a deep violet dusk around the island
	ALPHA = a * a * (3.0 - 2.0 * a);
}
