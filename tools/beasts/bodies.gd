extends RefCounted
## The monsters: creatures from under the mountain. They share a few dark, earthy hides, bone that
## shows through at the skull, the spine and the claws, and embers for eyes. Each function
## describes one (see sculptor.gd).

const Sculptor := preload("res://tools/beasts/sculptor.gd")

const BONE := Color(0.7, 0.63, 0.51)
const OLD_BONE := Color(0.46, 0.4, 0.325)
const CLAW := Color(0.2, 0.17, 0.155)
const EMBER := Color(1.0, 0.45, 0.12)
const PIT := Color(0.035, 0.03, 0.03)
const HALF := PI  ## half a stride


static func make(kind: String) -> Dictionary:
	return new().call(kind)


## Short claws in front of a paw.
func _claws(s: Sculptor, at: Vector3, count: int, spread: float, length: float, width: float, joint: int, paint := CLAW) -> void:
	for i in count:
		var x := (i - (count - 1) * 0.5) * spread
		s.horn(at + Vector3(x, 0, -absf(x) * 0.35), Vector3(x * 2.0, 0.12, 1.0), Vector3(0, -0.9, 0), length, width, paint,
			{"joint": joint, "pair": true, "blend": 0.01, "steps": 2, "rough": 0.5})


## A leg of a walker with four of them: hip, knee and foot. Returns the joint of the left hip; the
## right one follows it, then come the knees.
func _leg(s: Sculptor, points: Array, radii: Array, paint: Color, paint2: Color, swing: float, at: float, bend: float, other := HALF) -> int:
	var hip := s.joint(points[0], 0, Vector3.RIGHT, -swing, at, {"pair": other, "limp": 0.5, "soft": 0.1})
	var knee := s.joint(points[1], hip, Vector3.RIGHT, 0.0, at, {"pair": other, "lift": bend, "limp": signf(bend) * 0.7, "soft": 0.05})
	s.limb([points[0], points[1]], [radii[0], radii[1]], paint, {"joint": hip, "pair": true, "blend": 0.09})
	s.limb(points.slice(1), radii.slice(1), paint, {"joint": knee, "pair": true, "blend": 0.03, "paint2": paint2})
	return hip


# ------------------------------------------------------------ the creatures

## Flat and plated like an earwig, on six legs.
func crawler() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.2, 0.165, 0.145)
	var plate := Color(0.3, 0.235, 0.19)
	s.ball(Vector3(0, 0.15, -0.05), Vector3(0.16, 0.09, 0.36), hide)
	for i in 6:  # rings, each laid over the next, narrower towards the tail
		var u := i / 5.0
		var z := 0.04 - u * 0.4
		var wide := 0.235 - 0.13 * u * u
		var up := 0.19 + 0.015 * sin(u * PI) - 0.035 * u
		var high := 0.1 - 0.03 * u
		s.ball(Vector3(0, up, z), Vector3(wide, high, 0.088), plate, {"tilt": Vector3(20, 0, 0), "blend": 0.004, "rough": 0.5})
		var lip := []
		for k in 9:
			var a := (k - 4) * 0.36
			lip.append(Vector3(sin(a) * wide * 0.96, up + cos(a) * high * 0.93, z - 0.045))
		s.limb(lip, [0.008, 0.012, 0.013, 0.014, 0.014, 0.014, 0.013, 0.012, 0.008], OLD_BONE.lerp(plate, 0.25), {"blend": 0.006, "rough": 0.5})
		s.horn(Vector3(wide * 0.9, 0.18 - 0.03 * u, z - 0.02), Vector3(1, 0.1, -0.9), Vector3(0, 0.1, -0.7), 0.11 - 0.03 * u, 0.028, OLD_BONE, {"pair": true, "blend": 0.012, "steps": 2})
	s.ball(Vector3(0, 0.21, 0.18), Vector3(0.265, 0.1, 0.17), plate, {"tilt": Vector3(14, 0, 0), "blend": 0.005, "rough": 0.5, "rim": Color(OLD_BONE, 0.6)})  # the shield
	s.limb([Vector3(0, 0.27, 0.28), Vector3(0, 0.325, 0.16), Vector3(0, 0.33, 0.05)], [0.016, 0.03, 0.012], plate.lightened(0.12), {"blend": 0.03, "rough": 0.5})
	s.horn(Vector3(0.2, 0.2, 0.24), Vector3(1, 0.15, 0.75), Vector3(-0.3, 0, 0.9), 0.15, 0.036, OLD_BONE, {"pair": true, "blend": 0.015, "steps": 3})
	s.horn(Vector3(0.05, 0.145, -0.4), Vector3(0.75, 0.1, -1), Vector3(-1.6, 0.3, 0), 0.19, 0.026, OLD_BONE, {"pair": true, "blend": 0.012, "steps": 4})
	var head := s.joint(Vector3(0, 0.16, 0.3), 0, Vector3.UP, 0.12, 0.6, {"soft": 0.05})
	s.ball(Vector3(0, 0.155, 0.375), Vector3(0.115, 0.075, 0.095), hide, {"joint": head})
	s.ball(Vector3(0, 0.19, 0.36), Vector3(0.11, 0.055, 0.085), plate, {"joint": head, "blend": 0.01, "rough": 0.5, "tilt": Vector3(18, 0, 0), "rim": Color(OLD_BONE, 0.4)})
	s.horn(Vector3(0.065, 0.13, 0.43), Vector3(1.0, -0.05, 1), Vector3(-2.3, 0, 0.5), 0.24, 0.034, BONE, {"joint": head, "pair": true, "blend": 0.015, "steps": 5, "rough": 0.45, "paint2": OLD_BONE})
	s.eye(Vector3(0.062, 0.182, 0.448), Vector3(1, 0.35, -0.6), 0.032, 0.015)
	for i in 3:
		var z := 0.2 - i * 0.17
		var lean := (1 - i) * 0.11
		var at := HALF * (i % 2)
		var hip := s.joint(Vector3(0.16, 0.16, z), 0, Vector3.UP, 0.42, at, {"pair": HALF, "soft": 0.05, "limp": (1 - i) * 0.5})
		var knee := s.joint(Vector3(0.33, 0.28, z + lean * 0.6), hip, Vector3.BACK, 0.0, at + HALF, {"pair": HALF, "lift": 0.4, "soft": 0.03, "limp": -1.2})
		s.limb([Vector3(0.16, 0.16, z), Vector3(0.33, 0.28, z + lean * 0.6)], [0.036, 0.03], hide, {"joint": hip, "pair": true, "blend": 0.03})
		s.horn(Vector3(0.32, 0.285, z + lean * 0.6), Vector3(0.3, 1, 0), Vector3.ZERO, 0.06, 0.018, OLD_BONE, {"joint": hip, "pair": true, "blend": 0.015, "steps": 1})
		s.limb([Vector3(0.33, 0.28, z + lean * 0.6), Vector3(0.415, 0.15, z + lean * 1.1), Vector3(0.46, 0.0, z + lean * 1.5)], [0.03, 0.026, 0.008], hide, {"joint": knee, "pair": true, "blend": 0.015, "paint2": OLD_BONE})
	return {"s": s, "death": Vector3(0.15, 0.0, 0.4), "cell": 0.0135, "gait": Vector4(0.012, 2, 0.03, 0.02), "step": 0.5, "height": 0.4, "face": Vector3(0, 0.17, 0.2), "size": 0.86, "from": Vector3(0.5, 0.85, 1.0), "grain": Vector3(6, 6, 6), "relief": 0.007}


