// Moving belt surface: dark rubber with chevron stripes that scroll in the direction of travel.
// UV.x runs across the belt, UV.y along it (0 at the entry, 1 at the exit), so the same
// shader works on straight pieces and curves.
shader_type spatial;
render_mode cull_disabled;

uniform float speed = 2.0;          // belt cells per second (matches SimBelt.SPEED)
uniform float stripes = 3.0;        // chevrons per cell
uniform vec3 rubber : source_color = vec3(0.07, 0.07, 0.075);
uniform vec3 stripe : source_color = vec3(0.32, 0.3, 0.26);

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;           // 0 in the middle, 1 at the edges
	float v = UV.y * stripes - TIME * speed * stripes;
	float chev = fract(v + across * 0.35);           // chevron: middle leads, edges trail
	float band = smoothstep(0.0, 0.08, chev) * (1.0 - smoothstep(0.32, 0.4, chev));
	float edge = smoothstep(0.82, 0.92, across);      // darker worn edges
	vec3 col = mix(rubber, stripe, band * (1.0 - edge));
	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
