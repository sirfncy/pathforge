// Monsters: their painted skin, lit by the lamps they pass, with a soft edge of sky light
// that lifts them off the ground.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "ground.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 col = texture(skin, UV).rgb * 1.3;  // the atlas is dark against the painted land
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = col;
	EMISSION = col * (lamplight(wpos, normalize(wnormal)) + vec3(0.5, 0.62, 0.8) * edge * edge * edge * 0.6 * (1.0 - 0.6 * dark));
	ROUGHNESS = 1.0;
}
