shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Slow Tower pulse: a bright frost wave front sweeping out over the ground, with a softer
// trailing glow, six-fold ice-crystal spokes and fine ripples behind it.

instance uniform float progress = 0.0;  // 0 -> 1 over the pulse's life
uniform vec3 tint : source_color = vec3(0.45, 0.9, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float front = progress;
	float fade = 1.0 - smoothstep(0.55, 1.0, progress);
	// The wave front and a softer band trailing behind it.
	float ring = exp(-pow((r - front) * 38.0, 2.0));
	float trail = smoothstep(front - 0.35, front, r) * step(r, front) * 0.35;
	// Ice-crystal spokes and fine ripples inside the wave.
	float spokes = pow(abs(cos(a * 3.0)), 18.0) * step(r, front) * (1.0 - r / max(front, 0.001)) * 0.8;
	float ripple = (0.5 + 0.5 * sin(r * 60.0 - progress * 30.0)) * step(r, front) * 0.12;
	float inner = exp(-pow((r - front * 0.6) * 30.0, 2.0)) * 0.35;
	float v = (ring * 1.6 + trail + spokes + ripple + inner) * fade * step(r, 1.0);
	ALBEDO = tint * v + vec3(ring * 0.6 * fade);
}
