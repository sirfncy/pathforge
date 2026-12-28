class_name Foliage
extends RefCounted
## Everything green that stands up: trees, firs and bushes. A crown is a few dark balls with tufts
## of leaves all over them. The tufts are flat pictures (assets/leaves.png, painted by
## tools/land.gd) that always turn to the camera: the crown is soft from every side and costs a
## few hundred triangles. view/shaders/leaves.gdshader draws all of it, trunks too.

const TREES := 6   ## different leafy trees
const PINES := 5   ## different firs
const SHRUBS := 6  ## different bushes
const LEAF_GREENS := [Color(0.27, 0.38, 0.2), Color(0.235, 0.345, 0.19), Color(0.3, 0.39, 0.21)]
const PINE_GREENS := [Color(0.205, 0.32, 0.2), Color(0.19, 0.295, 0.2), Color(0.22, 0.33, 0.19)]
const BARK := Color(0.36, 0.23, 0.13)
const PLAIN := Vector2(0.76, 0.76)  ## where the picture has neither leaves nor holes

static var _material: ShaderMaterial
static var _meshes := {}  ## name -> mesh

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()     ## colour, and in alpha how much it sways
var _uv := PackedVector2Array()
var _off := PackedVector2Array()  ## how far a corner of a tuft lies from its middle
var _idx := PackedInt32Array()
var _rng := RandomNumberGenerator.new()


static func clear_cache() -> void:
	_material = null
	_meshes.clear()


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://view/shaders/leaves.gdshader")
		_material.set_shader_parameter("leaves", preload("res://assets/leaves.png"))
		_material.set_shader_parameter("noise", MeshBake.soft_noise())
	return _material


## "tree", "pine" or "shrub" and a number: which of the different ones.
static func mesh_of(kind: String, number: int) -> ArrayMesh:
	number %= {"tree": TREES, "pine": PINES, "shrub": SHRUBS}[kind]
	var id := kind + str(number)
	if not _meshes.has(id):
		var f := Foliage.new()
		f._rng.seed = number + {"tree": 211, "pine": 307, "shrub": 11}[kind]
		match kind:
			"tree": f._tree(number)
			"pine": f._pine(number)
			_: f._shrub(number)
		_meshes[id] = f._mesh()
	return _meshes[id]


## The crown of the Tree of Life round its middle, or the blossom that covers it.
static func old_crown(blossom: bool) -> ArrayMesh:
	var id := "blossom" if blossom else "old_crown"
	if not _meshes.has(id):
		var f := Foliage.new()
		f._rng.seed = 77
		var balls: Array[Vector4] = [Vector4(0, 0.62, 0, 0.42)]
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			balls.append(Vector4(cos(a) * 0.56, 0.34 + 0.13 * (i % 3), sin(a) * 0.56, 0.34 - 0.03 * (i % 2)))
		if blossom:
			for i in 330:
				var b := balls[i % balls.size()]
				var u := Vector3(f._rng.randfn(), f._rng.randf_range(-0.2, 1.6), f._rng.randfn()).normalized()
				var p := Vector3(b.x, b.y, b.z) + u * b.w * f._rng.randf_range(1.12, 1.24)
				f._tuft(p, u, f._rng.randf_range(0.06, 0.12), _shaded(Color(0.86, 0.71, 0.69), f._rng.randf_range(0.85, 1.12)), 0.6)
		else:
			f._crown(balls, Color(0.225, 0.335, 0.19), 230, 0.23)
		_meshes[id] = f._mesh()
	return _meshes[id]


