// Building material in natural colours: the model's own texture and colour, desaturated
// (so Kenney's toy reds and blues go away) and then tinted – brown wood, grey stone, slate.
shader_type spatial;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool has_tex = false;
uniform vec4 base : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float saturation = 0.0;
uniform float variation = 0.0;  // 0 = even colour; >0 = each brick/block a little different

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = base.rgb;
	if (has_tex) {
		c *= texture(tex, UV).rgb;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(l), c, saturation) * tint.rgb * 1.25;
	if (variation > 0.0) {
		// Blocks of roughly brick size (wider than tall) get their own shade and warmth.
		vec3 cell = floor(vec3(world_pos.x * 3.0, world_pos.y * 6.0, world_pos.z * 3.0));
		float h = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		float h2 = fract(h * 7.31);
		vec3 shade = mix(vec3(0.82, 0.84, 0.86), vec3(1.16, 1.02, 0.9), h);  // cool grey-brown .. warm red-brown
		col *= mix(vec3(1.0), shade * (0.9 + 0.2 * h2), variation);
	}
	ALBEDO = col;
	ROUGHNESS = 0.88;
}
