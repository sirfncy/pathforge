class_name Models
extends RefCounted
## What lies about in the land: rocks, crystals, logs, mushrooms, reeds and water lilies, all
## made here from soft, uneven shapes. (Trees: see Foliage. Walls: see Stonework.)

## Release the cached scenes (called when the game exits, so nothing leaks).
static func clear_cache() -> void:
	_boulders.clear()
	_crags.clear()
	_globes.clear()
	Foliage.clear_cache()
	Towers.clear_cache()
	Buildings.clear_cache()
	Kit.clear_cache()
	MeshBake.clear_cache()
	Beast.clear_cache()


## Apply an overlay (e.g. a dark tint) over all surfaces, or remove it with null.
static func overlay(node: Node, mat: Material) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).material_overlay = mat


## Something of the landscape by its name ("pine3", "crag0", "reeds1") as one mesh.
static func scenery(model: String) -> Mesh:
	var kind := model.rstrip("0123456789")
	var number := model.to_int()
	match kind:
		"crag":
			if not _crags.has(number):  # many, and most of them small in the picture
				_crags[number] = MeshBake.with_coarser(Kit.kept(model, _crag.bind(number)))
			return _crags[number]
		"reeds": return Kit.kept(model, _reeds)
		"lilies": return Kit.kept(model, _lilies)
	return Foliage.mesh_of(kind, number)


static var _crags := {}   ## number -> mesh
static var _globes := {}  ## detail -> [points, triangles]


## A ball of even triangles (a cube blown up): its points, one unit from the middle, and triangles.
static func globe(detail: int) -> Array:
	if not _globes.has(detail):
		var points := PackedVector3Array()
		var idx := PackedInt32Array()
		for face in 6:
			var ax := face % 3
			for j in detail + 1:
				for i in detail + 1:
					var u := Vector3.ZERO
					u[ax] = 1.0 if face < 3 else -1.0
					u[(ax + 1) % 3] = tan((i * 2.0 / detail - 1.0) * PI / 4.0)
					u[(ax + 2) % 3] = tan((j * 2.0 / detail - 1.0) * PI / 4.0)
					points.append(u.normalized())
					if i > 0 and j > 0:
						var k := points.size() - 1
						MeshBake.quad(idx, points, points, k, k - 1, k - detail - 2, k - detail - 1)
		_globes[detail] = [points, idx]
	return _globes[detail]


static var _boulders := {}  ## (kind, detail) -> [points, normals, triangles, shades]


## A rock about one unit in radius: a ball broken off along eleven planes, its edges worn round.
## kind picks one of eight shapes. Every side has a shade of its own and the edges are lighter.
static func boulder(kind: int, detail: int) -> Array:
	var key := Vector2i(kind, detail)
	if _boulders.has(key):
		return _boulders[key]
	const SIDES := 11
	var sharp := 9.0 if detail < 4 else 16.0  # a small one has too few points for clear edges
	var rng := RandomNumberGenerator.new()
	rng.seed = kind + 401
	var planes := PackedVector3Array()  # each normal, divided by the plane's distance from the middle
	var tones := PackedFloat32Array()
	for i in SIDES:
		var up := 1.0 - (i + 0.5) * 2.0 / SIDES
		var way := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(1.0 - up * up) + Vector3(0, up, 0)
		way += Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.7
		planes.append(way.normalized() / rng.randf_range(0.7, 0.98))
		tones.append(rng.randf_range(0.92, 1.05))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var shade := PackedFloat32Array()
	for u: Vector3 in globe(detail)[0]:
		var sum := pow(0.84, sharp + 1.0)  # no corner reaches far out of the ball
		var slope := u * sum
		var most := 0.0
		var tone := sum
		for i in SIDES:
			var d := maxf(u.dot(planes[i]), 0.0)
			var e := pow(d, sharp)
			slope += planes[i] * e
			sum += e * d
			most = maxf(most, e * d)
			tone += e * d * tones[i]
		v.append(u * pow(sum, -1.0 / (sharp + 1.0)))
		n.append(slope.normalized())
		shade.append(pow(tone / sum * (1.0 + 0.2 * (1.0 - smoothstep(0.45, 0.9, most / sum))), 2.2))
	_boulders[key] = [v, n, globe(detail)[1], shade]
	return _boulders[key]


const CRAGS := 8  ## different crags


