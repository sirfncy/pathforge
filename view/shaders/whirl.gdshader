shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// The whirl in the middle of the Portal and in the hole of a Twinstone: aether drawn round and down
// into the dark. When the Portal's has drained away the floor below lies bare, and the charge shines
// in the three arms cut into that.

#include "ground.gdshaderinc"

uniform float arms = 0.0;  // are there arms in a floor under it?
instance uniform float wide = 1.0;    // how far it reaches: 0 = gone, 1 = to the kerb
instance uniform float turned = 0.0;  // turns it has made on top of its own pace
instance uniform float charge = 0.0;  // how much light there is in the floor, or, without arms, in the whirl

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float far = length(p);
	float way = atan(p.y, p.x) / TAU;
	float r = far / max(wide, 0.001);
	float turn = way + 0.42 * log(r + 0.09) + TIME * 0.2 + turned;
	float cloud = textureLod(noise, vec2(turn * 2.0, 0.3 * log(r + 0.09) + TIME * 0.05), 0.0).r;
	float fine = textureLod(noise, vec2(turn * 3.0 + 0.4, 0.9 * r + TIME * 0.09), 0.0).r;
	float bright = smoothstep(0.42, 0.95, 0.5 + 0.3 * cos(turn * TAU * 3.0) + 0.9 * (cloud - 0.45) + 0.35 * (fine - 0.5));
	float eye = smoothstep(0.34, 0.04, r);  // so deep that no light comes back
	vec3 light = mix(vec3(0.03, 0.012, 0.045), vec3(0.5, 0.13, 0.52), bright);
	light += vec3(0.75, 0.42, 0.8) * bright * bright * bright * smoothstep(0.15, 0.6, r) * 0.7;
	light *= (1.0 - 0.94 * eye) * (1.0 + 1.3 * charge * (1.0 - arms));
	light += vec3(1.1, 0.42, 1.1) * smoothstep(0.3, 0.0, abs(r - 0.86)) * (1.0 - wide);  // its edge glows as it moves
	float body = smoothstep(1.0, 0.88, r) * smoothstep(0.0, 0.05, wide);

	float cut = smoothstep(0.86, 0.96, cos((way + 0.42 * log(far + 0.09)) * TAU * 3.0)) * smoothstep(0.24, 0.3, far) * smoothstep(0.86, 0.8, far) * (1.0 - body) * arms;
	vec3 left = mix(vec3(0.022, 0.014, 0.024), vec3(0.62, 0.17, 0.62) * (0.85 + 0.15 * sin(TIME * 2.5 - far * 7.0)), charge);
	ALBEDO = light * body + left * cut;
	ALPHA = body + 0.8 * cut;
}