static func node_of(kind: String, number: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(kind, number)
	return mi


func _tree(number: int) -> void:
	var height := _rng.randf_range(0.4, 0.62)
	var top := Vector3(_rng.randf_range(-0.09, 0.09), height, _rng.randf_range(-0.09, 0.09))
	_trunk(top, 0.075)
	var wide := _rng.randf_range(0.3, 0.37)
	var tall := _rng.randf_range(0.7, 1.15)  # round crowns and high ones
	var balls: Array[Vector4] = [Vector4(top.x, height + wide * 0.8, top.z, wide)]
	var around := 5 + number % 2
	var a := _rng.randf() * TAU
	for i in around:
		a += TAU / around * _rng.randf_range(0.85, 1.15)
		var out := wide * _rng.randf_range(0.62, 0.88)
		balls.append(Vector4(top.x + cos(a) * out, height + wide * _rng.randf_range(0.2, 0.75) * tall, top.z + sin(a) * out,
			wide * _rng.randf_range(0.52, 0.72)))
	balls.append(Vector4(top.x + cos(a) * wide * 0.25, height + wide * (0.8 + tall * 0.75), top.z + sin(a) * wide * 0.25, wide * 0.66))
	_crown(balls, LEAF_GREENS[number % 3], 96, 0.24)


func _shrub(number: int) -> void:
	var balls: Array[Vector4] = []
	for i in 5:
		var r := _rng.randf_range(0.09, 0.15) * (1.25 if i == 0 else 1.0)
		var a := i * 1.7 + _rng.randf()
		var out := 0.0 if i == 0 else _rng.randf_range(0.1, 0.16)
		balls.append(Vector4(sin(a) * out, r * (0.85 if i == 0 else 0.5), cos(a) * out, r))
	_crown(balls, LEAF_GREENS[number % 3], 42, 0.125)


## A fir: whorls of drooping boughs round a dark heart, each a little smaller than the one below.
func _pine(number: int) -> void:
	var whorls := 6 + number % 2
	var tall := _rng.randf_range(1.2, 1.6)
	var wide := _rng.randf_range(0.34, 0.41)
	var green: Color = PINE_GREENS[number % 3]
	_trunk(Vector3(0, 0.3, 0), 0.062)
	for i in 9:  # the heart: a slim cone in deep shade
		var out := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		_point(out * wide * 0.55 + Vector3(0, 0.16, 0), out + Vector3(0, 0.5, 0), _shaded(green, 0.4), 0.15)
		_point(Vector3(0, tall * 0.97, 0), out + Vector3(0, 0.5, 0), _shaded(green, 0.4), 0.7)
		if i > 0:
			MeshBake.tri(_idx, _v, _n, _v.size() - 4, _v.size() - 2, _v.size() - 1)
	for w in whorls:
		var up := float(w) / whorls
		var r := wide * (1.0 - up * 0.8)
		var rim := 0.17 + (tall - 0.2) * up * 0.9
		var rise := (tall - 0.2) / whorls * 1.25
		var boughs := 8 - w * 4 / whorls
		var turn := _rng.randf() * TAU
		for b in boughs:
			var a := turn + TAU * (b + _rng.randf_range(-0.18, 0.18)) / boughs
			var out := Vector3(cos(a), 0, sin(a))
			var far := r * _rng.randf_range(0.98, 1.28)
			_bough(out * r * 0.05 + Vector3(0, rim + rise, 0), out * far + Vector3(0, rim + _rng.randf_range(-0.03, 0.03), 0),
				r * PI / boughs * 1.7, _shaded(green, lerpf(0.86, 1.16, up) * _rng.randf_range(0.88, 1.12)), lerpf(0.15, 0.7, up))
	for i in 4:  # the top
		var out := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0))
		_bough(Vector3(0, tall * 1.08, 0), out * 0.09 + Vector3(0, tall * 0.86, 0), 0.075, _shaded(green, 1.2), 0.7)


