// Building material in natural colours: the model's own texture and colour, desaturated
// (so Kenney's toy reds and blues go away) and then tinted – brown wood, grey stone, slate.
shader_type spatial;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool has_tex = false;
uniform vec4 base : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float saturation = 0.0;

void fragment() {
	vec3 c = base.rgb;
	if (has_tex) {
		c *= texture(tex, UV).rgb;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(l), c, saturation) * tint.rgb * 1.25;
	ROUGHNESS = 0.88;
}
