shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// The bow of light between two Twinstones (view/bonds.gd): a fine line, and motes that run along it
// the way the goods go.

instance uniform vec3 head;
instance uniform vec3 tail;
instance uniform float arch = 1.0;   // how high it rises
instance uniform float flow = 0.0;   // 1 = from head to tail, -1 = back, 0 = nothing goes yet, 2 = both ways
instance uniform float light = 1.0;
instance uniform vec3 tint : source_color = vec3(0.95, 0.4, 0.9);

const float WIDE = 0.15;     // tiles, from the middle to where its light ends
const float APART = 1.15;    // tiles from one mote to the next
const float PACE = 3.6;      // tiles a second

varying vec2 at;             // -1…1 across, tiles along
varying flat float reach;

vec3 path(float t) {
	vec3 p = mix(head, tail, t);
	p.y += arch * 4.0 * t * (1.0 - t);
	return p;
}

void vertex() {
	float t = UV.y;
	vec3 eye = (VIEW_MATRIX * vec4(path(t), 1.0)).xyz;
	vec2 way = (VIEW_MATRIX * vec4(path(t + 0.01), 1.0)).xy - (VIEW_MATRIX * vec4(path(t - 0.01), 1.0)).xy;
	way = length(way) > 0.00001 ? normalize(way) : vec2(0.0, 1.0);
	eye.xy += vec2(-way.y, way.x) * (UV.x * 2.0 - 1.0) * WIDE;
	VERTEX = eye;
	reach = distance(head, tail);
	at = vec2(UV.x * 2.0 - 1.0, t * reach);
}

float motes(float s, float x) {
	float m = fract((s - TIME * PACE) / APART) - 0.72;            // 0 = the middle of a mote
	float ahead = m * APART;
	float drop = length(vec2(ahead * (ahead > 0.0 ? 1.0 : 0.34), x * WIDE));  // round in front, drawn out behind
	return smoothstep(0.085, 0.02, drop);
}

void fragment() {
	float x = min(abs(at.x), 1.0);
	float line = smoothstep(0.3, 0.12, x);
	float glow = (1.0 - x) * (1.0 - x);
	float run = 0.0;
	if (flow > 0.5) {
		run = motes(at.y, x);
	}
	if (flow < -0.5 || flow > 1.5) {
		run = max(run, motes(reach - at.y, x));
	}
	float idle = abs(flow) < 0.5 ? 0.75 + 0.25 * sin(TIME * 5.0) : 0.62;
	float ends = smoothstep(0.0, 0.3, at.y) * smoothstep(0.0, 0.3, reach - at.y);
	vec3 col = tint * (glow * 0.4 + line * 0.85) * idle + mix(tint, vec3(1.0), 0.72) * run * 1.5;
	float cover = clamp(line * 0.6 + glow * 0.3 + run, 0.0, 1.0);
	ALBEDO = col * ends * light;
	ALPHA = cover * ends * light;
}
