class_name Towers
extends RefCounted
## The towers. Each is a still body and, in the node "weapon" on top of it, the parts that aim,
## load and fire; TowerRig moves them. Every type is built once and then copied.

## How high a tower reaches: there its item floats, and a warning if it runs out of ammo.
const TOPS := {"arrow": 2.0, "volley": 1.95, "ranger": 2.35, "splash": 1.75, "trebuchet": 2.2, "rockfall": 1.65,
	"sniper": 2.75, "deadeye": 3.05, "bombard": 1.95, "slow": 1.95, "frost": 2.75, "tremor": 2.2,
	"storm": 2.4, "tempest": 2.2, "thunder": 2.95, "aura": 2.3, "water": 1.95, "steam": 2.05, "tide": 2.05}

static var _made := {}  ## type -> the finished tower


static func make(type: String) -> Node3D:
	if not _made.has(type):
		_made[type] = _build(type)
	return _made[type].duplicate()


static func clear_cache() -> void:
	for made: Node in _made.values():
		made.free()
	_made.clear()


static func _build(type: String) -> Node3D:
	var root := Node3D.new()
	var k := Kit.new(type.hash())
	var w := Node3D.new()
	w.name = "weapon"
	w.set_meta("moves", true)
	root.add_child(w)
	match type:
		"volley": _volley(k, w)
		"ranger": _ranger(k, w)
		"splash": _splash(k, w)
		"trebuchet": _trebuchet(k, w)
		"rockfall": _cannon(k, w)
		"sniper": _sniper(k, w)
		"deadeye": _deadeye(k, w)
		"bombard": _splitshot(k, w)
		"slow": _slow(k, w)
		"frost": _frost(k, w)
		"tremor": _tremor(k, w)
		"storm": _storm(k, w)
		"tempest": _laser(k, w)
		"thunder": _thunder(k, w)
		"aura": _aura(k, w)
		"water", "steam", "tide": _water_cannon(k, w, type)
		_: _arrow(k, w)
	k.node(root)
	for part: Node3D in w.find_children("*", "Node3D", true, false):
		part.set_meta("rest", part.position)  # where it belongs, whatever pose it is copied in
	TowerRig.new(type, w).pose(1.0, 99.0, 0.0, false)  # loaded and at rest
	return root


# --- What several towers have ----------------------------------------------------------------

static func _round(a: float, r: float, y: float) -> Vector3:
	return Vector3(sin(a) * r, y, cos(a) * r)


## The four openings at its foot where belts bring the ammo, and stones that lie round it.
static func _foot(k: Kit, dist: float, stone: Array) -> void:
	k.use(stone, 1.12)
	for s in 4:
		k.gate(s * PI / 2.0, dist, 0.31, 0.31)
	k.use([stone[0], 0.12, 0.95], 0.95)
	for i in 8:
		var a := PI / 4.0 * i + (0.38 if i % 2 == 0 else -0.38) + PI / 8.0
		var s := k.rng.randf_range(0.055, 0.1)
		k.rock(_round(a, dist + 0.035, s * 0.3), Vector3(s, s * 0.75, s))


## An arrow along +Z round its middle. kind: 0 plain, 1 magic, 2 aether.
static func arrow_mesh(kind := 0) -> ArrayMesh:
	return Kit.kept("arrow%d" % kind, func(k: Kit) -> void:
		var light: Color = [Color.WHITE, Color(0.25, 0.68, 0.95), Color(0.95, 0.3, 0.85)][kind]
		k.use(Kit.PALE_OAK if kind == 0 else [light, 0.0, 0.5, 0.0, 0.7])
		k.rod(Vector3(0, 0, -0.29), Vector3(0, 0, 0.24), 0.0135, -1.0, 6)
		k.use(Kit.STEEL if kind == 0 else [light, 0.0, 0.5, 0.0, 1.6])
		k.rod(Vector3(0, 0, 0.2), Vector3(0, 0, 0.33), 0.036, 0.0, 6)
		k.use(Kit.CREAM if kind == 0 else [light, 0.0, 0.8, 0.0, 0.5])
		for i in 3:
			var a := TAU * i / 3.0
			k.box(Vector3(0.007, 0.05, 0.13), Vector3(sin(a) * 0.026, cos(a) * 0.026, -0.225), Vector3(0, 0, -a), 0.002))


## A long splinter of crystal along +Z, the shot of the rifles and the Splitshot.
static func bolt_mesh(kind := 0) -> ArrayMesh:
	return Kit.kept("bolt%d" % kind, func(k: Kit) -> void:
		k.use([Color(0.8, 0.28, 0.72) if kind == 2 else Color(0.2, 0.56, 0.78), 0.0, 0.1, 0.0, 0.7])
		k.crystal(Vector3(0, 0, -0.2), Vector3(0, 0, 0.42), 0.05, true))


static func _string() -> ArrayMesh:  # one long, along +Z; drawn out to its length by TowerRig
	return Kit.kept("string", func(k: Kit) -> void: k.use(Kit.CORD).rod(Vector3.ZERO, Vector3(0, 0, 1), 0.0085, -1.0, 5))


## A bow lying across +Z in weapon w. root = where its right arm is fixed, tip = the arm's end seen
## from there, drawn = how far back the string goes. Notes what TowerRig needs to draw it.
static func _bow(w: Node3D, tag: String, x: float, root: Vector3, tip: Vector3, thick: float, stuff: Array, drawn: float, flex: float, arrows: Array, ahead: float) -> void:
	for side: float in [-1.0, 1.0]:
		var way := "l" if side < 0.0 else "r"
		var k := Kit.new(3)
		k.use(stuff)
		var s := Vector3(side, 1, 1)
		k.tube([Vector3.ZERO, Vector3(tip.x * 0.3, 0, 0.012) * s, Vector3(tip.x * 0.62, 0, tip.z * 0.35) * s, Vector3(tip.x * 0.88, 0, tip.z * 0.85) * s, tip * s,
			(tip + Vector3(0.02, 0, 0.045)) * s], [thick, thick * 0.95, thick * 0.75, thick * 0.55, thick * 0.4, thick * 0.3], 7, 1.25)
		k.node(w, tag + "limb_" + way, Vector3(x, 0, 0) + root * s)
		Kit.show(_string(), w, tag + "string_" + way)
	var all: Array = w.get_meta("bows", [])
	all.append({"tag": tag, "x": x, "root": root, "tip": tip, "rest": root.z + tip.z, "drawn": drawn, "flex": flex, "arrows": arrows, "ahead": ahead})
	w.set_meta("bows", all)


## A drum that winds a rope, with spokes to turn it by, lying across.
static func _winch(w: Node3D, pos: Vector3, wide: float, reach := 0.09) -> void:
	var k := Kit.new(5)
	k.use(Kit.OAK).rod(Vector3(-wide, 0, 0), Vector3(wide, 0, 0), 0.03)
	k.use(Kit.ROPE).rod(Vector3(-wide * 0.45, 0, 0), Vector3(wide * 0.45, 0, 0), 0.042)
	k.use(Kit.IRON)
	for side in [-1.0, 1.0]:
		for i in 2:
			var d := Vector3(0, cos(i * PI / 2.0), sin(i * PI / 2.0)) * reach
			k.rod(Vector3(side * wide, 0, 0) - d, Vector3(side * wide, 0, 0) + d, 0.012, -1.0, 6)
	k.node(w, "winch", pos)


# --- Arrow, Volley and Ranger ------------------------------------------------------------------

## A goblin watchtower: a stone foot, a barrel of boards and a crooked deck.
static func _arrow(k: Kit, w: Node3D) -> void:
	k.use(Kit.FIELD).turned([[0, 0], [0.475, 0, 0.8], [0.455, 0.1], [0.415, 0.4], [0.44, 0.44], [0.44, 0.51], [0.36, 0.54], [0, 0.54]])
	_foot(k, 0.448, Kit.FIELD)
	k.use(Kit.OAK).staves(0.365, 0.33, 0.5, 1.2, 13)
	k.use(Kit.IRON)
	k.hoop(0.66, 0.366, 0.016)
	k.hoop(1.0, 0.35, 0.016)
	k.use(Kit.DARK_OAK)
	for i in 8:
		k.beam(_round(TAU * (i + 0.5) / 8.0, 0.33, 0.95), _round(TAU * (i + 0.5) / 8.0, 0.445, 1.2), 0.05)
	k.hoop(1.205, 0.452, 0.026, 1.0)
	k.use(Kit.PALE_OAK).deck(1.24, 0.475, 8)
	k.railing(1.25, 0.445, 8, 0.19)
	k.banner(0.0, 0.48, 1.2, 0.27, 0.52, Kit.RED)
	k.use(Kit.ROPE)  # a rope ladder
	for side in [-0.085, 0.085]:
		k.tube([Vector3(0.485, 1.22, side), Vector3(0.47, 0.9, side), Vector3(0.465, 0.42, side)], 0.011, 5)
	k.use(Kit.PALE_OAK)
	for i in 5:
		k.rod(Vector3(0.485 - i * 0.004, 1.08 - i * 0.145, -0.1), Vector3(0.485 - i * 0.004, 1.08 - i * 0.145, 0.1), 0.014, -1.0, 6)
	k.lantern(_round(-PI / 4.0, 0.44, 1.1), _round(-PI / 4.0, 0.53, 0.98))

	w.position.y = 1.265
	var b := Kit.new(2)
	b.use(Kit.IRON).turned([[0, 0], [0.16, 0], [0.14, 0.035], [0.055, 0.055], [0.05, 0.14], [0, 0.14]])
	b.use(Kit.OAK).beam(Vector3(0, 0.17, -0.38), Vector3(0, 0.17, 0.38), 0.1, 0.085)
	b.use(Kit.PALE_OAK).box(Vector3(0.055, 0.025, 0.68), Vector3(0, 0.22, 0.02), Vector3.ZERO, 0.01)
	b.use(Kit.IRON).box(Vector3(0.19, 0.075, 0.075), Vector3(0, 0.185, 0.29), Vector3.ZERO, 0.02)
	b.box(Vector3(0.115, 0.1, 0.035), Vector3(0, 0.172, -0.14), Vector3.ZERO, 0.012)
	b.node(w)
	_winch(w, Vector3(0, 0.17, -0.36), 0.11)
	_bow(w, "", 0.0, Vector3(0.07, 0.2, 0.29), Vector3(0.39, 0, -0.1), 0.036, Kit.YEW, -0.2, 0.32, ["arrow"], 0.29)
	Kit.show(arrow_mesh(), w, "arrow", Vector3(0, 0.25, 0))


