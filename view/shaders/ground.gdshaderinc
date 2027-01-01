// What the ground, the grass and everything standing on them have in common.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;  // soft clouds, 0..1
uniform sampler2D close_by : repeat_enable, filter_linear_mipmap;  // light and dark of what covers the ground: grass, sand, gravel, leaves (tools/land.gd)
global uniform vec2 map_size;  // of the land, in tiles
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

// The ground from close by. Two pieces of the picture take turns in patches, so it never seems
// to repeat.
vec4 close_up(vec2 p, float clouds) {
	return mix(texture(close_by, p / 6.0), texture(close_by, p / 6.0 + vec2(0.37, 0.61)), smoothstep(0.42, 0.58, clouds));
}

// Meadow: lush and dry patches in several sizes. low = the noise at MOSS.
const vec2 MOSS = vec2(0.13, 0.21);  // its scale, and where it is read
vec3 meadow(vec2 p, float fine, float low) {
	float big = textureLod(noise, p * 0.017, 0.0).r;
	float mid = textureLod(noise, p * 0.071 + 0.37, 0.0).r;
	vec3 col = mix(vec3(0.044, 0.096, 0.04), vec3(0.096, 0.163, 0.061), smoothstep(0.28, 0.72, big));
	col = mix(col, vec3(0.162, 0.166, 0.086), smoothstep(0.5, 0.8, mid) * 0.5);
	// Beds of clover and moss, darker and cooler, and here and there a breath of heather.
	col = mix(col, vec3(0.036, 0.08, 0.041), smoothstep(0.43, 0.62, low) * 0.65);
	col = mix(col, vec3(0.108, 0.1, 0.07), smoothstep(0.6, 0.74, 1.0 - low) * smoothstep(0.4, 0.6, big) * 0.4);
	return col * (0.78 + 0.44 * fine);
}

// The monsters' path: pale sand, trodden hard and darker where they walk most (worn, 0..1).
// near = close_up(), mid and fine = the noise at two sizes.
vec3 path_sand(vec4 near, float mid, float fine, float worn) {
	float tone = 0.25 + 0.5 * mid + 0.35 * (fine - 0.5);
	vec3 sand = mix(vec3(0.3, 0.236, 0.155), vec3(0.455, 0.378, 0.262), tone) * mix(0.42, 1.58, near.g);
	// Where the sand has been walked away the darker earth under it shows, with small stones in it.
	float bald = smoothstep(0.5, 0.68, 1.0 - mid + (fine - 0.5) * 0.7 + (near.g - 0.5) * 0.25);
	sand = mix(sand, vec3(0.225, 0.172, 0.112) * mix(0.35, 1.7, mix(near.g, near.b, 0.65)), bald * 0.6);
	return sand * mix(1.04, 0.84, smoothstep(0.55, 0.95, worn + (fine - 0.5) * 0.4));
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

// The monsters' road runs from a rift in the earth beyond the left edge of the land to a village
// beyond the right one, both halfway down. Late in the game a second rift opens beyond the upper
// edge, at some column. A point as seen from the middle of either; x runs the way the monsters come out:
vec2 from_rift(vec2 p) {
	return p - vec2(-1.7, floor(map_size.y * 0.5) + 0.5);
}

vec2 from_second_rift(vec2 p, float column) {
	return vec2(p.y + 1.7, p.x - column);
}

vec2 from_village(vec2 p) {
	return p - vec2(map_size.x + 3.6, floor(map_size.y * 0.5) + 0.5);
}

// How scorched the ground is, 0..1: black round the rifts, the last of it a few tiles in on the land.
// second = the column of the second rift, and how far it has opened (0 = not at all).
float scorched(vec2 p, vec2 second) {
	float far = length(from_rift(p) * vec2(0.85, 1.0));
	if (second.y > 0.0) {
		far = min(far, length(from_second_rift(p, second.x) * vec2(0.85, 1.0)) + 1.8 * (1.0 - second.y));
	}
	return 1.0 - smoothstep(2.6, 5.2, far + (textureLod(noise, p * 0.12, 1.0).r - 0.5) * 4.0);
}

// Outside the land the forest sinks into mist, the ground first and the crowns last.
// How much of a point is gone, 0..1; what is left to see there is mist_color().
float mist(vec3 at) {
	vec2 beyond = max(max(-at.xz, at.xz - map_size), vec2(0.0));
	if (beyond.x + beyond.y < 1.0) {
		return 0.0;
	}
	float drift = textureLod(noise, at.xz * 0.021 + TIME * vec2(0.0035, 0.002), 1.0).r - 0.5;
	return smoothstep(1.0, 20.0, length(beyond) + drift * 9.0 - at.y * 1.1);
}

vec3 mist_color() {  // as in view/lighting.gd
	return mix(vec3(0.021, 0.036, 0.042), vec3(0.007, 0.012, 0.022), dark);
}

// Slow gusts that travel over the map.
float wind(vec2 p) {
	return sin(TIME * 0.8 + p.x * 0.35 + p.y * 0.5) * 0.6 + sin(TIME * 2.1 + p.x * 1.3 - p.y * 0.9) * 0.25;
}
