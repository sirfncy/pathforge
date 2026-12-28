class_name Buildings
extends RefCounted
## What every building but the towers looks like: stone feet with openings for the belts, timber,
## shingles, cloth and fire, put together with Kit in the paint of the towers. Each kind is made
## once, and what stands on the map are copies. In a building's own frame its first tile lies
## round the origin, goods come out toward +X and its second row of tiles is toward +Z.
##
## A part that moves has the meta "anim" = [axis, speed, mode] and perhaps "blow" = [kind, place]:
## what flies when it strikes. The root may have the meta "breath" = [[kind, place, seconds between
## two], ...]: smoke and sparks that a working building gives off. See Machinery.

const EAST := PI / 2.0   ## which way a wall looks, as an angle round the Y axis
const WEST := -PI / 2.0
const SOUTH := 0.0
const NORTH := PI

## The fire of an ammo factory shows what it makes.
const FORGE_FIRE := {
	"arrows": [Color(1.0, 0.46, 0.12), 0.0, 1.0, 0.0, 1.7],
	"boulders": [Color(0.3, 0.6, 1.0), 0.0, 1.0, 0.0, 1.2],
	"": [Color(0.1, 0.085, 0.08), 0.0, 1.0],  # no recipe yet: a cold hearth
}

static var _made := {}  ## name -> the first of its kind
static var with_marks := true  ## arrows on the ground at the openings; not in posters


static func clear_cache() -> void:
	for n: Node in _made.values():
		n.free()
	_made.clear()


## A copy of a building. build gets a kit for its body, one for the marks on the ground at its
## openings, and the root that its moving parts hang on.
static func _copy(name: String, build: Callable) -> Node3D:
	if not _made.has(name):
		var root := Node3D.new()
		var body := Kit.new(name.hash())
		var marks := Kit.new(1)
		build.call(body, marks, root)
		body.node(root)
		var on_ground := marks.mesh()
		if on_ground.get_surface_count() > 0 and with_marks:
			Kit.show(on_ground, root).name = "marks"
		_made[name] = root
	return _made[name].duplicate()


## Hangs what a kit has made on a building as a part that moves.
static func _moving(root: Node3D, k: Kit, name: String, pos: Vector3, axis: Vector3, speed: float, mode := "spin") -> MeshInstance3D:
	var part := k.node(root, name, pos)
	part.set_meta("anim", [axis, speed, mode])
	return part


static func _breath(root: Node3D, kind: String, place: Vector3, every: float) -> void:
	var all: Array = root.get_meta("breath", [])
	all.append([kind, place, every])
	root.set_meta("breath", all)


## An opening for a belt in a wall, and the mark on the ground before it.
static func _port(k: Kit, marks: Kit, pos: Vector3, dir: float, inward: bool, stone: Array, wide := 0.36, high := 0.34) -> void:
	k.port(pos, dir, stone, wide, high)
	marks.mark(pos + Kit.round_at(dir, 0.13, 0.03 - pos.y), dir, inward)


## Field stones along the foot of a house, but not where its openings are.
static func _stones(k: Kit, a: Vector2, b: Vector2, stone: Array, count: int, open: Array = []) -> void:
	k.use([stone[0], 0.12, 0.95], 0.95)
	for i in count:
		var t := (i + k.rng.randf_range(0.15, 0.85)) / count * 4.0
		var f := fmod(t, 1.0)
		var p: Vector2 = [Vector2(lerpf(a.x, b.x, f), b.y), Vector2(b.x, lerpf(b.y, a.y, f)),
			Vector2(lerpf(b.x, a.x, f), a.y), Vector2(a.x, lerpf(a.y, b.y, f))][int(t)]
		var free := true
		for q: Vector2 in open:
			free = free and p.distance_to(q) > 0.29
		if free:
			var s := k.rng.randf_range(0.05, 0.1)
			k.rock(Vector3(p.x, s * 0.3, p.y), Vector3(s, s * 0.75, s))


## A heap of lumps in a square: highest in its middle.
static func _heap(k: Kit, pos: Vector3, half: Vector2, high: float, lump: float, count: int) -> void:
	for i in count:
		var p := Vector2(k.rng.randf_range(-1, 1), k.rng.randf_range(-1, 1))
		var s := lump * k.rng.randf_range(0.75, 1.25)
		var y := high * (1.0 - 0.8 * maxf(absf(p.x), absf(p.y))) * (0.4 + 0.6 * i / count)
		k.rock(pos + Vector3(p.x * half.x, y, p.y * half.y), Vector3(s * 1.1, s * 0.75, s * 0.9), Vector3(k.rng.randf_range(-0.5, 0.5), 0, k.rng.randf_range(-0.5, 0.5)))


## A toothed wheel round its own X axis.
static func _cog(k: Kit, r: float, thick: float, teeth: int, stuff: Array, spokes := 6) -> void:
	k.use(stuff)
	var was := k.at
	k.at = was * Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO)
	k.hoop(0.0, r * 0.86, thick * 0.55, 1.0)
	k.turned([[0, -thick * 0.7], [r * 0.24, -thick * 0.7], [r * 0.24, thick * 0.7], [0, thick * 0.7]])
	for i in teeth:
		var a := TAU * i / teeth
		k.box(Vector3(r * 0.2, thick, r * 0.24), Vector3(sin(a), 0, cos(a)) * r, Vector3(0, a, 0), 0.012)
	for i in spokes:
		var a := TAU * i / spokes
		k.beam(Vector3.ZERO, Vector3(sin(a), 0, cos(a)) * r * 0.84, thick * 0.7)
	k.at = was


# --- Town Hall --------------------------------------------------------------------------------

## The heart of the town, which grows with every tier: a timber hall on a cellar of stone that
## takes goods in from all sides; then a second storey, stone and slate, a tower, and at last the
## glowing core of the forge on top of it.
static func town_hall(tier: int) -> Node3D:
	return _copy("hall%d" % clampi(tier, 1, 5), _town_hall.bind(clampi(tier, 1, 5)))


static func _town_hall(k: Kit, marks: Kit, root: Node3D, tier: int) -> void:
	k.at = Transform3D(Basis(), Vector3(0.5, 0, 0.5))
	marks.at = k.at
	const TERRACE := 0.5
	var a := Vector2(-0.94, -0.94)
	k.use(Kit.FIELD).walls(a, -a, 0.0, 0.45, 0.03)
	k.use(Kit.PALE, 0.8).walls(a * 1.012, -a * 1.012, 0.43, TERRACE, 0.0)
	var open := [Vector2(0, 0.95)]
	for dir in [SOUTH, EAST, NORTH, WEST]:
		for s: float in [-0.5, 0.5]:
			var p := Kit.round_at(dir, 0.945, 0) + Kit.round_at(dir + PI / 2.0, s, 0)
			_port(k, marks, p, dir, true, Kit.FIELD)
			open.append(Vector2(p.x, p.z))
	_stones(k, a * 1.01, -a * 1.01, Kit.FIELD, 26, open)
	k.door(Vector3(0, 0, 0.945), SOUTH, 0.28, 0.37, Kit.PALE)
	k.use(Kit.PALE, 0.8).box(Vector3(0.44, 0.05, 0.12), Vector3(0, 0.02, 0.98), Vector3.ZERO, 0.02)

	var tiles: Array = [Kit.SHINGLE, Kit.TILE, Kit.SLATE, Kit.SLATE, Kit.SLATE][tier - 1]
	var h := Vector2(0.6, 0.46)   # half the hall
	var eaves := 1.02
	# The hall itself: timber and plaster, later stone below.
	if tier < 3:
		k.use(Kit.PLASTER).walls(-h, h, TERRACE - 0.02, eaves, 0.0)
		k.use(Kit.DARK_OAK).frame(-h, h, TERRACE, eaves, 0.07)
	else:
		k.use(Kit.FIELD, 1.05).walls(-h * 1.03, h * 1.03, TERRACE - 0.02, eaves, 0.02)
		for s: float in [1.0, -1.0]:
			for t: float in [1.0, -1.0]:
				k.use(Kit.PALE, 0.9).box(Vector3(0.13, 0.54, 0.13), Vector3(s * h.x, 0.76, t * h.y), Vector3.ZERO, 0.03)
	for s: float in [1.0, -1.0]:
		k.window(Vector3(s * 0.43, 0.77, h.y + 0.012), SOUTH, 0.14, 0.2)
		k.window(Vector3(s * 0.36, 0.77, -h.y - 0.012), NORTH, 0.16, 0.2)
		k.window(Vector3(h.x + 0.012, 0.77, s * 0.2), EAST, 0.14, 0.2)
		k.window(Vector3(-h.x - 0.012, 0.77, s * 0.2), WEST, 0.14, 0.2)
	if tier >= 2:  # a storey more, standing out a little over the one below
		var u := h + Vector2(0.05, 0.05)
		k.use(Kit.PLASTER).walls(-u, u, eaves, eaves + 0.42, 0.0)
		k.use(Kit.DARK_OAK).frame(-u, u, eaves + 0.01, eaves + 0.42, 0.065)
		for i in 7:  # the beams it rests on
			var x := lerpf(-u.x + 0.06, u.x - 0.06, i / 6.0)
			for t: float in [1.0, -1.0]:
				k.box(Vector3(0.05, 0.06, 0.1), Vector3(x, eaves - 0.02, t * (h.y + 0.04)), Vector3.ZERO, 0.012)
		for s: float in [1.0, -1.0]:
			k.window(Vector3(s * 0.43, eaves + 0.22, u.y + 0.012), SOUTH, 0.14, 0.18)
			k.window(Vector3(s * 0.3, eaves + 0.22, -u.y - 0.012), NORTH, 0.16, 0.18)
			k.window(Vector3(u.x + 0.012, eaves + 0.22, s * 0.2), EAST, 0.14, 0.18)
			k.window(Vector3(-u.x - 0.012, eaves + 0.22, s * 0.2), WEST, 0.14, 0.18)
		h = u
		eaves += 0.42
	k.gable(-h, h, eaves, 0.56, tiles, Kit.OAK, true, 0.1, 6)
	# The porch before the door, with its own gable.
	var p := Vector2(0.23, 0.68)
	k.use(Kit.PLASTER if tier < 3 else Kit.PALE, 1.0 if tier < 3 else 0.9).walls(Vector2(-p.x, h.y - 0.1), p, TERRACE - 0.02, eaves + 0.06, 0.0)
	k.use(Kit.DARK_OAK).frame(Vector2(-p.x, h.y - 0.1), p, TERRACE if tier < 3 else 1.02, eaves + 0.05, 0.06)
	k.gable(Vector2(-p.x, -0.02), p, eaves + 0.07, 0.36, tiles, Kit.OAK, false, 0.09, 4)
	k.door(Vector3(0, TERRACE, p.y + 0.012), SOUTH, 0.22, 0.36, Kit.PALE)
	if tier >= 2:  # a balcony over the door
		k.use(Kit.OAK)
		for x: float in [-0.19, 0.19]:
			k.beam(Vector3(x, 0.86, p.y), Vector3(x, 1.03, p.y + 0.14), 0.035)
		k.box(Vector3(0.5, 0.035, 0.17), Vector3(0, 1.04, p.y + 0.085), Vector3.ZERO, 0.01)
		for i in 7:
			k.box(Vector3(0.022, 0.13, 0.022), Vector3(lerpf(-0.23, 0.23, i / 6.0), 1.11, p.y + 0.155), Vector3.ZERO, 0.006)
		k.box(Vector3(0.5, 0.025, 0.035), Vector3(0, 1.18, p.y + 0.155), Vector3.ZERO, 0.008)
		k.window(Vector3(0, 1.25, p.y + 0.012), SOUTH, 0.15, 0.22)
	for x: float in [-0.19, 0.19]:
		k.lantern(Vector3(x, 0.9, p.y), Vector3(x * 1.12, 0.8, p.y + 0.11))
	k.chimney(Vector3(-0.4, eaves - 0.1, -0.24), 0.1, 0.72)
	_breath(root, "smoke", Vector3(0.1, eaves + 0.65, 0.26), 0.34)
	if tier >= 4:
		k.chimney(Vector3(0.42, eaves - 0.1, -0.24), 0.09, 0.66)
	# The edge of the terrace: a rail of timber, later a parapet; towers on its corners.
	var turret := 0.0 if tier < 2 else (0.13 if tier == 2 else 0.155)
	if tier < 3:
		k.use(Kit.OAK)
		for dir in [SOUTH, EAST, NORTH, WEST]:
			for i in 5:
				var at := Kit.round_at(dir, 0.88, TERRACE) + Kit.round_at(dir + PI / 2.0, lerpf(-0.88, 0.7, i / 4.5), 0)
				k.box(Vector3(0.05, 0.2, 0.05), at + Vector3(0, 0.1, 0), Vector3.ZERO, 0.012)
			for y: float in [0.1, 0.18]:
				var side := Kit.round_at(dir + PI / 2.0, 0.88, 0)
				var out := Kit.round_at(dir, 0.88, TERRACE + y)
				k.beam(out - side, out + side, 0.028, 0.034)
	else:
		for dir in [SOUTH, EAST, NORTH, WEST]:
			var was := k.at
			k.at = was * Transform3D(Basis(Vector3.UP, dir), Vector3.ZERO)
			k.use(Kit.PALE, 0.9).box(Vector3(1.72, 0.1, 0.09), Vector3(0, TERRACE + 0.05, 0.89), Vector3.ZERO, 0.02)
			for i in 7:
				k.box(Vector3(0.15, 0.11, 0.1), Vector3(lerpf(-0.66, 0.66, i / 6.0), TERRACE + 0.14, 0.89), Vector3.ZERO, 0.025)
			k.at = was
	if tier >= 2:
		for s: float in [1.0, -1.0]:
			for t: float in ([1.0] if tier == 2 else [1.0, -1.0]):
				_turret(k, Vector3(s * 0.84, 0, t * 0.84), turret, TERRACE - 0.12, [0, 0, 1.02, 1.2, 1.28, 1.4][tier], Kit.FIELD, tiles, 0.34 if tier == 2 else 0.42, Kit.LIT)
	# What makes it a home.
	k.barrel(Vector3(-0.76, TERRACE, 0.42), 0.075, 0.19)
	k.barrel(Vector3(-0.77, TERRACE, 0.26), 0.065, 0.17)
	k.crate(Vector3(0.78, TERRACE, -0.5), 0.2, 0.3)
	for i in 5:
		var q := Vector2([-0.34, -0.23, -0.12, -0.285, -0.175][i], [0.055, 0.055, 0.055, 0.15, 0.15][i])
		k.log_of_wood(Vector3(q.x, TERRACE + q.y, -0.52 - (0.05 if tier > 1 else 0.0)), Vector3(q.x, TERRACE + q.y, -0.76), 0.052)
	k.use(Kit.LEAVES)
	for q in [Vector3(-0.95, 0.38, 0.86), Vector3(0.93, 0.2, -0.84), Vector3(0.2, 0.5, -0.92)]:
		k.leaves(q, 0.075, 5)
	if tier < 3:
		for s: float in [1.0, -1.0]:  # boxes of herbs under the front windows
			k.use(Kit.OAK).box(Vector3(0.22, 0.06, 0.07), Vector3(s * 0.43, 0.6, 0.52), Vector3.ZERO, 0.012)
			k.use(Kit.LEAVES).leaves(Vector3(s * 0.43 - 0.05, 0.65, 0.52), 0.035, 3)
			k.leaves(Vector3(s * 0.43 + 0.05, 0.65, 0.52), 0.035, 3)
	else:
		for s: float in [1.0, -1.0]:
			var was := k.at
			k.at = was * Transform3D(Basis(), Vector3(s * 0.43, 0, 0))
			k.banner(SOUTH, h.y + 0.05, eaves - 0.02, 0.19, 0.52, Kit.RED)
			k.at = was
		k.banner(EAST, h.x + 0.05, eaves - 0.02, 0.19, 0.52, Kit.RED)
		k.banner(WEST, h.x + 0.05, eaves - 0.02, 0.19, 0.52, Kit.RED)
	var ridge := eaves + 0.56
	if tier >= 3:  # finials on the ends of the ridge
		for s: float in [1.0, -1.0]:
			k.use(Kit.BRONZE).turned([[0, 0], [0.045, 0], [0.02, 0.06], [0.036, 0.1], [0.01, 0.15], [0, 0.26]], 0, Vector3(s * (h.x + 0.08), ridge, 0))
	if tier < 4:
		_flag(k, Vector3(0, ridge - 0.02, -0.02), 0.52, 0.3)
		return
	# The tower.
	var w := 0.25
	var high := ridge + (0.36 if tier == 4 else 0.44)
	k.use(Kit.FIELD, 1.05).walls(Vector2(-w, -w - 0.06), Vector2(w, w - 0.06), eaves - 0.1, high, 0.0)
	for y: float in [ridge + 0.05, high - 0.02]:
		k.use(Kit.PALE, 0.9).walls(Vector2(-w - 0.025, -w - 0.085), Vector2(w + 0.025, w - 0.035), y, y + 0.055, 0.0)
	for dir in [SOUTH, EAST, NORTH, WEST]:
		k.window(Vector3(0, ridge + 0.21, -0.06) + Kit.round_at(dir, w + 0.004, 0), dir, 0.13, 0.17)
	if tier == 4:
		k.hip(Vector2(-w, -w - 0.06), Vector2(w, w - 0.06), high + 0.09, 0.5, tiles, 0.08, 6)
		_flag(k, Vector3(0, high + 0.56, -0.06), 0.44, 0.27)
		return
	# The core of the forge, in a cage of bronze.
	var c := Vector3(0, high + 0.035, -0.06)
	k.use(Kit.PALE, 0.75).turned([[0.27, 0], [0.27, 0.05], [0.2, 0.08], [0, 0.08]], 6, c)
	for i in 6:
		var d := TAU * i / 6.0
		k.use(Kit.BRONZE).tube([c + Kit.round_at(d, 0.225, 0.05), c + Kit.round_at(d, 0.26, 0.22), c + Kit.round_at(d, 0.215, 0.42), c + Kit.round_at(d, 0.09, 0.54), c + Vector3(0, 0.57, 0)], [0.026, 0.024, 0.022, 0.018, 0.016], 6)
	k.turned([[0, 0.53], [0.06, 0.53], [0.03, 0.6], [0.04, 0.65], [0.012, 0.7], [0, 0.84]], 0, c)
	var was := k.at
	k.at = was * Transform3D(Basis(), c)
	k.hoop(0.24, 0.262, 0.018, 1.0)
	k.at = was
	var core := Kit.new(3)
	core.use([Color(0.9, 0.25, 0.05), 0.0, 0.1, 0.0, 0.6]).crystal(Vector3(0, -0.16, 0), Vector3(0, 0.17, 0), 0.095, true)
	_moving(root, core, "gem", Vector3(0.5, 0, 0.5) + c + Vector3(0, 0.28, 0), Vector3(0, 0.03, 0), 0.3, "bob")
	_breath(root, "embers", Vector3(0.5, 0, 0.5) + c + Vector3(0, 0.3, 0), 0.4)


