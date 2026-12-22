// Forges the logo (see logo.gd): walls and letters of hewn steel, and inside the maze a road of
// molten metal that ends in the core. Lengths are in the drawing's own units, y points down.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform vec4 edges[256];      // the outlines of all the steel: each from xy to zw
uniform int edge_count = 0;
uniform vec4 road[32];        // the points of the road, and in z how far along it they are (0..1)
uniform int road_count = 0;   // 0 = there is no maze in the picture
uniform vec2 core = vec2(100.0);
uniform float core_size = 21.0;
uniform float maze_size = 84.0;
uniform vec2 origin;          // the part of the drawing that the picture shows
uniform vec2 extent;
uniform float ridge = 8.5;    // so far in from its edges the steel is hewn off
uniform float ground = 0.92;  // how solid the floor of the maze is
uniform float shadow = 0.6;

#include "res://tools/metal.gdshaderinc"

float hexagon(vec2 p, float r) {  // distance to its edge, negative inside; a corner points up
	p = abs(p);
	return max(p.x, dot(p, vec2(0.5, 0.8660254))) - r * 0.8660254;
}

float steel_at(vec2 p, out vec2 near) {
	return depth_at(p, 0, edge_count, near);
}

float road_at(vec2 p, out vec2 near, out float along) {
	float best = 1e9;
	near = core;
	along = 1.0;
	for (int i = 0; i < road_count - 1; i++) {
		vec2 ab = road[i + 1].xy - road[i].xy;
		float x = clamp(dot(p - road[i].xy, ab) / dot(ab, ab), 0.0, 1.0);
		vec2 q = road[i].xy + ab * x;
		float d = distance(p, q);
		if (d < best) {
			best = d;
			near = q;
			along = mix(road[i].z, road[i + 1].z, x);
		}
	}
	return best;
}

vec3 heat(float h) {  // glowing metal: dark red, orange, yellow, nearly white
	h = max(h, 0.0);
	return vec3(1.5 * smoothstep(0.0, 0.75, h), 0.95 * pow(h, 2.4), 0.42 * pow(h, 5.5)) * (0.4 + h);
}

vec3 ember(vec3 n, vec2 p, vec2 from, float power, float reach) {
	vec3 way = vec3(from - p, 3.5);
	float far = length(way);
	return vec3(1.0, 0.36, 0.09) * power * max(dot(n, way / far), 0.0) / (1.0 + far * far / (reach * reach));
}

float ridge_at(vec2 p, vec2 near, float d) {  // how far it is to where two hewn sides meet
	float other = 1e9;
	for (int i = 0; i < edge_count; i++) {
		vec2 a = edges[i].xy;
		vec2 ab = edges[i].zw - a;
		vec2 q = a + ab * clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		if (distance(q, near) > 0.9 * d) {
			other = min(other, distance(p, q));
		}
	}
	return other - d;
}

vec2 slant(vec2 p) {  // how the dents of the hammer tilt the surface
	const vec2 X = vec2(0.35, 0.0);
	const vec2 Y = vec2(0.0, 0.35);
	return vec2(dents((p + X) / 9.0) - dents((p - X) / 9.0), dents((p + Y) / 9.0) - dents((p - Y) / 9.0)) * 0.9
		+ vec2(clouds((p + X) * 0.5) - clouds((p - X) * 0.5), clouds((p + Y) * 0.5) - clouds((p - Y) * 0.5)) * 0.25;
}

