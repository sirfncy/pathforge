shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Ribbons of light that always face the eye: the trail behind a shot, a beam, a bolt of lightning
// and its forks, and a jet of water (see view/fx.gd). One instance is one ribbon; its transform holds
//   x = where its path starts, y = where it ends
//   z = (tail, head, arch): which part of the path shows and how high the path arches
//       (for a fork: where on the bolt it leaves, its angle, its length)
//   w = (width, how jagged, a number of its own)
// COLOR is its light, and in the alpha how much it hides what is behind it.
// INSTANCE_CUSTOM = (birth, life, kind, -).

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float now;
global uniform float dark;  // 0 = day, 1 = night

const float TRAIL = 0.0;
const float BEAM = 1.0;
const float BOLT = 2.0;
const float FORK = 3.0;
const float JET = 4.0;

varying flat vec4 tint;
varying flat vec4 state;  // age 0…1, kind, seconds, a number of its own
varying vec3 along;       // 0…1 along it, -1…1 across it, tiles along it
varying vec2 torn;        // a jet: how far it is to where it runs out, and to its front

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float kinks(float x, float s) {
	float i = floor(x);
	return mix(hash(i + s), hash(i + 1.0 + s), x - i) * 2.0 - 1.0;
}

vec3 path(float t, vec3 a, vec3 b, float arch, float jag, float s) {
	vec3 p = mix(a, b, t);
	p.y += arch * 4.0 * t * (1.0 - t);
	if (jag > 0.0) {  // big kinks first, finer ones after; it holds on to both ends
		vec3 ahead = normalize(b - a + vec3(0.0001, 0.0, 0.0));
		vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)) + vec3(0.0, 0.0, 0.0001));
		float x = kinks(t * 4.0, s) + 0.55 * kinks(t * 9.0, s + 17.0) + 0.3 * kinks(t * 21.0, s + 43.0);
		float y = kinks(t * 5.0, s + 71.0) + 0.5 * kinks(t * 13.0, s + 97.0);
		p += (side * x + cross(side, ahead) * y * 0.6) * jag * sqrt(max(sin(t * PI), 0.0));
	}
	return p;
}

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 z = MODEL_MATRIX[2].xyz;
	vec3 w = MODEL_MATRIX[3].xyz;
	float seconds = now - INSTANCE_CUSTOM.x;
	float age = seconds / INSTANCE_CUSTOM.y;
	float kind = INSTANCE_CUSTOM.z;
	float u = UV.y;
	float width = w.x;
	vec3 p;
	vec3 q;
	if (kind == TRAIL) {
		float t = mix(mix(z.x, z.y, clamp(age, 0.0, 1.0)), z.y, u);  // the tail catches up when the shot has landed
		p = path(t, a, b, z.z, 0.0, 0.0);
		q = path(t + 0.01, a, b, z.z, 0.0, 0.0);
		width *= mix(0.2, 1.0, u);
	} else if (kind == JET) {  // it leaves the nozzle thin, spreads on its way and sways a little
		float t = mix(z.x, z.y, u);
		p = path(t, a, b, z.z, 0.0, 0.0);
		q = path(t + 0.01, a, b, z.z, 0.0, 0.0);
		p.y += sin(t * 5.0 - now * 13.0) * 0.02 * t;
		torn = vec2(z.x > 0.0 ? (t - z.x) * 2.6 : 1.0, (z.y - t) * 3.4) * distance(a, b);
		width *= mix(0.5, 1.0, t) * (1.0 + 0.07 * sin(t * 13.0 - now * 30.0));
		u = t;
	} else if (kind == BEAM) {
		p = path(u, a, b, 0.0, 0.0, 0.0);
		q = p + b - a;
		width *= smoothstep(0.0, 0.12, age) * (1.0 - pow(age, 3.0)) * (1.0 + 0.12 * sin(now * 70.0 + w.z));
	} else {  // lightning forks anew many times a second
		float s = w.z + floor(seconds * 24.0) * 13.7;
		if (kind == BOLT) {
			p = path(u, a, b, 0.0, w.y, s);
			q = path(u + 0.02, a, b, 0.0, w.y, s);
		} else {
			vec3 root = path(z.x, a, b, 0.0, w.y, s);
			vec3 ahead = normalize(b - a + vec3(0.0001, 0.0, 0.0));
			float turn = z.y * (0.6 + 0.8 * hash(s + 3.0));
			vec3 way = vec3(ahead.x * cos(turn) - ahead.z * sin(turn), ahead.y * 0.5 - 0.25, ahead.x * sin(turn) + ahead.z * cos(turn));
			vec3 end = root + way * z.z;
			p = path(u, root, end, 0.0, w.y * 0.45, s + 131.0);
			q = path(u + 0.02, root, end, 0.0, w.y * 0.45, s + 131.0);
			width *= 1.0 - 0.8 * u;
		}
		width *= 1.0 - age * age;
	}
	vec3 eye = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec2 way = (VIEW_MATRIX * vec4(q, 1.0)).xy - eye.xy;
	way = length(way) > 0.00001 ? normalize(way) : vec2(0.0, 1.0);
	float side = UV.x * 2.0 - 1.0;
	eye.xy += vec2(-way.y, way.x) * side * width;
	eye.z += 0.25;
	VERTEX = age < 0.0 || age >= 1.0 ? vec3(0.0) : eye;
	tint = COLOR;
	state = vec4(age, kind, seconds, w.z);
	along = vec3(u, side, u * distance(a, b));
}