## A red flag on a pole.
static func _flag(k: Kit, foot: Vector3, high: float, long: float) -> void:
	k.use(Kit.DARK_OAK).rod(foot, foot + Vector3(0, high, 0), 0.016, 0.012, 7)
	k.use(Kit.BRONZE).ball(foot + Vector3(0, high + 0.015, 0), Vector3(0.026, 0.026, 0.026))
	k.use(Kit.RED).cloth(long * 0.62, long, foot + Vector3(0.012, high - long * 0.36, 0), Vector3(0, -0.5, PI / 2.0), Kit.CREAM, 0.07)


# --- Storehouse -------------------------------------------------------------------------------

## A cellar of stone with openings all round and a bin on top, heaped with what is in store.
## goods: one bit per kind, in the order of SimStorehouse.ACCEPTS.
static func storehouse(goods: int) -> Node3D:
	return _copy("storehouse%d" % goods, _storehouse.bind(goods))


static func _storehouse(k: Kit, marks: Kit, root: Node3D, goods: int) -> void:
	var a := Vector2(-0.46, -0.46)
	k.use(Kit.FIELD).walls(a, -a, 0.0, 0.42, 0.02)
	k.walls(a * 1.03, -a * 1.03, 0.39, 0.46, 0.0)
	_port(k, marks, Vector3(0.462, 0, 0), EAST, false, Kit.FIELD)
	for dir in [WEST, SOUTH, NORTH]:
		_port(k, marks, Kit.round_at(dir, 0.462, 0), dir, true, Kit.FIELD)
	_stones(k, a * 1.05, -a * 1.05, Kit.FIELD, 12, [Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5)])
	k.use(Kit.PALE_OAK).deck(0.47, 0.44, 7, true, 0.04)
	for s: float in [1.0, -1.0]:
		k.use(Kit.OAK)
		for y in [0.535, 0.625]:
			k.box(Vector3(0.9, 0.08, 0.035), Vector3(0, y, s * 0.43), Vector3(0, 0, k.rng.randf_range(-0.02, 0.02)), 0.012)
			k.box(Vector3(0.035, 0.08, 0.9), Vector3(s * 0.43, y, 0), Vector3(k.rng.randf_range(-0.02, 0.02), 0, 0), 0.012)
		for t: float in [1.0, -1.0]:
			k.use(Kit.DARK_OAK).box(Vector3(0.085, 0.32, 0.085), Vector3(s * 0.43, 0.6, t * 0.43), Vector3.ZERO, 0.018)
			k.use(Kit.IRON).box(Vector3(0.1, 0.035, 0.1), Vector3(s * 0.43, 0.705, t * 0.43), Vector3.ZERO, 0.012)
	# The hoist: a post in a corner, its arm over the bin and a crate on the rope.
	k.use(Kit.DARK_OAK).beam(Vector3(-0.43, 0.6, -0.43), Vector3(-0.43, 1.3, -0.43), 0.07)
	k.beam(Vector3(-0.56, 1.2, -0.46), Vector3(0.14, 1.29, -0.3), 0.055)
	k.beam(Vector3(-0.42, 0.98, -0.43), Vector3(-0.16, 1.23, -0.37), 0.04)
	k.lantern(Vector3(-0.43, 1.06, -0.4), Vector3(-0.43, 0.97, -0.29))
	k.use(Kit.IRON).ball(Vector3(0.11, 1.27, -0.305), Vector3(0.035, 0.045, 0.035))
	k.use(Kit.ROPE).rod(Vector3(0.11, 1.25, -0.305), Vector3(0.11, 1.0, -0.305), 0.01, -1.0, 5)
	for side: float in [-0.07, 0.07]:
		k.rod(Vector3(0.11, 1.05, -0.305), Vector3(0.11 + side, 0.96, -0.305 + side), 0.007, -1.0, 5)
	k.crate(Vector3(0.11, 0.8, -0.305), 0.16, 0.4)
	var kinds: Array[int] = []
	for i in SimStorehouse.ACCEPTS.size():
		if goods & (1 << i):
			kinds.append(i)
	var w := 0.8 / maxi(kinds.size(), 1)
	for i in kinds.size():
		_goods(k, kinds[i], Vector3(-0.4 + w * (i + 0.5), 0.49, 0), w)


## A full bay of the bin, w wide and as deep as the bin.
static func _goods(k: Kit, kind: int, pos: Vector3, w: float) -> void:
	match kind:
		0:  # wood
			var r := 0.062
			var row := maxi(int(w / (r * 2.0)), 1)
			for lay in 3:
				for i in maxi(row - lay, 1):
					var x := (i - (maxi(row - lay, 1) - 1) * 0.5) * r * 2.02
					var end := k.rng.randf_range(0.3, 0.38)
					k.log_of_wood(pos + Vector3(x, r + lay * r * 1.75, -end), pos + Vector3(x + k.rng.randf_range(-0.01, 0.01), r + lay * r * 1.75, k.rng.randf_range(0.3, 0.38)), r)
		1:  # stone
			k.use(Kit.LUMP)
			_heap(k, pos + Vector3(0, 0.06, 0), Vector2(w * 0.38, 0.32), 0.17, 0.115, int(10 + w * 20))
		2:  # minerals
			k.use(Kit.MINERAL)
			for i in 3:
				k.cluster(pos + Vector3(k.rng.randf_range(-0.2, 0.2) * w, 0, -0.27 + i * 0.27), 0.17, 6)
		3:  # iron ore
			k.use(Kit.RUST)
			_heap(k, pos + Vector3(0, 0.06, 0), Vector2(w * 0.38, 0.32), 0.17, 0.1, int(12 + w * 24))
		4:  # aether
			k.use(Kit.AETHER)
			for i in 3:
				k.cluster(pos + Vector3(k.rng.randf_range(-0.2, 0.2) * w, 0, -0.27 + i * 0.27), 0.17, 6)
		5:  # aether powder, in jars
			for i in 5:
				for c in maxi(int(w / 0.16), 1):
					var p := pos + Vector3((c - (maxi(int(w / 0.16), 1) - 1) * 0.5) * 0.155, 0, -0.32 + i * 0.16)
					k.use(Kit.POWDER).turned([[0, 0], [0.055, 0], [0.065, 0.07], [0.055, 0.14], [0.028, 0.165], [0, 0.165]], 0, p)
					k.use(Kit.PALE_OAK).rod(p + Vector3(0, 0.155, 0), p + Vector3(0, 0.2, 0), 0.03, 0.034, 7)
		6, 7:  # iron bars and steel, in crossed layers
			for lay in 3:
				for i in 4:
					var at := pos + Vector3(0, 0.03 + lay * 0.055, -0.27 + i * 0.18)
					k.use(Kit.IRON if kind == 6 else Kit.STEEL, k.rng.randf_range(0.9, 1.15)).box(Vector3(w * 0.8, 0.05, 0.1 if lay % 2 == 0 else 0.13), at, Vector3(0, k.rng.randf_range(-0.05, 0.05), 0), 0.014)


# --- Miner and Harvester ------------------------------------------------------------------------

## A shaft with a derrick over it: the bit turns and pounds under a little roof.
## ore: what it digs out, as SimBuilding.Item.
static func miner(ore := SimBuilding.Item.STONE) -> Node3D:
	return _copy("miner%d" % ore, _miner.bind(ore))


static func _miner(k: Kit, marks: Kit, root: Node3D, ore: int) -> void:
	k.use(Kit.FIELD).turned([[0, 0.02], [0.27, 0.02], [0.29, 0.17], [0.42, 0.17], [0.46, 0.08], [0.47, 0.0]], 0, Vector3.ZERO, Vector3.ZERO, 0.03)
	k.use(Kit.HOLE).turned([[0.28, 0.03], [0.28, 0.035], [0, 0.035]])
	k.use([Kit.FIELD[0], 0.1, 0.95])
	for i in 11:
		var a := TAU * (i + 0.3) / 11.0
		var s := k.rng.randf_range(0.085, 0.115)
		if absf(wrapf(a - EAST, -PI, PI)) > 0.45:
			k.rock(Kit.round_at(a, 0.37, 0.16), Vector3(s, s * 0.7, s))
	# Two trestles with a ridge between them, that the bit hangs from.
	for z: float in [-0.38, 0.38]:
		k.use(Kit.OAK)
		for s: float in [1.0, -1.0]:
			k.beam(Vector3(s * 0.42, 0.02, z * 1.08), Vector3(s * 0.05, 1.16, z), 0.07)
			k.use(Kit.IRON).box(Vector3(0.1, 0.05, 0.1), Vector3(s * 0.285, 0.44, z * 1.05), Vector3(0, 0, s * 0.31), 0.012)
			k.use(Kit.OAK)
		k.beam(Vector3(-0.33, 0.44, z * 1.05), Vector3(0.33, 0.44, z * 1.05), 0.05)
		k.beam(Vector3(-0.2, 0.82, z * 1.02), Vector3(0.2, 0.82, z * 1.02), 0.045)
		k.use(Kit.DARK_OAK).beam(Vector3(-0.28, 0.46, z * 1.04), Vector3(0.18, 0.8, z * 1.02), 0.034)
	k.use(Kit.DARK_OAK).beam(Vector3(0, 1.17, -0.5), Vector3(0, 1.17, 0.5), 0.09)
	k.gable(Vector2(-0.12, -0.43), Vector2(0.12, 0.43), 1.18, 0.15, Kit.SHINGLE, Kit.OAK, false, 0.06, 3)
	k.lantern(Vector3(0.1, 1.0, 0.42), Vector3(0.2, 0.88, 0.5))
	# The chute out of the shaft, and what lies in it.
	k.use(Kit.PALE_OAK).beam(Vector3(0.14, 0.3, 0), Vector3(0.52, 0.13, 0), 0.26, 0.03)
	k.use(Kit.OAK)
	for s: float in [1.0, -1.0]:
		k.beam(Vector3(0.14, 0.35, s * 0.13), Vector3(0.52, 0.18, s * 0.13), 0.035, 0.1)
	marks.mark(Vector3(0.6, 0.03, 0), EAST, false)
	_ore(k, ore, Vector3(0.36, 0.23, 0), 0.055, 5, Vector2(0.09, 0.07))
	_ore(k, ore, Vector3(-0.36, 0.2, 0.3), 0.085, 6, Vector2(0.09, 0.09))

	var bit := Kit.new(4)  # a shaft with a screw round it
	bit.use(Kit.IRON).rod(Vector3(0, -0.2, 0), Vector3(0, 0.62, 0), 0.04)
	bit.rod(Vector3(0, -0.2, 0), Vector3(0, -0.42, 0), 0.1, 0.0)
	var screw := []
	for i in 29:
		screw.append(Kit.round_at(i * 0.62, 0.105, -0.22 + i * 0.017))
	bit.use(Kit.STEEL).tube(screw, 0.032, 5, 0.6)
	bit.use(Kit.BRONZE).turned([[0, 0.4], [0.1, 0.4], [0.1, 0.48], [0, 0.48]])
	var bob := Node3D.new()
	bob.name = "bob"
	bob.position = Vector3(0, 0.42, 0)
	bob.set_meta("anim", [Vector3(0, 0.13, 0), 0.9, "bob"])
	root.add_child(bob)
	_moving(bob, bit, "bit", Vector3.ZERO, Vector3.UP, 5.0)
	var wheel := Kit.new(5)
	_cog(wheel, 0.17, 0.05, 10, Kit.OAK, 4)
	_moving(root, wheel, "wheel", Vector3(0, 0.62, -0.48), Vector3.RIGHT, 2.4).rotation.y = PI / 2.0
	_breath(root, "grit", Vector3(0, 0.1, 0), 0.3)


