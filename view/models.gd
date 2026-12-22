class_name Models
extends RefCounted
## What grows and lies about in the land – trees, bushes, stones, crystals – and the walls that
## are built of its stones. All of it is made here, from soft, uneven shapes.

## Release the cached scenes (called when the game exits, so nothing leaks).
static func clear_cache() -> void:
	_crystals.clear()
	_scenery.clear()
	_boulders.clear()
	for made: Node in _walls.values():
		made.free()
	_walls.clear()
	Towers.clear_cache()
	Buildings.clear_cache()
	Kit.clear_cache()
	MeshBake.clear_cache()
	Beast.clear_cache()


const BARK := Color(0.36, 0.23, 0.13)
## Apply an overlay (e.g. a dark tint) over all surfaces, or remove it with null.
static func overlay(node: Node, mat: Material) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).material_overlay = mat


## A cluster of six-sided crystals with pointed tips, leaning out from a common root, like a
## real mineral vein. Fits in about `size` (radius) and is made as one mesh with one material.
static func crystal_cluster_mesh(color: Color, size: float, glow := 1.4) -> ArrayMesh:
	var key := [color, size, glow]
	if not _crystals.has(key):
		_crystals[key] = _crystal_cluster(color, size, glow)
	return _crystals[key]


static var _crystals := {}


