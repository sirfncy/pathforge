extends "res://tools/beasts/bodies.gd"
## The monsters of the later waves, from the Behemoth on: each wave has one of its own.

const SHELL := Color(0.17, 0.15, 0.16)
const ROT := Color(0.33, 0.35, 0.26)
const RUST := Color(0.3, 0.2, 0.15)
const PLATE := Color(0.235, 0.235, 0.255)


static func make(kind: String) -> Dictionary:
	return new().call(kind)


## Two legs that walk: hip, knee and foot. Returns the joint of the left hip (see _leg).
func _stride(s: Sculptor, hip: Vector3, knee: Vector3, foot: Vector3, radii: Array, paint: Color, swing: float, shoe: Vector3, bend := 0.7) -> int:
	var leg := _leg(s, [hip, knee, foot], radii, paint, paint.darkened(0.25), swing, 0.0, bend)
	s.ball(foot + Vector3(0, shoe.y - foot.y, shoe.z * 0.45), shoe, paint.darkened(0.25), {"joint": leg + 2, "pair": true, "blend": 0.03})
	return leg


## A skull that looks along +Z. Returns the joint of its jaw.
func _skull(s: Sculptor, at: Vector3, r: float, joint: int, paint := BONE, gape := 0.12) -> int:
	var m := {"joint": joint, "blend": r * 0.2, "rough": 0.55}
	s.ball(at + Vector3(0, r * 0.15, -r * 0.1), Vector3(r * 0.86, r * 0.92, r), paint, m)
	s.ball(at + Vector3(0, -r * 0.42, r * 0.42), Vector3(r * 0.52, r * 0.42, r * 0.5), paint, m)
	s.ball(at + Vector3(r * 0.5, -r * 0.16, r * 0.5), Vector3(r * 0.3, r * 0.16, r * 0.34), paint, m.merged({"pair": true}))
	s.ball(at + Vector3(r * 0.36, r * 0.04, r * 0.83), Vector3(r * 0.26, r * 0.23, r * 0.3), PIT, {"joint": joint, "pair": true, "carve": true, "blend": r * 0.08})
	s.ball(at + Vector3(0, -r * 0.27, r * 0.95), Vector3(r * 0.1, r * 0.15, r * 0.16), PIT, {"joint": joint, "carve": true, "blend": r * 0.05})
	s.eye(at + Vector3(r * 0.36, r * 0.03, r * 0.72), Vector3(1, 0.45, -0.3), r * 0.2, r * 0.13)
	var jaw := s.joint(at + Vector3(0, -r * 0.5, 0), joint, Vector3.RIGHT, gape, 0.4, {"soft": 0.02, "limp": 0.4})
	s.limb([at + Vector3(r * 0.5, -r * 0.6, r * 0.05), at + Vector3(r * 0.42, -r * 1.0, r * 0.45), at + Vector3(0, -r * 1.08, r * 0.78)], [r * 0.14, r * 0.16, r * 0.17], paint.darkened(0.12),
		{"joint": jaw, "pair": true, "blend": r * 0.12, "rough": 0.55})
	for i in 4:
		s.horn(at + Vector3((i + 0.5) * r * 0.11, -r * 0.74, r * (0.88 - i * 0.05)), Vector3(0, -1, 0.05), Vector3.ZERO, r * 0.24, r * 0.06, paint, {"joint": joint, "pair": true, "blend": r * 0.03, "steps": 1})
	return jaw


## Five fingers, or claws, at the end of an arm.
func _hand(s: Sculptor, at: Vector3, way: Vector3, joint: int, r: float, paint: Color, tip: Color, count := 4) -> void:
	s.ball(at, Vector3(r, r * 0.75, r), paint, {"joint": joint, "pair": true, "blend": r * 0.6})
	for i in count:
		var x := i - (count - 1) * 0.5
		s.horn(at + Vector3(x * r * 0.5, 0, 0) + way * r * 0.5, way + Vector3(x * 0.25, 0, 0), Vector3(0, -0.9, 0), r * 2.6, r * 0.3, paint, {"joint": joint, "pair": true, "blend": 0.01, "steps": 3, "paint2": tip})


## A mountain of matted wool, with a trunk and tusks that sweep the road.
func mammoth() -> Dictionary:
	var s := Sculptor.new()
	var wool := Color(0.255, 0.18, 0.135)
	var dark := Color(0.165, 0.12, 0.1)
	s.ball(Vector3(0, 0.72, -0.12), Vector3(0.3, 0.3, 0.44), wool)
	s.ball(Vector3(0, 0.9, 0.12), Vector3(0.25, 0.27, 0.27), wool, {"blend": 0.12})  # the hump
	for i in 9:  # the wool hangs in locks along its sides
		var z := 0.27 - i * 0.092
		s.horn(Vector3(0.27 - 0.05 * absf(i - 4) * 0.4, 0.62, z), Vector3(0.12, -1, -0.1), Vector3(-0.15, 0, -0.2), 0.3 + 0.06 * (i % 2), 0.085, wool.lerp(dark, 0.3 + 0.3 * (i % 2)), {"pair": true, "blend": 0.05, "steps": 3, "paint2": dark})
		s.horn(Vector3(0.12, 1.06 - 0.035 * i, 0.2 - i * 0.075), Vector3(0.7, -0.15, -0.8), Vector3(0.2, -1.2, 0), 0.24, 0.06, wool.darkened(0.1 * (i % 2)), {"pair": true, "blend": 0.05, "steps": 3, "paint2": dark})
	var head := s.joint(Vector3(0, 0.86, 0.34), 0, Vector3.UP, 0.09, 0.5, {"soft": 0.1, "limp": 0.4})
	s.ball(Vector3(0, 0.9, 0.47), Vector3(0.175, 0.2, 0.17), wool, {"joint": head, "blend": 0.09})
	s.ball(Vector3(0, 1.06, 0.45), Vector3(0.12, 0.12, 0.12), dark, {"joint": head, "blend": 0.07})
	for i in 5:
		s.horn(Vector3((i - 2) * 0.045, 1.15, 0.47), Vector3((i - 2) * 0.2, 0.2, 1), Vector3(0, -1.4, 0), 0.2, 0.045, dark, {"joint": head, "blend": 0.04, "steps": 3})
	s.ball(Vector3(0.215, 0.92, 0.38), Vector3(0.1, 0.13, 0.03), wool, {"joint": head, "pair": true, "blend": 0.03, "tilt": Vector3(0, 30, -14)})
	var trunk := s.joint(Vector3(0, 0.82, 0.6), head, Vector3.RIGHT, 0.12, 0.0, {"soft": 0.08, "limp": 0.2})
	var tip := s.joint(Vector3(0, 0.5, 0.78), trunk, Vector3.RIGHT, 0.22, -0.8, {"soft": 0.1, "limp": 0.5})
	s.limb([Vector3(0, 0.86, 0.58), Vector3(0, 0.7, 0.72), Vector3(0, 0.5, 0.77)], [0.105, 0.078, 0.06], dark, {"joint": trunk, "blend": 0.06})
	s.limb([Vector3(0, 0.5, 0.77), Vector3(0, 0.3, 0.76), Vector3(0, 0.2, 0.84)], [0.06, 0.047, 0.034], dark, {"joint": tip, "blend": 0.02})
	s.limb([Vector3(0.11, 0.76, 0.56), Vector3(0.2, 0.55, 0.74), Vector3(0.23, 0.42, 0.95), Vector3(0.17, 0.46, 1.16), Vector3(0.06, 0.6, 1.24)], [0.05, 0.05, 0.043, 0.03, 0.006], BONE, {"joint": head, "pair": true, "blend": 0.02, "rough": 0.45, "paint2": OLD_BONE})
	s.eye(Vector3(0.135, 0.92, 0.59), Vector3(1, 0.4, -0.9), 0.03, 0.015)
	var front := _leg(s, [Vector3(0.17, 0.6, 0.2), Vector3(0.18, 0.32, 0.21), Vector3(0.18, 0.09, 0.2)], [0.135, 0.105, 0.1], wool, dark, 0.34, 0.0, 0.45, 0.4)
	var hind := _leg(s, [Vector3(0.17, 0.58, -0.36), Vector3(0.18, 0.32, -0.36), Vector3(0.18, 0.09, -0.38)], [0.145, 0.105, 0.1], wool, dark, 0.34, HALF, 0.45, 0.4)
	for leg: Array in [[front + 2, 0.2], [hind + 2, -0.38]]:
		for i in 3:
			s.ball(Vector3(0.18 + (i - 1) * 0.058, 0.035, float(leg[1]) + 0.085), Vector3(0.03, 0.034, 0.026), OLD_BONE, {"joint": leg[0], "pair": true, "blend": 0.008})
	return {"s": s, "cell": 0.018, "gait": Vector4(0.03, 2, 0.04, 0.03), "step": 0.8, "height": 1.2, "face": Vector3(0, 0.8, 0.6), "size": 0.85, "from": Vector3(0.7, 0.3, 1.0), "grain": Vector3(14, 3, 14), "relief": 0.02}


## A drowned bell that drifts through the air, with a light in it and a train of tendrils.
func jelly() -> Dictionary:
	var s := Sculptor.new()
	var bell := Color(0.35, 0.33, 0.37)
	var deep := Color(0.19, 0.165, 0.21)
	s.ball(Vector3(0, 0.86, 0), Vector3(0.27, 0.24, 0.27), bell, {"rough": 0.3, "rim": Color(deep, 0.7)})
	s.ball(Vector3(0, 0.7, 0), Vector3(0.225, 0.17, 0.225), PIT.lightened(0.05), {"carve": true, "blend": 0.03})
	for i in 10:  # ribs down to a frilled edge
		var a := TAU * i / 10.0 + 0.3
		var out := Vector3(sin(a), 0, cos(a))
		s.limb([Vector3(0, 1.095, 0) + out * 0.04, Vector3(0, 1.0, 0) + out * 0.2, Vector3(0, 0.84, 0) + out * 0.272, Vector3(0, 0.71, 0) + out * 0.262], [0.012, 0.02, 0.024, 0.036], deep, {"blend": 0.025, "rough": 0.3})
	s.ball(Vector3(0, 0.83, 0.02), Vector3(0.115, 0.1, 0.115), EMBER, {"heat": 1.5, "blend": 0.01})
	s.eye(Vector3(0.09, 0.87, 0.252), Vector3(1, 0.5, -0.4), 0.05, 0.022)
	for i in 5:  # thick arms in the middle, frayed
		var a := TAU * i / 5.0 + 0.2
		var out := Vector3(sin(a), 0, cos(a)) * 0.07
		var top := s.joint(Vector3(0, 0.74, 0) + out, 0, Vector3(cos(a), 0, -sin(a)), 0.13, i * 1.3, {"soft": 0.12, "limp": 0.4})
		var end := s.joint(Vector3(0, 0.46, -0.05) + out * 1.4, top, Vector3(cos(a), 0, -sin(a)), 0.25, i * 1.3 - 0.9, {"soft": 0.12, "limp": 0.4})
		s.limb([Vector3(0, 0.78, 0) + out, Vector3(0, 0.6, -0.02) + out * 1.5, Vector3(0, 0.46, -0.05) + out * 1.4], [0.045, 0.05, 0.034], bell.darkened(0.2), {"joint": top, "blend": 0.03, "rough": 0.4})
		s.limb([Vector3(0, 0.46, -0.05) + out * 1.4, Vector3(0, 0.27, -0.11) + out * 1.9, Vector3(0, 0.08, -0.2) + out * 1.3], [0.034, 0.03, 0.008], bell.darkened(0.2), {"joint": end, "blend": 0.015, "paint2": deep, "rough": 0.4})
	for i in 9:  # and thin ones round the edge
		var a := TAU * (i + 0.5) / 9.0
		var out := Vector3(sin(a), 0, cos(a))
		var j := s.joint(Vector3(0, 0.7, 0) + out * 0.245, 0, Vector3(cos(a), 0, -sin(a)), 0.2, i * 0.9, {"soft": 0.2, "limp": 0.5})
		s.limb([Vector3(0, 0.71, 0) + out * 0.25, Vector3(0, 0.5, -0.03) + out * 0.29, Vector3(0, 0.3, -0.1) + out * 0.24, Vector3(0, 0.12 + 0.05 * (i % 3), -0.18) + out * 0.27], [0.018, 0.015, 0.014, 0.007], deep, {"joint": j, "blend": 0.02, "rough": 0.4})
	return {"s": s, "death": Vector3(0.3, 0.02, 0.8), "cell": 0.0145, "gait": Vector4(0.07, 1, 0.05, 0.06), "step": 2.4, "height": 1.1, "fly": 0.22, "face": Vector3(0, 0.76, 0), "size": 0.72, "grain": Vector3(4, 3, 4), "relief": 0.005}


