// A belt that the monsters' path runs over: trodden full of sand, its planks bare here and there.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "ground.gdshaderinc"

varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float mid = texture(noise, p * 0.13 + 0.21).r;
	float fine = texture(noise, p * 0.57 + 0.71).r;
	vec4 near = close_up(p, mid);
	float joint = smoothstep(0.4, 0.5, abs(fract(UV.y * 5.0) - 0.5));  // UV.y runs along the belt
	vec3 plank = vec3(0.225, 0.14, 0.085) * (0.7 + 0.6 * near.g) * (1.0 - 0.7 * joint);
	vec3 sand = path_sand(near, mid, fine, 0.9) * (1.0 - 0.2 * joint);
	float bare = smoothstep(0.46, 0.6, fine + (near.g - 0.5) * 0.4 - 0.16 * joint);
	vec3 col = soaked(mix(sand, plank, bare * 0.9)) * cloud_shade(p);
	ALBEDO = col;
	EMISSION = col * lamplight(vec3(p.x, 0.0, p.y), vec3(0.0, 1.0, 0.0));
	ROUGHNESS = 1.0;
}
