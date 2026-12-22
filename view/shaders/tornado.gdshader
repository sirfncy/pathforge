shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The Storm Tower's tornado: strokes of air and dust that wind up round a swaying funnel. It has
// two walls (UV2.x: 0 = the dark inner one, 1 = the outer one).

global uniform float dark;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float own = 0.0;

varying float facing;

void vertex() {
	float h = UV.y;
	VERTEX.xz += vec2(sin(TIME * 7.0 + h * 3.6 + own), cos(TIME * 6.1 + h * 3.1 + own)) * 0.13 * h;
	VERTEX.xz *= 1.0 + 0.08 * sin(TIME * 17.0 + h * 11.0 + own);
	facing = abs(normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).z);
}

void fragment() {
	float h = UV.y;
	float broad = textureLod(noise, vec2(UV.x + h * 0.3 - TIME * 1.5, h * 1.9 - UV.x - TIME * 0.5 + own), 0.0).r;
	float fine = textureLod(noise, vec2(UV.x * 2.0 + h * 0.4 - TIME * 2.6, h * 4.2 - UV.x * 2.0 - TIME * 0.9 + own), 0.0).r;
	float stroke = smoothstep(0.34, 0.66, broad * 0.62 + fine * 0.38);
	float air = mix(0.25, 1.0, stroke) * smoothstep(1.0, 0.75, h + 0.2 * (0.5 - broad)) * smoothstep(0.0, 0.05, h);
	air *= mix(0.55, 0.45 + 0.55 * facing, UV2.x);
	vec3 col = mix(vec3(0.17, 0.12, 0.08), vec3(0.25, 0.25, 0.3), smoothstep(0.0, 0.6, h));
	col *= mix(0.55, 0.7 + 1.1 * stroke, UV2.x) * (1.0 - 0.6 * dark);
	ALBEDO = col * air;
	ALPHA = air * 0.92;
}
