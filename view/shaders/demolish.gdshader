// Overlay for a building about to be demolished: red diagonal stripes sliding across it,
// with a slow pulse, so it reads as "marked" without hiding the model.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = fract((world_pos.x + world_pos.y * 0.7 + world_pos.z) * 3.0 - TIME * 1.5);
	float stripe = smoothstep(0.42, 0.5, s) * (1.0 - smoothstep(0.9, 0.98, s));
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0);
	ALBEDO = vec3(1.0, 0.1, 0.06);
	ALPHA = (0.18 + 0.5 * stripe) * pulse;
}