## A beetle as big as a cart: a black dome and a horn like a plough.
func beetle() -> Dictionary:
	var s := Sculptor.new()
	var shell := Color(0.165, 0.14, 0.15)
	var edge := Color(0.36, 0.27, 0.19)
	s.ball(Vector3(0, 0.33, -0.08), Vector3(0.3, 0.15, 0.4), RUST)
	s.ball(Vector3(0.075, 0.45, -0.17), Vector3(0.265, 0.27, 0.4), shell, {"pair": true, "blend": 0.004, "rough": 0.28, "tilt": Vector3(0, 0, -6), "rim": Color(edge, 0.55)})
	for i in 4:  # grooves along the wing cases
		var x := 0.07 + i * 0.075
		var pts := []
		for k in 7:
			var z := 0.12 - k * 0.105
			pts.append(Vector3(x, 0.45 + 0.272 * sqrt(maxf(1.0 - pow((x - 0.075) / 0.265, 2) - pow((z + 0.17) / 0.4, 2), 0.02)), z))
		s.limb(pts, [0.006, 0.011, 0.012, 0.012, 0.012, 0.01, 0.006], edge.darkened(0.25), {"pair": true, "blend": 0.012, "rough": 0.35})
	s.ball(Vector3(0, 0.43, 0.24), Vector3(0.285, 0.2, 0.16), shell.lightened(0.04), {"blend": 0.004, "rough": 0.28, "rim": Color(edge, 0.7)})  # the collar
	s.horn(Vector3(0, 0.6, 0.27), Vector3(0, 0.75, 1), Vector3(0, -1.3, 0.4), 0.3, 0.055, shell, {"blend": 0.05, "steps": 4, "rough": 0.3, "paint2": edge})
	s.horn(Vector3(0.17, 0.55, 0.27), Vector3(0.7, 0.6, 1), Vector3(-0.4, -0.5, 0.4), 0.15, 0.036, shell, {"pair": true, "blend": 0.03, "steps": 3, "rough": 0.3, "paint2": edge})
	var head := s.joint(Vector3(0, 0.34, 0.36), 0, Vector3.RIGHT, 0.09, 0.4, {"soft": 0.05, "cycles": 2})
	s.ball(Vector3(0, 0.33, 0.44), Vector3(0.15, 0.11, 0.13), shell, {"joint": head, "blend": 0.02, "rough": 0.32})
	s.limb([Vector3(0, 0.36, 0.52), Vector3(0, 0.4, 0.68), Vector3(0, 0.54, 0.8), Vector3(0, 0.72, 0.83)], [0.07, 0.052, 0.045, 0.03], shell, {"joint": head, "blend": 0.05, "rough": 0.3, "paint2": edge})
	s.horn(Vector3(0.0, 0.7, 0.83), Vector3(1, 0.9, 0.1), Vector3(-0.4, 0.8, 0), 0.17, 0.03, edge, {"joint": head, "pair": true, "blend": 0.015, "steps": 3, "rough": 0.35})
	s.horn(Vector3(0.06, 0.27, 0.53), Vector3(0.7, -0.1, 1), Vector3(-1.8, 0, 0.3), 0.15, 0.026, OLD_BONE, {"joint": head, "pair": true, "blend": 0.012, "steps": 3})
	s.eye(Vector3(0.125, 0.355, 0.51), Vector3(1, 0.3, -0.9), 0.032, 0.017)
	for i in 3:
		var z := 0.24 - i * 0.24
		var lean := (1 - i) * 0.12
		var at := HALF * (i % 2)
		var hip := s.joint(Vector3(0.22, 0.27, z), 0, Vector3.UP, 0.33, at, {"pair": HALF, "soft": 0.05, "limp": (1 - i) * 0.4})
		var knee := s.joint(Vector3(0.44, 0.36, z + lean * 0.6), hip, Vector3.BACK, 0.0, at + HALF, {"pair": HALF, "lift": 0.35, "soft": 0.03, "limp": -1.0})
		s.limb([Vector3(0.2, 0.27, z), Vector3(0.44, 0.36, z + lean * 0.6)], [0.06, 0.052], shell, {"joint": hip, "pair": true, "blend": 0.03, "rough": 0.35})
		s.limb([Vector3(0.44, 0.36, z + lean * 0.6), Vector3(0.53, 0.17, z + lean * 1.1), Vector3(0.58, 0.0, z + lean * 1.6)], [0.05, 0.038, 0.012], shell, {"joint": knee, "pair": true, "blend": 0.015, "rough": 0.35, "paint2": edge})
		for k in 2:
			s.horn(Vector3(0.485 + k * 0.045, 0.27 - k * 0.1, z + lean * (0.9 + 0.3 * k)), Vector3(1, 0.2, 0), Vector3(0, 0.3, 0), 0.06, 0.016, edge, {"joint": knee, "pair": true, "blend": 0.01, "steps": 1})
	return {"s": s, "death": Vector3(0.15, 0.0, 0.4), "cell": 0.0165, "gait": Vector4(0.012, 2, 0.03, 0.02), "step": 0.6, "height": 0.8, "face": Vector3(0, 0.44, 0.35), "size": 0.95, "from": Vector3(0.65, 0.5, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.004}


## A spider with a skull drawn on its back.
func spider() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.18, 0.15, 0.145)
	var hair := Color(0.29, 0.235, 0.205)
	s.ball(Vector3(0, 0.46, -0.33), Vector3(0.235, 0.21, 0.29), hide, {"tilt": Vector3(16, 0, 0), "rough": 0.7})
	s.ball(Vector3(0, 0.34, 0.06), Vector3(0.14, 0.1, 0.17), hide, {"blend": 0.03})
	s.ball(Vector3(0, 0.37, 0.18), Vector3(0.105, 0.085, 0.09), hair, {"blend": 0.04})
	for i in 13:  # bristles over its back
		var a := (i - 6) * 0.24
		for k in 2:
			s.horn(Vector3(sin(a) * 0.21, 0.47 + cos(a) * 0.18, -0.27 - k * 0.17), Vector3(sin(a), cos(a) * 0.9, -0.9), Vector3(0, 0, -0.5), 0.12, 0.018, hair, {"blend": 0.014, "steps": 1})
	s.horn(Vector3(0.036, 0.36, -0.6), Vector3(0.3, -0.1, -1), Vector3(0, 0.4, 0), 0.09, 0.024, hair, {"pair": true, "blend": 0.015, "steps": 2})
	s.limb([Vector3(0.045, 0.35, 0.24), Vector3(0.06, 0.29, 0.31)], [0.046, 0.04], hair, {"pair": true, "blend": 0.015})
	s.horn(Vector3(0.06, 0.28, 0.315), Vector3(0.1, -1, 0.4), Vector3(-0.3, 0, -0.8), 0.17, 0.026, BONE, {"pair": true, "blend": 0.01, "steps": 3, "rough": 0.4})
	s.eye(Vector3(0.036, 0.415, 0.255), Vector3(1, 0.3, -0.4), 0.03, 0.021)
	for i in 4:
		var z := 0.17 - i * 0.075
		var way := Vector3(1, 0, [0.95, 0.32, -0.32, -0.95][i]).normalized()
		var at := HALF * (i % 2)
		var hip := s.joint(Vector3(0.1, 0.34, z), 0, Vector3.UP, 0.26, at, {"pair": HALF, "soft": 0.05, "limp": 0.2})
		var knee := s.joint(Vector3(0.1, 0.62, z) + way * 0.27, hip, Vector3(-way.z, 0, way.x), 0.0, at + HALF, {"pair": HALF, "lift": -0.25, "soft": 0.03, "limp": 1.1})
		s.limb([Vector3(0.09, 0.34, z), Vector3(0.1, 0.5, z) + way * 0.13, Vector3(0.1, 0.62, z) + way * 0.27], [0.036, 0.034, 0.029], hair, {"joint": hip, "pair": true, "blend": 0.025})
		s.limb([Vector3(0.1, 0.62, z) + way * 0.27, Vector3(0.1, 0.36, z) + way * 0.45, Vector3(0.1, 0.0, z) + way * 0.56], [0.03, 0.023, 0.006], hide, {"joint": knee, "pair": true, "blend": 0.012, "paint2": OLD_BONE})
		s.horn(Vector3(0.1, 0.61, z) + way * 0.27, Vector3(0, 1, 0) + way * 0.4, Vector3.ZERO, 0.07, 0.016, hair, {"joint": hip, "pair": true, "blend": 0.012, "steps": 1})
	s.tone = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if p.z > -0.1 or n.y < 0.2 or c.r > 0.25:
			return c
		var q := Vector2(absf(p.x), p.z + 0.32)
		var skull := smoothstep(0.115, 0.095, Vector2(q.x, q.y * 0.8).length())
		skull *= smoothstep(0.028, 0.04, q.distance_to(Vector2(0.046, 0.02)))
		return c.lerp(Color(0.56, 0.48, 0.38), skull * 0.85)
	return {"s": s, "death": Vector3(0.1, 0.0, 0.45), "cell": 0.0145, "gait": Vector4(0.015, 2, 0.025, 0.02), "step": 0.75, "height": 0.75, "face": Vector3(0, 0.38, 0.05), "size": 0.85, "from": Vector3(0.45, 0.8, 1.0), "grain": Vector3(8, 8, 8), "relief": 0.008}


## Somebody who should be under the ground: grey-green, in rags, arms out, its head on one side.
func zombie() -> Dictionary:
	var s := Sculptor.new()
	var rags := Color(0.22, 0.19, 0.175)
	var cloth := Color(0.2, 0.225, 0.25)
	s.ball(Vector3(0, 0.55, -0.02), Vector3(0.105, 0.085, 0.08), rags)
	s.limb([Vector3(0, 0.55, -0.02), Vector3(0.01, 0.7, 0.01), Vector3(0, 0.84, 0.05)], [0.09, 0.085, 0.115], ROT, {"blend": 0.05})
	s.ball(Vector3(0, 0.83, 0.045), Vector3(0.155, 0.1, 0.095), ROT, {"blend": 0.05})
	s.cloak(Vector3(0, 0.89, 0.02), Vector3(0.01, 0.52, 0.0), 0.13, 0.145, cloth, {"paint2": rags, "folds": 5, "fold": 0.08, "ragged": 0.55, "blend": 0.012, "rough": 0.95})
	s.ball(Vector3(0.05, 0.73, 0.15), Vector3(0.075, 0.1, 0.075), PIT, {"carve": true, "blend": 0.015})  # a hole in its side, with the ribs in it
	for i in 3:
		s.limb([Vector3(-0.02, 0.795 - i * 0.045, 0.11), Vector3(0.06, 0.79 - i * 0.048, 0.12), Vector3(0.125, 0.8 - i * 0.045, 0.06)], [0.012, 0.014, 0.01], BONE, {"blend": 0.006, "rough": 0.6})
	var head := s.joint(Vector3(0, 0.9, 0.06), 0, Vector3.BACK, 0.16, 0.6, {"soft": 0.05, "limp": 0.7})
	s.limb([Vector3(0, 0.88, 0.05), Vector3(0.02, 0.98, 0.1)], [0.055, 0.045], ROT, {"joint": head, "blend": 0.03})
	s.ball(Vector3(0.03, 1.05, 0.12), Vector3(0.088, 0.105, 0.1), ROT.lightened(0.06), {"joint": head, "blend": 0.03, "tilt": Vector3(10, 0, -16)})
	s.ball(Vector3(0.075, 1.045, 0.205), Vector3(0.026, 0.024, 0.03), PIT, {"joint": head, "carve": true, "blend": 0.01})
	s.ball(Vector3(0.0, 1.065, 0.213), Vector3(0.026, 0.024, 0.03), PIT, {"joint": head, "carve": true, "blend": 0.01})
	s.ball(Vector3(-0.022, 1.108, 0.105), Vector3(0.062, 0.058, 0.075), OLD_BONE, {"joint": head, "blend": 0.004, "rough": 0.6})  # its skull shows
	s.eye(Vector3(0.037, 1.056, 0.192), Vector3(1, 0.0, -0.3), 0.02, 0.014)
	for i in 6:  # what is left of its hair
		s.horn(Vector3(0.05 + 0.02 * (i % 3), 1.12 - 0.01 * i, 0.09 - i * 0.02), Vector3(0.6, 0.1, -0.5), Vector3(0, -1.5, 0), 0.13, 0.017, rags, {"joint": head, "blend": 0.01, "steps": 3})
	var jaw := s.joint(Vector3(0.02, 0.99, 0.11), head, Vector3.RIGHT, 0.1, 0.2, {"soft": 0.02, "limp": 0.3})
	s.ball(Vector3(0.005, 0.945, 0.175), Vector3(0.05, 0.03, 0.055), ROT.darkened(0.15), {"joint": jaw, "blend": 0.015, "tilt": Vector3(24, 0, -16)})
	for i in 4:
		s.horn(Vector3(-0.02 + i * 0.016, 0.955 - i * 0.003, 0.215), Vector3(0, 1, 0), Vector3.ZERO, 0.025, 0.008, BONE, {"joint": jaw, "blend": 0.003, "steps": 1})
	var arm := s.joint(Vector3(0.16, 0.84, 0.05), 0, Vector3.RIGHT, 0.14, 0.4, {"pair": 1.8, "soft": 0.05, "limp": 0.9})
	s.limb([Vector3(0.145, 0.85, 0.04), Vector3(0.19, 0.76, 0.2)], [0.058, 0.044], cloth, {"joint": arm, "pair": true, "blend": 0.03})
	s.limb([Vector3(0.19, 0.76, 0.2), Vector3(0.165, 0.79, 0.41)], [0.036, 0.026], ROT, {"joint": arm, "pair": true, "blend": 0.015})
	s.horn(Vector3(0.19, 0.735, 0.19), Vector3(0, -1, 0.1), Vector3.ZERO, 0.11, 0.04, cloth, {"joint": arm, "pair": true, "blend": 0.02, "steps": 2, "flat": Vector3.RIGHT, "thin": 0.35})
	_hand(s, Vector3(0.163, 0.79, 0.44), Vector3(0, 0.1, 1), arm, 0.032, ROT, OLD_BONE)
	var leg := _stride(s, Vector3(0.065, 0.52, -0.02), Vector3(0.075, 0.29, 0.03), Vector3(0.08, 0.06, -0.03), [0.07, 0.05, 0.036], rags, 0.42, Vector3(0.042, 0.032, 0.075), 0.45)
	for i in 4:  # torn trousers
		s.horn(Vector3(0.075 + (i % 2) * 0.02 - 0.01, 0.17, 0.02 - i * 0.022), Vector3((i % 2) - 0.5, -1, 0), Vector3.ZERO, 0.09, 0.028, rags.lightened(0.05), {"joint": leg + 2, "pair": true, "blend": 0.015, "steps": 1})
	return {"s": s, "death": Vector3(1.35, 0.06, 0.05), "cell": 0.0125, "gait": Vector4(0.02, 2, 0.09, 0.05), "step": 0.55, "height": 1.15, "face": Vector3(0.01, 0.98, 0.1), "size": 0.42, "from": Vector3(0.35, 0.15, 1.0), "grain": Vector3(9, 7, 9), "relief": 0.007}


