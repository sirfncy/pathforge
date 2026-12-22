class_name Charms
extends RefCounted
## The tower items as things: carved, forged, bound in leather and bronze, and each says what it
## does. One mesh each, about 0.7 high round the origin, facing +Z.

const BONE := [Color(0.72, 0.65, 0.52), 0.06, 0.55]
const MENHIR := [Color(0.4, 0.39, 0.4), 0.05, 0.85]
const BLADE := [Color(0.5, 0.49, 0.49), 0.05, 0.34, 0.45]
const SHOT := [Color(0.37, 0.35, 0.34), 0.0, 0.42, 0.45]
const CHARRED := [Color(0.2, 0.172, 0.16), 0.2, 0.95]
const VEIN := [Color(1.0, 0.34, 0.07), 0.0, 1.0, 0.0, 1.0]     ## what glows in the cracks of a stone
const RUNE := [Color(0.6, 0.5, 0.95), 0.0, 0.5, 0.0, 1.0]
const GLASS := [Color(0.215, 0.29, 0.12), 0.05, 0.08, 0.0, 0.18]
const BUBBLE := [Color(0.52, 0.72, 0.24), 0.0, 0.3, 0.0, 0.5]
const LENS := [Color(0.62, 0.58, 0.46), 0.0, 0.05, 0.0, 0.3]
const JADE := [Color(0.28, 0.52, 0.42), 0.08, 0.12, 0.0, 0.25]
const STORM_STEEL := [Color(0.5, 0.6, 0.72), 0.05, 0.25, 0.5, 0.06]
const SPARK := [Color(0.62, 0.86, 1.0), 0.0, 0.5, 0.0, 1.1]

## The light each one sheds: on the tower's foot, and in its spells.
const COLORS := {
	"wisdom": Color(0.52, 0.46, 0.82), "haste": Color(0.42, 0.72, 0.58), "multishot": Color(0.8, 0.62, 0.42),
	"power": Color(0.82, 0.27, 0.15), "range": Color(0.82, 0.68, 0.36), "crit": Color(0.66, 0.14, 0.16),
	"bounce": Color(0.7, 0.6, 0.46), "storm": Color(0.5, 0.72, 0.88), "stun": Color(0.6, 0.62, 0.66),
	"frostwave": Color(0.62, 0.84, 0.94), "meteor": Color(0.92, 0.42, 0.13), "plague": Color(0.48, 0.68, 0.22),
}


static func mesh_of(item: String) -> ArrayMesh:
	return Kit.kept("charm_" + item, func(k: Kit) -> void: Charms.new().call("_" + item, k))


## What comes next leans by some degrees to the right, seen from the front.
static func _lean(k: Kit, degrees: float, pos := Vector3.ZERO) -> void:
	k.at = Transform3D(Basis(Vector3.BACK, -deg_to_rad(degrees)), pos)


## Stone of Wisdom: a standing stone with a rune in it.
func _wisdom(k: Kit) -> void:
	k.at = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.56)), Vector3.ZERO)
	k.use(MENHIR).turned([[0.2, -0.36], [0.215, -0.2], [0.2, 0.08], [0.155, 0.24], [0.09, 0.33], [0.0, 0.36]], 4, Vector3.ZERO, Vector3.ZERO, 0.03)
	k.use(Kit.BRONZE).turned([[0.232, -0.31], [0.238, -0.29], [0.238, -0.235], [0.232, -0.215]], 4)
	k.at = Transform3D.IDENTITY
	k.use(RUNE)
	for side: float in [1.0, -1.0]:
		for line: Array in [[Vector2(0, -0.16), Vector2(0, 0.2)], [Vector2(-0.09, 0.13), Vector2(0, 0.03)], [Vector2(0.09, 0.13), Vector2(0, 0.03)],
				[Vector2(-0.075, -0.09), Vector2(0, -0.16)], [Vector2(0.075, -0.09), Vector2(0, -0.16)]]:
			var a: Vector2 = line[0]
			var b: Vector2 = line[1]
			k.beam(Vector3(a.x, a.y, side * (0.114 - maxf(a.y, 0.0) * 0.07)), Vector3(b.x, b.y, side * (0.114 - maxf(b.y, 0.0) * 0.07)), 0.026, 0.026, 0.008)


