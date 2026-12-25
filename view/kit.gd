class_name Kit
extends RefCounted
## Builds things out of many small soft pieces – beams, stones, ropes, shingles, cloth, crystals –
## and makes one mesh of them, in the paint that all buildings share (view/shaders/soft.gdshader).
## Choose what the next pieces are made of with use(), then add them; every piece gets a shade of
## its own. Things that are built over and over are made once: see kept().

## What things are made of: [colour, how much pieces differ, roughness, metal, glow, how clearly
## courses of stones show].
const FIELD := [Color(0.56, 0.52, 0.46), 0.05, 0.9, 0.0, 0.0, 0.7]   ## warm stone from the fields
const SAND := [Color(0.6, 0.53, 0.43), 0.05, 0.9, 0.0, 0.0, 0.75]
const CLAY := [Color(0.5, 0.42, 0.35), 0.05, 0.9, 0.0, 0.0, 0.8]
const FLINT := [Color(0.43, 0.42, 0.44), 0.05, 0.85, 0.0, 0.0, 0.65]
const BLUE := [Color(0.4, 0.48, 0.56), 0.05, 0.85, 0.0, 0.0, 0.65]
const DUSK := [Color(0.36, 0.32, 0.43), 0.05, 0.85, 0.0, 0.0, 0.6]
const PALE := [Color(0.74, 0.71, 0.64), 0.04, 0.85, 0.0, 0.0, 0.5]
const OAK := [Color(0.375, 0.3, 0.23), 0.16]
const DARK_OAK := [Color(0.25, 0.2, 0.16), 0.14]
const PALE_OAK := [Color(0.53, 0.45, 0.35), 0.14]
const YEW := [Color(0.5, 0.33, 0.19), 0.05, 0.6]
const IRON := [Color(0.24, 0.24, 0.26), 0.06, 0.45, 0.45]
const STEEL := [Color(0.5, 0.52, 0.56), 0.05, 0.35, 0.5]
const BRONZE := [Color(0.54, 0.43, 0.28), 0.05, 0.4, 0.45]
const COPPER := [Color(0.5, 0.345, 0.26), 0.06, 0.4, 0.45]
const ROPE := [Color(0.68, 0.57, 0.4), 0.06]
const CORD := [Color(0.86, 0.82, 0.72), 0.0, 0.7]
const LEATHER := [Color(0.35, 0.21, 0.13), 0.08, 0.7]
const SNOW := [Color(0.86, 0.92, 0.96), 0.03, 0.8]
const ICE := [Color(0.34, 0.62, 0.78), 0.1, 0.1, 0.0, 0.2]
const MINERAL := [Color(0.18, 0.54, 0.74), 0.08, 0.1, 0.0, 0.35]
const AETHER := [Color(0.56, 0.22, 0.56), 0.1, 0.1, 0.0, 0.35]
const POWDER := [Color(0.45, 0.2, 0.43), 0.06, 0.12, 0.0, 0.22]
const FIRE := [Color(1.0, 0.5, 0.14), 0.0, 1.0, 0.0, 2.2]
const RED := [Color(0.42, 0.12, 0.1), 0.0, 0.95]
const OCHRE := [Color(0.58, 0.42, 0.2), 0.0, 0.95]
const GREEN := [Color(0.22, 0.33, 0.18), 0.0, 0.95]
const NAVY := [Color(0.2, 0.28, 0.42), 0.0, 0.95]
const PLUM := [Color(0.34, 0.18, 0.38), 0.0, 0.95]
const CREAM := [Color(0.78, 0.73, 0.62), 0.0, 0.95]
const SLATE := [Color(0.32, 0.33, 0.37), 0.06]
const SHINGLE := [Color(0.35, 0.305, 0.26), 0.06]
const TILE := [Color(0.4, 0.285, 0.235), 0.06]
const VIOLET := [Color(0.29, 0.26, 0.36), 0.06]
const STRAW := [Color(0.62, 0.53, 0.35), 0.1, 0.95]
const PLASTER := [Color(0.74, 0.68, 0.57), 0.03, 0.95]
const BARK := [Color(0.3, 0.245, 0.2), 0.12, 0.95]
const WOOD_END := [Color(0.64, 0.545, 0.41), 0.08, 0.9]
const LUMP := [Color(0.47, 0.46, 0.45), 0.14, 0.95]        ## stone as it is dug up
const RUST := [Color(0.37, 0.26, 0.2), 0.12, 0.95]
const WATER := [Color(0.2, 0.45, 0.55), 0.0, 0.16]
const LIT := [Color(1.0, 0.6, 0.24), 0.0, 0.9, 0.0, 0.7]    ## a window with a fire behind it
const MOLTEN := [Color(1.0, 0.36, 0.08), 0.0, 1.0, 0.0, 0.9]  ## what glows and is quite rough burns: see soft.gdshader
const EMBERS := [Color(1.0, 0.3, 0.06), 0.0, 1.0, 0.0, 0.6]
const COAL := [Color(0.11, 0.09, 0.085), 0.3, 1.0]
const LEAVES := [Color(0.27, 0.39, 0.18), 0.2, 1.0]
const GRASS := [Color(0.42, 0.46, 0.25), 0.12, 1.0]
const REED := [Color(0.42, 0.45, 0.26), 0.12, 1.0]
const HOLE := [Color(0.035, 0.03, 0.028), 0.0, 1.0]
const WAY_IN := [Color(0.42, 0.62, 0.74), 0.0, 0.9, 0.0, 0.5]   ## the marks where goods go in ...
const WAY_OUT := [Color(0.95, 0.62, 0.26), 0.0, 0.9, 0.0, 0.6]  ## ... and out

static var _shapes := {}  ## boxes, rods and balls by their measures
static var _kept := {}    ## name -> finished mesh

var rng := RandomNumberGenerator.new()
var at := Transform3D.IDENTITY  ## where the next pieces go

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _idx := PackedInt32Array()

var _color := Color.WHITE  ## linear; what the next pieces are made of
var _vary := 0.0
var _surface := Vector2(0.85, 0.0)
var _glow := 0.0
var _stones := 0.0


func _init(own_seed := 1) -> void:
	rng.seed = own_seed


static func clear_cache() -> void:
	_shapes.clear()
	_kept.clear()


## A mesh that is built only the first time it is asked for: build gets an empty kit.
static func kept(name: String, build: Callable) -> ArrayMesh:
	if not _kept.has(name):
		var k := Kit.new(name.hash())
		build.call(k)
		_kept[name] = k.mesh()
	return _kept[name]


