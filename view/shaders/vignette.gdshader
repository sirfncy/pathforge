shader_type canvas_item;
// Heavy, slightly warm vignette over the 3D view (under the HUD), for a darker, Diablo-like
// mood: the middle of the screen stays clear, the corners sink into near-black.

uniform float strength = 0.62;
uniform vec3 edge_color : source_color = vec3(0.03, 0.015, 0.01);

void fragment() {
	vec2 p = UV - 0.5;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x * 0.75;  // a wider oval on wide screens
	float d = length(p);
	float v = smoothstep(0.28, 0.85, d) * strength;
	COLOR = vec4(edge_color, v);
}
