shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Blood on the ground: an uneven pool with drops round it, darker where it is thin and dries.

global uniform float dark;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float big = textureLod(noise, p * 0.19 + seed * 0.37, 0.0).r;
	float small = textureLod(noise, p * 0.62 + seed * 0.71, 0.0).r;
	float depth = 0.66 - r + (big - 0.5) * 0.7 + (small - 0.5) * 0.16;
	float pool = smoothstep(0.0, 0.07, depth);
	float drops = smoothstep(0.66, 0.72, small) * smoothstep(1.0, 0.7, r);
	float shine = smoothstep(0.52, 0.62, small) * smoothstep(0.1, 0.3, depth);
	ALBEDO = (mix(vec3(0.05, 0.002, 0.003), vec3(0.115, 0.004, 0.006), smoothstep(0.0, 0.25, depth)) + shine * 0.035) * (1.0 - 0.6 * dark);
	ALPHA = max(pool, drops) * 0.88;
}