## A square keep with a pair of repeating crossbows: a box of arrows sits on each.
static func _volley(k: Kit, w: Node3D) -> void:
	k.use(Kit.SAND).turned([[0, 0], [0.48, 0, 0.8], [0.462, 0.1], [0.415, 0.82], [0.46, 0.92], [0.46, 1.02], [0, 1.02]], 4)
	_foot(k, 0.462, Kit.SAND)
	k.use(Kit.SAND, 1.12)
	for s in 4:
		k.at = Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3.ZERO)
		k.box(Vector3(0.17, 0.19, 0.17), Vector3(0.375, 1.09, 0.375), Vector3(0, k.rng.randf_range(-0.05, 0.05), 0), 0.045)
		k.box(Vector3(0.2, 0.13, 0.11), Vector3(0, 1.06, 0.405), Vector3.ZERO, 0.04)
		for i in 3:  # pale stones up its corners
			k.box(Vector3(0.13, 0.1, 0.13), Vector3(0.375 - i * 0.012, 0.3 + i * 0.2, 0.375 - i * 0.012), Vector3(0, k.rng.randf_range(-0.06, 0.06), 0), 0.03)
	k.at = Transform3D.IDENTITY
	k.use(Kit.PALE_OAK).deck(1.025, 0.36, 6, true)
	k.banner(0.0, 0.445, 0.86, 0.25, 0.42, Kit.OCHRE)
	k.banner(PI / 2.0, 0.445, 0.86, 0.25, 0.42, Kit.OCHRE)
	k.lantern(Vector3(0.42, 0.72, 0.42), Vector3(0.53, 0.6, 0.53))

	w.position.y = 1.06
	var b := Kit.new(2)
	b.use(Kit.BRONZE).turned([[0, 0], [0.24, 0], [0.24, 0.035], [0.2, 0.05], [0, 0.05]])
	b.use(Kit.DARK_OAK).box(Vector3(0.46, 0.07, 0.16), Vector3(0, 0.085, 0.0), Vector3.ZERO, 0.02)
	b.box(Vector3(0.46, 0.05, 0.08), Vector3(0, 0.1, -0.2), Vector3.ZERO, 0.02)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.175
		b.use(Kit.OAK).beam(Vector3(x, 0.17, -0.32), Vector3(x, 0.17, 0.33), 0.085, 0.09)
		b.use(Kit.BRONZE).box(Vector3(0.11, 0.085, 0.055), Vector3(x, 0.18, 0.25), Vector3.ZERO, 0.015)
		b.use(Kit.PALE_OAK).box(Vector3(0.115, 0.17, 0.25), Vector3(x, 0.355, -0.03), Vector3.ZERO, 0.02)  # the magazine
		b.use(Kit.BRONZE)
		for z in [-0.13, 0.07]:
			b.box(Vector3(0.13, 0.185, 0.026), Vector3(x, 0.355, z), Vector3.ZERO, 0.008)
		b.use(Kit.CREAM)
		for i in 3:  # feathers of the arrows in it
			b.box(Vector3(0.008, 0.05, 0.09), Vector3(x + (i - 1) * 0.032, 0.455, -0.06 + i * 0.02), Vector3.ZERO, 0.002)
	b.node(w)
	for side: float in [-1.0, 1.0]:
		var tag := "l_" if side < 0.0 else "r_"
		var x := side * 0.175
		_bow(w, tag, x, Vector3(0.03, 0.19, 0.25), Vector3(0.145 if side > 0.0 else 0.145, 0, -0.07), 0.026, Kit.STEEL, -0.14, 0.3, [tag + "arrow"], 0.24)
		Kit.show(arrow_mesh(), w, tag + "arrow", Vector3(x, 0.235, 0)).scale = Vector3(0.85, 0.85, 0.8)
		var lever := Kit.new(4)
		lever.use(Kit.IRON).tube([Vector3(-0.055, 0, 0), Vector3(-0.055, 0.1, -0.16), Vector3(0.055, 0.1, -0.16), Vector3(0.055, 0, 0)], 0.014, 5)
		lever.use(Kit.DARK_OAK).rod(Vector3(-0.07, 0.1, -0.165), Vector3(0.07, 0.1, -0.165), 0.02, -1.0, 6)
		lever.node(w, tag + "lever", Vector3(x, 0.2, -0.16))


## A tall, open tower of timber with ivy on its legs and one enormous longbow.
static func _ranger(k: Kit, w: Node3D) -> void:
	k.use(Kit.FIELD).turned([[0, 0], [0.48, 0, 0.8], [0.465, 0.1], [0.44, 0.34], [0.46, 0.38], [0.46, 0.44], [0, 0.44]], 4)
	_foot(k, 0.468, Kit.FIELD)
	for s in 4:
		k.at = Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3.ZERO)
		k.use(Kit.OAK).beam(Vector3(0.365, 0.4, 0.365), Vector3(0.315, 1.5, 0.315), 0.09, 0.09, 0.025)
		k.use(Kit.PALE_OAK).beam(Vector3(-0.34, 0.5, 0.362), Vector3(0.325, 0.98, 0.335), 0.05, 0.045)
		k.beam(Vector3(0.34, 0.5, 0.35), Vector3(-0.325, 0.98, 0.33), 0.05, 0.045)
		k.use(Kit.DARK_OAK).beam(Vector3(-0.36, 1.02, 0.34), Vector3(0.36, 1.02, 0.34), 0.055, 0.06)
		k.beam(Vector3(-0.31, 1.08, 0.33), Vector3(-0.02, 1.44, 0.33), 0.04)
		k.beam(Vector3(0.31, 1.08, 0.33), Vector3(0.02, 1.44, 0.33), 0.04)
		k.beam(Vector3(-0.45, 1.46, 0.4), Vector3(0.45, 1.46, 0.4), 0.06, 0.07)
		k.use(Kit.OAK).rod(Vector3(0.41, 1.44, 0.41), Vector3(0.43, 1.74, 0.43), 0.035, 0.022, 7)
	k.at = Transform3D.IDENTITY
	k.use(Kit.DARK_OAK).rod(Vector3(0, 0.42, 0), Vector3(0, 1.5, 0), 0.075, 0.06)
	k.use(Kit.PALE_OAK).deck(1.515, 0.445, 7, true)
	k.use(Kit.ROPE)
	for s in 4:
		var a := PI / 4.0 + s * PI / 2.0
		k.slack(_round(a, 0.6, 1.69), _round(a + PI / 2.0, 0.6, 1.69), 0.045, 0.012)
	k.banner(0.0, 0.445, 1.42, 0.29, 0.72, Kit.GREEN)
	k.banner(PI / 2.0, 0.445, 1.42, 0.24, 0.44, Kit.GREEN)
	k.use(Kit.LEAVES)
	for i in 7:
		k.leaves(Vector3(0.385 - i * 0.006, 0.42 + i * 0.13, -0.36 + 0.05 * sin(i * 1.9)), 0.075 - i * 0.004, 3)
	for i in 4:
		k.leaves(Vector3(-0.38 + 0.04 * sin(i * 2.2), 0.4 + i * 0.12, 0.385), 0.065 - i * 0.006, 3)
	k.lantern(Vector3(0.42, 1.42, 0.42), Vector3(0.52, 1.28, 0.52))

	w.position.y = 1.54
	var b := Kit.new(2)
	b.use(Kit.IRON).turned([[0, 0], [0.17, 0], [0.15, 0.04], [0.06, 0.06], [0.055, 0.16], [0, 0.16]])
	b.use(Kit.OAK).beam(Vector3(0, 0.2, -0.5), Vector3(0, 0.2, 0.46), 0.1, 0.09, 0.03)
	b.use(Kit.PALE_OAK).box(Vector3(0.055, 0.025, 0.86), Vector3(0, 0.252, 0.0), Vector3.ZERO, 0.01)
	b.use(Kit.LEATHER).box(Vector3(0.2, 0.1, 0.13), Vector3(0, 0.215, 0.35), Vector3.ZERO, 0.035)
	b.use(Kit.BRONZE)
	for z in [-0.42, -0.1, 0.17]:
		b.box(Vector3(0.115, 0.105, 0.035), Vector3(0, 0.202, z), Vector3.ZERO, 0.012)
	b.use(Kit.LEATHER).rod(Vector3(-0.2, 0.05, -0.3), Vector3(-0.22, 0.3, -0.34), 0.06, 0.07)  # a quiver
	b.use(Kit.CREAM)
	for i in 4:
		b.box(Vector3(0.008, 0.09, 0.04), Vector3(-0.225 + 0.03 * cos(i * 1.7), 0.37, -0.345 + 0.03 * sin(i * 1.7)), Vector3(0, i, 0.1), 0.002)
	b.node(w)
	_winch(w, Vector3(0, 0.2, -0.47), 0.13, 0.11)
	_bow(w, "", 0.0, Vector3(0.08, 0.23, 0.36), Vector3(0.58, 0, -0.17), 0.042, Kit.YEW, -0.32, 0.3, ["arrow"], 0.36)
	Kit.show(arrow_mesh(), w, "arrow", Vector3(0, 0.285, 0)).scale = Vector3(1.3, 1.3, 1.28)


