// The sky of the posters (tools/poster.gd): the sun just gone down behind the forest, banks of
// cloud lit from below, the first stars. The game itself never shows a sky.
shader_type sky;

uniform vec2 sunset = vec2(-1.0, 0.0);  // where the sun went down (x, z) ...
uniform float glow = 1.0;               // ... and how bright it still is there

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x), mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0, 1.0)), f.x), f.y);
}

float billow(vec2 p) {
	float sum = 0.0;
	float part = 0.5;
	for (int i = 0; i < 6; i++) {
		sum += noise(p) * part;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 11.7;
		part *= 0.5;
	}
	return sum;
}

// A layer of cloud, seen from below. at: a place in it. Long banks that run across the view.
float cover(vec2 at) {
	vec2 p = at * vec2(0.62, 0.3);
	p += vec2(billow(p * 1.4 + 3.0), billow(p * 1.4 + 9.0)) * 0.9;
	return smoothstep(0.47, 0.78, billow(p));
}

void sky() {
	vec3 dir = EYEDIR;
	float h = max(dir.y, 0.0);
	vec2 sun = normalize(sunset);
	float near = max(dot(normalize(dir.xz), sun), 0.0);
	float wide = pow(near, 3.0);
	vec3 col = mix(vec3(0.03, 0.044, 0.075), vec3(0.006, 0.011, 0.024), smoothstep(0.05, 0.62, h));
	col = mix(mix(vec3(0.075, 0.066, 0.085), vec3(0.3, 0.13, 0.085), wide), col, 1.0 - exp(-h * 7.0));
	col += vec3(0.85, 0.4, 0.13) * wide * exp(-h * 15.0) * glow;
	col += vec3(1.5, 0.95, 0.45) * pow(near, 30.0) * exp(-h * 26.0) * glow;
	vec2 at = dir.xz / (h + 0.1);
	at = vec2(dot(at, vec2(-sun.y, sun.x)), dot(at, sun)) + vec2(4.3, 1.0);
	float cloud = cover(at);
	float under = clamp((cloud - cover(at + vec2(0.0, 0.35))) * 1.6 + 0.45, 0.0, 1.0);  // the side towards the sun
	vec3 dull = mix(vec3(0.02, 0.025, 0.04), vec3(0.07, 0.04, 0.045), wide);
	vec3 lit = mix(vec3(0.05, 0.045, 0.06), mix(vec3(0.34, 0.12, 0.08), vec3(1.1, 0.5, 0.18), exp(-h * 9.0)), wide) * mix(0.6, 1.0, glow);
	float seen = cloud * smoothstep(0.015, 0.1, h);
	col = mix(col, mix(dull, lit, under * exp(-h * 1.6)), seen * 0.85);
	vec2 turn = vec2(atan(dir.x, -dir.z) * 95.0, h * 95.0);
	float star = step(0.985, grain(floor(turn))) * smoothstep(0.26, 0.04, length(fract(turn) - 0.5));
	col += vec3(0.3, 0.32, 0.36) * star * grain(floor(turn) + 5.0) * smoothstep(0.2, 0.45, h) * (1.0 - seen);
	COLOR = col;
}
