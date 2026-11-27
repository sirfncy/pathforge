// A splash of dark blood on the ground: an irregular blob with a few droplets around it.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.7) * 43758.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p);
	// Wobbly edge: radius varies with angle.
	float edge = 0.55 + 0.12 * sin(a * 5.0 + seed) + 0.08 * sin(a * 9.0 + seed * 2.3);
	float blob = 1.0 - smoothstep(edge - 0.06, edge, r);
	// Droplets.
	float drops = 0.0;
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		vec2 c = vec2(cos(fi * 2.1 + seed), sin(fi * 2.1 + seed)) * (0.7 + 0.2 * hash(vec2(fi, 1.0)));
		drops = max(drops, 1.0 - smoothstep(0.05, 0.09, length(p - c)));
	}
	float alpha = max(blob, drops);
	if (alpha < 0.01) discard;
	ALBEDO = vec3(0.22, 0.015, 0.01) * (0.8 + 0.3 * (1.0 - r));
	ALPHA = alpha * 0.85;
}