## A starved hound: a skull for a face and its spine through its back.
func hound() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.295, 0.275, 0.265)
	var dark := Color(0.185, 0.17, 0.165)
	s.ball(Vector3(0, 0.44, 0.19), Vector3(0.12, 0.17, 0.2), hide)
	s.ball(Vector3(0, 0.485, -0.05), Vector3(0.075, 0.09, 0.2), hide, {"blend": 0.1})
	s.ball(Vector3(0, 0.475, -0.27), Vector3(0.1, 0.115, 0.14), hide, {"blend": 0.1})
	s.ball(Vector3(0.09, 0.47, 0.2), Vector3(0.052, 0.14, 0.1), hide, {"pair": true, "blend": 0.03, "tilt": Vector3(14, 0, 0)})  # shoulder blades
	for i in 5:  # ribs
		var z := 0.14 - i * 0.055
		var big := 1.0 - i * 0.08
		s.limb([Vector3(0.045, 0.565, z), Vector3(0.112 * big, 0.49, z - 0.015), Vector3(0.105 * big, 0.41, z + 0.01), Vector3(0.05, 0.345 + i * 0.014, z + 0.03)], [0.012, 0.017, 0.016, 0.01], hide.lightened(0.12), {"pair": true, "blend": 0.018})
	var neck := s.joint(Vector3(0, 0.5, 0.3), 0, Vector3.RIGHT, 0.14, 1.2, {"soft": 0.1, "limp": 0.5})
	s.limb([Vector3(0, 0.52, 0.27), Vector3(0, 0.59, 0.46)], [0.125, 0.088], dark, {"joint": neck, "blend": 0.09})
	for i in 5:  # a ruff of matted hair
		var a := (i - 2) * 0.62
		s.horn(Vector3(sin(a) * 0.09, 0.55 + cos(a) * 0.075, 0.36), Vector3(sin(a) * 0.8, cos(a) * 0.7, -1), Vector3(0, -0.2, -0.5), 0.19, 0.05, dark, {"joint": neck, "blend": 0.035, "steps": 3})
	s.ball(Vector3(0, 0.605, 0.525), Vector3(0.082, 0.074, 0.1), dark, {"joint": neck})
	s.limb([Vector3(0, 0.585, 0.57), Vector3(0, 0.55, 0.75)], [0.055, 0.036], dark, {"joint": neck, "blend": 0.04})
	s.ball(Vector3(0, 0.637, 0.53), Vector3(0.07, 0.05, 0.1), BONE, {"joint": neck, "blend": 0.012, "rough": 0.6, "tilt": Vector3(8, 0, 0)})  # the skull
	s.ball(Vector3(0.05, 0.632, 0.572), Vector3(0.034, 0.024, 0.048), BONE, {"joint": neck, "pair": true, "blend": 0.015, "rough": 0.6, "tilt": Vector3(18, -20, 24)})
	s.limb([Vector3(0, 0.628, 0.6), Vector3(0, 0.583, 0.765)], [0.04, 0.026], BONE, {"joint": neck, "blend": 0.02, "rough": 0.6})
	s.ball(Vector3(0.012, 0.586, 0.79), Vector3(0.009, 0.013, 0.014), PIT, {"joint": neck, "pair": true, "carve": true, "blend": 0.006})
	var jaw := s.joint(Vector3(0, 0.55, 0.54), neck, Vector3.RIGHT, 0.12, 0.4, {"soft": 0.02, "limp": 0.3})
	s.limb([Vector3(0, 0.53, 0.54), Vector3(0, 0.475, 0.7)], [0.038, 0.022], OLD_BONE, {"joint": jaw, "blend": 0.02})
	for i in 4:
		s.horn(Vector3(0.034 - i * 0.003, 0.556 - i * 0.008, 0.625 + i * 0.038), Vector3(0.1, -1, 0.1), Vector3.ZERO, 0.045 + 0.008 * (i % 2), 0.012, BONE, {"joint": neck, "pair": true, "blend": 0.006, "steps": 1})
	s.horn(Vector3(0.052, 0.66, 0.48), Vector3(0.5, 0.75, -1), Vector3(0.2, 0, -0.4), 0.19, 0.038, dark, {"joint": neck, "pair": true, "blend": 0.02, "steps": 3, "flat": Vector3(0.6, 0, 1), "thin": 0.45})
	s.eye(Vector3(0.055, 0.606, 0.61), Vector3(1, 0.6, -1.1), 0.028, 0.014)
	for i in 9:  # the spine
		var u := i / 8.0
		var p := Vector3(0, 0.605 - 0.035 * sin(u * PI) - 0.03 * u, 0.2 - u * 0.56)
		s.horn(p, Vector3(0, 1, -0.7), Vector3(0, -0.3, -0.6), 0.1 - 0.04 * absf(u - 0.2), 0.026, BONE, {"blend": 0.012, "steps": 2, "flat": Vector3.RIGHT, "thin": 0.7, "rough": 0.6})
	var front := _leg(s, [Vector3(0.08, 0.42, 0.23), Vector3(0.09, 0.22, 0.19), Vector3(0.09, 0.03, 0.24)], [0.06, 0.032, 0.022], hide, dark, 0.62, 0.0, 0.9, 0.7)
	s.ball(Vector3(0.09, 0.025, 0.265), Vector3(0.036, 0.026, 0.05), dark, {"joint": front + 2, "pair": true, "blend": 0.02})
	var hind := _leg(s, [Vector3(0.08, 0.45, -0.27), Vector3(0.1, 0.27, -0.18), Vector3(0.1, 0.16, -0.34), Vector3(0.1, 0.03, -0.29)], [0.08, 0.044, 0.024, 0.021], hide, dark, 0.6, HALF, -0.8, 0.7)
	s.ball(Vector3(0.1, 0.025, -0.265), Vector3(0.036, 0.026, 0.05), dark, {"joint": hind + 2, "pair": true, "blend": 0.02})
	_claws(s, Vector3(0.09, 0.022, 0.295), 3, 0.026, 0.055, 0.013, front + 2, OLD_BONE)
	_claws(s, Vector3(0.1, 0.022, -0.235), 3, 0.026, 0.055, 0.013, hind + 2, OLD_BONE)
	var tail := s.joint(Vector3(0, 0.5, -0.37), 0, Vector3.RIGHT, 0.2, 2.2, {"soft": 0.06, "limp": -0.6})
	s.limb([Vector3(0, 0.5, -0.36), Vector3(0, 0.49, -0.52), Vector3(0, 0.42, -0.68), Vector3(0, 0.37, -0.86)], [0.034, 0.028, 0.034, 0.008], dark, {"joint": tail, "blend": 0.04})
	return {"s": s, "cell": 0.0135, "gait": Vector4(0.05, 2, 0.02, 0.09), "step": 1.0, "height": 0.72, "face": Vector3(0, 0.56, 0.62), "size": 0.44, "from": Vector3(0.75, 0.25, 1.0), "grain": Vector3(8, 6, 3), "relief": 0.009}


## A snapping tortoise: its shell is a range of ridges.
func shellback() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.28, 0.255, 0.205)
	var shell := Color(0.265, 0.26, 0.215)
	var ridge := Color(0.47, 0.43, 0.35)
	s.ball(Vector3(0, 0.2, 0), Vector3(0.27, 0.12, 0.36), hide)
	s.ball(Vector3(0, 0.235, -0.03), Vector3(0.335, 0.205, 0.41), shell, {"blend": 0.02, "rough": 0.7})
	for row in [[0.0, [0.25, 0.07, -0.12, -0.31], 0.135, 0.12], [0.2, [0.2, 0.0, -0.2], 0.125, 0.1]]:
		for z: float in row[1]:
			var x: float = row[0]
			var at := Vector3(x / 0.335, 0.0, z / 0.41)
			at.y = sqrt(maxf(1.0 - at.x * at.x - at.z * at.z, 0.05))
			var n := Vector3(at.x / 0.335, at.y / 0.205, at.z / 0.41).normalized()
			var p := Vector3(x, 0.235 + at.y * 0.205, z - 0.03)
			var r: float = row[2]
			var top := p + n * float(row[3]) + Vector3(0, 0, -0.07)
			s.limb([p - n * 0.09, p.lerp(top, 0.45), top], [r, r * 0.52, 0.012], shell, {"blend": 0.007, "rough": 0.65, "pair": x > 0.0, "paint2": ridge})
			s.limb([p + n * 0.01 + Vector3(0, 0, 0.09), top], [0.02, 0.014], ridge, {"blend": 0.02, "rough": 0.6, "pair": x > 0.0})  # the keel
	for i in 7:  # teeth along the rim
		var a := lerpf(0.42, PI - 0.3, i / 6.0)
		var out := Vector3(sin(a), 0, cos(a))
		var p := Vector3(out.x * 0.315, 0.205, out.z * 0.39 - 0.03)
		s.limb([p, p + out * 0.075 + Vector3(0, 0.0, -0.035)], [0.062, 0.012], shell.lerp(ridge, 0.3), {"pair": true, "blend": 0.015, "paint2": ridge, "rough": 0.65})
	var head := s.joint(Vector3(0, 0.2, 0.3), 0, Vector3.RIGHT, 0.09, 0.5, {"soft": 0.08, "limp": 0.35})
	s.limb([Vector3(0, 0.19, 0.28), Vector3(0, 0.215, 0.46)], [0.115, 0.1], hide, {"joint": head})
	s.ball(Vector3(0, 0.225, 0.53), Vector3(0.115, 0.085, 0.125), hide, {"joint": head})
	s.ball(Vector3(0, 0.268, 0.52), Vector3(0.1, 0.045, 0.115), OLD_BONE, {"joint": head, "blend": 0.015, "tilt": Vector3(10, 0, 0), "rough": 0.6})  # a plate on its skull
	s.limb([Vector3(0, 0.245, 0.6), Vector3(0, 0.225, 0.69), Vector3(0, 0.15, 0.725)], [0.062, 0.044, 0.012], BONE, {"joint": head, "blend": 0.02, "rough": 0.5, "paint2": OLD_BONE})
	s.limb([Vector3(0, 0.165, 0.55), Vector3(0, 0.145, 0.65)], [0.07, 0.036], OLD_BONE, {"joint": head, "blend": 0.015})
	for i in 3:
		s.horn(Vector3(0.095, 0.27 - i * 0.025, 0.47 - i * 0.05), Vector3(1, 0.45, -0.8), Vector3(0, 0.1, -0.6), 0.12 - i * 0.025, 0.032, OLD_BONE, {"joint": head, "pair": true, "blend": 0.015, "steps": 3})
	s.eye(Vector3(0.082, 0.24, 0.618), Vector3(1, 0.45, -1.1), 0.032, 0.015)
	for hind in 2:
		var z := 0.25 - 0.5 * hind
		var leg := _leg(s, [Vector3(0.22, 0.19, z), Vector3(0.31, 0.13, z + 0.02), Vector3(0.325, 0.045, z + 0.02)], [0.1, 0.082, 0.072], hide, hide.darkened(0.3), 0.38, HALF * 0.5 * hind + (HALF if hind else 0.0), 0.45)
		_claws(s, Vector3(0.325, 0.032, z + 0.07), 4, 0.038, 0.085, 0.021, leg + 2, OLD_BONE)
	var tail := s.joint(Vector3(0, 0.17, -0.38), 0, Vector3.UP, 0.3, 0.0, {"soft": 0.05})
	s.limb([Vector3(0, 0.18, -0.36), Vector3(0, 0.13, -0.55), Vector3(0, 0.09, -0.8)], [0.075, 0.045, 0.01], hide, {"joint": tail})
	for i in 4:
		s.horn(Vector3(0, 0.225 - i * 0.033, -0.46 - i * 0.07), Vector3(0, 1, -0.8), Vector3(0, 0, -0.4), 0.075 - i * 0.012, 0.026, ridge, {"joint": tail, "blend": 0.012, "steps": 1})
	s.tone = func(p: Vector3, n: Vector3, c: Color) -> Color:  # moss in the hollows of the shell
		var moss := s.noise.get_noise_3dv(p * 4.0) + 0.4 * s.noise.get_noise_3dv(p * 13.0)
		return c.lerp(Color(0.2, 0.235, 0.12), 0.75 * smoothstep(0.3, 0.8, n.y) * smoothstep(-0.05, 0.2, moss) * smoothstep(0.24, 0.32, p.y) * smoothstep(0.4, 0.32, c.r))
	return {"s": s, "death": Vector3(0.3, 0.08, 0.3), "cell": 0.0155, "gait": Vector4(0.015, 2, 0.045, 0.02), "step": 0.42, "height": 0.6, "face": Vector3(0, 0.29, 0.34), "size": 0.8, "grain": Vector3(5, 5, 5), "relief": 0.011}