## [colour, how much pieces differ, roughness, metal, glow, how clearly courses of stones show]
func use(stuff: Array, shade := 1.0) -> Kit:
	var c := (stuff[0] as Color).srgb_to_linear()
	_color = Color(c.r * shade, c.g * shade, c.b * shade)
	_vary = stuff[1] if stuff.size() > 1 else 0.0
	_surface = Vector2(stuff[2] if stuff.size() > 2 else 0.85, stuff[3] if stuff.size() > 3 else 0.0)
	_glow = stuff[4] if stuff.size() > 4 else 0.0
	_stones = stuff[5] if stuff.size() > 5 else 0.0
	return self


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _idx
	var m := ArrayMesh.new()
	if not _v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, MeshBake.material())
	return m


## The finished mesh as a part of something bigger. One with a name can be moved (see MeshBake).
func node(parent: Node3D, name := "", pos := Vector3.ZERO) -> MeshInstance3D:
	return show(mesh(), parent, name, pos)


static func show(m: Mesh, parent: Node3D, name := "", pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	if name != "":
		mi.name = name
		mi.set_meta("moves", true)
	parent.add_child(mi)
	return mi


# --- Pieces ----------------------------------------------------------------------------------

func box(size: Vector3, pos: Vector3, turn := Vector3.ZERO, edge := 0.03) -> void:
	_add(_shape(["box", size.snappedf(0.001), edge]), Transform3D(Basis.from_euler(turn), pos))


## A squared timber from a to b.
func beam(a: Vector3, b: Vector3, wide: float, high := 0.0, edge := 0.02) -> void:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.98 else Vector3.RIGHT
	_add(_shape(["box", Vector3(wide, high if high > 0.0 else wide, a.distance_to(b)).snappedf(0.001), edge]),
		Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5))


## A round pole from a to b, ra thick at a and rb at b.
func rod(a: Vector3, b: Vector3, ra: float, rb := -1.0, around := 0) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.UP).normalized()
	_add(_shape(["rod", snappedf(rb if rb >= 0.0 else ra, 0.001), snappedf(ra, 0.001), snappedf(a.distance_to(b), 0.001), around]),
		Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))


func ball(pos: Vector3, half: Vector3, turn := Vector3.ZERO, around := 0) -> void:
	_add(_shape(["ball", half.snappedf(0.001), around]), Transform3D(Basis.from_euler(turn), pos))


## A flat round leaf with a slit in it, on the water.
func disc(pos: Vector3, r: float, slit: float, wide: float) -> void:
	var v := PackedVector3Array([pos])
	var n := PackedVector3Array([Vector3.UP])
	var idx := PackedInt32Array()
	var shade := PackedFloat32Array([0.72])
	const ROUND := 14
	for i in ROUND + 1:
		var a := slit + wide * 0.5 + (TAU - wide) * i / ROUND
		v.append(pos + round_at(a, r * rng.randf_range(0.95, 1.03), 0.004))
		n.append(round_at(a, 0.12, 1.0).normalized())
		shade.append(1.12)
		if i > 0:
			MeshBake.tri(idx, v, n, 0, i, i + 1)
	_add([v, n, idx], Transform3D.IDENTITY, shade)


## A band lying round the middle at a height.
func hoop(y: float, radius: float, thick: float, flat := 0.7, turn := Vector3.ZERO) -> void:
	_add(_shape(["ring", snappedf(radius, 0.001), snappedf(thick, 0.001), flat]), Transform3D(Basis.from_euler(turn), Vector3(0, y, 0)))


## A stone as it was picked up from the field.
func rock(pos: Vector3, size: Vector3, turn := Vector3.ZERO, detail := 3) -> void:
	var a := Models.boulder(rng.randi() % 8, detail)
	_add(a, Transform3D(Basis.from_euler(turn) * Basis.from_scale(size) * Basis(Vector3.UP, rng.randf() * TAU), pos), a[3])


## Any block by its eight corners (x first, then y, then z), its edges rounded.
func block(corners: PackedVector3Array, edge: float) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for c in 8:
		for ax in 3:  # one point for each of the three faces that meet here, a little in from their edges
			var p := corners[c]
			for other: int in [(ax + 1) % 3, (ax + 2) % 3]:
				var along := corners[c ^ (1 << other)] - corners[c]
				p += along.normalized() * minf(edge, along.length() * 0.34)
			v.append(p)
			n.append(Vector3.ZERO)
	for ax in 3:
		var b := 1 << ((ax + 1) % 3)
		var d := 1 << ((ax + 2) % 3)
		for side in 2:
			var c := (1 << ax) * side
			var face := [c * 3 + ax, (c | b) * 3 + ax, (c | b | d) * 3 + ax, (c | d) * 3 + ax]
			var out := (v[face[2]] - v[face[0]]).cross(v[face[3]] - v[face[1]]).normalized()
			if out.dot(corners[c] - corners[c ^ (1 << ax)]) < 0.0:
				out = -out
			for i: int in face:
				n[i] = out
	_add([v, n, MeshBake.box_triangles(v, n)], Transform3D.IDENTITY)


## A slab with a round hole through it, which has its middle at the origin and faces +Z.
## sides = [[which way from straight up, how far from the middle], ...]: the lines it was hewn along.
func holed(hole: float, sides: Array, thick: float) -> void:
	const ROUND := 40
	const OVER := 14
	const SHARP := 11.0
	var v := PackedVector3Array()
	var shade := PackedFloat32Array()
	for i in ROUND:
		var a := TAU * i / ROUND
		var out := Vector3(sin(a), cos(a), 0)
		var sum := 0.0
		for s: Array in sides:
			sum += pow(maxf(cos(a - s[0]), 0.0) / s[1], SHARP)
		var far := pow(sum, -1.0 / SHARP) * (1.0 + 0.012 * sin(a * 7.0 + 1.3))
		var near := hole * (1.0 + 0.022 * sin(a * 3.0 + 0.6) + 0.014 * sin(a * 5.0))
		for j in OVER:
			var b := TAU * j / OVER
			var x := signf(cos(b)) * pow(absf(cos(b)), 0.5)
			var z := signf(sin(b)) * pow(absf(sin(b)), 0.5)
			v.append(out * lerpf(near, far, 0.5 + 0.5 * x) + Vector3(0, 0, z * thick * (1.0 - 0.18 * maxf(x, 0.0) * (1.0 + sin(a * 4.0)) * 0.5)))
			shade.append(lerpf(0.72, 1.06, smoothstep(-1.0, 0.1, x)))
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in ROUND:
		for j in OVER:
			var on := func(di: int, dj: int) -> int: return posmod(i + di, ROUND) * OVER + posmod(j + dj, OVER)
			n.append((v[on.call(0, 1)] - v[on.call(0, -1)]).cross(v[on.call(1, 0)] - v[on.call(-1, 0)]).normalized())
	for i in ROUND:
		for j in OVER:
			var a := i * OVER + j
			var b := i * OVER + (j + 1) % OVER
			var c := (i + 1) % ROUND * OVER + (j + 1) % OVER
			var d := (i + 1) % ROUND * OVER + j
			MeshBake.tri(idx, v, n, a, b, c)
			MeshBake.tri(idx, v, n, a, c, d)
	_add([v, n, idx], Transform3D.IDENTITY, shade)


