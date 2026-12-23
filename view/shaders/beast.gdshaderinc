// The monsters: hide, bone and embers. COLOR.rgb = colour (sRGB), COLOR.a = how open the spot is to
// the sky, UV = the joint a vertex hangs on and how firmly, UV2.x = heat (0..1: fire in its cracks,
// more: it glows all over), UV2.y = roughness (2..3: cloth, from where it hangs to its hem). The
// joints and eyes are described in view/beast.gd.

#include "ground.gdshaderinc"

const int JOINTS = 32;
uniform vec4 pivots[JOINTS];
uniform vec4 swings[JOINTS];
uniform vec4 beats[JOINTS];
uniform vec4 gait;
uniform vec3 death;              // how far it rolls over, how high it then lies, how much it sinks together
uniform vec4 eyes[4];
uniform vec3 grain = vec3(4.6);  // how fine its hide is, across, up and along the body
uniform float relief = 0.02;     // and how rough, in tiles

instance uniform float walk = 0.0;  // where in its stride, in radians
instance uniform float hurt = 0.0;  // 1 = struck this very moment; -1 = healed: the fire in it flares up
instance uniform float elder = 0.0; // later in the game: darker, with more of the fire showing
instance uniform float fall = 0.0;  // dying: 0 = just struck down, 1 = gone

varying vec3 rest;  // the spot on the body, whatever the body does …
varying vec3 face;  // … and which way it faces there
varying vec3 wpos;
varying vec3 wnormal;

vec3 turned(vec3 p, vec3 axis, float s, float c) {
	return p * c + cross(axis, p) * s + axis * dot(axis, p) * (1.0 - c);
}

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	rest = VERTEX;
	face = NORMAL;
	int j = int(UV.x + 0.5);
	float firm = UV.y;
	for (int i = 0; i < 6 && j > 0; i++) {  // from the claw up to the body
		float at = walk * beats[j].y + beats[j].x;
		float angle = swings[j].w * sin(at) + beats[j].z * max(sin(at + 1.5708), 0.0);
#ifdef DYING
		angle = mix(angle, beats[j].w, smoothstep(0.0, 0.3, fall));
#endif
		angle *= firm;
		float s = sin(angle);
		float c = cos(angle);
		VERTEX = pivots[j].xyz + turned(VERTEX - pivots[j].xyz, swings[j].xyz, s, c);
		NORMAL = turned(NORMAL, swings[j].xyz, s, c);
		firm = 1.0;
		j = int(pivots[j].w + 0.5);
	}
	if (UV2.y > 1.5) {  // cloth: ripples run down it
		float hang = UV2.y - 2.0;
		float t = TIME * 3.0 - hang * 4.0 + rest.x * 7.0 + rest.z * 5.0;
		VERTEX += vec3(sin(t), 0.3 * sin(t * 1.3), cos(t * 0.8)) * 0.055 * hang * hang;
	}
	float beat = walk * gait.y;
	float roll = gait.z * sin(walk);
	float nod = gait.w * cos(beat);
#ifdef DYING
	float down = pow(clamp(fall * 3.2, 0.0, 1.0), 2.0);  // it topples slowly at first, then hits the ground
	roll = mix(roll, death.x, down);
	nod *= 1.0 - down;
	VERTEX.y *= 1.0 - death.z * down;
#endif
	vec3 z = vec3(0.0, 0.0, 1.0);
	vec3 x = vec3(1.0, 0.0, 0.0);
	VERTEX = turned(turned(VERTEX, z, sin(roll), cos(roll)), x, sin(nod), cos(nod));
	NORMAL = turned(turned(NORMAL, z, sin(roll), cos(roll)), x, sin(nod), cos(nod));
	VERTEX.y += gait.x * abs(sin(beat * 0.5));
#ifdef DYING
	VERTEX.y += death.y * down;
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
}

// The noise, laid on from three sides so that it is nowhere smeared out.
float hide(vec3 p, vec3 w) {
	return texture(noise, p.zy).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z;
}

// How far off the eyes a spot is: below 1 inside them.
float off_eyes() {
	float off = 9.0;
	for (int i = 0; i < 4; i += 2) {
		vec3 q = vec3(abs(rest.x), rest.yz) - eyes[i].xyz;
		vec3 out_ = eyes[i + 1].xyz;
		float u = dot(q, out_) / eyes[i + 1].w;
		float v = dot(q, normalize(vec3(0.0, 1.0, 0.0) - out_ * out_.y)) / eyes[i].w;
		off = min(off, abs(v) + u * u + step(eyes[i + 1].w * 1.7, length(q)) * 9.0);
	}
	return off;
}