## A small, ragged bat.
func bat() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.21, 0.18, 0.17)
	var fur := Color(0.29, 0.255, 0.235)
	var wing := Color(0.32, 0.225, 0.2)
	s.ball(Vector3(0, 0.2, 0), Vector3(0.082, 0.082, 0.13), hide)
	s.ball(Vector3(0, 0.235, 0.045), Vector3(0.095, 0.08, 0.085), fur, {"blend": 0.04})
	for i in 7:  # a ruff
		var a := (i - 3) * 0.5
		s.horn(Vector3(sin(a) * 0.075, 0.235 + cos(a) * 0.06, 0.07), Vector3(sin(a), cos(a) * 0.8, -0.8), Vector3(0, 0, -0.6), 0.1, 0.034, fur, {"blend": 0.02, "steps": 2})
	s.ball(Vector3(0, 0.255, 0.13), Vector3(0.066, 0.06, 0.07), hide, {"blend": 0.03})
	s.limb([Vector3(0, 0.245, 0.165), Vector3(0, 0.23, 0.215)], [0.04, 0.026], fur, {"blend": 0.02})
	s.horn(Vector3(0.042, 0.295, 0.115), Vector3(0.6, 1, -0.35), Vector3(0.1, 0.1, -0.3), 0.18, 0.044, hide, {"pair": true, "blend": 0.02, "steps": 3, "flat": Vector3(0.3, 0, 1), "thin": 0.4})
	s.horn(Vector3(0.017, 0.222, 0.222), Vector3(0, -1, 0.1), Vector3.ZERO, 0.055, 0.013, BONE, {"pair": true, "blend": 0.005, "steps": 1})
	s.eye(Vector3(0.036, 0.268, 0.188), Vector3(1, 0.5, -0.7), 0.024, 0.0125)
	s.limb([Vector3(0.03, 0.14, -0.05), Vector3(0.04, 0.07, -0.09)], [0.022, 0.014], hide, {"pair": true, "blend": 0.02})
	_claws(s, Vector3(0.04, 0.07, -0.085), 2, 0.026, 0.055, 0.012, 0, OLD_BONE)
	var inner := s.joint(Vector3(0.05, 0.24, 0.03), 0, Vector3.BACK, 0.75, 0.0, {"pair": 0.0, "limp": -0.6})
	var outer := s.joint(Vector3(0.28, 0.27, 0.05), inner, Vector3.BACK, 0.55, -0.9, {"pair": 0.0, "limp": -1.0})
	var elbow := Vector3(0.28, 0.29, 0.07)
	s.limb([Vector3(0.05, 0.24, 0.03), elbow], [0.032, 0.019], hide, {"joint": inner, "pair": true, "blend": 0.03})
	var tips := [Vector3(0.64, 0.27, 0.04), Vector3(0.56, 0.25, -0.18), Vector3(0.38, 0.23, -0.29)]
	for t: Vector3 in tips:
		s.limb([elbow, elbow.lerp(t, 0.5) + Vector3(0, 0.015, 0.01), t], [0.017, 0.012, 0.007], hide, {"joint": outer, "pair": true, "blend": 0.01})
	s.horn(elbow, Vector3(0.1, 0.6, 1), Vector3(0, -0.8, 0), 0.085, 0.014, BONE, {"joint": outer, "pair": true, "blend": 0.008, "steps": 2})
	_wing(s, Vector3(0.05, 0.24, 0.02), elbow, tips, Vector3(0.05, 0.19, -0.13), wing, [inner, outer, elbow.x])
	return {"s": s, "death": Vector3(1.0, 0.1, 0.2), "cell": 0.0115, "gait": Vector4(0.0, 1, 0.0, 0.05), "step": 0.36, "height": 0.45, "fly": 0.42, "face": Vector3(0, 0.28, 0.12), "size": 0.34, "grain": Vector3(9, 9, 5), "relief": 0.007}


## The skin of a wing: from the arm and between the fingers, scalloped along its edge.
func _wing(s: Sculptor, shoulder: Vector3, elbow: Vector3, tips: Array, body: Vector3, paint: Color, joints: Array) -> void:
	var edge := func(a: Vector3, b: Vector3, from: Vector3, u: float, v: float) -> Vector3:
		var p := from.lerp(a.lerp(b, u), v * (1.0 - 0.2 * sin(u * PI)))
		p.y -= 0.12 * from.distance_to(a) * sin(u * PI) * sin(v * PI * 0.6)  # it sags between the bones
		return p
	for i in tips.size() - 1:
		var rows := []
		for r in 6:
			var row := []
			for k in 6:
				row.append(edge.call(tips[i], tips[i + 1], elbow, k / 5.0, r / 5.0))
			rows.append(row)
		s.skin(rows, paint.darkened(0.3), paint, joints)
	var rows := []  # between the last finger, the arm and the body
	var last: Vector3 = tips[-1]
	for r in 6:
		var row := []
		for k in 9:
			var u := k / 8.0
			var top := shoulder.lerp(elbow, u)
			var low := body.lerp(last, u)
			low += (top - low) * 0.22 * sin(u * PI)
			row.append(top.lerp(low, r / 5.0) - Vector3(0, 0.05 * sin(u * PI) * sin(r / 5.0 * PI), 0))
		rows.append(row)
	s.skin(rows, paint.darkened(0.3), paint, joints)


## A huge boar with a hump, a mane of spikes and long tusks.
func tusker() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.3, 0.245, 0.205)
	var dark := Color(0.19, 0.155, 0.14)
	s.ball(Vector3(0, 0.55, 0.13), Vector3(0.235, 0.27, 0.27), hide)
	s.ball(Vector3(0, 0.45, -0.1), Vector3(0.215, 0.21, 0.3), hide, {"blend": 0.12})
	s.ball(Vector3(0, 0.44, -0.32), Vector3(0.18, 0.195, 0.18), hide, {"blend": 0.1})
	s.ball(Vector3(0.165, 0.52, 0.2), Vector3(0.105, 0.2, 0.14), hide, {"pair": true, "blend": 0.04, "tilt": Vector3(12, 0, 0)})  # shoulder blades
	s.ball(Vector3(0.13, 0.42, -0.32), Vector3(0.1, 0.16, 0.13), hide, {"pair": true, "blend": 0.05})
	var head := s.joint(Vector3(0, 0.5, 0.36), 0, Vector3.RIGHT, 0.08, 0.9, {"soft": 0.12, "limp": 0.35})
	s.ball(Vector3(0, 0.46, 0.46), Vector3(0.14, 0.15, 0.17), hide, {"joint": head, "blend": 0.09})
	s.limb([Vector3(0, 0.42, 0.55), Vector3(0, 0.34, 0.77)], [0.1, 0.066], hide, {"joint": head, "paint2": dark})
	s.ball(Vector3(0, 0.34, 0.815), Vector3(0.068, 0.056, 0.03), dark, {"joint": head, "blend": 0.015, "rough": 0.4})
	s.ball(Vector3(0.027, 0.342, 0.845), Vector3(0.014, 0.017, 0.014), PIT, {"joint": head, "pair": true, "carve": true, "blend": 0.008})
	s.limb([Vector3(0, 0.32, 0.56), Vector3(0, 0.265, 0.72)], [0.062, 0.042], dark, {"joint": head, "blend": 0.03})
	s.ball(Vector3(0, 0.575, 0.52), Vector3(0.085, 0.04, 0.12), OLD_BONE, {"joint": head, "blend": 0.02, "tilt": Vector3(24, 0, 0), "rough": 0.6})  # a plate on its forehead
	s.ball(Vector3(0.085, 0.555, 0.56), Vector3(0.055, 0.03, 0.055), OLD_BONE, {"joint": head, "pair": true, "blend": 0.02, "tilt": Vector3(28, 0, 26), "rough": 0.6})  # brows
	s.limb([Vector3(0, 0.55, 0.6), Vector3(0, 0.425, 0.77)], [0.042, 0.03], OLD_BONE, {"joint": head, "blend": 0.03, "rough": 0.6})
	s.eye(Vector3(0.093, 0.505, 0.6), Vector3(1, 0.7, -0.9), 0.036, 0.017)
	s.limb([Vector3(0.07, 0.3, 0.72), Vector3(0.145, 0.29, 0.81), Vector3(0.185, 0.37, 0.89), Vector3(0.17, 0.5, 0.92), Vector3(0.13, 0.6, 0.89)], [0.04, 0.037, 0.029, 0.018, 0.006], BONE, {"joint": head, "pair": true, "blend": 0.012, "rough": 0.45, "paint2": BONE.lightened(0.1)})
	s.limb([Vector3(0.085, 0.35, 0.65), Vector3(0.16, 0.355, 0.7), Vector3(0.195, 0.44, 0.72), Vector3(0.185, 0.52, 0.7)], [0.028, 0.025, 0.016, 0.006], BONE, {"joint": head, "pair": true, "blend": 0.012, "rough": 0.45})
	s.horn(Vector3(0.11, 0.59, 0.42), Vector3(1, 0.55, -0.6), Vector3(0, -0.6, -0.3), 0.17, 0.048, dark, {"joint": head, "pair": true, "blend": 0.02, "steps": 2, "flat": Vector3(0, 0.4, 1), "thin": 0.4})
	for i in 10:  # the mane
		var u := i / 9.0
		var z := 0.42 - u * 0.8
		var y := 0.6 + 0.225 * sin(clampf(u * 2.3, 0.0, 1.0) * PI * 0.5) - maxf(u - 0.35, 0.0) * 0.32
		for x: float in [0.0, 0.07, 0.13]:
			var size := (0.25 - 0.12 * u) * (1.0 - x * 4.0) * (1.0 + 0.2 * sin(i * 2.6 + x * 40.0))
			s.horn(Vector3(x, y - x * x * 5.0, z - x * 0.35), Vector3(x * 6.0, 1, -0.8), Vector3(0, -0.45, -0.6), size, 0.036, dark, {"pair": x > 0.0, "joint": head if i == 0 else 0, "blend": 0.025, "steps": 3, "paint2": OLD_BONE})
	for i in 5:  # hair hanging from its throat
		s.horn(Vector3(0, 0.36 - i * 0.012, 0.46 - i * 0.075), Vector3(0, -1, -0.25), Vector3(0, 0, -0.5), 0.13, 0.05, dark, {"joint": head if i < 2 else 0, "blend": 0.04, "steps": 2})
	for hind in 2:
		var z := 0.2 - 0.52 * hind
		var knee := -0.03 if hind else 0.02
		var leg := _leg(s, [Vector3(0.15, 0.4, z), Vector3(0.165, 0.2, z + knee), Vector3(0.165, 0.05, z + 0.01)], [0.115, 0.064, 0.05], hide, dark, 0.42, HALF * 0.5 * hind + (HALF if hind else 0.0), 0.6 if not hind else -0.5)
		s.ball(Vector3(0.165, 0.035, z + 0.025), Vector3(0.066, 0.038, 0.08), CLAW, {"joint": leg + 2, "pair": true, "blend": 0.015, "rough": 0.4})
	var tail := s.joint(Vector3(0, 0.5, -0.48), 0, Vector3.UP, 0.5, 0.0, {"soft": 0.03})
	s.limb([Vector3(0, 0.5, -0.47), Vector3(0, 0.44, -0.57), Vector3(0, 0.33, -0.6)], [0.026, 0.02, 0.03], dark, {"joint": tail})
	return {"s": s, "death": Vector3(1.3, 0.2, 0.1), "cell": 0.0165, "gait": Vector4(0.022, 2, 0.035, 0.035), "step": 0.66, "height": 0.95, "face": Vector3(0, 0.47, 0.5), "size": 0.68, "grain": Vector3(7, 5, 2.6), "relief": 0.013}


