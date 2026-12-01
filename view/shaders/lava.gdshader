// Flowing lava: bright molten streaks under a darker crust, sliding along the surface's
// UV.y (along a stream or channel), glowing so it reads in shadow too.
shader_type spatial;
render_mode cull_disabled;

uniform float flow_speed = 0.6;
// Streams (quads, UV.y running top to bottom) get ragged, wobbling edges; pools stay solid.
uniform bool stream = false;
uniform vec3 hot : source_color = vec3(1.0, 0.55, 0.12);
uniform vec3 crust : source_color = vec3(0.35, 0.08, 0.02);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * vec2(3.0, 6.0) - vec2(0.0, TIME * flow_speed * 6.0);
	float n = noise(p) * 0.65 + noise(p * 2.3 + 7.0) * 0.35;
	float heat = smoothstep(0.3, 0.8, n);
	vec3 col = mix(crust, hot, heat);
	if (stream) {
		float wob = noise(vec2(UV.y * 8.0 - TIME * flow_speed * 8.0, 3.0)) - 0.5;
		float edge = abs(UV.x - 0.5 + wob * 0.18) * 2.0;
		ALPHA = 1.0 - smoothstep(0.55, 0.8, edge);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		col = mix(col, hot * 1.1, 1.0 - smoothstep(0.0, 0.4, edge));  // a bright core
	}
	ALBEDO = col;
	EMISSION = hot * (0.6 + 2.6 * heat);
	ROUGHNESS = 0.6;
}