# --- Splash, Trebuchet and Cannon ----------------------------------------------------------------

## A squat bastion with the ends of its beams showing, and a catapult.
static func _splash(k: Kit, w: Node3D) -> void:
	k.use(Kit.CLAY).turned([[0, 0], [0.49, 0, 0.8], [0.472, 0.1], [0.43, 0.6], [0.468, 0.68], [0.468, 0.8], [0, 0.8]], 4)
	_foot(k, 0.474, Kit.CLAY)
	for s in 4:
		k.at = Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3.ZERO)
		k.use(Kit.FIELD, 1.05).box(Vector3(0.17, 0.2, 0.17), Vector3(0.385, 0.87, 0.385), Vector3(0, k.rng.randf_range(-0.06, 0.06), 0), 0.05)
		k.use(Kit.DARK_OAK)
		for i in 3:
			k.rod(Vector3((i - 1) * 0.2, 0.56, 0.3), Vector3((i - 1) * 0.2, 0.56, 0.495), 0.038, -1.0, 8)
	k.at = Transform3D.IDENTITY
	k.use(Kit.PALE_OAK).deck(0.805, 0.42, 7, true)
	k.use(Kit.FIELD)  # boulders waiting their turn
	for p in [Vector3(-0.4, 0.09, 0.44), Vector3(-0.47, 0.08, 0.3), Vector3(-0.42, 0.22, 0.38)]:
		k.rock(p, Vector3.ONE * 0.11)
	k.lantern(Vector3(0.42, 0.68, -0.42), Vector3(0.53, 0.56, -0.53))

	w.position.y = 0.845
	var b := Kit.new(2)
	b.use(Kit.OAK).turned([[0, 0], [0.37, 0], [0.37, 0.035], [0, 0.035]])
	b.use(Kit.IRON).hoop(0.018, 0.372, 0.016)
	for side: float in [-1.0, 1.0]:
		b.use(Kit.OAK).beam(Vector3(side * 0.17, 0.085, -0.38), Vector3(side * 0.17, 0.085, 0.35), 0.075, 0.095)
		b.beam(Vector3(side * 0.17, 0.1, 0.05), Vector3(side * 0.155, 0.49, 0.1), 0.07)
		b.use(Kit.PALE_OAK).beam(Vector3(side * 0.17, 0.12, 0.33), Vector3(side * 0.16, 0.45, 0.12), 0.045)
		b.use(Kit.IRON).rod(Vector3(side * 0.205, 0.13, 0), Vector3(side * 0.235, 0.13, 0), 0.075)
	b.use(Kit.DARK_OAK).beam(Vector3(-0.2, 0.09, 0.32), Vector3(0.2, 0.09, 0.32), 0.06, 0.07)
	b.beam(Vector3(-0.22, 0.49, 0.1), Vector3(0.22, 0.49, 0.1), 0.065, 0.075)
	b.use(Kit.LEATHER).box(Vector3(0.2, 0.1, 0.07), Vector3(0, 0.49, 0.05), Vector3.ZERO, 0.03)
	b.use(Kit.ROPE).rod(Vector3(-0.14, 0.13, 0), Vector3(0.14, 0.13, 0), 0.06)
	b.node(w)
	_winch(w, Vector3(0, 0.12, -0.34), 0.13)
	var arm := Kit.new(3)
	arm.use(Kit.OAK).beam(Vector3(0, -0.02, 0), Vector3(0, 0.45, 0), 0.07, 0.055)
	arm.use(Kit.IRON).box(Vector3(0.085, 0.035, 0.07), Vector3(0, 0.36, 0), Vector3.ZERO, 0.01)
	arm.use(Kit.PALE_OAK).turned([[0, -0.035], [0.06, -0.03], [0.115, 0.03], [0.125, 0.07], [0.1, 0.07], [0.07, 0.025], [0, 0.01]], 0, Vector3(0, 0.51, 0.02), Vector3(PI / 2.0, 0, 0))
	var a := arm.node(w, "arm", Vector3(0, 0.13, 0))
	Kit.show(_boulder(0.13), a, "load", Vector3(0, 0.51, 0.11))
	Kit.show(_string(), w, "rope")


static func _boulder(size: float) -> ArrayMesh:
	return Kit.kept("boulder%.2f" % size, func(k: Kit) -> void: k.use([Color(0.55, 0.52, 0.48), 0.0, 0.95]).rock(Vector3.ZERO, Vector3.ONE * size))


## A round platform that carries a tall frame: a crate of stones pulls the long arm over.
static func _trebuchet(k: Kit, w: Node3D) -> void:
	k.use(Kit.CLAY).turned([[0, 0], [0.485, 0, 0.8], [0.47, 0.1], [0.45, 0.36], [0.475, 0.4], [0.475, 0.49], [0, 0.49]])
	_foot(k, 0.468, Kit.CLAY)
	k.use(Kit.FIELD, 1.05).merlons(0.47, 0.43, 4, Vector3(0.17, 0.13, 0.12), PI / 4.0)
	k.use(Kit.PALE_OAK).deck(0.49, 0.43, 7)
	k.use(Kit.FIELD)
	for p in [Vector3(0.42, 0.11, 0.42), Vector3(0.5, 0.08, 0.27), Vector3(0.27, 0.08, 0.51), Vector3(0.41, 0.28, 0.39)]:
		k.rock(p, Vector3.ONE * 0.13)
	k.lantern(_round(-PI / 4.0, 0.46, 0.4), _round(-PI / 4.0, 0.56, 0.36))

	w.position.y = 0.525
	var b := Kit.new(2)
	b.use(Kit.OAK).turned([[0, 0], [0.39, 0], [0.39, 0.035], [0, 0.035]])
	b.use(Kit.IRON).hoop(0.018, 0.392, 0.016)
	for side: float in [-1.0, 1.0]:
		b.use(Kit.OAK).beam(Vector3(side * 0.22, 0.08, -0.46), Vector3(side * 0.22, 0.08, 0.42), 0.075, 0.085)
		b.beam(Vector3(side * 0.22, 0.1, -0.34), Vector3(side * 0.15, 1.02, 0.015), 0.065)
		b.beam(Vector3(side * 0.22, 0.1, 0.34), Vector3(side * 0.15, 1.02, -0.015), 0.065)
		b.use(Kit.PALE_OAK).beam(Vector3(side * 0.195, 0.46, -0.23), Vector3(side * 0.195, 0.46, 0.23), 0.045)
		b.use(Kit.IRON).rod(Vector3(side * 0.1, 0.99, 0), Vector3(side * 0.22, 0.99, 0), 0.045)
	b.use(Kit.DARK_OAK)
	for z in [-0.42, 0.38]:
		b.beam(Vector3(-0.25, 0.08, z), Vector3(0.25, 0.08, z), 0.06)
	b.use(Kit.PALE_OAK).box(Vector3(0.17, 0.03, 0.56), Vector3(0, 0.07, -0.14), Vector3.ZERO, 0.012)
	b.node(w)
	_winch(w, Vector3(0, 0.15, 0.3), 0.18, 0.1)
	var arm := Kit.new(3)
	arm.use(Kit.OAK).rod(Vector3(0, -0.29, 0), Vector3(0, 0.74, 0), 0.055, 0.03)
	arm.use(Kit.IRON)
	for y in [-0.12, 0.12, 0.45]:
		arm.hoop(y, 0.05 - y * 0.02, 0.014, 1.4)
	arm.rod(Vector3(-0.1, 0, 0), Vector3(0.1, 0, 0), 0.03)
	var a := arm.node(w, "arm", Vector3(0, 0.99, 0))
	var box := Kit.new(4)
	box.use(Kit.DARK_OAK).box(Vector3(0.2, 0.2, 0.26), Vector3(0, -0.21, 0), Vector3.ZERO, 0.02)
	box.use(Kit.IRON)
	for x in [-0.075, 0.075]:
		box.box(Vector3(0.028, 0.3, 0.275), Vector3(x, -0.165, 0), Vector3.ZERO, 0.01)
	box.use(Kit.FIELD)
	for i in 5:
		box.rock(Vector3(0.05 * cos(i * 2.4), -0.1, 0.075 * sin(i * 2.4)), Vector3.ONE * 0.06)
	box.node(a, "box", Vector3(0, -0.28, 0))
	var sling := Kit.new(5)
	sling.use(Kit.ROPE)
	for x in [-0.055, 0.055]:
		sling.tube([Vector3.ZERO, Vector3(x * 0.5, -0.18, 0), Vector3(x, -0.36, 0)], 0.01, 5)
	sling.use(Kit.LEATHER, 0.7).turned([[0, -0.4], [0.05, -0.39], [0.08, -0.35], [0.07, -0.35], [0, -0.375]])
	var s := sling.node(a, "sling", Vector3(0, 0.74, 0))
	Kit.show(_boulder(0.17), s, "load", Vector3(0, -0.24, 0))


