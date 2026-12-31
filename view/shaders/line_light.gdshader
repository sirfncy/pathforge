shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light on the line of the chosen building (view/line_light.gd). UV.x across the belt, UV.y along it.

uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.62);

void fragment() {
	float across = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 3.0);
	float wave = 0.5 + 0.5 * cos((UV.y - TIME * 0.9) * TAU);
	ALBEDO = tint;
	ALPHA = across * (0.26 + 0.24 * wave);
}