## Lumps of what was dug up.
static func _ore(k: Kit, item: int, pos: Vector3, size: float, count: int, spread: Vector2) -> void:
	match item:
		SimBuilding.Item.MINERAL, SimBuilding.Item.AETHER:
			k.use(Kit.MINERAL if item == SimBuilding.Item.MINERAL else Kit.AETHER)
			for i in count:
				var p := pos + Vector3(k.rng.randf_range(-1, 1) * spread.x, -size * 0.6, k.rng.randf_range(-1, 1) * spread.y)
				k.crystal(p, p + Vector3(k.rng.randf_range(-0.5, 0.5), 1, k.rng.randf_range(-0.5, 0.5)).normalized() * size * 2.6, size * 0.55)
		_:
			k.use(Kit.RUST if item == SimBuilding.Item.IRON else Kit.LUMP)
			for i in count:
				var s := size * k.rng.randf_range(0.8, 1.2)
				k.rock(pos + Vector3(k.rng.randf_range(-1, 1) * spread.x, k.rng.randf_range(-0.2, 0.3) * size, k.rng.randf_range(-1, 1) * spread.y), Vector3(s, s * 0.85, s))


## A lumber camp: logs under a lean-to and an axe that a wheel lifts and drops.
static func harvester() -> Node3D:
	return _copy("harvester", _harvester)


static func _harvester(k: Kit, marks: Kit, root: Node3D) -> void:
	k.use(Kit.PALE_OAK, 0.85).deck(0.02, 0.46, 7, true, 0.05)
	_stones(k, Vector2(-0.47, -0.47), Vector2(0.47, 0.47), Kit.FIELD, 9, [Vector2(0.47, 0)])
	# The lean-to along the back.
	k.use(Kit.OAK)
	for z: float in [-0.4, 0.4]:
		k.beam(Vector3(-0.41, 0, z), Vector3(-0.41, 0.92, z), 0.065)
		k.beam(Vector3(-0.02, 0, z), Vector3(-0.02, 0.66, z), 0.06)
		k.beam(Vector3(-0.47, 0.945, z), Vector3(0.09, 0.6, z), 0.05)
		k.beam(Vector3(-0.39, 0.45, z), Vector3(-0.03, 0.62, z), 0.035)
	k.beam(Vector3(-0.41, 0.92, -0.48), Vector3(-0.41, 0.92, 0.48), 0.06)
	k.beam(Vector3(-0.02, 0.67, -0.48), Vector3(-0.02, 0.67, 0.48), 0.055)
	k.use(Kit.SHINGLE).slope_roof(Vector3(-0.5, 1.0, -0.5), Vector3(-0.5, 1.0, 0.5), Vector3(0.12, 0.62, -0.5), Vector3(0.12, 0.62, 0.5), 5)
	k.use(Kit.OAK)
	for z: float in [-0.35, 0.0, 0.35]:
		k.box(Vector3(0.03, 0.8, 0.26), Vector3(-0.45, 0.45, z), Vector3.ZERO, 0.01)
	for i in 6:
		var p := Vector2([-0.33, -0.2, -0.07, -0.265, -0.135, -0.2][i], [0.11, 0.11, 0.11, 0.225, 0.225, 0.34][i])
		k.log_of_wood(Vector3(p.x, p.y, -0.36 - k.rng.randf_range(0, 0.06)), Vector3(p.x, p.y, 0.36 + k.rng.randf_range(0, 0.06)), 0.064)
	k.lantern(Vector3(-0.02, 0.56, 0.44), Vector3(0.1, 0.46, 0.46))
	# The stump, and a log that waits for the axe.
	k.use(Kit.BARK).turned([[0.17, 0.04], [0.135, 0.12], [0.125, 0.24], [0, 0.24]], 0, Vector3(0.24, 0, 0.14))
	k.use(Kit.WOOD_END).turned([[0.112, 0.236], [0.112, 0.246], [0, 0.246]], 0, Vector3(0.24, 0, 0.14))
	k.log_of_wood(Vector3(0.24, 0.24, 0.14), Vector3(0.245, 0.37, 0.14), 0.05)
	k.use(Kit.PALE_OAK)
	for i in 7:
		k.box(Vector3(0.07, 0.02, 0.03), Vector3(k.rng.randf_range(0.08, 0.44), 0.055, k.rng.randf_range(-0.05, 0.42)), Vector3(k.rng.randf(), k.rng.randf() * TAU, 0), 0.008)
	marks.mark(Vector3(0.6, 0.03, 0), EAST, false)
	# The frame that the axe hangs in.
	k.use(Kit.DARK_OAK)
	for x: float in [0.13, 0.35]:
		k.beam(Vector3(x, 0, -0.42), Vector3(x, 0.62, -0.24), 0.05)
		k.beam(Vector3(x, 0, -0.06), Vector3(x, 0.62, -0.24), 0.05)
	k.use(Kit.IRON).rod(Vector3(0.02, 0.6, -0.24), Vector3(0.45, 0.6, -0.24), 0.024)

	var axe := Kit.new(6)
	axe.use(Kit.PALE_OAK).beam(Vector3(0, 0, -0.24), Vector3(0, 0, 0.42), 0.045, 0.055)
	axe.use(Kit.ROPE).rod(Vector3(0, 0, 0.3), Vector3(0, 0, 0.36), 0.036, -1.0, 7)
	axe.use(Kit.STEEL).box(Vector3(0.035, 0.24, 0.12), Vector3(0, -0.09, 0.38), Vector3.ZERO, 0.014)
	axe.box(Vector3(0.018, 0.05, 0.18), Vector3(0, -0.21, 0.38), Vector3.ZERO, 0.007)
	axe.use([Kit.FIELD[0], 0.1, 0.95]).rock(Vector3(0, -0.02, -0.27), Vector3(0.1, 0.1, 0.1))
	var arm := _moving(root, axe, "axe", Vector3(0.24, 0.6, -0.24), Vector3(0.75, 0, 0), 0.7, "strike")
	arm.rotation.x = 0.1
	arm.set_meta("blow", ["splinters", Vector3(0.24, 0.36, 0.14)])
	var cog := Kit.new(7)
	_cog(cog, 0.15, 0.045, 10, Kit.OAK, 4)
	_moving(root, cog, "wheel", Vector3(0.45, 0.6, -0.24), Vector3.RIGHT, 2.2)


# --- Ammo Factory -------------------------------------------------------------------------------

## A forge: a stone house with its hearth toward the yard, where a hammer beats on the anvil.
static func factory(recipe := "") -> Node3D:
	return _copy("factory:" + recipe, _factory.bind(recipe))


static func _factory(k: Kit, marks: Kit, root: Node3D, recipe: String) -> void:
	var fire: Array = FORGE_FIRE.get(recipe, FORGE_FIRE.arrows)
	var lit := [fire[0], 0.0, 1.0, 0.0, fire[4] * 0.45 if fire.size() > 4 else 0.0]
	var a := Vector2(-0.46, -0.45)
	var b := Vector2(0.44, 0.45)
	k.use(Kit.FIELD).walls(a, b, 0.0, 0.6, 0.03)
	k.use(Kit.DARK_OAK).frame(a * 0.97, Vector2(0.43, 0.44), 0.46, 0.6, 0.06)
	k.gable(a, b, 0.62, 0.46, Kit.SHINGLE, Kit.OAK)
	_port(k, marks, Vector3(-0.462, 0, 0), WEST, true, Kit.FIELD)
	k.window(Vector3(-0.08, 0.36, 0.445), SOUTH, 0.19, 0.2, lit)
	k.window(Vector3(-0.08, 0.36, -0.445), NORTH, 0.19, 0.2, lit)
	k.chimney(Vector3(0.18, 0.62, -0.25), 0.115, 0.82)
	_breath(root, "smoke", Vector3(0.18, 1.47, -0.25), 0.3)
	# The hearth in the front wall.
	var was := k.at
	k.at = Transform3D(Basis(Vector3.UP, EAST), Vector3(0.44, 0.1, 0.12))
	k.use(Kit.CLAY).box(Vector3(0.46, 0.5, 0.14), Vector3(0, 0.2, 0.02), Vector3.ZERO, 0.03)
	k.use(Kit.CLAY, 1.2).gate(0.0, 0.095, 0.3, 0.32, 0.038)
	k.use(fire).ball(Vector3(0, 0.09, 0.075), Vector3(0.125, 0.12, 0.04))
	k.use(Kit.CLAY, 0.9).box(Vector3(0.42, 0.05, 0.16), Vector3(0, -0.02, 0.14), Vector3.ZERO, 0.02)
	k.at = was
	# The yard: flagstones, a low wall round it and the way out.
	k.use(Kit.SAND, 0.9).walls(Vector2(0.4, -0.46), Vector2(1.46, 0.46), 0.0, 0.07, 0.0)
	k.use(Kit.FIELD)
	for s: float in [1.0, -1.0]:
		k.box(Vector3(1.0, 0.26, 0.09), Vector3(0.95, 0.13, s * 0.43), Vector3.ZERO, 0.03)
		k.box(Vector3(0.12, 0.5, 0.28), Vector3(1.41, 0.25, s * 0.325), Vector3.ZERO, 0.03)
	k.box(Vector3(0.13, 0.12, 0.5), Vector3(1.41, 0.47, 0), Vector3.ZERO, 0.03)
	k.use(Kit.FIELD, 1.25).box(Vector3(0.18, 0.05, 0.98), Vector3(1.41, 0.545, 0), Vector3.ZERO, 0.018)
	for s: float in [1.0, -1.0]:
		k.box(Vector3(0.98, 0.04, 0.13), Vector3(0.92, 0.275, s * 0.43), Vector3.ZERO, 0.015)
	_port(k, marks, Vector3(1.472, 0, 0), EAST, false, Kit.FIELD)
	_stones(k, Vector2(-0.48, -0.48), Vector2(1.48, 0.48), Kit.FIELD, 16, [Vector2(-0.48, 0), Vector2(1.48, 0)])
	# The anvil on its block, with what is being made.
	k.use(Kit.BARK).turned([[0.15, 0.05], [0.13, 0.24], [0, 0.24]], 0, Vector3(0.95, 0, 0.02))
	k.use(Kit.IRON).box(Vector3(0.12, 0.08, 0.1), Vector3(0.95, 0.27, 0.02), Vector3.ZERO, 0.02)
	k.box(Vector3(0.26, 0.07, 0.13), Vector3(0.95, 0.335, 0.02), Vector3.ZERO, 0.02)
	k.rod(Vector3(1.07, 0.34, 0.02), Vector3(1.19, 0.35, 0.02), 0.045, 0.012)
	k.use(fire).box(Vector3(0.15, 0.03, 0.06), Vector3(0.93, 0.385, 0.02), Vector3.ZERO, 0.012)
	# The hammer's frame.
	k.use(Kit.DARK_OAK)
	for x: float in [0.82, 1.08]:
		k.beam(Vector3(x, 0.05, -0.32), Vector3(x, 0.72, -0.32), 0.065)
		k.beam(Vector3(x, 0.06, -0.12), Vector3(x, 0.5, -0.31), 0.045)
	k.beam(Vector3(0.76, 0.72, -0.32), Vector3(1.14, 0.72, -0.32), 0.07)
	k.use(Kit.IRON).rod(Vector3(0.76, 0.56, -0.32), Vector3(1.2, 0.56, -0.32), 0.022)
	# Around it: a tub to cool things in, and what is ready to go.
	k.barrel(Vector3(0.62, 0.07, 0.31), 0.085, 0.2)
	k.use(Kit.WATER).turned([[0.066, 0.262], [0.066, 0.268], [0, 0.268]], 0, Vector3(0.62, 0, 0.31))
	k.lantern(Vector3(1.4, 0.56, 0.36), Vector3(1.3, 0.72, 0.36))
	match recipe:
		"arrows":
			k.crate(Vector3(1.2, 0.07, 0.29), 0.19, 0.2)
			for i in 9:
				k.use(Kit.PALE_OAK).rod(Vector3(1.2, 0.2, 0.29), Vector3(1.2 + k.rng.randf_range(-0.08, 0.08), 0.46, 0.29 + k.rng.randf_range(-0.08, 0.08)), 0.009, -1.0, 5)
			k.use(Kit.CREAM)
			for i in 6:
				k.box(Vector3(0.012, 0.08, 0.035), Vector3(1.2 + k.rng.randf_range(-0.07, 0.07), 0.43, 0.29 + k.rng.randf_range(-0.07, 0.07)), Vector3(0, k.rng.randf() * PI, 0), 0.004)
		"boulders":
			for p in [Vector3(1.13, 0.16, 0.3), Vector3(1.3, 0.15, 0.27), Vector3(1.21, 0.15, 0.17), Vector3(1.21, 0.28, 0.25)]:
				var s := k.rng.randf_range(0.09, 0.105)
				k.use(Kit.LUMP).rock(p, Vector3(s, s, s))
		_:
			k.crate(Vector3(1.2, 0.07, 0.29), 0.2, 0.2)

	var hammer := Kit.new(8)
	hammer.use(Kit.PALE_OAK).beam(Vector3(0, 0, -0.1), Vector3(0, 0, 0.4), 0.055, 0.065)
	hammer.use(Kit.IRON).box(Vector3(0.12, 0.2, 0.13), Vector3(0, -0.04, 0.34), Vector3.ZERO, 0.025)
	hammer.box(Vector3(0.075, 0.075, 0.08), Vector3(0, 0, -0.11), Vector3.ZERO, 0.02)
	var arm := _moving(root, hammer, "hammer", Vector3(0.95, 0.56, -0.32), Vector3(0.6, 0, 0), 1.1, "strike")
	arm.rotation.x = 0.04
	if recipe != "":
		arm.set_meta("blow", ["cold sparks" if recipe == "boulders" else "sparks", Vector3(0.95, 0.41, 0.02)])
	var cog := Kit.new(9)
	_cog(cog, 0.17, 0.05, 11, Kit.OAK, 5)
	_moving(root, cog, "wheel", Vector3(1.2, 0.56, -0.32), Vector3.RIGHT, 2.6)


# --- The workshops of magic ----------------------------------------------------------------------

## A ring with runes on it, round its own Y axis.
static func _rune_ring(k: Kit, r: float, count: int, metal: Array, rune: Array) -> void:
	k.use(metal).hoop(0.0, r, 0.022, 1.0)
	k.hoop(0.0, r * 0.9, 0.009, 1.0)
	k.use(rune)
	for i in count:
		var a := TAU * i / count
		k.box(Vector3(0.05, 0.05, 0.03), Kit.round_at(a, r, 0), Vector3(0, a, PI / 4.0), 0.008)


## Arcane Ammo Factory: a hall under violet roofs, and a dais where a crystal hangs in rings.
static func armory() -> Node3D:
	return _copy("armory", _armory)