## A low, round fort bound with iron, and a cannon with a mouth like a well.
static func _cannon(k: Kit, w: Node3D) -> void:
	k.use(Kit.FLINT).turned([[0, 0], [0.49, 0, 0.8], [0.475, 0.1], [0.405, 0.5], [0.45, 0.58], [0.45, 0.68], [0.39, 0.7], [0, 0.7]])
	_foot(k, 0.468, Kit.FLINT)
	k.use(Kit.IRON)
	k.hoop(0.44, 0.422, 0.02)
	k.hoop(0.635, 0.452, 0.018)
	for i in 12:
		k.ball(_round(TAU * i / 12.0, 0.472, 0.635), Vector3.ONE * 0.022, Vector3.ZERO, 6)
	k.use(Kit.FLINT, 1.15).merlons(0.68, 0.4, 8, Vector3(0.15, 0.1, 0.11), PI / 8.0)
	k.use(Kit.DARK_OAK).turned([[0, 0], [0.085, 0], [0.105, 0.09], [0.105, 0.14], [0.085, 0.23], [0, 0.23]], 0, Vector3(0.42, 0, 0.42))  # a keg of powder
	k.use(Kit.IRON)
	k.at = Transform3D(Basis(), Vector3(0.42, 0, 0.42))
	k.hoop(0.06, 0.1, 0.01)
	k.hoop(0.17, 0.1, 0.01)
	k.at = Transform3D.IDENTITY
	for p in [Vector3(-0.42, 0.065, 0.42), Vector3(-0.5, 0.065, 0.32), Vector3(-0.33, 0.065, 0.5), Vector3(-0.42, 0.17, 0.41)]:
		k.ball(p, Vector3.ONE * 0.068)
	k.lantern(_round(0.0, 0.45, 0.66), _round(0.0, 0.56, 0.54))

	w.position.y = 0.72
	var b := Kit.new(2)
	b.use(Kit.IRON).turned([[0, 0], [0.33, 0], [0.33, 0.03], [0.29, 0.045], [0, 0.045]])
	b.node(w)
	var c := Kit.new(3)
	for side: float in [-1.0, 1.0]:
		c.use(Kit.OAK).beam(Vector3(side * 0.18, 0.16, -0.33), Vector3(side * 0.18, 0.2, 0.2), 0.075, 0.15, 0.03)
		c.use(Kit.DARK_OAK).rod(Vector3(side * 0.225, 0.11, 0.13), Vector3(side * 0.275, 0.11, 0.13), 0.11)
		c.rod(Vector3(side * 0.225, 0.085, -0.22), Vector3(side * 0.275, 0.085, -0.22), 0.085)
		c.use(Kit.BRONZE).ball(Vector3(side * 0.28, 0.11, 0.13), Vector3.ONE * 0.03, Vector3.ZERO, 8)
		c.ball(Vector3(side * 0.28, 0.085, -0.22), Vector3.ONE * 0.026, Vector3.ZERO, 8)
	c.use(Kit.DARK_OAK).box(Vector3(0.3, 0.05, 0.1), Vector3(0, 0.14, -0.27), Vector3.ZERO, 0.015)
	c.box(Vector3(0.3, 0.05, 0.08), Vector3(0, 0.13, 0.12), Vector3.ZERO, 0.015)
	var carriage := c.node(w, "carriage")
	var g := Kit.new(4)
	var along := Vector3(PI / 2.0, 0, 0)
	g.use(Kit.IRON).turned([[0, -0.41], [0.045, -0.4], [0.055, -0.36], [0.03, -0.33], [0.09, -0.31], [0.165, -0.26], [0.185, -0.12], [0.165, 0.2], [0.145, 0.42],
		[0.185, 0.52], [0.185, 0.56], [0.115, 0.57], [0.105, 0.42], [0, 0.42]], 0, Vector3.ZERO, along)
	g.use(Kit.BRONZE)
	for z in [[-0.22, 0.185], [-0.03, 0.19], [0.2, 0.172], [0.535, 0.187]]:
		g.at = Transform3D(Basis.from_euler(along), Vector3(0, 0, z[0]))
		g.hoop(0.0, z[1], 0.016, 1.2)
	g.at = Transform3D.IDENTITY
	g.use(Kit.HOLE).turned([[0, 0.43], [0.106, 0.43], [0.106, 0.44], [0, 0.44]], 0, Vector3.ZERO, along)
	g.use(Kit.CORD).tube([Vector3(0, 0.165, -0.2), Vector3(0.01, 0.22, -0.21), Vector3(0.03, 0.24, -0.25)], 0.009, 5)
	var barrel := g.node(carriage, "barrel", Vector3(0, 0.31, 0.02))
	Kit.show(Kit.kept("ember", func(e: Kit) -> void: e.use(Kit.FIRE).ball(Vector3.ZERO, Vector3(0.1, 0.1, 0.05))), barrel, "ember", Vector3(0, 0, 0.45))
	Kit.show(Kit.kept("fuse", func(e: Kit) -> void: e.use([Color(1.0, 0.75, 0.35), 0.0, 1.0, 0.0, 3.5]).ball(Vector3.ZERO, Vector3.ONE * 0.028, Vector3.ZERO, 8)), barrel, "fuse", Vector3(0.03, 0.245, -0.255))


# --- Water Cannon --------------------------------------------------------------------------------

## A basin of water on a stone foot. In it a copper vessel swells as the pressure rises, until the
## long nozzle in front of it lets go.
const SEA_GREEN := [Color(0.27, 0.42, 0.38), 0.07, 0.5, 0.35]

## what: "water", or what it is made into: "steam" burns under an iron boiler, "tide" stands in sea-green
## copper among crystals.
static func _water_cannon(k: Kit, w: Node3D, what: String) -> void:
	var stone: Array = {"steam": Kit.FLINT, "tide": Kit.PALE}.get(what, Kit.BLUE)
	var metal: Array = {"steam": Kit.IRON, "tide": SEA_GREEN}.get(what, Kit.COPPER)
	k.use(stone, 0.9).turned([[0, 0], [0.49, 0, 0.8], [0.475, 0.1], [0.4, 0.4], [0.385, 0.56], [0.43, 0.68], [0, 0.68]])
	_foot(k, 0.468, stone)
	k.use([Kit.FLINT[0], 0.08, 0.95])  # the brim, stone by stone
	for i in 16:
		var d := TAU * (i + 0.5) / 16.0
		k.box(Vector3(0.178, 0.17, 0.085), _round(d, 0.432, 0.765 + k.rng.randf_range(-0.008, 0.008)), Vector3(0, d + k.rng.randf_range(-0.03, 0.03), 0), 0.025)
	k.use([Color(0.09, 0.25, 0.3), 0.0, 0.1]).turned([[0.4, 0.795], [0, 0.797]], 0, Vector3.ZERO, Vector3.ZERO, 0.0)
	k.use(metal)
	var pipe := []
	for i in 24:  # it climbs from the foot to the basin, and over the brim into it
		var t := i / 23.0
		pipe.append(_round(0.5 + t * 4.4, lerpf(0.475, 0.43, minf(t * 2.0, 1.0)) + 0.05 * smoothstep(0.75, 0.95, t), 0.08 + 0.72 * t))
	pipe.append_array([_round(5.0, 0.485, 0.89), _round(5.1, 0.41, 0.92), _round(5.18, 0.33, 0.88), _round(5.2, 0.31, 0.8)])
	k.tube(pipe, 0.042, 8)
	for i: int in [2, 8, 14, 20]:
		var ahead: Vector3 = (pipe[i + 1] - pipe[i - 1]).normalized() * 0.018
		k.rod(pipe[i] - ahead, pipe[i] + ahead, 0.062)
	k.hoop(0.75, 0.474, 0.016)
	k.lantern(_round(PI / 4.0, 0.43, 0.7), _round(PI / 4.0, 0.56, 0.56))

	if what == "steam":  # the fire under it, and two chimneys
		k.use(Kit.COAL).turned([[0.4, 0.8], [0.3, 0.81], [0.24, 0.85], [0, 0.85]], 0, Vector3.ZERO, Vector3.ZERO, 0.0)
		for i in 26:
			var lump := _round(k.rng.randf() * TAU, k.rng.randf_range(0.27, 0.38), 0.815)
			k.use(Kit.EMBERS if i % 3 == 0 else Kit.COAL).rock(lump, Vector3.ONE * k.rng.randf_range(0.03, 0.05))
		for d: float in [2.55, 3.75]:
			k.use(Kit.IRON).turned([[0, 0], [0.075, 0], [0.06, 0.08], [0.05, 0.62], [0.07, 0.66], [0.07, 0.72], [0.045, 0.72], [0.045, 0.6], [0, 0.6]], 0, _round(d, 0.43, 0.84))
	elif what == "tide":
		for i in 6:
			var d := 0.9 + i * 0.89
			k.use(Kit.MINERAL).crystal(_round(d, 0.42, 0.82), _round(d, 0.53, 1.06 + 0.1 * (i % 2)), 0.052)
	w.position.y = 0.78
	var b := Kit.new(2)
	b.use(Kit.BRONZE).turned([[0, 0], [0.25, 0], [0.25, 0.05], [0.2, 0.075], [0.09, 0.09], [0.075, 0.2], [0, 0.2]])
	for side: float in [-1.0, 1.0]:  # the fork that holds the nozzle
		b.beam(Vector3(side * 0.06, 0.17, 0.05), Vector3(side * 0.125, 0.35, 0.05), 0.045, 0.09, 0.015)
		b.ball(Vector3(side * 0.135, 0.36, 0.05), Vector3(0.03, 0.045, 0.045), Vector3.ZERO, 8)
	b.node(w)
	var v := Kit.new(3)  # the vessel, a pear of copper in bronze bands
	v.use(metal).turned([[0, 0], [0.13, 0.01], [0.185, 0.09], [0.19, 0.17], [0.145, 0.29], [0.07, 0.36], [0.045, 0.4], [0, 0.4]])
	v.use(Kit.BRONZE)
	v.hoop(0.07, 0.176, 0.014)
	v.hoop(0.2, 0.185, 0.014)
	v.turned([[0.052, 0.37], [0.07, 0.38], [0.07, 0.42], [0.04, 0.44], [0, 0.44]])
	for i in 8:
		v.ball(_round(TAU * i / 8.0, 0.196, 0.135), Vector3.ONE * 0.013, Vector3.ZERO, 6)
	v.node(w, "tank", Vector3(0, 0.09, -0.19))
	var r := Kit.new(4)  # it is pushed up out of the vessel by the pressure
	r.use(Kit.STEEL).rod(Vector3(0, -0.16, 0), Vector3(0, 0.05, 0), 0.016)
	r.use(Kit.BRONZE).ball(Vector3(0, 0.075, 0), Vector3.ONE * 0.042, Vector3.ZERO, 10)
	r.node(w, "rod", Vector3(0, 0.53, -0.19))
	var g := Kit.new(5)
	g.use(Kit.BRONZE).rod(Vector3(0.215, 0.13, -0.19), Vector3(0.215, 0.16, -0.19), 0.03)
	g.rod(Vector3(0.215, 0.38, -0.19), Vector3(0.215, 0.41, -0.19), 0.03)
	g.use([Color(0.13, 0.17, 0.19), 0.0, 0.15]).rod(Vector3(0.215, 0.16, -0.19), Vector3(0.215, 0.38, -0.19), 0.019)
	g.node(w)
	Kit.show(Kit.kept("level", func(e: Kit) -> void: e.use([Color(0.3, 0.68, 0.8), 0.0, 0.2, 0.0, 0.7]).rod(Vector3.ZERO, Vector3(0, 0.22, 0), 0.023)), w, "level", Vector3(0.215, 0.16, -0.19))
	var h := Kit.new(6)  # the valve
	h.at = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO)
	h.use(Kit.RED).hoop(0.0, 0.095, 0.015, 1.0)
	h.at = Transform3D.IDENTITY
	for i in 3:
		var d := Vector3(0, cos(PI * i / 3.0), sin(PI * i / 3.0)) * 0.09
		h.rod(-d, d, 0.01, -1.0, 6)
	h.use(Kit.IRON).rod(Vector3(-0.03, 0, 0), Vector3(0.1, 0, 0), 0.02)
	h.node(w, "wheel", Vector3(-0.27, 0.24, -0.19))
	var n := Kit.new(7)
	var along := Vector3(PI / 2.0, 0, 0)
	n.use(metal).turned([[0, -0.16], [0.07, -0.16], [0.085, -0.1], [0.1, -0.03], [0.1, 0.05], [0.075, 0.13], [0.058, 0.38], [0.046, 0.6], [0.046, 0.63], [0, 0.63]], 0, Vector3.ZERO, along)
	n.use(Kit.BRONZE).turned([[0.044, 0.58], [0.068, 0.6], [0.072, 0.67], [0.052, 0.69], [0.04, 0.66]], 0, Vector3.ZERO, along)
	for z in [[-0.1, 0.09], [0.06, 0.103], [0.24, 0.072], [0.42, 0.06]]:
		n.at = Transform3D(Basis.from_euler(along), Vector3(0, 0, z[0]))
		n.hoop(0.0, z[1], 0.013, 1.1)
	n.at = Transform3D.IDENTITY
	n.use(Kit.HOLE).turned([[0, 0.64], [0.042, 0.64], [0.042, 0.65], [0, 0.65]], 0, Vector3.ZERO, along)
	var barrel := n.node(w, "barrel", Vector3(0, 0.36, 0.05))
	Kit.show(Kit.kept("bead", func(e: Kit) -> void: e.use([Color(0.42, 0.68, 0.78), 0.0, 0.06, 0.0, 0.25]).ball(Vector3.ZERO, Vector3(0.05, 0.05, 0.06), Vector3.ZERO, 10)), barrel, "bead", Vector3(0, 0, 0.68))