## A body turned round the Y axis: corners = [half width, height] from the foot up, with a third
## number for a shade of its own. sides = 0: round, otherwise so many softly rounded sides (the
## first faces +Z). Sharp corners get a bevel, gentle bends are smooth.
func turned(corners: Array, sides := 0, pos := Vector3.ZERO, turn := Vector3.ZERO, bevel := 0.018, around := 0) -> void:
	var widest := 0.0
	for p in corners:
		widest = maxf(widest, p[0])
	if around == 0:
		around = sides * 8 if sides > 0 else clampi(int(10.0 + widest * 28.0), 8, 26)
	const POWER := 9.0  # how square the corners are
	var out := PackedVector3Array()   # round the body: how far out it reaches ...
	var face := PackedVector3Array()  # ... and which way it looks
	for k in around + 1:
		var a := TAU * k / around
		var d := Vector3(sin(a), 0, cos(a))
		if sides == 0:
			out.append(d)
			face.append(d)
			continue
		var sum := 0.0
		var way := Vector3.ZERO
		for s in sides:
			var f := Vector3(sin(TAU * s / sides), 0, cos(TAU * s / sides))
			var c := maxf(d.dot(f), 0.0)
			sum += pow(c, POWER)
			way += f * pow(c, POWER - 1.0)
		out.append(d * pow(sum, -1.0 / POWER))
		face.append(way.normalized())
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var shade := PackedFloat32Array()
	var idx := PackedInt32Array()
	var rings := _bevelled(corners, bevel)
	var w := around + 1
	for r in rings:
		for k in w:
			v.append(out[k] * r[0] + Vector3(0, r[1], 0))
			n.append((face[k] * r[2] + Vector3(0, r[3], 0)).normalized())
			shade.append(r[4])
	for i in rings.size() - 1:
		for k in around:
			var a := i * w + k
			if rings[i][0] > 0.0001:
				MeshBake.tri(idx, v, n, a, a + 1, a + w)
			if rings[i + 1][0] > 0.0001:
				MeshBake.tri(idx, v, n, a + 1, a + w + 1, a + w)
	_add([v, n, idx], Transform3D(Basis.from_euler(turn), pos), shade, -1.0 if _stones > 0.0 and sides != 4 else 0.0)


## Corners -> rings of [radius, height, normal out, normal up, shade].
static func _bevelled(corners: Array, bevel: float) -> Array:
	var out := []
	var m := corners.size()
	for i in m:
		var p := Vector2(corners[i][0], corners[i][1])
		var shade: float = corners[i][2] if corners[i].size() > 2 else 1.0
		var before := Vector2.ZERO
		var after := Vector2.ZERO
		if i > 0:
			before = p - Vector2(corners[i - 1][0], corners[i - 1][1])
		if i < m - 1:
			after = Vector2(corners[i + 1][0], corners[i + 1][1]) - p
		var nb := Vector2(before.y, -before.x).normalized()
		var na := Vector2(after.y, -after.x).normalized()
		if i == 0 or i == m - 1:
			var e := na if i == 0 else nb
			out.append([p.x, p.y, e.x, e.y, shade])
		elif nb.dot(na) > 0.8:
			var e := (nb + na).normalized()
			out.append([p.x, p.y, e.x, e.y, shade])
		else:
			var a := p - before.normalized() * minf(bevel, before.length() * 0.4)
			var b := p + after.normalized() * minf(bevel, after.length() * 0.4)
			out.append([a.x, a.y, nb.x, nb.y, shade])
			out.append([b.x, b.y, na.x, na.y, shade])
	return out