static func _armory(k: Kit, marks: Kit, root: Node3D) -> void:
	const RUNE := [Color(0.36, 0.5, 0.95), 0.0, 1.0, 0.0, 0.8]
	const STONE := [Color(0.42, 0.4, 0.45), 0.05, 0.85, 0.0, 0.0, 0.65]
	const LIGHT := [Color(0.42, 0.45, 0.95), 0.0, 1.0, 0.0, 0.5]
	k.use(STONE, 0.9).walls(Vector2(-0.47, -0.47), Vector2(1.47, 1.47), 0.0, 0.1, 0.0)
	_stones(k, Vector2(-0.48, -0.48), Vector2(1.48, 1.48), STONE, 20, [Vector2(-0.48, 0), Vector2(-0.48, 1), Vector2(1.48, 0)])
	# The hall along the back.
	var a := Vector2(-0.46, -0.45)
	var b := Vector2(0.36, 1.45)
	k.use(STONE).walls(a, b, 0.08, 0.92, 0.03)
	k.use(STONE, 1.35).walls(a - Vector2(0.015, 0.015), b + Vector2(0.015, 0.015), 0.5, 0.55, 0.0)
	k.gable(a, b, 0.92, 0.6, Kit.VIOLET, Kit.DARK_OAK, false, 0.08, 6)
	for z in [0.0, 1.0]:
		_port(k, marks, Vector3(-0.462, 0, z), WEST, true, STONE)
		k.window(Vector3(-0.445, 0.72, z), WEST, 0.12, 0.2, LIGHT)
	for z in [0.62, 1.0, 1.32]:
		k.window(Vector3(0.35, 0.72, z), EAST, 0.1, 0.2, LIGHT)
	for x in [-0.22, 0.12]:
		k.window(Vector3(x, 0.72, 1.435), SOUTH, 0.12, 0.22, LIGHT)
		k.window(Vector3(x, 0.72, -0.435), NORTH, 0.12, 0.22, LIGHT)
	for z: float in [-0.53, 1.53]:
		k.use(Kit.BRONZE).turned([[0, 0], [0.045, 0], [0.02, 0.05], [0.035, 0.1], [0.012, 0.15], [0, 0.26]], 0, Vector3(-0.05, 1.53, z))
	# The room where the ammo leaves, with a turret on its corner.
	k.use(STONE).walls(Vector2(0.3, -0.45), Vector2(1.46, 0.36), 0.08, 0.5, 0.02)
	k.hip(Vector2(0.3, -0.45), Vector2(1.46, 0.36), 0.52, 0.34, Kit.VIOLET, 0.05, 4)
	_port(k, marks, Vector3(1.462, 0, 0), EAST, false, STONE)
	k.window(Vector3(0.8, 0.32, -0.44), NORTH, 0.2, 0.16, LIGHT)
	k.window(Vector3(0.8, 0.32, 0.35), SOUTH, 0.2, 0.16, LIGHT)
	_turret(k, Vector3(0.42, 0, -0.36), 0.17, 0.08, 1.42, STONE, Kit.VIOLET, 0.5, LIGHT)
	# The dais.
	var c := Vector3(0.94, 0, 0.92)
	k.use(Kit.DUSK).turned([[0.5, 0.06], [0.49, 0.18], [0.42, 0.19], [0.41, 0.28], [0, 0.28]], 0, c)
	k.use(Kit.DUSK, 1.4).turned([[0.5, 0.165], [0.505, 0.2], [0.4, 0.2]], 0, c, Vector3.ZERO, 0.01)
	k.use(Kit.BRONZE)
	var was := k.at
	k.at = Transform3D(Basis(), c)
	k.hoop(0.285, 0.33, 0.012, 1.0)
	k.use(RUNE)
	for i in 8:
		k.box(Vector3(0.045, 0.015, 0.045), Kit.round_at(TAU * i / 8.0, 0.33, 0.29), Vector3(0, TAU * i / 8.0 + PI / 4.0, 0), 0.004)
	for i in 4:  # four horns that hold the crystal in the air
		var d := PI / 4.0 + i * PI / 2.0
		k.use(Kit.DUSK, 1.1).tube([Kit.round_at(d, 0.44, 0.15), Kit.round_at(d, 0.52, 0.42), Kit.round_at(d, 0.47, 0.68), Kit.round_at(d, 0.33, 0.86)], [0.07, 0.06, 0.042, 0.018], 7)
		k.use(RUNE).ball(Kit.round_at(d, 0.31, 0.88), Vector3(0.028, 0.028, 0.028), Vector3.ZERO, 8)
	k.at = was
	k.lantern(Vector3(1.42, 0.42, 0.36), Vector3(1.42, 0.36, 0.48))

	var gem := Kit.new(3)
	gem.use(Kit.MINERAL).crystal(Vector3(0, -0.24, 0), Vector3(0, 0.26, 0), 0.105, true)
	_moving(root, gem, "gem", c + Vector3(0, 0.66, 0), Vector3(0, 0.07, 0), 0.25, "bob")
	var outer := Kit.new(4)
	_rune_ring(outer, 0.3, 10, Kit.BRONZE, RUNE)
	_moving(root, outer, "ring", c + Vector3(0, 0.7, 0), Vector3.UP, 0.7).rotation = Vector3(0.32, 0, 0.12)
	var inner := Kit.new(5)
	_rune_ring(inner, 0.205, 6, Kit.BRONZE, RUNE)
	_moving(root, inner, "ring2", c + Vector3(0, 0.7, 0), Vector3.UP, -1.1).rotation = Vector3(-0.5, 0, 0.4)
	_breath(root, "motes", c + Vector3(0, 0.7, 0), 0.25)


## A round corner tower under a pointed roof.
static func _turret(k: Kit, pos: Vector3, r: float, y0: float, y1: float, stone: Array, tiles: Array, high: float, pane: Array) -> void:
	k.use(stone).turned([[r * 1.12, y0], [r, y0 + 0.1], [r * 0.95, y1 - 0.14], [r * 1.16, y1 - 0.07], [r * 1.16, y1], [0, y1]], 0, pos)
	k.use(tiles).cone_roof(y1 - 0.02, r * 1.3, high, maxi(int(high / 0.075), 4), pos, 0.05, 0.085)
	k.use(Kit.BRONZE).turned([[0, 0], [0.03, 0], [0.014, 0.05], [0.026, 0.08], [0.008, 0.12], [0, 0.2]], 0, pos + Vector3(0, y1 + high - 0.05, 0))
	for i in 4:
		var d := PI / 4.0 + i * PI / 2.0
		k.window(pos + Kit.round_at(d, r * 0.97, y1 - 0.27), d, 0.05, 0.13, pane)


## Item Forger: a forge hall, and before it a round hearth where an item takes shape over the fire.
static func workshop() -> Node3D:
	return _copy("workshop", _workshop)


static func _workshop(k: Kit, marks: Kit, root: Node3D) -> void:
	k.use(Kit.CLAY, 0.95).walls(Vector2(-0.47, -0.47), Vector2(1.47, 1.47), 0.0, 0.1, 0.0)
	_stones(k, Vector2(-0.48, -0.48), Vector2(1.48, 1.48), Kit.FLINT, 22, [Vector2(-0.48, 0), Vector2(-0.48, 1), Vector2(0, -0.48)])
	var a := Vector2(-0.46, -0.44)
	var b := Vector2(0.38, 1.44)
	k.use(Kit.FLINT).walls(a, b, 0.08, 0.72, 0.03)
	k.use(Kit.DARK_OAK).frame(a * 0.98, b * 0.99, 0.52, 0.72, 0.065)
	k.gable(a, b, 0.74, 0.52, Kit.TILE, Kit.OAK, false, 0.08, 5)
	k.gable(Vector2(-0.15, 0.2), Vector2(0.07, 0.8), 1.24, 0.13, Kit.TILE, Kit.DARK_OAK, false, 0.05, 2)  # the vent on its ridge
	for z in [0.0, 1.0]:
		_port(k, marks, Vector3(-0.462, 0, z), WEST, true, Kit.FLINT)
	k.window(Vector3(-0.04, 0.4, 1.435), SOUTH, 0.26, 0.2)
	k.chimney(Vector3(0.2, 0.6, 1.16), 0.13, 1.05)
	k.chimney(Vector3(0.2, 0.6, -0.16), 0.105, 0.86)
	_breath(root, "smoke", Vector3(0.2, 1.68, 1.16), 0.28)
	# The water comes in through the north wall.
	k.use(Kit.COPPER).rod(Vector3(0, 0.24, -0.4), Vector3(0, 0.24, -0.52), 0.095)
	k.rod(Vector3(0, 0.24, -0.43), Vector3(0, 0.24, -0.47), 0.135)
	k.use(Kit.IRON).rod(Vector3(0, 0.3, -0.44), Vector3(0, 0.42, -0.44), 0.014, -1.0, 6)
	marks.mark(Vector3(0, 0.03, -0.6), NORTH, true)
	k.use(Kit.COPPER).tube([Vector3(0.36, 0.24, -0.25), Vector3(0.52, 0.24, -0.25), Vector3(0.6, 0.3, -0.25), Vector3(0.7, 0.37, -0.25)], 0.04, 8)
	k.rod(Vector3(0.4, 0.24, -0.25), Vector3(0.43, 0.24, -0.25), 0.065)
	k.use(Kit.FLINT).box(Vector3(0.52, 0.24, 0.32), Vector3(0.98, 0.2, -0.26), Vector3.ZERO, 0.035)
	k.use(Kit.WATER).box(Vector3(0.42, 0.02, 0.22), Vector3(0.98, 0.32, -0.26), Vector3.ZERO, 0.008)
	k.use(Kit.IRON).box(Vector3(0.54, 0.03, 0.34), Vector3(0.98, 0.17, -0.26), Vector3.ZERO, 0.01)
	# The hearth: a ring of stone, embers in it, and an anvil of dark iron in the middle.
	var c := Vector3(0.94, 0, 0.72)
	k.use(Kit.FLINT).turned([[0.5, 0.06], [0.49, 0.26], [0.45, 0.31], [0.38, 0.31], [0.35, 0.2], [0, 0.2]], 0, c)
	k.use(Kit.EMBERS).turned([[0.37, 0.21, 0.5], [0.37, 0.222, 0.5], [0.2, 0.223], [0, 0.223]], 0, c)
	k.use(Kit.COAL)
	for i in 46:
		var p := Kit.round_at(k.rng.randf() * TAU, sqrt(k.rng.randf_range(0.2, 1.0)) * 0.34, 0.225)
		var s := k.rng.randf_range(0.04, 0.075)
		k.rock(c + p, Vector3(s, s * 0.6, s))
	k.use(Kit.IRON).turned([[0.16, 0.2], [0.11, 0.3], [0.09, 0.4], [0.17, 0.48], [0.17, 0.53], [0, 0.53]], 6, c)
	var was := k.at
	k.at = Transform3D(Basis(), c)
	k.use(Kit.BRONZE).hoop(0.53, 0.135, 0.01, 1.0)
	for i in 6:  # tongs and hammers hang round it
		var d := TAU * (i + 0.5) / 6.0
		k.use(Kit.IRON).box(Vector3(0.12, 0.05, 0.07), Kit.round_at(d, 0.42, 0.325), Vector3(0, d, 0), 0.014)
	k.at = was
	# What a smith needs.
	k.use(Kit.DARK_OAK).beam(Vector3(0.5, 0.1, 1.38), Vector3(0.5, 0.62, 1.38), 0.05)
	k.beam(Vector3(1.1, 0.1, 1.38), Vector3(1.1, 0.62, 1.38), 0.05)
	k.beam(Vector3(0.44, 0.58, 1.38), Vector3(1.16, 0.58, 1.38), 0.05)
	for i in 5:
		var x := 0.58 + i * 0.105
		k.use(Kit.PALE_OAK).rod(Vector3(x, 0.55, 1.41), Vector3(x, 0.32, 1.42), 0.012, -1.0, 6)
		k.use(Kit.STEEL if i % 2 == 0 else Kit.IRON).box(Vector3(0.075 if i % 2 == 0 else 0.03, 0.06 if i % 2 == 0 else 0.12, 0.035), Vector3(x, 0.3, 1.42), Vector3.ZERO, 0.01)
	k.crate(Vector3(1.3, 0.1, 1.26), 0.22, 0.3)
	k.barrel(Vector3(1.36, 0.1, 0.02), 0.085, 0.24)
	k.lantern(Vector3(1.1, 0.6, 1.38), Vector3(1.22, 0.52, 1.38))

	var item := Kit.new(3)
	item.use(Kit.AETHER).crystal(Vector3(0, -0.12, 0), Vector3(0, 0.14, 0), 0.07, true)
	_moving(root, item, "gem", c + Vector3(0, 0.76, 0), Vector3(0, 0.05, 0), 0.3, "bob")
	var ring := Kit.new(4)
	ring.use(Kit.BRONZE).hoop(0.0, 0.17, 0.02, 1.0)
	for i in 4:
		ring.use(Kit.BRONZE).ball(Kit.round_at(TAU * i / 4.0, 0.17, 0), Vector3(0.032, 0.032, 0.032))
	_moving(root, ring, "ring", c + Vector3(0, 0.77, 0), Vector3.UP, 1.3).rotation = Vector3(0.35, 0, 0.2)
	_breath(root, "embers", c + Vector3(0, 0.3, 0), 0.16)


# --- Smelter ------------------------------------------------------------------------------------

## A tall round furnace, a hall beside it, and a yard where a ladle fills the moulds.
static func smelter() -> Node3D:
	return _copy("smelter", _smelter)