## Balls (middle and radius) as one crown, lit as a whole: they are its dark inside, deepest in
## the folds between them, and tufts of leaves lie all over them.
func _crown(balls: Array[Vector4], green: Color, tufts: int, size: float) -> void:
	var mid := Vector3.ZERO
	var low := INF
	var high := -INF
	var area := 0.0
	for b in balls:
		mid += Vector3(b.x, b.y, b.z) / balls.size()
		low = minf(low, b.y - b.w)
		high = maxf(high, b.y + b.w)
		area += b.w * b.w
	var globe := Models.globe(2)
	var points: PackedVector3Array = globe[0]
	var tris: PackedInt32Array = globe[1]
	for b in balls:
		var first := _v.size()
		var own := roundi(tufts * b.w * b.w / area)
		var outside := PackedByteArray()  # which points of this ball lie outside the others
		var turn := _rng.randf() * TAU
		for k in points.size() + own:
			var tuft := k >= points.size()
			var u := points[k] if not tuft else _spread(k - points.size(), own, turn)
			# The inside is well within the leaves, or it would show between them on top.
			var p := Vector3(b.x, b.y, b.z) + u * b.w * (_rng.randf_range(0.88, 1.04) if tuft else 0.8)
			var free := 9.0  # how far out of the nearest other ball, in its radii
			for o in balls:
				if o != b:
					free = minf(free, p.distance_to(Vector3(o.x, o.y, o.z)) / o.w - 1.0)
			var up := (p.y - low) / (high - low)
			var facing := u.lerp((p - mid).normalized(), 0.5).normalized()
			var shade := lerpf(0.7, 1.12, up) * lerpf(0.72, 1.0, smoothstep(-0.1, 0.35, free))
			var sway := lerpf(0.25, 0.75, up)
			if not tuft:
				outside.append(1 if free > -0.04 else 0)
				_point(p, facing, _shaded(green, shade * 0.62), sway, Vector2(0.25, 0.25) + Vector2(u.x + u.y * 0.4, u.z - u.y * 0.4) * 0.12)
			elif free > -0.16:
				_tuft(p, facing, size * _rng.randf_range(0.7, 1.2), _shaded(green, shade * _rng.randf_range(0.8, 1.2)), sway)
		for t in range(0, tris.size(), 3):
			if outside[tris[t]] + outside[tris[t + 1]] + outside[tris[t + 2]] > 0:
				_idx.append_array([first + tris[t], first + tris[t + 1], first + tris[t + 2]])


## Number k of many points spread evenly over a ball, all but its underside.
static func _spread(k: int, count: int, turn: float) -> Vector3:
	var y := 1.0 - 1.5 * (k + 0.5) / count
	var a := turn + k * 2.39996
	return Vector3(cos(a), 0, sin(a)) * sqrt(1.0 - y * y) + Vector3(0, y, 0)


# --- Parts ---------------------------------------------------------------------------------------

static func _shaded(c: Color, shade: float) -> Color:
	return Color(minf(c.r * shade, 1.0), minf(c.g * shade, 1.0), minf(c.b * shade, 1.0))


func _point(at: Vector3, facing: Vector3, color: Color, sway: float, uv := PLAIN, off := Vector2.ZERO) -> void:
	_v.append(at)
	_n.append(facing.normalized())
	_c.append(Color(color, sway))
	_uv.append(uv)
	_off.append(off)


## One of the two pictures of leaves, turned any way round; the shader places its corners.
func _tuft(at: Vector3, facing: Vector3, size: float, color: Color, sway: float) -> void:
	var middle := Vector2(0.25 if _rng.randf() < 0.5 else 0.75, 0.25)
	var roll := _rng.randf() * TAU
	var k := _v.size()
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_point(at, facing, color, sway, middle + corner * Vector2(0.235, -0.235), corner.rotated(roll) * size)
	_idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


## A drooping bough from the trunk out to its tip, half as wide as `wide` to either side.
func _bough(from: Vector3, to: Vector3, wide: float, color: Color, sway: float) -> void:
	var out := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	var k := _v.size()
	for q: Vector2 in [Vector2(0, 0), Vector2(0.55, 0.055), Vector2(1, 0)]:
		for s: float in [-1.0, 1.0]:
			_point(from.lerp(to, q.x) + side * s * wide + Vector3(0, q.y - wide * 0.12, 0), out * 0.7 + Vector3(0, 0.9, 0) + side * s * 0.55,
				color, sway, Vector2(0.25 + s * 0.19, lerpf(0.99, 0.515, q.x)))
	_idx.append_array([k, k + 1, k + 3, k, k + 3, k + 2, k + 2, k + 3, k + 5, k + 2, k + 5, k + 4])


func _trunk(top: Vector3, radius: float) -> void:
	const SIDES := 7
	var k := _v.size()
	for i in SIDES + 1:
		var out := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		_point(out * radius * 1.5 - Vector3(0, 0.05, 0), out, BARK, 0.0)
		_point(out * radius + top * 0.25, out, BARK, 0.0)
		_point(out * radius * 0.7 + top * 1.1, out, BARK, 0.2)
		if i > 0:
			for j in 2:
				MeshBake.quad(_idx, _v, _n, k + i * 3 - 3 + j, k + i * 3 + j, k + i * 3 + j + 1, k + i * 3 - 2 + j)


func _mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _off
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	mesh.custom_aabb = mesh.get_aabb().grow(0.25)  # tufts reach out over their middles
	return mesh