## A gaunt hunter on two legs, with a skull for a face and a cape of quills.
func stalker() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.39, 0.36, 0.305)
	var dark := Color(0.185, 0.165, 0.15)
	s.ball(Vector3(0, 0.56, 0.04), Vector3(0.11, 0.145, 0.24), hide, {"tilt": Vector3(-14, 0, 0)})
	s.ball(Vector3(0, 0.54, -0.14), Vector3(0.11, 0.12, 0.16), hide, {"blend": 0.08})
	var neck := s.joint(Vector3(0, 0.62, 0.2), 0, Vector3.RIGHT, 0.1, 0.4, {"cycles": 2, "soft": 0.1, "limp": 0.5})
	s.limb([Vector3(0, 0.62, 0.18), Vector3(0, 0.73, 0.34), Vector3(0, 0.84, 0.41)], [0.1, 0.07, 0.062], hide, {"joint": neck, "blend": 0.07})
	s.ball(Vector3(0, 0.875, 0.45), Vector3(0.072, 0.064, 0.1), dark, {"joint": neck})
	s.limb([Vector3(0, 0.87, 0.49), Vector3(0, 0.825, 0.72)], [0.054, 0.03], dark, {"joint": neck, "blend": 0.03})
	s.ball(Vector3(0, 0.905, 0.44), Vector3(0.066, 0.048, 0.11), BONE, {"joint": neck, "blend": 0.012, "rough": 0.55, "tilt": Vector3(6, 0, 0)})  # the skull
	s.ball(Vector3(0.05, 0.905, 0.485), Vector3(0.03, 0.02, 0.06), BONE, {"joint": neck, "pair": true, "blend": 0.015, "rough": 0.55, "tilt": Vector3(16, -14, 22)})
	s.limb([Vector3(0, 0.905, 0.52), Vector3(0, 0.86, 0.68), Vector3(0, 0.81, 0.745)], [0.042, 0.032, 0.012], BONE, {"joint": neck, "blend": 0.02, "rough": 0.55})
	s.horn(Vector3(0.05, 0.94, 0.38), Vector3(0.4, 0.45, -1), Vector3(0, 0.35, -0.3), 0.22, 0.03, BONE, {"joint": neck, "pair": true, "blend": 0.012, "steps": 3, "paint2": OLD_BONE})
	var jaw := s.joint(Vector3(0, 0.84, 0.46), neck, Vector3.RIGHT, 0.1, 1.0, {"soft": 0.02, "limp": 0.35})
	s.limb([Vector3(0, 0.82, 0.47), Vector3(0, 0.745, 0.67)], [0.036, 0.018], OLD_BONE, {"joint": jaw, "blend": 0.015})
	for i in 5:
		s.horn(Vector3(0.033 - i * 0.003, 0.828 - i * 0.009, 0.54 + i * 0.037), Vector3(0.1, -1, 0), Vector3.ZERO, 0.046, 0.012, BONE, {"joint": neck, "pair": true, "blend": 0.005, "steps": 1})
	s.eye(Vector3(0.054, 0.88, 0.525), Vector3(1, 0.55, -1.3), 0.03, 0.014)
	for i in 6:  # quills down the neck and over the shoulders
		var u := i / 5.0
		var p := Vector3(0, 0.92, 0.38).lerp(Vector3(0, 0.68, 0.06), u)
		p.z -= 0.04 * sin(u * PI)
		for x: float in [0.0, 0.05, 0.09]:
			s.horn(p + Vector3(x, -x * 0.55, x * 0.3), Vector3(x * 9.0, 0.7 - x * 3.0, -1), Vector3(0, 0.15, -0.3), (0.27 - 0.07 * u) * (1.0 - x * 1.5), 0.024, dark, {"joint": neck if i < 4 else 0, "pair": x > 0.0, "blend": 0.014, "steps": 3, "paint2": OLD_BONE})
	for i in 4:
		s.horn(Vector3(0, 0.665 - i * 0.012, 0.0 - i * 0.085), Vector3(0, 1, -1), Vector3(0, -0.2, -0.3), 0.12 - i * 0.014, 0.022, dark, {"blend": 0.015, "steps": 2, "paint2": OLD_BONE})
	var tail := s.joint(Vector3(0, 0.54, -0.24), 0, Vector3.UP, 0.16, 0.0, {"soft": 0.12, "limp": 0.3})
	var tip := s.joint(Vector3(0, 0.55, -0.56), tail, Vector3.UP, 0.3, -1.0, {"soft": 0.12, "limp": 0.4})
	s.limb([Vector3(0, 0.54, -0.2), Vector3(0, 0.555, -0.38), Vector3(0, 0.55, -0.56)], [0.11, 0.068, 0.045], hide, {"joint": tail, "blend": 0.07})
	s.limb([Vector3(0, 0.55, -0.56), Vector3(0, 0.52, -0.76), Vector3(0, 0.55, -0.94)], [0.045, 0.026, 0.012], hide, {"joint": tip, "blend": 0.02, "paint2": dark})
	for i in 3:
		s.horn(Vector3(0, 0.535 + i * 0.006, -0.78 - i * 0.06), Vector3(0, 0.6, -1), Vector3(0, 0.1, -0.4), 0.15, 0.018, dark, {"joint": tip, "blend": 0.012, "steps": 2, "paint2": OLD_BONE})
	var leg := _leg(s, [Vector3(0.1, 0.52, -0.06), Vector3(0.14, 0.33, 0.08), Vector3(0.14, 0.15, -0.1), Vector3(0.14, 0.035, -0.03)], [0.105, 0.05, 0.027, 0.027], hide, dark, 0.62, 0.0, 0.75)
	s.limb([Vector3(0.14, 0.035, -0.04), Vector3(0.14, 0.025, 0.05)], [0.032, 0.03], dark, {"joint": leg + 2, "pair": true, "blend": 0.02})
	_claws(s, Vector3(0.14, 0.028, 0.05), 3, 0.038, 0.09, 0.019, leg + 2, OLD_BONE)
	s.horn(Vector3(0.112, 0.05, 0.02), Vector3(-0.2, 1, 0.8), Vector3(0, -1.6, 0.6), 0.1, 0.018, BONE, {"joint": leg + 2, "pair": true, "blend": 0.01, "steps": 3})
	var arm := s.joint(Vector3(0.09, 0.57, 0.18), 0, Vector3.RIGHT, 0.25, 1.2, {"pair": HALF, "soft": 0.05, "limp": 0.7})
	s.limb([Vector3(0.09, 0.57, 0.18), Vector3(0.15, 0.45, 0.17), Vector3(0.13, 0.43, 0.32)], [0.046, 0.028, 0.02], hide, {"joint": arm, "pair": true, "blend": 0.03, "paint2": dark})
	_claws(s, Vector3(0.13, 0.43, 0.325), 3, 0.026, 0.1, 0.014, arm, OLD_BONE)
	s.tone = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r < 0.32 or c.r > 0.42:
			return c  # only the hide
		var stripe := smoothstep(0.1, 0.55, sin(p.z * 34.0 + sin(p.y * 9.0) * 1.4)) * smoothstep(-0.35, 0.35, n.y)
		return c.lerp(dark, stripe * 0.6).lerp(Color(0.45, 0.415, 0.36), smoothstep(-0.3, -0.8, n.y) * 0.6)
	return {"s": s, "cell": 0.0145, "gait": Vector4(0.045, 2, 0.04, 0.03), "step": 1.0, "height": 1.0, "face": Vector3(0, 0.85, 0.47), "size": 0.5, "grain": Vector3(6, 6, 6), "relief": 0.008}


