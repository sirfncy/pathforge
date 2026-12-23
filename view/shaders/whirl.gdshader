shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// The whirl in the middle of the Portal: aether drawn round and down into the dark.

#include "ground.gdshaderinc"

instance uniform float charge = 1.0;  // 0 = it hardly stirs, 1 = ready to take a monster

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.42 * log(r + 0.09) + TIME * mix(0.05, 0.2, charge);
	float cloud = textureLod(noise, vec2(turn * 2.0, 0.3 * log(r + 0.09) + TIME * 0.05), 0.0).r;
	float fine = textureLod(noise, vec2(turn * 3.0 + 0.4, 0.9 * r + TIME * 0.09), 0.0).r;
	float arms = smoothstep(0.42, 0.95, 0.5 + 0.3 * cos(turn * TAU * 3.0) + 0.9 * (cloud - 0.45) + 0.35 * (fine - 0.5));
	float eye = smoothstep(0.34, 0.04, r);  // so deep that no light comes back
	vec3 light = mix(vec3(0.03, 0.012, 0.045), mix(vec3(0.1, 0.035, 0.13), vec3(0.5, 0.13, 0.52), charge), arms);
	light += vec3(0.75, 0.42, 0.8) * arms * arms * arms * charge * smoothstep(0.15, 0.6, r) * 0.7;
	light *= 1.0 - 0.94 * eye;
	float body = smoothstep(1.0, 0.88, r);
	ALBEDO = light * body;
	ALPHA = body;
}