## Windrunner Charm: steel wings on a green stone.
func _haste(k: Kit) -> void:
	k.use(JADE).crystal(Vector3(0, -0.2, 0.01), Vector3(0, 0.17, 0.01), 0.075, true)
	k.use(Kit.BRONZE)
	k.hoop(0.0, 0.085, 0.02, 1.0)
	k.hoop(-0.015, 0.105, 0.017, 1.0, Vector3(PI / 2, 0, 0))
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var a := deg_to_rad(52.0 - i * 24.0)
			var reach := 0.4 - i * 0.055
			var from := Vector3(side * 0.085, 0.05 - i * 0.038, -0.012 * i)
			var way := Vector3(side * cos(a), sin(a), 0)
			var bend := Vector3(side * sin(a), -cos(a), 0) * 0.09 * -1.0
			k.use(Kit.STEEL, 1.05 - i * 0.12)
			k.tube([from, from + way * reach * 0.35 + bend * 0.5, from + way * reach * 0.7 + bend * 0.6, from + way * reach], [0.022, 0.048, 0.042, 0.004], 6, 0.3, Vector3.BACK)
		k.use(Kit.BRONZE).tube([Vector3(side * 0.08, 0.06, 0.012), Vector3(side * 0.16, 0.2, 0.012), Vector3(side * 0.27, 0.32, 0.01)], [0.024, 0.02, 0.008], 6)


## Hydra Fang: three fangs bound together.
func _multishot(k: Kit) -> void:
	k.use(BONE)
	for i in 3:
		var side := i - 1.0
		var high := 0.34 if i == 1 else 0.25
		var line := []
		for j in 7:
			var x := j / 6.0
			line.append(Vector3(side * (0.055 + 0.17 * x * x), -0.24 + (high + 0.24) * x, 0.05 * sin(x * 2.6) * (1.0 if i == 1 else 0.6)))
		k.tube(line, [0.07, 0.07, 0.064, 0.054, 0.04, 0.022, 0.002], 9, 1.0, Vector3.BACK)
	k.at = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.68)), Vector3.ZERO)
	k.use(Kit.LEATHER, 0.8).turned([[0.13, -0.33], [0.155, -0.28], [0.162, -0.15], [0.15, -0.13]])
	k.use(Kit.CORD, 0.75)
	for y: float in [-0.255, -0.225, -0.195]:
		k.hoop(y, 0.158, 0.012, 1.0)
	k.use(Kit.BRONZE).turned([[0.07, -0.39], [0.138, -0.35], [0.142, -0.31], [0.13, -0.3]])


