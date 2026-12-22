// Moving belt surface: dark rubber with chevron stripes that scroll in the direction of travel.
// UV.x runs across the belt, UV.y along it (0 at the entry, 1 at the exit), so the same
// shader works on straight pieces and curves.
shader_type spatial;
render_mode cull_disabled;

#include "ground.gdshaderinc"

uniform float scroll = 0.0;         // how far a plain belt has moved, in cells (from the game's clock)
instance uniform float rate = 1.0;  // this belt's speed compared with a plain one; 0 while it is blocked ...
instance uniform float hold = 0.0;  // ... and where it stopped then
// Belt tier stripe colour: wood (1), stone (2) or iron (3).
instance uniform vec3 tier_stripe : source_color = vec3(0.32, 0.3, 0.26);
uniform float stripes = 3.0;        // chevrons per cell
uniform vec3 rubber : source_color = vec3(0.07, 0.07, 0.075);
uniform vec3 stripe : source_color = vec3(0.32, 0.3, 0.26);
// Tier-1 belts are wooden: planks laid across the belt, with dark gaps and some grain.
uniform bool wood = false;
uniform vec3 plank : source_color = vec3(0.47, 0.385, 0.295);
uniform vec3 alt_plank : source_color = vec3(0.45, 0.365, 0.275);  // every other plank (Mk2: stone slabs and wood)

varying vec3 wpos;

float h1(float n) { return fract(sin(n * 91.7) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float moved = scroll * rate + hold;
	if (wood) {
		float v = UV.y * 5.0 - moved * 5.0;         // five planks per cell
		float id = floor(v);
		float f = fract(v);
		float gap = smoothstep(0.0, 0.07, f) * (1.0 - smoothstep(0.9, 0.97, f));
		float shade = 0.82 + 0.3 * h1(id);           // every plank its own shade
		float grain = 0.92 + 0.08 * sin(UV.x * 40.0 + h1(id + 3.0) * 20.0);
		float edge = smoothstep(0.86, 0.97, abs(UV.x - 0.5) * 2.0);
		vec3 base = mod(id, 2.0) < 1.0 ? plank : alt_plank;
		vec3 col = base * shade * grain;
		col = mix(col * 0.35, col, gap);              // dark gaps between the planks
		ALBEDO = mix(col, col * 0.6, edge);
		ROUGHNESS = 0.9;
		METALLIC = 0.0;
	} else {
	float across = abs(UV.x - 0.5) * 2.0;           // 0 in the middle, 1 at the edges
	float v = UV.y * stripes - moved * stripes;
	float chev = fract(v + across * 0.35);           // chevron: middle leads, edges trail
	float band = smoothstep(0.0, 0.08, chev) * (1.0 - smoothstep(0.32, 0.4, chev));
	float edge = smoothstep(0.82, 0.92, across);      // darker worn edges
	vec3 col = mix(rubber, tier_stripe, band * (1.0 - edge));
	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	}
	EMISSION = ALBEDO * lamplight(wpos, vec3(0.0, 1.0, 0.0));
}
