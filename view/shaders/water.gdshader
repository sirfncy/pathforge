// Lakes: one plane over the whole map that reads the lakes from the terrain mask
// (alpha 0 = water), so shorelines are smooth and organic instead of square tiles.
// Depth is estimated by sampling the mask around each point: shallow, lighter water at the
// shore, darker in the middle. Two scrolling normal maps make ripples that catch the low
// sun, and an animated foam band runs along the shore.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform sampler2D mask : filter_linear, repeat_disable;  // terrain mask: g = water
uniform vec2 map_size = vec2(40.0, 60.0);
uniform sampler2D ripple_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 deep_col : source_color = vec3(0.1, 0.17, 0.19);
uniform vec3 shallow_col : source_color = vec3(0.24, 0.31, 0.3);
uniform vec3 foam_col : source_color = vec3(0.72, 0.75, 0.7);

varying vec3 wp;

float water_at(vec2 p) {
	// Outside the map the edge is stretched outward, so a stream leaving the map runs on.
	vec2 uv = clamp(p / map_size, vec2(0.0005), vec2(0.9995));
	return texture(mask, uv).g;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float wobble = texture(noise, p * 0.07).r - 0.5;
	float w = water_at(p + vec2(wobble, -wobble) * 0.7);
	float alpha = smoothstep(0.38, 0.55, w);
	if (alpha < 0.01) {
		discard;
	}
	// Depth: how much water there is in rings around this point.
	float ring1 = 0.0;
	float ring2 = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		ring1 += water_at(p + d * 1.0);
		ring2 += water_at(p + d * 2.2);
	}
	float depth = clamp((ring1 / 8.0) * 0.45 + (ring2 / 8.0) * 0.55, 0.0, 1.0);
	depth = smoothstep(0.5, 1.0, depth);

	// Ripples: two normal maps drifting in different directions.
	vec2 t = vec2(TIME * 0.006, TIME * 0.004);
	vec3 n1 = texture(ripple_a, p * 0.11 + t).rgb;
	vec3 n2 = texture(ripple_b, p * 0.23 - t * 1.6).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.55;

	vec3 col = mix(shallow_col, deep_col, depth);
	// Ripples shown directly in the colour too (the top-down camera barely sees the specular).
	float ripple = (n1.x - 0.5) * 0.9 + (n2.y - 0.5) * 0.7;
	col *= 1.0 + ripple * 0.35;
	// A faint cold sky sheen that brightens toward the open water.
	col += vec3(0.05, 0.07, 0.08) * depth * (0.6 + 0.4 * sin(p.x * 0.4 + p.y * 0.3 + TIME * 0.07));

	// Foam: a narrow animated band right at the shoreline (where w rises from 0.4 to ~0.8).
	float shore = smoothstep(0.38, 0.48, w) * (1.0 - smoothstep(0.58, 0.82, w));
	float pulse = sin(TIME * 0.45 + depth * 18.0 + wobble * 6.0) * 0.5 + 0.5;
	float foam_tex = texture(noise, p * 0.6 + vec2(TIME * 0.013, -TIME * 0.01)).r;
	float foam = shore * smoothstep(0.45, 0.7, foam_tex + pulse * 0.3);
	col = mix(col, foam_col, foam * 0.6);

	// Glints where the ripples face the low sun.
	float glint = smoothstep(0.82, 0.95, texture(noise, p * 1.7 + t * 4.0).r) * (1.0 - foam) * depth;

	ALBEDO = col;
	EMISSION = vec3(0.9, 0.75, 0.55) * glint * 0.35;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.85;
	ALPHA = alpha * mix(0.7, 0.96, depth);
}