## Titan's Heart: a heart of black stone, fire in its cracks, iron pipes where the blood went.
func _power(k: Kit) -> void:
	var lobes := [[Vector3(-0.1, 0.06, 0), Vector3(0.155, 0.165, 0.13)], [Vector3(0.1, 0.06, 0), Vector3(0.155, 0.165, 0.13)]]
	k.use(CHARRED)
	for lobe: Array in lobes:
		k.ball(lobe[0], lobe[1], Vector3.ZERO, 16)
	var cone := [[0.012, -0.34], [0.085, -0.25], [0.17, -0.13], [0.23, -0.02], [0.252, 0.06], [0.2, 0.13]]
	k.at = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.56)), Vector3.ZERO)
	k.turned(cone, 0, Vector3.ZERO, Vector3.ZERO, 0.02, 24)
	k.at = Transform3D.IDENTITY
	var depth := func(p: Vector2) -> float:  # how far out the stone reaches there
		var z := 0.0
		for lobe: Array in lobes:
			var in_x: float = (p.x - lobe[0].x) / lobe[1].x
			var in_y: float = (p.y - lobe[0].y) / lobe[1].y
			z = maxf(z, lobe[1].z * sqrt(maxf(1.0 - in_x * in_x - in_y * in_y, 0.0)))
		for i in cone.size() - 1:
			if p.y >= cone[i][1] and p.y <= cone[i + 1][1]:
				var r: float = lerpf(cone[i][0], cone[i + 1][0], inverse_lerp(cone[i][1], cone[i + 1][1], p.y))
				z = maxf(z, 0.56 * sqrt(maxf(r * r - p.x * p.x, 0.0)))
		return z
	k.use(VEIN)
	for side: float in [1.0, -1.0]:
		for crack: Array in [[Vector2(0.0, 0.13), Vector2(-0.03, 0.06), Vector2(0.03, 0.0), Vector2(-0.015, -0.08), Vector2(0.02, -0.16), Vector2(0.0, -0.26)],
				[Vector2(0.03, 0.0), Vector2(0.09, 0.03), Vector2(0.12, 0.1), Vector2(0.18, 0.12)], [Vector2(-0.03, 0.06), Vector2(-0.1, 0.05), Vector2(-0.14, 0.1), Vector2(-0.2, 0.08)],
				[Vector2(-0.015, -0.08), Vector2(-0.08, -0.07), Vector2(-0.13, -0.02)], [Vector2(0.02, -0.16), Vector2(0.07, -0.12)]]:
			var line := []
			var thick := []
			for i in crack.size():
				var p: Vector2 = crack[i]
				line.append(Vector3(p.x, p.y, side * (depth.call(p) - 0.002)))
				thick.append(0.015 if i < crack.size() - 1 else 0.004)
			k.tube(line, thick, 5)
	k.use(Kit.IRON)
	k.rod(Vector3(-0.075, 0.14, 0), Vector3(-0.12, 0.33, 0), 0.05, 0.045)
	k.rod(Vector3(0.07, 0.14, 0), Vector3(0.09, 0.28, 0), 0.04, 0.036)
	k.use(Kit.BRONZE)
	k.rod(Vector3(-0.112, 0.3, 0), Vector3(-0.122, 0.34, 0), 0.06)
	k.rod(Vector3(0.086, 0.255, 0), Vector3(0.091, 0.29, 0), 0.05)


## Eagle Eye: a spyglass.
func _range(k: Kit) -> void:
	_lean(k, 48.0)
	k.use(Kit.BRONZE).turned([[0.05, -0.4], [0.058, -0.39], [0.058, -0.36], [0.046, -0.35], [0.046, -0.12]])
	k.use(Kit.LEATHER).turned([[0.068, -0.15], [0.07, 0.08]])
	k.use(Kit.BRONZE)
	k.turned([[0.06, -0.17], [0.08, -0.165], [0.08, -0.12], [0.07, -0.115]])
	k.turned([[0.07, 0.05], [0.084, 0.055], [0.084, 0.09], [0.08, 0.1], [0.092, 0.31], [0.11, 0.33], [0.11, 0.37], [0.092, 0.375], [0.09, 0.34]])
	k.use(Kit.STEEL).hoop(-0.02, 0.071, 0.012, 1.0)
	k.use(LENS).ball(Vector3(0, 0.348, 0), Vector3(0.092, 0.022, 0.092))


## Assassin's Mark: two crossed daggers.
func _crit(k: Kit) -> void:
	for side: float in [-1.0, 1.0]:
		_lean(k, side * 36.0, Vector3(0, -0.03, side * 0.026))
		k.use(BLADE).tube([Vector3(0, -0.08, 0), Vector3(0, 0.06, 0), Vector3(0, 0.24, 0), Vector3(0, 0.34, 0), Vector3(0, 0.44, 0)], [0.036, 0.047, 0.042, 0.027, 0.002], 4, 0.3, Vector3.BACK)
		k.use(Kit.BRONZE).tube([Vector3(-0.105, -0.055, 0), Vector3(-0.05, -0.085, 0), Vector3(0.05, -0.085, 0), Vector3(0.105, -0.055, 0)], [0.012, 0.023, 0.023, 0.012], 6)
		k.use(Kit.RED, 0.8).rod(Vector3(0, -0.09, 0), Vector3(0, -0.25, 0), 0.024, 0.021)
		k.use(Kit.BRONZE)
		for y: float in [-0.13, -0.17, -0.21]:
			k.hoop(y, 0.024, 0.006, 1.0)
		k.ball(Vector3(0, -0.275, 0), Vector3(0.036, 0.03, 0.03))


