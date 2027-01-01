// Monster health bar, always facing the camera: a slim pill. Red = health left, pale = damage
// taken in the last moment (it drains away quickly), dark = lost earlier. Tough monsters have
// a rim of bronze round theirs, a boss a big one, and those that come in crowds a short one. It
// fades when nothing has hurt them for a while, so that a crowd is seen and not its bars. While a ward keeps it from harm the red is dimmed,
// and a strip of steel over it shows how much of the ward is left.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

instance uniform float hp = 1.0;    // 0..1
instance uniform float lag = 1.0;   // 0..1, >= hp: the pale part
instance uniform float rank = 0.0;  // -1 = one of a crowd, 1 = tough, 2 = boss
instance uniform float fresh = 1.0; // 1 = hurt just now, 0 = a while ago
instance uniform float ward = 0.0;  // 0..1, 0 = it has none

varying flat vec2 half_size;  // in tiles
varying vec2 p;               // from the middle of the bar, in tiles

void vertex() {
	half_size = rank > 1.5 ? vec2(0.9, 0.07) : (rank > 0.5 ? vec2(0.34, 0.033) : (rank < -0.5 ? vec2(0.19, 0.024) : vec2(0.27, 0.028)));
	p = VERTEX.xy * (half_size + 0.05);
	VERTEX = vec3(p, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float px = fwidth(p.y);
	float bar = length(vec2(max(abs(p.x) - half_size.x + half_size.y, 0.0), p.y)) - half_size.y;
	float x = (p.x / half_size.x + 1.0) * 0.5;
	float soft = px / half_size.x * 0.5;
	vec3 col = mix(vec3(0.02, 0.016, 0.013), vec3(0.72, 0.58, 0.42), smoothstep(-soft, soft, lag - x));
	col = mix(col, vec3(0.42, 0.036, 0.026), smoothstep(-soft, soft, hp - x));
	if (ward > 0.0) {
		col = mix(col * 0.3, vec3(0.66, 0.66, 0.64), smoothstep(-soft, soft, ward - x) * smoothstep(-px, px, half_size.y * 0.55 - abs(p.y)));
	}
	col *= 1.0 + 0.4 * p.y / half_size.y;  // light from above: it looks round
	float a = mix(0.72, 0.95, smoothstep(-soft, soft, lag - x));
	float inside = smoothstep(px * 0.5, -px * 0.5, bar);
	float rim = rank > 1.5 ? 0.026 : 0.014;
	vec3 metal = rank > 0.5 ? (rank > 1.5 ? vec3(0.6, 0.4, 0.18) : vec3(0.3, 0.2, 0.1)) * (1.0 + 0.35 * p.y / half_size.y) : vec3(0.015, 0.012, 0.01);
	ALBEDO = mix(metal, col, inside);
	ALPHA = mix((rank > 0.5 ? 1.0 : 0.7) * smoothstep(px, -px, bar - rim), a, inside) * (rank > 1.5 ? 1.0 : mix(0.5, 1.0, fresh));
}
