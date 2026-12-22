// Soft diagonal stripes that glide to the right, with a slow sheen: for building progress.
shader_type canvas_item;
void fragment() {
	float s = fract((FRAGCOORD.x + FRAGCOORD.y - TIME * 30.0) / 18.0);
	float band = smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.5, 0.58, s));
	float sheen = exp(-pow((fract(TIME * 0.35) * 1.6 - 0.3 - UV.x) * 6.0, 2.0));
	float top = 1.0 - UV.y;
	COLOR = vec4(1.0, 0.92, 0.75, band * 0.16 + sheen * 0.22 + top * 0.08);
}