# --- Sniper, Deadeye and Splitshot ---------------------------------------------------------------

## A slender lookout: a stone shaft and a nest of boards where a marksman keeps watch.
static func _sniper(k: Kit, w: Node3D) -> void:
	k.use(Kit.FIELD).turned([[0, 0], [0.475, 0, 0.8], [0.45, 0.12], [0.34, 0.7], [0.3, 1.35], [0.34, 1.5], [0, 1.5]])
	_foot(k, 0.445, Kit.FIELD)
	k.use(Kit.IRON).hoop(0.72, 0.342, 0.016)
	k.use(Kit.HOLE)
	for s in 3:  # arrow slits
		k.box(Vector3(0.035, 0.17, 0.03), _round(PI / 4.0 + s * TAU / 3.0, 0.322, 1.02), Vector3(-0.05, PI / 4.0 + s * TAU / 3.0, 0), 0.01)
	k.use(Kit.DARK_OAK)
	for i in 8:
		k.beam(_round(TAU * i / 8.0, 0.29, 1.3), _round(TAU * i / 8.0, 0.42, 1.57), 0.05)
	k.use(Kit.PALE_OAK).deck(1.6, 0.45, 7)
	k.use(Kit.OAK)
	for i in 15:  # the nest: boards of uneven height round the deck, open for no one
		var a := TAU * i / 15.0
		k.box(Vector3(0.17, 0.21 * k.rng.randf_range(0.8, 1.15), 0.035), _round(a, 0.445, 1.69), Vector3(0.12, a, 0), 0.014)
	k.use(Kit.IRON).hoop(1.65, 0.448, 0.015)
	k.banner(0.0, 0.47, 1.56, 0.24, 0.66, Kit.NAVY)
	k.use(Kit.LEAVES)
	for i in 8:
		k.leaves(_round(PI / 2.0 + 0.25 * sin(i * 1.3), 0.44 - i * 0.016, 0.12 + i * 0.12), 0.07 - i * 0.003, 3)

	w.position.y = 1.63
	_marksman(w, [Color(0.27, 0.34, 0.2), 0.0, 0.95], [Color(0.36, 0.25, 0.15), 0.0, 0.9], Kit.RED)
	var g := Kit.new(3)
	g.use(Kit.OAK).beam(Vector3(0, -0.05, -0.17), Vector3(0, 0.0, 0.1), 0.05, 0.075, 0.02)
	g.beam(Vector3(0, 0.0, 0.05), Vector3(0, 0.0, 0.42), 0.045, 0.05, 0.015)
	g.use(Kit.STEEL).rod(Vector3(0, 0.03, 0.05), Vector3(0, 0.03, 0.86), 0.024, 0.019)
	g.use(Kit.BRONZE)
	for z in [0.16, 0.4, 0.84]:
		g.rod(Vector3(0, 0.03, z), Vector3(0, 0.03, z + 0.035), 0.034)
	g.use(Kit.IRON).rod(Vector3(0, 0.085, 0.02), Vector3(0, 0.085, 0.26), 0.026, 0.032)
	g.use(Kit.MINERAL).ball(Vector3(0, 0.085, 0.262), Vector3(0.026, 0.026, 0.01), Vector3.ZERO, 8)
	var gun := g.node(w, "gun", Vector3(0.06, 0.44, 0.03))
	_charge(gun, Vector3(0, 0.058, 0.3), 0.5, 0.011)


## A figure in a cloak and a broad hat behind the gun. "man" is what leans back when it fires.
static func _marksman(w: Node3D, cloak: Array, hat: Array, scarf: Array) -> void:
	var k := Kit.new(8)
	k.use(cloak)
	k.turned([[0, 0.0], [0.17, 0.0], [0.185, 0.03], [0.155, 0.13], [0.115, 0.3], [0.075, 0.38], [0, 0.4]], 0, Vector3(0, 0, -0.03))
	k.tube([Vector3(0.09, 0.32, -0.02), Vector3(0.15, 0.28, 0.08), Vector3(0.09, 0.4, 0.16)], [0.05, 0.045, 0.034], 7)
	k.tube([Vector3(-0.09, 0.32, -0.02), Vector3(-0.12, 0.3, 0.14), Vector3(0.02, 0.4, 0.3)], [0.05, 0.043, 0.034], 7)
	k.use([Color(0.8, 0.6, 0.46), 0.0, 0.8])
	k.ball(Vector3(0.0, 0.46, 0.0), Vector3(0.075, 0.08, 0.078))
	k.ball(Vector3(0.09, 0.415, 0.17), Vector3.ONE * 0.034, Vector3.ZERO, 8)
	k.ball(Vector3(0.03, 0.415, 0.31), Vector3.ONE * 0.034, Vector3.ZERO, 8)
	k.use(scarf).turned([[0.05, 0.36], [0.095, 0.365], [0.1, 0.4], [0.06, 0.425]], 0, Vector3(0, 0, -0.01))
	k.tube([Vector3(-0.04, 0.39, -0.09), Vector3(-0.07, 0.36, -0.17), Vector3(-0.05, 0.31, -0.24)], [0.03, 0.026, 0.012], 6, 0.5)
	k.use(hat).turned([[0, 0.49], [0.1, 0.495], [0.185, 0.475], [0.19, 0.49], [0.1, 0.52], [0.088, 0.585], [0.06, 0.62], [0, 0.61]], 0, Vector3(0, 0, -0.01), Vector3(0.09, 0, 0), 0.01)
	k.use(scarf).turned([[0.085, 0.52], [0.103, 0.52], [0.1, 0.545], [0.085, 0.545]], 0, Vector3(0, 0, -0.01), Vector3(0.09, 0, 0), 0.004)
	k.use(Kit.CREAM).tube([Vector3(-0.09, 0.53, -0.03), Vector3(-0.13, 0.6, -0.11), Vector3(-0.12, 0.62, -0.2)], [0.012, 0.024, 0.006], 5, 0.35)
	k.node(w, "man")


## The light that climbs along a barrel while it loads: one long, drawn out by TowerRig.
static func _charge(gun: Node3D, pos: Vector3, length: float, thick: float, stuff := [Color(0.2, 0.68, 0.95), 0.0, 1.0, 0.0, 1.5]) -> void:
	var k := Kit.new(1)
	k.use(stuff).box(Vector3(thick * 2.0, thick * 1.4, length), Vector3(0, 0, length * 0.5), Vector3.ZERO, thick * 0.5)
	k.node(gun, "charge", pos)


