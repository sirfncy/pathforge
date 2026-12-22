// The sky of the title picture and the web page (tools/pictures.gd): a sun just gone down behind
// the forest, streaks of cloud lit from below, the first stars. The game itself never shows a sky.
shader_type sky;

uniform vec2 sunset = vec2(-0.6, -0.8);  // where the sun went down (x, z)

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x), mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float near = pow(max(dot(normalize(EYEDIR.xz), normalize(sunset)), 0.0), 4.0);
	vec3 col = mix(vec3(0.03, 0.032, 0.05), vec3(0.004, 0.007, 0.017), 1.0 - exp(-h * 7.0));
	col += mix(vec3(0.05, 0.03, 0.035), vec3(0.2, 0.062, 0.022), near) * exp(-h * 7.5);
	col += vec3(0.3, 0.13, 0.032) * near * exp(-h * 21.0);
	// Clouds: long streaks, denser higher up, their undersides still lit.
	float turn = atan(EYEDIR.x, -EYEDIR.z);
	vec2 at = vec2(turn * 5.0, h * 34.0);
	float cloud = noise(at) * 0.55 + noise(at * vec2(2.3, 2.1) + 7.0) * 0.3 + noise(at * vec2(5.1, 4.3) + 3.0) * 0.15;
	cloud = smoothstep(0.5, 0.82, cloud) * smoothstep(0.03, 0.12, h) * smoothstep(0.62, 0.3, h);
	vec3 lit = mix(vec3(0.02, 0.018, 0.026), vec3(0.2, 0.065, 0.03), near * exp(-h * 3.2));
	col = mix(col, lit, cloud * 0.75);
	vec2 cell = vec2(turn * 90.0, h * 90.0);
	float star = step(0.985, grain(floor(cell))) * smoothstep(0.32, 0.05, length(fract(cell) - 0.5));
	col += vec3(0.3, 0.32, 0.36) * star * smoothstep(0.24, 0.5, h) * (1.0 - cloud);
	COLOR = col;
}