## A hill that got up: boulders held together by the fire inside. It walks on its fists.
func golem() -> Dictionary:
	var s := Sculptor.new()
	var light := Color(0.45, 0.43, 0.395)
	var deep := Color(0.31, 0.295, 0.28)
	s.chip = 0.012
	var stone := func(at: Vector3, radii: Vector3, tilt: Vector3, more := {}) -> void:
		var m := {"blend": 0.008, "tilt": tilt, "rough": 0.95}
		m.merge(more, true)
		s.rock(at, radii, deep.lerp(light, smoothstep(0.2, 1.0, at.y)), m)
	var fire := {"heat": 1.75, "blend": 0.01, "rough": 1.0}
	s.ball(Vector3(0, 0.76, 0.02), Vector3(0.21, 0.24, 0.15), EMBER, fire)
	stone.call(Vector3(0, 0.49, -0.01), Vector3(0.2, 0.12, 0.17), Vector3(0, 10, 4))
	stone.call(Vector3(0.115, 0.69, 0.08), Vector3(0.14, 0.13, 0.13), Vector3(10, 20, 14))
	stone.call(Vector3(-0.125, 0.665, 0.07), Vector3(0.135, 0.115, 0.14), Vector3(0, -25, -10))
	stone.call(Vector3(0.0, 0.73, -0.11), Vector3(0.23, 0.2, 0.14), Vector3(12, 0, 5))
	stone.call(Vector3(0.145, 0.92, 0.08), Vector3(0.18, 0.14, 0.16), Vector3(0, 15, 12))
	stone.call(Vector3(-0.155, 0.93, 0.07), Vector3(0.17, 0.15, 0.17), Vector3(8, -10, -14))
	stone.call(Vector3(0.05, 1.03, -0.12), Vector3(0.3, 0.19, 0.2), Vector3(-14, 8, 6))  # the hump
	stone.call(Vector3(-0.13, 1.14, -0.15), Vector3(0.17, 0.12, 0.15), Vector3(-10, 30, 14))
	stone.call(Vector3(0.17, 1.16, -0.1), Vector3(0.1, 0.13, 0.09), Vector3(-20, 10, -20))
	var head := s.joint(Vector3(0, 0.98, 0.12), 0, Vector3.UP, 0.12, 0.8, {"soft": 0.03, "limp": 0.4})
	stone.call(Vector3(0, 0.98, 0.26), Vector3(0.105, 0.09, 0.11), Vector3(12, 0, 0), {"joint": head})
	stone.call(Vector3(0, 1.055, 0.29), Vector3(0.13, 0.055, 0.1), Vector3(18, 0, 3), {"joint": head, "seed": 3})
	stone.call(Vector3(0, 0.895, 0.29), Vector3(0.1, 0.055, 0.09), Vector3(-6, 0, 0), {"joint": head})
	s.eye(Vector3(0.05, 0.985, 0.365), Vector3(1, 0.35, -0.3), 0.032, 0.0155)
	var arm := s.joint(Vector3(0.33, 0.98, 0.0), 0, Vector3.RIGHT, -0.3, HALF, {"pair": HALF, "soft": 0.03, "limp": 0.4})
	var elbow := s.joint(Vector3(0.47, 0.64, 0.04), arm, Vector3.RIGHT, 0.0, HALF, {"pair": HALF, "lift": -0.35, "soft": 0.03, "limp": -0.6})
	s.limb([Vector3(0.36, 0.96, 0.0), Vector3(0.47, 0.6, 0.05)], [0.075, 0.066], EMBER, fire.merged({"joint": arm, "pair": true}))
	stone.call(Vector3(0.375, 1.02, -0.01), Vector3(0.19, 0.16, 0.18), Vector3(0, 10, -18), {"joint": arm, "pair": true})
	stone.call(Vector3(0.42, 1.14, -0.05), Vector3(0.11, 0.09, 0.12), Vector3(10, 30, -30), {"joint": arm, "pair": true, "seed": 5})
	stone.call(Vector3(0.45, 0.775, 0.02), Vector3(0.115, 0.13, 0.12), Vector3(0, 0, 14), {"joint": arm, "pair": true})
	s.limb([Vector3(0.47, 0.6, 0.05), Vector3(0.485, 0.25, 0.12)], [0.066, 0.066], EMBER, fire.merged({"joint": elbow, "pair": true}))
	stone.call(Vector3(0.48, 0.48, 0.07), Vector3(0.15, 0.17, 0.15), Vector3(-10, 0, 4), {"joint": elbow, "pair": true})
	stone.call(Vector3(0.485, 0.19, 0.13), Vector3(0.16, 0.15, 0.17), Vector3(0, 12, 0), {"joint": elbow, "pair": true})
	stone.call(Vector3(0.54, 0.12, 0.27), Vector3(0.07, 0.08, 0.06), Vector3(0, 0, 4), {"joint": elbow, "pair": true})
	stone.call(Vector3(0.42, 0.115, 0.27), Vector3(0.06, 0.08, 0.07), Vector3(0, 10, -4), {"joint": elbow, "pair": true})
	var leg := s.joint(Vector3(0.14, 0.45, 0.0), 0, Vector3.RIGHT, -0.32, 0.0, {"pair": HALF, "soft": 0.03, "limp": 0.4})
	stone.call(Vector3(0.155, 0.31, 0.01), Vector3(0.12, 0.15, 0.125), Vector3(0, 0, 8), {"joint": leg, "pair": true})
	stone.call(Vector3(0.17, 0.09, 0.03), Vector3(0.14, 0.1, 0.17), Vector3(0, 8, 0), {"joint": leg, "pair": true})
	s.tone = func(p: Vector3, n: Vector3, c: Color) -> Color:  # moss where the rain falls
		var patch := s.noise.get_noise_3dv(p * 3.0 + Vector3(4, 0, 0)) + 0.35 * s.noise.get_noise_3dv(p * 11.0)
		return c.lerp(Color(0.205, 0.245, 0.125), smoothstep(0.35, 0.8, n.y) * smoothstep(-0.12, 0.1, patch) * smoothstep(0.4, 0.8, p.y) * smoothstep(0.65, 0.5, c.r))
	return {"s": s, "death": Vector3(0.25, 0.0, 0.5), "cell": 0.0185, "gait": Vector4(0.03, 2, 0.06, 0.03), "step": 0.62, "height": 1.2, "face": Vector3(0, 0.98, 0.15), "size": 0.8, "grain": Vector3(5, 5, 5), "relief": 0.014}


## A tattered cloak with nobody in it but two embers and a pair of long hands.
func wraith() -> Dictionary:
	var s := Sculptor.new()
	var cloth := Color(0.31, 0.305, 0.315)
	var hem := Color(0.165, 0.16, 0.175)
	var plain := {"rough": 0.95}
	s.cloak(Vector3(0, 0.94, -0.01), Vector3(0, 0.05, -0.2), 0.12, 0.29, cloth, {"paint2": hem, "folds": 7, "fold": 0.17, "ragged": 0.42, "blend": 0.03, "rough": 0.95})
	s.cloak(Vector3(0, 0.98, -0.01), Vector3(0, 0.58, -0.03), 0.09, 0.29, cloth.darkened(0.22), {"paint2": hem.lightened(0.05), "folds": 6, "fold": 0.12, "ragged": 0.45, "blend": 0.012, "rough": 0.95})  # over its shoulders
	s.ball(Vector3(0, 1.02, 0.02), Vector3(0.14, 0.165, 0.17), cloth, {"blend": 0.05, "rough": 0.95, "tilt": Vector3(20, 0, 0)})  # the hood
	s.horn(Vector3(0, 1.12, -0.06), Vector3(0, 0.35, -1), Vector3(0, -0.8, -0.2), 0.24, 0.095, cloth, {"blend": 0.06, "steps": 3, "rough": 0.95})
	s.limb([Vector3(0.0, 1.185, 0.075), Vector3(0.1, 1.11, 0.13), Vector3(0.12, 0.98, 0.16), Vector3(0.06, 0.88, 0.15)], [0.032, 0.032, 0.03, 0.028], cloth, {"pair": true, "blend": 0.025, "rough": 0.95})  # its edge
	s.ball(Vector3(0, 1.03, 0.175), Vector3(0.093, 0.135, 0.12), PIT, {"carve": true, "blend": 0.015, "tilt": Vector3(-32, 0, 0)})
	s.eye(Vector3(0.037, 1.035, 0.075), Vector3(1, 0.4, -0.2), 0.034, 0.018)
	var arm := s.joint(Vector3(0.17, 0.84, 0.0), 0, Vector3.RIGHT, 0.16, 0.0, {"pair": 1.3, "soft": 0.06, "limp": 0.8})
	s.limb([Vector3(0.14, 0.86, 0.0), Vector3(0.27, 0.68, 0.12), Vector3(0.225, 0.665, 0.31)], [0.075, 0.066, 0.088], cloth, {"joint": arm, "pair": true, "blend": 0.03, "rough": 0.95, "paint2": cloth.darkened(0.25)})
	for i in 3:  # the sleeve hangs down in rags
		s.horn(Vector3(0.235, 0.62, 0.16 + i * 0.07), Vector3(0, -1, -0.1), Vector3(0, 0, -0.3), 0.16 + 0.07 * (i % 2), 0.055, cloth.darkened(0.25), {"joint": arm, "pair": true, "blend": 0.03, "steps": 2, "flat": Vector3(1, 0, 0.3), "thin": 0.4, "paint2": hem, "rough": 0.95})
	s.ball(Vector3(0.222, 0.665, 0.375), Vector3(0.062, 0.055, 0.055), PIT, {"joint": arm, "pair": true, "carve": true, "blend": 0.012})
	s.limb([Vector3(0.222, 0.66, 0.31), Vector3(0.213, 0.66, 0.44)], [0.024, 0.03], OLD_BONE, {"joint": arm, "pair": true, "blend": 0.008})
	for i in 4:
		var x := 0.213 + (i - 1.5) * 0.028
		s.horn(Vector3(x, 0.66, 0.44), Vector3((i - 1.5) * 0.4, 0.4, 1), Vector3(0, -1.5, 0), 0.21, 0.016, OLD_BONE, {"joint": arm, "pair": true, "blend": 0.008, "steps": 4, "paint2": BONE})
	return {"s": s, "death": Vector3(0.3, 0.02, 0.8), "cell": 0.0145, "gait": Vector4(0.05, 1, 0.05, 0.05), "step": 2.6, "height": 1.2, "fly": 0.1, "face": Vector3(0, 0.99, 0.1), "size": 0.5, "grain": Vector3(5, 2.0, 5), "relief": 0.011}