static func _smelter(k: Kit, marks: Kit, root: Node3D) -> void:
	k.use(Kit.SAND, 0.85).walls(Vector2(-0.47, -0.47), Vector2(2.47, 1.47), 0.0, 0.08, 0.0)
	_stones(k, Vector2(-0.48, -0.48), Vector2(2.48, 1.48), Kit.FIELD, 28, [Vector2(0, 1.48), Vector2(2, 1.48), Vector2(2.48, 0)])
	# The furnace.
	var f := Vector3(0.08, 0, 0.02)
	k.use(Kit.CLAY).turned([[0.52, 0.04], [0.5, 0.2], [0.47, 0.24], [0.44, 0.7], [0.36, 1.2], [0.3, 1.5], [0.36, 1.58], [0.36, 1.68], [0.27, 1.7], [0.25, 1.6], [0, 1.6]], 0, f)
	k.use(Kit.EMBERS).turned([[0.26, 1.6, 0.35], [0.26, 1.61, 0.35], [0.12, 1.63], [0, 1.64]], 0, f)
	k.use(Kit.COAL)
	for i in 24:
		var s := k.rng.randf_range(0.04, 0.07)
		k.rock(f + Kit.round_at(k.rng.randf() * TAU, sqrt(k.rng.randf()) * 0.22, 1.63), Vector3(s, s * 0.7, s))
	var was := k.at
	k.at = Transform3D(Basis(), f)
	k.use(Kit.IRON)
	for y in [0.32, 0.72, 1.06, 1.38]:
		k.hoop(y, lerpf(0.475, 0.31, clampf((y - 0.24) / 1.26, 0.0, 1.0)) + 0.012, 0.022, 1.0)
	for i in 8:
		var d := TAU * (i + 0.5) / 8.0
		k.beam(Kit.round_at(d, 0.485, 0.3), Kit.round_at(d, 0.327, 1.4), 0.03)
	k.at = was
	k.at = Transform3D(Basis(Vector3.UP, 0.6), f + Kit.round_at(0.6, 0.44, 0.1))
	k.use(Kit.CLAY, 0.8).box(Vector3(0.44, 0.46, 0.14), Vector3(0, 0.2, 0), Vector3.ZERO, 0.04)
	k.use(Kit.CLAY, 1.15).gate(0.0, 0.075, 0.27, 0.32, 0.038)
	k.use(Kit.MOLTEN).ball(Vector3(0, 0.1, 0.05), Vector3(0.11, 0.13, 0.04))
	k.at = was
	_breath(root, "smoke", f + Vector3(0, 1.75, 0), 0.2)
	# The hall.
	var a := Vector2(0.62, -0.45)
	var b := Vector2(2.46, 0.44)
	k.use(Kit.FIELD).walls(a, b, 0.06, 0.5, 0.02)
	k.use(Kit.OAK, 0.8).walls(a + Vector2(0.03, 0.03), b - Vector2(0.03, 0.03), 0.48, 0.82, 0.01)
	k.use(Kit.DARK_OAK).frame(a + Vector2(0.02, 0.02), b - Vector2(0.02, 0.02), 0.5, 0.82, 0.06)
	for x in [1.08, 1.54, 2.0]:
		for z: float in [a.y + 0.01, b.y - 0.01]:
			k.use(Kit.DARK_OAK).beam(Vector3(x, 0.5, z), Vector3(x, 0.8, z), 0.055)
	for x in [0.85, 1.31, 1.77, 2.23]:
		k.window(Vector3(x, 0.66, b.y - 0.02), SOUTH, 0.17, 0.13)
		k.window(Vector3(x, 0.66, a.y + 0.02), NORTH, 0.17, 0.13)
	k.gable(a, b, 0.84, 0.46, Kit.SLATE, Kit.OAK, true, 0.08, 5)
	k.use(Kit.DARK_OAK).box(Vector3(0.9, 0.16, 0.2), Vector3(1.54, 1.3, -0.005), Vector3.ZERO, 0.02)
	k.gable(Vector2(1.09, -0.13), Vector2(1.99, 0.12), 1.36, 0.13, Kit.SLATE, Kit.DARK_OAK, true, 0.05, 2)
	_port(k, marks, Vector3(2.465, 0, 0), EAST, false, Kit.FIELD)
	# The two docks where ore comes in, and the covered way from the first up to the furnace.
	for x: float in [0.0, 2.0]:
		var p := Vector2(x - 0.31, 0.92)
		var q := Vector2(x + 0.31, 1.46)
		k.use(Kit.FIELD).walls(p, q, 0.05, 0.5, 0.02)
		k.hip(p, q, 0.52, 0.27, Kit.SLATE, 0.06, 3)
		_port(k, marks, Vector3(x, 0, 1.462), SOUTH, true, Kit.FIELD)
	var from := Vector3(0.02, 0.56, 1.12)
	var to := Vector3(0.06, 1.44, 0.24)
	k.use(Kit.DARK_OAK).beam(from, to, 0.15, 0.13)
	for i in 13:  # its lid of boards
		k.use(Kit.OAK).box(Vector3(0.23, 0.03, 0.088), from.lerp(to, (i + 0.5) / 13.0) + Vector3(0, 0.05, 0.05), Vector3(0.785, 0, k.rng.randf_range(-0.04, 0.04)), 0.01)
	k.use(Kit.DARK_OAK)
	for side: float in [-0.1, 0.1]:
		k.beam(from + Vector3(side, 0.08, 0.08), to + Vector3(side, 0.08, 0.08), 0.03)
	k.beam(Vector3(-0.06, 0.1, 0.72), Vector3(-0.02, 0.86, 0.72), 0.05)
	k.beam(Vector3(0.14, 0.1, 0.72), Vector3(0.1, 0.86, 0.72), 0.05)
	k.use(Kit.FIELD).walls(Vector2(1.82, 0.4), Vector2(2.18, 1.0), 0.05, 0.42, 0.0)
	k.use(Kit.SLATE).slope_roof(Vector3(2, 0.58, 0.4), Vector3(2, 0.58, 1.0), Vector3(1.76, 0.42, 0.4), Vector3(1.76, 0.42, 1.0), 2)
	k.slope_roof(Vector3(2, 0.58, 0.4), Vector3(2, 0.58, 1.0), Vector3(2.24, 0.42, 0.4), Vector3(2.24, 0.42, 1.0), 2)
	# The casting yard: a channel from the furnace, moulds, and bars that have cooled.
	k.use(Kit.CLAY, 0.75).box(Vector3(0.92, 0.1, 0.62), Vector3(1.06, 0.11, 0.98), Vector3.ZERO, 0.03)
	k.use(Kit.MOLTEN).beam(Vector3(0.42, 0.155, 0.5), Vector3(0.74, 0.155, 0.84), 0.06, 0.03)
	k.box(Vector3(0.05, 0.03, 0.5), Vector3(0.76, 0.155, 0.98), Vector3.ZERO, 0.008)
	for i in 3:
		var z := 0.8 + i * 0.18
		k.use(Kit.IRON).box(Vector3(0.36, 0.06, 0.14), Vector3(1.04, 0.17, z), Vector3.ZERO, 0.016)
		k.use(Kit.MOLTEN).box(Vector3(0.29, 0.02, 0.08), Vector3(1.04, 0.197, z), Vector3.ZERO, 0.006)
	for i in 6:
		var row := i % 3
		k.use(Kit.STEEL).box(Vector3(0.2, 0.055, 0.085), Vector3(1.38, 0.19 + (i / 3) * 0.057, 0.8 + row * 0.1 + (i / 3) * 0.04), Vector3(0, k.rng.randf_range(-0.05, 0.05), 0), 0.014)
	# The crane that carries the ladle.
	k.use(Kit.DARK_OAK).beam(Vector3(0.6, 0.08, 1.34), Vector3(0.6, 1.02, 1.34), 0.08)
	k.beam(Vector3(0.48, 0.96, 1.41), Vector3(1.12, 1.02, 1.05), 0.065)
	k.beam(Vector3(0.61, 0.7, 1.335), Vector3(0.84, 0.97, 1.2), 0.045)
	k.use(Kit.IRON).box(Vector3(0.11, 0.05, 0.11), Vector3(0.6, 0.62, 1.34), Vector3.ZERO, 0.012)
	k.lantern(Vector3(0.6, 0.62, 1.38), Vector3(0.72, 0.52, 1.42))

	var ladle := Kit.new(3)
	ladle.use(Kit.IRON).rod(Vector3.ZERO, Vector3(0, -0.24, 0), 0.01, -1.0, 5)
	for side: float in [-0.09, 0.09]:
		ladle.rod(Vector3(0, -0.22, 0), Vector3(side, -0.36, 0), 0.01, -1.0, 5)
	ladle.turned([[0, -0.5], [0.075, -0.5], [0.105, -0.36], [0.09, -0.355], [0.085, -0.38], [0, -0.38]])
	ladle.use(Kit.MOLTEN).turned([[0.087, -0.378], [0.087, -0.372], [0, -0.372]])
	_moving(root, ladle, "ladle", Vector3(1.09, 1.0, 1.065), Vector3(0.1, 0, 0.14), 0.32, "swing")
	_breath(root, "embers", Vector3(1.04, 0.22, 0.98), 0.3)


# --- War Academy and Tree of Life ---------------------------------------------------------------

## A school of war: a lecture hall, a bell tower and a yard to train in.
static func academy() -> Node3D:
	return _copy("academy", _academy)


static func _academy(k: Kit, _marks: Kit, root: Node3D) -> void:
	k.use(Kit.PALE, 0.8).walls(Vector2(-0.47, -0.47), Vector2(1.47, 1.47), 0.0, 0.1, 0.0)
	_stones(k, Vector2(-0.48, -0.48), Vector2(1.48, 1.48), Kit.FIELD, 20)
	var a := Vector2(-0.46, -0.44)
	var b := Vector2(0.42, 1.44)
	k.use(Kit.PALE, 0.92).walls(a, b, 0.08, 0.95, 0.03)
	k.use(Kit.PALE).walls(a - Vector2(0.015, 0.015), b + Vector2(0.015, 0.015), 0.46, 0.51, 0.0)
	k.gable(a, b, 0.96, 0.58, Kit.SLATE, Kit.DARK_OAK, false, 0.08, 6)
	for z in [0.0, 1.0]:
		k.window(Vector3(-0.452, 0.3, z), WEST, 0.13, 0.2)
		k.window(Vector3(-0.445, 0.72, z), WEST, 0.13, 0.24)
	for z in [0.62, 0.93, 1.24]:
		k.window(Vector3(0.418, 0.58, z), EAST, 0.12, 0.26)
	for z: float in [0.47, 0.78, 1.09, 1.4]:  # buttresses between the windows
		k.use(Kit.PALE, 0.85).beam(Vector3(0.5, 0.1, z), Vector3(0.41, 0.84, z), 0.08, 0.1)
	for x in [-0.2, 0.14]:
		k.window(Vector3(x, 0.72, 1.425), SOUTH, 0.13, 0.26)
		k.window(Vector3(x, 0.72, -0.425), NORTH, 0.13, 0.26)
	k.use(Kit.BRONZE).turned([[0, 0], [0.04, 0], [0.018, 0.05], [0.03, 0.09], [0, 0.2]], 0, Vector3(-0.02, 1.56, 1.52))
	# The bell tower.
	var t := Vector2(0.86, -0.06)
	k.use(Kit.PALE, 0.92).walls(t - Vector2(0.31, 0.31), t + Vector2(0.31, 0.31), 0.08, 1.3, 0.05)
	k.use(Kit.PALE)
	for y in [0.56, 1.27]:
		k.walls(t - Vector2(0.31, 0.31), t + Vector2(0.31, 0.31), y, y + 0.05, 0.0)
	k.door(Vector3(t.x, 0.1, t.y + 0.305), SOUTH, 0.2, 0.34, Kit.PALE)
	k.door(Vector3(t.x + 0.305, 0.1, t.y), EAST, 0.2, 0.34, Kit.PALE)
	for dir in [SOUTH, EAST, NORTH, WEST]:
		k.window(Vector3(t.x, 0.86, t.y) + Kit.round_at(dir, 0.285, 0), dir, 0.1, 0.2)
	for sx: float in [1.0, -1.0]:
		for sz: float in [1.0, -1.0]:
			k.use(Kit.PALE, 0.85).beam(Vector3(t.x + sx * 0.22, 1.3, t.y + sz * 0.22), Vector3(t.x + sx * 0.22, 1.62, t.y + sz * 0.22), 0.1)
	k.use(Kit.DARK_OAK).beam(Vector3(t.x - 0.24, 1.6, t.y), Vector3(t.x + 0.24, 1.6, t.y), 0.05)
	k.hip(t - Vector2(0.27, 0.27), t + Vector2(0.27, 0.27), 1.64, 0.5, Kit.SLATE, 0.09, 6)
	k.use(Kit.BRONZE).turned([[0, 0], [0.035, 0], [0.016, 0.06], [0.03, 0.1], [0.008, 0.15], [0, 0.28]], 0, Vector3(t.x, 2.12, t.y))
	k.at = Transform3D(Basis(), Vector3(t.x, 0, t.y))
	k.banner(EAST, 0.31, 1.12, 0.22, 0.5, Kit.NAVY)
	k.banner(SOUTH, 0.31, 1.12, 0.22, 0.5, Kit.NAVY)
	k.at = Transform3D.IDENTITY
	# The yard: sand, a straw man to hit, a target, spears and shields.
	k.use([Color(0.62, 0.54, 0.41), 0.0, 1.0]).walls(Vector2(0.52, 0.42), Vector2(1.44, 1.44), 0.08, 0.12, 0.0)
	k.use(Kit.OAK)
	for p in [Vector3(1.42, 0, 0.42), Vector3(1.42, 0, 0.92), Vector3(1.42, 0, 1.42), Vector3(0.96, 0, 1.42), Vector3(0.56, 0, 1.42)]:
		k.beam(p + Vector3(0, 0.08, 0), p + Vector3(0, 0.34, 0), 0.05)
	for y in [0.2, 0.3]:
		k.beam(Vector3(1.42, y, 0.4), Vector3(1.42, y, 1.44), 0.03, 0.04)
		k.beam(Vector3(0.54, y, 1.42), Vector3(1.44, y, 1.42), 0.03, 0.04)
	var man := Vector3(0.84, 0.1, 0.78)
	k.use(Kit.OAK).rod(man, man + Vector3(0, 0.5, 0), 0.024)
	k.rod(man + Vector3(-0.17, 0.34, 0.06), man + Vector3(0.17, 0.34, -0.06), 0.02)
	k.use(Kit.STRAW).turned([[0, 0.16], [0.075, 0.17], [0.095, 0.3], [0.07, 0.4], [0, 0.42]], 0, man)
	k.ball(man + Vector3(0, 0.49, 0), Vector3(0.062, 0.07, 0.062))
	k.use(Kit.ROPE)
	k.at = Transform3D(Basis(), man)
	k.hoop(0.24, 0.092, 0.01)
	k.hoop(0.4, 0.062, 0.01)
	k.at = Transform3D(Basis(Vector3.UP, 0.8), Vector3(1.16, 0.12, 1.14))
	k.use(Kit.OAK).beam(Vector3(-0.1, 0, 0.02), Vector3(-0.03, 0.42, -0.04), 0.03)
	k.beam(Vector3(0.1, 0, 0.02), Vector3(0.03, 0.42, -0.04), 0.03)
	k.beam(Vector3(0, 0, -0.16), Vector3(0, 0.4, -0.05), 0.03)
	for ring: Array in [[0.15, Kit.STRAW, 0.0], [0.11, Kit.RED, 0.012], [0.07, Kit.CREAM, 0.018], [0.032, Kit.RED, 0.024]]:
		k.use(ring[1]).rod(Vector3(0, 0.27, -0.03 + ring[2]), Vector3(0, 0.27, 0.02 + ring[2]), ring[0])
	k.at = Transform3D.IDENTITY
	k.lantern(Vector3(1.42, 0.32, 0.42), Vector3(1.42, 0.42, 0.52))
	k.barrel(Vector3(0.62, 0.1, 1.3), 0.075, 0.2)
	for i in 4:
		k.use(Kit.PALE_OAK).rod(Vector3(0.62, 0.14, 1.3), Vector3(0.62 + k.rng.randf_range(-0.07, 0.07), 0.62, 1.3 + k.rng.randf_range(-0.07, 0.07)), 0.011, -1.0, 6)

	var bell := Kit.new(3)
	bell.use(Kit.BRONZE).turned([[0, -0.04], [0.05, -0.045], [0.075, -0.12], [0.11, -0.2], [0.115, -0.215], [0.09, -0.21], [0, -0.17]])
	bell.use(Kit.IRON).ball(Vector3(0, -0.215, 0), Vector3(0.026, 0.03, 0.026))
	_moving(root, bell, "bell", Vector3(t.x, 1.6, t.y), Vector3(0, 0, 0.35), 0.45, "swing")