void fragment() {
	vec2 p = origin + UV * extent;
	float unit = fwidth(p.x);
	bool maze = road_count > 0;
	vec2 near;
	float d = steel_at(p, near);
	vec2 road_near;
	float along;
	float r = road_at(p, road_near, along);
	float hex = hexagon(p - core, maze_size);
	float hot = hexagon(p - core, core_size);

	// The steel: two hewn sides that meet in a ridge, worked with a hammer and ground along the edge.
	vec2 uphill = d > 0.001 ? (p - near) / d : vec2(0.0);
	float slope = 0.82 * (1.0 - smoothstep(ridge - 0.9, ridge, d));
	float across = d * 2.6 + 17.0 * dot(uphill, vec2(1.7, 2.9));
	float down = dot(p, vec2(-uphill.y, uphill.x));
	float ground_marks = noise(vec2(down * 0.05, across)) * 0.55 + noise(vec2(down * 0.13 + 9.0, across * 2.7)) * 0.45;
	vec3 n = normalize(vec3(-uphill * (slope + 0.22 * (ground_marks - 0.5)) - slant(p), 1.0));
	vec3 mirror = 2.0 * n.z * n - vec3(0.0, 0.0, 1.0);
	float up = -mirror.y * 0.88 - mirror.x * 0.4;
	vec3 around = mix(vec3(0.018, 0.018, 0.023), vec3(0.5, 0.57, 0.67), smoothstep(-0.3, 1.0, up));
	around += vec3(0.86, 0.92, 1.0) * exp(-pow((up - 0.8) * 4.0, 2.0)) * 0.42;
	around += vec3(0.2, 0.085, 0.035) * smoothstep(-0.35, -1.0, up);  // the glow of the fire from below
	float worn = 0.8 + 0.4 * clouds(p * 0.13 + 3.0);
	vec3 metal = vec3(0.17, 0.18, 0.2) * (0.13 + 1.05 * max(dot(n, FROM_ABOVE), 0.0)) + around * 0.8;
	metal *= worn * (0.86 + 0.28 * ground_marks) * mix(1.12, 0.84, smoothstep(10.0, 190.0, p.y));
	metal += vec3(1.0, 0.98, 0.94) * pow(max(dot(n, normalize(FROM_ABOVE + vec3(0.0, 0.0, 1.0))), 0.0), 40.0) * 0.25;
	metal += vec3(0.5, 0.54, 0.6) * exp(-ridge_at(p, near, d) / 0.45) * smoothstep(1.0, 3.0, d) * (0.25 + 0.75 * clouds(p * 0.4));
	metal *= mix(0.35, 1.0, smoothstep(0.0, 1.3, d));  // soot along the edges
	if (maze) {
		vec2 rim = core + normalize(p - core + vec2(1e-4)) * min(length(p - core), core_size * 0.8);
		metal += ember(n, p, rim, 1.5, 16.0) + ember(n, p, road_near, 0.55 * along + 0.12, 7.0);
		metal += ember(n, p, core, 0.16, 130.0) * vec3(1.0, 1.25, 1.4);  // and a little on the name
	}

	// The floor of the maze, lit by the road and the core.
	vec3 under = vec3(0.011, 0.0095, 0.009) * (0.6 + 0.8 * clouds(p * 0.35));
	under += vec3(1.0, 0.3, 0.05) * (0.75 + 0.5 * clouds(p * 0.6 + 11.0)) * (0.34 * exp(-r / 3.4) * (0.25 + along)
		+ 0.5 * exp(-max(hot, 0.0) / 6.5) + 0.05 * exp(-max(hot, 0.0) / 24.0));
	under *= 1.0 - 0.75 * exp(min(d, 0.0) / 2.2);  // dark at the foot of the walls

	// The road, with a skin on it where it has cooled, and the core: an ingot, hottest in the middle.
	float wide = 3.1 + 0.7 * (clouds(p * 0.22 + 40.0) - 0.5) + 0.4 * along;
	float skin = smoothstep(0.45, 0.75, clouds(p * 0.25 + 5.0)) * 0.3 * (1.0 - smoothstep(0.0, 0.75, along));
	vec3 molten = heat(mix(0.5, 0.95, smoothstep(0.0, 0.8, along)) * smoothstep(-0.03, 0.07, along) - 0.3 * pow(r / wide, 2.5) - skin);
	float on_road = maze ? smoothstep(unit, -unit, r - wide) : 0.0;
	vec2 c = p - core;
	float facet = 0.5 + 0.5 * cos(floor(atan(c.x, -c.y) / 1.0471976) * 2.2 + 0.4);
	float top = smoothstep(unit, -unit, hexagon(c, core_size * 0.5));
	vec3 ingot = heat(mix(0.6 + 0.12 * facet, 0.93, top) + 0.08 * (clouds(p * 0.3) - 0.5));
	float on_core = maze ? smoothstep(unit * 0.5, -unit * 0.5, hot) : 0.0;
	under = mix(mix(under, molten, on_road), ingot, on_core);

	// Together, and round it all a dark line and a shadow.
	float in_steel = smoothstep(-unit * 0.5, unit * 0.5, d);
	float in_maze = maze ? smoothstep(unit * 0.5, -unit * 0.5, hex) : 0.0;
	float solid = max(in_steel, max(in_maze * max(ground, max(on_core, on_road)), on_road));
	vec2 unused;
	float away = max(-steel_at(p - vec2(0.0, 2.6), unused), 0.0);
	float haze = shadow * (0.55 * exp(-away / 4.5) + 0.45 * exp(-away / 1.6));
	haze = max(haze, 0.9 * smoothstep(-1.7, -1.1, d));
	float alpha = solid + haze * (1.0 - solid);
	vec3 col = mix(vec3(0.0), mix(under, metal, in_steel), solid / max(alpha, 0.0001));
	COLOR = vec4(pow(1.0 - exp(-col * 1.35), vec3(1.0 / 2.2)), alpha);
}
