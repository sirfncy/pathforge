shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Soot and ash on the ground round a house that burns: black in the middle, ragged at the edge.

#include "ground.gdshaderinc"

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float big = texture(noise, place.xz * 0.24).r;
	float small = texture(noise, place.xz * 0.9).r;
	float r = length(UV * 2.0 - 1.0);
	float soot = smoothstep(0.0, 0.5, 1.0 - r + (big - 0.5) * 0.7 + (small - 0.5) * 0.6) * smoothstep(1.0, 0.75, r);
	ALBEDO = mix(vec3(0.014, 0.012, 0.011), vec3(0.06, 0.055, 0.05), smoothstep(0.5, 0.75, small)) * (1.0 - 0.6 * dark);
	ALPHA = soot * 0.95 * (1.0 - mist(place));
}
