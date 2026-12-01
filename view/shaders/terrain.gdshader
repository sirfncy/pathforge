// Painted terrain in the spirit of Warcraft 3: grass with color variation, a dirt path where the monsters
// walk, and rocky ground on the nodes. The grid is only visible near the mouse pointer while building.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D mask : filter_linear, repeat_disable; // r = path, g = mineral, b = stone, a = wood
uniform sampler2D terrain_mask : filter_linear, repeat_disable; // r = rock, g = water
uniform vec2 map_size = vec2(40.0, 30.0);
uniform vec2 cursor = vec2(-100.0);
uniform float grid_alpha = 0.0;

varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float big = fbm(p * 0.18);
	float mid = fbm(p * 0.9 + 13.0);
	float fine = fbm(p * 5.0 + 31.0);

	// Grass: two green tones, dry patches and a fine "brush texture".
	vec3 grass_dark = vec3(0.11, 0.25, 0.05);
	vec3 grass_light = vec3(0.22, 0.42, 0.09);
	vec3 grass_dry = vec3(0.3, 0.38, 0.11);
	vec3 col = mix(grass_dark, grass_light, smoothstep(0.3, 0.7, big));
	col = mix(col, grass_dry, smoothstep(0.5, 0.75, mid) * 0.4);
	col *= 0.82 + 0.36 * fine;

	vec2 uv = p / map_size;
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0;
	vec4 m = inside ? texture(mask, uv) : vec4(0.0);
	float ragged = (mid - 0.5) * 0.6 + (fine - 0.5) * 0.25;

	// Dirt path with a frayed edge.
	// A clear, light sandy road with a darker trodden rim, so the monsters' way stands out.
	vec3 dirt = mix(vec3(0.62, 0.5, 0.3), vec3(0.74, 0.62, 0.38), fine);
	float road = m.r + ragged * 0.6;
	col = mix(col, col * 0.55, smoothstep(0.28, 0.38, road) * (1.0 - smoothstep(0.42, 0.5, road)));
	col = mix(col, dirt, smoothstep(0.4, 0.5, road));
	// A few small pebbles in the gravel: little round stones, dark or pale.
	vec2 pc = p * 7.0;
	vec2 pid = floor(pc);
	float pr = fract(sin(dot(pid, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 pctr = vec2(fract(pr * 13.7), fract(pr * 71.3)) * 0.6 + 0.2;
	float pebble = (1.0 - smoothstep(0.12, 0.2, length(fract(pc) - pctr))) * step(0.82, pr);
	vec3 pebble_col = pr > 0.91 ? vec3(0.72, 0.68, 0.6) : vec3(0.3, 0.27, 0.24);
	col = mix(col, pebble_col, pebble * smoothstep(0.45, 0.55, road));

	// Natural terrain from the mask alpha: 0.5 = rock (bare stony ground), 0 = lake bed.
	vec4 tm = inside ? texture(terrain_mask, uv) : vec4(0.0);
	float rockiness = tm.r;
	float lakebed = tm.g;
	col = mix(col, mix(vec3(0.17, 0.16, 0.15), vec3(0.26, 0.25, 0.23), fine), smoothstep(0.2, 0.6, rockiness + ragged * 0.5));
	col = mix(col, vec3(0.05, 0.06, 0.055), smoothstep(0.2, 0.7, lakebed + ragged * 0.4));

	// Rocky ground on the nodes.
	vec3 min_rock = mix(vec3(0.2, 0.24, 0.28), vec3(0.36, 0.45, 0.52), fine);
	col = mix(col, min_rock, smoothstep(0.3, 0.55, m.g + ragged));
	vec3 met_rock = mix(vec3(0.24, 0.24, 0.23), vec3(0.4, 0.4, 0.38), fine);  // stone ground
	col = mix(col, met_rock, smoothstep(0.3, 0.55, m.b + ragged));
	vec3 soil = mix(vec3(0.17, 0.12, 0.08), vec3(0.3, 0.21, 0.13), fine);  // wood: forest soil
	col = mix(col, soil, smoothstep(0.3, 0.55, m.a + ragged));

	// Outside the playfield: darker, denser ground so the field stands out clearly.
	if (!inside) {
		vec2 out_d = max(max(-uv, uv - 1.0), vec2(0.0)) * map_size;
		float d = max(out_d.x, out_d.y);
		col = mix(col * 0.55, vec3(0.03, 0.035, 0.03), smoothstep(0.0, 6.0, d) * 0.85);
	}

	// Grid near the mouse pointer while building.
	vec2 g = abs(fract(p + 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float fade = grid_alpha * (1.0 - smoothstep(1.5, 5.5, distance(p, cursor))) * (inside ? 1.0 : 0.0);
	col = mix(col, vec3(0.95, 0.95, 0.75), line * fade * 0.55);

	ALBEDO = col;
	ROUGHNESS = 1.0;
}
