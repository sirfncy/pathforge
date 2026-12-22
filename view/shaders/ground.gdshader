// The land: meadow, the monsters' sandy path, trodden soil round the buildings, bare ground
// under rocks and ore, and the lakes. All shapes come from two small masks (see
// ground.gdshaderinc). The grid shows near the mouse pointer while building.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "ground.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable; // r = path, g = mineral, b = stone, a = wood
uniform sampler2D terrain_mask : filter_linear, repeat_disable; // r = rock, g = water, b = built on, a = iron
uniform vec2 cursor = vec2(-100.0);
uniform float grid_alpha = 0.0;

varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float mid = texture(noise, p * 0.13 + 0.21).r;
	float fine = texture(noise, p * 0.57 + 0.71).r;
	float grain = texture(noise, p * 2.3).r;
	float ragged = (mid - 0.5) * 0.3 + (fine - 0.5) * 0.22;
	vec2 q = wander(p);
	vec4 m = soft_mask(mask, q);
	vec4 t = soft_mask(terrain_mask, q);
	vec2 beyond = max(-p, p - map_size);  // tiles outside the map
	float outside = max(beyond.x, beyond.y);

	vec3 col = meadow(p, mix(fine, grain, 0.4));
	vec3 soil = mix(vec3(0.17, 0.115, 0.065), vec3(0.33, 0.24, 0.14), fine) * (0.8 + 0.4 * grain);

	// Trodden earth under and round everything built.
	col = mix(col, soil * 1.15, smoothstep(0.1, 0.4, t.b + ragged * 0.5) * 0.85);

	// Bare ground: grey gravel at rocks and stone, forest soil at trees, rust at iron, violet
	// at aether (which is marked as mineral and iron at once).
	vec3 gravel = mix(vec3(0.19, 0.18, 0.165), vec3(0.4, 0.385, 0.35), fine) * (0.75 + 0.5 * grain);
	col = mix(col, gravel, smoothstep(0.16, 0.42, max(t.r * 0.8, m.b) + ragged * 0.6) * 0.9);
	col = mix(col, mix(gravel, vec3(0.2, 0.33, 0.45), 0.45), smoothstep(0.16, 0.42, m.g + ragged * 0.6) * 0.9);
	col = mix(col, soil, smoothstep(0.14, 0.4, m.a + ragged * 0.6));
	vec3 ore = mix(vec3(0.42, 0.17, 0.08), vec3(0.24, 0.11, 0.33), smoothstep(0.05, 0.25, min(m.g, t.a)));
	col = mix(col, mix(soil, ore, 0.45), smoothstep(0.14, 0.4, t.a + ragged * 0.6));

	// The path: pale sand, darker and full of soil toward the grass.
	float road = m.r * (1.0 - smoothstep(-0.3, 0.3, outside)) + ragged * 0.42;
	vec3 sand = mix(vec3(0.52, 0.4, 0.23), vec3(0.76, 0.62, 0.38), 0.25 + 0.5 * mid + 0.35 * (fine - 0.5)) * (0.9 + 0.2 * grain);
	col = mix(col, soil, smoothstep(0.2, 0.33, road) * 0.8);
	col = mix(col, sand, smoothstep(0.3, 0.46, road));
	col *= 1.0 - 0.13 * smoothstep(0.3, 0.42, road) * (1.0 - smoothstep(0.42, 0.62, road));
	vec2 pc = p * 5.0;  // small round pebbles
	vec2 id = floor(pc);
	float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 at = fract(pc) - (vec2(fract(h * 13.7), fract(h * 71.3)) * 0.5 + 0.25);
	float pebble = (1.0 - smoothstep(0.08, 0.17, length(at))) * step(0.84, h) * smoothstep(0.3, 0.45, road);
	col = mix(col, mix(vec3(0.33, 0.29, 0.24), vec3(0.72, 0.66, 0.55), fract(h * 37.0)) * (1.1 - at.y * 2.5), pebble * 0.85);

	// Lakes: a sandy shore that gets wet, turquoise shallows and a dark blue-green deep.
	float w = t.g + ragged * 0.16;
	col = mix(col, mix(vec3(0.36, 0.3, 0.17), vec3(0.62, 0.52, 0.31), fine) * mix(1.0, 0.55, smoothstep(0.3, 0.4, w)), smoothstep(0.17, 0.32, w));
	float wet = smoothstep(0.39, 0.43, w);
	if (wet > 0.0) {
		float deep = smoothstep(0.4, 0.98, w);
		vec2 drift = TIME * vec2(0.006, 0.0045);
		float n1 = textureLod(noise, p * 0.115 + drift, 2.5).r;
		float n2 = textureLod(noise, p * 0.137 - drift * 1.3 + 0.4, 2.5).r;
		vec3 water = mix(vec3(0.16, 0.42, 0.4), vec3(0.018, 0.115, 0.165), smoothstep(0.0, 0.85, deep + (n1 - 0.5) * 0.25));
		float web = 1.0 - abs(n1 - n2) * 4.0;  // where two drifting clouds meet: light playing on the water
		water += vec3(0.1, 0.2, 0.19) * smoothstep(0.2, 1.0, web) * mix(0.5, 0.28, deep);
		// Foam: a soft line along the shore, and a fainter one that rolls in.
		float roll = fract(TIME * 0.07 + n1 * 0.6);
		float foam = (1.0 - smoothstep(0.0, 0.055, abs(w - 0.435 - (n2 - 0.5) * 0.03))) * 0.75;
		foam += (1.0 - smoothstep(0.0, 0.03, abs(w - mix(0.66, 0.44, roll)))) * sin(roll * PI) * 0.4;
		water = mix(water, vec3(0.75, 0.83, 0.78), foam * smoothstep(0.25, 0.6, n1 + fine * 0.3));
		col = mix(col, water, wet * mix(0.82, 1.0, deep));
	}

	// The forest floor outside: darker, so the field you can build on stands out.
	float wood = smoothstep(-0.12, 0.3, outside + (mid - 0.5) * 0.9);
	col = mix(col, mix(col, vec3(0.05, 0.07, 0.03), 0.25) * mix(0.5, 0.12, smoothstep(0.0, 6.0, outside)), wood);
	col *= cloud_shade(p);

	// Grid near the mouse pointer while building.
	vec2 g = abs(fract(p + 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float fade = grid_alpha * (1.0 - smoothstep(1.5, 5.5, distance(p, cursor))) * step(outside, 0.0);
	ALBEDO = mix(col, vec3(0.95, 0.95, 0.75), line * fade * 0.55);
	ROUGHNESS = 1.0;
}
