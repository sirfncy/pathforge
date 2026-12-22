shader_type canvas_item;
// A portrait in a round metal frame, in one tone like an engraving. The frame is also a clock:
// it lights up clockwise from the top while the wave is on its way.

uniform vec4 ring : source_color = vec4(0.62, 0.46, 0.26, 1.0);
uniform vec4 backdrop : source_color = vec4(0.2, 0.17, 0.145, 1.0);
uniform vec4 lit : source_color = vec4(0.93, 0.9, 0.85, 1.0);
uniform vec4 tone : source_color = vec4(0.93, 0.89, 0.83, 1.0);
uniform float width = 0.1;    // of the radius
uniform float clock = 0.0;    // 0…1

varying float opacity;

void vertex() {
	opacity = COLOR.a;  // in fragment(), COLOR already holds the picture
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float soft = fwidth(r);
	float inner = 1.0 - width;
	// The picture on its backdrop, darker towards the frame so it looks set into it.
	vec4 pic = texture(TEXTURE, 0.5 + p * 0.44 / inner);
	vec3 c = backdrop.rgb * (1.25 - 0.5 * p.y - 0.65 * r * r);
	float grey = dot(pic.rgb, vec3(0.4, 0.45, 0.15));
	grey = pow(grey, 0.72);  // most monsters are dark …
	grey = mix(grey, smoothstep(0.08, 0.9, grey), 0.7) * 0.92;  // … and more contrast: it has only one tone
	c = mix(c, tone.rgb * grey, pic.a);
	c *= mix(1.0, 0.45, smoothstep(inner - 0.3, inner, r) * (0.55 - 0.45 * p.y));
	// The frame: light from above, a dark line inside it.
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float on = step(turn, clock) * step(0.001, clock);
	vec3 metal = mix(ring.rgb * (0.95 - 0.35 * p.y), lit.rgb, on);
	c = mix(c, vec3(0.03, 0.02, 0.015), smoothstep(inner - soft * 2.5, inner - soft, r));
	c = mix(c, metal, smoothstep(inner - soft, inner, r));
	COLOR = vec4(c, (1.0 - smoothstep(1.0 - soft * 1.5, 1.0, r)) * opacity);
}