## A horned giant with a bull's skull and fire in its chest.
func horned() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.31, 0.235, 0.205)
	var dark := Color(0.19, 0.15, 0.14)
	s.ball(Vector3(0, 0.62, 0), Vector3(0.18, 0.13, 0.145), dark)
	s.ball(Vector3(0, 0.79, 0.03), Vector3(0.205, 0.18, 0.165), hide, {"blend": 0.08, "heat": 0.35})
	s.ball(Vector3(0, 1.0, 0.02), Vector3(0.29, 0.21, 0.2), hide, {"blend": 0.08, "heat": 0.35})
	s.ball(Vector3(0.12, 1.02, 0.135), Vector3(0.14, 0.11, 0.095), hide, {"pair": true, "blend": 0.025, "heat": 0.7})  # chest
	for i in 2:
		s.ball(Vector3(0.06, 0.85 - i * 0.09, 0.155 - i * 0.01), Vector3(0.062, 0.05, 0.05), hide, {"pair": true, "blend": 0.02, "heat": 0.6})
	s.ball(Vector3(0, 1.14, -0.07), Vector3(0.24, 0.16, 0.18), dark, {"blend": 0.06})
	var head := s.joint(Vector3(0, 1.14, 0.12), 0, Vector3.RIGHT, 0.06, 0.5, {"cycles": 2, "soft": 0.07, "limp": 0.5})
	s.ball(Vector3(0, 1.17, 0.22), Vector3(0.115, 0.125, 0.125), dark, {"joint": head, "blend": 0.05})
	s.ball(Vector3(0, 1.225, 0.265), Vector3(0.105, 0.075, 0.105), BONE, {"joint": head, "blend": 0.015, "rough": 0.55, "tilt": Vector3(30, 0, 0)})  # the skull
	s.limb([Vector3(0, 1.2, 0.33), Vector3(0, 1.1, 0.46)], [0.07, 0.05], BONE, {"joint": head, "blend": 0.03, "rough": 0.55})
	s.ball(Vector3(0.07, 1.235, 0.31), Vector3(0.05, 0.03, 0.05), BONE, {"joint": head, "pair": true, "blend": 0.02, "rough": 0.55, "tilt": Vector3(30, 0, 24)})  # brows
	s.ball(Vector3(0.022, 1.095, 0.505), Vector3(0.014, 0.026, 0.02), PIT, {"joint": head, "pair": true, "carve": true, "blend": 0.006, "tilt": Vector3(0, 0, -14)})
	s.limb([Vector3(0, 1.08, 0.28), Vector3(0, 1.0, 0.4)], [0.062, 0.04], OLD_BONE, {"joint": head, "blend": 0.015})
	for i in 3:
		s.horn(Vector3(0.046 - i * 0.008, 1.09 - i * 0.022, 0.39 + i * 0.035), Vector3(0.1, -1, 0.1), Vector3.ZERO, 0.05, 0.014, BONE, {"joint": head, "pair": true, "blend": 0.006, "steps": 1})
	s.eye(Vector3(0.076, 1.19, 0.345), Vector3(1, 0.6, -1), 0.036, 0.017)
	s.limb([Vector3(0.08, 1.265, 0.21), Vector3(0.21, 1.32, 0.17), Vector3(0.34, 1.36, 0.22), Vector3(0.395, 1.44, 0.35), Vector3(0.37, 1.53, 0.46)], [0.062, 0.06, 0.05, 0.033, 0.007], BONE, {"joint": head, "pair": true, "blend": 0.014, "rough": 0.45, "paint2": OLD_BONE})
	for i in 9:  # a mane down its back
		var u := i / 8.0
		for x: float in [0.0, 0.07]:
			s.horn(Vector3(x, 1.3, 0.16).lerp(Vector3(x, 0.98, -0.24), u) + Vector3(0, 0.05 * sin(u * PI), -0.05 * sin(u * PI)), Vector3(x * 5.0, 1.0 - u * 0.6, -0.9), Vector3(0, -0.6, -0.4), 0.2 - x, 0.044, dark, {"joint": head if i < 2 else 0, "pair": x > 0.0, "blend": 0.03, "steps": 3})
	var arm := s.joint(Vector3(0.3, 1.1, 0.0), 0, Vector3.RIGHT, -0.45, HALF, {"pair": HALF, "soft": 0.09, "limp": 0.5})
	var elbow := s.joint(Vector3(0.44, 0.8, -0.01), arm, Vector3.RIGHT, -0.12, HALF, {"pair": HALF, "soft": 0.06, "limp": -0.7})
	s.ball(Vector3(0.325, 1.1, 0.0), Vector3(0.15, 0.15, 0.15), hide, {"joint": arm, "pair": true, "blend": 0.05, "heat": 0.35})
	s.limb([Vector3(0.345, 1.06, 0.0), Vector3(0.44, 0.8, -0.01)], [0.112, 0.08], hide, {"joint": arm, "pair": true, "blend": 0.03})
	s.limb([Vector3(0.44, 0.8, -0.01), Vector3(0.455, 0.67, 0.07), Vector3(0.44, 0.52, 0.14)], [0.082, 0.1, 0.066], hide, {"joint": elbow, "pair": true, "blend": 0.03, "paint2": dark, "heat": 0.25})
	s.ball(Vector3(0.435, 0.445, 0.175), Vector3(0.08, 0.085, 0.085), dark, {"joint": elbow, "pair": true, "blend": 0.03})
	_claws(s, Vector3(0.435, 0.4, 0.23), 4, 0.04, 0.11, 0.022, elbow, OLD_BONE)
	for i in 3:  # spikes on its shoulders and arms
		s.horn(Vector3(0.29 + i * 0.075, 1.235 - i * 0.055, -0.02), Vector3(0.35 + i * 0.35, 1, -0.25), Vector3(-0.35, 0.1, 0), 0.2 - i * 0.045, 0.045 - i * 0.007, BONE, {"joint": arm, "pair": true, "blend": 0.015, "steps": 3, "rough": 0.5, "paint2": OLD_BONE})
	for i in 3:
		s.horn(Vector3(0.5, 0.77 - i * 0.075, -0.02 + i * 0.035), Vector3(1, 0.2, -1), Vector3(0, 0.6, 0), 0.11 - i * 0.02, 0.026, OLD_BONE, {"joint": elbow, "pair": true, "blend": 0.012, "steps": 2, "rough": 0.5})
	s.cloak(Vector3(0, 0.67, 0), Vector3(0, 0.27, -0.01), 0.185, 0.25, Color(0.2, 0.165, 0.135), {"paint2": dark, "folds": 6, "fold": 0.1, "ragged": 0.5, "blend": 0.012, "rough": 0.95})  # a hide round its hips
	s.limb([Vector3(0.0, 0.655, 0.175), Vector3(0.13, 0.665, 0.135), Vector3(0.195, 0.67, 0.0), Vector3(0.13, 0.665, -0.14), Vector3(0, 0.655, -0.175)], [0.03, 0.028, 0.028, 0.028, 0.03], CLAW, {"pair": true, "blend": 0.01, "rough": 0.6})
	s.ball(Vector3(0, 0.65, 0.2), Vector3(0.055, 0.055, 0.03), BONE, {"blend": 0.008, "rough": 0.5})
	var leg := _leg(s, [Vector3(0.12, 0.56, 0.0), Vector3(0.16, 0.32, 0.06), Vector3(0.16, 0.18, -0.05), Vector3(0.16, 0.06, 0.0)], [0.125, 0.085, 0.056, 0.06], hide, dark, 0.42, 0.0, 0.5)
	s.ball(Vector3(0.16, 0.045, 0.03), Vector3(0.085, 0.052, 0.105), CLAW, {"joint": leg + 2, "pair": true, "blend": 0.015, "rough": 0.4})
	return {"s": s, "death": Vector3(1.3, 0.25, 0.1), "cell": 0.0185, "gait": Vector4(0.035, 2, 0.05, 0.03), "step": 0.82, "height": 1.5, "face": Vector3(0, 1.18, 0.2), "size": 0.8, "grain": Vector3(6, 4, 6), "relief": 0.012}


## A black drake with a furnace in its belly.
func drake() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.2, 0.185, 0.19)
	var dark := Color(0.13, 0.12, 0.128)
	var skin := Color(0.235, 0.155, 0.14)
	s.ball(Vector3(0, 0.72, -0.12), Vector3(0.135, 0.135, 0.34), hide, {"heat": 0.4})
	s.ball(Vector3(0, 0.75, 0.18), Vector3(0.175, 0.18, 0.23), hide, {"blend": 0.08, "heat": 0.6})
	s.ball(Vector3(0, 0.665, 0.17), Vector3(0.115, 0.115, 0.21), OLD_BONE.darkened(0.4), {"blend": 0.02, "heat": 1.0})  # the belly
	s.ball(Vector3(0, 0.64, -0.12), Vector3(0.088, 0.08, 0.27), OLD_BONE.darkened(0.4), {"blend": 0.02, "heat": 0.9})
	# A long neck stretched out in front of it, and a narrow head.
	var neck := s.joint(Vector3(0, 0.82, 0.32), 0, Vector3.RIGHT, 0.09, 0.0, {"soft": 0.12, "limp": 0.5})
	var head := s.joint(Vector3(0, 1.0, 0.86), neck, Vector3.RIGHT, 0.12, 0.9, {"soft": 0.08, "limp": 0.4})
	s.limb([Vector3(0, 0.78, 0.28), Vector3(0, 0.9, 0.5), Vector3(0, 1.0, 0.68), Vector3(0, 1.02, 0.88)], [0.135, 0.096, 0.076, 0.07], hide, {"joint": neck, "blend": 0.09, "heat": 0.35})
	s.limb([Vector3(0, 0.72, 0.36), Vector3(0, 0.84, 0.54), Vector3(0, 0.945, 0.72)], [0.09, 0.06, 0.045], OLD_BONE.darkened(0.4), {"joint": neck, "blend": 0.02, "heat": 0.9})
	s.ball(Vector3(0, 1.03, 0.94), Vector3(0.086, 0.07, 0.11), hide, {"joint": head})
	s.limb([Vector3(0, 1.025, 1.0), Vector3(0, 0.98, 1.24)], [0.062, 0.036], hide, {"joint": head, "blend": 0.04})
	s.ball(Vector3(0, 0.995, 1.26), Vector3(0.036, 0.026, 0.036), dark, {"joint": head, "blend": 0.02})
	s.limb([Vector3(0, 1.085, 0.94), Vector3(0, 1.05, 1.12), Vector3(0, 1.025, 1.24)], [0.032, 0.022, 0.015], dark, {"joint": head, "blend": 0.02})
	var jaw := s.joint(Vector3(0, 0.98, 0.95), head, Vector3.RIGHT, 0.08, 0.3, {"soft": 0.02, "limp": 0.3})
	s.limb([Vector3(0, 0.965, 0.95), Vector3(0, 0.915, 1.18)], [0.044, 0.022], dark, {"joint": jaw, "blend": 0.015})
	s.limb([Vector3(0, 0.985, 0.98), Vector3(0, 0.945, 1.13)], [0.026, 0.016], EMBER, {"joint": jaw, "heat": 1.4, "blend": 0.004})
	for i in 4:
		s.horn(Vector3(0.043 - i * 0.004, 0.985 - i * 0.011, 1.04 + i * 0.055), Vector3(0.1, -1, 0), Vector3.ZERO, [0.036, 0.046, 0.036, 0.05][i], 0.01, BONE, {"joint": head, "pair": true, "blend": 0.004, "steps": 1})
	for i in 2:
		s.horn(Vector3(0.026, 0.945 - i * 0.018, 1.07 + i * 0.07), Vector3(0.1, 1, 0), Vector3.ZERO, 0.036, 0.009, BONE, {"joint": jaw, "pair": true, "blend": 0.004, "steps": 1})
	s.ball(Vector3(0.062, 1.077, 1.0), Vector3(0.036, 0.02, 0.07), dark, {"joint": head, "pair": true, "blend": 0.015, "tilt": Vector3(16, -10, 18)})
	s.eye(Vector3(0.074, 1.05, 1.035), Vector3(1, 0.7, -1.6), 0.032, 0.013)
	s.limb([Vector3(0.05, 1.08, 0.9), Vector3(0.105, 1.125, 0.74), Vector3(0.14, 1.14, 0.55), Vector3(0.135, 1.21, 0.37)], [0.042, 0.036, 0.025, 0.006], BONE, {"joint": head, "pair": true, "blend": 0.014, "rough": 0.45, "paint2": OLD_BONE})
	s.horn(Vector3(0.08, 1.03, 0.88), Vector3(0.8, 0.1, -1.2), Vector3(-0.3, 0.4, -0.6), 0.2, 0.027, BONE, {"joint": head, "pair": true, "blend": 0.012, "steps": 3, "paint2": OLD_BONE})
	s.horn(Vector3(0.075, 0.975, 0.92), Vector3(0.8, -0.3, -1.1), Vector3(-0.3, 0.4, -0.5), 0.13, 0.02, OLD_BONE, {"joint": head, "pair": true, "blend": 0.012, "steps": 3})
	var tail := s.joint(Vector3(0, 0.7, -0.4), 0, Vector3.UP, 0.12, 0.0, {"soft": 0.12, "limp": 0.3})
	var tip := s.joint(Vector3(0, 0.62, -0.95), tail, Vector3.UP, 0.28, -1.0, {"soft": 0.15, "limp": 0.4})
	s.limb([Vector3(0, 0.7, -0.38), Vector3(0, 0.645, -0.68), Vector3(0, 0.62, -0.95)], [0.115, 0.07, 0.048], hide, {"joint": tail, "blend": 0.08})
	s.limb([Vector3(0, 0.62, -0.95), Vector3(0, 0.63, -1.25), Vector3(0, 0.69, -1.52)], [0.048, 0.028, 0.015], hide, {"joint": tip, "blend": 0.02, "paint2": dark})
	s.limb([Vector3(0, 0.68, -1.46), Vector3(0, 0.72, -1.57), Vector3(0, 0.79, -1.78)], [0.026, 0.08, 0.01], OLD_BONE, {"joint": tip, "blend": 0.02, "flat": Vector3(0, 1, 0.35), "thin": 0.3})
	s.horn(Vector3(0.045, 0.72, -1.56), Vector3(1, 0, 0.5), Vector3(-0.6, 0, -1.2), 0.1, 0.024, OLD_BONE, {"joint": tip, "pair": true, "blend": 0.012, "steps": 2})
	for i in 20:  # spikes from the head to the tail
		var u := i / 19.0
		var p: Vector3
		var on := 0
		if u < 0.32:
			p = Vector3(0, 1.075, 0.8).lerp(Vector3(0, 0.94, 0.38), u / 0.32)
			on = neck
		elif u < 0.62:
			p = Vector3(0, 0.92, 0.32).lerp(Vector3(0, 0.825, -0.4), (u - 0.32) / 0.3)
		else:
			p = Vector3(0, 0.8, -0.43).lerp(Vector3(0, 0.655, -1.25), (u - 0.62) / 0.38)
			on = tail if p.z > -0.95 else tip
		s.horn(p, Vector3(0, 1, -0.9), Vector3(0, -0.3, -0.5), 0.18 - 0.13 * absf(u - 0.38), 0.032, dark, {"joint": on, "blend": 0.018, "steps": 2, "flat": Vector3.RIGHT, "thin": 0.6, "paint2": OLD_BONE})
	var inner := s.joint(Vector3(0.11, 0.88, 0.16), 0, Vector3.BACK, 0.5, 0.0, {"pair": 0.0, "limp": -0.3})
	var outer := s.joint(Vector3(0.52, 1.05, 0.16), inner, Vector3.BACK, 0.42, -0.9, {"pair": 0.0, "limp": -1.0})
	var elbow := Vector3(0.52, 1.07, 0.24)
	s.limb([Vector3(0.11, 0.86, 0.16), Vector3(0.32, 1.01, 0.1), elbow], [0.075, 0.046, 0.034], hide, {"joint": inner, "pair": true, "blend": 0.06})
	var tips := [Vector3(1.46, 1.03, 0.12), Vector3(1.47, 0.95, -0.34), Vector3(1.18, 0.9, -0.68), Vector3(0.76, 0.87, -0.8)]
	for t: Vector3 in tips:
		s.limb([elbow, elbow.lerp(t, 0.5) + Vector3(0, 0.05, 0.05), t], [0.031, 0.021, 0.008], hide, {"joint": outer, "pair": true, "blend": 0.015})
	s.horn(elbow, Vector3(0.1, 0.8, 1), Vector3(0, -0.8, 0), 0.15, 0.024, BONE, {"joint": outer, "pair": true, "blend": 0.01, "steps": 3})
	_wing(s, Vector3(0.11, 0.88, 0.16), elbow, tips, Vector3(0.09, 0.72, -0.42), skin, [inner, outer, elbow.x])
	# In the air it holds its legs close: the front ones under its chest, the hind ones along its tail.
	var arm := s.joint(Vector3(0.12, 0.66, 0.2), 0, Vector3.RIGHT, 0.06, 0.0, {"pair": 0.4, "soft": 0.06, "limp": 0.6})
	s.limb([Vector3(0.11, 0.68, 0.22), Vector3(0.17, 0.55, 0.12), Vector3(0.14, 0.565, 0.3)], [0.075, 0.04, 0.026], hide, {"joint": arm, "pair": true, "blend": 0.05, "paint2": dark})
	var thigh := s.joint(Vector3(0.1, 0.68, -0.28), 0, Vector3.RIGHT, 0.06, 1.0, {"pair": 0.4, "soft": 0.06, "limp": 0.6})
	s.limb([Vector3(0.1, 0.68, -0.26), Vector3(0.17, 0.58, -0.36), Vector3(0.145, 0.56, -0.58), Vector3(0.14, 0.52, -0.68)], [0.085, 0.056, 0.032, 0.026], hide, {"joint": thigh, "pair": true, "blend": 0.05, "paint2": dark})
	for i in 3:
		var x := (i - 1) * 0.034
		s.horn(Vector3(0.14 + x, 0.555, 0.31), Vector3(x * 4.0, -0.5, 1), Vector3(0, -1.2, -0.6), 0.1, 0.016, OLD_BONE, {"joint": arm, "pair": true, "blend": 0.01, "steps": 2})
		s.horn(Vector3(0.14 + x, 0.515, -0.69), Vector3(x * 4.0, -0.6, -1), Vector3(0, -0.8, 0.8), 0.12, 0.018, OLD_BONE, {"joint": thigh, "pair": true, "blend": 0.01, "steps": 2})
	return {"s": s, "death": Vector3(0.5, 0.1, 0.35), "cell": 0.0185, "gait": Vector4(0.05, 1, 0.02, 0.05), "step": 1.5, "height": 1.35, "fly": 0.3, "face": Vector3(0, 1.02, 0.86), "size": 0.72, "grain": Vector3(6, 6, 6), "relief": 0.011}


