// Monster health bar, always facing the camera: a small rounded pill. Red = health left,
// yellow = damage taken in the last moment (it drains away quickly), dark = lost earlier.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

instance uniform float hp = 1.0;    // 0..1
instance uniform float lag = 1.0;   // 0..1, >= hp: the yellow part
instance uniform float rank = 0.0;  // 1 = tough: a steel knob; 2 = boss: a big bar, a gold knob

varying flat vec2 half_size;  // in tiles
varying vec2 p;               // from the middle of the bar, in tiles

void vertex() {
	half_size = rank > 1.5 ? vec2(0.8, 0.07) : (rank > 0.5 ? vec2(0.36, 0.046) : vec2(0.29, 0.038));
	p = VERTEX.xy * (half_size + 0.12);
	VERTEX = vec3(p, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float px = fwidth(p.y);
	float bar = length(vec2(max(abs(p.x) - half_size.x + half_size.y, 0.0), p.y)) - half_size.y;
	float x = (p.x / half_size.x + 1.0) * 0.5;
	float soft = px / half_size.x * 0.5;
	vec3 col = mix(vec3(0.035, 0.03, 0.03), vec3(1.0, 0.72, 0.08), smoothstep(-soft, soft, lag - x));
	col = mix(col, vec3(0.86, 0.035, 0.03), smoothstep(-soft, soft, hp - x));
	col *= 1.0 + 0.45 * p.y / half_size.y;  // light from above: it looks round
	float a = mix(0.6, 0.95, smoothstep(-soft, soft, lag - x));
	float inside = smoothstep(px, 0.0, bar);
	col *= inside;
	a = mix(0.7 * smoothstep(0.022 + px, 0.022 - px, bar), a, inside);  // a thin dark rim
	if (rank > 0.5) {
		vec2 k = p + vec2(half_size.x - half_size.y * 0.3, 0.0);
		float knob = length(k) - half_size.y * 1.75;
		float on = smoothstep(px, -px, knob);
		vec3 metal = rank > 1.5 ? vec3(1.0, 0.62, 0.1) : vec3(0.42, 0.52, 0.66);
		metal *= 0.75 + 0.6 * smoothstep(-0.12, 0.12, k.y + k.x * -0.5);
		metal *= mix(1.0, 0.45, smoothstep(-0.02 - px, -0.02 + px, knob));  // its dark rim
		col = mix(col, metal, on);
		a = mix(a, 1.0, on);
	}
	ALBEDO = col;
	ALPHA = a;
}