## Ricochet Stone: a ball of steel in a coil of bronze.
func _bounce(k: Kit) -> void:
	k.at = Transform3D(Basis(Vector3.BACK, 0.45) * Basis(Vector3.RIGHT, 0.2), Vector3.ZERO)
	k.use(SHOT).ball(Vector3.ZERO, Vector3.ONE * 0.27, Vector3.ZERO, 26)
	var coil := []
	for i in 73:
		var up := lerpf(-1.32, 1.32, i / 72.0)
		var a := TAU * 2.75 * i / 72.0
		coil.append(Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up)) * 0.275)
	k.use(Kit.BRONZE).tube(coil, 0.024, 7)
	for y: float in [-1.0, 1.0]:
		k.ball(Vector3(0, y * 0.262, 0), Vector3(0.09, 0.03, 0.09))


## Storm Shiv: a jagged blade with lightning in it.
func _storm(k: Kit) -> void:
	_lean(k, 24.0, Vector3(-0.03, -0.02, 0))
	var line := [Vector3(0, -0.12, 0), Vector3(0.0, -0.04, 0), Vector3(0.075, 0.06, 0), Vector3(-0.045, 0.14, 0), Vector3(0.055, 0.26, 0), Vector3(-0.01, 0.42, 0)]
	k.use(STORM_STEEL).tube(line, [0.045, 0.058, 0.056, 0.052, 0.04, 0.002], 4, 0.32, Vector3.BACK)
	for side: float in [1.0, -1.0]:
		var spark := []
		for p: Vector3 in line.slice(1):
			spark.append(p + Vector3(0, 0, side * 0.017 * (0.42 - p.y) / 0.42))
		k.use(SPARK).tube(spark, [0.006, 0.01, 0.01, 0.009, 0.004], 5)
	k.use(Kit.BRONZE).tube([Vector3(-0.1, -0.1, 0), Vector3(0, -0.13, 0), Vector3(0.1, -0.1, 0)], [0.014, 0.028, 0.014], 6)
	k.use(Kit.LEATHER, 0.7).rod(Vector3(0, -0.14, 0), Vector3(0, -0.31, 0), 0.029, 0.026)
	k.use(Kit.CORD, 0.6)
	for y: float in [-0.18, -0.22, -0.26]:
		k.hoop(y, 0.029, 0.006, 1.0)
	k.use(Kit.BRONZE).rod(Vector3(0, -0.3, 0), Vector3(0, -0.33, 0), 0.037)
	k.use(STORM_STEEL).crystal(Vector3(0, -0.31, 0), Vector3(0, -0.43, 0), 0.034)


## Stun Hammer: a war hammer.
func _stun(k: Kit) -> void:
	_lean(k, 30.0, Vector3(-0.06, -0.05, 0))
	k.use(Kit.DARK_OAK, 1.1).rod(Vector3(0, -0.36, 0), Vector3(0, 0.36, 0), 0.034, 0.03)
	k.use(Kit.IRON).box(Vector3(0.3, 0.17, 0.17), Vector3(0, 0.24, 0), Vector3.ZERO, 0.02)
	k.use(Kit.STEEL)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.075, 0.22, 0.22), Vector3(side * 0.175, 0.24, 0), Vector3.ZERO, 0.024)
	k.use(Kit.BRONZE)
	for x: float in [-0.085, 0.085]:
		k.box(Vector3(0.032, 0.186, 0.186), Vector3(x, 0.24, 0), Vector3.ZERO, 0.008)
	k.turned([[0.05, 0.32], [0.05, 0.345], [0.02, 0.38]])
	k.rod(Vector3(0, -0.4, 0), Vector3(0, -0.35, 0), 0.046)
	k.use(Kit.LEATHER, 0.85).rod(Vector3(0, -0.33, 0), Vector3(0, -0.13, 0), 0.04)
	k.use(Kit.CORD, 0.6)
	for y: float in [-0.29, -0.23, -0.17]:
		k.hoop(y, 0.04, 0.007, 1.0)


