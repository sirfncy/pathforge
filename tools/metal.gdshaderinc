// What the forged things have in common: the logo (logo.gdshader) and the interface's symbols
// (glyphs.gdshader). Lengths are in the drawing's own units, y points down. Needs, before it is
// included: uniform vec4 edges[...], the outlines, each edge from xy to zw.

const vec3 FROM_ABOVE = vec3(-0.42, -0.72, 0.55);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 19.0) * 0.17;
}

// Dents of the hammer: shallow bowls that meet in soft edges.
float dents(vec2 p) {
	vec2 i = floor(p);
	float best = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			vec2 q = c + 0.5 + 0.7 * (vec2(hash(c), hash(c + 31.0)) - 0.5) - p;
			best = min(best, dot(q, q));
		}
	}
	return best;
}

// How deep inside the outlines from one edge up to another, negative outside; near = the closest
// point on them.
float depth_at(vec2 p, int first, int end, out vec2 near) {
	float best = 1e9;
	bool inside = false;
	near = p;
	for (int i = first; i < end; i++) {
		vec2 a = edges[i].xy;
		vec2 b = edges[i].zw;
		vec2 ab = b - a;
		vec2 q = a + ab * clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		float d = distance(p, q);
		if (d < best) {
			best = d;
			near = q;
		}
		if ((a.y > p.y) != (b.y > p.y) && p.x < ab.x * (p.y - a.y) / ab.y + a.x) {
			inside = !inside;
		}
	}
	return inside ? best : -best;
}
