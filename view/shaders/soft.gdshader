// Everything baked by view/mesh_bake.gd: buildings, walls and rocks share this one material.
// COLOR.rgb = colour (sRGB), COLOR.a = how clearly single stones show, UV = roughness and metal
// (-1: rock, -2: rock where moss grows), UV2.x = sway in the wind (-1: stones laid in a circle;
// 2..3: cloth, from where it hangs to its hem), UV2.y = glow. Smooth things that glow are
// crystals, quite rough ones are embers and molten metal.
shader_type spatial;
render_mode cull_disabled;

#include "ground.gdshaderinc"

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
	if (UV2.x > 1.5) {  // ripples run down a cloth, and gusts lift it
		float hang = UV2.x - 2.0;
		float t = TIME * 2.4 + wpos.x * 2.0 - wpos.z * 1.6 - hang * 4.5;
		VERTEX += NORMAL * (sin(t) * 0.022 + max(wind(wpos.xz), -0.2) * 0.05) * hang;
		NORMAL = normalize(NORMAL + vec3(0.0, cos(t) * 0.35 * hang, 0.0));
	} else if (UV2.x > 0.0) {  // leaves and grass lean with slow gusts that travel over the map
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (vec3(0.075, 0.0, 0.05) * wind(wpos.xz) * UV2.x);
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	// Uneven like hand-painted: no surface is one flat colour. (Height counts against the ground
	// plane: that way nothing is smeared out on the slopes that face the camera.)
	float cloud = texture(noise, wpos.xz * 0.35 - wpos.y * vec2(0.27, 0.19)).r;
	float leafy = step(0.02, UV2.x) * step(UV2.x, 1.5);
	float fine = texture(noise, wpos.xz * 1.9 - wpos.y * vec2(1.3, 1.1)).r;
	col *= 1.0 + (cloud - 0.5) * 0.3 + (fine - 0.5) * mix(0.16, 0.75, leafy);
	if (COLOR.a > 0.02) {  // courses of rounded stones, every stone its own shade
		vec3 n = abs(normalize(wnormal));
		float u = (n.x > n.z ? wpos.z : wpos.x) * 3.5;
		if (UV2.x < -0.5) {
			vec2 d = fract(wpos.xz) - 0.5;  // towers stand in the middle of their tile
			u = atan(d.y, d.x) * 1.90986;   // twelve stones round
		}
		float v = wpos.y * 6.5;
		float row = floor(v);
		u += 0.5 * mod(row, 2.0);
		vec2 f = vec2(fract(u), v - row) - 0.5;
		float h = fract(sin(dot(vec2(mod(floor(u), 12.0) + floor(wpos.x + 0.001) * 3.0, row), vec2(12.9898, 78.233))) * 43758.5453);
		float mortar = smoothstep(0.03, 0.17, length(max(abs(f) - vec2(0.38, 0.32), 0.0)));
		float show = COLOR.a * (1.0 - smoothstep(0.55, 0.8, n.y)) * (1.0 - smoothstep(0.12, 0.4, fwidth(v)));
		col *= 1.0 + show * ((h - 0.5) * 0.34 + f.y * 0.16 - mortar * 0.38);
	}
	if (UV.y < -0.5) {  // rock: grainy, cracked here and there
		vec4 skin = texture(close_by, (wpos.xz - wpos.y * vec2(0.74, 0.55)) * 0.3);
		col *= mix(0.62, 1.38, skin.g) * mix(0.68, 1.0, smoothstep(0.0, 0.022, abs(cloud - 0.46)));
		if (UV.y < -1.5) {  // moss in cushions on top, and in the folds
			float moss = smoothstep(0.62, 0.8, normalize(wnormal).y * 0.7 + (cloud - 0.5) * 1.6 + (skin.r - 0.5) * 0.6);
			col = mix(col, vec3(0.052, 0.082, 0.03) * mix(0.35, 1.75, skin.r), moss);
		}
	}
	col *= mix(mix(0.6, 0.85, leafy), 1.0, smoothstep(-0.05, 0.4, wpos.y));  // darker where it meets the ground
	float damp = wet * smoothstep(-0.2, 0.8, normalize(wnormal).y) * (1.0 - 0.6 * leafy);  // rain on it
	float glassy = step(UV.x, 0.15) * step(0.001, UV2.y);  // a crystal: deep where you look into it, light in its edges
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	col *= mix(1.0, 0.5 + 1.1 * edge, glassy);
	float burn = 1.0;
	if (UV2.y > 0.0 && UV2.y < 1.5 && UV.x > 0.97) {  // embers: a dark skin creeps over the glow and tears open
		float skin = texture(noise, wpos.xz * 1.15 + vec2(TIME * 0.022, -TIME * 0.016) - wpos.y * 0.8).r;
		burn = mix(0.12, 1.3, smoothstep(0.36, 0.62, skin + 0.12 * (fine - 0.5)));
		col *= burn;
	}
	if (!FRONT_FACING && leafy > 0.5) {
		NORMAL = -NORMAL;  // a blade of grass is as light from both sides
	}
	ALBEDO = col * cloud_shade(wpos.xz) * (1.0 - 0.28 * damp);
	ROUGHNESS = mix(UV.x, 0.35, damp * 0.75);
	METALLIC = max(UV.y, 0.0);
	float glow = UV2.y * burn * (1.0 + 0.8 * dark) * (1.0 + glassy * (2.4 * edge * edge + 0.18 * sin(TIME * 1.6 + wpos.x * 2.0 + wpos.z)));
	EMISSION = COLOR.rgb * glow + ALBEDO * lamplight(wpos, normalize(wnormal));
	float gone = mist(wpos);
	ALBEDO *= 1.0 - gone;
	EMISSION = mix(EMISSION, mist_color(), gone);
}