## A dark spire crowned with iron; the marksman on it has a gun longer than the tower is wide.
static func _deadeye(k: Kit, w: Node3D) -> void:
	k.use(Kit.FLINT, 0.8).turned([[0, 0], [0.475, 0, 0.8], [0.445, 0.14], [0.35, 0.75], [0.315, 1.55], [0.37, 1.72], [0.42, 1.78], [0.42, 1.9], [0, 1.9]], 6)
	_foot(k, 0.452, Kit.FLINT)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		k.use(Kit.FLINT, 1.0).beam(_round(a, 0.485, 0.0), _round(a, 0.36, 0.78), 0.11, 0.13, 0.04)
		k.use(Kit.IRON).rod(_round(a, 0.4, 1.8), _round(a, 0.49, 2.12), 0.042, 0.0, 6)
		k.ball(_round(a, 0.41, 1.83), Vector3.ONE * 0.055, Vector3.ZERO, 8)
	k.use(Kit.IRON)
	k.at = Transform3D(Basis(Vector3.UP, 0.0), Vector3.ZERO)
	for y in [0.86, 1.5]:
		k.turned([[0.3, y], [0.36, y], [0.36, y + 0.05], [0.3, y + 0.05]], 6)
	k.use(Kit.MINERAL)
	for i in 3:  # veins of mineral in the walls
		k.box(Vector3(0.045, 0.3, 0.02), _round(TAU * i / 3.0, 0.342, 1.18), Vector3(-0.045, TAU * i / 3.0, 0), 0.01)
	k.use(Kit.DARK_OAK).deck(1.905, 0.4, 7)
	k.banner(PI / 6.0 + PI / 3.0, 0.4, 1.7, 0.23, 0.68, [Color(0.36, 0.06, 0.07), 0.0, 0.95], [Color(0.13, 0.11, 0.12)])
	k.banner(-PI / 6.0 + PI / 6.0, 0.4, 1.7, 0.23, 0.68, [Color(0.36, 0.06, 0.07), 0.0, 0.95], [Color(0.13, 0.11, 0.12)])

	w.position.y = 1.94
	_marksman(w, [Color(0.13, 0.12, 0.14), 0.0, 0.95], [Color(0.1, 0.09, 0.1), 0.0, 0.9], [Color(0.5, 0.07, 0.06), 0.0, 0.9])
	var b := Kit.new(2)  # the fork the gun rests on
	b.use(Kit.IRON).turned([[0, 0], [0.12, 0], [0.1, 0.03], [0.035, 0.05], [0.03, 0.3], [0, 0.3]], 0, Vector3(0.06, 0, 0.3))
	for side in [-0.06, 0.06]:
		b.beam(Vector3(0.06, 0.28, 0.3), Vector3(0.06 + side, 0.44, 0.3), 0.025)
	b.node(w)
	var g := Kit.new(3)
	g.use(Kit.DARK_OAK).beam(Vector3(0, -0.06, -0.2), Vector3(0, 0.0, 0.12), 0.06, 0.1, 0.025)
	g.use(Kit.IRON).beam(Vector3(0, 0.0, 0.05), Vector3(0, 0.0, 0.5), 0.07, 0.07, 0.02)
	for side in [-0.032, 0.032]:  # two rails: the light runs between them
		g.beam(Vector3(side, 0.03, 0.3), Vector3(side * 0.9, 0.03, 1.28), 0.026, 0.06, 0.01)
	g.use(Kit.BRONZE)
	for i in 4:
		g.box(Vector3(0.12 - i * 0.008, 0.105 - i * 0.006, 0.05), Vector3(0, 0.03, 0.5 + i * 0.23), Vector3.ZERO, 0.02)
	g.use(Kit.IRON).rod(Vector3(0, 0.12, -0.02), Vector3(0, 0.12, 0.3), 0.032, 0.042)
	g.use([Color(0.85, 0.14, 0.1), 0.0, 0.1, 0.0, 0.8]).ball(Vector3(0, 0.12, 0.305), Vector3(0.034, 0.034, 0.012), Vector3.ZERO, 8)
	g.use(Kit.IRON).box(Vector3(0.14, 0.1, 0.08), Vector3(0, 0.03, 1.28), Vector3.ZERO, 0.02)
	var gun := g.node(w, "gun", Vector3(0.06, 0.45, 0.02))
	_charge(gun, Vector3(0, 0.04, 0.42), 0.86, 0.02)


## An iron-bound tower with a wide steel bow that looses three bolts of mineral at once.
static func _splitshot(k: Kit, w: Node3D) -> void:
	k.use(Kit.FLINT).turned([[0, 0], [0.48, 0, 0.8], [0.46, 0.1], [0.39, 0.75], [0.385, 0.95], [0.45, 1.08], [0.45, 1.2], [0, 1.2]])
	_foot(k, 0.456, Kit.FLINT)
	k.use(Kit.COPPER)
	k.hoop(0.5, 0.424, 0.02)
	k.hoop(0.9, 0.39, 0.02)
	k.use(Kit.IRON)
	for i in 6:  # straps between the bands
		var a := TAU * (i + 0.5) / 6.0
		k.beam(_round(a, 0.428, 0.5), _round(a, 0.392, 0.92), 0.045, 0.025, 0.01)
	k.use(Kit.FLINT, 1.15).merlons(1.18, 0.41, 8, Vector3(0.17, 0.1, 0.1), PI / 8.0)
	k.use(Kit.DARK_OAK).deck(1.205, 0.38, 6)
	k.banner(0.0, 0.46, 1.05, 0.25, 0.5, Kit.NAVY)
	k.use(Kit.MINERAL).cluster(Vector3(0.44, 0, 0.44), 0.13, 5)
	k.lantern(_round(-PI * 0.75, 0.44, 1.0), _round(-PI * 0.75, 0.55, 0.88))

	w.position.y = 1.235
	var b := Kit.new(2)
	b.use(Kit.IRON).turned([[0, 0], [0.3, 0], [0.3, 0.035], [0.24, 0.05], [0.09, 0.06], [0.08, 0.13], [0, 0.13]])
	b.use(Kit.DARK_OAK).beam(Vector3(0, 0.17, -0.42), Vector3(0, 0.17, 0.38), 0.17, 0.1, 0.03)
	b.use(Kit.OAK)
	for s in [-1.0, 1.0]:  # the three grooves fan out
		b.beam(Vector3(s * 0.05, 0.19, -0.2), Vector3(s * 0.17, 0.19, 0.42), 0.07, 0.07)
	b.use(Kit.STEEL).box(Vector3(0.42, 0.09, 0.08), Vector3(0, 0.2, 0.33), Vector3.ZERO, 0.025)
	b.use(Kit.COPPER)
	for s in [-1.0, 1.0]:
		b.ball(Vector3(s * 0.2, 0.225, 0.33), Vector3(0.05, 0.05, 0.055), Vector3.ZERO, 10)
	b.box(Vector3(0.2, 0.12, 0.04), Vector3(0, 0.175, -0.22), Vector3.ZERO, 0.015)
	b.use(Kit.IRON).turned([[0, 0], [0.1, 0], [0.11, 0.05], [0.07, 0.07], [0, 0.07]], 0, Vector3(0, 0.21, -0.35))
	b.node(w)
	_winch(w, Vector3(0, 0.17, -0.45), 0.17, 0.12)
	_bow(w, "", 0.0, Vector3(0.2, 0.225, 0.33), Vector3(0.38, 0, -0.13), 0.044, Kit.STEEL, -0.2, 0.36, ["arrow_l", "arrow", "arrow_r"], 0.26)
	for i in 3:
		var bolt := Kit.show(bolt_mesh(), w, ["arrow_l", "arrow", "arrow_r"][i], Vector3(0, 0.27, 0))
		bolt.rotation.y = (i - 1) * 0.2
		bolt.scale = Vector3.ONE * 0.8
	var c := Kit.new(6)
	c.use(Kit.MINERAL).cluster(Vector3.ZERO, 0.15, 6)
	c.node(w, "crystal", Vector3(0, 0.27, -0.35))


# --- Slow, Frost and Tremor --------------------------------------------------------------------

## A worn basin of blue stone, full of snow, that a great ice crystal has grown out of.
static func _slow(k: Kit, w: Node3D) -> void:
	k.use(Kit.BLUE).turned([[0, 0], [0.475, 0, 0.8], [0.455, 0.1], [0.385, 0.5], [0.4, 0.64], [0.465, 0.78], [0.465, 0.88], [0.39, 0.89], [0.36, 0.8], [0, 0.8]])
	_foot(k, 0.45, Kit.BLUE)
	k.use(Kit.BLUE, 1.12)
	for i in 7:
		if i != 2 and i != 5:  # some have fallen
			k.box(Vector3(0.2, 0.15 * k.rng.randf_range(0.75, 1.2), 0.1), _round(TAU * i / 7.0, 0.43, 0.94), Vector3(0, TAU * i / 7.0, k.rng.randf_range(-0.07, 0.07)), 0.045)
	k.use(Kit.SNOW).turned([[0.4, 0.8], [0.36, 0.85], [0.2, 0.9], [0, 0.92]])
	for i in 5:
		k.ball(_round(TAU * i / 5.0 + 0.4, 0.3, 0.85), Vector3(0.1, 0.05, 0.09), Vector3(0, i, 0), 10)
	for a in [0.55, 2.3, 4.4]:  # snow that lies on the rim
		k.ball(_round(a, 0.435, 0.895), Vector3(0.12, 0.028, 0.05), Vector3(0, a, 0), 10)
	k.use(Kit.ICE)
	for i in 13:
		var a := TAU * (i + k.rng.randf_range(-0.25, 0.25)) / 13.0
		k.rod(_round(a, 0.45, 0.8), _round(a, 0.445, 0.8 - k.rng.randf_range(0.08, 0.2)), 0.024, 0.0, 6)
	k.cluster(Vector3(0.43, 0, 0.42), 0.12, 5)
	k.cluster(Vector3(-0.45, 0, 0.38), 0.09, 4)

	w.position.y = 0.86
	var c := Kit.new(4)
	c.use(Kit.ICE).cluster(Vector3.ZERO, 0.42, 7)
	c.node(w, "crystal")
	_shards(w, 6, 0.36, 0.055, 0.45, Kit.ICE)


