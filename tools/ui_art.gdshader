// Paints one plate of the interface: dark oak or iron in a cast bronze rim, lit from above
// (see ui_art.gd, which bakes them all into assets/ui/plates.png). Lengths are in interface units.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform vec2 size = vec2(100.0);   // the plate itself
uniform float pad = 8.0;           // room round it for its shadow
uniform float radius = 8.0;
uniform float rim = 0.0;           // width of the bronze rim, 0 = none
uniform float bright = 1.0;        // how much the rim shines
uniform float raised = 1.0;        // 1 = stands up, 0 = flat, -1 = pressed in
uniform vec3 face = vec3(0.1);
uniform float cover = 1.0;         // how solid the face is
uniform float shade = 0.3;         // lighter above than below
uniform float oak = 0.0;           // planks and grain
uniform float iron = 0.0;          // hammered mottling
uniform vec2 period = vec2(100.0); // the grain repeats after this away, so the plate can be tiled
uniform float corner = 0.0;        // size of the corner fittings, 0 = none
uniform float line = 0.0;          // a fine second line this away inside the edge, 0 = none
uniform float spot = 0.0;          // light behind a picture
uniform float shadow = 0.5;

const vec3 BRONZE = vec3(0.56, 0.415, 0.24);
const vec3 FROM_ABOVE = vec3(-0.33, -0.76, 0.56);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Soft noise that repeats after `cells` cells.
float clouds(vec2 p, vec2 cells) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(mod(i, cells)), hash(mod(i + vec2(1.0, 0.0), cells)), f.x),
		mix(hash(mod(i + vec2(0.0, 1.0), cells)), hash(mod(i + 1.0, cells)), f.x), f.y);
}

