// Monster health bar, always facing the camera. Red = health left, yellow = damage taken
// in the last moment (it drains away quickly), dark = lost earlier. Health is red.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

instance uniform float hp = 1.0;   // 0..1
instance uniform float lag = 1.0;  // 0..1, >= hp: the yellow part

void vertex() {
	// Billboard: keep the bar's position, face the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float x = UV.x;
	vec3 col = vec3(0.05);
	if (x < hp) {
		col = vec3(0.92, 0.12, 0.1);
	} else if (x < lag) {
		col = vec3(1.0, 0.85, 0.2);
	}
	// Thin dark border.
	float edge = step(0.04, UV.y) * step(UV.y, 0.96) * step(0.008, x) * step(x, 0.992);
	ALBEDO = mix(vec3(0.0), col, edge);
	ALPHA = 0.9;
}