static func _crystal_cluster(color: Color, size: float, glow: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [x, z, lean x, lean z, height, radius] for each crystal, the tallest in the middle.
	var shards := [[0.0, 0.0, 0.0, 0.0, 1.0, 0.24], [0.22, 0.08, 0.5, 0.15, 0.7, 0.17],
		[-0.2, 0.12, -0.45, 0.25, 0.62, 0.16], [0.05, -0.22, 0.1, -0.5, 0.55, 0.15],
		[-0.12, -0.15, -0.3, -0.35, 0.42, 0.12]]
	for sh in shards:
		var h: float = sh[4] * size * 1.6
		var r: float = sh[5] * size
		var prism := CylinderMesh.new()
		prism.top_radius = r
		prism.bottom_radius = r * 0.85
		prism.height = h * 0.72
		prism.radial_segments = 6
		prism.rings = 1
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = r
		tip.height = h * 0.28
		tip.radial_segments = 6
		tip.rings = 1
		var lean := Basis(Vector3(sh[3], 0, -sh[2]).normalized() if absf(sh[2]) + absf(sh[3]) > 0 else Vector3.RIGHT,
			Vector2(sh[2], sh[3]).length() * 0.9)
		var base := Vector3(sh[0], 0, sh[1]) * size
		st.append_from(prism, 0, Transform3D(lean, base + lean * Vector3(0, h * 0.36, 0)))
		st.append_from(tip, 0, Transform3D(lean, base + lean * Vector3(0, h * 0.86, 0)))
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = glow
	mat.roughness = 0.12
	mat.metallic_specular = 1.0
	mesh.surface_set_material(0, mat)
	return mesh


static func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _rod(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	return m


static func _sphere_mesh(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 5
	return m


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Fence: wooden panels along the axes that have neighboring fences.
## mask: bit 0 = neighbor along x, bit 1 = neighbor along z.
static var _scenery := {}


## A tree, rock or bush of the landscape as one mesh, in the game's own greens and greys.
static func scenery(model: String) -> Mesh:
	if not _scenery.has(model):
		var n: Node3D
		if model.begins_with("shrub"):
			n = shrub(model.to_int())
		elif model.begins_with("tree"):
			n = tree(model.to_int())
		elif model.begins_with("pine"):
			n = pine(model.to_int())
		else:
			n = crag(model.to_int())
		MeshBake.flatten(n)
		_scenery[model] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _scenery[model]


const LEAF_GREENS := [Color(0.31, 0.43, 0.2), Color(0.26, 0.385, 0.185), Color(0.36, 0.45, 0.215)]


## A round little bush: a few soft balls of leaves. kind picks one of a handful of shapes.
static func shrub(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % 6 + 11
	var leaf := _flat_mat(LEAF_GREENS[kind % 3])
	leaf.roughness = 1.0
	for i in 5:
		var r := rng.randf_range(0.09, 0.15) * (1.25 if i == 0 else 1.0)
		var ball := _sphere_mesh(r)
		ball.radial_segments = 12
		ball.set_meta("leafy", 0.5)
		var a := i * 1.7 + rng.randf()
		var out := 0.0 if i == 0 else rng.randf_range(0.1, 0.16)
		_part(root, ball, leaf, Vector3(sin(a) * out, r * (0.95 if i == 0 else 0.6), cos(a) * out)).scale = Vector3(1, 0.88, 1)
	return root


static var _globes := {}  ## detail -> [points, triangles]


## A ball of even triangles (a cube blown up): its points, one unit from the middle, and triangles.
static func _globe(detail: int) -> Array:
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


static func _mesh_of(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, cols = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


const TREES := 6  ## different leafy trees
const PINES := 5  ## different firs
const PINE_GREEN := Color(0.185, 0.33, 0.185)


## A leafy tree: a crown of overlapping balls of leaves on a short, leaning trunk.
static func tree(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % TREES + 211
	var height := rng.randf_range(0.4, 0.62)
	var top := Vector3(rng.randf_range(-0.09, 0.09), height, rng.randf_range(-0.09, 0.09))
	var trunk := _part(root, _rod(0.045, 0.08, height + 0.12), _flat_mat(BARK), top * 0.5)
	trunk.basis = Basis(Quaternion(Vector3.UP, top.normalized()))
	var wide := rng.randf_range(0.3, 0.37)
	var tall := rng.randf_range(0.7, 1.15)  # round crowns and high ones
	var balls: Array[Vector4] = [Vector4(top.x, height + wide * 0.8, top.z, wide)]
	var around := 5 + kind % 2
	var a := rng.randf() * TAU
	for i in around:
		a += TAU / around * rng.randf_range(0.85, 1.15)
		var out := wide * rng.randf_range(0.62, 0.88)
		balls.append(Vector4(top.x + cos(a) * out, height + wide * rng.randf_range(0.2, 0.75) * tall, top.z + sin(a) * out,
			wide * rng.randf_range(0.52, 0.72)))
	balls.append(Vector4(top.x + cos(a) * wide * 0.25, height + wide * (0.8 + tall * 0.75), top.z + sin(a) * wide * 0.25, wide * 0.66))
	var leaf := _flat_mat([Color(0.28, 0.4, 0.18), Color(0.235, 0.36, 0.17), Color(0.325, 0.415, 0.185)][kind % 3])
	leaf.roughness = 1.0
	_part(root, _crown_mesh(balls, kind), leaf, Vector3.ZERO)
	return root


## Balls of leaves (middle and radius) as one crown: what lies inside another ball is left out,
## it is dark in the folds between them, and the light falls on the crown as a whole.
static func _crown_mesh(balls: Array[Vector4], kind: int) -> ArrayMesh:
	var mid := Vector3.ZERO
	var low := INF
	var high := -INF
	for b in balls:
		mid += Vector3(b.x, b.y, b.z) / balls.size()
		low = minf(low, b.y - b.w)
		high = maxf(high, b.y + b.w)
	var globe := _globe(4)
	var points: PackedVector3Array = globe[0]
	var tris: PackedInt32Array = globe[1]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for b in balls:
		var first := v.size()
		var out := PackedByteArray()  # which points of this ball lie outside the others
		for u in points:
			var bump := 1.0 + 0.09 * sin(u.x * 7.0 + kind + b.x * 9.0) * sin(u.y * 6.0 + kind * 2.0) * sin(u.z * 7.0 + b.z * 9.0)
			var p := Vector3(b.x, b.y, b.z) + u * b.w * bump
			var free := 9.0  # how far out of the nearest other ball, in its radii
			for o in balls:
				if o != b:
					free = minf(free, p.distance_to(Vector3(o.x, o.y, o.z)) / o.w - 1.0)
			out.append(1 if free > -0.04 else 0)
			var up := (p.y - low) / (high - low)
			v.append(p)
			n.append(u.lerp((p - mid).normalized(), 0.5).normalized())
			cols.append(Color(0.8 * lerpf(0.66, 1.16, up) * lerpf(0.62, 1.0, smoothstep(-0.1, 0.3, free)), 1.0, lerpf(0.25, 0.75, up)))
		for t in range(0, tris.size(), 3):
			if out[tris[t]] + out[tris[t + 1]] + out[tris[t + 2]] > 0:
				idx.append_array([first + tris[t], first + tris[t + 1], first + tris[t + 2]])
	var mesh := _mesh_of(v, n, idx, cols)
	mesh.set_meta("nature", true)
	return mesh


## A fir: skirts of drooping branches with ragged rims, each a little smaller than the one below.
static func pine(kind: int, green := PINE_GREEN) -> Node3D:
	const AROUND := 20
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % PINES + 307
	_part(root, _rod(0.04, 0.065, 0.36), _flat_mat(BARK), Vector3(0, 0.14, 0))
	var tiers := 4 + kind % 2
	var tall := rng.randf_range(1.2, 1.6)
	var wide := rng.randf_range(0.31, 0.38)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for t in tiers:
		var f := float(t) / tiers
		var r := wide * (1.0 - f * 0.74)
		var rim := 0.2 + (tall - 0.2) * f * 0.88
		var top := minf(rim + (tall - 0.2) / tiers * 1.6, tall)
		var turn := rng.randf() * TAU
		var branches := 4 + rng.randi() % 2
		var under := 0.62 if t < tiers - 1 else 1.0  # in the shade of the skirt above
		# from the tip out over the rim and in under the skirt: [width, height, ragged, shade]
		for ring in [[0.0, 1.0, 0.0, under], [0.38, 0.58, 0.0, under], [0.76, 0.22, 0.5, 0.98], [1.0, 0.0, 1.0, 1.16], [0.84, 0.0, 1.0, 0.5]]:
			for i in AROUND + 1:
				var a := TAU * i / AROUND
				var tuft := sin(a * branches + turn)
				var out: float = r * ring[0] * (1.0 + 0.13 * tuft * ring[2])
				v.append(Vector3(cos(a) * out, lerpf(rim, top, ring[1]) - 0.035 * tuft * ring[2], sin(a) * out))
				n.append(Vector3(cos(a), 0.75, sin(a)).normalized())
				cols.append(Color(0.8 * ring[3] * lerpf(0.82, 1.12, f), 1.0, lerpf(0.15, 0.7, f)))
				var k := v.size() - 1
				if ring[1] < 1.0 and i > 0:
					MeshBake.quad(idx, v, n, k, k - 1, k - AROUND - 2, k - AROUND - 1)
	var mesh := _mesh_of(v, n, idx, cols)
	mesh.set_meta("nature", true)
	var needles := _flat_mat(green)
	needles.roughness = 1.0
	_part(root, mesh, needles, Vector3.ZERO)
	return root


static var _boulders := {}  ## (kind, detail) -> mesh


## A rounded rock about one unit in radius: a ball cut by fourteen planes that melt softly into
## each other where they meet. kind picks one of eight shapes; the finer ones grow moss on top.
static func boulder_mesh(kind: int, detail := 4) -> ArrayMesh:
	var key := Vector2i(kind % 8, detail)
	if _boulders.has(key):
		return _boulders[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = key.x + 401
	var planes := PackedVector3Array()  # each normal, divided by the plane's distance from the middle
	for i in 14:
		var up := 1.0 - (i + 0.5) / 7.0
		var way := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(1.0 - up * up) + Vector3(0, up, 0)
		way += Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.6
		planes.append(way.normalized() / rng.randf_range(0.76, 1.0))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for u: Vector3 in _globe(detail)[0]:
		var sum := 0.0
		var slope := Vector3.ZERO
		for p in planes:
			var d := maxf(u.dot(p), 0.0)
			var e := pow(d, 8.0)
			slope += p * e
			sum += e * d
		v.append(u * pow(sum, -1.0 / 9.0))
		n.append(slope.normalized())
	var mesh := _mesh_of(v, n, _globe(detail)[1])
	mesh.set_meta("rock", detail > 4)
	_boulders[key] = mesh
	return mesh


static func _boulder(root: Node3D, rng: RandomNumberGenerator, detail: int, color: Color, at: Vector3, size: Vector3) -> void:
	var tone := 1.0 + (rng.randi() % 3 - 1) * 0.07
	var b := _part(root, boulder_mesh(rng.randi(), detail), _flat_mat(Color(color.r * tone, color.g * tone, color.b * tone)), at)
	b.basis = Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))) * Basis.from_scale(size)


## A crag that fills a tile: a few big rounded rocks leaning on each other.
static func crag(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % CRAGS + 57
	var color: Color = [Color(0.47, 0.45, 0.42), Color(0.43, 0.42, 0.42), Color(0.46, 0.42, 0.37)][kind % 3]
	var tall := rng.randf_range(0.42, 0.72) if kind % 4 else 0.95
	_boulder(root, rng, 6, color, Vector3(0, tall * 0.55, 0), Vector3(0.42, tall, 0.38))
	var a := rng.randf() * TAU
	for i in 3:
		a += rng.randf_range(1.7, 2.4)
		var r := rng.randf_range(0.2, 0.32)
		_boulder(root, rng, 5, color, Vector3(cos(a) * 0.36, r * 0.5, sin(a) * 0.36), Vector3(r, r * rng.randf_range(0.8, 1.4), r))
	return root


const CRAGS := 8  ## different crags


## Boulders lying together on a tile (the ore nodes, the rim of a mine), with knobs of ore
## bulging out of them if a colour for it is given.
static func rocks(kind: int, color: Color, ore := Color.TRANSPARENT, count := 4) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % 6 + 91
	for i in count:
		var r := rng.randf_range(0.27, 0.34) if i == 0 else rng.randf_range(0.17, 0.24)
		var a := i * 2.1 + rng.randf()
		var at := Vector3(cos(a), 0, sin(a)) * (0.04 if i == 0 else rng.randf_range(0.28, 0.36)) + Vector3(0, r * 0.45, 0)
		_boulder(root, rng, 4, color, at, Vector3(r, r * rng.randf_range(0.85, 1.15), r))
		if ore.a > 0.0:
			for k in 2:
				var way := Vector3(rng.randf_range(-0.8, 0.8), 0.8, rng.randf_range(-0.8, 0.8)).normalized()
				_boulder(root, rng, 3, ore, at + way * r * 0.82, Vector3.ONE * r * 0.36)
	return root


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


## Two or three rounded stones lying together.
static func pebbles(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % 6 + 23
	for i in 3:
		var stone := _sphere_mesh(rng.randf_range(0.05, 0.09) * (1.3 if i == 0 else 0.8))
		stone.radial_segments = 8
		var g := rng.randf_range(0.42, 0.56)
		var a := i * 2.3 + rng.randf()
		var s := _part(root, stone, _flat_mat(Color(g, g * 0.97, g * 0.91)), Vector3(sin(a), 0, cos(a)) * (0.0 if i == 0 else 0.12) + Vector3(0, 0.02, 0))
		s.scale = Vector3(1.15, 0.7, 0.95)
		s.rotation.y = rng.randf() * TAU
	return root


static var _walls := {}  ## mask -> finished wall, copied for every tile
const WALL_STONES := [Color(0.56, 0.49, 0.4), Color(0.49, 0.445, 0.39), Color(0.61, 0.54, 0.44), Color(0.47, 0.44, 0.41),
	Color(0.53, 0.46, 0.36), Color(0.58, 0.53, 0.46), Color(0.52, 0.48, 0.42), Color(0.47, 0.47, 0.33)]  ## the last one is mossy


## A tile of dry stone wall. mask: bit 0..3 = the wall goes on toward SimBuilding.DIRS[bit],
## 4..7 = toward the corner between two of them; the same bit + 8 = there it meets a tower, a
## rock or a shore, so it runs a little further. Corners and ends get a pier, ends a fire bowl.
## variant (0..3): the same wall out of other stones, so that a long one does not repeat itself.
static func fence(mask: int, variant := 0) -> Node3D:
	var key := Vector2i(mask, variant)
	if not _walls.has(key):
		_walls[key] = _build_wall(mask, variant)
		MeshBake.flatten(_walls[key])
	return _walls[key].duplicate()


static func _build_wall(mask: int, variant: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = mask + 3 + variant * 100003
	var ends: Array[Vector3] = []
	for bit in 8:
		if mask & (1 << bit):
			var d := Vector2(SimBuilding.DIRS[bit % 4])
			if bit >= 4:
				d += Vector2(SimBuilding.DIRS[(bit + 1) % 4])
			d *= 0.5
			if mask & (256 << bit):
				d += d.normalized() * 0.17
			ends.append(Vector3(d.x, 0, d.y))
	if ends.size() == 2 and ends[0].normalized().dot(ends[1].normalized()) < -0.99:
		_wall_run(root, ends[0], ends[1], rng)
		return root
	for e in ends:
		_wall_run(root, Vector3.ZERO, e, rng)
	for layer in 3:  # the pier: two stones across, then two along, a little narrower each time
		var wide := 0.5 - layer * 0.035
		for side in [-0.25, 0.25]:
			var at := Vector3(side * wide, [0.13, 0.38, 0.59][layer], 0)
			_stone(root, Vector3(wide * 0.5, [0.27, 0.25, 0.2][layer], wide), at if layer % 2 == 0 else Vector3(0, at.y, at.x),
				0.0 if layer % 2 == 0 else PI / 2.0, rng)
	_stone(root, Vector3(0.52, 0.1, 0.52), Vector3(0, 0.73, 0), 0.0, rng)
	if has_bowl(mask):
		_brazier(root, Vector3(0, 0.78, 0))
	return root


## A wall that ends here, or stands alone, carries a fire bowl.
static func has_bowl(mask: int) -> bool:
	var m := mask & 255
	return m & (m - 1) == 0


## Three courses of field stones, the last one flat; dark in the joints.
static func _wall_run(root: Node3D, from: Vector3, to: Vector3, rng: RandomNumberGenerator) -> void:
	var way := to - from
	var length := way.length()
	var dir := way / length
	var yaw := atan2(-dir.z, dir.x)
	var core := _part(root, _box(Vector3(length, 0.48, 0.24)), _flat_mat(Color(0.2, 0.175, 0.15)), (from + to) * 0.5 + Vector3(0, 0.24, 0))
	core.rotation.y = yaw
	for course in 3:
		var n := maxi(roundi(length / [0.29, 0.25, 0.32][course]), 1)
		var x := 0.0
		for i in n:
			var w := length - x if i == n - 1 else length / n * rng.randf_range(0.72, 1.28)
			if course == 1 and i == 0 and n > 1:
				w *= 0.55  # joints never on top of each other
			var size := Vector3(w * 1.14, [0.32, 0.28, 0.2][course], [0.47, 0.42, 0.49][course] * rng.randf_range(0.88, 1.08))
			_field_stone(root, size, from + dir * (x + w * 0.5) + Vector3(0, [0.12, 0.34, 0.51][course] + rng.randf_range(-0.02, 0.02), 0), yaw, rng)
			x += w


## A rounded stone as it was picked up from the field; no two lie quite the same way.
static func _field_stone(root: Node3D, size: Vector3, at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var s := _part(root, boulder_mesh(rng.randi(), 3), _flat_mat(WALL_STONES[rng.randi() % WALL_STONES.size()]), at)
	s.basis = Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw + rng.randf_range(-0.12, 0.12), rng.randf_range(-0.06, 0.06))) \
		* Basis.from_scale(size * 0.56) * Basis(Vector3.UP, (rng.randi() % 4) * PI / 2.0)


## A hewn stone, for piers and their caps.
static func _stone(root: Node3D, size: Vector3, at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var box := _box(size.snappedf(0.01))
	box.set_meta("edge", 0.075)
	var s := _part(root, box, _flat_mat(WALL_STONES[rng.randi() % WALL_STONES.size()]), at)
	s.rotation = Vector3(rng.randf_range(-0.05, 0.05), yaw + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03))


## An iron bowl with a small fire in it.
static func _brazier(root: Node3D, at: Vector3) -> void:
	var iron := _flat_mat(Color(0.16, 0.145, 0.14))
	_part(root, _rod(0.05, 0.08, 0.05), iron, at + Vector3(0, 0.025, 0))
	_part(root, _rod(0.13, 0.07, 0.07), iron, at + Vector3(0, 0.08, 0))
	for flame in [[0.095, 0.05, Color(1.0, 0.3, 0.06), Vector3(0, 0.12, 0)], [0.07, 0.17, Color(1.0, 0.42, 0.08), Vector3(0.015, 0.17, 0)],
			[0.04, 0.12, Color(1.0, 0.72, 0.25), Vector3(-0.02, 0.2, 0.03)]]:
		var fire := _flat_mat(flame[2])
		fire.emission_enabled = true
		fire.emission = flame[2]
		fire.emission_energy_multiplier = 2.4
		_part(root, _rod(0.0, flame[0], flame[1]), fire, at + flame[3])

