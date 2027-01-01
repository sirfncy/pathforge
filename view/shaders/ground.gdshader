// The land: meadow, the monsters' sandy paths and the rifts they come out of, trodden soil round the buildings, bare ground
// under rocks and ore, and the lakes. All shapes come from two small masks (see
// ground.gdshaderinc). The grid shows near the mouse pointer while building.
shader_type spatial;

#include "ground.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable; // r = path, g = mineral, b = stone, a = wood
uniform float rift_heat = 0.0;  // 1 = something huge is on its way up (see view/rift.gd)
uniform float second_heat = 0.0;  // … in the second one
uniform vec2 second_rift = vec2(0.0);  // its column, and how far it has opened: 0 = not at all
uniform sampler2D terrain_mask : filter_linear, repeat_disable; // r = rock, g = water, b = built on, a = iron
uniform sampler2D waves : repeat_enable, filter_linear_mipmap;  // how water slopes, its height and the light on its bottom
uniform vec2 cursor = vec2(-100.0);
uniform float grid_alpha = 0.0;

varying vec2 p;
varying flat vec2 slant;  // how far the look goes sideways for every tile down
varying vec3 glitter;  // on water: its slope, and how much of the sun it mirrors

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	slant = -INV_VIEW_MATRIX[2].xz / INV_VIEW_MATRIX[2].y;
}

// How far a point is from the edge of the rift, in tiles; less than 0 inside. It narrows below, and
// all of it while it is still partly shut (1 = quite).
float brink(vec2 q, float below, float shut) {
	float t = q.x / 2.45;
	float teeth = textureLod(noise, q * 0.31 + 0.17, 0.0).r - 0.5 + 0.35 * abs(fract(q.x * 1.3 + 0.2) - 0.5);
	return abs(q.y + 0.2 * sin(q.x * 1.7)) - 1.05 * sqrt(max(1.0 - t * t, 0.0)) + max(abs(t) - 1.0, 0.0) * 4.0
		+ teeth * 0.9 + below * 0.22 + shut * 1.3;
}

// What is seen down in the rift: the look (lean = how far it goes sideways for every tile down) is
// followed down until it meets a wall or the fire on the bottom. rgb = its light, a = 0 outside.
vec4 depths(vec2 q, vec2 lean, float hot, float shut) {
	float DEEP = 1.7 - 0.8 * hot;  // the fire rises
	float edge = brink(q, 0.0, shut);
	if (edge > 0.0) {
		return vec4(0.0);
	}
	float free = 0.0;
	float at = DEEP;
	for (int i = 1; i <= 10; i++) {
		float next = DEEP * float(i) / 10.0;
		if (brink(q + lean * next, next, shut) > 0.0) {
			at = next;
			break;
		}
		free = next;
	}
	for (int i = 0; i < 4 && free < DEEP; i++) {  // and closer in on where it met the wall
		float next = (free + at) * 0.5;
		if (brink(q + lean * next, next, shut) > 0.0) {
			at = next;
		} else {
			free = next;
		}
	}
	vec2 s = q + lean * at;
	float low = clamp(at / DEEP, 0.0, 1.0);
	float grain = textureLod(noise, vec2(s.x + s.y, at * 1.6) * 0.5, 0.0).r;
	vec3 wall = vec3(0.05, 0.04, 0.038) * (0.4 + 1.2 * grain) + vec3(1.0, 0.16, 0.025) * low * low * low * (0.5 + 0.9 * grain);
	float flow = textureLod(noise, s * 0.3 + vec2(TIME * 0.012, -TIME * 0.02), 0.0).r;
	float vein = textureLod(noise, s * 0.52 - TIME * 0.014, 0.0).r;
	float heat = smoothstep(0.34, 0.75, flow * 0.6 + vein * 0.5);
	vec3 fire = mix(vec3(0.32, 0.02, 0.004), vec3(1.9, 0.52, 0.09), heat * heat);
	return vec4(mix(wall, fire, step(0.999, low)) * (0.92 + 0.08 * sin(TIME * 2.3)) * (1.0 + 0.3 * hot), 1.0);
}