## The Tree of Life: roots as thick as beams hold a ring of old stones, and the belts bring what it feeds
## on in between them. Its crown grows with that (Machinery), until it stands in bloom with a fruit in it.
static func life_tree() -> Node3D:
	return _copy("life_tree", _life_tree)


const OLD_BARK := [Color(0.27, 0.225, 0.19), 0.12, 0.95]
const MOSS := [Color(0.34, 0.4, 0.2), 0.15, 1.0]
const FRUIT := [Color(0.85, 0.12, 0.08), 0.0, 0.35, 0.0, 1.1]
const TREE_LIMBS := [[0.3, 0.55, 1.02], [1.5, 0.6, 1.16], [2.7, 0.5, 0.98], [3.8, 0.62, 1.1], [5.1, 0.54, 1.2]]  ## which way, how far, how high

static func _life_tree(k: Kit, marks: Kit, root: Node3D) -> void:
	k.at = Transform3D(Basis(), Vector3(0.5, 0, 0.5))
	marks.at = k.at
	# The mound, and the stones round it with eight gaps for belts.
	k.use(MOSS).turned([[0, 0.17], [0.4, 0.15], [0.72, 0.08], [0.94, 0.0]], 0, Vector3.ZERO, Vector3.ZERO, 0.04)
	for dir in [SOUTH, EAST, NORTH, WEST]:
		for s: float in [-0.5, 0.5]:
			var p := Kit.round_at(dir, 0.94, 0) + Kit.round_at(dir + PI / 2.0, s, 0)
			marks.mark(p + Kit.round_at(dir, 0.13, 0.03), dir, true)
			k.use(Kit.FIELD, 0.85).box(Vector3(0.36, 0.05, 0.22), p - Kit.round_at(dir, 0.1, -0.015), Vector3(0, dir, 0), 0.02)  # a worn step
		k.use(OLD_STONE, k.rng.randf_range(0.9, 1.1)).rock(Kit.round_at(dir, 0.93, 0.1), Vector3(0.15, 0.17, 0.12), Vector3(0, dir, 0))
		k.use(OLD_STONE, k.rng.randf_range(0.9, 1.1)).rock(Kit.round_at(dir + PI / 4.0, 1.2, 0.13), Vector3(0.17, 0.24, 0.15), Vector3(0, dir + 0.4, 0.1))
		k.use(MOSS).ball(Kit.round_at(dir + PI / 4.0, 1.19, 0.32), Vector3(0.12, 0.05, 0.11), Vector3.ZERO, 8)
	# Roots, the trunk of several stems grown together, and the limbs.
	k.use(OLD_BARK)
	for i in 8:
		var d := PI / 8.0 + i * PI / 4.0 + k.rng.randf_range(-0.1, 0.1)
		var far := k.rng.randf_range(0.66, 0.86)
		k.tube([Kit.round_at(d - 0.1, 0.08, 0.42), Kit.round_at(d, 0.22, 0.24), Kit.round_at(d + 0.16, far * 0.62, 0.15), Kit.round_at(d + 0.02, far, 0.02)],
			[0.1, 0.095, 0.06, 0.02], 8)
	for i in 5:
		var d := TAU * i / 5.0
		k.tube([Kit.round_at(d, 0.12, 0.1), Kit.round_at(d + 0.5, 0.09, 0.4), Kit.round_at(d + 1.1, 0.08, 0.8), Kit.round_at(d + 1.6, 0.08, 1.2)], [0.14, 0.11, 0.095, 0.08], 9)
	for limb: Array in TREE_LIMBS:
		k.tube([Kit.round_at(limb[0], 0.04, 0.84), Kit.round_at(limb[0] + 0.25, limb[1] * 0.5, 0.98 + (limb[2] - 0.7) * 0.6), Kit.round_at(limb[0], limb[1], limb[2] + 0.38)], [0.095, 0.062, 0.03], 8)
	k.use(MOSS)
	for i in 4:
		k.ball(Kit.round_at(i * 1.7, 0.17, 0.3 + 0.13 * i), Vector3(0.05, 0.07, 0.05), Vector3.ZERO, 7)
	k.at = Transform3D.IDENTITY
	marks.at = Transform3D.IDENTITY
	var middle := Vector3(0.5, 1.12, 0.5)
	var crown := Kit.show(Foliage.old_crown(false), root, "crown", middle)
	var blossom := Kit.show(Foliage.old_crown(true), root, "blossom", middle)
	var f := Kit.new(9)
	for i in 6:
		var at := Kit.round_at(0.4 + i * TAU / 6.0, [0.5, 0.72][i % 2], [0.28, 0.14, 0.36][i % 3])
		f.use(FRUIT).ball(at, Vector3(0.052, 0.06, 0.052), Vector3.ZERO, 10)
		f.use(OLD_BARK).rod(at + Vector3(0, 0.05, 0), at + Vector3(0, 0.13, 0), 0.008, -1.0, 5)
	var fruit := f.node(root, "fruit", middle)
	crown.scale = Vector3.ONE * 0.8
	for part: Node3D in [crown, blossom, fruit]:
		part.set_meta("anim", [Vector3.ONE, 1.0, "grow"])
		part.set_meta("moves", true)
	_breath(root, "petals", Vector3(0.5, 1.35, 0.5), 0.22)


const OLD_STONE := [Color(0.41, 0.385, 0.43), 0.1, 0.95, -2.0]  ## what the Portal and the Twinstones are made of
const PORTAL_STONES := [0.27, 0.8, 0.95, 0.86]  ## how high the Portal's stones are

## Old stones lean in over a whirl in the ground, which the monsters walk into; the one nearest to
## the eye has broken off. Under the whirl is a floor of worn slabs. PortalRig opens and closes it.
static func portal() -> Node3D:
	return _copy("portal", _portal)


static func _portal(k: Kit, _marks: Kit, root: Node3D) -> void:
	for i in 13:  # a kerb of worn stones round it, flush with the road
		var d := TAU * (i + k.rng.randf_range(-0.12, 0.12)) / 13.0
		k.use(OLD_STONE, k.rng.randf_range(0.75, 1.05)).box(Vector3(k.rng.randf_range(0.14, 0.18), 0.07, k.rng.randf_range(0.08, 0.11)), Kit.round_at(d, 0.39, k.rng.randf_range(0.012, 0.026)),
			Vector3(k.rng.randf_range(-0.08, 0.08), d + k.rng.randf_range(-0.12, 0.12), k.rng.randf_range(-0.06, 0.06)), 0.028)
	var whirl := MeshInstance3D.new()
	whirl.name = "whirl"
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * 0.74
	disc.material = _whirl()
	(disc.material as ShaderMaterial).set_shader_parameter("arms", 1.0)
	whirl.mesh = disc
	whirl.position.y = 0.045
	whirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(whirl)
	for i in 4:
		var d := PI / 4.0 + i * PI / 2.0
		var tall: float = PORTAL_STONES[i]
		k.at = Transform3D(Basis(Vector3.UP, d) * Basis(Vector3.RIGHT, -0.17) * Basis(Vector3.BACK, [0.05, -0.04, 0.03, 0.06][i]), Kit.round_at(d, 0.575, -0.03))
		var hewn := PackedVector3Array()  # as it was split from the rock: no two corners alike
		for c in 8:
			var high := c & 2 != 0
			var half := Vector2(0.075, 0.062) if high else Vector2(0.12, 0.095)
			if i == 0:
				half = Vector2(0.115, 0.09)
			hewn.append(Vector3((half.x if c & 1 else -half.x) + k.rng.randf_range(-0.014, 0.014),
				(tall + k.rng.randf_range(-0.07, 0.05)) if high else -0.02, (half.y if c & 4 else -half.y) + k.rng.randf_range(-0.014, 0.014)))
		k.use(OLD_STONE, 0.85).rock(Vector3(0.1, 0.04, 0.05), Vector3(0.075, 0.055, 0.065))
		k.rock(Vector3(-0.115, 0.035, 0.0), Vector3(0.06, 0.05, 0.065))
		var s := Kit.new(30 + i)
		s.use(OLD_STONE, [0.95, 1.05, 0.9, 1.0][i]).block(hewn, 0.035)
		var side: Vector3 = [Vector3.ZERO, Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT][i]
		if i > 0:
			_rune(s.use([Color(0.15, 0.12, 0.17), 0.05, 0.7]), i, tall, side)
		var stone := s.node(root, "stone%d" % i)
		stone.transform = k.at
		if i > 0:
			var r := Kit.new(1)
			_rune(r.use(Kit.AETHER), i, tall, side * 1.03)
			r.node(stone, "lit")
		var hanger := Node3D.new()  # upright, however its stone leans
		hanger.name = "hanger"
		hanger.set_meta("moves", true)
		hanger.transform = k.at.affine_inverse() * Transform3D(Basis.IDENTITY, k.at * Vector3(0, tall + 0.19, 0))
		stone.add_child(hanger)
		var c := Kit.new(20 + i)
		c.use([Color(0.22, 0.15, 0.25), 0.05, 0.25]).crystal(Vector3(0, -0.1, 0), Vector3(0, 0.13, 0), 0.05, true)
		var crystal := _moving(hanger, c, "crystal", Vector3.ZERO, Vector3(0, 0.022, 0), 0.32 + 0.03 * i, "bob")
		var l := Kit.new(20 + i)
		l.use([Color(0.5, 0.19, 0.53), 0.05, 0.1, 0.0, 0.42]).crystal(Vector3(0, -0.106, 0), Vector3(0, 0.137, 0), 0.054, true)
		l.node(crystal, "lit")
	k.at = Transform3D.IDENTITY
	k.use([Color(0.13, 0.115, 0.125), 0.05, 1.0]).turned([[0, 0.013], [0.372, 0.013], [0.38, -0.01]])  # earth in the joints
	k.use(OLD_STONE, 0.8).turned([[0, 0.031], [0.095, 0.031], [0.095, -0.01]])  # the floor
	_paving(k, 0.105, 0.225, 6, 0.028)
	_paving(k, 0.235, 0.365, 10, 0.028)
	k.use(Kit.LEAVES)
	for d: float in [0.45, 3.4]:
		k.leaves(Kit.round_at(d, 0.5, 0.02), 0.045, 3)
	_breath(root, "aether", Vector3(0, 0.08, 0), 0.09)


static func _whirl() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://view/shaders/whirl.gdshader")
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	return mat


## A ring of worn slabs that lie round the middle, from a to b; high = about where their tops are.
static func _paving(k: Kit, a: float, b: float, count: int, high: float) -> void:
	var gap := 0.007 / b
	for i in count:
		var from := TAU * i / count + gap + a
		var to := TAU * (i + 1) / count - gap + a
		var top := high + k.rng.randf_range(-0.004, 0.005)
		var slab := PackedVector3Array()
		for c in 8:
			slab.append(Kit.round_at(to if c & 1 else from, b if c & 4 else a, top if c & 2 else -0.02))
		k.use(OLD_STONE, k.rng.randf_range(0.74, 0.98)).block(slab, 0.01)


const TWIN_HOLE := 0.2                       ## how wide the hole in a Twinstone is
const TWIN_EYE := Vector3(-0.09, 0.5, -0.09) ## and where its middle is
const TWIN_LEAN := 0.52                      ## how far the stone leans back

## A slab with a hole worn through it leans back toward the eye on a round of old paving. In the
## hole is the whirl of the Portal, and the signs round it shine, while it has a twin (TwinRig).
static func twinstone() -> Node3D:
	return _copy("twinstone", _twinstone)


static func _twinstone(k: Kit, _marks: Kit, root: Node3D) -> void:
	k.use([Color(0.13, 0.115, 0.125), 0.05, 1.0]).turned([[0, 0.03], [0.44, 0.026], [0.45, -0.01]])
	_paving(k, 0.02, 0.25, 6, 0.05)
	_paving(k, 0.26, 0.46, 11, 0.042)
	var stands := Transform3D(Basis(Vector3.UP, PI / 4.0) * Basis(Vector3.RIGHT, -TWIN_LEAN), TWIN_EYE)
	k.at = stands
	k.use(OLD_STONE, 1.08).holed(TWIN_HOLE, [[0.42, 0.35], [1.15, 0.355], [1.8, 0.335], [2.5, 0.43], [PI, 0.6], [3.85, 0.42], [4.55, 0.35], [5.3, 0.395], [5.95, 0.41]], 0.085)
	for i in 7:
		_twin_sign(k.use([Color(0.15, 0.12, 0.17), 0.05, 0.7]), i)
	var signs := Kit.new(1)
	signs.at = stands
	for i in 7:
		_twin_sign(signs.use(Kit.AETHER), i, 0.003)
	signs.node(root, "signs")
	k.at = Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3.ZERO)
	k.use(OLD_STONE, 0.85)  # what it leans on, and what holds its foot
	k.rock(Vector3(-0.15, 0.1, -0.33), Vector3(0.12, 0.17, 0.11))
	k.rock(Vector3(0.14, 0.09, -0.34), Vector3(0.13, 0.14, 0.1))
	k.rock(Vector3(-0.2, 0.05, 0.22), Vector3(0.085, 0.07, 0.07))
	k.rock(Vector3(0.21, 0.045, 0.2), Vector3(0.07, 0.06, 0.08))
	for side: float in [-1.0, 1.0]:
		k.use(Kit.AETHER).cluster(Vector3(side * 0.47, 0.0, 0.0), 0.15 - side * 0.02, 5)
	k.at = Transform3D.IDENTITY
	var whirl := MeshInstance3D.new()
	whirl.name = "whirl"
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * TWIN_HOLE * 2.3
	disc.orientation = PlaneMesh.FACE_Z
	disc.material = _whirl()
	whirl.mesh = disc
	whirl.transform = stands
	whirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(whirl)


## One of the signs cut into the face of a Twinstone, round its hole.
static func _twin_sign(k: Kit, which: int, out := 0.0) -> void:
	var turn := (which - 3) * 0.72
	var on := func(x: float, y: float) -> Vector3:
		return Vector3(x * 1.2, 0.272 + y * 1.2, 0.0855 + out).rotated(Vector3.BACK, -turn)
	for line: Array in [
		[[-0.02, -0.03, -0.02, 0.03], [-0.02, 0.03, 0.022, 0.0]],
		[[0.0, -0.032, 0.0, 0.032], [0.0, 0.0, 0.026, 0.024]],
		[[-0.022, -0.028, 0.022, 0.028], [-0.022, 0.028, 0.022, -0.028]],
		[[0.0, -0.034, 0.0, 0.034], [-0.024, 0.012, 0.0, 0.034], [0.024, 0.012, 0.0, 0.034]],
		[[-0.022, -0.03, 0.0, 0.03], [0.0, 0.03, 0.022, -0.03]],
		[[0.0, -0.032, 0.0, 0.032], [0.0, 0.0, -0.026, -0.024]],
		[[0.02, -0.03, 0.02, 0.03], [0.02, -0.03, -0.022, 0.0]],
	][which]:
		k.beam(on.call(line[0], line[1]), on.call(line[2], line[3]), 0.014, 0.012, 0.003)


