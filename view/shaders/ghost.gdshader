// Laid over a building that is only being placed: pale as a drawing, brightest along its edges.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform vec3 color : source_color = vec3(0.8, 0.88, 0.95);
uniform float cover = 0.16;

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color;
	ALPHA = cover + 0.5 * rim * rim * rim;
}
