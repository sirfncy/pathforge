// Fog of war: dark, drifting mist over the tiles the player has not lit up yet.
// reveal is one texel per tile (1 = seen, blurred a little); the mist has a soft, ragged edge.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

#include "ground.gdshaderinc"

uniform sampler2D reveal : filter_linear, repeat_disable;

varying vec2 p;  // map tiles; outside the map too

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float seen = soft_mask(reveal, clamp(p, vec2(0.0), map_size)).r;
	float clouds = textureLod(noise, p * 0.032 + TIME * vec2(0.005, 0.0035), 1.0).r;
	float edge = smoothstep(0.1, 0.95, seen + (clouds - 0.5) * 4.0 * seen * (1.0 - seen));
	// Swells of mist, faintly lit from above; out in the forest they sink into its own.
	float swell = smoothstep(0.32, 0.75, textureLod(noise, p * 0.013 - TIME * vec2(0.0018, 0.0012), 1.0).r * 0.62 + clouds * 0.38);
	swell *= (1.0 - mist(vec3(p.x, 0.0, p.y))) * (1.0 - 0.55 * dark);
	ALBEDO = mix(mist_color(), vec3(0.06, 0.085, 0.108), swell);
	ALPHA = (1.0 - edge) * 0.965;
}
