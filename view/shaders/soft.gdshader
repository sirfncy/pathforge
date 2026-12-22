// Everything baked by view/mesh_bake.gd: buildings, trees, rocks and grass share this one
// material. COLOR.rgb = colour (sRGB), COLOR.a = how clearly single stones show,
// UV = roughness and metal, UV2.x = sway in the wind (-1: stones laid in a circle), UV2.y = glow.
shader_type spatial;
render_mode cull_disabled;

#include "ground.gdshaderinc"

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
	if (UV2.x > 0.0) {  // leaves and grass lean with slow gusts that travel over the map
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (vec3(0.075, 0.0, 0.05) * wind(wpos.xz) * UV2.x);
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	// Uneven like hand-painted: no surface is one flat colour. (Height counts against the ground
	// plane: that way nothing is smeared out on the slopes that face the camera.)
	float cloud = texture(noise, wpos.xz * 0.35 - wpos.y * vec2(0.27, 0.19)).r;
	float leafy = step(0.02, UV2.x);
	float fine = texture(noise, wpos.xz * 1.9 - wpos.y * vec2(1.3, 1.1)).r;
	col *= 1.0 + (cloud - 0.5) * 0.3 + (fine - 0.5) * mix(0.16, 0.75, leafy);
	if (COLOR.a > 0.02) {  // courses of rounded stones, every stone its own shade
		vec3 n = abs(normalize(wnormal));
		float u = (n.x > n.z ? wpos.z : wpos.x) * 3.5;
		if (UV2.x < -0.5) {
			vec2 d = fract(wpos.xz) - 0.5;  // towers stand in the middle of their tile
			u = atan(d.y, d.x) * 1.90986;   // twelve stones round
		}
		float v = wpos.y * 6.5;
		float row = floor(v);
		u += 0.5 * mod(row, 2.0);
		vec2 f = vec2(fract(u), v - row) - 0.5;
		float h = fract(sin(dot(vec2(mod(floor(u), 12.0) + floor(wpos.x + 0.001) * 3.0, row), vec2(12.9898, 78.233))) * 43758.5453);
		float mortar = smoothstep(0.03, 0.17, length(max(abs(f) - vec2(0.38, 0.32), 0.0)));
		float show = COLOR.a * (1.0 - smoothstep(0.55, 0.8, n.y)) * (1.0 - smoothstep(0.12, 0.4, fwidth(v)));
		col *= 1.0 + show * ((h - 0.5) * 0.34 + f.y * 0.16 - mortar * 0.38);
	}
	col *= mix(mix(0.6, 0.85, leafy), 1.0, smoothstep(-0.05, 0.4, wpos.y));  // darker where it meets the ground
	ALBEDO = col * cloud_shade(wpos.xz);
	ROUGHNESS = UV.x;
	METALLIC = UV.y;
	EMISSION = COLOR.rgb * UV2.y;
}