## Splinters that circle the crystal; TowerRig draws them in and flings them out again.
static func _shards(w: Node3D, count: int, r: float, size: float, y: float, stuff: Array) -> void:
	var k := Kit.new(9)
	k.use(stuff)
	for i in count:
		var p := _round(TAU * i / count, r, 0.07 * sin(i * 2.6))
		var lean := Vector3(sin(i * 1.9) * 0.3, 1.0, cos(i * 2.3) * 0.3).normalized() * size * k.rng.randf_range(1.2, 1.9)
		k.crystal(p - lean, p + lean, size * 0.55, true, 5)
	k.node(w, "ring", Vector3(0, y, 0))


## A spire the frost has taken over: thorns of ice close round a tall crystal in the air.
static func _frost(k: Kit, w: Node3D) -> void:
	k.use(Kit.BLUE).turned([[0, 0], [0.475, 0, 0.8], [0.45, 0.12], [0.35, 0.7], [0.29, 1.15], [0.33, 1.3], [0.4, 1.38], [0.4, 1.47], [0, 1.47]])
	_foot(k, 0.448, Kit.BLUE)
	k.use(Kit.SNOW).turned([[0.33, 1.46], [0.3, 1.49], [0.14, 1.52], [0, 1.53]])
	for i in 5:  # snow on the ledge
		k.ball(_round(i * 1.35, 0.345, 0.71), Vector3(0.1, 0.022, 0.035), Vector3(0, i * 1.35, 0), 8)
	k.use(Kit.ICE)
	for i in 12:  # a crown of ice, long and short by turns
		var a := TAU * i / 12.0
		var long := i % 2 == 0
		k.crystal(_round(a, 0.345, 1.36), _round(a, 0.5 if long else 0.43, 2.02 if long else 1.72), 0.072 if long else 0.06)
	for i in 9:  # ice that climbs the wall
		var a := TAU * i / 9.0 * 2.0 + 0.3
		var y := 0.05 + i * 0.1
		var r := lerpf(0.44, 0.3, y / 1.2)
		k.crystal(_round(a, r - 0.04, y), _round(a + 0.1, r + 0.07, y + k.rng.randf_range(0.25, 0.42)), k.rng.randf_range(0.05, 0.075))
	for i in 12:
		var a := TAU * (i + k.rng.randf_range(-0.25, 0.25)) / 12.0
		k.rod(_round(a, 0.39, 1.39), _round(a, 0.38, 1.39 - k.rng.randf_range(0.1, 0.24)), 0.024, 0.0, 6)
	k.cluster(Vector3(0.44, 0, 0.42), 0.15, 5)

	w.position.y = 1.55
	var c := Kit.new(4)
	c.use(Kit.ICE).crystal(Vector3(0, -0.4, 0), Vector3(0, 0.45, 0), 0.135, true)
	c.node(w, "crystal", Vector3(0, 0.55, 0))
	_shards(w, 7, 0.25, 0.038, 0.62, Kit.ICE)


## A frame of standing stones; the block that hangs in it is hauled up and slams down.
static func _tremor(k: Kit, w: Node3D) -> void:
	k.use(Kit.BLUE, 0.85).turned([[0, 0], [0.49, 0, 0.8], [0.475, 0.1], [0.445, 0.46], [0.47, 0.52], [0.47, 0.62], [0, 0.62]], 4)
	_foot(k, 0.472, Kit.BLUE)
	for s in 4:
		k.at = Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3.ZERO)
		k.use([Kit.BLUE[0], 0.08, 0.9], 0.95)
		k.beam(Vector3(0.39, 0.58, 0.39), Vector3(0.335, 1.52, 0.335), 0.17, 0.17, 0.055)
		k.use(Kit.IRON).beam(Vector3(-0.36, 1.52, 0.33), Vector3(0.36, 1.52, 0.33), 0.06, 0.09, 0.02)
		k.box(Vector3(0.2, 0.07, 0.2), Vector3(0.345, 1.36, 0.345), Vector3.ZERO, 0.02)
		k.use(Kit.MINERAL).box(Vector3(0.028, 0.34, 0.012), Vector3(0.375, 0.98, 0.465), Vector3(-0.055, 0, 0.0), 0.005)  # a carved rune
		k.box(Vector3(0.07, 0.028, 0.012), Vector3(0.375, 1.05, 0.462), Vector3(-0.055, 0, 0.5), 0.005)
		k.use(Kit.BLUE, 1.1).box(Vector3(0.15, 0.09, 0.15), Vector3(0.335, 1.58, 0.335), Vector3(0, 0.1, 0), 0.04)
	k.at = Transform3D.IDENTITY
	k.use(Kit.MINERAL)
	for i in 6:  # the bed it falls on
		k.crystal(_round(TAU * i / 6.0, 0.2, 0.6), _round(TAU * i / 6.0, 0.29, 0.74), 0.06)
	k.use(Kit.BLUE, 1.1).turned([[0, 0.6], [0.26, 0.6], [0.23, 0.68], [0, 0.68]])

	w.position.y = 0.68
	var h := Kit.new(5)
	h.use([Color(0.47, 0.45, 0.45), 0.05, 0.9]).turned([[0, 0], [0.2, 0], [0.235, 0.05], [0.225, 0.36], [0.17, 0.44], [0, 0.44]], 4, Vector3.ZERO, Vector3.ZERO, 0.03)
	h.use(Kit.IRON).turned([[0.2, 0.1], [0.245, 0.1], [0.243, 0.155], [0.2, 0.155]], 4)
	h.turned([[0.2, 0.29], [0.24, 0.29], [0.237, 0.345], [0.2, 0.345]], 4)
	h.use(Kit.MINERAL)
	for s in 4:
		h.box(Vector3(0.1, 0.03, 0.02), _round(s * PI / 2.0, 0.232, 0.222), Vector3(0, s * PI / 2.0, 0.5), 0.006)
		h.box(Vector3(0.1, 0.03, 0.02), _round(s * PI / 2.0, 0.232, 0.222), Vector3(0, s * PI / 2.0, -0.5), 0.006)
	h.use(Kit.IRON).tube([Vector3(-0.07, 0.42, 0), Vector3(-0.05, 0.52, 0), Vector3(0.05, 0.52, 0), Vector3(0.07, 0.42, 0)], 0.022, 6)
	h.node(w, "hammer")
	var c := Kit.new(6)  # its chain, one long, from the frame downward
	c.use(Kit.IRON).rod(Vector3.ZERO, Vector3(0, 0, 1), 0.022, -1.0, 6)
	c.node(w, "chain", Vector3(0, 0.86, 0))
	var y := Kit.new(7)
	y.use(Kit.IRON).beam(Vector3(-0.33, 0.86, 0), Vector3(0.33, 0.86, 0), 0.07, 0.08, 0.02)
	y.use(Kit.COPPER).rod(Vector3(0, 0.86, -0.06), Vector3(0, 0.86, 0.06), 0.085)
	y.node(w)


# --- Storm, Laser, Thunder and Aura --------------------------------------------------------------

## A tower wound with copper; three claws hold an aether crystal that calls up the wind.
static func _storm(k: Kit, w: Node3D) -> void:
	k.use(Kit.DUSK).turned([[0, 0], [0.475, 0, 0.8], [0.45, 0.12], [0.36, 0.75], [0.34, 1.02], [0.4, 1.14], [0.42, 1.2], [0.42, 1.3], [0.3, 1.33], [0, 1.33]])
	_foot(k, 0.448, Kit.DUSK)
	k.use(Kit.COPPER)
	var wire := []
	for i in 40:  # a wire winds up round it
		var t := i / 39.0
		wire.append(_round(t * TAU * 2.6 + 0.4, lerpf(0.428, 0.362, minf(t * 1.25, 1.0)) + 0.012, 0.34 + t * 0.72))
	k.tube(wire, 0.018, 5)
	k.hoop(1.25, 0.424, 0.022)
	k.hoop(1.33, 0.26, 0.028)
	k.use(Kit.DUSK, 1.2).merlons(1.28, 0.37, 6, Vector3(0.13, 0.09, 0.1), PI / 6.0)
	k.banner(0.0, 0.43, 1.12, 0.24, 0.5, Kit.PLUM, [Color(0.64, 0.46, 0.3)])
	k.use(Kit.AETHER).cluster(Vector3(0.43, 0, 0.43), 0.12, 5)

	w.position.y = 1.33
	for i in 3:
		var claw := Kit.new(3)
		var a := TAU * i / 3.0 + PI / 3.0
		claw.use(Kit.COPPER)
		claw.tube([Vector3.ZERO, _round(a, 0.13, 0.13), _round(a, 0.15, 0.36), _round(a, 0.05, 0.58), _round(a, -0.05, 0.68)], [0.06, 0.058, 0.048, 0.034, 0.01], 8)
		claw.ball(Vector3(0, 0.01, 0), Vector3(0.075, 0.05, 0.075), Vector3.ZERO, 8)
		claw.node(w, "claw%d" % i, _round(a, 0.23, 0.0))
	var c := Kit.new(4)
	c.use(Kit.AETHER).crystal(Vector3(0, -0.3, 0), Vector3(0, 0.34, 0), 0.13, true)
	c.node(w, "crystal", Vector3(0, 0.42, 0))
	_shards(w, 5, 0.24, 0.034, 0.4, Kit.AETHER)


