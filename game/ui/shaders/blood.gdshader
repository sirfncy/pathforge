// Defeat overlay: the screen floods red from the edges, with blood splatter and a slow
// pulse. `amount` fades it in (0 = invisible, 1 = full).
shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.1; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	c.x *= 1.6;
	float edge = smoothstep(0.25, 0.85, length(c));
	// Splatter: blotchy noise that is strongest near the edges and creeps inward as amount grows.
	float splat = smoothstep(0.55, 0.75, fbm(uv * 7.0) + edge * 0.6 - (1.0 - amount) * 0.6);
	// Drips from the top edge.
	float drip = smoothstep(0.62, 0.66, fbm(vec2(uv.x * 22.0, 0.0))) * (1.0 - smoothstep(0.0, max(0.35 * amount, 0.001), uv.y));
	float pulse = 0.85 + 0.15 * sin(TIME * 2.2);
	float tint = 0.32 * amount;                      // overall red wash
	float a = clamp(tint + edge * 0.7 * amount * pulse + (splat + drip) * 0.85 * amount, 0.0, 0.95);
	vec3 blood = mix(vec3(0.45, 0.0, 0.02), vec3(0.18, 0.0, 0.0), splat);
	COLOR = vec4(blood, a);
}