## A hill of fat and muscle that drags a tree along for a club.
func ogre() -> Dictionary:
	var s := Sculptor.new()
	var skin := Color(0.42, 0.335, 0.265)
	var dark := Color(0.27, 0.205, 0.165)
	s.ball(Vector3(0, 0.6, 0.05), Vector3(0.285, 0.27, 0.27), skin)
	s.ball(Vector3(0, 0.88, -0.02), Vector3(0.27, 0.18, 0.19), skin, {"blend": 0.12})
	s.ball(Vector3(0.12, 0.88, 0.115), Vector3(0.12, 0.085, 0.07), skin, {"pair": true, "blend": 0.05})
	s.ball(Vector3(0, 0.56, 0.32), Vector3(0.022, 0.026, 0.02), dark, {"carve": true, "blend": 0.02})
	s.cloak(Vector3(0, 0.5, 0.02), Vector3(0, 0.23, 0.02), 0.275, 0.27, RUST, {"folds": 7, "fold": 0.07, "ragged": 0.45, "blend": 0.015, "paint2": dark})
	s.limb([Vector3(0.0, 0.47, 0.3), Vector3(0.2, 0.48, 0.22), Vector3(0.285, 0.5, 0.0), Vector3(0.2, 0.5, -0.2), Vector3(0, 0.5, -0.24)], [0.036, 0.034, 0.034, 0.034, 0.034], dark, {"pair": true, "blend": 0.012})
	s.ball(Vector3(0, 0.46, 0.33), Vector3(0.055, 0.055, 0.026), Color(0.33, 0.25, 0.15), {"blend": 0.008, "rough": 0.4})  # a buckle
	var head := s.joint(Vector3(0, 1.0, 0.06), 0, Vector3.UP, 0.13, 0.4, {"soft": 0.05, "limp": 0.5})
	s.ball(Vector3(0, 1.05, 0.11), Vector3(0.12, 0.115, 0.12), skin, {"joint": head, "blend": 0.05})
	s.ball(Vector3(0, 0.985, 0.18), Vector3(0.115, 0.065, 0.085), skin, {"joint": head, "blend": 0.035})  # the jaw
	s.ball(Vector3(0, 1.095, 0.205), Vector3(0.095, 0.026, 0.04), skin.darkened(0.15), {"joint": head, "blend": 0.02})
	s.ball(Vector3(0, 1.045, 0.24), Vector3(0.036, 0.034, 0.035), skin, {"joint": head, "blend": 0.015})
	s.horn(Vector3(0.062, 0.995, 0.245), Vector3(0.25, 1, 0.4), Vector3(-0.1, 0.3, -0.5), 0.1, 0.021, BONE, {"joint": head, "pair": true, "blend": 0.008, "steps": 3, "rough": 0.45})
	s.horn(Vector3(0.11, 1.05, 0.08), Vector3(1, 0.3, -0.5), Vector3(0, 0.4, 0), 0.13, 0.034, skin, {"joint": head, "pair": true, "blend": 0.02, "steps": 2, "flat": Vector3(0, 0.3, 1), "thin": 0.4})
	s.horn(Vector3(0, 1.15, 0.06), Vector3(0, 1, -0.4), Vector3(0, -1.4, -1), 0.22, 0.036, dark, {"joint": head, "blend": 0.02, "steps": 4})
	s.eye(Vector3(0.05, 1.068, 0.222), Vector3(1, 0.35, -0.4), 0.025, 0.013)
	var arm := s.joint(Vector3(0.27, 0.93, -0.01), 0, Vector3.RIGHT, -0.26, HALF, {"pair": HALF, "soft": 0.06, "limp": 0.6})
	s.ball(Vector3(0.275, 0.93, -0.01), Vector3(0.125, 0.12, 0.125), skin, {"joint": arm, "pair": true, "blend": 0.07})
	s.limb([Vector3(0.29, 0.91, 0), Vector3(0.4, 0.67, 0.03), Vector3(0.4, 0.42, 0.14)], [0.105, 0.085, 0.08], skin, {"joint": arm, "pair": true, "blend": 0.04})
	s.limb([Vector3(0.4, 0.56, 0.08), Vector3(0.4, 0.46, 0.125)], [0.097, 0.095], RUST, {"joint": arm, "pair": true, "blend": 0.01})
	s.ball(Vector3(0.4, 0.37, 0.17), Vector3(0.085, 0.08, 0.09), skin, {"joint": arm, "pair": true, "blend": 0.03})
	var right := arm + 1
	s.limb([Vector3(-0.4, 0.38, 0.05), Vector3(-0.42, 0.42, 0.35), Vector3(-0.44, 0.5, 0.62), Vector3(-0.45, 0.55, 0.76)], [0.034, 0.045, 0.095, 0.075], Color(0.29, 0.22, 0.16), {"joint": right, "blend": 0.01})
	for i in 9:
		var a := i * 2.4
		s.horn(Vector3(-0.44, 0.475 + 0.012 * i, 0.5 + 0.028 * i) + Vector3(sin(a), cos(a), 0) * 0.07, Vector3(sin(a), cos(a), 0.2), Vector3.ZERO, 0.1, 0.022, OLD_BONE, {"joint": right, "blend": 0.008, "steps": 1})
	var leg := _stride(s, Vector3(0.14, 0.42, 0.0), Vector3(0.17, 0.24, 0.05), Vector3(0.17, 0.08, 0.0), [0.13, 0.105, 0.085], skin, 0.36, Vector3(0.095, 0.05, 0.13), 0.4)
	_claws(s, Vector3(0.17, 0.035, 0.17), 4, 0.042, 0.05, 0.02, leg + 2, OLD_BONE)
	return {"s": s, "cell": 0.0165, "gait": Vector4(0.03, 2, 0.09, 0.03), "step": 0.62, "height": 1.2, "face": Vector3(0, 0.98, 0.1), "size": 0.62, "from": Vector3(0.35, 0.15, 1.0), "grain": Vector3(5, 5, 5), "relief": 0.009}


## A mantis: thin as a shadow, with its scythes folded before it.
func mantis() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.255, 0.265, 0.225)
	var dark := Color(0.15, 0.155, 0.145)
	s.limb([Vector3(0, 0.44, 0.02), Vector3(0, 0.46, -0.25), Vector3(0, 0.36, -0.58)], [0.07, 0.095, 0.025], hide, {"blend": 0.03, "paint2": dark})
	for x: float in [0.035, 0.07]:  # folded wings
		s.limb([Vector3(x * 0.8, 0.52, 0.02), Vector3(x * 1.7, 0.53, -0.32), Vector3(x * 0.9, 0.42, -0.78)], [0.03, 0.075, 0.01], dark.lerp(hide, x * 6.0), {"pair": true, "blend": 0.008, "flat": Vector3(0.45, 1, 0), "thin": 0.2, "rough": 0.4})
	var chest := s.joint(Vector3(0, 0.45, 0.06), 0, Vector3.RIGHT, 0.06, 0.0, {"soft": 0.1, "cycles": 2, "limp": 0.5})
	s.limb([Vector3(0, 0.44, 0.03), Vector3(0, 0.66, 0.17), Vector3(0, 0.92, 0.26)], [0.062, 0.044, 0.05], hide, {"joint": chest, "blend": 0.05})
	for i in 5:
		s.horn(Vector3(0, 0.58 + i * 0.07, 0.085 + i * 0.03), Vector3(0, 0.7, -1), Vector3(0, 0.4, 0), 0.08, 0.017, OLD_BONE, {"joint": chest, "blend": 0.012, "steps": 1})
	var head := s.joint(Vector3(0, 0.95, 0.27), chest, Vector3.UP, 0.22, 0.7, {"soft": 0.04, "limp": 0.5})
	s.ball(Vector3(0, 0.985, 0.3), Vector3(0.105, 0.05, 0.055), hide, {"joint": head, "blend": 0.03})
	s.limb([Vector3(0, 0.98, 0.31), Vector3(0, 0.87, 0.375)], [0.058, 0.02], hide, {"joint": head, "blend": 0.03, "paint2": OLD_BONE})
	s.ball(Vector3(0.1, 1.0, 0.31), Vector3(0.04, 0.05, 0.045), dark, {"joint": head, "pair": true, "blend": 0.008, "rough": 0.2, "tilt": Vector3(0, 0, -30)})
	s.eye(Vector3(0.108, 1.0, 0.348), Vector3(1, 0.9, -0.6), 0.03, 0.017)
	s.horn(Vector3(0.012, 0.87, 0.375), Vector3(0.7, -1, 0.5), Vector3(-1.5, 0, 0), 0.07, 0.012, BONE, {"joint": head, "pair": true, "blend": 0.006, "steps": 2})
	s.horn(Vector3(0.03, 1.03, 0.31), Vector3(0.5, 1, 0.3), Vector3(0.5, -1.2, -1.2), 0.36, 0.011, dark, {"joint": head, "pair": true, "blend": 0.008, "steps": 5})
	var arm := s.joint(Vector3(0.05, 0.85, 0.25), chest, Vector3.RIGHT, 0.12, 0.5, {"pair": 0.9, "soft": 0.04, "limp": 0.9})
	s.limb([Vector3(0.04, 0.86, 0.24), Vector3(0.13, 0.72, 0.36)], [0.034, 0.03], hide, {"joint": arm, "pair": true, "blend": 0.02})
	s.limb([Vector3(0.13, 0.72, 0.36), Vector3(0.15, 0.94, 0.56)], [0.034, 0.03], hide, {"joint": arm, "pair": true, "blend": 0.015})
	s.limb([Vector3(0.15, 0.94, 0.56), Vector3(0.145, 0.8, 0.66), Vector3(0.12, 0.6, 0.6), Vector3(0.11, 0.5, 0.46)], [0.032, 0.036, 0.026, 0.004], OLD_BONE, {"joint": arm, "pair": true, "blend": 0.012, "flat": Vector3.RIGHT, "thin": 0.45, "rough": 0.4, "paint2": BONE})
	for i in 5:
		s.horn(Vector3(0.135 + 0.003 * i, 0.75 + i * 0.038, 0.395 + i * 0.034), Vector3(-0.2, -0.5, 1), Vector3.ZERO, 0.055, 0.012, BONE, {"joint": arm, "pair": true, "blend": 0.006, "steps": 1})
	for i in 2:
		var z := 0.02 - i * 0.15
		var lean := 0.24 - i * 0.5
		var hip := s.joint(Vector3(0.05, 0.43, z), 0, Vector3.UP, 0.34, HALF * i, {"pair": HALF, "soft": 0.04, "limp": 0.3})
		var knee := s.joint(Vector3(0.24, 0.6, z + lean * 0.5), hip, Vector3.BACK, 0.0, HALF * (i + 1), {"pair": HALF, "lift": 0.3, "soft": 0.03, "limp": -1.0})
		s.limb([Vector3(0.05, 0.43, z), Vector3(0.24, 0.6, z + lean * 0.5)], [0.026, 0.02], hide, {"joint": hip, "pair": true, "blend": 0.02})
		s.limb([Vector3(0.24, 0.6, z + lean * 0.5), Vector3(0.32, 0.3, z + lean * 0.9), Vector3(0.38, 0.0, z + lean * 1.2)], [0.02, 0.015, 0.008], dark, {"joint": knee, "pair": true, "blend": 0.01, "paint2": OLD_BONE})
	return {"s": s, "death": Vector3(1.2, 0.08, 0.1), "cell": 0.0125, "gait": Vector4(0.02, 2, 0.04, 0.03), "step": 0.8, "height": 1.15, "face": Vector3(0, 0.88, 0.32), "size": 0.48, "from": Vector3(0.4, 0.2, 1.0), "grain": Vector3(7, 5, 7), "relief": 0.005}


## All mouth: a worm that ploughs along with its rings of teeth open.
func worm() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.36, 0.25, 0.22)
	var ring := Color(0.24, 0.165, 0.15)
	var path := [Vector3(0, 0.62, 0.4), Vector3(0, 0.5, 0.22), Vector3(0, 0.3, 0.06), Vector3(0, 0.19, -0.16), Vector3(0, 0.17, -0.42), Vector3(0, 0.13, -0.68), Vector3(0, 0.07, -0.95)]
	var thick := [0.2, 0.19, 0.185, 0.18, 0.16, 0.12, 0.03]
	var neck := s.joint(path[2], 0, Vector3.RIGHT, 0.08, 0.0, {"soft": 0.12, "limp": 0.4})
	var head := s.joint(path[1], neck, Vector3.UP, 0.14, 0.9, {"soft": 0.12, "limp": 0.4})
	var tail := s.joint(path[4], 0, Vector3.UP, 0.2, -0.8, {"soft": 0.14, "limp": 0.3})
	var tip := s.joint(path[5], tail, Vector3.UP, 0.32, -1.8, {"soft": 0.12, "limp": 0.3})
	var on := [head, neck, 0, 0, tail, tip]
	for i in 6:
		s.limb([path[i], path[i + 1]], [thick[i], thick[i + 1]], hide, {"joint": on[i], "blend": 0.04})
	for i in 26:
		var u := i / 25.0 * 5.9
		var k := int(u)
		var at: Vector3 = (path[k] as Vector3).lerp(path[k + 1], u - k)
		var along: Vector3 = ((path[k + 1] as Vector3) - (path[k] as Vector3)).normalized()
		var r := lerpf(thick[k], thick[k + 1], u - k)
		var up: Vector3 = along.cross(Vector3.RIGHT).normalized()
		var hoop := []
		for a in 9:
			var w := (a - 4) * 0.52
			hoop.append(at + (Vector3.RIGHT * sin(w) - up * cos(w) * signf(up.y) * -1.0) * r * 1.01)
		s.limb(hoop, [0.01, 0.018, 0.022, 0.024, 0.025, 0.024, 0.022, 0.018, 0.01], ring, {"joint": on[k], "blend": 0.02})
		if i % 2 == 0 and i > 1:
			s.horn(at + (Vector3.RIGHT * 0.8 + up * signf(up.y) * 0.6) * r, Vector3(0.8, 0.6, -0.6), Vector3(0, 0, -0.6), 0.09, 0.02, OLD_BONE, {"joint": on[k], "pair": true, "blend": 0.012, "steps": 2})
	var look := Vector3(0, 0.42, 0.9).normalized()
	var tall := Vector3(0, 0.9, -0.42).normalized()
	s.ball(path[0] + look * 0.03, Vector3(0.225, 0.225, 0.14), hide, {"joint": on[0], "blend": 0.05, "tilt": Vector3(-25, 0, 0)})
	s.ball(path[0] + look * 0.15, Vector3(0.165, 0.165, 0.17), Color(0.2, 0.05, 0.04), {"joint": on[0], "carve": true, "blend": 0.02, "tilt": Vector3(-25, 0, 0)})
	s.ball(path[0] - look * 0.0, Vector3(0.09, 0.09, 0.04), EMBER, {"joint": on[0], "heat": 1.3, "blend": 0.02, "tilt": Vector3(-25, 0, 0)})
	for row in 2:
		var count := 14 - row * 4
		for i in count:
			var a := TAU * i / count + row * 0.2
			var out := Vector3.RIGHT * sin(a) + tall * cos(a)
			s.horn(path[0] + look * (0.12 - row * 0.06) + out * (0.175 - row * 0.035), look * 1.0 - out * 0.35, -out * 1.3, 0.13 - row * 0.03, 0.022, BONE, {"joint": on[0], "blend": 0.008, "steps": 3, "rough": 0.45})
	s.eye(Vector3(0.175, 0.77, 0.4), Vector3(1, -0.6, -0.2), 0.03, 0.015)
	return {"s": s, "death": Vector3(0.6, 0.02, 0.4), "cell": 0.0155, "gait": Vector4(0.03, 2, 0.03, 0.03), "step": 0.7, "height": 0.85, "face": Vector3(0, 0.62, 0.42), "size": 0.62, "from": Vector3(0.35, 0.35, 1.0), "grain": Vector3(5, 5, 5), "relief": 0.009}


