// Murky water for lakes: dark grey-green with slow ripples in world space, so neighbouring
// tiles join seamlessly.
shader_type spatial;

uniform vec3 deep : source_color = vec3(0.2, 0.26, 0.27);
uniform vec3 shallow : source_color = vec3(0.3, 0.37, 0.36);

varying vec3 wp;

float wave(vec2 p, float t) {
	return sin(p.x * 3.1 + t * 0.9) * 0.5 + sin(p.y * 2.3 - t * 0.7) * 0.5
		+ sin((p.x + p.y) * 4.7 + t * 1.3) * 0.3;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float w = wave(wp.xz, TIME);
	float w2 = wave(wp.xz * 1.7 + 3.0, TIME * 1.4);
	ALBEDO = mix(deep, shallow, 0.5 + 0.25 * w);
	// Bend the normal a little with the ripples so the low sun glints off them.
	NORMAL_MAP = normalize(vec3(0.5 + 0.08 * w, 0.5 + 0.08 * w2, 1.0));
	ROUGHNESS = 0.32;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