void fragment() {
	vec3 w = pow(abs(face), vec3(4.0));
	w /= w.x + w.y + w.z;
	float patches = hide(rest * 0.8, w);
	float fine = hide(rest * grain + 0.37, w);
	float open = COLOR.a;
	float cloth = step(1.5, UV2.y);
	float solid = clamp(UV2.x - 1.0, 0.0, 4.0);  // fire, all of it

	// A rough hide: the grain in the colour also bends the light.
	float rough = mix(UV2.y, 1.0, cloth);
	float bump = (fine - 0.5) * relief * smoothstep(0.35, 0.9, rough) * (1.0 - 0.5 * cloth) * (1.0 - min(solid, 1.0));
	vec3 r1 = cross(dFdy(VERTEX), NORMAL);
	vec3 r2 = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2));

	vec3 n = normalize(wnormal);
	vec3 col = COLOR.rgb * (1.0 + (patches - 0.5) * 0.9 + (fine - 0.5) * mix(0.25, 0.5, smoothstep(0.35, 0.9, rough)));
	col = mix(col, col * vec3(0.5, 0.47, 0.48), elder * 0.6);
	col *= mix(0.4, 1.25, open);
	col *= mix(0.68, 1.0, smoothstep(0.0, 0.45, wpos.y));  // dust and shade near the ground
	float eye = off_eyes();
	col *= mix(0.25, 1.0, smoothstep(1.0, 3.2, eye));
	eye = smoothstep(1.0 + min(fwidth(eye) * 0.6, 0.6), 0.3, eye);

	// Fire shows in cracks of the hide. From afar they stay lines a pixel wide, only fainter.
	float cracked = clamp(UV2.x, 0.0, 1.0) * step(UV2.x, 1.6);
	float vein = hide(rest * 0.75 + 0.3, w) - 0.5 + (fine - 0.5) * 0.13;
	float thin = fwidth(vein) * 1.3;
	float wide = 0.05 * cracked * smoothstep(0.38, 0.62, patches);  // they open here and close there
	float crack = smoothstep(max(wide, thin), 0.0, abs(vein)) * clamp(wide / max(thin, 0.0001), 0.0, 1.0);
	col *= 1.0 - 0.7 * smoothstep(0.1 * cracked + thin, 0.0, abs(vein)) * cracked;  // charred along them
	// The older they are, the more it smoulders in the folds of their hide.
	float ember = elder * smoothstep(0.52, 0.2, open) * (0.35 + 0.9 * patches) * smoothstep(0.05, 0.3, wpos.y) * (1.0 - 0.6 * cloth);

	float damp = wet * smoothstep(-0.2, 0.8, n.y);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = col * cloud_shade(wpos.xz) * (1.0 - 0.28 * damp);
	ROUGHNESS = mix(rough, 0.4, damp * 0.7);
	SPECULAR = 0.35;
	float flicker = 0.86 + 0.14 * sin(TIME * 5.0 + wpos.x * 3.0 + wpos.z * 2.0);
	vec3 deep = vec3(1.0, 0.2, 0.03);
	vec3 bright = vec3(1.0, 0.45, 0.12);
	vec3 fire = mix(deep, bright, crack * crack) * crack * 1.6 + mix(deep, bright, solid * (0.35 + 0.5 * fine)) * solid;
	fire += mix(deep, bright, ember) * ember * 0.42;
	fire = mix(fire, mix(deep * 1.1, vec3(1.0, 0.48, 0.12) * 2.4, eye * eye), eye);
	vec3 light = fire * flicker * (1.0 + 0.4 * dark);
	light += ALBEDO * lamplight(wpos, n);
	light += (col + 0.05 * dark) * vec3(0.55, 0.65, 0.8) * edge * edge * mix(edge * 0.9, 1.1, dark);  // the sky along its back, or the moon
	light += (col + 0.06) * vec3(1.0, 0.8, 0.55) * max(hurt, 0.0) * 1.6;
	light += (fire * 1.4 + bright * (0.9 * edge * edge + 0.45 * smoothstep(0.7, 0.2, open))) * max(-hurt, 0.0);
#ifdef DYING
	float burnt = hide(rest * 0.8, w) * 0.8 + fine * 0.2;
	float front = mix(0.15, 0.82, smoothstep(0.3, 1.0, fall)) - burnt;
	if (front > 0.0) {
		discard;
	}
	float glow = smoothstep(-0.05 - fwidth(burnt), 0.0, front) * smoothstep(0.25, 0.4, fall);
	ALBEDO *= mix(1.0, 0.25, smoothstep(-0.25, 0.0, front) * smoothstep(0.0, 0.3, fall));
	light = mix(light * (1.0 - smoothstep(0.0, 0.25, fall) * 0.8), deep * 2.2, glow);
#endif
	EMISSION = light;
}