## The crawlers' mother, dragging a sac so full of young that it bursts when she falls.
func brood() -> Dictionary:
	var s := Sculptor.new()
	var hide := Color(0.2, 0.165, 0.145)
	var plate := Color(0.29, 0.225, 0.18)
	var sac := Color(0.43, 0.325, 0.26)
	# The sac, sagging behind her, and what lies curled up in it.
	var belly := s.joint(Vector3(0, 0.3, -0.02), 0, Vector3.UP, 0.07, 0.4, {"soft": 0.16, "limp": 0.2})
	s.ball(Vector3(0, 0.36, -0.3), Vector3(0.265, 0.255, 0.33), sac, {"joint": belly, "heat": 0.55, "rough": 0.5})
	s.ball(Vector3(0, 0.27, -0.36), Vector3(0.27, 0.19, 0.27), sac, {"joint": belly, "blend": 0.09, "heat": 0.55, "rough": 0.5})
	for at: Array in [[Vector3(0.15, 0.49, -0.2), 0.105, 1.22], [Vector3(0.2, 0.36, -0.42), 0.11, 1.12], [Vector3(0.09, 0.53, -0.41), 0.1, 1.28], [Vector3(0.14, 0.24, -0.56), 0.095, 0.7]]:
		s.ball(at[0], Vector3(at[1], at[1] * 0.92, at[1] * 1.1), sac.lightened(0.05), {"joint": belly, "pair": true, "blend": 0.035, "heat": at[2], "rough": 0.42})
	for i in 4:  # its bands, stretched far apart
		var u := i / 3.0
		var z := -0.08 - u * 0.4
		var wide := 0.265 * sqrt(maxf(1.0 - pow((z + 0.3) / 0.36, 2.0), 0.05)) + 0.014
		var band := []
		for k in 9:
			var a := (k - 4) * 0.36
			band.append(Vector3(sin(a) * wide, 0.355 + cos(a) * wide * 0.96, z - 0.02 * cos(a * 2.0)))
		s.limb(band, [0.01, 0.016, 0.021, 0.024, 0.026, 0.024, 0.021, 0.016, 0.01], plate, {"joint": belly, "blend": 0.018, "rough": 0.5})
		for x: float in [0.0, 0.09]:
			s.horn(Vector3(x, 0.36 + sqrt(maxf(wide * wide - x * x, 0.0)) * 0.98, z), Vector3(x * 5.0, 1, -0.7), Vector3(0, -0.2, -0.6), 0.12 - 0.02 * i - x * 0.4, 0.024, OLD_BONE, {"joint": belly, "pair": x > 0.0, "blend": 0.014, "steps": 2, "rough": 0.5})
	for i in 3:
		s.horn(Vector3(0.05 + i * 0.045, 0.2 + i * 0.05, -0.6 + i * 0.03), Vector3(0.5 + i * 0.3, -0.1 + i * 0.2, -1), Vector3(0, 0.6, 0), 0.13, 0.022, OLD_BONE, {"joint": belly, "pair": true, "blend": 0.014, "steps": 2})
	# In front of it she is all shield and jaws, like the crawlers.
	s.ball(Vector3(0, 0.25, 0.1), Vector3(0.16, 0.115, 0.22), hide)
	for i in 2:
		s.ball(Vector3(0, 0.325 - i * 0.02, 0.06 + i * 0.13), Vector3(0.235 - i * 0.02, 0.1, 0.12), plate, {"tilt": Vector3(16, 0, 0), "blend": 0.005, "rough": 0.5, "rim": Color(OLD_BONE, 0.5)})
	s.limb([Vector3(0, 0.36, 0.31), Vector3(0, 0.42, 0.17), Vector3(0, 0.43, 0.02)], [0.016, 0.03, 0.012], plate.lightened(0.12), {"blend": 0.03, "rough": 0.5})
	for i in 2:
		s.horn(Vector3(0.18, 0.32, 0.2 - i * 0.13), Vector3(1, 0.4, 0.5 - i * 0.7), Vector3(-0.2, 0.3, 0.6), 0.17 - i * 0.03, 0.036, OLD_BONE, {"pair": true, "blend": 0.015, "steps": 3})
	var head := s.joint(Vector3(0, 0.23, 0.32), 0, Vector3.UP, 0.12, 0.6, {"soft": 0.05})
	s.ball(Vector3(0, 0.215, 0.39), Vector3(0.12, 0.085, 0.1), hide, {"joint": head})
	s.ball(Vector3(0, 0.255, 0.375), Vector3(0.115, 0.06, 0.09), plate, {"joint": head, "blend": 0.01, "rough": 0.5, "tilt": Vector3(18, 0, 0), "rim": Color(OLD_BONE, 0.4)})
	s.horn(Vector3(0.07, 0.185, 0.45), Vector3(1.0, -0.15, 1), Vector3(-2.3, 0, 0.5), 0.26, 0.038, BONE, {"joint": head, "pair": true, "blend": 0.015, "steps": 5, "rough": 0.45, "paint2": OLD_BONE})
	s.eye(Vector3(0.066, 0.245, 0.465), Vector3(1, 0.35, -0.6), 0.034, 0.016)
	for i in 3:
		var z := 0.24 - i * 0.15
		var lean := (1 - i) * 0.13
		var at := HALF * (i % 2)
		var hip := s.joint(Vector3(0.15, 0.25, z), 0, Vector3.UP, 0.34, at, {"pair": HALF, "soft": 0.05, "limp": (1 - i) * 0.5})
		var knee := s.joint(Vector3(0.38, 0.42, z + lean * 0.6), hip, Vector3.BACK, 0.0, at + HALF, {"pair": HALF, "lift": 0.36, "soft": 0.03, "limp": -1.2})
		s.limb([Vector3(0.14, 0.25, z), Vector3(0.38, 0.42, z + lean * 0.6)], [0.05, 0.036], hide, {"joint": hip, "pair": true, "blend": 0.03})
		s.horn(Vector3(0.37, 0.425, z + lean * 0.6), Vector3(0.3, 1, 0), Vector3.ZERO, 0.08, 0.022, OLD_BONE, {"joint": hip, "pair": true, "blend": 0.015, "steps": 1})
		s.limb([Vector3(0.38, 0.42, z + lean * 0.6), Vector3(0.475, 0.21, z + lean * 1.1), Vector3(0.52, 0.0, z + lean * 1.5)], [0.037, 0.031, 0.009], hide, {"joint": knee, "pair": true, "blend": 0.015, "paint2": OLD_BONE})
	return {"s": s, "death": Vector3(0.2, 0.0, 0.75), "cell": 0.0155, "gait": Vector4(0.014, 2, 0.045, 0.03), "step": 0.56, "height": 0.64, "face": Vector3(0, 0.33, -0.02), "size": 1.05, "from": Vector3(0.75, 0.75, 1.0), "grain": Vector3(5, 5, 5), "relief": 0.008}


