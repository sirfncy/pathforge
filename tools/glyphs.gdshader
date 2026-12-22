// Forges a symbol of the interface (see glyphs.gd): pieces of steel and bronze, hewn off along
// their edges, each laid over the ones before it with a gap round it.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform vec4 edges[1024];  // the outlines of all the pieces: each edge from xy to zw
uniform vec4 pieces[8];    // for each piece its first edge, its end, its metal (0 steel, 1 bronze, 2 red) and the gap round it
uniform float ridges[8];   // so far in from its edges a piece is hewn off
uniform int piece_count = 0;
uniform vec2 origin;       // the part of the drawing that the picture shows
uniform vec2 extent;

#include "res://tools/metal.gdshaderinc"

const vec3 STEEL = vec3(0.86, 0.87, 0.88);
const vec3 BRONZE = vec3(0.74, 0.43, 0.165);
const vec3 RED = vec3(0.74, 0.06, 0.04);

vec3 forged(vec2 p, vec2 near, float d, float ridge, float metal) {
	float bronze = min(metal, 1.0);
	vec2 uphill = d > 0.001 ? (p - near) / d : vec2(0.0);
	float slope = 0.72 * (1.0 - smoothstep(ridge - 1.4, ridge, d));
	const vec2 X = vec2(0.5, 0.0);
	const vec2 Y = vec2(0.0, 0.5);
	vec2 hammered = vec2(dents((p + X) / 13.0) - dents((p - X) / 13.0), dents((p + Y) / 13.0) - dents((p - Y) / 13.0));
	vec3 n = normalize(vec3(-uphill * slope - hammered * 0.42, 1.0));
	float light = 0.2 + 0.86 * max(dot(n, normalize(FROM_ABOVE)), 0.0);
	vec3 col = mix(mix(STEEL, BRONZE, bronze), RED, max(metal - 1.0, 0.0)) * light;
	col *= mix(1.1, 0.86, p.y / 100.0) * (0.9 + 0.2 * clouds(p * 0.12 + 3.0));
	col += vec3(1.0, 0.97, 0.92) * pow(max(dot(n, normalize(FROM_ABOVE + vec3(0.0, 0.0, 1.0))), 0.0), 30.0) * mix(0.16, 0.1, bronze);
	return col * mix(0.6, 1.0, smoothstep(0.0, 1.6, d));
}

void fragment() {
	vec2 p = origin + UV * extent;
	float unit = fwidth(p.x);
	vec4 sum = vec4(0.0);
	float all = -1e9;     // how deep inside any of the pieces, and the same a little further up:
	float above = -1e9;   // the light comes from there, and the shadow falls down
	for (int i = 0; i < piece_count; i++) {
		int first = int(pieces[i].x);
		int end = int(pieces[i].y);
		vec2 near;
		float d = depth_at(p, first, end, near);
		vec2 unused;
		sum *= 1.0 - smoothstep(-pieces[i].w - unit * 0.5, -pieces[i].w + unit * 0.5, d);
		float cover = smoothstep(-unit * 0.5, unit * 0.5, d);
		sum = mix(sum, vec4(forged(p, near, max(d, 0.0), ridges[i], pieces[i].z), 1.0), cover);
		all = max(all, d);
		above = max(above, depth_at(p - vec2(0.0, 2.8), first, end, unused));
	}
	float haze = 0.62 * exp(min(above, 0.0) / 2.6);
	haze = max(haze, 0.85 * smoothstep(-1.9, -1.2, all));
	float alpha = sum.a + haze * (1.0 - sum.a);
	COLOR = vec4(pow(clamp(sum.rgb / max(alpha, 0.0001), 0.0, 1.0), vec3(1.0 / 2.2)), alpha);
}