## A sign cut into a standing stone on the side that faces the eye.
static func _rune(k: Kit, which: int, tall: float, side: Vector3) -> void:
	var across := side.cross(Vector3.UP)
	var on := func(x: float, y: float) -> Vector3:  # on the stone, which gets thinner upward
		var up := y / tall
		return side * ((lerpf(0.12, 0.075, up) if side.x != 0.0 else lerpf(0.095, 0.062, up)) + 0.002) + across * x + Vector3(0, y, 0)
	var mid := tall * 0.5
	for line: Array in [
		[[0, -0.13, 0, 0.13], [0, 0.05, 0.05, 0.0], [0, 0.11, 0.045, 0.065]],
		[[-0.035, -0.12, -0.035, 0.12], [-0.035, 0.12, 0.04, 0.03], [0.04, 0.03, -0.035, -0.03]],
		[[0, -0.13, 0, 0.12], [0, 0.03, -0.05, 0.1], [0, 0.03, 0.05, 0.1]],
	][which - 1]:
		k.beam(on.call(line[0], mid + line[1]), on.call(line[2], mid + line[3]), 0.017, 0.017, 0.004)


# --- The two ends of the monsters' path ------------------------------------------------------------

const CHAR := [Color(0.23, 0.2, 0.19), 0.12, 0.9]

## What stands round the rift that the monsters climb out of (the rift itself is drawn by
## ground.gdshader): splinters of black rock, and claws that reach out of it. The origin is the
## middle of the first tile of their path.
## side = -1 for the one that is turned a quarter to the right: so its high side is away from the
## camera too.
static func rift(side := 1) -> Node3D:
	return _copy("rift%d" % side, _rift.bind(side))


static func _rift(k: Kit, _marks: Kit, root: Node3D, side: int) -> void:
	const MID := Vector3(-2.2, 0, 0)
	var turned := Vector3(1, 1, side)
	for i in 40:
		var a := TAU * i / 40.0 + k.rng.randf_range(-0.07, 0.07)
		if absf(angle_difference(a, EAST)) < 0.42:
			continue  # the way out
		var out := Vector3(sin(a), 0, cos(a))
		var foot := MID + Vector3(out.x * 2.55, 0, out.z * 1.32) * k.rng.randf_range(0.94, 1.1)
		var far := clampf(-(out.x + out.z), -1.0, 1.0)  # +1 on the side away from the camera
		k.use(CHAR, k.rng.randf_range(0.7, 1.15))
		if i % 3 == 0:
			k.rock((foot + Vector3(0, 0.1, 0)) * turned, Vector3(0.42, 0.3, 0.38) * k.rng.randf_range(0.7, 1.2))
		else:
			var high := k.rng.randf_range(0.25, 0.42) + maxf(far, 0.0) * k.rng.randf_range(0.35, 0.95)
			k.crystal((foot - Vector3(0, 0.08, 0)) * turned, (foot + out * high * 0.45 + Vector3(0, high, 0)) * turned, 0.09 + high * 0.13)
	# Claws, in pairs, that all but meet over the fire.
	for i in 4:
		var x: float = MID.x - 1.55 + i * 0.92
		var size: float = [0.72, 1.0, 1.08, 0.86][i]
		for s: float in [1.0, -1.0]:
			var lean := k.rng.randf_range(-0.12, 0.12)
			var bend: Array[Vector3] = []
			for p: Vector3 in [Vector3(0.1, -0.3, 0.98), Vector3(0, 0.35, 1.34), Vector3(-0.1, 1.05, 1.3), Vector3(-0.12, 1.62, 0.88), Vector3(-0.02, 1.86, 0.36), Vector3(0.14, 1.8, 0.02)]:
				bend.append(Vector3(x + (p.x + lean * p.y) * size, p.y * size, p.z * s * lerpf(size, 1.0, 0.5)))
			k.use([Color(0.3, 0.255, 0.235), 0.08, 0.8], 0.8 + 0.1 * i)
			k.tube(bend, [0.2 * size, 0.185 * size, 0.15 * size, 0.105 * size, 0.055 * size, 0.008], 9)
			k.use(CHAR)
			k.rock(bend[1] + Vector3(0, -0.32 * size, 0.06 * s), Vector3(0.42, 0.34, 0.4) * size)
	# What is left of the trees that stood here.
	for spot: Vector3 in [Vector3(-3.4, 0, -2.5), Vector3(-5.3, 0, -0.9), Vector3(-0.7, 0, -2.7), Vector3(-4.9, 0, 1.7), Vector3(-1.2, 0, 2.7)]:
		_dead_tree(k, spot * turned, k.rng.randf_range(0.85, 1.25))
	for x: float in [-3.4, -2.2, -1.0]:
		_breath(root, "embers", Vector3(x, 0.05, 0), 0.3)
	_breath(root, "smoke", Vector3(-2.6, 0.3, 0), 0.5)


static func _dead_tree(k: Kit, foot: Vector3, size: float) -> void:
	k.use([Color(0.16, 0.135, 0.125), 0.1, 0.95])
	var lean := Vector3(k.rng.randf_range(-0.25, 0.25), 0, k.rng.randf_range(-0.25, 0.25))
	var top := foot + (Vector3(0, 1.5, 0) + lean * 1.6) * size
	k.tube([foot - Vector3(0, 0.1, 0), foot + Vector3(0, 0.12, 0) * size, foot + (Vector3(0, 0.75, 0) + lean * 0.5) * size, top], [0.17 * size, 0.1 * size, 0.07 * size, 0.012], 7)
	for i in 6:
		var a := i * 2.4 + k.rng.randf()
		var from := foot.lerp(top, 0.4 + 0.09 * i) + lean * 0.1
		var out := Vector3(sin(a), 0.75, cos(a)) * size * k.rng.randf_range(0.34, 0.55)
		k.tube([from, from + out * 0.55 + Vector3(0, -0.04, 0), from + out + Vector3(0, 0.1, 0)], [0.04 * size, 0.026 * size, 0.006], 5)


## The gate at the edge of the land, and the palisade on both sides of it.
static func gateway() -> Node3D:
	return _copy("gateway", _gateway)


static func _gateway(k: Kit, _marks: Kit, _root: Node3D) -> void:
	for i in 13:  # worn stones in the sand between the posts
		var row := i % 5
		var p := Vector3(-0.14 if i < 5 else (0.06 if i < 10 else 0.24), -0.012, -0.36 + 0.18 * row + (0.09 if i >= 5 and i < 10 else 0.0))
		if i >= 10:
			p.z = -0.2 + 0.2 * (i - 10)
		p += Vector3(k.rng.randf_range(-0.03, 0.03), 0, k.rng.randf_range(-0.025, 0.025))
		if absf(p.z) < 0.34 or absf(p.x) > 0.1:
			k.use(Kit.FIELD, k.rng.randf_range(0.95, 1.2)).rock(p, Vector3(k.rng.randf_range(0.085, 0.115), 0.034, k.rng.randf_range(0.075, 0.1)), Vector3(0, k.rng.randf() * TAU, 0))
	for s: float in [1.0, -1.0]:
		var foot := Vector3(0.05, 0, s * 0.42)
		k.use(Kit.FIELD).turned([[0.15, 0], [0.14, 0.13], [0.1, 0.19], [0.092, 0.72], [0.13, 0.79], [0.13, 0.86], [0, 0.86]], 4, foot)
		k.brazier(foot + Vector3(0, 0.85, 0), 0.115)
		k.at = Transform3D(Basis(), foot)
		k.banner(EAST, 0.125, 0.7, 0.13, 0.4, Kit.GREEN)
		k.banner(WEST, 0.125, 0.7, 0.13, 0.4, Kit.GREEN)
		k.at = Transform3D.IDENTITY
		var before := Vector3.ZERO
		for i in 19:
			var t := i / 18.0
			var p := Vector3(0.36 + 0.75 * t * t, 0, s * (0.62 + 3.5 * t))
			var high := 0.62 + k.rng.randf_range(-0.05, 0.06)
			k.use(Kit.OAK, k.rng.randf_range(0.85, 1.15)).turned([[0.088, -0.05], [0.082, high], [0.0, high + 0.17]], 0, p, Vector3(k.rng.randf_range(-0.05, 0.05), k.rng.randf() * TAU, k.rng.randf_range(-0.05, 0.05)), 0.01, 7)
			if i == 18:
				k.use(Kit.LUMP).rock(p + Vector3(0.05, 0.12, s * 0.22), Vector3(0.5, 0.52, 0.46))
			if i % 6 == 0:
				if i > 0:
					k.use(Kit.DARK_OAK).beam(before + Vector3(0.09, 0.44, 0), p + Vector3(0.09, 0.44, 0), 0.05, 0.06)
				before = p


# --- The frame round what is selected --------------------------------------------------------------

## One corner of it, for the corner of a tile toward -X, -Z.
static func corner() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.kept("corner", func(k: Kit) -> void:
		k.use([Color(0.95, 0.86, 0.68), 0.0, 0.9, 0.0, 0.75])
		k.box(Vector3(0.3, 0.035, 0.05), Vector3(0.125, 0.02, 0), Vector3.ZERO, 0.014)
		k.box(Vector3(0.05, 0.035, 0.3), Vector3(0, 0.02, 0.125), Vector3.ZERO, 0.014))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- Water ----------------------------------------------------------------------------------------

## A pump house on the shore; its wheel stands in the water and lifts it into a flume.
static func pump() -> Node3D:
	return _copy("pump", _pump)


static func _pump(k: Kit, marks: Kit, root: Node3D) -> void:
	var a := Vector2(-0.44, -0.42)
	var b := Vector2(0.44, 0.34)
	k.use(Kit.BLUE).walls(a - Vector2(0.02, 0.02), b + Vector2(0.02, 0.02), 0.0, 0.1, 0.0)
	k.walls(a, b, 0.08, 0.56, 0.03)
	k.use(Kit.DARK_OAK).frame(a * 0.98, b * 0.98, 0.4, 0.55, 0.055)
	k.gable(a, b, 0.57, 0.4, Kit.SLATE, Kit.OAK, true, 0.08, 4)
	k.window(Vector3(-0.2, 0.3, 0.335), SOUTH, 0.16, 0.16)
	k.door(Vector3(0.43, 0.08, -0.06), EAST, 0.2, 0.32, Kit.BLUE)
	k.window(Vector3(-0.43, 0.32, -0.04), WEST, 0.18, 0.16)
	_stones(k, Vector2(-0.47, -0.45), Vector2(0.47, 0.45), Kit.BLUE, 11, [Vector2(0, -0.45)])
	# The one outlet, on the side of the land.
	k.use(Kit.COPPER).rod(Vector3(0, 0.24, -0.36), Vector3(0, 0.24, -0.52), 0.095)
	k.rod(Vector3(0, 0.24, -0.42), Vector3(0, 0.24, -0.465), 0.135)
	k.tube([Vector3(0.0, 0.24, -0.45), Vector3(0.16, 0.24, -0.47), Vector3(0.25, 0.32, -0.47), Vector3(0.27, 0.5, -0.45), Vector3(0.27, 0.62, -0.4)], 0.04, 7)
	marks.mark(Vector3(0, 0.03, -0.6), NORTH, false)
	# Piles in the water, the wheel's bearings on them, and a gangway.
	k.use(Kit.DARK_OAK)
	for x: float in [-0.36, 0.36]:
		for z: float in [0.72, 1.24]:
			k.rod(Vector3(x, -0.25, z), Vector3(x, 0.5, 0.98 + (z - 0.98) * 0.35), 0.042)
		k.beam(Vector3(x, 0.5, 0.8), Vector3(x, 0.5, 1.16), 0.08)
		k.use(Kit.IRON).box(Vector3(0.1, 0.09, 0.13), Vector3(x, 0.56, 0.98), Vector3.ZERO, 0.02)
		k.use(Kit.DARK_OAK)
	k.use(Kit.PALE_OAK)
	for i in 6:
		k.box(Vector3(0.2, 0.03, 0.095), Vector3(0.5, 0.12 + k.rng.randf_range(-0.006, 0.006), 0.42 + i * 0.102), Vector3(0, k.rng.randf_range(-0.04, 0.04), 0), 0.01)
	k.use(Kit.DARK_OAK)
	for z: float in [0.48, 0.92]:
		k.rod(Vector3(0.57, -0.2, z), Vector3(0.57, 0.34, z), 0.026)
	k.use(Kit.ROPE).slack(Vector3(0.57, 0.31, 0.48), Vector3(0.57, 0.31, 0.92), 0.05, 0.011)
	# The flume that takes the water from the wheel into the house.
	k.use(Kit.OAK)
	k.beam(Vector3(-0.24, 0.72, 0.98), Vector3(-0.24, 0.6, 0.26), 0.17, 0.025)
	for side: float in [-0.085, 0.085]:
		k.beam(Vector3(-0.24 + side, 0.76, 0.98), Vector3(-0.24 + side, 0.64, 0.26), 0.025, 0.09)
	k.use(Kit.DARK_OAK).beam(Vector3(-0.24, 0.05, 0.56), Vector3(-0.24, 0.65, 0.56), 0.05)
	k.use(Kit.WATER).beam(Vector3(-0.24, 0.745, 0.96), Vector3(-0.24, 0.625, 0.28), 0.14, 0.02)
	k.lantern(Vector3(0.44, 0.5, 0.3), Vector3(0.54, 0.4, 0.36))

	var wheel := Kit.new(3)
	wheel.use(Kit.OAK).rod(Vector3(-0.4, 0, 0), Vector3(0.4, 0, 0), 0.045)
	var was := wheel.at
	wheel.at = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO)
	wheel.use(Kit.DARK_OAK)
	for y: float in [-0.13, 0.13]:
		wheel.hoop(y, 0.44, 0.032, 1.0)
	wheel.at = was
	for i in 10:
		var d := TAU * i / 10.0
		var out := Vector3(0, sin(d), cos(d))
		wheel.use(Kit.OAK)
		for x: float in [-0.13, 0.13]:
			wheel.beam(Vector3(x, 0, 0), out * 0.43 + Vector3(x, 0, 0), 0.034)
		wheel.use(Kit.PALE_OAK).box(Vector3(0.29, 0.024, 0.15), out * 0.47, Vector3(-d, 0, 0), 0.008)
	wheel.use(Kit.IRON)
	for x: float in [-0.2, 0.2]:
		wheel.rod(Vector3(x - 0.02, 0, 0), Vector3(x + 0.02, 0, 0), 0.07)
	_moving(root, wheel, "wheel", Vector3(0.03, 0.56, 0.98), Vector3.RIGHT, -1.3)
	_breath(root, "splash", Vector3(0.03, 0.1, 1.2), 0.12)


## A pipe with an arm to every joined side (one bit each: east, south, west, north) and a glass
## in the middle that shows whether water runs in it.
static func pipe(sides: int, wet: bool) -> Node3D:
	return _copy("pipe%d%s" % [sides, wet], _pipe.bind(sides, wet))