## A crag that fills a tile: a few big rocks leaning on each other, with moss on them.
static func _crag(k: Kit, kind: int) -> void:
	k.use([[Color(0.43, 0.43, 0.43), Color(0.4, 0.41, 0.425), Color(0.44, 0.425, 0.4)][kind % 3], 0.14, 0.85, -2.0])
	var tall := k.rng.randf_range(0.42, 0.72) if kind % 4 else 0.95
	k.rock(Vector3(0, tall * 0.55, 0), Vector3(0.42, tall, 0.38), _tilt(k), 8)
	var a := k.rng.randf() * TAU
	for i in 3:
		a += k.rng.randf_range(1.7, 2.4)
		var r := k.rng.randf_range(0.2, 0.32)
		k.rock(Kit.round_at(a, 0.36, r * 0.5), Vector3(r, r * k.rng.randf_range(0.8, 1.4), r), _tilt(k), 6)


static func _tilt(k: Kit) -> Vector3:
	return Vector3(k.rng.randf_range(-0.25, 0.25), k.rng.randf() * TAU, k.rng.randf_range(-0.25, 0.25))


## Boulders lying together on a tile (the ore nodes, the rim of a mine), with lumps of ore
## breaking out of them, or crystals growing up between them.
static func rocks(kind: int, color: Color, ore := false, crystals := []) -> Node3D:
	kind %= 6
	var root := Node3D.new()
	Kit.show(Kit.kept("rocks%d%s%s%s" % [kind, color, ore, crystals], func(k: Kit) -> void:
		k.rng.seed = kind + 91
		for i in 4 if crystals.is_empty() else 3:
			var r := k.rng.randf_range(0.27, 0.34) if i == 0 else k.rng.randf_range(0.17, 0.24)
			var mid := Kit.round_at(i * 2.1 + k.rng.randf(), 0.04 if i == 0 else k.rng.randf_range(0.28, 0.36), r * 0.45)
			k.use([color, 0.14, 0.85, -1.0]).rock(mid, Vector3(r, r * k.rng.randf_range(0.85, 1.15), r), _tilt(k), 4)
			for j in 7 if ore else 0:  # rusty all over, with a glint of iron here and there
				var way := Kit.round_at(j * 2.4 + k.rng.randf(), 1.0, k.rng.randf_range(0.2, 1.3)).normalized()
				var lump := r * k.rng.randf_range(0.2, 0.42)
				k.use([Color(0.43, 0.41, 0.4), 0.1, 0.32, 0.6] if j % 3 == 2 else [Color(0.33, 0.225, 0.17), 0.2, 0.95, -1.0])
				k.rock(mid + way * r * 0.84, Vector3(lump, lump * 0.8, lump), _tilt(k))
		if crystals.is_empty():
			return
		k.use(crystals, 0.62)
		for vein: Array in [[0.06, 0.12, 0.5], [0.3, 0.0, 0.32]]:  # how far out, how high, how big
			var root_at := Kit.round_at(k.rng.randf() * TAU, vein[0], vein[1])
			var turn := k.rng.randf() * TAU
			for c: Array in [[0.0, 0.0, 1.0, 0.24], [0.22, 0.5, 0.7, 0.17], [0.22, 0.5, 0.62, 0.16], [0.22, 0.5, 0.55, 0.15], [0.18, 0.45, 0.42, 0.12]]:
				turn += 1.35
				var out := Kit.round_at(turn, 1.0, 0)
				k.crystal(root_at + out * c[0] * vein[2], root_at + (out * (c[0] + c[1] * c[2]) + Vector3(0, c[2] * 1.45, 0)) * vein[2], c[3] * vein[2])), root)
	return root


## Reeds at a shore, some with brown heads.
static func _reeds(k: Kit) -> void:
	k.use(Kit.REED).grass(Vector3.ZERO, 0.42, 13, 0.016, 0.4)
	k.grass(Vector3(0.13, 0, 0.07), 0.3, 8, 0.015, 0.5)
	for i in 3:
		var foot := Kit.round_at(i * 2.2 + k.rng.randf(), 0.06, 0)
		var top := foot * 2.2 + Vector3(0, k.rng.randf_range(0.36, 0.5), 0)
		k.use(Kit.REED, 0.8).rod(foot, top, 0.007, 0.006, 4)
		k.use([Color(0.33, 0.21, 0.13), 0.1, 1.0]).rod(top - Vector3(0, 0.1, 0), top, 0.019, 0.017, 6)