## Frost Wave: a star of ice on a steel boss.
func _frostwave(k: Kit) -> void:
	k.use(Kit.ICE)
	for i in 6:
		var out := Vector3(sin(TAU * i / 6), cos(TAU * i / 6), 0)
		k.crystal(out * 0.05, out * 0.39, 0.056, true)
		for side: float in [-1.0, 1.0]:
			var a := TAU * i / 6 + side * 0.85
			k.crystal(out * 0.19, out * 0.19 + Vector3(sin(a), cos(a), 0) * 0.125, 0.026)
	k.use(Kit.STEEL).hoop(0.0, 0.16, 0.016, 1.0, Vector3(PI / 2, 0, 0))
	for z: float in [-1.0, 1.0]:
		k.use(Kit.STEEL).turned([[0.095, -0.03], [0.095, 0.03], [0.06, 0.055], [0.0, 0.058]], 6, Vector3(0, 0, z * 0.02), Vector3(z * PI / 2, 0, 0))
		k.use(Kit.BRONZE).ball(Vector3(0, 0, z * 0.07), Vector3(0.036, 0.036, 0.02))


## Meteor Core: a stone from the sky, burning inside, in a claw.
func _meteor(k: Kit) -> void:
	k.use(VEIN).ball(Vector3(0, 0.05, 0), Vector3.ONE * 0.2, Vector3.ZERO, 18)
	k.use(CHARRED)
	for i in 20:  # evenly over the ball
		var y := 1.0 - 2.0 * (i + 0.5) / 20.0
		var out := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
		k.rock(Vector3(0, 0.05, 0) + out * 0.185, Vector3(0.105, 0.075, 0.105), Basis(Quaternion(Vector3.UP, out)).get_euler())
	k.use(Kit.BRONZE)
	for i in 4:
		var way := Vector3(sin(TAU * (i + 0.5) / 4), 0, cos(TAU * (i + 0.5) / 4))
		k.tube([way * 0.03 + Vector3(0, -0.32, 0), way * 0.16 + Vector3(0, -0.26, 0), way * 0.27 + Vector3(0, -0.1, 0), way * 0.285 + Vector3(0, 0.06, 0), way * 0.23 + Vector3(0, 0.19, 0)],
			[0.04, 0.038, 0.034, 0.028, 0.006], 7)
	k.turned([[0.075, -0.38], [0.08, -0.36], [0.05, -0.33], [0.05, -0.3], [0.03, -0.27]])


## Plague Flask: murky glass, corked and tied.
func _plague(k: Kit) -> void:
	k.use(GLASS).turned([[0.1, -0.33], [0.19, -0.27], [0.235, -0.15], [0.225, -0.03], [0.15, 0.06], [0.066, 0.115], [0.056, 0.22], [0.075, 0.24], [0.076, 0.265]])
	k.use(BUBBLE)
	for at: Vector3 in [Vector3(0.05, -0.02, 0.2), Vector3(0.11, -0.1, 0.2), Vector3(-0.07, -0.12, 0.222), Vector3(0.02, -0.2, 0.21), Vector3(-0.12, 0.0, 0.17)]:
		k.ball(at, Vector3.ONE * (0.014 + k.rng.randf() * 0.012))
	k.use(Kit.PALE_OAK).turned([[0.055, 0.24], [0.062, 0.34], [0.05, 0.36]])
	k.use(Kit.BRONZE)
	k.turned([[0.125, -0.36], [0.13, -0.34], [0.12, -0.305]])
	k.hoop(-0.09, 0.236, 0.016, 1.0)
	for i in 4:
		var way := Vector3(sin(TAU * i / 4), 0, cos(TAU * i / 4))
		k.tube([way * 0.12 + Vector3(0, -0.33, 0), way * 0.2 + Vector3(0, -0.27, 0), way * 0.243 + Vector3(0, -0.15, 0), way * 0.236 + Vector3(0, -0.09, 0)], 0.014, 6)
	k.use(Kit.CORD, 0.8)
	for y: float in [0.13, 0.15, 0.17]:
		k.hoop(y, 0.064, 0.012, 1.0)
	k.tube([Vector3(0.05, 0.15, 0.04), Vector3(0.09, 0.08, 0.09), Vector3(0.1, 0.0, 0.125)], [0.011, 0.01, 0.007], 5)
