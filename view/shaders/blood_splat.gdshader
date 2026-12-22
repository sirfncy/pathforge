shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Blood that sinks into the ground: a ragged, uneven stain with drops round it.

global uniform float dark;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float big = textureLod(noise, p * 0.19 + seed * 0.37, 0.0).r;
	float small = textureLod(noise, p * 0.62 + seed * 0.71, 0.0).r;
	float grit = textureLod(noise, p * 1.7 + seed * 0.13, 0.0).r;
	float depth = 0.52 - r + (big - 0.5) * 0.9 + (small - 0.5) * 0.45 + (grit - 0.5) * 0.3;
	float pool = smoothstep(-0.06, 0.22, depth) * mix(0.55, 1.0, smoothstep(0.35, 0.6, grit + depth * 0.5));
	float drops = smoothstep(0.64, 0.7, small + (grit - 0.5) * 0.12) * smoothstep(1.0, 0.65, r);
	ALBEDO = mix(vec3(0.075, 0.014, 0.008), vec3(0.06, 0.003, 0.003), smoothstep(0.0, 0.3, depth)) * (1.0 - 0.6 * dark);
	ALPHA = max(pool, drops * 0.8) * 0.8;
}