static func _pipe(k: Kit, _marks: Kit, _root: Node3D, sides: int, wet: bool) -> void:
	k.use(Kit.DARK_OAK).box(Vector3(0.2, 0.05, 0.2), Vector3(0, 0.025, 0), Vector3.ZERO, 0.015)
	k.box(Vector3(0.09, 0.12, 0.09), Vector3(0, 0.08, 0), Vector3.ZERO, 0.015)
	k.use(Kit.COPPER).turned([[0, 0.1], [0.12, 0.1], [0.15, 0.13], [0.15, 0.2], [0.13, 0.205], [0.13, 0.275], [0.15, 0.28], [0.15, 0.34], [0.12, 0.37], [0.05, 0.39], [0.05, 0.41], [0, 0.41]])
	k.use([Color(0.16, 0.5, 0.72), 0.0, 0.12, 0.0, 0.5] if wet else [Color(0.13, 0.14, 0.16), 0.0, 0.2]).turned([[0.136, 0.205], [0.136, 0.275]])
	for d in 4:
		if (sides if sides != 0 else 0b0101) & (1 << d) == 0:  # a lone pipe lies east-west
			continue
		var out := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
		var up := Vector3(0, 0.24, 0)
		k.use(Kit.COPPER).rod(up + out * 0.1, up + out * 0.505, 0.09)
		k.rod(up + out * 0.42, up + out * 0.455, 0.125)
		k.rod(up + out * 0.15, up + out * 0.18, 0.115)
		k.use(Kit.IRON)
		for i in 6:
			var side := out.cross(Vector3.UP) * cos(TAU * i / 6.0) + Vector3.UP * sin(TAU * i / 6.0)
			k.ball(up + out * 0.42 + side * 0.105, Vector3(0.014, 0.014, 0.014), Vector3.ZERO, 6)


# --- On the belts ----------------------------------------------------------------------------------

## The house of a splitter, over the belts that meet under it. In the map's own directions:
## mask = two bits per side in the order of SimBuilding.DIRS, 1 = goods go out there, 2 = they
## come in, 3 = shut by the player.
## mask: what every side does, two bits each (see GridView.splitter_mask); from bit 8 on, one bit
## for each side where a raised belt ends.
static func splitter(mask: int) -> Node3D:
	return _copy("splitter%d" % mask, _splitter.bind(mask))


static func _splitter(k: Kit, _marks: Kit, _root: Node3D, mask: int) -> void:
	const TOP := 0.6
	k.use(Kit.HOLE).box(Vector3(0.62, 0.22, 0.62), Vector3(0, 0.2, 0), Vector3.ZERO, 0.02)  # what runs in is gone
	for s: float in [1.0, -1.0]:
		for t: float in [1.0, -1.0]:
			k.use(Kit.DARK_OAK).box(Vector3(0.11, 0.62, 0.11), Vector3(s * 0.41, 0.31, t * 0.41), Vector3.ZERO, 0.02)
			k.use(Kit.IRON).box(Vector3(0.13, 0.05, 0.13), Vector3(s * 0.41, 0.6, t * 0.41), Vector3.ZERO, 0.016)
			k.box(Vector3(0.13, 0.04, 0.13), Vector3(s * 0.41, 0.36, t * 0.41), Vector3.ZERO, 0.012)
	for d in 4:
		var out := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
		var side := out.cross(Vector3.UP)
		var kind := (mask >> (d * 2)) & 3
		k.use(Kit.OAK)
		for y: float in [0.4, 0.5]:
			k.beam(out * 0.42 - side * 0.38 + Vector3(0, y, 0), out * 0.42 + side * 0.38 + Vector3(0, y, 0), 0.035, 0.09, 0.012)
		k.use(Kit.DARK_OAK).beam(out * 0.42 - side * 0.38 + Vector3(0, 0.585, 0), out * 0.42 + side * 0.38 + Vector3(0, 0.585, 0), 0.075, 0.06, 0.016)
		if kind == 0 or kind == 3:  # shut in: boards down to the ground
			k.use(Kit.OAK, 0.85)
			for y: float in [0.07, 0.17, 0.27]:
				k.beam(out * 0.42 - side * 0.38 + Vector3(0, y, 0), out * 0.42 + side * 0.38 + Vector3(0, y, 0), 0.03, 0.09, 0.012)
	k.use(Kit.PALE_OAK, 0.9).deck(TOP - 0.02, 0.4, 7, true, 0.04)
	var hatches := mask >> 8
	if hatches == 0:
		k.use(Kit.IRON).turned([[0.09, TOP], [0.085, TOP + 0.03], [0.05, TOP + 0.045], [0, TOP + 0.045]])
	for d in 4:
		var kind := (mask >> (d * 2)) & 3
		var was := k.at
		k.at = Transform3D(Basis(Vector3.UP, EAST - d * PI / 2.0), Vector3(0, TOP + 0.012, 0))
		if hatches & (1 << d):
			_hatch(k)
		elif hatches != 0:
			k.at = k.at.translated_local(Vector3(0, 0, 0.06))  # out of the hatch's way
		match kind:
			1:  # an arrow set into the lid
				k.use(Kit.WAY_OUT)
				k.beam(Vector3(0, 0, 0.12), Vector3(0, 0, 0.27), 0.05, 0.022, 0.006)
				for s: float in [1.0, -1.0]:
					k.beam(Vector3(s * 0.1, 0, 0.21), Vector3(0, 0, 0.32), 0.05, 0.022, 0.006)
			3:  # a red bar across it
				k.use([Color(0.62, 0.1, 0.07), 0.0, 0.8, 0.0, 0.35])
				for s: float in [1.0, -1.0]:
					k.beam(Vector3(s * 0.08, 0, 0.15), Vector3(-s * 0.08, 0, 0.31), 0.04, 0.022, 0.006)
		k.at = was


## A hatch in a splitter's lid, and the slide that brings the goods down to it from a raised belt
## that ends at the edge of the tile on the side of +Z.
static func _hatch(k: Kit) -> void:
	const HALF := 0.17
	k.use(Kit.HOLE).box(Vector3(HALF * 2.0, 0.012, 0.27), Vector3(0, 0.004, 0.11), Vector3.ZERO, 0.002)
	k.use(Kit.DARK_OAK)
	for s: float in [1.0, -1.0]:
		k.beam(Vector3(s * (HALF + 0.02), 0.03, -0.045), Vector3(s * (HALF + 0.02), 0.03, 0.25), 0.05, 0.07, 0.012)
	k.beam(Vector3(-HALF - 0.045, 0.034, -0.04), Vector3(HALF + 0.045, 0.034, -0.04), 0.05, 0.078, 0.012)
	var up := Vector3(0, BeltShapes.BRIDGE_Y + BeltShapes.SURFACE_Y - 0.63, 0.53)
	var down := Vector3(0, -0.02, 0.2)
	k.use(Kit.PALE_OAK, 0.8)
	for i in 5:  # its boards run together toward the hatch
		var x := (i - 2) * 0.15
		var lift := Vector3(0, 0.006 * (i % 2), 0)
		k.beam(Vector3(x, up.y, up.z) + lift, Vector3(x * 0.52, down.y, down.z) + lift, 0.155, 0.03, 0.008)
	k.use(Kit.OAK)
	for s: float in [1.0, -1.0]:
		k.beam(Vector3(s * 0.345, up.y + 0.05, up.z + 0.01), Vector3(s * (HALF + 0.01), down.y + 0.06, down.z), 0.045, 0.12, 0.012)


## The trestles of a raised belt; the belt lies along X at BeltShapes.BRIDGE_Y.
static func bridge() -> Node3D:
	return _copy("bridge", _bridge)


static func _bridge(k: Kit, _marks: Kit, _root: Node3D) -> void:
	var top := BeltShapes.BRIDGE_Y
	for x: float in [-0.38, 0.38]:
		k.use(Kit.OAK)
		for z: float in [-0.45, 0.45]:
			k.beam(Vector3(x, 0, z * 1.05), Vector3(x, top - 0.02, z * 0.96), 0.07)
			k.beam(Vector3(x, top - 0.24, z), Vector3(x, top - 0.03, z * 0.5), 0.04)
			k.use(Kit.IRON).box(Vector3(0.085, 0.035, 0.085), Vector3(x, 0.09, z * 1.045), Vector3.ZERO, 0.01)
			k.use(Kit.OAK)
		k.use(Kit.DARK_OAK).beam(Vector3(x, top - 0.02, -0.5), Vector3(x, top - 0.02, 0.5), 0.075, 0.065)
	for z: float in [-0.42, 0.42]:
		k.use(Kit.DARK_OAK).beam(Vector3(-0.5, top - 0.005, z), Vector3(0.5, top - 0.005, z), 0.05, 0.05)
		k.beam(Vector3(-0.38, 0.2, z * 1.07), Vector3(0.38, top - 0.12, z), 0.034)


## The end of a raised belt that feeds a building: a hatch in its last boards, and under it a
## chute through the wall. The belt runs along +X.
static func chute() -> Node3D:
	return _copy("chute", _chute)


static func _chute(k: Kit, _marks: Kit, _root: Node3D) -> void:
	const TOP := BeltShapes.BRIDGE_Y + BeltShapes.SURFACE_Y
	k.use(Kit.HOLE).box(Vector3(0.24, 0.012, 0.62), Vector3(0.34, TOP + 0.005, 0), Vector3.ZERO, 0.002)
	k.use(Kit.DARK_OAK)
	k.beam(Vector3(0.205, TOP + 0.008, -0.345), Vector3(0.205, TOP + 0.008, 0.345), 0.045, 0.03, 0.01)
	for s: float in [1.0, -1.0]:
		k.beam(Vector3(0.19, TOP + 0.035, s * 0.325), Vector3(0.5, TOP + 0.035, s * 0.325), 0.05, 0.085, 0.012)
	k.beam(Vector3(0.485, TOP + 0.05, -0.4), Vector3(0.485, TOP + 0.05, 0.4), 0.06, 0.17, 0.014)
	var from := Vector3(0.2, TOP - 0.19, 0)
	var to := Vector3(0.74, TOP - 0.5, 0)
	k.use(Kit.OAK, 0.85).beam(from, to, 0.58, 0.24, 0.014)
	k.use(Kit.IRON)
	for t: float in [0.22, 0.56]:
		k.beam(from.lerp(to, t), from.lerp(to, t + 0.08), 0.6, 0.26, 0.008)


## The opening in a wall that runs along Z, over a belt along X: a slender arch of cut stones, so
## high that a belt can climb under it and the goods are seen passing. The iron points under its
## crown are what keeps the monsters out.
static func wall_hole() -> Node3D:
	return _copy("wall_hole", _wall_hole)


static func _wall_hole(k: Kit, _marks: Kit, _root: Node3D) -> void:
	const FOOT := 0.8      # where the arch springs from its piers
	const SPAN := 0.475    # half of the opening
	const RISE := 0.36
	const THICK := 0.2
	for s: float in [1.0, -1.0]:
		var y := 0.0
		for course: Array in [[0.24, 0.46, 0.32], [0.2, 0.36, 0.25], [0.18, 0.39, 0.27], [0.18, 0.36, 0.25]]:  # high, deep, wide
			_cut_stone(k, Vector3(0, y + course[0] * 0.5, s * (SPAN + course[2] * 0.5)), Vector3(course[1], course[0] + 0.01, course[2]))
			y += course[0]
	const STONES := 11
	for i in STONES:
		var a := PI * (i + 0.5) / STONES
		var key := 1.18 if i == STONES / 2 else 1.0  # the keystone
		var way := Vector2(cos(a) * (RISE + THICK * 0.5), sin(a) * (SPAN + THICK * 0.5)).normalized()  # square to the arch
		_cut_stone(k, Vector3(0, FOOT + sin(a) * (RISE + THICK * 0.5 * key), cos(a) * (SPAN + THICK * 0.5)),
			Vector3(0.36 * key, 0.196, THICK * key), -atan2(way.y, way.x))
	k.use(Kit.IRON)
	for z: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
		var top := FOOT + RISE * sqrt(1.0 - pow(z / SPAN, 2.0)) + 0.03
		k.rod(Vector3(0, top, z), Vector3(0, 0.97, z), 0.017, 0.017, 6)
		k.rod(Vector3(0, 0.97, z), Vector3(0, 0.9, z), 0.022, 0.0, 6)
	k.beam(Vector3(0, 1.0, -0.4), Vector3(0, 1.0, 0.4), 0.022)


## A stone hewn square, of the same rock as the walls. turn: about the X axis.
static func _cut_stone(k: Kit, at: Vector3, size: Vector3, turn := 0.0) -> void:
	k.use([Stonework.STONES[k.rng.randi() % (Stonework.STONES.size() - 1)], 0.05, 0.92, -2.0])
	var odd := func(much: float) -> float: return k.rng.randf_range(-much, much)
	k.box(size * Vector3(1.0 + odd.call(0.05), 1.0, 1.0), at + Vector3(odd.call(0.012), 0, 0),
		Vector3(turn + odd.call(0.02), odd.call(0.03), odd.call(0.02)), 0.045)


## Scaffolding round a building that is going up: w by d tiles from the origin's, h high.
static func scaffold(w: int, d: int, h: float) -> Node3D:
	return _copy("scaffold%d.%d.%.2f" % [w, d, h], _scaffold.bind(w, d, h))


static func _scaffold(k: Kit, _marks: Kit, _root: Node3D, w: int, d: int, h: float) -> void:
	var a := Vector2(-0.47, -0.47)
	var b := Vector2(w - 0.53, d - 0.53)
	var posts: Array[Vector2] = []
	for x in w + 1:
		for z in d + 1:
			if x in [0, w] or z in [0, d]:
				posts.append(Vector2(lerpf(a.x, b.x, x / float(w)), lerpf(a.y, b.y, z / float(d))))
	k.use(Kit.PALE_OAK)
	for p in posts:
		k.rod(Vector3(p.x, 0, p.y), Vector3(p.x + k.rng.randf_range(-0.02, 0.02), h * k.rng.randf_range(1.0, 1.14), p.y + k.rng.randf_range(-0.02, 0.02)), 0.026, 0.021, 7)
	var corners := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	for lift in maxi(roundi(h / 0.55), 1):
		var y := h * (lift + 1.0) / maxi(roundi(h / 0.55), 1) - 0.08
		for i in 4:
			var p: Vector2 = corners[i]
			var q: Vector2 = corners[(i + 1) % 4]
			k.use(Kit.PALE_OAK).rod(Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), 0.02, -1.0, 6)
			var low := y - h / maxi(roundi(h / 0.55), 1) + 0.04
			k.use(Kit.OAK).rod(Vector3(p.x, low, p.y), Vector3(lerpf(p.x, q.x, 1.0 / maxf(p.distance_to(q), 1.0)), y, lerpf(p.y, q.y, 1.0 / maxf(p.distance_to(q), 1.0))), 0.016, -1.0, 6)
			var mid := (a + b) * 0.5  # a walkway of planks just inside
			var n := (Vector2(q.y - p.y, p.x - q.x)).normalized()
			if n.dot(mid - p) < 0.0:
				n = -n
			if i % 2 == lift % 2:
				for s in 2:
					k.use(Kit.PALE_OAK).beam(Vector3(p.x + n.x * (0.05 + s * 0.085), y + 0.03, p.y + n.y * (0.05 + s * 0.085)), Vector3(q.x + n.x * (0.05 + s * 0.085), y + 0.03, q.y + n.y * (0.05 + s * 0.085)), 0.08, 0.022, 0.008)
	k.use(Kit.ROPE)
	for p in posts:
		k.at = Transform3D(Basis(), Vector3(p.x, 0, p.y))
		k.hoop(h - 0.08, 0.026, 0.012, 1.6)
	k.at = Transform3D.IDENTITY
