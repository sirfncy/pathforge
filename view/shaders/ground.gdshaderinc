// What the ground, the grass and everything standing on them have in common.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;  // soft clouds, 0..1
uniform vec2 map_size = vec2(40.0, 30.0);
global uniform float dark;  // 0 = day, 1 = night (see view/lighting.gd)
global uniform float wet;   // 0 = dry, 1 = pouring rain
global uniform float lamps;  // how bright the lamps are: 0 = out
global uniform sampler2D lamp_map : filter_linear, repeat_disable;  // their light on the land (see view/lamps.gd)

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
	vec3 col = mix(vec3(0.044, 0.096, 0.04), vec3(0.096, 0.163, 0.061), smoothstep(0.28, 0.72, big));
	col = mix(col, vec3(0.162, 0.166, 0.086), smoothstep(0.5, 0.8, mid) * 0.5);
	return col * (0.78 + 0.44 * fine);
}

// Shadows of clouds drifting over the land: warm where the sun gets through, cool in between.
vec3 cloud_shade(vec2 p) {
	float shade = smoothstep(0.46, 0.7, textureLod(noise, p * 0.011 + TIME * vec2(0.0022, 0.0013), 1.0).r);
	return mix(vec3(1.03, 1.0, 0.96), vec3(0.72, 0.78, 0.88), shade * (1.0 - 0.7 * max(dark, wet)));
}

// The light of the lamps on a surface. One that faces a lamp reads the map a little nearer to
// it and so gets more; high up there is less.
vec3 lamplight(vec3 at, vec3 normal) {
	if (lamps <= 0.0) {
		return vec3(0.0);
	}
	vec2 uv = (at.xz + normal.xz * 0.7 + 6.0) * 8.0 / vec2(textureSize(lamp_map, 0));
	vec3 light = textureLod(lamp_map, uv, 0.0).rgb * lamps * mix(1.0, 0.4, smoothstep(1.0, 3.0, at.y));
	return light * 1.12 / (1.0 + 0.55 * max(light.r, light.b));  // many lamps close together do not burn out
}

// Soaked by the rain: darker, a little cooler.
vec3 soaked(vec3 col) {
	return col * mix(vec3(1.0), vec3(0.6, 0.66, 0.68), wet);
}

// Rings where rain drops hit water, 0..1: one per small square, each time somewhere else.
float rain_rings(vec2 p) {
	vec2 q = p * 2.6;
	float h = fract(sin(dot(floor(q), vec2(12.9898, 78.233))) * 43758.5453);
	float t = TIME * (0.9 + 0.4 * h) + h * 17.0;
	float n = fract(sin(floor(t) * 7.13 + h * 91.7) * 4375.85);
	vec2 at = fract(q) - 0.5 - (vec2(n, fract(n * 57.3)) - 0.5) * 0.45;
	t = fract(t);
	return (1.0 - smoothstep(0.015, 0.06, abs(length(at) - t * 0.28))) * (1.0 - t) * step(0.35, n);
}

// Slow gusts that travel over the map.
float wind(vec2 p) {
	return sin(TIME * 0.8 + p.x * 0.35 + p.y * 0.5) * 0.6 + sin(TIME * 2.1 + p.x * 1.3 - p.y * 0.9) * 0.25;
}
