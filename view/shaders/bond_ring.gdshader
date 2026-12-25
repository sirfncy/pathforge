shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// The ring of light round a Twinstone at the end of a bond (view/bonds.gd). Where goods come out, or
// may do so, waves run out from it.

instance uniform float light = 1.0;
instance uniform float calls = 0.0;
instance uniform vec3 tint : source_color = vec3(0.95, 0.4, 0.9);

void fragment() {
	float r = length(UV * 2.0 - 1.0) * 1.3;  // tiles from the middle
	float edge = fwidth(r);
	float ring = smoothstep(0.028 + edge, 0.02, abs(r - 0.7));
	float halo = smoothstep(0.2, 0.0, abs(r - 0.7)) * 0.3;
	float age = fract(TIME * 0.75);
	float wave = smoothstep(0.03 + edge, 0.0, abs(r - mix(0.7, 1.22, 1.0 - (1.0 - age) * (1.0 - age)))) * (1.0 - age) * calls;
	float shape = max(ring, halo) + wave * 0.8;
	ALBEDO = tint * shape * light;
	ALPHA = clamp(ring * 0.75 + halo + wave * 0.4, 0.0, 1.0) * light;
}