## A scorpion like a siege engine: two shears before it, and a sting over its back with fire in it.
func scorpion() -> Dictionary:
	var s := Sculptor.new()
	var shell := Color(0.19, 0.155, 0.145)
	var edge := Color(0.33, 0.24, 0.18)
	s.ball(Vector3(0, 0.36, -0.1), Vector3(0.24, 0.12, 0.42), RUST, {"heat": 0.7})
	for i in 7:  # plates, each laid over the next
		var u := i / 6.0
		s.ball(Vector3(0, 0.43 - 0.03 * u, 0.24 - i * 0.115), Vector3(0.29 - 0.13 * u * u, 0.13 - 0.03 * u, 0.1), shell, {"tilt": Vector3(16, 0, 0), "blend": 0.005, "rough": 0.38, "rim": Color(edge, 0.7)})
		s.horn(Vector3(0.26 - 0.12 * u * u, 0.42 - 0.03 * u, 0.22 - i * 0.115), Vector3(1, 0.35, -0.7), Vector3(0, 0.2, -0.4), 0.13 - 0.05 * u, 0.034, edge, {"pair": true, "blend": 0.015, "steps": 2, "rough": 0.4})
	s.ball(Vector3(0, 0.42, 0.33), Vector3(0.22, 0.115, 0.15), shell, {"blend": 0.01, "rough": 0.38, "rim": Color(edge, 0.7)})
	s.eye(Vector3(0.085, 0.475, 0.44), Vector3(1, 0.4, -0.5), 0.04, 0.02)
	s.horn(Vector3(0.06, 0.35, 0.45), Vector3(0.6, -0.3, 1), Vector3(-2, 0, 0), 0.13, 0.035, OLD_BONE, {"pair": true, "blend": 0.015, "steps": 3})
	# The tail: up from behind and forward over it, a joint for every other link.
	var links := [Vector3(0, 0.38, -0.5), Vector3(0, 0.5, -0.74), Vector3(0, 0.75, -0.88), Vector3(0, 1.02, -0.86), Vector3(0, 1.24, -0.7), Vector3(0, 1.34, -0.46), Vector3(0, 1.3, -0.24)]
	var low := s.joint(links[0], 0, Vector3.RIGHT, 0.06, 0.0, {"soft": 0.08, "cycles": 2, "limp": -0.5})
	var mid := s.joint(links[2], low, Vector3.RIGHT, 0.08, 0.7, {"soft": 0.08, "cycles": 2, "limp": -0.6})
	var high := s.joint(links[4], mid, Vector3.RIGHT, 0.1, 1.4, {"soft": 0.08, "cycles": 2, "limp": -0.4})
	for i in 6:
		var on: int = [low, low, mid, mid, high, high][i]
		var a: Vector3 = links[i]
		var b: Vector3 = links[i + 1]
		var r := 0.105 - i * 0.008
		s.limb([a, b], [r * 0.6, r * 0.6], EMBER, {"joint": on, "heat": 1.2, "blend": 0.008})
		s.limb([a.lerp(b, 0.12), a.lerp(b, 0.75)], [r * 0.82, r * 1.1], shell, {"joint": on, "blend": 0.012, "rough": 0.38, "paint2": edge})
	s.ball(Vector3(0, 1.27, -0.14), Vector3(0.105, 0.1, 0.13), EMBER.darkened(0.25), {"joint": high, "heat": 1.1, "blend": 0.02})
	s.horn(Vector3(0, 1.27, -0.04), Vector3(0, -0.1, 1), Vector3(0, -2.0, 0), 0.3, 0.05, shell, {"joint": high, "blend": 0.03, "steps": 5, "rough": 0.35, "paint2": BONE})
	var arm := s.joint(Vector3(0.2, 0.38, 0.34), 0, Vector3.UP, 0.12, 0.0, {"pair": 1.4, "soft": 0.05, "limp": 0.4})
	var claw := s.joint(Vector3(0.44, 0.42, 0.72), arm, Vector3.UP, 0.14, 0.8, {"pair": 1.4, "soft": 0.04, "limp": 0.3})
	s.limb([Vector3(0.18, 0.38, 0.33), Vector3(0.42, 0.44, 0.44), Vector3(0.44, 0.42, 0.7)], [0.065, 0.07, 0.06], shell, {"joint": arm, "pair": true, "blend": 0.03, "rough": 0.38})
	s.ball(Vector3(0.44, 0.42, 0.85), Vector3(0.135, 0.105, 0.17), shell, {"joint": claw, "pair": true, "blend": 0.03, "rough": 0.38, "rim": Color(edge, 0.6)})
	s.horn(Vector3(0.52, 0.42, 0.95), Vector3(0.35, 0.05, 1), Vector3(-1.3, 0, 0.2), 0.36, 0.07, shell, {"joint": claw, "pair": true, "blend": 0.03, "steps": 5, "rough": 0.38, "paint2": OLD_BONE})
	s.horn(Vector3(0.36, 0.42, 0.95), Vector3(-0.45, 0.05, 1), Vector3(1.1, 0, 0.2), 0.3, 0.055, shell, {"joint": claw, "pair": true, "blend": 0.03, "steps": 5, "rough": 0.38, "paint2": OLD_BONE})
	for i in 4:
		var z := 0.2 - i * 0.17
		var lean := 0.12 - i * 0.12
		var at := HALF * (i % 2)
		var hip := s.joint(Vector3(0.2, 0.34, z), 0, Vector3.UP, 0.28, at, {"pair": HALF, "soft": 0.05, "limp": 0.3})
		var knee := s.joint(Vector3(0.48, 0.52, z + lean * 0.7), hip, Vector3.BACK, 0.0, at + HALF, {"pair": HALF, "lift": 0.3, "soft": 0.03, "limp": -1.0})
		s.limb([Vector3(0.18, 0.34, z), Vector3(0.48, 0.52, z + lean * 0.7)], [0.055, 0.042], shell, {"joint": hip, "pair": true, "blend": 0.03, "rough": 0.38})
		s.limb([Vector3(0.48, 0.52, z + lean * 0.7), Vector3(0.62, 0.26, z + lean * 1.2), Vector3(0.7, 0.0, z + lean * 1.6)], [0.042, 0.032, 0.008], shell, {"joint": knee, "pair": true, "blend": 0.015, "rough": 0.38, "paint2": edge})
	return {"s": s, "death": Vector3(0.15, 0.0, 0.4), "cell": 0.0185, "gait": Vector4(0.012, 2, 0.02, 0.02), "step": 0.8, "height": 1.35, "face": Vector3(0, 0.75, 0.2), "size": 1.25, "from": Vector3(0.55, 0.45, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.007}


## Bones that somebody armed: a notched sword, a round shield and a helmet with no face in it.
func skeleton() -> Dictionary:
	var s := Sculptor.new()
	var bone := {"blend": 0.01, "rough": 0.6}
	s.limb([Vector3(0, 0.52, -0.01), Vector3(0, 0.66, -0.035), Vector3(0, 0.88, -0.01)], [0.03, 0.026, 0.028], OLD_BONE, bone)
	for i in 6:
		s.ball(Vector3(0, 0.56 + i * 0.055, -0.05), Vector3(0.026, 0.016, 0.026), BONE, bone)
	s.ball(Vector3(0.05, 0.52, 0.0), Vector3(0.07, 0.055, 0.05), BONE, {"pair": true, "blend": 0.02, "rough": 0.6, "tilt": Vector3(0, 0, 24)})
	for i in 5:
		var y := 0.86 - i * 0.05
		var wide: float = [0.095, 0.118, 0.124, 0.115, 0.095][i]
		s.limb([Vector3(0.015, y, -0.035), Vector3(wide * 0.8, y - 0.005, -0.03), Vector3(wide, y - 0.022, 0.035), Vector3(wide * 0.55, y - 0.045, 0.095), Vector3(0.012, y - 0.04, 0.105)], [0.012, 0.014, 0.014, 0.013, 0.01], BONE, {"pair": true, "blend": 0.008, "rough": 0.6})
	s.limb([Vector3(0, 0.86, 0.09), Vector3(0, 0.67, 0.108)], [0.017, 0.012], OLD_BONE, bone)
	s.limb([Vector3(0.01, 0.89, 0.03), Vector3(0.16, 0.9, 0.0)], [0.016, 0.022], BONE, {"pair": true, "blend": 0.012, "rough": 0.6})
	s.cloak(Vector3(0, 0.53, 0), Vector3(0, 0.26, 0.0), 0.105, 0.125, Color(0.27, 0.11, 0.095), {"folds": 6, "fold": 0.14, "ragged": 0.6, "blend": 0.008, "paint2": RUST, "rough": 0.95})
	s.ball(Vector3(0.17, 0.915, 0), Vector3(0.075, 0.055, 0.075), PLATE, {"pair": true, "blend": 0.006, "rough": 0.42, "rim": Color(RUST, 0.7)})
	var head := s.joint(Vector3(0, 0.93, 0.01), 0, Vector3.UP, 0.12, 0.7, {"soft": 0.03, "limp": 0.6})
	s.limb([Vector3(0, 0.88, -0.01), Vector3(0, 0.99, 0.02)], [0.025, 0.025], OLD_BONE, {"joint": head, "blend": 0.01})
	_skull(s, Vector3(0, 1.055, 0.05), 0.098, head)
	s.ball(Vector3(0, 1.105, 0.035), Vector3(0.106, 0.085, 0.115), PLATE, {"joint": head, "blend": 0.004, "rough": 0.42, "rim": Color(RUST, 0.8), "tilt": Vector3(-8, 0, 0)})
	s.horn(Vector3(0.085, 1.13, 0.03), Vector3(1, 0.3, 0), Vector3(-0.5, 1.5, 0.2), 0.19, 0.028, OLD_BONE, {"joint": head, "pair": true, "blend": 0.01, "steps": 4})
	var arm := s.joint(Vector3(0.17, 0.89, 0), 0, Vector3.RIGHT, 0.3, 0.0, {"pair": HALF, "soft": 0.03, "limp": 0.9})
	s.limb([Vector3(0.17, 0.89, 0), Vector3(0.22, 0.68, 0.0)], [0.024, 0.02], BONE, {"joint": arm, "pair": true, "blend": 0.01, "rough": 0.6})
	s.limb([Vector3(0.22, 0.68, 0.0), Vector3(0.2, 0.6, 0.2)], [0.022, 0.018], BONE, {"joint": arm, "pair": true, "blend": 0.012, "rough": 0.6})
	s.ball(Vector3(0.2, 0.6, 0.22), Vector3(0.034, 0.03, 0.034), OLD_BONE, {"joint": arm, "pair": true, "blend": 0.012})
	# Its left arm carries the shield, the right one the sword.
	s.ball(Vector3(0.25, 0.65, 0.24), Vector3(0.05, 0.21, 0.21), Color(0.23, 0.165, 0.12), {"joint": arm, "blend": 0.004, "tilt": Vector3(0, -28, 0)})
	s.ball(Vector3(0.292, 0.655, 0.262), Vector3(0.05, 0.065, 0.065), PLATE, {"joint": arm, "blend": 0.006, "rough": 0.4, "tilt": Vector3(0, -28, 0)})
	var rim := []
	for i in 13:
		var a := TAU * i / 12.0
		rim.append(Vector3(0.255, 0.65 + cos(a) * 0.2, 0.243) + Vector3(-0.47, 0, 0.88) * sin(a) * 0.2)
	s.limb(rim, range(13).map(func(_i: int) -> float: return 0.02), PLATE, {"joint": arm, "blend": 0.006, "rough": 0.42})
	s.limb([Vector3(-0.2, 0.6, 0.13), Vector3(-0.2, 0.62, 0.3)], [0.016, 0.018], RUST, {"joint": arm + 1, "blend": 0.006})
	s.limb([Vector3(-0.28, 0.62, 0.3), Vector3(-0.12, 0.62, 0.3)], [0.018, 0.018], PLATE, {"joint": arm + 1, "blend": 0.006, "rough": 0.4})
	s.limb([Vector3(-0.2, 0.625, 0.3), Vector3(-0.2, 0.75, 0.56), Vector3(-0.2, 0.9, 0.84)], [0.045, 0.05, 0.006], Color(0.42, 0.42, 0.44), {"joint": arm + 1, "blend": 0.006, "flat": Vector3.RIGHT, "thin": 0.28, "rough": 0.35})
	var leg := _leg(s, [Vector3(0.065, 0.5, 0.0), Vector3(0.08, 0.28, 0.03), Vector3(0.08, 0.05, -0.01)], [0.024, 0.022, 0.018], BONE, OLD_BONE, 0.55, 0.0, 0.8)
	s.ball(Vector3(0.08, 0.285, 0.035), Vector3(0.03, 0.032, 0.03), OLD_BONE, {"joint": leg + 2, "pair": true, "blend": 0.012})
	s.limb([Vector3(0.08, 0.04, -0.03), Vector3(0.085, 0.025, 0.1)], [0.026, 0.026], OLD_BONE, {"joint": leg + 2, "pair": true, "blend": 0.015})
	return {"s": s, "death": Vector3(1.0, 0.03, 0.35), "cell": 0.0115, "gait": Vector4(0.03, 2, 0.05, 0.03), "step": 0.85, "height": 1.2, "face": Vector3(0, 0.98, 0.05), "size": 0.44, "from": Vector3(0.4, 0.12, 1.0), "grain": Vector3(8, 6, 8), "relief": 0.004}


## A toad the size of a haystack, warts and all, with a throat full of embers.
func toad() -> Dictionary:
	var s := Sculptor.new()
	var skin := Color(0.31, 0.29, 0.205)
	var belly := Color(0.46, 0.4, 0.3)
	s.ball(Vector3(0, 0.4, -0.1), Vector3(0.38, 0.31, 0.42), skin, {"rough": 0.5, "tilt": Vector3(-14, 0, 0)})
	s.ball(Vector3(0, 0.3, 0.0), Vector3(0.35, 0.22, 0.38), belly, {"blend": 0.05, "rough": 0.5})
	s.ball(Vector3(0, 0.55, 0.24), Vector3(0.31, 0.17, 0.25), skin, {"blend": 0.06, "rough": 0.5})  # the upper lip
	var throat := s.joint(Vector3(0, 0.44, 0.2), 0, Vector3.RIGHT, 0.09, 0.0, {"soft": 0.08, "limp": 0.3})
	s.ball(Vector3(0, 0.36, 0.27), Vector3(0.28, 0.15, 0.22), belly, {"joint": throat, "blend": 0.03, "rough": 0.45, "heat": 0.7})
	var lips := []
	for i in 9:
		var a := (i - 4) * 0.36
		lips.append(Vector3(sin(a) * 0.3, 0.485 + 0.02 * cos(a * 2.0), 0.22 + cos(a) * 0.262))
	s.limb(lips, [0.012, 0.018, 0.02, 0.022, 0.022, 0.022, 0.02, 0.018, 0.012], PIT, {"carve": true, "blend": 0.012})
	for i in 5:
		var a := 0.12 + i * 0.24
		s.horn(Vector3(sin(a) * 0.295, 0.5, 0.215 + cos(a) * 0.255), Vector3(0, -1, 0.1), Vector3.ZERO, 0.05 + 0.03 * (i % 2), 0.018, BONE, {"pair": true, "blend": 0.006, "steps": 1})
	s.ball(Vector3(0.175, 0.7, 0.2), Vector3(0.095, 0.095, 0.095), skin, {"pair": true, "blend": 0.04, "rough": 0.5})
	s.eye(Vector3(0.215, 0.72, 0.28), Vector3(1, 0.25, -0.75), 0.05, 0.028)
	s.horn(Vector3(0.175, 0.78, 0.18), Vector3(0.3, 1, -0.4), Vector3(0, 0, -0.6), 0.13, 0.034, OLD_BONE, {"pair": true, "blend": 0.02, "steps": 2})
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:  # warts
		var a := rng.randf_range(-1.3, 1.3)
		var z := rng.randf_range(-0.8, 0.45)
		var r := sqrt(1.0 - z * z)
		var at := Vector3(sin(a) * r * 0.37, 0.42 + cos(a) * r * 0.31 + z * 0.09, -0.1 + z * 0.42)
		s.ball(at, Vector3.ONE * rng.randf_range(0.02, 0.05), skin.lerp(OLD_BONE, rng.randf_range(0.1, 0.5)), {"blend": 0.025, "rough": 0.4, "heat": 0.9 if i % 5 == 0 else 0.0})
	var arm := s.joint(Vector3(0.28, 0.38, 0.2), 0, Vector3.RIGHT, -0.35, 0.0, {"pair": 0.5, "soft": 0.06, "limp": 0.5})
	s.limb([Vector3(0.27, 0.38, 0.18), Vector3(0.41, 0.24, 0.17), Vector3(0.38, 0.05, 0.28)], [0.095, 0.075, 0.055], skin, {"joint": arm, "pair": true, "blend": 0.05, "rough": 0.5})
	var hind := s.joint(Vector3(0.28, 0.3, -0.3), 0, Vector3.RIGHT, 0.4, 0.0, {"pair": 0.5, "soft": 0.06, "limp": 0.5})
	s.ball(Vector3(0.35, 0.28, -0.28), Vector3(0.13, 0.17, 0.22), skin, {"joint": hind, "pair": true, "blend": 0.05, "rough": 0.5, "tilt": Vector3(24, 0, 0)})
	s.limb([Vector3(0.38, 0.17, -0.42), Vector3(0.44, 0.06, -0.22), Vector3(0.43, 0.04, -0.06)], [0.075, 0.055, 0.045], skin, {"joint": hind, "pair": true, "blend": 0.04, "rough": 0.5})
	for i in 4:
		var x := (i - 1.5) * 0.35
		s.horn(Vector3(0.38, 0.035, 0.3), Vector3(x + 0.15, 0, 1), Vector3(0, -0.2, 0), 0.15, 0.028, skin.darkened(0.2), {"joint": arm, "pair": true, "blend": 0.02, "steps": 2, "paint2": OLD_BONE})
		s.horn(Vector3(0.43, 0.03, -0.05), Vector3(x + 0.2, 0, 1), Vector3(0, -0.2, 0), 0.18, 0.03, skin.darkened(0.2), {"joint": hind, "pair": true, "blend": 0.02, "steps": 2, "paint2": OLD_BONE})
	return {"s": s, "death": Vector3(0.35, 0.02, 0.45), "cell": 0.0165, "gait": Vector4(0.09, 1, 0.02, 0.08), "step": 0.7, "height": 0.85, "face": Vector3(0, 0.52, 0.2), "size": 0.8, "from": Vector3(0.35, 0.3, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.008}


## A skull that burns, and trails what was once its spine.
func flaming_skull() -> Dictionary:
	var s := Sculptor.new()
	var head := s.joint(Vector3(0, 0.74, 0.0), 0, Vector3.RIGHT, 0.08, 0.0, {"soft": 0.05, "limp": 0.4})
	var jaw := _skull(s, Vector3(0, 0.76, 0.1), 0.19, head, BONE, 0.2)
	s.ball(Vector3(0, 0.71, 0.12), Vector3(0.105, 0.09, 0.115), EMBER, {"joint": head, "heat": 1.7, "blend": 0.006})
	s.ball(Vector3(0, 0.62, 0.17), Vector3(0.05, 0.03, 0.07), EMBER, {"joint": jaw, "heat": 1.7, "blend": 0.006})
	s.horn(Vector3(0.135, 0.86, 0.04), Vector3(1, 0.4, -0.3), Vector3(-0.8, 1.4, 0.7), 0.3, 0.05, OLD_BONE, {"joint": head, "pair": true, "blend": 0.02, "steps": 5, "paint2": CLAW, "rough": 0.5})
	for i in 9:  # its hair is fire that blows back
		var a := (i - 4) * 0.34
		var lock := s.joint(Vector3(sin(a) * 0.13, 0.78 + cos(a) * 0.13, -0.05), head, Vector3.RIGHT, 0.2, i * 1.1, {"soft": 0.12, "cycles": 2, "limp": 0.3})
		s.horn(Vector3(sin(a) * 0.12, 0.77 + cos(a) * 0.13, -0.02), Vector3(sin(a) * 0.5, cos(a) * 0.55, -1), Vector3(0, 0.6, -0.5), 0.36 + 0.1 * (i % 2), 0.062, EMBER, {"joint": lock, "heat": 1.45, "blend": 0.03, "steps": 4, "paint2": Color(0.5, 0.08, 0.03)})
	var chain := [Vector3(0, 0.64, 0.0), Vector3(0, 0.5, -0.1), Vector3(0, 0.36, -0.26), Vector3(0, 0.28, -0.48), Vector3(0, 0.27, -0.72)]
	var last := head
	for i in 4:
		last = s.joint(chain[i], last, Vector3.UP, 0.12 + 0.05 * i, -i * 0.8, {"soft": 0.06, "limp": 0.3})
		s.limb([chain[i], chain[i + 1]], [0.016, 0.014], EMBER, {"joint": last, "heat": 1.3, "blend": 0.004})
		for k in 3:
			var at: Vector3 = (chain[i] as Vector3).lerp(chain[i + 1], (k + 0.4) / 3.0)
			var r := 0.042 - 0.0075 * (i + k / 3.0)
			s.ball(at, Vector3(r, r * 0.62, r * 0.62), BONE, {"joint": last, "blend": 0.004, "rough": 0.6})
			s.horn(at, Vector3(0, 1, -0.8), Vector3.ZERO, r * 2.0, r * 0.4, OLD_BONE, {"joint": last, "blend": 0.006, "steps": 1})
			if i < 2:
				s.horn(at, Vector3(1, -0.1, 0.2), Vector3(-1.2, -1, 1.2), 0.2 - 0.04 * (i * 3 + k) * 0.7, 0.014, BONE, {"joint": last, "pair": true, "blend": 0.006, "steps": 4})
	return {"s": s, "death": Vector3(0.4, 0.04, 0.6), "cell": 0.0125, "gait": Vector4(0.06, 1, 0.05, 0.08), "step": 1.3, "height": 1.0, "fly": 0.2, "face": Vector3(0, 0.76, 0.05), "size": 0.52, "from": Vector3(0.4, 0.12, 1.0), "grain": Vector3(6, 5, 6), "relief": 0.006}


## A rhinoceros riveted into iron, with a ram on its nose.
func rhino() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.3, 0.275, 0.26)
	var iron := {"blend": 0.004, "rough": 0.42, "rim": Color(0.34, 0.24, 0.17, 0.75)}
	s.ball(Vector3(0, 0.55, -0.1), Vector3(0.265, 0.27, 0.46), hide)
	s.ball(Vector3(0, 0.62, 0.2), Vector3(0.24, 0.25, 0.22), hide, {"blend": 0.1})
	for row: Array in [[0.18, 0.285, 0.285, 0.17], [-0.05, 0.3, 0.3, 0.16], [-0.27, 0.29, 0.285, 0.16], [-0.47, 0.235, 0.24, 0.13]]:
		s.ball(Vector3(0, 0.6, row[0]), Vector3(row[1], row[2], row[3]), PLATE, iron.merged({"tilt": Vector3(12, 0, 0)}))
		for i in 7:
			var a := (i - 3) * 0.42
			s.ball(Vector3(sin(a) * float(row[1]) * 0.985, 0.6 + cos(a) * float(row[2]) * 0.985 - 0.01, float(row[0]) - 0.03), Vector3.ONE * 0.02, Color(0.42, 0.33, 0.22), {"blend": 0.004, "rough": 0.35})
		s.horn(Vector3(0, 0.6 + float(row[2]) * 0.96, float(row[0]) - 0.02), Vector3(0, 1, -0.6), Vector3(0, -0.2, -0.4), 0.16, 0.042, PLATE.darkened(0.2), {"blend": 0.015, "steps": 2, "rough": 0.4, "paint2": Color(0.45, 0.44, 0.44)})
	s.ball(Vector3(0, 0.38, -0.1), Vector3(0.22, 0.14, 0.4), hide.darkened(0.1), {"blend": 0.03, "heat": 0.6})
	var head := s.joint(Vector3(0, 0.6, 0.36), 0, Vector3.RIGHT, 0.09, 0.3, {"soft": 0.1, "cycles": 2, "limp": 0.4})
	s.limb([Vector3(0, 0.62, 0.32), Vector3(0, 0.52, 0.55), Vector3(0, 0.4, 0.78)], [0.185, 0.14, 0.1], hide, {"joint": head, "blend": 0.08})
	s.ball(Vector3(0, 0.6, 0.55), Vector3(0.145, 0.09, 0.19), PLATE, iron.merged({"joint": head, "tilt": Vector3(28, 0, 0)}))
	s.ball(Vector3(0, 0.48, 0.76), Vector3(0.115, 0.075, 0.09), PLATE, iron.merged({"joint": head, "tilt": Vector3(24, 0, 0)}))
	s.horn(Vector3(0, 0.51, 0.8), Vector3(0, 0.6, 1), Vector3(0, 1.3, -0.4), 0.42, 0.075, Color(0.42, 0.41, 0.41), {"joint": head, "blend": 0.02, "steps": 5, "rough": 0.32})
	s.horn(Vector3(0, 0.65, 0.62), Vector3(0, 1, 0.5), Vector3(0, 0.3, -0.5), 0.2, 0.05, Color(0.42, 0.41, 0.41), {"joint": head, "blend": 0.02, "steps": 3, "rough": 0.32})
	s.horn(Vector3(0.11, 0.72, 0.4), Vector3(0.7, 1, -0.2), Vector3(0, 0, 0.3), 0.14, 0.045, hide, {"joint": head, "pair": true, "blend": 0.02, "steps": 2, "flat": Vector3(0.2, 0, 1), "thin": 0.5})
	s.eye(Vector3(0.137, 0.545, 0.6), Vector3(1, 0.35, -1.2), 0.032, 0.015)
	var front := _leg(s, [Vector3(0.17, 0.46, 0.2), Vector3(0.18, 0.26, 0.22), Vector3(0.18, 0.07, 0.19)], [0.12, 0.09, 0.08], hide, hide.darkened(0.25), 0.42, 0.0, 0.6, 0.5)
	var hind := _leg(s, [Vector3(0.17, 0.46, -0.36), Vector3(0.18, 0.27, -0.33), Vector3(0.18, 0.07, -0.38)], [0.14, 0.09, 0.08], hide, hide.darkened(0.25), 0.42, HALF, 0.5, 0.5)
	for leg: Array in [[front + 2, 0.2], [hind + 2, -0.37]]:
		s.limb([Vector3(0.18, 0.14, leg[1]), Vector3(0.18, 0.05, float(leg[1]) + 0.01)], [0.1, 0.105], PLATE, {"joint": leg[0], "pair": true, "blend": 0.008, "rough": 0.42})
	s.horn(Vector3(0, 0.62, -0.55), Vector3(0, -0.3, -1), Vector3(0, -1, 0.3), 0.3, 0.035, hide, {"blend": 0.03, "steps": 3})
	return {"s": s, "cell": 0.017, "gait": Vector4(0.03, 2, 0.03, 0.05), "step": 0.85, "height": 0.95, "face": Vector3(0, 0.55, 0.55), "size": 0.68, "from": Vector3(0.75, 0.3, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.008}


## A carrion bird with a wailing face of bone.
func harpy() -> Dictionary:
	var s := Sculptor.new()
	var plume := Color(0.215, 0.19, 0.2)
	var pale := Color(0.36, 0.32, 0.31)
	s.ball(Vector3(0, 0.55, 0.0), Vector3(0.1, 0.14, 0.12), plume, {"tilt": Vector3(28, 0, 0)})
	s.ball(Vector3(0, 0.42, -0.1), Vector3(0.085, 0.1, 0.12), plume, {"blend": 0.06})
	for row in 4:  # feathers down its breast
		for i in 5:
			var a := (i - 2) * 0.5
			s.horn(Vector3(sin(a) * 0.09, 0.63 - row * 0.07, 0.03 + cos(a) * 0.09 - row * 0.03), Vector3(sin(a) * 0.4, -1, 0.35), Vector3(0, 0, -0.5), 0.11, 0.034, pale.lerp(plume, row * 0.25), {"blend": 0.012, "steps": 2, "flat": Vector3(sin(a), 0, cos(a)), "thin": 0.45})
	var head := s.joint(Vector3(0, 0.67, 0.07), 0, Vector3.RIGHT, 0.12, 0.4, {"soft": 0.05, "limp": 0.5})
	s.limb([Vector3(0, 0.64, 0.05), Vector3(0, 0.75, 0.13)], [0.055, 0.046], plume, {"joint": head, "blend": 0.04})
	var jaw := _skull(s, Vector3(0, 0.815, 0.17), 0.082, head, BONE, 0.22)
	s.ball(Vector3(0, 0.752, 0.215), Vector3(0.036, 0.034, 0.04), PIT, {"joint": jaw, "blend": 0.004})
	for i in 9:  # long hair, blown back
		var a := (i - 4) * 0.36
		s.horn(Vector3(sin(a) * 0.062, 0.835 + cos(a) * 0.06, 0.13), Vector3(sin(a) * 0.7, cos(a) * 0.6, -1), Vector3(0, -0.6, -0.4), 0.3 + 0.07 * (i % 3), 0.036, plume.darkened(0.3), {"joint": head, "blend": 0.018, "steps": 4})
	for i in 5:  # the tail
		s.horn(Vector3((i - 2) * 0.03, 0.4, -0.18), Vector3((i - 2) * 0.28, -0.25, -1), Vector3(0, 0.3, 0), 0.38 - 0.04 * absi(i - 2), 0.05, plume, {"blend": 0.015, "steps": 3, "flat": Vector3.UP, "thin": 0.3, "paint2": pale})
	var leg := s.joint(Vector3(0.05, 0.4, -0.07), 0, Vector3.RIGHT, 0.14, 0.6, {"pair": 0.5, "soft": 0.05, "limp": 0.6})
	s.limb([Vector3(0.05, 0.41, -0.07), Vector3(0.075, 0.28, 0.0), Vector3(0.075, 0.15, -0.04)], [0.055, 0.03, 0.017], plume, {"joint": leg, "pair": true, "blend": 0.03, "paint2": OLD_BONE})
	for i in 4:
		s.horn(Vector3(0.075, 0.145, -0.03), Vector3((i - 1) * 0.55, -0.3, 1) if i < 3 else Vector3(0, -0.3, -1), Vector3(0, -1.6, 0), 0.13, 0.015, OLD_BONE, {"joint": leg, "pair": true, "blend": 0.008, "steps": 3, "paint2": CLAW})
	var inner := s.joint(Vector3(0.08, 0.64, 0.02), 0, Vector3.BACK, 0.7, 0.0, {"pair": 0.0, "limp": -0.5})
	var outer := s.joint(Vector3(0.34, 0.74, 0.04), inner, Vector3.BACK, 0.5, -0.9, {"pair": 0.0, "limp": -0.9})
	s.limb([Vector3(0.07, 0.64, 0.02), Vector3(0.34, 0.74, 0.05)], [0.045, 0.03], plume, {"joint": inner, "pair": true, "blend": 0.03})
	s.limb([Vector3(0.34, 0.74, 0.05), Vector3(0.56, 0.75, 0.0)], [0.03, 0.02], plume, {"joint": outer, "pair": true, "blend": 0.015})
	for i in 11:  # flight feathers, fanned out
		var u := i / 10.0
		var root := Vector3(0.1, 0.64, 0.0).lerp(Vector3(0.34, 0.74, 0.04), u * 2.0) if u < 0.5 else Vector3(0.34, 0.74, 0.04).lerp(Vector3(0.57, 0.75, 0.0), u * 2.0 - 1.0)
		var way := Vector3(0.1 + 1.5 * u * u, -0.12, -1.0 + 0.75 * u * u)
		s.horn(root, way, Vector3(0, 0.1, -0.35), 0.28 + 0.2 * u, 0.046, plume.lerp(pale, 0.25 * (i % 2)), {"joint": inner if u < 0.5 else outer, "pair": true, "blend": 0.01, "steps": 3, "flat": Vector3.UP, "thin": 0.28, "paint2": plume.darkened(0.35)})
		s.horn(root + Vector3(0, 0.012, 0.02), way, Vector3(0, 0, -0.3), 0.16, 0.04, pale, {"joint": inner if u < 0.5 else outer, "pair": true, "blend": 0.012, "steps": 2, "flat": Vector3.UP, "thin": 0.35, "paint2": plume})
	return {"s": s, "cell": 0.0125, "gait": Vector4(0.06, 1, 0.02, 0.06), "step": 0.62, "height": 0.95, "fly": 0.28, "face": Vector3(0, 0.76, 0.14), "size": 0.42, "from": Vector3(0.35, 0.1, 1.0), "grain": Vector3(8, 5, 8), "relief": 0.005}


## The hound of the deep: three heads on a chest full of fire.
func cerberus() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.17, 0.14, 0.135)
	var mane := Color(0.12, 0.1, 0.1)
	s.ball(Vector3(0, 0.55, 0.16), Vector3(0.2, 0.2, 0.23), hide, {"heat": 0.75})
	s.ball(Vector3(0, 0.54, -0.14), Vector3(0.13, 0.135, 0.27), hide, {"blend": 0.1, "heat": 0.5})
	s.ball(Vector3(0, 0.53, -0.36), Vector3(0.14, 0.14, 0.16), hide, {"blend": 0.08})
	s.ball(Vector3(0.12, 0.6, 0.18), Vector3(0.08, 0.15, 0.12), hide, {"pair": true, "blend": 0.05})
	for n in 3:
		var x := (n - 1) * 0.17
		var turn := (n - 1) * 0.5
		var way := Vector3(sin(turn), 0, cos(turn))
		var side := Vector3(way.z, 0, -way.x)
		var up := 0.06 if n == 1 else 0.0
		var top := Vector3(x, 0.78 + up, 0.36) + way * 0.05
		var neck := s.joint(Vector3(x * 0.6, 0.63, 0.26), 0, Vector3.RIGHT, 0.13, n * 1.9, {"soft": 0.08, "limp": 0.5})
		s.limb([Vector3(x * 0.5, 0.62, 0.22), top], [0.11, 0.075], hide, {"joint": neck, "blend": 0.06, "heat": 0.5})
		s.ball(top + way * 0.03, Vector3(0.078, 0.07, 0.085), hide, {"joint": neck, "blend": 0.03})
		s.limb([top + way * 0.07, top + way * 0.24 + Vector3(0, -0.045, 0)], [0.054, 0.034], hide, {"joint": neck, "blend": 0.03})
		s.limb([top + way * 0.02 + Vector3(0, 0.05, 0), top + way * 0.14 + Vector3(0, 0.012, 0)], [0.04, 0.024], OLD_BONE, {"joint": neck, "blend": 0.015, "rough": 0.6})
		var jaw := s.joint(top + Vector3(0, -0.04, 0), neck, side, 0.14, n * 1.9 + 1.0, {"soft": 0.02, "limp": 0.4})
		s.limb([top + way * 0.04 + Vector3(0, -0.075, 0), top + way * 0.2 + Vector3(0, -0.13, 0)], [0.036, 0.02], hide, {"joint": jaw, "blend": 0.015})
		s.limb([top + way * 0.05 + Vector3(0, -0.055, 0), top + way * 0.17 + Vector3(0, -0.095, 0)], [0.024, 0.014], EMBER, {"joint": jaw, "heat": 1.6, "blend": 0.004})
		for e: float in [-1.0, 1.0]:
			s.horn(top + side * 0.045 * e + Vector3(0, 0.05, -0.01), Vector3(0, 1, 0) + side * 0.5 * e - way * 0.7, Vector3.ZERO, 0.14, 0.032, mane, {"joint": neck, "blend": 0.015, "steps": 2})
			for k in 3:
				s.horn(top + way * (0.12 + k * 0.045) + side * (0.034 - k * 0.004) * e + Vector3(0, -0.035 - k * 0.012, 0), Vector3(0, -1, 0), Vector3.ZERO, 0.045, 0.011, BONE, {"joint": neck, "blend": 0.004, "steps": 1})
			s.ball(top + way * 0.098 + side * 0.043 * e + Vector3(0, 0.017, 0), Vector3(0.016, 0.012, 0.016), EMBER, {"joint": neck, "heat": 1.9, "blend": 0.002})
		for k in 4:  # its mane burns
			var a := (k - 1.5) * 0.6
			s.horn(top - way * 0.05 + side * sin(a) * 0.06 + Vector3(0, 0.03 + cos(a) * 0.03 - k % 2 * 0.05, -0.02), side * sin(a) + Vector3(0, cos(a) * 0.6, -1), Vector3(0, 0.5, -0.3), 0.22, 0.042, mane, {"joint": neck, "blend": 0.02, "steps": 3, "paint2": Color(0.8, 0.22, 0.05), "heat": 0.8})
	for i in 7:
		s.horn(Vector3(0, 0.735 - i * 0.012, 0.12 - i * 0.09), Vector3(0, 1, -0.7), Vector3(0, 0.2, -0.6), 0.16 - i * 0.01, 0.036, mane, {"blend": 0.018, "steps": 3, "paint2": Color(0.8, 0.22, 0.05), "heat": 0.8})
	var front := _leg(s, [Vector3(0.13, 0.5, 0.22), Vector3(0.14, 0.27, 0.18), Vector3(0.14, 0.04, 0.24)], [0.085, 0.05, 0.034], hide, mane, 0.62, 0.0, 0.9, 0.7)
	s.ball(Vector3(0.14, 0.03, 0.27), Vector3(0.05, 0.034, 0.065), mane, {"joint": front + 2, "pair": true, "blend": 0.02})
	var hind := _leg(s, [Vector3(0.11, 0.52, -0.36), Vector3(0.14, 0.31, -0.26), Vector3(0.14, 0.18, -0.44), Vector3(0.14, 0.035, -0.38)], [0.105, 0.058, 0.034, 0.03], hide, mane, 0.6, HALF, -0.8, 0.7)
	s.ball(Vector3(0.14, 0.03, -0.35), Vector3(0.048, 0.032, 0.06), mane, {"joint": hind + 2, "pair": true, "blend": 0.02})
	_claws(s, Vector3(0.14, 0.025, 0.315), 3, 0.034, 0.06, 0.016, front + 2, OLD_BONE)
	_claws(s, Vector3(0.14, 0.025, -0.305), 3, 0.034, 0.06, 0.016, hind + 2, OLD_BONE)
	var tail := s.joint(Vector3(0, 0.58, -0.48), 0, Vector3.UP, 0.3, 1.0, {"soft": 0.08, "limp": 0.4})
	s.limb([Vector3(0, 0.58, -0.46), Vector3(0, 0.66, -0.64), Vector3(0, 0.8, -0.74), Vector3(0, 0.95, -0.7)], [0.04, 0.03, 0.04, 0.006], mane, {"joint": tail, "blend": 0.03, "paint2": Color(0.85, 0.25, 0.05), "heat": 0.9})
	s.eye(Vector3(0, -9, 0), Vector3.RIGHT, 0.01, 0.01)
	return {"s": s, "cell": 0.0145, "gait": Vector4(0.05, 2, 0.02, 0.08), "step": 1.05, "height": 0.95, "face": Vector3(0, 0.74, 0.42), "size": 0.66, "from": Vector3(0.3, 0.2, 1.0), "grain": Vector3(8, 6, 4), "relief": 0.009}


## What was left over, sewn together: arms wherever there was room, and a mouth across all of it.
func abomination() -> Dictionary:
	var s := Sculptor.new()
	var flesh := Color(0.44, 0.31, 0.27)
	var raw := Color(0.33, 0.15, 0.13)
	s.ball(Vector3(0, 0.55, 0), Vector3(0.36, 0.38, 0.31), flesh)
	s.ball(Vector3(0.2, 0.82, -0.05), Vector3(0.2, 0.2, 0.2), flesh, {"blend": 0.1})
	s.ball(Vector3(-0.17, 0.92, -0.06), Vector3(0.24, 0.22, 0.21), flesh.darkened(0.08), {"blend": 0.1})
	s.ball(Vector3(-0.25, 0.38, 0.1), Vector3(0.17, 0.18, 0.18), raw, {"blend": 0.06})
	s.ball(Vector3(0.27, 0.34, 0.02), Vector3(0.16, 0.16, 0.18), flesh.darkened(0.15), {"blend": 0.06})
	s.ball(Vector3(0, 0.52, 0.32), Vector3(0.235, 0.105, 0.14), Color(0.16, 0.035, 0.03), {"carve": true, "blend": 0.03, "tilt": Vector3(0, 0, -10)})  # the mouth
	s.ball(Vector3(0, 0.51, 0.2), Vector3(0.15, 0.06, 0.05), EMBER, {"heat": 1.2, "blend": 0.03})
	for i in 11:
		var x := (i - 5) * 0.041
		var bow := 0.095 * sqrt(1.0 - pow(x / 0.24, 2))
		var z := 0.3 - 0.35 * x * x
		s.horn(Vector3(x, 0.52 + bow - x * 0.17, z), Vector3(0, -1, 0.3), Vector3(0, 0, -0.5), 0.085 + 0.03 * (i % 2), 0.021, BONE, {"blend": 0.008, "steps": 2})
		s.horn(Vector3(x, 0.52 - bow - x * 0.17, z), Vector3(0, 1, 0.3), Vector3(0, 0, -0.5), 0.075 + 0.03 * ((i + 1) % 2), 0.019, BONE, {"blend": 0.008, "steps": 2})
	s.eye(Vector3(0.12, 0.79, 0.23), Vector3(1, 0.3, -0.5), 0.045, 0.024)
	for at: Array in [[Vector3(-0.2, 1.0, 0.13), 0.034], [Vector3(-0.09, 1.04, 0.115), 0.022], [Vector3(-0.27, 0.9, 0.12), 0.02], [Vector3(0.28, 0.9, 0.1), 0.024]]:
		s.ball(at[0], Vector3.ONE * float(at[1]) * 1.6, raw, {"blend": 0.015})
		s.ball(at[0] + Vector3(0, 0, float(at[1])), Vector3.ONE * float(at[1]), EMBER, {"heat": 1.7, "blend": 0.003})
	for row: Array in [[Vector3(-0.33, 0.75, 0.1), Vector3(0.05, 0.99, 0.16)], [Vector3(0.34, 0.6, 0.13), Vector3(0.12, 0.27, 0.27)], [Vector3(-0.1, 1.13, -0.05), Vector3(0.3, 0.98, -0.1)]]:  # the seams
		for i in 6:
			var p: Vector3 = (row[0] as Vector3).lerp(row[1], i / 5.0) + Vector3(0, 0, 0.05)
			s.limb([p + Vector3(-0.03, 0.035, 0), p + Vector3(0.03, -0.035, 0)], [0.009, 0.009], PIT, {"blend": 0.006})
	var arms := [[Vector3(0.31, 0.86, 0.02), Vector3(0.52, 0.72, 0.14), Vector3(0.5, 0.62, 0.42), 0.075, 0.0], [Vector3(-0.34, 0.95, 0.0), Vector3(-0.6, 0.88, 0.1), Vector3(-0.55, 0.62, 0.35), 0.085, 2.0],
		[Vector3(-0.31, 0.5, 0.12), Vector3(-0.52, 0.36, 0.24), Vector3(-0.4, 0.36, 0.48), 0.055, 3.6], [Vector3(0.05, 1.05, -0.12), Vector3(0.12, 1.34, -0.1), Vector3(0.07, 1.42, 0.16), 0.05, 1.0], [Vector3(0.33, 0.42, -0.05), Vector3(0.56, 0.36, 0.02), Vector3(0.6, 0.24, 0.26), 0.055, 5.0]]
	for a: Array in arms:
		var j := s.joint(a[0], 0, Vector3.RIGHT, 0.2, a[4], {"soft": 0.07, "limp": 0.8})
		var r: float = a[3]
		s.limb([a[0], a[1], a[2]], [r * 1.25, r * 0.85, r * 0.62], flesh, {"joint": j, "blend": 0.05, "paint2": raw})
		var way: Vector3 = ((a[2] as Vector3) - (a[1] as Vector3)).normalized()
		s.ball(a[2], Vector3.ONE * r * 0.85, raw, {"joint": j, "blend": 0.03})
		for i in 4:
			s.horn((a[2] as Vector3) + Vector3((i - 1.5) * r * 0.45, 0, 0), way + Vector3((i - 1.5) * 0.3, 0, 0), Vector3(0, -1.0, 0), r * 2.2, r * 0.27, raw, {"joint": j, "blend": 0.01, "steps": 3, "paint2": OLD_BONE})
	_stride(s, Vector3(0.17, 0.32, 0.0), Vector3(0.19, 0.18, 0.04), Vector3(0.19, 0.07, 0.0), [0.145, 0.115, 0.095], flesh.darkened(0.1), 0.36, Vector3(0.11, 0.05, 0.14), 0.3)
	return {"s": s, "death": Vector3(0.4, 0.02, 0.5), "cell": 0.0175, "gait": Vector4(0.03, 2, 0.1, 0.03), "step": 0.5, "height": 1.35, "face": Vector3(0, 0.7, 0.12), "size": 0.88, "from": Vector3(0.25, 0.15, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.011}


## A runner out of the oldest night: feathers like knives, and one long claw on each foot.
func raptor() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.165, 0.16, 0.185)
	var quill := Color(0.105, 0.1, 0.125)
	var mark := Color(0.44, 0.22, 0.12)
	s.ball(Vector3(0, 0.62, 0.02), Vector3(0.115, 0.135, 0.25), hide, {"tilt": Vector3(-8, 0, 0)})
	var neck := s.joint(Vector3(0, 0.68, 0.2), 0, Vector3.RIGHT, 0.13, 0.5, {"cycles": 2, "soft": 0.1, "limp": 0.5})
	s.limb([Vector3(0, 0.67, 0.17), Vector3(0, 0.85, 0.27), Vector3(0, 1.0, 0.3)], [0.1, 0.062, 0.056], hide, {"joint": neck, "blend": 0.06})
	s.ball(Vector3(0, 1.03, 0.35), Vector3(0.062, 0.062, 0.09), hide, {"joint": neck, "blend": 0.03})
	s.limb([Vector3(0, 1.03, 0.4), Vector3(0, 0.99, 0.57), Vector3(0, 0.95, 0.63)], [0.05, 0.036, 0.018], OLD_BONE.darkened(0.45), {"joint": neck, "blend": 0.02, "rough": 0.45})
	var jaw := s.joint(Vector3(0, 0.995, 0.37), neck, Vector3.RIGHT, 0.12, 1.0, {"soft": 0.02, "limp": 0.4})
	s.limb([Vector3(0, 0.975, 0.38), Vector3(0, 0.92, 0.55)], [0.034, 0.016], hide, {"joint": jaw, "blend": 0.015})
	for i in 5:
		s.horn(Vector3(0.033 - i * 0.003, 0.99 - i * 0.012, 0.44 + i * 0.034), Vector3(0.1, -1, 0), Vector3.ZERO, 0.036, 0.01, BONE, {"joint": neck, "pair": true, "blend": 0.004, "steps": 1})
	s.eye(Vector3(0.056, 1.045, 0.395), Vector3(1, 0.5, -1.3), 0.03, 0.015)
	for i in 5:  # the crest
		s.horn(Vector3(0, 1.085 - i * 0.022, 0.34 - i * 0.026), Vector3(0, 0.75 - i * 0.12, -1), Vector3(0, 0.7, 0), 0.32 - i * 0.03, 0.03, quill, {"joint": neck, "blend": 0.012, "steps": 4, "flat": Vector3.RIGHT, "thin": 0.4, "paint2": mark})
	for i in 7:
		s.horn(Vector3(0.06, 0.74 - i * 0.012, 0.16 - i * 0.06), Vector3(0.5, 0.6, -1), Vector3(0, -0.5, -0.4), 0.2, 0.034, quill, {"pair": true, "blend": 0.015, "steps": 3, "flat": Vector3.RIGHT, "thin": 0.45})
	var arm := s.joint(Vector3(0.1, 0.64, 0.17), 0, Vector3.RIGHT, 0.3, 0.8, {"pair": HALF, "soft": 0.05, "limp": 0.7})
	s.limb([Vector3(0.09, 0.64, 0.17), Vector3(0.17, 0.54, 0.09), Vector3(0.17, 0.52, 0.27)], [0.045, 0.028, 0.02], hide, {"joint": arm, "pair": true, "blend": 0.03})
	for i in 5:  # wings that never flew
		s.horn(Vector3(0.18, 0.54 - i * 0.003, 0.09 + i * 0.045), Vector3(0.7, -0.1, -1 + i * 0.12), Vector3(0, 0.3, -0.5), 0.29 - i * 0.02, 0.032, quill, {"joint": arm, "pair": true, "blend": 0.01, "steps": 3, "flat": Vector3(0.3, 1, 0), "thin": 0.35, "paint2": mark})
	_claws(s, Vector3(0.17, 0.52, 0.28), 3, 0.024, 0.09, 0.013, arm, OLD_BONE)
	var tail := s.joint(Vector3(0, 0.62, -0.2), 0, Vector3.UP, 0.14, 0.0, {"soft": 0.12, "limp": 0.3})
	s.limb([Vector3(0, 0.63, -0.16), Vector3(0, 0.68, -0.45), Vector3(0, 0.76, -0.84)], [0.1, 0.05, 0.02], hide, {"joint": tail, "blend": 0.07})
	for i in 7:
		s.horn(Vector3(0, 0.735 + 0.004 * i, -0.7 - i * 0.022), Vector3((i - 3) * 0.24, 0.2, -1), Vector3.ZERO, 0.3, 0.034, quill, {"joint": tail, "blend": 0.01, "steps": 2, "flat": Vector3.UP, "thin": 0.35, "paint2": mark})
	var leg := _leg(s, [Vector3(0.1, 0.6, -0.04), Vector3(0.135, 0.37, 0.1), Vector3(0.135, 0.19, -0.1), Vector3(0.135, 0.035, -0.02)], [0.1, 0.045, 0.024, 0.024], hide, quill, 0.72, 0.0, 0.9)
	_claws(s, Vector3(0.135, 0.03, 0.0), 3, 0.04, 0.11, 0.019, leg + 2, OLD_BONE)
	s.horn(Vector3(0.1, 0.06, 0.0), Vector3(-0.1, 1, 0.9), Vector3(0, -1.5, 0.9), 0.14, 0.021, BONE, {"joint": leg + 2, "pair": true, "blend": 0.01, "steps": 4})
	s.tone = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if absf(c.r - hide.r) > 0.02:
			return c
		return c.lerp(mark, smoothstep(0.6, 0.95, sin(p.z * 40.0 + sin(p.y * 12.0))) * smoothstep(-0.2, 0.5, n.y) * 0.55)
	return {"s": s, "cell": 0.0125, "gait": Vector4(0.05, 2, 0.03, 0.03), "step": 1.15, "height": 1.15, "face": Vector3(0, 0.98, 0.38), "size": 0.46, "from": Vector3(0.7, 0.15, 1.0), "grain": Vector3(8, 6, 6), "relief": 0.006}


## Black armour that walks by itself, its sword as long as a man.
func knight() -> Dictionary:
	var s := Sculptor.new()
	var steel := Color(0.15, 0.15, 0.17)
	var trim := Color(0.36, 0.27, 0.17)
	var cape := Color(0.26, 0.07, 0.06)
	var m := {"blend": 0.006, "rough": 0.34, "rim": Color(trim, 0.75)}
	s.ball(Vector3(0, 0.62, 0), Vector3(0.14, 0.15, 0.115), PIT)
	s.ball(Vector3(0, 0.84, 0.01), Vector3(0.205, 0.17, 0.155), steel, m)
	s.ball(Vector3(0, 0.86, 0.09), Vector3(0.13, 0.12, 0.09), steel.lightened(0.05), m)
	s.limb([Vector3(0, 0.95, 0.15), Vector3(0, 0.72, 0.165)], [0.012, 0.016], EMBER, {"heat": 1.4, "blend": 0.004})
	for i in 2:
		s.ball(Vector3(0, 0.66 - i * 0.065, 0.005), Vector3(0.16 + i * 0.012, 0.055, 0.13 + i * 0.01), steel, m)
	for i in 4:  # tassets
		var a := 0.35 + i * 0.85
		s.horn(Vector3(sin(a) * 0.15, 0.56, cos(a) * 0.12), Vector3(sin(a) * 0.3, -1, cos(a) * 0.3), Vector3.ZERO, 0.23, 0.095, steel, {"pair": true, "blend": 0.008, "steps": 2, "flat": Vector3(sin(a), 0, cos(a)), "thin": 0.3, "rough": 0.34, "paint2": trim})
	s.cloak(Vector3(0, 0.93, -0.1), Vector3(0, 0.12, -0.27), 0.15, 0.235, cape, {"folds": 8, "fold": 0.13, "ragged": 0.3, "blend": 0.006, "rough": 0.95, "paint2": cape.darkened(0.45)})
	var head := s.joint(Vector3(0, 0.99, 0.02), 0, Vector3.UP, 0.1, 0.6, {"soft": 0.03, "limp": 0.4})
	s.ball(Vector3(0, 1.08, 0.03), Vector3(0.095, 0.12, 0.11), steel, {"joint": head, "blend": 0.008, "rough": 0.34})
	s.ball(Vector3(0, 1.055, 0.075), Vector3(0.075, 0.1, 0.085), steel.lightened(0.05), m.merged({"joint": head}))
	s.limb([Vector3(0, 1.17, 0.13), Vector3(0, 0.98, 0.165)], [0.012, 0.016], trim, {"joint": head, "blend": 0.006, "rough": 0.34})
	s.ball(Vector3(0.036, 1.085, 0.157), Vector3(0.034, 0.01, 0.03), PIT, {"joint": head, "pair": true, "carve": true, "blend": 0.004})
	s.eye(Vector3(0.036, 1.085, 0.135), Vector3(1, 0.3, -0.35), 0.03, 0.012)
	s.horn(Vector3(0.075, 1.15, 0.02), Vector3(1, 0.5, -0.2), Vector3(-0.6, 1.6, 0.4), 0.3, 0.036, trim.darkened(0.25), {"joint": head, "pair": true, "blend": 0.01, "steps": 5, "rough": 0.4, "paint2": BONE})
	var arm := s.joint(Vector3(0.22, 0.92, 0.0), 0, Vector3.RIGHT, 0.2, 0.0, {"pair": HALF, "soft": 0.04, "limp": 0.8})
	s.ball(Vector3(0.24, 0.94, 0.0), Vector3(0.125, 0.095, 0.12), steel, m.merged({"joint": arm, "pair": true, "tilt": Vector3(0, 0, -20)}))
	s.ball(Vector3(0.27, 0.875, 0.0), Vector3(0.105, 0.08, 0.105), steel, m.merged({"joint": arm, "pair": true, "tilt": Vector3(0, 0, -20)}))
	s.horn(Vector3(0.27, 1.0, 0.0), Vector3(0.6, 1, 0), Vector3(-0.3, 0.3, 0), 0.15, 0.034, trim, {"joint": arm, "pair": true, "blend": 0.01, "steps": 2, "rough": 0.34})
	s.limb([Vector3(0.27, 0.86, 0.0), Vector3(0.31, 0.68, 0.0), Vector3(0.27, 0.61, 0.2)], [0.06, 0.055, 0.045], steel, {"joint": arm, "pair": true, "blend": 0.012, "rough": 0.34})
	s.limb([Vector3(0.305, 0.665, 0.04), Vector3(0.275, 0.62, 0.17)], [0.075, 0.056], steel, {"joint": arm, "pair": true, "blend": 0.006, "rough": 0.34, "paint2": trim})
	s.ball(Vector3(0.265, 0.605, 0.23), Vector3(0.05, 0.048, 0.055), steel.darkened(0.2), {"joint": arm, "pair": true, "blend": 0.01, "rough": 0.4})
	var right := arm + 1  # the sword
	s.limb([Vector3(-0.265, 0.55, 0.1), Vector3(-0.265, 0.625, 0.33)], [0.02, 0.02], RUST, {"joint": right, "blend": 0.006})
	s.ball(Vector3(-0.265, 0.54, 0.07), Vector3.ONE * 0.036, trim, {"joint": right, "blend": 0.006, "rough": 0.34})
	s.limb([Vector3(-0.41, 0.64, 0.33), Vector3(-0.265, 0.625, 0.34), Vector3(-0.12, 0.64, 0.33)], [0.014, 0.03, 0.014], trim, {"joint": right, "blend": 0.008, "rough": 0.34})
	s.limb([Vector3(-0.265, 0.63, 0.34), Vector3(-0.265, 0.84, 0.88), Vector3(-0.265, 0.95, 1.16)], [0.075, 0.066, 0.006], Color(0.33, 0.33, 0.36), {"joint": right, "blend": 0.006, "flat": Vector3.UP.cross(Vector3(0, 0.37, 0.93)), "thin": 0.26, "rough": 0.26})
	s.limb([Vector3(-0.265, 0.64, 0.37), Vector3(-0.265, 0.82, 0.83)], [0.024, 0.014], EMBER, {"joint": right, "heat": 1.5, "blend": 0.003})
	var leg := _leg(s, [Vector3(0.1, 0.55, 0.0), Vector3(0.12, 0.31, 0.03), Vector3(0.12, 0.06, -0.01)], [0.085, 0.066, 0.05], steel, steel, 0.45, 0.0, 0.6)
	s.ball(Vector3(0.12, 0.315, 0.07), Vector3(0.062, 0.066, 0.05), trim, {"joint": leg + 2, "pair": true, "blend": 0.008, "rough": 0.34})
	s.limb([Vector3(0.12, 0.26, 0.02), Vector3(0.12, 0.09, 0.0)], [0.075, 0.066], steel, {"joint": leg + 2, "pair": true, "blend": 0.006, "rough": 0.34})
	s.limb([Vector3(0.12, 0.045, -0.02), Vector3(0.125, 0.03, 0.13)], [0.055, 0.036], steel, {"joint": leg + 2, "pair": true, "blend": 0.012, "rough": 0.34, "paint2": trim})
	return {"s": s, "death": Vector3(1.2, 0.08, 0.1), "cell": 0.0135, "gait": Vector4(0.025, 2, 0.05, 0.02), "step": 0.72, "height": 1.3, "face": Vector3(0, 1.03, 0.06), "size": 0.5, "from": Vector3(0.35, 0.1, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.003}


## The lord of all of them: ram's horns, wings like sails, and a furnace behind its ribs.
func demon() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.235, 0.13, 0.12)
	var dark := Color(0.13, 0.095, 0.095)
	var skin := Color(0.3, 0.12, 0.095)
	s.ball(Vector3(0, 0.98, 0.02), Vector3(0.25, 0.2, 0.17), hide, {"heat": 0.6})
	s.ball(Vector3(0.11, 1.0, 0.13), Vector3(0.12, 0.09, 0.07), hide, {"pair": true, "blend": 0.03})
	s.ball(Vector3(0, 0.74, 0.0), Vector3(0.15, 0.18, 0.125), hide, {"blend": 0.08, "heat": 0.8})
	s.limb([Vector3(0, 1.06, 0.175), Vector3(0, 0.9, 0.17), Vector3(0, 0.7, 0.13)], [0.012, 0.034, 0.014], EMBER, {"heat": 1.5, "blend": 0.012})
	for i in 4:
		s.limb([Vector3(0.02, 0.92 - i * 0.055, 0.17 - i * 0.008), Vector3(0.12, 0.93 - i * 0.055, 0.125), Vector3(0.165 - i * 0.008, 0.95 - i * 0.055, 0.04)], [0.016, 0.018, 0.01], OLD_BONE, {"pair": true, "blend": 0.012, "rough": 0.55})
	s.ball(Vector3(0, 0.6, -0.01), Vector3(0.16, 0.12, 0.13), dark, {"blend": 0.06})
	for i in 7:  # shaggy hips
		var a := TAU * i / 7.0
		s.horn(Vector3(sin(a) * 0.14, 0.6, cos(a) * 0.12), Vector3(sin(a) * 0.4, -1, cos(a) * 0.4), Vector3(0, -0.4, 0), 0.24, 0.06, dark, {"blend": 0.03, "steps": 3})
	var head := s.joint(Vector3(0, 1.14, 0.06), 0, Vector3.UP, 0.12, 0.5, {"soft": 0.06, "limp": 0.4})
	s.limb([Vector3(0, 1.1, 0.03), Vector3(0, 1.22, 0.1)], [0.095, 0.075], hide, {"joint": head, "blend": 0.05})
	s.ball(Vector3(0, 1.28, 0.13), Vector3(0.095, 0.095, 0.105), hide, {"joint": head, "blend": 0.03})
	s.limb([Vector3(0, 1.265, 0.2), Vector3(0, 1.2, 0.29)], [0.07, 0.05], BONE, {"joint": head, "blend": 0.015, "rough": 0.55})
	s.ball(Vector3(0, 1.33, 0.18), Vector3(0.08, 0.045, 0.075), BONE, {"joint": head, "blend": 0.015, "rough": 0.55, "tilt": Vector3(20, 0, 0)})
	s.ball(Vector3(0.016, 1.215, 0.335), Vector3(0.011, 0.016, 0.02), PIT, {"joint": head, "pair": true, "carve": true, "blend": 0.005})
	var jaw := s.joint(Vector3(0, 1.21, 0.12), head, Vector3.RIGHT, 0.13, 0.4, {"soft": 0.02, "limp": 0.4})
	s.limb([Vector3(0, 1.17, 0.13), Vector3(0, 1.11, 0.27)], [0.055, 0.034], dark, {"joint": jaw, "blend": 0.015})
	s.limb([Vector3(0, 1.185, 0.15), Vector3(0, 1.14, 0.25)], [0.036, 0.022], EMBER, {"joint": jaw, "heat": 1.7, "blend": 0.004})
	s.horn(Vector3(0, 1.1, 0.27), Vector3(0, -1, 0.35), Vector3(0, 0, 0.6), 0.14, 0.03, dark, {"joint": jaw, "blend": 0.015, "steps": 3})
	for i in 4:
		s.horn(Vector3(0.05 - i * 0.009, 1.19 - i * 0.004, 0.21 + i * 0.026), Vector3(0.05, -1, 0.1), Vector3.ZERO, 0.055 if i % 2 == 0 else 0.035, 0.011, BONE, {"joint": head, "pair": true, "blend": 0.004, "steps": 1})
	s.eye(Vector3(0.062, 1.282, 0.21), Vector3(1, 0.6, -0.7), 0.036, 0.017)
	s.limb([Vector3(0.07, 1.35, 0.1), Vector3(0.2, 1.45, 0.03), Vector3(0.31, 1.41, -0.07), Vector3(0.345, 1.27, -0.05), Vector3(0.31, 1.18, 0.08), Vector3(0.29, 1.21, 0.22)], [0.06, 0.056, 0.05, 0.04, 0.028, 0.005], OLD_BONE.darkened(0.35), {"joint": head, "pair": true, "blend": 0.014, "rough": 0.45, "paint2": BONE})
	s.horn(Vector3(0.04, 1.39, 0.12), Vector3(0.3, 1, -0.1), Vector3(0, 0.2, 0.3), 0.16, 0.026, OLD_BONE, {"joint": head, "pair": true, "blend": 0.01, "steps": 3})
	for i in 7:
		s.horn(Vector3(0, 1.2 - i * 0.085, -0.06 - 0.08 * sin(i * 0.5)), Vector3(0, 0.7, -1), Vector3(0, 0.5, 0), 0.15 - i * 0.01, 0.032, OLD_BONE, {"blend": 0.014, "steps": 2})
	var arm := s.joint(Vector3(0.26, 1.06, 0.02), 0, Vector3.RIGHT, 0.2, 0.0, {"pair": HALF, "soft": 0.06, "limp": 0.7})
	s.ball(Vector3(0.27, 1.06, 0.01), Vector3(0.12, 0.11, 0.115), hide, {"joint": arm, "pair": true, "blend": 0.05})
	s.limb([Vector3(0.29, 1.04, 0.01), Vector3(0.41, 0.82, 0.03), Vector3(0.37, 0.66, 0.24)], [0.09, 0.075, 0.056], hide, {"joint": arm, "pair": true, "blend": 0.035, "paint2": dark, "heat": 0.4})
	s.horn(Vector3(0.42, 0.81, 0.0), Vector3(0.5, 0.1, -1), Vector3(0, 0.6, 0), 0.16, 0.034, OLD_BONE, {"joint": arm, "pair": true, "blend": 0.012, "steps": 3})
	_hand(s, Vector3(0.365, 0.63, 0.28), Vector3(-0.05, -0.15, 1), arm, 0.058, dark, BONE)
	var leg := _leg(s, [Vector3(0.12, 0.6, 0.0), Vector3(0.17, 0.4, 0.13), Vector3(0.17, 0.2, -0.07), Vector3(0.17, 0.05, 0.0)], [0.125, 0.08, 0.045, 0.045], dark, dark, 0.45, 0.0, 0.6)
	s.limb([Vector3(0.17, 0.06, -0.01), Vector3(0.17, 0.03, 0.07)], [0.055, 0.05], CLAW, {"joint": leg + 2, "pair": true, "blend": 0.012, "rough": 0.4})
	var tail := s.joint(Vector3(0, 0.6, -0.1), 0, Vector3.UP, 0.3, 0.0, {"soft": 0.12, "limp": 0.4})
	s.limb([Vector3(0, 0.6, -0.08), Vector3(0, 0.36, -0.3), Vector3(0, 0.26, -0.56), Vector3(0, 0.38, -0.78)], [0.06, 0.036, 0.026, 0.018], hide, {"joint": tail, "blend": 0.04, "paint2": dark})
	s.limb([Vector3(0, 0.36, -0.76), Vector3(0, 0.43, -0.84), Vector3(0, 0.53, -0.93)], [0.016, 0.055, 0.004], OLD_BONE, {"joint": tail, "blend": 0.01, "flat": Vector3.RIGHT, "thin": 0.3})
	var inner := s.joint(Vector3(0.12, 1.1, -0.1), 0, Vector3.BACK, 0.12, 0.0, {"pair": 0.0, "limp": -0.6})
	var outer := s.joint(Vector3(0.5, 1.5, -0.22), inner, Vector3.BACK, 0.14, -0.9, {"pair": 0.0, "limp": -0.9})
	var elbow := Vector3(0.5, 1.5, -0.22)
	s.limb([Vector3(0.12, 1.08, -0.08), Vector3(0.3, 1.26, -0.2), elbow], [0.07, 0.045, 0.036], dark, {"joint": inner, "pair": true, "blend": 0.04})
	var tips := [Vector3(1.12, 1.36, -0.3), Vector3(1.08, 0.94, -0.4), Vector3(0.8, 0.66, -0.44), Vector3(0.44, 0.58, -0.4)]
	for t: Vector3 in tips:
		s.limb([elbow, elbow.lerp(t, 0.5) + Vector3(0.03, 0.05, 0), t], [0.031, 0.022, 0.008], dark, {"joint": outer, "pair": true, "blend": 0.015})
	s.horn(elbow, Vector3(0.1, 1, 0.4), Vector3(0.2, 0, 0.6), 0.17, 0.028, BONE, {"joint": outer, "pair": true, "blend": 0.01, "steps": 3})
	_wing(s, Vector3(0.12, 1.1, -0.1), elbow, tips, Vector3(0.1, 0.7, -0.14), skin, [inner, outer, elbow.x])
	return {"s": s, "death": Vector3(0.9, 0.08, 0.2), "cell": 0.0175, "gait": Vector4(0.03, 2, 0.05, 0.03), "step": 0.9, "height": 1.6, "face": Vector3(0, 1.22, 0.1), "size": 0.8, "from": Vector3(0.35, 0.12, 1.0), "grain": Vector3(6, 5, 6), "relief": 0.01}