void fragment() {
	// At its very edges multisampling asks for points just outside the ribbon.
	float x = min(abs(along.y), 1.0);
	float t = clamp(along.x, 0.0, 1.0);
	float left = 1.0 - state.x;
	float shape;
	vec3 light = tint.rgb;
	if (state.y == JET) {  // round and clear like glass, lit from above; it only tears into drops at its end
		float rush = textureLod(noise, vec2(along.z * 0.13 - now * 1.9, along.y * 0.1 + state.w), 0.0).r;
		float fine = textureLod(noise, vec2(along.z * 0.4 - now * 4.6, along.y * 0.31 - state.w), 0.0).r;
		float body = 1.0 - x - (0.05 + 0.6 * t * t * t) * (rush - 0.25) - (0.06 + 0.3 * t * t) * (fine - 0.5);
		shape = smoothstep(0.0, 0.22, body) * smoothstep(0.0, 0.9, torn.x + 1.4 * (fine - 0.55)) * smoothstep(0.0, 1.0, torn.y + 1.2 * (rush - 0.5));
		float foam = smoothstep(0.6, 0.85, fine * 0.7 + rush * 0.4 + 0.3 * t * t);
		float shine = smoothstep(0.24, 0.0, abs(along.y + 0.36)) * (0.55 + 0.6 * rush);  // the light along its upper side
		light = light * mix(0.62, 1.15, smoothstep(0.0, 0.8, body));
		light = mix(light, vec3(0.74, 0.85, 0.89), clamp(foam * 0.7 + shine * 0.75, 0.0, 1.0)) * (1.0 - 0.68 * dark);
		shape *= 0.7 + 0.3 * max(max(foam, shine), x);
	} else if (state.y == TRAIL) {
		float soft = (1.0 - x) * (1.0 - x);
		float core = smoothstep(0.45, 0.0, x);
		shape = (0.55 * soft + 0.7 * core * t) * t * sqrt(t) * left;
		light *= 1.0 + core * t * t;
	} else {
		float core;
		float halo;
		if (state.y == BEAM) {
			float flow = textureLod(noise, vec2(along.z * 0.16 - now * 1.7, state.w + along.y * 0.05), 0.0).r;
			core = smoothstep(0.34, 0.12, x + 0.1 * (0.5 - flow));
			halo = pow(1.0 - x, 2.0) * (0.35 + 1.1 * flow);
			shape = min(core + halo, 1.0) * smoothstep(0.0, 0.03, t) * min(left * 2.5, 1.0);
		} else {
			float flicker = 0.55 + 0.45 * hash(floor(state.z * 24.0) + state.w);
			core = smoothstep(0.3, 0.1, x);
			halo = pow(1.0 - x, 2.5) * 0.55;
			shape = min(core + halo, 1.0) * flicker * min(left * 2.0, 1.0);
		}
		light = mix(light, vec3(dot(light, vec3(0.45))) + light * 0.6, core);  // white-hot inside
	}
	ALBEDO = light * shape;
	ALPHA = clamp(shape * tint.a, 0.0, 1.0);
}