## Water lilies: a few round leaves with a slit, lying on the water, and perhaps a flower.
static func _lilies(k: Kit) -> void:
	for i in 5:
		var mid := Kit.round_at(i * 2.4 + k.rng.randf(), [0.0, 0.2, 0.22, 0.3, 0.36][i] * k.rng.randf_range(0.85, 1.1), 0.018 + i * 0.002)
		var r := k.rng.randf_range(0.075, 0.125)
		var slit := k.rng.randf() * TAU
		k.use([Color(0.25, 0.36, 0.19), 0.14, 0.55]).disc(mid, r, slit, 0.35)
		if i == 1:  # petals round a yellow heart
			for ring: Array in [[7, 0.055, 0.25], [5, 0.035, 0.7]]:
				for j: int in ring[0]:
					var out := Kit.round_at(TAU * j / ring[0], 1.0, ring[2])
					k.use([Color(0.86, 0.8, 0.78), 0.04, 0.8]).ball(mid + out * ring[1] * 0.7 + Vector3(0, 0.012, 0), Vector3(0.017, 0.008, 0.032), Vector3(-ring[2] * 0.7, TAU * j / ring[0], 0), 6)
			k.use([Color(0.72, 0.56, 0.2), 0.0, 0.9]).ball(mid + Vector3(0, 0.03, 0), Vector3(0.014, 0.012, 0.014), Vector3.ZERO, 6)


## A few logs left in the copse where wood is cut, or the stump of a tree.
static func felled(kind: int) -> Node3D:
	var root := Node3D.new()
	Kit.show(Kit.kept("felled%d" % (kind % 4), func(k: Kit) -> void:
		if kind % 2 == 0:
			for q: Vector2 in [Vector2(0.055, -0.065), Vector2(0.055, 0.065), Vector2(0.155, 0.0)]:
				k.log_of_wood(Vector3(-0.2, q.x, q.y), Vector3(0.2, q.x, q.y), 0.063)
			return
		k.use(Kit.BARK).turned([[0.17, -0.02], [0.115, 0.05], [0.1, 0.13], [0, 0.13]])
		k.use(Kit.WOOD_END).turned([[0.085, 0.12], [0.085, 0.137], [0, 0.137]])
		for i in 4:
			var out := Kit.round_at(i * 1.6 + 0.4, 1.0, 0)
			k.use(Kit.BARK).tube([out * 0.08 + Vector3(0, 0.05, 0), out * 0.17 + Vector3(0, 0.02, 0), out * 0.26 - Vector3(0, 0.03, 0)], [0.04, 0.03, 0.012], 6)
		k.log_of_wood(Vector3(0.12, 0.05, -0.14), Vector3(0.3, 0.05, 0.12), 0.05)), root)
	return root


## A ring of small mushrooms.
static func mushrooms(kind: int) -> Node3D:
	var root := Node3D.new()
	Kit.show(Kit.kept("mushrooms%d" % (kind % 2), func(k: Kit) -> void:
		for i in 5:
			var foot := Kit.round_at(TAU * i / 5.0 + k.rng.randf_range(-0.4, 0.4), k.rng.randf_range(0.05, 0.14), 0)
			var high := k.rng.randf_range(0.05, 0.12)
			var top := foot + Vector3(k.rng.randf_range(-0.02, 0.02), high, k.rng.randf_range(-0.02, 0.02))
			k.use([Color(0.72, 0.66, 0.55), 0.05, 0.9]).rod(foot, top, 0.018, 0.013, 7)
			var wide := high * k.rng.randf_range(0.42, 0.55)
			k.use([Color(0.52, 0.2, 0.14) if kind % 2 == 0 else Color(0.5, 0.36, 0.2), 0.12, 0.7]).turned([[wide, high - 0.012], [wide * 0.92, high + wide * 0.25], [wide * 0.5, high + wide * 0.62], [0, high + wide * 0.72]], 0, Vector3(top.x, 0, top.z), Vector3.ZERO, 0.006)), root)
	return root


## Three rounded stones lying together.
static func pebbles(kind: int) -> Node3D:
	var root := Node3D.new()
	Kit.show(Kit.kept("pebbles%d" % (kind % 6), func(k: Kit) -> void:
		for i in 3:
			var r := k.rng.randf_range(0.05, 0.09) * (1.3 if i == 0 else 0.8)
			k.use([Color(0.49, 0.475, 0.445), 0.2, 0.85, -1.0])
			k.rock(Kit.round_at(i * 2.3 + k.rng.randf(), 0.0 if i == 0 else 0.12, 0.02), Vector3(r * 1.15, r * 0.7, r * 0.95))), root)
	return root
