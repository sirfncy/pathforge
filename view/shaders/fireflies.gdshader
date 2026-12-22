// Fireflies: soft little lights that wander and blink when it is dark (see view/wildlife.gd).
// The transform of each holds y = (-, a number of its own, size), w = where it lives.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "ground.gdshaderinc"

varying flat float light;

void vertex() {
	float own = MODEL_MATRIX[1].y;
	float t = TIME * 0.35 + own * 50.0;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(sin(t) + 0.4 * sin(t * 2.7), 0.0, cos(t * 0.87) + 0.4 * cos(t * 2.3)) * 0.8;
	at.y = 0.45 + 0.3 * sin(t * 1.9);
	float blink = sin(TIME * (0.7 + 0.5 * own) + own * 70.0);
	light = smoothstep(0.1, 0.8, blink) * smoothstep(0.55, 0.95, dark) * (1.0 - wet);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy, 0.4) * MODEL_MATRIX[1].z * step(0.01, light);
}

void fragment() {
	float x = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = (vec3(0.55, 0.75, 0.16) * x * x * 0.8 + vec3(1.9, 2.1, 0.9) * smoothstep(0.72, 0.9, x)) * light;
}
