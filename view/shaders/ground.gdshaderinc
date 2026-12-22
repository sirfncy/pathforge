// What the ground, the grass and everything standing on them have in common.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;  // soft clouds, 0..1
uniform vec2 map_size = vec2(40.0, 30.0);

// The masks have one pixel per tile. Reading them through a cubic B-spline turns the squares
// into soft, round shapes.
vec4 soft_mask(sampler2D tex, vec2 p) {
	vec2 i = floor(p - 0.5);
	vec2 f = p - 0.5 - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0 + w1;
	vec2 g1 = 1.0 - g0;
	vec2 a = (i - 0.5 + w1 / g0) / map_size;
	vec2 b = (i + 1.5 + w3 / g1) / map_size;
	return g0.y * (g0.x * textureLod(tex, a, 0.0) + g1.x * textureLod(tex, vec2(b.x, a.y), 0.0))
		+ g1.y * (g0.x * textureLod(tex, vec2(a.x, b.y), 0.0) + g1.x * textureLod(tex, b, 0.0));
}

// Where a point on the ground looks up the masks: a little off, so nothing runs dead straight.
vec2 wander(vec2 p) {
	vec2 slow = vec2(textureLod(noise, p * 0.043, 1.0).r, textureLod(noise, p * 0.043 + 0.5, 1.0).r) - 0.5;
	return p + slow * 1.15;
}

// Meadow: lush and dry patches in several sizes.
vec3 meadow(vec2 p, float fine) {
	float big = textureLod(noise, p * 0.017, 0.0).r;
	float mid = textureLod(noise, p * 0.071 + 0.37, 0.0).r;
	vec3 col = mix(vec3(0.085, 0.215, 0.05), vec3(0.205, 0.385, 0.085), smoothstep(0.28, 0.72, big));
	col = mix(col, vec3(0.32, 0.38, 0.11), smoothstep(0.5, 0.8, mid) * 0.5);
	return col * (0.78 + 0.44 * fine);
}

// Shadows of clouds drifting over the land.
float cloud_shade(vec2 p) {
	return 1.0 - 0.2 * smoothstep(0.5, 0.72, textureLod(noise, p * 0.011 + TIME * vec2(0.0022, 0.0013), 1.0).r);
}

// Slow gusts that travel over the map.
float wind(vec2 p) {
	return sin(TIME * 0.8 + p.x * 0.35 + p.y * 0.5) * 0.6 + sin(TIME * 2.1 + p.x * 1.3 - p.y * 0.9) * 0.25;
}