## The old one that keeps the others' fire alive: bent under its hides, a stag's skull for a face,
## and on its crook a cage of embers.
func mender() -> Dictionary:
	var s := Sculptor.new()
	var pelt := Color(0.25, 0.205, 0.17)
	var hem := Color(0.145, 0.125, 0.115)
	var fur := Color(0.34, 0.29, 0.235)
	s.cloak(Vector3(0, 0.8, -0.06), Vector3(0, 0.07, -0.05), 0.15, 0.27, pelt, {"paint2": hem, "folds": 6, "fold": 0.13, "ragged": 0.3, "blend": 0.03, "rough": 0.95})
	s.cloak(Vector3(0, 0.93, -0.05), Vector3(0, 0.46, -0.09), 0.13, 0.3, fur, {"paint2": pelt, "folds": 7, "fold": 0.12, "ragged": 0.42, "blend": 0.015, "rough": 0.95})  # a second hide over its shoulders
	s.ball(Vector3(0, 0.89, -0.08), Vector3(0.2, 0.15, 0.17), fur, {"blend": 0.06, "rough": 0.95})  # the hump
	for i in 4:  # the hair stands up along it
		for x: float in [0.0, 0.08, 0.15]:
			var u := i / 3.0
			s.horn(Vector3(x, 1.03 - x * x * 3.0 - 0.09 * u, 0.02 - u * 0.2), Vector3(x * 4.0, 0.8, -1), Vector3(0, -0.9, -0.3), 0.17 - x * 0.3, 0.04, fur, {"pair": x > 0.0, "blend": 0.03, "steps": 3, "paint2": pelt, "rough": 0.95})
	# Its neck comes out low between the shoulders.
	var head := s.joint(Vector3(0, 0.86, 0.08), 0, Vector3.RIGHT, 0.07, 0.5, {"cycles": 2, "soft": 0.08, "limp": 0.5})
	s.limb([Vector3(0, 0.88, 0.02), Vector3(0, 0.89, 0.2)], [0.115, 0.082], pelt, {"joint": head, "blend": 0.06, "rough": 0.95})
	s.ball(Vector3(0, 0.915, 0.255), Vector3(0.078, 0.076, 0.1), hem, {"joint": head})
	s.ball(Vector3(0, 0.95, 0.25), Vector3(0.076, 0.056, 0.105), BONE, {"joint": head, "blend": 0.012, "rough": 0.55, "tilt": Vector3(16, 0, 0)})  # the skull
	s.ball(Vector3(0.055, 0.945, 0.295), Vector3(0.034, 0.024, 0.052), BONE, {"joint": head, "pair": true, "blend": 0.015, "rough": 0.55, "tilt": Vector3(22, -18, 20)})
	s.limb([Vector3(0, 0.935, 0.31), Vector3(0, 0.85, 0.44), Vector3(0, 0.78, 0.5)], [0.046, 0.034, 0.018], BONE, {"joint": head, "blend": 0.02, "rough": 0.55})
	s.ball(Vector3(0.013, 0.79, 0.507), Vector3(0.01, 0.022, 0.014), PIT, {"joint": head, "pair": true, "carve": true, "blend": 0.006, "tilt": Vector3(30, 0, 0)})
	s.eye(Vector3(0.056, 0.905, 0.33), Vector3(1, 0.5, -1.1), 0.03, 0.0145)
	for i in 5:  # a beard of cords and small bones
		s.horn(Vector3(0.02 * (i - 2), 0.8 + 0.01 * absf(i - 2.0), 0.3 + 0.015 * (i % 2)), Vector3(0, -1, 0.1), Vector3(0, 0, -0.2), 0.2 + 0.05 * (i % 2), 0.026, pelt, {"joint": head, "blend": 0.03, "steps": 3, "paint2": OLD_BONE})
	# The antlers.
	var beam := [Vector3(0.045, 0.99, 0.22), Vector3(0.14, 1.1, 0.14), Vector3(0.265, 1.2, 0.12), Vector3(0.325, 1.34, 0.18), Vector3(0.3, 1.47, 0.25)]
	s.limb(beam, [0.032, 0.029, 0.025, 0.018, 0.006], OLD_BONE.lerp(BONE, 0.5), {"joint": head, "pair": true, "blend": 0.014, "rough": 0.5, "paint2": BONE})
	for tine: Array in [[beam[1], Vector3(-0.1, 1, 0.7), 0.2], [beam[2], Vector3(0.1, 1, -0.5), 0.2], [beam[2], Vector3(0.9, 0.5, 0.4), 0.16], [beam[3], Vector3(0.8, 1, -0.3), 0.14]]:
		s.horn(tine[0], tine[1], Vector3(-0.3, 0.6, 0.2), tine[2], 0.021, OLD_BONE.lerp(BONE, 0.5), {"joint": head, "pair": true, "blend": 0.014, "steps": 3, "rough": 0.5, "paint2": BONE})
	# The crook in its right hand, and the embers it carries.
	var arm := s.joint(Vector3(-0.17, 0.82, 0.02), 0, Vector3.RIGHT, 0.11, 0.0, {"soft": 0.05, "limp": 0.6})
	s.limb([Vector3(-0.15, 0.82, 0.02), Vector3(-0.3, 0.68, 0.08), Vector3(-0.33, 0.72, 0.24)], [0.075, 0.066, 0.05], fur, {"joint": arm, "blend": 0.03, "rough": 0.95, "paint2": pelt})
	for i in 2:
		s.horn(Vector3(-0.31, 0.66, 0.12 + i * 0.08), Vector3(0, -1, -0.1), Vector3(0, 0, -0.3), 0.2 - i * 0.05, 0.05, pelt, {"joint": arm, "blend": 0.03, "steps": 2, "flat": Vector3(1, 0, 0.3), "thin": 0.4, "rough": 0.95, "paint2": hem})
	s.ball(Vector3(-0.335, 0.73, 0.28), Vector3(0.036, 0.042, 0.036), OLD_BONE, {"joint": arm, "blend": 0.015})
	s.limb([Vector3(-0.35, 0.02, 0.34), Vector3(-0.335, 0.4, 0.29), Vector3(-0.34, 0.8, 0.275), Vector3(-0.33, 1.15, 0.25), Vector3(-0.32, 1.36, 0.27), Vector3(-0.31, 1.44, 0.37), Vector3(-0.31, 1.39, 0.47)], [0.017, 0.021, 0.024, 0.024, 0.024, 0.022, 0.012], Color(0.2, 0.155, 0.12), {"joint": arm, "blend": 0.01, "rough": 0.8})
	s.limb([Vector3(-0.31, 1.4, 0.465), Vector3(-0.31, 1.3, 0.47)], [0.009, 0.009], CLAW, {"joint": arm, "blend": 0.004})
	s.ball(Vector3(-0.31, 1.19, 0.47), Vector3(0.062, 0.074, 0.062), EMBER, {"joint": arm, "blend": 0.004, "heat": 2.3, "rough": 1.0})
	for i in 5:
		var a := TAU * i / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		var mid := Vector3(-0.31, 1.19, 0.47)
		s.limb([mid + Vector3(0, 0.115, 0), mid + out * 0.078 + Vector3(0, 0.04, 0), mid + out * 0.076 - Vector3(0, 0.045, 0), mid - Vector3(0, 0.12, 0)], [0.012, 0.0135, 0.0135, 0.01], OLD_BONE, {"joint": arm, "blend": 0.004, "rough": 0.6})
	# The other hand feels its way ahead.
	var hand := s.joint(Vector3(0.17, 0.8, 0.02), 0, Vector3.RIGHT, 0.2, 1.4, {"soft": 0.05, "limp": 0.7})
	s.limb([Vector3(0.15, 0.81, 0.02), Vector3(0.27, 0.64, 0.06), Vector3(0.24, 0.63, 0.24)], [0.075, 0.062, 0.05], fur, {"joint": hand, "blend": 0.03, "rough": 0.95, "paint2": pelt})
	s.limb([Vector3(0.24, 0.63, 0.23), Vector3(0.23, 0.63, 0.32)], [0.02, 0.026], OLD_BONE, {"joint": hand, "blend": 0.008})
	for i in 4:
		s.horn(Vector3(0.23 + (i - 1.5) * 0.027, 0.63, 0.32), Vector3((i - 1.5) * 0.45, 0.3, 1), Vector3(0, -1.5, 0), 0.16, 0.019, OLD_BONE, {"joint": hand, "blend": 0.008, "steps": 3, "paint2": BONE})
	var leg := _leg(s, [Vector3(0.1, 0.34, 0.0), Vector3(0.11, 0.2, 0.05), Vector3(0.11, 0.05, 0.02)], [0.07, 0.046, 0.034], hem, hem, 0.42, 0.0, 0.5)
	s.ball(Vector3(0.11, 0.032, 0.05), Vector3(0.045, 0.032, 0.066), hem, {"joint": leg + 2, "pair": true, "blend": 0.02})
	_claws(s, Vector3(0.11, 0.028, 0.095), 3, 0.03, 0.07, 0.015, leg + 2, OLD_BONE)
	return {"s": s, "death": Vector3(1.2, 0.12, 0.3), "cell": 0.0155, "gait": Vector4(0.025, 2, 0.05, 0.035), "step": 0.6, "height": 1.35, "face": Vector3(0, 1.02, 0.16), "size": 0.72, "grain": Vector3(6, 3, 6), "relief": 0.012}
