class_name MeshBake
extends RefCounted
## Merges the still parts of a building into one mesh, so that a tower of thirty parts costs one
## draw call and equal buildings are drawn together. They all share one paint: colours, roughness
## and glow are in the vertices (see Kit and view/shaders/soft.gdshader). Moving parts keep their
## own nodes. Here are also the soft shapes that everything is made of.

const SHADER := preload("res://view/shaders/soft.gdshader")
static var _material: ShaderMaterial
static var _merged := {}  ## [mesh, transform, mesh, transform, ...] -> ArrayMesh


static func clear_cache() -> void:
	_material = null
	_noise = null
	_merged.clear()


## The one material of everything baked.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("noise", soft_noise())
		_material.set_shader_parameter("close_by", preload("res://assets/land.png"))
	return _material


static var _noise: ImageTexture


## Soft seamless clouds, 0..1: gentle variation of colours, ragged edges, gusts of wind.
static func soft_noise() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.02
		n.fractal_octaves = 4
		var img := n.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


## Merge everything under root that never moves on its own. moving: nodes (as keys) that
## turn, bob or flicker; so do those marked "moves". What hangs under them is merged per node.
static func flatten(root: Node3D, moving := {}) -> void:
	var todo: Array[Node3D] = [root]
	while not todo.is_empty():
		var rigid: Node3D = todo.pop_back()
		var solid := []  # [mesh, transform, mesh, transform, ...]
		var light := []  # the same for parts that cast no shadow
		var own := rigid as MeshInstance3D
		var whole := own != null and own.mesh != null and _take(own, Transform3D.IDENTITY, solid, light)
		_collect(rigid, Transform3D.IDENTITY, moving, todo, solid, light)
		for list in [solid, light]:
			if list.is_empty():
				continue
			var mi := own if whole else MeshInstance3D.new()
			mi.mesh = merged(list)
			mi.material_override = null
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if list == solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not whole:
				rigid.add_child(mi)
			whole = false


static func _collect(node: Node3D, xf: Transform3D, moving: Dictionary, todo: Array[Node3D], solid: Array, light: Array) -> void:
	for ch in node.get_children():
		var n := ch as Node3D
		if n == null:
			continue
		if moving.has(n) or n.has_meta("anim") or n.has_meta("moves") or not n.visible:
			todo.append(n)
			continue
		var taken := n.get_class() == "Node3D" and n.get_script() == null
		var x := xf * n.transform
		var mi := n as MeshInstance3D
		if mi != null and mi.get_script() == null and (mi.mesh == null or _take(mi, x, solid, light)):
			taken = true
			mi.mesh = null
		_collect(n, x, moving, todo, solid, light)
		if taken and n.get_child_count() == 0:
			n.free()


## Add a mesh to one of the lists. False if it is not in the shared paint: it is left as it is.
static func _take(mi: MeshInstance3D, x: Transform3D, solid: Array, light: Array) -> bool:
	if mi.mesh.get_surface_count() != 1 or mi.get_active_material(0) != _material:
		return false
	(light if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else solid).append_array([mi.mesh, x])
	return true


## One mesh out of a list of [mesh, transform, ...]; equal lists share the same mesh.
static func merged(list: Array) -> ArrayMesh:
	if not _merged.has(list):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0, list.size(), 2):
			st.append_from(list[i], 0, list[i + 1])
		var out := st.commit()
		out.surface_set_material(0, material())
		_merged[list.duplicate()] = out
	return _merged[list]


## The same mesh with coarser versions of itself, which are drawn where it is small in the
## picture. Takes a few milliseconds. Not for leaves: their corners are placed by the shader.
static func with_coarser(mesh: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0), [], {}, mesh.surface_get_material(0), "", mesh.surface_get_format(0))
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


# ---------------------------------------------------------------------------- rounded shapes

## Points, normals and triangles of a shape by its measures: ["box", size, edge],
## ["rod", top radius, bottom radius, height, sides or 0], ["ball", half size, sides or 0],
## ["ring", radius, thickness, how flat].
static func shape(p: Array) -> Array:
	match p[0]:
		"box":
			return _rounded_box(p[1], p[2])
		"rod":
			return _rod(p[1], p[2], p[3], p[4])
		"ball":
			return _ball(p[1], p[2])
	return _torus(p[1], p[2], p[3])


