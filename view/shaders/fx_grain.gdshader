shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Sparks, smoke, dust, rings and pools of light, all in one mesh (see view/fx.gd). Every grain is
// an instance that needs no updating: where it is follows from its age. Its transform holds
//   x = velocity, y = (birth, life, kind), z = (first size, last size, fall), w = where it starts
// COLOR is its light (or, for smoke, chips and stains, its colour) and in the alpha how much it
// hides what is behind it. INSTANCE_CUSTOM = (drag, heat, turn, stretch of a spark or width of a ring).

#include "ground.gdshaderinc"

uniform float now;

const float SPARK = 0.0;  // a streak along its path
const float GLOW = 1.0;   // a soft ball of light
const float PUFF = 2.0;   // smoke or dust; heat makes it start as fire
const float RING = 3.0;   // spreads over the ground
const float POOL = 4.0;   // light lying on the ground
const float STAR = 5.0;   // the flash of a shot or a blow
const float CHIP = 6.0;   // a tumbling splinter
const float STAIN = 7.0;  // soot or loose earth left on the ground

varying flat vec4 tint;
varying flat vec4 state;  // age 0…1, kind, a number of its own, heat
varying flat float band;
varying vec3 place;

void vertex() {
	vec3 velocity = MODEL_MATRIX[0].xyz;
	vec3 sizes = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	float kind = MODEL_MATRIX[1].z;
	float seconds = now - MODEL_MATRIX[1].x;
	float age = seconds / MODEL_MATRIX[1].y;
	float own = fract(MODEL_MATRIX[1].x * 7.31 + at.x * 3.17 + at.z * 1.73 + velocity.x * 5.1 + velocity.z * 2.3);
	float drag = INSTANCE_CUSTOM.x;
	float slowed = exp(-drag * seconds);
	at += velocity * (drag > 0.01 ? (1.0 - slowed) / drag : seconds);
	at.y -= 0.5 * sizes.z * seconds * seconds;
	float left = 1.0 - age;
	float size = mix(sizes.x, sizes.y, 1.0 - left * left);
	vec2 q = VERTEX.xy;
	float turn = INSTANCE_CUSTOM.z * (kind == CHIP ? seconds : 1.0) + own * TAU;
	if (kind != SPARK) {
		if (kind == CHIP) {
			q.x *= 0.35 + 0.65 * abs(cos(turn * 1.7));  // it tumbles
		}
		q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	}
	if (kind == RING || kind == POOL || kind == STAIN) {
		at.y = max(at.y, kind == STAIN ? 0.035 : 0.06);
		at.xz += q * size;
		place = at;
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	} else {
		at.y = max(at.y, 0.04);
		place = at;
		vec3 eye = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		if (kind == SPARK) {
			vec2 along = (VIEW_MATRIX * vec4(velocity * slowed - vec3(0.0, sizes.z * seconds, 0.0), 0.0)).xy;
			float pace = length(along);
			along = pace > 0.001 ? along / pace : vec2(0.0, 1.0);
			q = along * q.y * (1.0 + pace * INSTANCE_CUSTOM.w / size) + vec2(-along.y, along.x) * q.x;
		}
		eye.xy += q * size;
		eye.z += size * 0.7;  // towards the eye, so that the ground does not cut it off
		VERTEX = eye;
	}
	if (age < 0.0 || age >= 1.0) {
		VERTEX = vec3(0.0);  // spent: nothing to draw
	}
	tint = COLOR;
	state = vec4(age, kind, own, INSTANCE_CUSTOM.y);
	band = INSTANCE_CUSTOM.w;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = state.x;
	float kind = state.y;
	float left = 1.0 - age;
	vec3 light = tint.rgb;
	float cover = tint.a;
	float shape = 0.0;
	if (kind == SPARK) {
		float x = 1.0 - abs(p.x);
		shape = x * x * (3.0 - 2.0 * x) * smoothstep(-1.0, 0.5, p.y) * smoothstep(1.0, 0.75, p.y) * (1.0 - age * age);
	} else if (kind == GLOW) {
		float x = max(1.0 - r, 0.0);
		shape = x * x * (0.6 + 1.4 * x) * left;
	} else if (kind == PUFF) {
		float billow = textureLod(noise, p * 0.15 + state.z * 7.0 + age * 0.05, 0.0).r;
		float fine = textureLod(noise, p * 0.42 + state.z * 3.0 - age * 0.09, 0.0).r;
		float body = 1.0 - r - (billow - 0.45) * 0.9 - (fine - 0.5) * 0.55;
		shape = smoothstep(age * 0.4, age * 0.4 + 0.7, body) * smoothstep(1.0, 0.6, r) * min(left * 1.5, 1.0);
		light *= (0.86 - 0.34 * p.y - 0.12 * p.x + 0.5 * (billow - 0.5)) * (1.0 - 0.72 * dark);
		light = (light + tint.rgb * lamplight(place, vec3(0.0, 1.0, 0.0))) * cover;
		float fire = state.w * clamp(1.5 * (1.0 - r) + billow - 0.3 - age * 3.2, 0.0, 1.0);
		light += vec3(3.6, 1.05, 0.16) * fire + vec3(1.6, 1.7, 0.9) * fire * fire * fire;
	} else if (kind == RING) {
		float uneven = textureLod(noise, p * 0.35 + state.z, 0.0).r;  // no two sides run equally far
		float x = (1.0 - r - 0.24 * uneven) / max(band, 0.01);
		float broken = smoothstep(0.1, 0.75, uneven) * 1.3;
		shape = step(r, 1.0) * smoothstep(0.0, 0.3, x) * exp(-x * 1.7) * 1.5 * broken * left * sqrt(left);
	} else if (kind == POOL) {
		float x = max(1.0 - r * r, 0.0);
		shape = x * x * left * left;
	} else if (kind == STAR) {
		float a = atan(p.y, p.x);
		float rays = pow(abs(cos(a * 2.0)), 28.0) + 0.55 * pow(abs(cos(a * 3.0 + state.z * 9.0)), 40.0);
		shape = (exp(-r * 7.0) * 1.6 + rays * exp(-r * 3.2)) * max(1.0 - r, 0.0) * left;
	} else if (kind == CHIP) {
		float edge = max(abs(p.x) * 0.9 + abs(p.y) * 0.55, abs(p.y));
		shape = smoothstep(0.95, 0.8, edge);
		light *= (p.x * 0.8 + p.y * 0.5 > 0.0 ? 0.62 : 1.1) * (1.0 - 0.72 * dark);
		light += tint.rgb * lamplight(place, vec3(0.0, 1.0, 0.0));
	} else {
		float rough = textureLod(noise, p * 0.21 + state.z * 3.0, 0.0).r;
		shape = smoothstep(0.0, 0.55, 1.0 - r - (rough - 0.4) * 1.1) * smoothstep(1.0, 0.8, r) * (1.0 - age * age * age);
		light *= cover * (1.0 - 0.72 * dark);
	}
	ALBEDO = light * shape;
	ALPHA = clamp(shape * cover, 0.0, 1.0);
}
