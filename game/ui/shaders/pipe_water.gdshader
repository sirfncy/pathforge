// Water streaming to the right with ripples and glints: the inside of a pipe that is full.
shader_type canvas_item;
uniform bool wet = true;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	// Round-tube shading: darker at the top and bottom edges, a soft highlight band.
	float y = UV.y;
	float round_shade = 1.0 - pow(abs(y - 0.5) * 2.0, 2.0) * 0.55;
	float sheen = exp(-pow((y - 0.28) * 9.0, 2.0));
	if (!wet) {
		vec3 empty = vec3(0.13, 0.15, 0.17) * round_shade + sheen * 0.18;
		COLOR = vec4(empty, 1.0);
	} else {
		float x = FRAGCOORD.x;
		float flow = x * 0.045 - TIME * 2.4;
		float waves = sin(flow + sin(x * 0.013 - TIME) * 1.5) * 0.5 + 0.5;
		float fine = sin(x * 0.12 - TIME * 5.0 + y * 4.0) * 0.5 + 0.5;
		vec3 deep = vec3(0.03, 0.2, 0.28);
		vec3 bright = vec3(0.24, 0.62, 0.7);
		vec3 col = mix(deep, bright, waves * 0.55 + fine * 0.15) * round_shade;
		// Little bubbles drifting along with the stream.
		vec2 cell = vec2(floor((x - TIME * 70.0) / 22.0), floor(y * 3.0));
		float rnd = hash(cell);
		vec2 local = vec2(fract((x - TIME * 70.0) / 22.0), fract(y * 3.0));
		float bubble = rnd > 0.72 ? smoothstep(0.22, 0.12, distance(local, vec2(0.5, 0.5 + (rnd - 0.86) * 2.0))) : 0.0;
		col += bubble * 0.35 + sheen * 0.35;
		COLOR = vec4(col, 1.0);
	}
}
