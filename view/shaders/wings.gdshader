// Crows and butterflies (see view/wildlife.gd). Every one is an instance that needs no updating:
// where it is follows from the time. Its transform holds x = (to the side of its flock's first,
// kind, behind it), y = (number of its flock, a number of its own, size), w = where it lives.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, specular_disabled;

#include "ground.gdshaderinc"

const float WAY = 150.0;   // tiles a flock flies before it comes back another way
const float SPEED = 2.7;   // tiles a second

varying vec3 at;

float some(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float own = MODEL_MATRIX[1].y;
	float size = MODEL_MATRIX[1].z;
	vec2 ahead;
	float lift;  // of the wings, radians
	if (MODEL_MATRIX[0].y < 0.5) {  // a crow
		float flock = MODEL_MATRIX[1].x;
		float t = (TIME * SPEED) / WAY + 0.37 + flock * 0.45;
		float trip = floor(t) * 2.0 + flock;
		float heading = some(trip) * TAU;
		ahead = vec2(cos(heading), sin(heading));
		vec2 aside = vec2(-ahead.y, ahead.x);
		float wave = TIME * 0.23 + flock * 3.0;
		home.xz += ahead * ((fract(t) - 0.5) * WAY - MODEL_MATRIX[0].z);
		home.xz += aside * ((some(trip + 0.5) - 0.5) * 30.0 + sin(wave) * 2.5 + MODEL_MATRIX[0].x + sin(TIME * 0.9 + own * 20.0) * 0.12);
		ahead = normalize(ahead + aside * cos(wave) * 0.2);
		home.y = 5.3 + sin(TIME * 0.7 + own * 9.0) * 0.25;
		// A few strokes, then it glides.
		float stroke = smoothstep(-0.35, 0.25, sin(TIME * 0.8 + own * 17.0));
		lift = mix(0.18, sin(TIME * 10.0 + own * 6.0) * 0.75 + 0.1, stroke);
		size *= 1.0 - smoothstep(0.35, 0.8, max(dark, wet));  // home before night and rain
	} else {
		float a = TIME * 0.42 + own * 40.0;
		home.xz += vec2(sin(a) + 0.35 * sin(a * 3.1), cos(a * 0.83) + 0.35 * cos(a * 2.7)) * 0.9;
		ahead = normalize(vec2(cos(a) + 1.08 * cos(a * 3.1), -0.83 * sin(a * 0.83) - 0.94 * sin(a * 2.7)) + 0.001);
		home.y = 0.55 + 0.18 * sin(TIME * 1.9 + own * 11.0) + 0.05 * sin(TIME * 19.0 + own * 5.0);
		lift = 0.65 + 0.7 * sin(TIME * 19.0 + own * 5.0);
		size *= 1.0 - smoothstep(0.2, 0.6, max(dark, wet));
	}
	vec3 forward = vec3(ahead.x, 0.0, ahead.y);
	vec3 right = vec3(-ahead.y, 0.0, ahead.x);
	float bent = lift * (0.6 + 0.4 * abs(VERTEX.x));
	at = home + (right * VERTEX.x * cos(bent) + vec3(0.0, 1.0, 0.0) * (abs(VERTEX.x) * sin(bent) + VERTEX.y) - forward * VERTEX.z) * size;
	NORMAL = (VIEW_MATRIX * vec4(normalize(vec3(0.0, 1.0, 0.0) - right * sign(VERTEX.x) * sin(bent) * 0.7), 0.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb * cloud_shade(at.xz);
	ROUGHNESS = 1.0;
}