void fragment() {
	float mid = texture(noise, p * MOSS.x + MOSS.y).r;
	float fine = texture(noise, p * 0.57 + 0.71).r;
	vec4 near = close_up(p, mid);
	float ragged = (mid - 0.5) * 0.3 + (fine - 0.5) * 0.22;
	vec2 q = wander(p);
	vec4 m = soft_mask(mask, q);
	vec4 t = soft_mask(terrain_mask, q);
	vec2 beyond = max(-p, p - map_size);  // tiles outside the map
	float outside = max(beyond.x, beyond.y);

	// Dark and cool between the blades of grass, light and warm at their tips. Wherever one kind of
	// ground meets the next, the blades reach in over it: `over` counts for the lower one.
	vec3 col = meadow(p, fine, mid) * mix(vec3(0.46, 0.52, 0.6), vec3(1.62, 1.52, 1.2), near.r);
	float over = (0.5 - near.r) * 0.34;
	vec3 soil = mix(vec3(0.17, 0.115, 0.065), vec3(0.33, 0.24, 0.14), fine) * mix(0.5, 1.5, mix(near.g, near.a, 0.4));

	// Trodden earth under and round everything built.
	col = mix(col, soil * 1.15, smoothstep(0.16, 0.34, t.b + ragged * 0.5 + over) * 0.92);

	// Bare ground: grey gravel at rocks and stone, forest soil at trees, rust at iron, violet
	// at aether (which is marked as mineral and iron at once).
	vec3 gravel = mix(vec3(0.19, 0.18, 0.165), vec3(0.4, 0.385, 0.35), fine) * mix(0.3, 1.65, near.b);
	col = mix(col, gravel, smoothstep(0.22, 0.34, max(t.r * 0.8, m.b) + ragged * 0.6 + over));
	col = mix(col, mix(gravel, vec3(0.2, 0.33, 0.45) * mix(0.5, 1.5, near.b), 0.45), smoothstep(0.22, 0.34, m.g + ragged * 0.6 + over));
	vec3 litter = mix(vec3(0.135, 0.09, 0.05), vec3(0.27, 0.185, 0.095), fine) * mix(0.35, 1.7, near.a);
	col = mix(col, litter, smoothstep(0.18, 0.34, m.a + ragged * 0.6 + over));
	vec3 ore = mix(vec3(0.27, 0.145, 0.085), vec3(0.2, 0.125, 0.27), smoothstep(0.05, 0.25, min(m.g, t.a)));
	col = mix(col, mix(soil, ore * mix(0.5, 1.5, near.b), 0.5), smoothstep(0.2, 0.34, t.a + ragged * 0.6 + over));

	// The forest floor outside: darker, so the field you can build on stands out. Old leaves, and
	// grass and moss between them.
	vec2 home = from_village(p);
	float green = 1.0 - smoothstep(3.4, 4.6, length(home * vec2(0.92, 1.0)) + (mid - 0.5) * 2.0);  // round the village
	float wood = smoothstep(-0.1, 0.25, outside + (mid - 0.5) * 1.3 + over) * (1.0 - green);
	vec3 rotten = mix(vec3(0.075, 0.062, 0.038), vec3(0.125, 0.1, 0.058), fine) * mix(0.35, 1.7, near.a);
	col = mix(col, mix(rotten, col * 0.5, smoothstep(0.3, 0.75, mid + (near.r - 0.5) * 0.35)), wood);

	// The path, full of soil toward the grass.
	float burnt = scorched(p, second_rift);
	float road = m.r * (1.0 - smoothstep(-0.3, 0.3, outside));
	if (green > 0.0 && home.x > -4.2) {  // it goes on to the green in the middle of the village
		float lane = 1.0 - smoothstep(0.2, 0.95, abs(home.y + 0.25 * sin(home.x * 0.9 + 3.4)) + smoothstep(2.2, 3.4, home.x));
		lane *= smoothstep(-4.2, -3.5, home.x);  // it grows out of the road inside the land
		road = max(road, max(lane, 1.0 - smoothstep(0.7, 1.75, length(home * vec2(0.75, 1.0)))));
	}
	road += ragged * 0.42 + over;
	col = mix(col, soil, smoothstep(0.2, 0.29, road) * 0.9);
	col = mix(col, path_sand(near, mid, fine, m.r), smoothstep(0.32, 0.44, road + (near.g - 0.5) * 0.2));
	col *= 1.0 - 0.13 * smoothstep(0.3, 0.42, road) * (1.0 - smoothstep(0.42, 0.62, road));

	// Round a rift nothing is left but ash, and the earth is cracked to the fire below.
	vec4 hole = vec4(0.0);
	float cracks = 0.0;
	if (burnt > 0.0) {
		vec2 q = from_rift(p);
		vec2 lean = slant;
		float hot = rift_heat;
		float shut = 0.0;
		vec2 other = from_second_rift(p, second_rift.x);
		if (second_rift.y > 0.0 && length(other) < length(q)) {
			q = other;
			lean = slant.yx;
			hot = second_heat;
			shut = 1.0 - second_rift.y;
		}
		hole = depths(q, lean, hot, shut);
		vec3 ash = mix(vec3(0.02, 0.018, 0.018), vec3(0.075, 0.066, 0.06), fine) * mix(0.5, 1.5, mix(near.b, near.g, 0.5));
		col = mix(col, ash, smoothstep(0.1, 0.75, burnt + (near.r - 0.5) * 0.3) * mix(1.0, 0.55, smoothstep(0.3, 0.6, road)));
		float brim = brink(q, 0.0, shut);
		col *= mix(0.35, 1.0, smoothstep(0.0, 0.3, brim));
		float web = abs(textureLod(noise, p * 0.21 + 0.4, 0.0).r - 0.5) + abs(mid - 0.5) * 0.12;
		cracks = (1.0 - smoothstep(0.0, 0.018 + 0.02 * hot, web)) * smoothstep(0.45, 0.95, burnt) * smoothstep(0.0, 0.25, brim) * (0.7 + 0.3 * sin(TIME * 1.1 + p.x * 2.0));
		cracks = cracks * (1.0 + 1.6 * hot) + 0.14 * hot * exp(-max(brim, 0.0) * 1.7) * (0.5 + near.b);  // its glow on the brink
	}

	if (wet > 0.0) {  // rain: dark, soaked ground; puddles that mirror the sky on path and yard
		col = soaked(col);
		float worn = max(smoothstep(0.42, 0.6, road), smoothstep(0.3, 0.6, t.b) * 0.9);
		float puddle = smoothstep(0.55, 0.6, textureLod(noise, p * 0.11 + 0.6, 1.0).r + (fine - 0.5) * 0.08 - 0.12 * (1.0 - wet)) * worn;
		if (puddle > 0.0) {
			float sheen = textureLod(noise, p * 0.09 - TIME * 0.012, 2.0).r;
			col = mix(col, mix(vec3(0.09, 0.12, 0.15), vec3(0.34, 0.42, 0.5), smoothstep(0.35, 0.75, sheen)) + 0.3 * rain_rings(p), puddle * 0.85);
		}
	}

	// Lakes: a sandy shore that gets wet, sea-green shallows and a dark blue-green deep.
	// The shore winds in and out by a quarter of a tile, so that no stretch of it runs straight.
	float bays = textureLod(noise, p * 0.074 + 0.63, 1.5).r - 0.5;
	float w = t.g + bays * 0.42 + ragged * 0.16;
	vec3 beach = mix(vec3(0.28, 0.235, 0.15), vec3(0.47, 0.4, 0.27), fine) * mix(0.6, 1.4, near.g);
	col = mix(col, beach * mix(1.0, 0.55, smoothstep(0.3, 0.4, w)), smoothstep(0.19, 0.29, w + over));
	float lake = smoothstep(0.39, 0.43, w);
	glitter = vec3(0.0);
	if (lake > 0.0) {
		// Two sets of waves drift over each other (see tools/water.gd).
		const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
		float fineness = log2(max(length(dFdx(p)), length(dFdy(p))) * 180.0);
		vec4 one = textureLod(waves, p * 0.35 + TIME * vec2(0.014, 0.008), fineness);
		vec4 two = textureLod(waves, TURN * p * 0.23 + TIME * vec2(0.005, -0.011), fineness - 0.6);
		// The wind ruffles the water in patches and leaves it smooth between them; from far off the
		// small waves run together.
		float breeze = smoothstep(0.34, 0.66, textureLod(noise, p * 0.047 + TIME * vec2(0.006, 0.004), 1.0).r);
		vec2 slope = (one.rg - 0.5 + (two.rg - 0.5) * TURN) * mix(0.3, 1.0, breeze) * (1.0 - 0.5 * smoothstep(1.5, 4.0, fineness));
		// The bottom shows, with the light the waves gather on it; water takes the red away first.
		float bank = textureLod(noise, p * 0.115, 2.0).r;
		float depth = max(w - 0.4, 0.0) * mix(1.1, 2.3, bank);
		vec3 clear = exp(-depth * vec3(6.5, 3.6, 3.4));
		vec3 water = beach * mix(1.15, 0.45 + min(one.a, two.a) * 4.5, smoothstep(0.02, 0.2, depth)) * clear;
		water += vec3(0.014, 0.041, 0.053) * (1.0 - clear);
		// The side of a wave that leans away mirrors the sky, the other lets one look down.
		float sky = clamp(0.12 + 0.45 * dot(slope, normalize(slant)), 0.0, 0.5) * smoothstep(0.03, 0.4, depth);
		water = mix(water, mix(vec3(0.15, 0.215, 0.24), vec3(0.05, 0.08, 0.13), dark), sky);
		water *= mix(0.88, 1.08, breeze);
		glitter = vec3(slope, smoothstep(0.05, 0.5, depth) * (1.0 - wet));
		// Foam: a soft line along the shore, and a fainter one that rolls in.
		float roll = fract(TIME * 0.06 + bank * 0.9);
		float foam = (1.0 - smoothstep(0.0, 0.045, abs(w - 0.43 - (two.b - 0.5) * 0.05))) * 0.7;
		foam += (1.0 - smoothstep(0.0, 0.035, abs(w - mix(0.62, 0.44, roll)))) * sin(roll * PI) * 0.4;
		water = mix(water, vec3(0.5, 0.57, 0.54), foam * smoothstep(0.35, 0.75, one.b + (fine - 0.5) * 0.5));
		if (wet > 0.0) {
			water = mix(water, vec3(0.1, 0.17, 0.2), 0.4 * wet) + 0.17 * wet * rain_rings(p);
		}
		col = mix(col, water, lake);
	}

	col *= cloud_shade(p) * mix(1.0, 0.5, smoothstep(0.0, 7.0, outside));

	// Grid near the mouse pointer while building.
	vec2 g = abs(fract(p + 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float fade = grid_alpha * (1.0 - smoothstep(1.5, 5.5, distance(p, cursor))) * step(outside, 0.0);
	float gone = mist(vec3(p.x, 0.0, p.y));
	ALBEDO = mix(col, vec3(0.95, 0.95, 0.75), line * fade * 0.55) * (1.0 - gone);
	ALBEDO *= 1.0 - hole.a;
	EMISSION = ALBEDO * lamplight(vec3(p.x, 0.0, p.y), vec3(0.0, 1.0, 0.0)) + mist_color() * gone;
	EMISSION += (hole.rgb + vec3(1.0, 0.2, 0.03) * cracks) * (1.0 - gone);
	// Water has most of its light from the whole sky: a shadow on it is faint, and the moon does
	// not turn it bright blue.
	float mirror = 0.65 * lake;
	EMISSION += ALBEDO * mirror * mix(vec3(2.0, 1.8, 1.5), vec3(0.4, 0.46, 0.52), dark) * (1.0 - 0.35 * wet);
	ALBEDO *= 1.0 - mirror;
	ROUGHNESS = 1.0;
}

// Soft light; and where a wave leans just right, a spark of the sun.
void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	if (glitter.z > 0.0) {
		vec3 half_way = (INV_VIEW_MATRIX * vec4(normalize(LIGHT + VIEW), 0.0)).xyz;
		vec2 off = glitter.xy * 1.5 + half_way.xz / half_way.y;
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * glitter.z * 0.8 * smoothstep(0.993, 1.0, 1.0 - dot(off, off));
	}
}