## A gun without powder: light climbs through a crystal held in copper rings.
static func _laser(k: Kit, w: Node3D) -> void:
	k.use(Kit.DUSK).turned([[0, 0], [0.485, 0, 0.8], [0.465, 0.1], [0.395, 0.8], [0.44, 0.92], [0.44, 1.02], [0, 1.02]], 4)
	_foot(k, 0.468, Kit.DUSK)
	for s in 4:
		k.at = Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3.ZERO)
		k.use(Kit.COPPER).tube([Vector3(0.44, 0.0, 0.44), Vector3(0.43, 0.3, 0.43), Vector3(0.375, 0.82, 0.375), Vector3(0.42, 1.0, 0.42), Vector3(0.38, 1.12, 0.38)], 0.034, 7)
		k.ball(Vector3(0.38, 1.14, 0.38), Vector3.ONE * 0.055, Vector3.ZERO, 10)
		k.use(Kit.AETHER).box(Vector3(0.05, 0.28, 0.02), Vector3(0, 0.6, 0.417), Vector3(-0.095, 0, 0), 0.01)
		k.use(Kit.COPPER).box(Vector3(0.1, 0.34, 0.02), Vector3(0, 0.6, 0.41), Vector3(-0.095, 0, 0), 0.01)
		k.use(Kit.DUSK, 1.2).box(Vector3(0.24, 0.09, 0.1), Vector3(0, 1.05, 0.395), Vector3.ZERO, 0.035)
	k.at = Transform3D.IDENTITY

	w.position.y = 1.03
	var b := Kit.new(2)
	b.use(Kit.IRON).turned([[0, 0], [0.31, 0], [0.31, 0.04], [0.25, 0.06], [0.14, 0.07], [0.12, 0.14], [0, 0.14]])
	b.use(Kit.COPPER)
	for side: float in [-1.0, 1.0]:  # the fork it swings in
		b.tube([Vector3(side * 0.08, 0.1, -0.02), Vector3(side * 0.22, 0.16, -0.02), Vector3(side * 0.225, 0.36, -0.02), Vector3(side * 0.2, 0.44, -0.02)], [0.045, 0.045, 0.036, 0.03], 7)
		b.rod(Vector3(side * 0.14, 0.4, -0.02), Vector3(side * 0.26, 0.4, -0.02), 0.045)
	b.node(w)
	var along := Vector3(PI / 2.0, 0, 0)
	var g := Kit.new(3)
	g.use(Kit.IRON).turned([[0, -0.36], [0.07, -0.35], [0.13, -0.28], [0.145, -0.12], [0.12, -0.06], [0.06, -0.05], [0, -0.05]], 0, Vector3.ZERO, along)
	g.use(Kit.COPPER)
	for z in [-0.3, -0.2, -0.1]:
		g.at = Transform3D(Basis.from_euler(along), Vector3(0, 0, z))
		g.hoop(0.0, 0.14, 0.02, 1.0)
	g.at = Transform3D(Basis.from_euler(along), Vector3(0, 0, 0.5))
	g.hoop(0.0, 0.115, 0.024, 1.0)
	g.at = Transform3D.IDENTITY
	for i in 3:  # rails that hold the lens in front of the crystal
		var a := TAU * i / 3.0 + PI
		var d := Vector3(sin(a), cos(a), 0)
		g.tube([d * 0.12 + Vector3(0, 0, -0.1), d * 0.15 + Vector3(0, 0, 0.12), d * 0.115 + Vector3(0, 0, 0.5)], 0.016, 6)
	g.use(Kit.AETHER).crystal(Vector3(0, 0, -0.1), Vector3(0, 0, 0.44), 0.075, true)
	var barrel := g.node(w, "barrel", Vector3(0, 0.4, -0.02))
	for i in 2:
		var r := Kit.new(5 + i)
		r.at = Transform3D(Basis.from_euler(along), Vector3.ZERO)
		r.use(Kit.COPPER).hoop(0.0, 0.17 - i * 0.02, 0.013, 1.2)
		for j in 3:
			r.use(Kit.AETHER).ball(_round(TAU * j / 3.0, 0.17 - i * 0.02, 0.0), Vector3(0.028, 0.02, 0.028), Vector3.ZERO, 6)
		r.node(barrel, "ring%d" % (i + 1), Vector3(0, 0, 0.08 + i * 0.22))
	Kit.show(Kit.kept("laser_core", func(e: Kit) -> void: e.use([Color(1.0, 0.35, 0.72), 0.0, 1.0, 0.0, 1.6]).ball(Vector3.ZERO, Vector3(0.075, 0.075, 0.03))), barrel, "core", Vector3(0, 0, 0.5))


## The tallest spire: a coil of copper with a ball of current on top.
static func _thunder(k: Kit, w: Node3D) -> void:
	k.use(Kit.DUSK, 0.85).turned([[0, 0], [0.475, 0, 0.8], [0.445, 0.14], [0.35, 0.7], [0.29, 1.35], [0.35, 1.5], [0.38, 1.55], [0.38, 1.64], [0.2, 1.68], [0, 1.68]], 6)
	_foot(k, 0.452, Kit.DUSK)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 3.0
		k.use(Kit.DUSK, 1.1).beam(_round(a, 0.5, 0.0), _round(a, 0.34, 0.95), 0.1, 0.13, 0.04)
		k.use(Kit.COPPER).rod(_round(a, 0.335, 1.55), _round(a, 0.345, 1.95), 0.034, 0.024, 8)
		k.ball(_round(a, 0.345, 1.98), Vector3.ONE * 0.052, Vector3.ZERO, 10)
		k.ball(_round(a, 0.335, 1.66), Vector3(0.055, 0.03, 0.055), Vector3.ZERO, 10)
	k.use(Kit.COPPER)
	for y in [0.98, 1.3]:
		k.turned([[0.26, y], [0.345 - y * 0.02, y], [0.34 - y * 0.02, y + 0.045], [0.26, y + 0.045]], 6)
	k.use(Kit.AETHER)
	for i in 3:
		k.box(Vector3(0.05, 0.22, 0.02), _round(TAU * i / 3.0, 0.332, 0.78 + 0.0), Vector3(-0.09, TAU * i / 3.0, 0), 0.01)
	k.use(Kit.IRON).turned([[0, 1.66], [0.2, 1.66], [0.17, 1.72], [0.085, 1.76], [0.07, 2.28], [0, 2.28]])
	k.use(Kit.COPPER)
	var coil := []
	for i in 73:
		var t := i / 72.0
		coil.append(_round(t * TAU * 6.0, lerpf(0.145, 0.095, t), 1.78 + t * 0.42))
	k.tube(coil, 0.019, 5)
	k.hoop(2.28, 0.15, 0.045, 1.0)

	w.position.y = 2.28
	var o := Kit.new(4)
	o.use([Color(0.46, 0.32, 0.68), 0.0, 0.1, 0.0, 0.4]).ball(Vector3.ZERO, Vector3(0.15, 0.17, 0.15))
	o.node(w, "orb", Vector3(0, 0.24, 0))
	for i in 2:
		var r := Kit.new(5 + i)
		r.use(Kit.COPPER).hoop(0.0, 0.215 + i * 0.05, 0.011, 1.4)
		for j in 4:
			r.ball(_round(TAU * j / 4.0, 0.215 + i * 0.05, 0.0), Vector3.ONE * 0.021, Vector3.ZERO, 6)
		r.node(w, "ring%d" % (i + 1), Vector3(0, 0.24, 0))


## A pale obelisk with a halo; it helps its neighbours instead of shooting.
static func _aura(k: Kit, w: Node3D) -> void:
	k.use(Kit.PALE).turned([[0, 0], [0.48, 0, 0.8], [0.47, 0.1], [0.45, 0.32], [0.4, 0.34], [0.4, 0.44], [0.3, 0.46], [0, 0.46]])
	_foot(k, 0.462, Kit.PALE)
	k.use(Kit.PALE).turned([[0.27, 0.44], [0.27, 0.5], [0.21, 0.55], [0.15, 1.35], [0.0, 1.55]], 4)
	k.use(Kit.BRONZE).turned([[0.2, 0.62], [0.225, 0.62], [0.22, 0.68], [0.19, 0.68]], 4)
	k.turned([[0.13, 1.3], [0.17, 1.3], [0.165, 1.35], [0.0, 1.58]], 4)
	for i in 4:
		k.tube([_round(PI / 2.0 * i + PI / 4.0, 0.36, 0.42), _round(PI / 2.0 * i + PI / 4.0, 0.4, 0.62), _round(PI / 2.0 * i + PI / 4.0, 0.32, 0.8)], [0.03, 0.026, 0.004], 6)
	w.position.y = 1.55
	var h := Kit.new(4)
	h.use(Kit.BRONZE).hoop(0.0, 0.34, 0.028, 0.9)
	for i in 6:
		h.crystal(_round(TAU * i / 6.0, 0.35, 0.0), _round(TAU * i / 6.0, 0.45, 0.0), 0.03)
	h.node(w, "ring", Vector3(0, 0.12, 0))
	var g := Kit.new(5)
	g.use([Color(0.86, 0.62, 0.26), 0.05, 0.1, 0.0, 0.45]).crystal(Vector3(0, -0.17, 0), Vector3(0, 0.2, 0), 0.1, true)
	g.node(w, "crystal", Vector3(0, 0.3, 0))