## A rope, a branch, a bent bow along some points. radius: one for all or one for each. flat: its
## thickness across `up` as a share of its width.
func tube(points: Array, radius: Variant, around := 6, flat := 1.0, up := Vector3.UP) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var m := points.size()
	var w := around + 1
	for i in m:
		var way: Vector3 = ((points[mini(i + 1, m - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := way.cross(up)
		side = side.normalized() if side.length_squared() > 0.001 else way.cross(Vector3.RIGHT).normalized()
		var top := side.cross(way)
		var r: float = radius[i] if radius is Array else radius
		for k in w:
			var a := TAU * k / around
			v.append((points[i] as Vector3) + (side * cos(a) + top * sin(a) * flat) * r)
			n.append((side * cos(a) + top * sin(a) / flat).normalized())
	for i in m - 1:
		for k in around:
			var a := i * w + k
			MeshBake.tri(idx, v, n, a, a + 1, a + w)
			MeshBake.tri(idx, v, n, a + 1, a + w + 1, a + w)
	for e in 2:  # its ends
		var i := 0 if e == 0 else m - 1
		var way: Vector3 = ((points[i] as Vector3) - (points[1 if e == 0 else m - 2] as Vector3)).normalized()
		var r: float = radius[i] if radius is Array else radius
		v.append((points[i] as Vector3) + way * r * 0.4)
		n.append(way)
		for k in around:
			MeshBake.tri(idx, v, n, i * w + k, i * w + k + 1, v.size() - 1)
	_add([v, n, idx], Transform3D.IDENTITY)


## A squared timber that follows some points, its edges softly rounded. It has no ends.
func rail(points: Array, wide: float, high: float, edge := 0.015) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var w := wide * 0.5
	var h := high * 0.5
	var line := [[Vector2(w - edge, h), Vector2.DOWN], [Vector2(w, h - edge), Vector2.RIGHT], [Vector2(w, edge - h), Vector2.RIGHT], [Vector2(w - edge, -h), Vector2.UP],
		[Vector2(edge - w, -h), Vector2.UP], [Vector2(-w, edge - h), Vector2.LEFT], [Vector2(-w, h - edge), Vector2.LEFT], [Vector2(edge - w, h), Vector2.DOWN]]
	var m := points.size()
	for i in m:
		var way: Vector3 = ((points[mini(i + 1, m - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var up := side.cross(way)
		for p: Array in line:
			v.append((points[i] as Vector3) + side * p[0].x + up * p[0].y)
			n.append(side * p[1].x + up * p[1].y)
	for i in m - 1:
		for j in 8:
			var a := i * 8 + j
			var b := i * 8 + (j + 1) % 8
			MeshBake.quad(idx, v, n, a, b, b + 8, a + 8)
	_add([v, n, idx], Transform3D.IDENTITY)


## A rope that hangs between two points.
func slack(a: Vector3, b: Vector3, sag: float, thick := 0.012) -> void:
	var points := []
	for i in 7:
		var t := i / 6.0
		points.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	tube(points, thick, 5)


## A cloth hanging down from pos, facing +Z before it is turned. tail: how much longer its sides are
## than its middle (less than 0: it ends in a point). It ripples in the wind.
func cloth(width: float, length: float, pos: Vector3, turn: Vector3, trim: Array, tail := 0.08) -> void:
	const COLS := [0.0, 0.12, 0.12, 0.34, 0.5, 0.66, 0.88, 0.88, 1.0]
	const EDGE := [true, true, false, false, false, false, false, true, true]
	const ROWS := 7
	var edge := (trim[0] as Color).srgb_to_linear()
	var own := rng.randf() * TAU
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var c := PackedColorArray()
	var sway := PackedFloat32Array()
	for r in ROWS:
		var d := r / float(ROWS - 1)
		for k in COLS.size():
			var x: float = COLS[k] - 0.5
			var fold := sin(x * 11.0 + own) * (0.25 + 0.75 * d)
			var y := -d * (length + (absf(x) * 2.0 - 0.5) * tail)
			v.append(Vector3(x * width, y, fold * 0.02))
			n.append(Vector3(-cos(x * 11.0 + own) * 0.55 * (0.25 + 0.75 * d), 0.0, 1.0).normalized())
			var shade := 0.92 + 0.22 * fold - 0.12 * d
			var col := edge if EDGE[k] else _color
			var dyed := Color(col.r * shade, col.g * shade, col.b * shade).linear_to_srgb()
			dyed.a = 0.0  # no masonry on it
			c.append(dyed)
			sway.append(2.0 + d)
	var w := COLS.size()
	for r in ROWS - 1:
		for k in w - 1:
			if COLS[k] != COLS[k + 1]:
				var a := r * w + k
				MeshBake.quad(idx, v, n, a, a + 1, a + w + 1, a + w)
	_add([v, n, idx], Transform3D(Basis.from_euler(turn), pos), PackedFloat32Array(), 0.0, c, sway)


## A six-sided crystal from its root to its tip: dark and deep below, clear at the top, every
## face a shade of its own. double: pointed at both ends.
func crystal(root: Vector3, tip: Vector3, radius: float, double := false, sides := 6) -> void:
	var y := (tip - root).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.UP).normalized()
	var z := x.cross(y)
	var high := root.distance_to(tip)
	var own := rng.randf() * TAU
	var lean := (x * rng.randf_range(-0.3, 0.3) + z * rng.randf_range(-0.3, 0.3)) * radius
	var rings: Array[PackedVector3Array] = []
	var heights := [0.34, 0.62] if double else [0.0, 0.66]
	for i in 2:
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides + own
			var r: float = radius * ([0.92, 1.0] if double else [0.7, 1.0])[i] * (1.0 + 0.12 * sin(k * 2.4 + own))
			ring.append(root + y * high * (heights[i] + 0.03 * sin(k * 3.1 + own)) + (x * cos(a) + z * sin(a)) * r)
		rings.append(ring)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var shade := PackedFloat32Array()
	var facet := func(points: Array, shades: Array) -> void:
		var normal: Vector3 = ((points[1] as Vector3) - points[0]).cross((points[2] as Vector3) - points[0]).normalized()
		var middle := (root + tip) * 0.5
		if normal.dot((points[0] as Vector3) + points[1] + points[2] - middle * 3.0) < 0.0:
			normal = -normal
		var first := v.size()
		for i in points.size():
			v.append(points[i])
			n.append(normal)
			shade.append(shades[i])
		for i in points.size() - 2:
			MeshBake.tri(idx, v, n, first, first + i + 1, first + i + 2)
	var apex := tip + lean
	for k in sides:
		var j := (k + 1) % sides
		var own_shade := 0.86 + 0.3 * absf(sin(k * 2.1 + own))
		facet.call([rings[0][k], rings[0][j], rings[1][j], rings[1][k]], [0.42 * own_shade, 0.42 * own_shade, 0.9 * own_shade, 0.9 * own_shade] if not double else [0.7 * own_shade, 0.7 * own_shade, own_shade, own_shade])
		facet.call([rings[1][k], rings[1][j], apex], [0.95 * own_shade, 0.95 * own_shade, 1.5 * own_shade])
		if double:
			facet.call([rings[0][k], rings[0][j], root - lean], [0.7 * own_shade, 0.7 * own_shade, 0.35 * own_shade])
	_add([v, n, idx], Transform3D.IDENTITY, shade)


## Crystals growing out of one root, leaning outward, the tallest in the middle.
func cluster(pos: Vector3, size: float, count := 6) -> void:
	crystal(pos, pos + Vector3(size * 0.08, size * 1.5, 0), size * 0.25)
	for i in count - 1:
		var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / (count - 1)
		var out := Vector3(sin(a), 0, cos(a))
		var high := size * rng.randf_range(0.6, 1.1)
		crystal(pos + out * size * 0.16, pos + out * size * 0.16 + (out * rng.randf_range(0.4, 0.75) + Vector3.UP).normalized() * high, size * rng.randf_range(0.13, 0.2))


# --- Carpentry and roofing ---------------------------------------------------------------------

## A round body of upright boards, like a barrel.
func staves(low: float, top: float, y0: float, y1: float, count: int, thick := 0.05) -> void:
	var lean := -atan2(low - top, y1 - y0)
	var r := (low + top) * 0.5
	for i in count:
		var a := TAU * i / count
		box(Vector3(TAU * r / count * 0.99, y1 - y0 + rng.randf_range(-0.015, 0.02), thick),
			Vector3(sin(a) * (r - thick * 0.5), (y0 + y1) * 0.5, cos(a) * (r - thick * 0.5)), Vector3(lean, a, 0), 0.016)


## A floor of boards cut to a circle (or a square).
func deck(y: float, radius: float, boards: int, square := false, thick := 0.05) -> void:
	var w := radius * 2.0 / boards
	for i in boards:
		var x := -radius + (i + 0.5) * w
		var half := radius if square else sqrt(maxf(radius * radius - x * x, 0.01))
		box(Vector3(w * 0.96, thick, half * 2.0 * rng.randf_range(0.97, 1.05)), Vector3(x, y + rng.randf_range(-0.006, 0.006), 0), Vector3.ZERO, 0.015)


## The stones of a crown, standing in a ring with gaps between them.
func merlons(y: float, radius: float, count: int, size: Vector3, turn := 0.0) -> void:
	for i in count:
		var a := TAU * i / count + turn
		box(size * Vector3(1, rng.randf_range(0.94, 1.06), 1), Vector3(sin(a) * radius, y + size.y * 0.5, cos(a) * radius),
			Vector3(0, a + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03)), 0.04)


## A pointed roof covered with rows of shingles. turned_up: how much its eaves flare.
func cone_roof(y: float, radius: float, high: float, rows: int, pos := Vector3.ZERO, flare := 0.05, wide := 0.15) -> void:
	var line := func(t: float) -> Vector2:  # from the eaves up to the point: [radius, height]
		return Vector2(radius * (1.0 - t) + flare * pow(1.0 - t, 3.0), y + high * (t * 0.85 + 0.15 * t * t))
	var arrays := [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
	var shade := PackedFloat32Array()
	for r in rows:
		var low: Vector2 = line.call(r / float(rows))
		var top: Vector2 = line.call(minf((r + 1.35) / rows, 1.0))
		var count := maxi(int(TAU * low.x / wide), 6)
		var out := Vector2(top.y - low.y, low.x - top.x).normalized()
		for i in count:
			var a := TAU * (i + 0.5 * (r % 2)) / count
			var da := PI / count * 0.97
			var corner := func(p: Vector2, b: float) -> Vector3: return pos + Vector3(sin(b) * p.x, p.y, cos(b) * p.x)
			_tile(arrays, shade, corner.call(top, a - da), corner.call(top, a + da), corner.call(low, a - da), corner.call(low, a + da),
				Vector3(sin(a) * out.x, out.y, cos(a) * out.x))
	_add(arrays, Transform3D.IDENTITY, shade)
	var under := []
	for r in 5:
		var p: Vector2 = line.call(r / 4.0)
		under.append([p.x * 0.985, p.y - 0.012, 0.4])
	turned(under, 0, pos, Vector3.ZERO, 0.0, 16)


## One slope of a house roof covered with rows of shingles: a, b = the ridge's ends, c, d = the
## ends of the eaves below them. hole: where they have burnt away – its middle and how far it
## reaches along and down the slope, as shares of it; round it they are charred.
func slope_roof(a: Vector3, b: Vector3, c: Vector3, d: Vector3, rows: int, wide := 0.15, hole := Vector4.ZERO) -> void:
	var out := (d - c).cross(a - c).normalized()
	if out.y < 0.0:
		out = -out
	var arrays := [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
	var shade := PackedFloat32Array()
	for r in rows:
		var t0 := minf((r + 1.0) / rows, 1.0)      # its lower edge
		var t1 := maxf((r - 0.35) / rows, 0.0)
		var l0 := a.lerp(c, t0)
		var r0 := b.lerp(d, t0)
		var l1 := a.lerp(c, t1)
		var r1 := b.lerp(d, t1)
		var count := maxi(roundi(l0.distance_to(r0) / wide), 1)
		for i in count + r % 2:
			var from := clampf((i - 0.5 * (r % 2)) / count, 0.0, 1.0)
			var to := clampf((i + 1 - 0.5 * (r % 2)) / count, 0.0, 1.0)
			if to - from > 0.001:
				var gap := (to - from) * 0.02
				var sound := 1.0
				if hole != Vector4.ZERO:
					var away := Vector2(((from + to) * 0.5 - hole.x) / hole.z, ((t0 + t1) * 0.5 - hole.y) / hole.w).length() + rng.randf_range(-0.12, 0.12)
					if away < 1.0:
						continue
					sound = lerpf(0.12, 0.9, smoothstep(1.0, 2.1, away))
				_tile(arrays, shade, l1.lerp(r1, from + gap), l1.lerp(r1, to - gap), l0.lerp(r0, from + gap), l0.lerp(r0, to - gap), out, sound)
	_add(arrays, Transform3D.IDENTITY, shade)
	if hole != Vector4.ZERO:
		return
	var v := PackedVector3Array()
	for p: Vector3 in [a, b, d, c]:
		v.append(p - out * 0.012)
	var idx := PackedInt32Array()
	var n := PackedVector3Array([out, out, out, out])
	MeshBake.tri(idx, v, n, 0, 1, 2)
	MeshBake.tri(idx, v, n, 0, 2, 3)
	_add([v, n, idx], Transform3D.IDENTITY, PackedFloat32Array([0.4, 0.4, 0.4, 0.4]))


## A shingle: its top edge lies under the row above, its rounded lower edge stands out a little.
func _tile(arrays: Array, shade: PackedFloat32Array, tl: Vector3, tr: Vector3, bl: Vector3, br: Vector3, out: Vector3, sound := 1.0) -> void:
	var v: PackedVector3Array = arrays[0]
	var n: PackedVector3Array = arrays[1]
	var idx: PackedInt32Array = arrays[2]
	var own := rng.randf_range(0.8, 1.18) * sound
	var down := (bl - tl).normalized() * tl.distance_to(bl) * rng.randf_range(0.02, 0.12)
	var lift := out * 0.026
	var first := v.size()
	var side := (br - bl) * 0.24
	var tilt := (out - (bl - tl).normalized() * 0.12).normalized()
	for p in [tl, tr, br + lift, br - side + lift + down, bl + side + lift + down, bl + lift]:
		v.append(p)
		n.append(tilt)
		shade.append(own * (0.62 if v.size() - first <= 2 else 1.0))
	for i in 4:
		MeshBake.tri(idx, v, n, first, first + i + 1, first + i + 2)
	var lip := v.size()
	for i in 4:  # the thickness of its lower edge
		var p: Vector3 = v[first + 2 + i]
		v.append(p)
		v.append(p - out * 0.03)
		var face := (down.normalized() - out * 0.3).normalized()
		n.append(face)
		n.append(face)
		shade.append(own * 0.75)
		shade.append(own * 0.4)
	for i in 3:
		MeshBake.quad(idx, v, n, lip + i * 2, lip + i * 2 + 2, lip + i * 2 + 3, lip + i * 2 + 1)
	arrays[0] = v
	arrays[1] = n
	arrays[2] = idx


## A round-topped opening in a wall that faces dir (its angle round the Y axis), dist from the
## middle, with a frame round it. The paint in use is the frame's.
func gate(dir: float, dist: float, wide := 0.3, high := 0.3, frame := 0.035) -> void:
	var turn := Transform3D(Basis(Vector3.UP, dir), Vector3.ZERO)
	var arch := []
	for i in 7:
		var a := PI * i / 6.0
		arch.append(turn * Vector3(-cos(a) * wide * 0.5, high - wide * 0.4 + sin(a) * wide * 0.4, dist))
	var foot := [turn * Vector3(-wide * 0.5, 0, dist), turn * Vector3(wide * 0.5, 0, dist)]
	tube([foot[0]] + arch + [foot[1]], frame, 6)
	var v := PackedVector3Array([turn * Vector3(0, high * 0.4, dist)])
	for p in [foot[0]] + arch + [foot[1]]:
		v.append(p)
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(turn * Vector3.BACK)
	var idx := PackedInt32Array()
	for i in v.size() - 1:
		MeshBake.tri(idx, v, n, 0, i + 1, (i + 1) % (v.size() - 1) + 1)
	var paint := [_color, _vary, _surface, _glow, _stones]
	use(HOLE)
	_add([v, n, idx], Transform3D.IDENTITY)
	_color = paint[0]
	_vary = paint[1]
	_surface = paint[2]
	_glow = paint[3]
	_stones = paint[4]


## A few round tufts of leaves: dark inside, with single leaves all over.
func leaves(pos: Vector3, size: float, count := 4) -> void:
	for i in count:
		var r := size * rng.randf_range(0.55, 0.9)
		var mid := pos + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.9), rng.randf_range(-1, 1)) * size * 0.7
		var ball := _shape(["ball", (Vector3(r, r * 0.85, r) * 0.86).snappedf(0.01), 8])
		var dark := PackedFloat32Array()
		dark.resize((ball[0] as PackedVector3Array).size())
		dark.fill(0.55)
		_add(ball, Transform3D(Basis(), mid), dark, 0.35)
		const LEAVES_ON_IT := 22
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var idx := PackedInt32Array()
		var shade := PackedFloat32Array()
		for k in LEAVES_ON_IT:
			var y := 1.0 - 1.5 * (k + 0.5) / LEAVES_ON_IT
			var a := k * 2.39996 + i
			var out := Vector3(cos(a), 0, sin(a)) * sqrt(1.0 - y * y) + Vector3(0, y, 0)
			var way := (Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 0.3), rng.randf_range(-1, 1)).slide(out).normalized() + out * 0.45).normalized()
			var side := way.cross(out).normalized()
			var long := r * rng.randf_range(0.5, 0.75)
			var foot := mid + out * Vector3(r, r * 0.85, r) * 0.84
			for p: Vector2 in [Vector2(0, 0), Vector2(0.45, 0.28), Vector2(1, 0), Vector2(0.45, -0.28)]:
				v.append(foot + (way * p.x + side * p.y) * long)
				n.append((out + Vector3(0, 0.35, 0)).normalized())
				shade.append((0.75 + 0.5 * p.x) * lerpf(0.8, 1.2, y * 0.5 + 0.5))
			MeshBake.quad(idx, v, n, k * 4, k * 4 + 1, k * 4 + 2, k * 4 + 3)
		_add([v, n, idx], Transform3D.IDENTITY, shade, 0.4)


## A tuft of blades that bend outward and sway: grass, or reeds if they are tall.
func grass(pos: Vector3, high: float, blades: int, wide := 0.02, spread := 0.45) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var shade := PackedFloat32Array()
	var sway := PackedFloat32Array()
	for i in blades:
		var a := i * 2.4 + rng.randf_range(-0.5, 0.5)
		var out := Vector3(sin(a), 0, cos(a))
		var side := Vector3(out.z, 0, -out.x) * wide
		var foot := pos + out * high * 0.18 * rng.randf()
		var h := high * rng.randf_range(0.6, 1.1)
		var bend := out * h * spread * rng.randf_range(0.5, 1.1)
		var own := rng.randf_range(0.8, 1.2)
		for p: Array in [[foot - side, 0.0], [foot + side, 0.0], [foot + side * 0.75 + bend * 0.3 + Vector3(0, h * 0.6, 0), 0.5],
				[foot - side * 0.75 + bend * 0.3 + Vector3(0, h * 0.6, 0), 0.5], [foot + bend + Vector3(0, h, 0), 1.0]]:
			v.append(p[0])
			n.append((Vector3.UP + out * 0.4).normalized())
			shade.append(own * lerpf(0.5, 1.25, p[1]))
			sway.append(maxf(p[1] * minf(high * 2.5, 1.0), 0.021))
		var k := i * 5
		MeshBake.quad(idx, v, n, k, k + 1, k + 2, k + 3)
		MeshBake.tri(idx, v, n, k + 3, k + 2, k + 4)
	_add([v, n, idx], Transform3D.IDENTITY, shade, 0.0, PackedColorArray(), sway)


# --- Fittings ------------------------------------------------------------------------------------

static func round_at(a: float, r: float, y: float) -> Vector3:
	return Vector3(sin(a) * r, y, cos(a) * r)


## A banner hanging on the side that faces dir, from a little beam.
func banner(dir: float, dist: float, y: float, wide: float, long: float, color: Array, trim := CREAM, tail := 0.09) -> void:
	var side := round_at(dir + PI / 2.0, wide * 0.5 + 0.03, 0.0)
	var pos := round_at(dir, dist, y)
	use(DARK_OAK).rod(pos - side, pos + side, 0.014)
	use(color).cloth(wide, long, pos + round_at(dir, 0.018, -0.005), Vector3(0, dir, 0), trim, tail)


## A lantern on an iron arm that comes out of a wall.
func lantern(wall: Vector3, flame: Vector3) -> void:
	use(IRON).tube([wall, wall.lerp(flame, 0.5) + Vector3(0, 0.12, 0), flame + Vector3(0, 0.11, 0)], 0.012, 5)
	turned([[0, 0.05], [0.05, 0.045], [0.012, 0.085], [0, 0.09]], 0, flame)
	turned([[0, -0.055], [0.036, -0.055], [0.036, -0.04], [0, -0.04]], 0, flame)
	use(FIRE).ball(flame, Vector3(0.034, 0.045, 0.034), Vector3.ZERO, 8)


## Posts round a deck with a rope between them.
func railing(y: float, r: float, count: int, high: float) -> void:
	var tops: Array[Vector3] = []
	use(OAK)
	for i in count:
		var a := TAU * (i + 0.5) / count
		var top := round_at(a + rng.randf_range(-0.04, 0.04), r + rng.randf_range(0.0, 0.025), y + high * rng.randf_range(0.9, 1.15))
		rod(round_at(a, r, y - 0.03), top, 0.024, 0.019, 6)
		tops.append(top.lerp(round_at(a, r, y), 0.22))
	use(ROPE)
	for i in count:
		slack(tops[i], tops[(i + 1) % count], 0.03, 0.011)


## Walls round a floor from corner a to corner b (x and z), leaning in a little as they rise.
func walls(a: Vector2, b: Vector2, y0: float, y1: float, lean := 0.03) -> void:
	var was := at
	var half := (b - a) * 0.5
	at = was * Transform3D(Basis.from_scale(Vector3(half.x, 1, half.y)), Vector3(a.x + half.x, 0, a.y + half.y))
	var l := lean / minf(half.x, half.y)
	turned([[1.0, y0, 0.85], [1.0 - l * 0.3, y0 + (y1 - y0) * 0.3], [1.0 - l, y1], [0, y1]], 4, Vector3.ZERO, Vector3.ZERO, 0.03)
	at = was


## What fire leaves of a wall from a to b: its top follows the heights, ragged and black.
func stump(a: Vector3, b: Vector3, heights: Array[float], thick := 0.07) -> void:
	var along := (b - a).normalized()
	var face := along.cross(Vector3.UP)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var shade := PackedFloat32Array()
	var count := heights.size()
	for i in count:
		var foot := a.lerp(b, i / float(count - 1))
		var high: float = heights[i]
		for p: Array in [[1.0, 0.0], [1.0, 0.55], [1.0, 0.94], [0.55, 1.0], [-0.55, 1.0], [-1.0, 0.94], [-1.0, 0.55], [-1.0, 0.0]]:
			v.append(foot + face * p[0] * thick * 0.5 + Vector3(0, high * p[1], 0))
			n.append((face * p[0] + Vector3.UP * (2.0 if absf(p[0]) < 0.6 else 0.0)).normalized())
			shade.append(lerpf(1.0, 0.1, smoothstep(0.35, 0.95, p[1])))
	for i in count - 1:
		for j in 7:
			var k := i * 8 + j
			MeshBake.quad(idx, v, n, k, k + 8, k + 9, k + 1)
	_add([v, n, idx], Transform3D.IDENTITY, shade)


## The timber frame of such walls: posts at the corners, a sill, a plate, and braces between.
func frame(a: Vector2, b: Vector2, y0: float, y1: float, thick := 0.065) -> void:
	var c := [Vector3(a.x, 0, a.y), Vector3(b.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(a.x, 0, b.y)]
	for i in 4:
		var p: Vector3 = c[i]
		var q: Vector3 = c[(i + 1) % 4]
		var up := Vector3.UP
		beam(p + up * y0, p + up * y1, thick)
		beam(p + up * (y1 - 0.02), q + up * (y1 - 0.02), thick * 0.9, thick)
		beam(p + up * (y0 + 0.02), q + up * (y0 + 0.02), thick * 0.8, thick * 0.8)
		beam(p.lerp(q, 0.04) + up * (y0 + 0.03), p.lerp(q, 0.26) + up * (y1 - 0.04), thick * 0.7)
		beam(q.lerp(p, 0.04) + up * (y0 + 0.03), q.lerp(p, 0.26) + up * (y1 - 0.04), thick * 0.7)


## A gable roof over the floor from a to b: shingles, a ridge, barge boards and boarded gables.
## hole: where fire has eaten through its slope toward +Z (+X if it runs along Z), see slope_roof().
func gable(a: Vector2, b: Vector2, y: float, high: float, tiles: Array, boards: Array, along_x := true, over := 0.08, rows := 5, hole := Vector4.ZERO) -> void:
	var was := at
	var half := (b - a) * 0.5
	at = was * Transform3D(Basis() if along_x else Basis(Vector3.UP, PI / 2.0), Vector3(a.x + half.x, y, a.y + half.y))
	if not along_x:
		half = Vector2(half.y, half.x)
	var x := half.x + over
	var z := half.y + over
	var low := -high * over / half.y
	use(tiles)
	for s: float in [1.0, -1.0]:
		slope_roof(Vector3(-x, high, 0), Vector3(x, high, 0), Vector3(-x, low, s * z), Vector3(x, low, s * z), rows, 0.15, hole if s > 0.0 else Vector4.ZERO)
	for s: float in [1.0, -1.0]:
		use(boards)
		var n := maxi(roundi(half.y * 2.0 / 0.14), 3)
		for i in n:
			var mid := half.y * (2.0 * (i + 0.5) / n - 1.0)
			var h := maxf(high * (1.0 - absf(mid) / half.y - 1.0 / n) + 0.025, 0.02)
			box(Vector3(0.035, h, half.y * 2.0 / n * 0.97), Vector3(s * (half.x - 0.012), h * 0.5 - 0.02, mid), Vector3.ZERO, 0.012)
		use(DARK_OAK)
		for t: float in [1.0, -1.0]:
			beam(Vector3(s * x, high + 0.015, 0), Vector3(s * x, low, t * z), 0.045, 0.065)
	use(DARK_OAK).beam(Vector3(-x - 0.02, high + 0.03, 0), Vector3(x + 0.02, high + 0.03, 0), 0.075, 0.06)
	at = was


## A hipped roof over the floor from a to b: all four sides slope.
func hip(a: Vector2, b: Vector2, y: float, high: float, tiles: Array, over := 0.08, rows := 5) -> void:
	var mid := (a + b) * 0.5
	var half := (b - a) * 0.5
	var r := Vector2(maxf(half.x - half.y, 0.0), maxf(half.y - half.x, 0.0))
	var o := half + Vector2.ONE * over
	var low := y - high * over / minf(half.x, half.y)
	use(tiles)
	for s: float in [1.0, -1.0]:
		slope_roof(Vector3(mid.x - r.x, y + high, mid.y + s * r.y), Vector3(mid.x + r.x, y + high, mid.y + s * r.y),
			Vector3(mid.x - o.x, low, mid.y + s * o.y), Vector3(mid.x + o.x, low, mid.y + s * o.y), rows)
		slope_roof(Vector3(mid.x + s * r.x, y + high, mid.y - r.y), Vector3(mid.x + s * r.x, y + high, mid.y + r.y),
			Vector3(mid.x + s * o.x, low, mid.y - o.y), Vector3(mid.x + s * o.x, low, mid.y + o.y), rows)
	use(tiles, 0.55)
	for s: float in [1.0, -1.0]:
		for t: float in [1.0, -1.0]:
			rod(Vector3(mid.x + s * o.x, low + 0.01, mid.y + t * o.y), Vector3(mid.x + s * r.x, y + high + 0.02, mid.y + t * r.y), 0.026, 0.024, 6)
	if r != Vector2.ZERO:
		rod(Vector3(mid.x - r.x, y + high + 0.02, mid.y - r.y), Vector3(mid.x + r.x, y + high + 0.02, mid.y + r.y), 0.032, -1.0, 6)


## A window in a wall that faces dir; pos = its middle on the wall.
func window(pos: Vector3, dir: float, wide: float, high: float, pane := LIT) -> void:
	var was := at
	at = was * Transform3D(Basis(Vector3.UP, dir), pos)
	use(DARK_OAK).box(Vector3(wide + 0.07, high + 0.07, 0.035), Vector3.ZERO, Vector3.ZERO, 0.012)
	use(pane).box(Vector3(wide, high, 0.02), Vector3(0, 0, 0.012), Vector3.ZERO, 0.004)
	use(DARK_OAK).box(Vector3(0.02, high, 0.02), Vector3(0, 0, 0.02), Vector3.ZERO, 0.004)
	box(Vector3(wide, 0.02, 0.02), Vector3(0, 0, 0.02), Vector3.ZERO, 0.004)
	box(Vector3(wide + 0.12, 0.03, 0.07), Vector3(0, -high * 0.5 - 0.035, 0.02), Vector3.ZERO, 0.01)
	at = was


## A door of boards in a round arch; pos = the middle of its threshold.
func door(pos: Vector3, dir: float, wide: float, high: float, arch := FIELD) -> void:
	var was := at
	at = was * Transform3D(Basis(Vector3.UP, dir), pos)
	use(arch, 1.1).gate(0.0, 0.005, wide * 1.04, high * 1.02, 0.04)
	use(OAK)
	for i in 4:
		var x := wide * ((i + 0.5) / 4.0 - 0.5)
		var h := high - wide * 0.4 + sqrt(maxf(0.25 - x * x / (wide * wide), 0.0)) * wide * 0.78
		box(Vector3(wide * 0.24, h, 0.03), Vector3(x, h * 0.5, 0.018), Vector3.ZERO, 0.01)
	use(IRON)
	for y in [0.25, 0.62]:
		box(Vector3(wide * 0.9, 0.028, 0.015), Vector3(0, high * y, 0.038), Vector3.ZERO, 0.006)
	hoop(0.0, 0.022, 0.007, 1.0, Vector3.ZERO)
	at = was


## An iron bowl with a fire in it, r wide.
func brazier(pos: Vector3, r: float) -> void:
	use(IRON).turned([[0, 0], [r * 0.5, 0], [r * 0.35, r * 0.3], [r * 0.95, r * 0.75], [r * 1.05, r * 1.0], [r * 0.85, r * 0.9], [0, r * 0.7]], 0, pos)
	use(EMBERS).turned([[r * 0.85, r * 0.86], [r * 0.6, r * 0.98], [0, r * 1.05]], 0, pos)
	use(COAL)
	for i in 6:
		rock(pos + round_at(TAU * i / 6.0, r * 0.62, r * 0.98), Vector3(r, r * 0.8, r) * 0.24)
	use([Color(1.0, 0.4, 0.09), 0.0, 1.0, 0.0, 1.0])
	for i in 4:  # tongues of flame
		var foot := pos + round_at(TAU * i / 4.0 + 0.5, r * 0.25, r)
		tube([foot, foot + round_at(TAU * i / 4.0 + 1.6, r * 0.2, r * 0.5), pos + round_at(TAU * i / 4.0 + 2.4, r * 0.14, r * rng.randf_range(1.7, 2.3))], [r * 0.3, r * 0.24, r * 0.02], 6)


func chimney(pos: Vector3, half: float, high: float, stuff := CLAY) -> void:
	use(stuff).turned([[half * 1.15, 0], [half, high * 0.5], [half * 0.88, high - 0.13], [half * 1.15, high - 0.09], [half * 1.15, high - 0.01], [half * 0.7, high], [0, high]], 4, pos)
	use(HOLE).turned([[half * 0.62, high + 0.001], [half * 0.62, high + 0.006], [0, high + 0.006]], 4, pos)


func barrel(pos: Vector3, r: float, high: float) -> void:
	use(OAK).turned([[0, 0], [r * 0.82, 0], [r, high * 0.35], [r, high * 0.65], [r * 0.82, high], [r * 0.7, high], [0, high - 0.015]], 0, pos)
	var was := at
	at = was * Transform3D(Basis(), pos)
	use(IRON)
	hoop(high * 0.2, r * 0.93, 0.009)
	hoop(high * 0.8, r * 0.93, 0.009)
	at = was


func crate(pos: Vector3, size: float, turn := 0.0) -> void:
	var was := at
	at = was * Transform3D(Basis(Vector3.UP, turn), pos + Vector3(0, size * 0.5, 0))
	use(PALE_OAK).box(Vector3.ONE * size * 0.94, Vector3.ZERO, Vector3.ZERO, 0.012)
	use(DARK_OAK)
	var e := size * 0.47
	for s: float in [1.0, -1.0]:
		for t: float in [1.0, -1.0]:
			box(Vector3(size * 0.16, size, size * 0.16), Vector3(s * e * 0.86, 0, t * e * 0.86), Vector3.ZERO, 0.008)
			box(Vector3(size, size * 0.14, size * 0.14), Vector3(0, s * e * 0.88, t * e * 0.88), Vector3.ZERO, 0.008)
			box(Vector3(size * 0.14, size * 0.14, size), Vector3(t * e * 0.88, s * e * 0.88, 0), Vector3.ZERO, 0.008)
	at = was


## A log with its bark on.
func log_of_wood(a: Vector3, b: Vector3, r: float) -> void:
	use(BARK).rod(a, b, r, r * 0.94, 9)
	var way := (b - a).normalized() * 0.006
	use(WOOD_END).rod(a - way, b + way, r * 0.82, r * 0.78, 9)


## The mark by an opening that shows which way the goods go: two chevrons on the ground. It
## faces dir, away from the building; a belt that is laid there covers it.
func mark(pos: Vector3, dir: float, inward: bool) -> void:
	var was := at
	at = was * Transform3D(Basis(Vector3.UP, dir + (PI if inward else 0.0)), pos)
	use(WAY_IN if inward else WAY_OUT)
	for i in 2:
		for s: float in [1.0, -1.0]:
			beam(Vector3(s * 0.12, 0, i * 0.085 - 0.075), Vector3(0, 0, i * 0.085 + 0.015), 0.04, 0.03, 0.01)
	at = was


## An opening for a belt in a wall that faces dir; pos = the middle of its threshold.
func port(pos: Vector3, dir: float, stone := FIELD, wide := 0.36, high := 0.34) -> void:
	var was := at
	at = was * Transform3D(Basis(Vector3.UP, dir), pos)
	use(stone, 1.12).gate(0.0, 0.0, wide, high, 0.04)
	at = was


# ----------------------------------------------------------------------------------------------

static func _shape(key: Array) -> Array:
	if not _shapes.has(key):
		var a := MeshBake.shape(key)
		_shapes[key] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]
	return _shapes[key]


## arrays = [points, normals, triangles]; shade: one per point, times the paint; colors: one per
## point instead of the paint; sway: how each point moves in the wind (see soft.gdshader).
func _add(arrays: Array, where: Transform3D, shade := PackedFloat32Array(), kind := 0.0, colors := PackedColorArray(), sway := PackedFloat32Array()) -> void:
	var x := at * where
	var first := _v.size()
	var points: PackedVector3Array = arrays[0]
	_v.append_array(x * points)
	_n.append_array(Transform3D(x.basis.inverse().transposed(), Vector3.ZERO) * (arrays[1] as PackedVector3Array))
	var own := 1.0 + rng.randf_range(-_vary, _vary)
	if colors.is_empty():
		colors = PackedColorArray()
		colors.resize(points.size())
		if shade.is_empty():
			colors.fill(_tone(own))
		else:
			for i in points.size():
				colors[i] = _tone(own * shade[i])
	_c.append_array(colors)
	var flat := PackedVector2Array()
	flat.resize(points.size())
	flat.fill(_surface)
	_uv.append_array(flat)
	flat.fill(Vector2(kind, _glow))
	for i in sway.size():
		flat[i].x = sway[i]
	_uv2.append_array(flat)
	for i in arrays[2] as PackedInt32Array:
		_idx.append(first + i)


func _tone(shade: float) -> Color:
	var c := Color(minf(_color.r * shade, 1.0), minf(_color.g * shade, 1.0), minf(_color.b * shade, 1.0)).linear_to_srgb()
	c.a = _stones
	return c
