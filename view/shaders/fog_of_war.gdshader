// Fog of war: drifting dark clouds over the tiles the player has not lit up yet.
// reveal is one texel per tile (1 = seen); linear filtering gives a soft edge.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D reveal : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(40.0, 30.0);
uniform float margin = 14.0;  // the plane reaches this far past the map, out to the trees
uniform vec3 fog_color : source_color = vec3(0.07, 0.08, 0.1);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * (map_size + 2.0 * margin) - margin;   // map tiles; outside the map too
	// Past the edge the nearest edge tile decides (the texture clamps), so seen land runs
	// on into the trees and fog runs on as fog.
	float seen = texture(reveal, clamp(p / map_size, vec2(0.0), vec2(1.0))).r;
	float clouds = noise(p * 0.35 + TIME * vec2(0.08, 0.05)) * 0.6 + noise(p * 1.1 - TIME * 0.06) * 0.4;
	float edge = smoothstep(0.15, 0.75, seen + (clouds - 0.5) * 0.35);
	ALBEDO = fog_color * (0.8 + clouds * 0.6);
	ALPHA = (1.0 - edge) * 0.9;
}
