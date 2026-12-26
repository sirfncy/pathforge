shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled;
// The shell round a warded boss (view/monster_view.gd): smoky glass over a fire. It closes from the
// ground up, every hit opens its cracks a little further, and when the last has struck it breaks.

global uniform float dark;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float left = 1.0;    // the share of the hits it still takes
instance uniform float closed = 1.0;  // 0 -> 1 while it closes
instance uniform float struck = 0.0;  // 1 = struck this very moment

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

float web(vec3 p, vec3 w) {
	return texture(noise, p.zy).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(spot)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float big = web(spot * 0.32 + 0.1, w);
	float fine = web(spot * 1.1 + 0.6, w);
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = pow(edge, 2.6);

	float worn = 1.0 - left;
	float off = abs(big - 0.5 + (fine - 0.5) * 0.16);
	float px = fwidth(off) * 1.4;
	float wide = 0.006 + 0.03 * worn;
	float crack = smoothstep(wide + px, wide * 0.3, off) * smoothstep(0.5, 0.36, fine - 0.6 * worn);
	float heat = smoothstep(0.1, 0.0, off) * (0.12 + 0.5 * worn);

	float high = spot.y * 0.5 + 0.5 + (fine - 0.5) * 0.14;
	float front = closed * 1.25 - 0.1 - high;
	float there = smoothstep(0.0, 0.03, front);
	float seam = smoothstep(0.13, 0.0, abs(front)) * (1.0 - smoothstep(0.85, 1.0, closed));

	vec3 glass = mix(vec3(0.05, 0.042, 0.045), vec3(0.17, 0.13, 0.12), rim) * (1.0 - 0.45 * dark);
	float cover = (0.2 + 0.5 * rim + 0.16 * (big - 0.5)) * there;
	vec3 deep = vec3(1.0, 0.2, 0.03);
	vec3 bright = vec3(1.0, 0.5, 0.16);
	vec3 fire = mix(deep, bright, crack) * crack * (0.5 + 0.9 * worn) + deep * heat * 0.4;
	fire += bright * struck * (0.1 + 0.55 * rim + 0.5 * crack);
	fire += deep * rim * 0.16;
	ALBEDO = glass * cover + fire * there * 0.9 + bright * seam * 0.9;
	ALPHA = clamp(cover + crack * 0.35 * there + seam * 0.4, 0.0, 1.0);
}
