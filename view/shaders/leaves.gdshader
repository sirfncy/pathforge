// Trees, firs and bushes, trunks included (see view/foliage.gd). COLOR.rgb = colour (sRGB),
// COLOR.a = how much it sways in the wind, UV = where in the picture of leaves, UV2 = how far a
// corner lies from the middle of its tuft. Tufts turn to whoever looks: the camera, or the sun
// that wants their shadow.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap, specular_disabled;

#include "ground.gdshaderinc"

uniform sampler2D leaves : repeat_disable, filter_linear_mipmap;

varying vec3 at;
varying vec3 facing;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 corner = (INV_VIEW_MATRIX[0].xyz * UV2.x + INV_VIEW_MATRIX[1].xyz * UV2.y) * size;
	facing = NORMAL + corner * 3.6 / size;  // round like a little ball
	VERTEX += corner + vec3(0.075, 0.0, 0.05) * wind(VERTEX.xz) * COLOR.a;
	if (IN_SHADOW_PASS) {  // a tuft lies in the shadow of other trees, not of its neighbours
		VERTEX -= INV_VIEW_MATRIX[2].xyz * (length(UV2) + 0.12) * size;
	}
	at = VERTEX;
}

void fragment() {
	vec2 px = UV * vec2(textureSize(leaves, 0));
	vec2 step_x = dFdx(px);
	vec2 step_y = dFdy(px);
	float far = max(0.5 * log2(max(dot(step_x, step_x), dot(step_y, step_y))), 0.0);
	vec4 leaf = texture(leaves, UV);
	ALPHA = leaf.a * (1.0 + 0.25 * far);  // small pictures of leaves are thin: fill them out
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 n = normalize(facing);
	// Deep and cool between the leaves, light and warm on their tips.
	vec3 col = COLOR.rgb * mix(vec3(0.34, 0.42, 0.52), vec3(1.68, 1.64, 1.34), leaf.r);
	float cloud = texture(noise, at.xz * 0.35 - at.y * vec2(0.27, 0.19)).r;
	col *= (0.85 + 0.3 * cloud) * mix(0.55, 1.0, smoothstep(-0.05, 0.4, at.y));
	float gone = mist(at);
	ALBEDO = col * cloud_shade(at.xz) * (1.0 - 0.2 * wet) * (1.0 - gone);
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;  // the same from both sides
	ROUGHNESS = 0.45;  // light wraps this far round: the sun shines through leaves
	EMISSION = ALBEDO * lamplight(at, n) + mist_color() * gone;
}