float plate(vec2 p) {  // distance to the edge, negative inside
	vec2 q = abs(p - size * 0.5) - size * 0.5 + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

float fitting(vec2 p) {  // the bronze corners of a chest: a square with a round bite taken out
	vec2 q = min(p, size - p);
	return max(max(max(q.x, q.y) - corner, corner - 8.5 - length(q - corner)), plate(p) + 0.4);
}

float dome(vec2 p, vec2 at, float r) {
	vec2 q = min(p, size - p) - at;
	return sqrt(max(r * r - dot(q, q), 0.0));
}

float height(vec2 p) {
	float d = -plate(p);
	float x = (d - 1.0 - rim * 0.5) / max(rim * 0.5, 0.01);
	float h = sqrt(max(1.0 - x * x, 0.0)) * rim * 0.42;
	if (corner > 0.0) {
		h = max(h, smoothstep(0.0, 1.5, -fitting(p)) * 1.7);
		h += dome(p, vec2(7.6), 2.7) * 0.9 + dome(p, vec2(corner - 4.6, 5.0), 1.7) + dome(p, vec2(5.0, corner - 4.6), 1.7);
	}
	return h;
}

vec3 lit(vec3 col, vec2 p, float gloss) {
	const float NEAR = 0.3;
	vec3 n = normalize(vec3(height(p - vec2(NEAR, 0.0)) - height(p + vec2(NEAR, 0.0)),
		height(p - vec2(0.0, NEAR)) - height(p + vec2(0.0, NEAR)), 2.0 * NEAR));
	float spec = pow(max(dot(n, normalize(FROM_ABOVE + vec3(0.0, 0.0, 1.0))), 0.0), 22.0);
	return col * (0.26 + 1.05 * max(dot(n, FROM_ABOVE), 0.0)) + vec3(1.0, 0.84, 0.58) * spec * gloss;
}

void fragment() {
	vec2 p = UV * (size + 2.0 * pad) - pad;
	float unit = fwidth(p.x);
	float d = -plate(p);
	float y = clamp(p.y / size.y, 0.0, 1.0);

	// The face: grain, light from above, and shade where it meets the rim.
	vec3 col = face * (1.0 + shade * (1.0 - 2.0 * smoothstep(0.0, 1.0, y)));
	if (oak > 0.0) {
		float plank = period.y / 3.0;
		float row = floor(p.y / plank);
		float in_row = fract(p.y / plank) * plank;
		vec2 q = p + vec2(37.0 * row, 0.0);
		q.y += (clouds(vec2(q.x * 4.0 / period.x, row * 3.0), vec2(4.0, 9.0)) - 0.5) * 2.4;
		float grain = clouds(vec2(q.x * 6.0, q.y * 90.0) / period, vec2(6.0, 90.0)) * 0.55
			+ clouds(vec2(q.x * 14.0, q.y * 200.0) / period, vec2(14.0, 200.0)) * 0.3
			+ clouds(vec2(q.x * 3.0, q.y * 12.0) / period, vec2(3.0, 12.0)) * 0.35;
		col *= 1.0 + oak * ((grain - 0.6) * 0.85 + (hash(vec2(mod(row, 3.0), 4.0)) - 0.5) * 0.2);
		col *= 1.0 - oak * 0.8 * (1.0 - smoothstep(0.0, 0.9, in_row));
		col += oak * 0.018 * smoothstep(0.7, 1.1, in_row) * (1.0 - smoothstep(1.2, 2.2, in_row));
	}
	if (iron > 0.0) {
		float mottle = clouds(p / 7.0, vec2(999.0)) * 0.6 + clouds(p / 2.6 + 40.0, vec2(999.0)) * 0.4;
		col *= 1.0 + iron * (mottle - 0.5);
	}
	vec2 from = (p / size - vec2(0.5, 0.46)) * vec2(1.0, 1.15);
	col += spot * vec3(1.0, 0.93, 0.82) * exp(-dot(from, from) * 9.0);
	float in_face = d - rim - (rim > 0.0 ? 1.4 : 0.6);
	if (raised > 0.0) {
		float above = -plate(p - vec2(0.0, 1.2)) - rim - 1.4;
		col += raised * 0.1 * (1.0 - smoothstep(0.0, 1.3, above)) * (1.0 - smoothstep(0.15, 0.6, y));
		col *= 1.0 - 0.35 * raised * (1.0 - smoothstep(0.0, 2.6, -plate(p + vec2(0.0, 1.6)) - rim - 1.0)) * y;
	}
	float under = raised < 0.0 ? 5.0 : 2.5;  // the rim's shadow falls in over the face
	float dark = 1.0 - smoothstep(-1.0, under * 2.2, -plate(p - vec2(0.0, under * 0.6)) - rim);
	col *= 1.0 - dark * (raised < 0.0 ? 0.62 : 0.3) * (oak > 0.0 ? 1.3 : 1.0);
	float solid = mix(cover, 1.0, raised < 0.0 ? dark * 0.4 : 0.0);

	// A fine second line inside the edge, and the metal: rim, corners, rivets.
	if (line > 0.0) {
		float fine = 1.0 - smoothstep(0.35, 0.35 + unit, abs(d - line));
		col = mix(col, BRONZE * mix(0.95, 0.5, y), fine * 0.6);
		col *= 1.0 - 0.4 * (1.0 - smoothstep(0.35, 0.35 + unit, abs(d - line - 0.9)));
	}
	float metal = rim > 0.0 ? smoothstep(-unit * 0.5, unit * 0.5, 1.0 + rim - d) : 0.0;
	if (corner > 0.0) {
		float edge = fitting(p);
		col *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 3.0, fitting(p - vec2(0.0, 1.3))));
		metal = max(metal, smoothstep(unit * 0.5, -unit * 0.5, edge));
	}
	float wear = 0.82 + 0.3 * clouds(p * 14.0 / period, vec2(14.0)) + 0.12 * clouds(p * 50.0 / period, vec2(50.0));
	col = mix(col, lit(BRONZE * wear, p, 0.42) * bright, metal);
	solid = mix(solid, 1.0, metal);
	// The dark line round everything.
	float outline = 1.0 - smoothstep(1.0 - unit * 0.5, 1.0 + unit * 0.5, d);
	if (rim > 0.0) {
		col = mix(col, vec3(0.022, 0.016, 0.012), outline);
		solid = mix(solid, 1.0, outline);
	}

	// Outside: its shadow, or for something pressed in the light on its lower lip.
	float inside = smoothstep(-unit * 0.5, unit * 0.5, d);
	float away = max(plate(p - vec2(0.0, pad * 0.2)), 0.0) / max(pad * 0.8, 0.01);
	float haze = shadow * exp(-away * away * 3.2) * smoothstep(1.0, 0.8, away);
	vec3 out_col = vec3(0.0);
	if (raised < 0.0) {
		haze = 0.16 * smoothstep(-unit * 0.5, unit * 0.5, -plate(p - vec2(0.0, 1.0)));
		out_col = vec3(1.0, 0.9, 0.76);
	}
	float alpha = mix(haze, solid, inside);
	COLOR = vec4(mix(out_col * haze, col * solid, inside) / max(alpha, 0.0001), alpha);
}
