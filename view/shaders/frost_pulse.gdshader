shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A wave of frost running out over the ground: a bright, ragged front, and behind it rime that
// grows in veins like ice on a window and melts away.

global uniform float dark;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float progress = 0.0;  // 0 -> 1 over the wave's life
instance uniform float deep = 0.0;      // 1 = the Frost Spire's: whiter and thicker
instance uniform float own = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float reach = 1.0 - (1.0 - progress) * (1.0 - progress);
	vec2 spot = p * 0.42 + own * 7.0;
	float big = textureLod(noise, spot, 0.0).r;
	float fine = textureLod(noise, spot * 3.1 + 0.3, 0.0).r;
	float front = reach * (0.97 + 0.05 * sin(a * 9.0 + own * 20.0)) + (fine - 0.5) * 0.12 * reach - 0.02;
	float behind = front - r;
	float melt = 1.0 - smoothstep(0.35, 1.0, progress);
	float wave = exp(-pow(max(behind, 0.0) * 13.0, 1.2)) * smoothstep(-0.02, 0.012, behind);
	float veins = 1.0 - smoothstep(0.0, 0.055 + 0.03 * deep, abs(big - 0.5) * (0.6 + fine));
	veins = max(veins, (1.0 - smoothstep(0.0, 0.05, abs(fine - 0.5))) * 0.65);
	float rime = smoothstep(0.0, 0.05, behind) * smoothstep(0.75, 0.1, behind) * (0.12 + 0.5 * veins);
	vec3 ice = mix(vec3(0.13, 0.42, 0.72), vec3(0.2, 0.5, 0.74), deep) * (1.0 - 0.45 * dark);
	float v = (wave * 1.1 + rime * (0.8 + 0.4 * deep)) * melt * smoothstep(1.0, 0.96, r);
	ALBEDO = ice * v + vec3(0.3, 0.42, 0.5) * wave * wave * melt * (1.0 - 0.45 * dark);
	ALPHA = clamp(v * 0.7, 0.0, 1.0);
}