static func _arrays(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	return a


## Six faces with three corner points per box corner (one per face); the strips and corners
## between them share those points, so the light rolls softly round every edge.
static func _rounded_box(size: Vector3, edge: float) -> Array:
	var h := size * 0.5
	var r := minf(edge, minf(size.x, minf(size.y, size.z)) * 0.32)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for c in 8:
		var s := Vector3(1 if c & 1 else -1, 1 if c & 2 else -1, 1 if c & 4 else -1)
		for ax in 3:
			var p := h - Vector3(r, r, r)
			p[ax] = h[ax]
			v.append(p * s)
			var nn := Vector3.ZERO
			nn[ax] = s[ax]
			n.append(nn)
	return _arrays(v, n, box_triangles(v, n))


## The triangles of a box with rounded edges: three points per corner, one for each face there.
static func box_triangles(v: PackedVector3Array, n: PackedVector3Array) -> PackedInt32Array:
	var idx := PackedInt32Array()
	for ax in 3:
		var b1 := 1 << ((ax + 1) % 3)
		var b2 := 1 << ((ax + 2) % 3)
		for side in 2:  # the faces
			var c0 := (1 << ax) * side
			quad(idx, v, n, c0 * 3 + ax, (c0 | b1) * 3 + ax, (c0 | b1 | b2) * 3 + ax, (c0 | b2) * 3 + ax)
		for k in 4:  # the four edges along this axis
			var c1 := (b1 if k & 1 else 0) | (b2 if k & 2 else 0)
			var c2 := c1 | (1 << ax)
			quad(idx, v, n, c1 * 3 + (ax + 1) % 3, c2 * 3 + (ax + 1) % 3, c2 * 3 + (ax + 2) % 3, c1 * 3 + (ax + 2) % 3)
	for c in 8:
		tri(idx, v, n, c * 3, c * 3 + 1, c * 3 + 2)
	return idx


## Adds a triangle facing the way its normals point (Godot's front faces are clockwise).
static func tri(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int) -> void:
	var g := (v[c] - v[a]).cross(v[b] - v[a])
	if g.dot(n[a] + n[b] + n[c]) >= 0.0:
		idx.append_array([a, b, c])
	else:
		idx.append_array([a, c, b])


static func quad(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int, d: int) -> void:
	tri(idx, v, n, a, b, c)
	tri(idx, v, n, a, c, d)


## A profile of [radius, height, normal out, normal up] turned round the Y axis.
static func _lathe(profile: Array, segments: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for p in profile:
		for k in segments + 1:
			var a := TAU * k / segments
			var d := Vector3(sin(a), 0, cos(a))
			v.append(d * p[0] + Vector3(0, p[1], 0))
			n.append((d * p[2] + Vector3(0, p[3], 0)).normalized())
	var w := segments + 1
	for i in profile.size() - 1:
		for k in segments:
			var a := i * w + k
			if profile[i][0] > 0.00001:
				tri(idx, v, n, a, a + 1, a + w)
			if profile[i + 1][0] > 0.00001:
				tri(idx, v, n, a + 1, a + w + 1, a + w)
	return _arrays(v, n, idx)


static func _segments(radius: float) -> int:
	return clampi(int(8.0 + radius * 34.0), 8, 24)


## A cylinder or cone with rounded rims.
static func _rod(top: float, bottom: float, height: float, segments: int) -> Array:
	var h := height * 0.5
	var r := minf(0.03, minf(height * 0.3, maxf(top, bottom) * 0.35))
	var side := Vector2(height, bottom - top).normalized()  # out, up
	var rim := func(rad: float, y: float) -> float:
		return lerpf(bottom, top, clampf((y + h) / maxf(height, 0.0001), 0.0, 1.0)) if rad < 0.0 else rad
	var p := []
	if bottom > 0.004:
		var b := minf(r, bottom * 0.5)
		p.append_array([[0.0, -h, 0.0, -1.0], [bottom - b, -h, 0.0, -1.0], [rim.call(-1.0, -h + b), -h + b, side.x, side.y]])
	else:
		p.append([0.0, -h, side.x, side.y])
	if top > 0.004:
		var t := minf(r, top * 0.5)
		p.append_array([[rim.call(-1.0, h - t), h - t, side.x, side.y], [top - t, h, 0.0, 1.0], [0.0, h, 0.0, 1.0]])
	else:
		p.append([0.0, h, side.x, side.y])
	return _lathe(p, segments if segments > 0 else _segments(maxf(top, bottom)))


static func _ball(half: Vector3, segments: int) -> Array:
	var seg := maxi(segments, 6) if segments > 0 else _segments(maxf(half.x, maxf(half.y, half.z)))
	var rings := maxi(seg / 2, 4)
	var p := []
	for i in rings + 1:
		var a := PI * i / rings - PI * 0.5
		p.append([cos(a) if i < rings else 0.0, sin(a), cos(a), sin(a)])
	var arr := _lathe(p, seg)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] *= half
		n[i] = (n[i] / Vector3(maxf(half.x, 0.001), maxf(half.y, 0.001), maxf(half.z, 0.001))).normalized()
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	return arr


static func _torus(radius: float, thick: float, flat: float) -> Array:
	var around := clampi(int(14.0 + radius * 40.0), 14, 36)
	var tube := 8 if thick > 0.02 else 6
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in around + 1:
		var a := TAU * i / around
		var d := Vector3(sin(a), 0, cos(a))
		for k in tube + 1:
			var b := TAU * k / tube
			v.append(d * (radius + cos(b) * thick) + Vector3(0, sin(b) * thick * flat, 0))
			n.append((d * cos(b) + Vector3(0, sin(b) / maxf(flat, 0.05), 0)).normalized())
	var w := tube + 1
	for i in around:
		for k in tube:
			var a := i * w + k
			tri(idx, v, n, a, a + 1, a + w)
			tri(idx, v, n, a + 1, a + w + 1, a + w)
	return _arrays(v, n, idx)
