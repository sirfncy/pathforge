extends SceneTree
## Bakes the monsters (bodies.gd, later_bodies.gd) into assets/monsters. Run it after changing one:
##   tools/unseen.py --path . --script tools/beasts/bake.gd [-- hound golem …]
## With DRAFT=1 in the environment it is quick and coarse, for a first look.

const Sculptor := preload("res://tools/beasts/sculptor.gd")
const Bodies := preload("res://tools/beasts/later_bodies.gd")
const FACES := 11000  ## the finest version of a monster has at most about this many

var _made := {}


func _initialize() -> void:
	var kinds: Array = Array(OS.get_cmdline_user_args())
	if kinds.is_empty():
		kinds = Beast.KINDS
	var t0 := Time.get_ticks_msec()
	for kind: String in kinds:
		_made[kind] = Bodies.make(kind)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var made: Dictionary = _made[kinds[i]]
		made.arrays = (made.s as Sculptor).arrays(made.cell * (1.6 if OS.has_environment("DRAFT") else 1.0)), kinds.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for kind: String in kinds:
		var made: Dictionary = _made[kind]
		var s: Sculptor = made.s
		var beast := Beast.new()
		beast.mesh = _thin(made.arrays)
		for j in s.joints:
			beast.pivots.append(Vector4(j.pivot.x, j.pivot.y, j.pivot.z, j.parent))
			beast.swings.append(Vector4(j.axis.x, j.axis.y, j.axis.z, j.amp))
			beast.beats.append(Vector4(j.phase, j.cycles, j.lift, j.limp))
		beast.gait = made.gait
		beast.step = made.step
		beast.height = made.height
		beast.fly = made.get("fly", 0.0)
		beast.eyes = s.eyes
		while beast.eyes.size() < 4:  # nowhere on the body
			beast.eyes.append(Vector4(0, -9, 0, 0.01) if beast.eyes.size() % 2 == 0 else Vector4(1, 0, 0, 0.01))
		beast.death = made.get("death", beast.death)
		beast.grain = made.get("grain", beast.grain)
		beast.relief = made.get("relief", beast.relief)
		beast.face = made.face
		beast.face_size = made.size
		beast.face_from = made.get("from", beast.face_from)
		var faces := beast.mesh.surface_get_array_index_len(0) / 3
		var error := ResourceSaver.save(beast, "res://assets/monsters/%s.res" % kind, ResourceSaver.FLAG_COMPRESS)
		print("%s: %s, %d joints, %d of %d faces, %s" % [kind, error_string(error), s.joints.size(), faces,
			made.arrays[Mesh.ARRAY_INDEX].size() / 3, beast.mesh.get_aabb().size.snappedf(0.01)])
	print("baked in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()


## Fewer faces where the body is flat, and coarser versions for a distance.
func _thin(arrays: Array) -> ArrayMesh:
	arrays[Mesh.ARRAY_INDEX] = _no_crumbs(arrays[Mesh.ARRAY_INDEX], arrays[Mesh.ARRAY_VERTEX].size())
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(25.0, 60.0, [])
	var best: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var coarser := {}
	for i in im.get_surface_lod_count(0):
		var faces := im.get_surface_lod_indices(0, i)
		if best.size() / 3 > FACES:
			best = faces
		elif faces.size() / 3 > 300:
			coarser[im.get_surface_lod_size(0, i)] = faces
	# Only the vertices that are still in use.
	var place := {}
	var kept := PackedInt32Array()
	var renumber := func(faces: PackedInt32Array) -> PackedInt32Array:
		var out := PackedInt32Array()
		for v in faces:
			if not place.has(v):
				place[v] = kept.size()
				kept.append(v)
			out.append(place[v])
		return out
	var thin := arrays.duplicate()
	thin[Mesh.ARRAY_INDEX] = renumber.call(best)
	for size in coarser:
		coarser[size] = renumber.call(coarser[size])
	for a in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var old = arrays[a]
		var new = old.duplicate()
		new.resize(kept.size())
		for i in kept.size():
			new[i] = old[kept[i]]
		thin[a] = new
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, thin, [], coarser)
	return mesh


## Without the specks that float free where a point ran out too thin for the net.
func _no_crumbs(faces: PackedInt32Array, count: int) -> PackedInt32Array:
	var root := PackedInt32Array(range(count))
	var find := func(v: int) -> int:
		while root[v] != v:
			root[v] = root[root[v]]
			v = root[v]
		return v
	for i in range(0, faces.size(), 3):
		var a: int = find.call(faces[i])
		root[find.call(faces[i + 1])] = a
		root[find.call(faces[i + 2])] = a
	var size := {}
	for i in range(0, faces.size(), 3):
		var r: int = find.call(faces[i])
		size[r] = size.get(r, 0) + 1
	var out := PackedInt32Array()
	for i in range(0, faces.size(), 3):
		if size[find.call(faces[i])] >= 40:
			for k in 3:
				out.append(faces[i + k])
	return out
