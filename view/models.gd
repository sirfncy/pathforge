class_name Models
extends RefCounted
## What lies about in the land – rocks, crystals, logs, mushrooms – and the walls that are built
## of its stones. All of it is made here, from soft, uneven shapes. (Trees: see Foliage.)

## Release the cached scenes (called when the game exits, so nothing leaks).
static func clear_cache() -> void:
	_crystals.clear()
	_scenery.clear()
	_boulders.clear()
	for made: Node in _walls.values():
		made.free()
	_walls.clear()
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


static var _scenery := {}


## A tree, bush or rock of the landscape by its name ("pine3", "crag0") as one mesh.
static func scenery(model: String) -> Mesh:
	var kind := model.rstrip("0123456789")
	if kind != "crag":
		return Foliage.mesh_of(kind, model.to_int())
	if not _scenery.has(model):
		var n := crag(model.to_int())
		MeshBake.flatten(n)
		_scenery[model] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _scenery[model]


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


static var _boulders := {}  ## (kind, detail) -> mesh


## A rounded rock about one unit in radius: a ball cut by fourteen planes that melt softly into
## each other where they meet. kind picks one of eight shapes. Moss grows on crags and walls, not
## on ore.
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
	for u: Vector3 in globe(detail)[0]:
		var sum := 0.0
		var slope := Vector3.ZERO
		for p in planes:
			var d := maxf(u.dot(p), 0.0)
			var e := pow(d, 8.0)
			slope += p * e
			sum += e * d
		v.append(u * pow(sum, -1.0 / 9.0))
		n.append(slope.normalized())
	var mesh := _mesh_of(v, n, globe(detail)[1])
	mesh.set_meta("rock", -2.0 if detail > 4 or detail == 3 else -1.0)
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
	var color: Color = [Color(0.43, 0.43, 0.43), Color(0.4, 0.41, 0.425), Color(0.44, 0.425, 0.4)][kind % 3]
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
	_field_stone(root, Vector3(0.62, 0.2, 0.62), Vector3(0, 0.72, 0), 0.0, rng)  # a flat one on top
	if has_bowl(mask):
		_brazier(root, Vector3(0, 0.79, 0))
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


## A hewn stone, for piers: the same rock as the others.
static func _stone(root: Node3D, size: Vector3, at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var box := _box(size.snappedf(0.01))
	box.set_meta("edge", 0.075)
	box.set_meta("rock", -2.0)
	var s := _part(root, box, _flat_mat(WALL_STONES[rng.randi() % WALL_STONES.size()]), at)
	s.rotation = Vector3(rng.randf_range(-0.05, 0.05), yaw + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03))


## An iron bowl with a small fire in it.
static func _brazier(root: Node3D, at: Vector3) -> void:
	var iron := _flat_mat(Color(0.16, 0.145, 0.14))
	_part(root, _rod(0.05, 0.08, 0.05), iron, at + Vector3(0, 0.025, 0))
	_part(root, _rod(0.13, 0.07, 0.07), iron, at + Vector3(0, 0.08, 0))
	for flame in [[0.11, 0.05, Color(0.75, 0.08, 0.01), Vector3(0, 0.12, 0)], [0.075, 0.19, Color(0.95, 0.2, 0.012), Vector3(0.015, 0.18, 0)],
			[0.04, 0.15, Color(1.0, 0.4, 0.03), Vector3(-0.02, 0.21, 0.03)]]:
		var fire := _flat_mat(flame[2])  # no brighter than this, or it turns white in the sun
		fire.roughness = 0.7
		fire.emission_enabled = true
		fire.emission = flame[2]
		fire.emission_energy_multiplier = 0.8
		_part(root, _rod(0.0, flame[0], flame[1]), fire, at + flame[3])

