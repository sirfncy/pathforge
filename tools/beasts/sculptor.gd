extends RefCounted
## Sculpts a creature out of rounded forms that flow into each other, like clay on a wire: a
## distance field, turned into an even net of faces (surface nets) that the baker thins out where
## it is flat. Lengths are in tiles, the creature looks along +Z and stands on y = 0.

const FAR := 100.0
const BLOCK := 8  ## the space is searched in cubes of this many cells
enum { BALL, LIMB, ROCK, CLOAK }


class Form:
	var kind := BALL
	var a: Vector3          ## the middle of a ball, or where a limb or a cloak begins
	var span: Vector3       ## limb: from there to its other end; cloak: from there to its hem
	var along: Vector3
	var ra: float
	var rb: float
	var flat: Vector3       ## a limb may be flattened along this direction …
	var thin := 1.0         ## … to this share of its width
	var turn: Basis         ## balls and rocks: how it is turned
	var inv: Vector3
	var inv2: Vector3
	var core: float
	var facets: Array[Vector4] = []  ## rocks: a plane per face
	var folds := 0          ## cloaks: how many, how deep …
	var fold := 0.0
	var ragged := 0.0       ## … and how far the rags hang apart
	var mid: Vector3        ## a ball round all of it
	var reach: float
	var blend: float
	var joint: int
	var paint: Color
	var paint2: Color
	var rim: Color          ## balls: the colour of the edge, seen from above
	var rough: float
	var heat: float         ## 0..1: fire in its cracks, more: it glows all over
	var carve := false


class Joint:
	var pivot: Vector3
	var parent := 0
	var axis := Vector3.RIGHT
	var amp := 0.0
	var phase := 0.0
	var cycles := 1.0
	var lift := 0.0
	var limp := 0.0
	var soft := 0.08        ## how far from the parent it moves with it all the way


var forms: Array[Form] = []
var joints: Array[Joint] = [Joint.new()]
var eyes := PackedVector4Array()    ## per pair: the middle and half the height, the way outwards and half the width
var sheets: Array[Dictionary] = []  ## thin skins (see skin)
var chip := 0.0                     ## how much the surface is chipped, like stone
var tone: Callable                  ## (spot, normal, colour) -> colour: markings
var noise := FastNoiseLite.new()
var _paired := {}


func _init() -> void:
	noise.seed = 3
	noise.frequency = 1.0


# ------------------------------------------------------------ describing a creature

## A joint. more: cycles, lift (bends this way only, while the limb swings forward), limp (how it
## hangs in death), soft. With `pair` there is one on each side, the right one that much later in
## the stride (its number is the left one's + 1).
func joint(pivot: Vector3, parent := 0, axis := Vector3.RIGHT, amp := 0.0, phase := 0.0, more := {}) -> int:
	var j := Joint.new()
	j.pivot = pivot
	j.parent = parent
	j.axis = axis.normalized()
	j.amp = amp
	j.phase = phase
	for key in more:
		if key != "pair":
			j.set(key, more[key])
	joints.append(j)
	var id := joints.size() - 1
	if more.has("pair"):
		var r := Joint.new()
		for key in ["amp", "cycles", "lift", "limp", "soft"]:
			r.set(key, j.get(key))
		r.pivot = pivot * Vector3(-1, 1, 1)
		r.axis = j.axis * Vector3(1, -1, -1)
		r.parent = parent + 1 if _paired.has(parent) else parent
		r.phase = phase + float(more.pair)
		joints.append(r)
		_paired[id] = true
	return id


## A pair of eyes: long slits, higher at the outer end if `out` points up.
func eye(at: Vector3, out: Vector3, wide: float, high: float) -> void:
	var a := out.normalized()
	eyes.append(Vector4(at.x, at.y, at.z, high))
	eyes.append(Vector4(a.x, a.y, a.z, wide))


## An egg. more: tilt (degrees), joint, blend, heat, rough, rim, carve (takes away from the forms
## before it), pair (one on each side).
func ball(at: Vector3, radii: Vector3, paint: Color, more := {}) -> void:
	for side in _sides(more):
		var f := Form.new()
		_place(f, at, radii, more, side)
		f.core = -minf(radii.x, minf(radii.y, radii.z))
		f.reach = maxf(radii.x, maxf(radii.y, radii.z))
		_finish(f, paint, paint, more, side == 1)


## A boulder with hewn faces, never two alike. more: as for balls, and seed.
func rock(at: Vector3, radii: Vector3, paint: Color, more := {}) -> void:
	for side in _sides(more):
		var f := Form.new()
		f.kind = ROCK
		_place(f, at, radii, more, side)
		f.core = minf(radii.x, minf(radii.y, radii.z))
		f.reach = radii.length()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(at) + int(more.get("seed", 0)) + side * 7
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					var n := Vector3(x, y, z)
					if n == Vector3.ZERO or (absi(x) + absi(y) + absi(z) == 2 and rng.randf() < 0.45):
						continue
					n = (n.normalized() + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.5).normalized()
					var off := rng.randf_range(0.8, 1.0)
					f.facets.append(Vector4(n.x, n.y, n.z, off))
		_finish(f, paint, paint, more, side == 1)


## A limb, tail, neck or horn through these points, as thick as radii say. more: as for balls, and
## joints (one for each stretch), paint2 (its colour at the end), flat and thin.
func limb(points: Array, radii: Array, paint: Color, more := {}) -> void:
	var last := points.size() - 2
	var paint2: Color = more.get("paint2", paint)
	for i in last + 1:
		for side in _sides(more):
			var m := Vector3(-1 if side == 1 else 1, 1, 1)
			var f := Form.new()
			f.kind = LIMB
			f.a = points[i] * m
			f.span = points[i + 1] * m - f.a
			f.along = f.span / maxf(f.span.length_squared(), 1e-6)
			f.ra = radii[i]
			f.rb = radii[i + 1]
			f.mid = f.a + f.span * 0.5
			f.reach = f.span.length() * 0.5 + maxf(f.ra, f.rb)
			if more.has("flat"):
				f.flat = ((more.flat as Vector3) * m).normalized()
				f.thin = more.get("thin", 0.3)
			var own := more
			if more.has("joints"):
				own = more.duplicate()
				own["joint"] = more.joints[i]
			_finish(f, paint.lerp(paint2, float(i) / (last + 1)), paint.lerp(paint2, float(i + 1) / (last + 1)), own, side == 1)


## A curved horn, claw or spike: from `at`, first along `way`, bending towards `bend`.
func horn(at: Vector3, way: Vector3, bend: Vector3, length: float, width: float, paint: Color, more := {}) -> void:
	var points := [at]
	var radii := [width]
	var steps: int = more.get("steps", 4)
	var dir := way.normalized()
	for i in steps:
		at += dir * length / steps
		dir = (dir + bend * (1.0 / steps)).normalized()
		points.append(at)
		radii.append(width * (1.0 - pow(float(i + 1) / steps, 1.25)))
	limb(points, radii, paint, more)


## Cloth that hangs in folds from `at` down to `hem`, and ends in rags. more: as for balls, and
## paint2, folds, fold (how deep), ragged (how far apart the rags hang, as a share of its length).
func cloak(at: Vector3, hem: Vector3, ra: float, rb: float, paint: Color, more := {}) -> void:
	var f := Form.new()
	f.kind = CLOAK
	f.a = at
	f.span = hem - at
	f.ra = ra
	f.rb = rb
	f.folds = more.get("folds", 7)
	f.fold = more.get("fold", 0.12)
	f.ragged = more.get("ragged", 0.3)
	f.mid = at + f.span * 0.5
	f.reach = f.span.length() * 0.5 + maxf(ra, rb) * 1.2
	_finish(f, paint, more.get("paint2", paint), more, false)


## A thin skin stretched between two edges, given as rows of points from one edge to the other.
## wing: [inner joint, outer joint, x where the outer one takes over].
func skin(rows: Array, paint: Color, paint2: Color, wing: Array, pair := true) -> void:
	sheets.append({"rows": rows, "paint": paint, "paint2": paint2, "wing": wing, "pair": pair})


func _sides(more: Dictionary) -> int:
	return 2 if more.get("pair", false) else 1


func _place(f: Form, at: Vector3, radii: Vector3, more: Dictionary, side: int) -> void:
	var t: Vector3 = more.get("tilt", Vector3.ZERO)
	if side == 1:
		at.x = -at.x
		t = Vector3(t.x, -t.y, -t.z)
	f.a = at
	f.mid = at
	f.turn = Basis.from_euler(t * PI / 180.0).inverse()
	f.inv = Vector3.ONE / radii
	f.inv2 = f.inv * f.inv


func _finish(f: Form, paint: Color, paint2: Color, more: Dictionary, right: bool) -> void:
	f.paint = paint
	f.paint2 = paint2
	f.blend = more.get("blend", 0.05)
	f.joint = more.get("joint", 0)
	if right and _paired.has(f.joint):
		f.joint += 1
	f.heat = more.get("heat", 0.0)
	f.rough = more.get("rough", 0.85)
	f.rim = more.get("rim", Color(0, 0, 0, 0))
	f.carve = more.get("carve", false)
	forms.append(f)


# ------------------------------------------------------------ from the description to a mesh

static func _dist(f: Form, p: Vector3) -> float:
	var q := p - f.a
	match f.kind:
		LIMB:
			if f.thin < 1.0:
				q += f.flat * (q.dot(f.flat) * (1.0 / f.thin - 1.0))
			var t := clampf(q.dot(f.along), 0.0, 1.0)
			return ((q - f.span * t).length() - lerpf(f.ra, f.rb, t)) * f.thin
		BALL:
			q = f.turn * q
			var k := (q * f.inv).length()
			return k * (k - 1.0) / (q * f.inv2).length() if k > 0.001 else f.core
		ROCK:
			q = (f.turn * q) * f.inv
			var d := -FAR
			for n in f.facets:
				var e := n.x * q.x + n.y * q.y + n.z * q.z - n.w
				var h := maxf(0.07 - absf(d - e), 0.0) / 0.07  # hewn, but worn
				d = maxf(d, e) + h * h * 0.0175
			return d * f.core
		_:
			var t := clampf(q.y / f.span.y, 0.0, 1.0)
			q -= Vector3(f.span.x, 0.0, f.span.z) * t * t
			var angle := atan2(q.x, q.z)
			var r := lerpf(f.ra, f.rb, t) * (1.0 + f.fold * t * (cos(angle * f.folds + 0.9) * 0.65 + cos(angle * (f.folds * 2 - 1) - 0.4) * 0.35))
			var u := angle / TAU * (f.folds + 4) + 0.3
			var strip := absf(fposmod(u, 1.0) * 2.0 - 1.0)
			var long := 1.0 - f.ragged * (0.75 * strip + 0.5 * absf(sin(floorf(u) * 2.3 + 0.7)))
			return maxf((Vector2(q.x, q.z).length() - r) * 0.75, maxf(f.span.y * long - q.y, q.y) * 0.75)


func _field(p: Vector3, near: Array[Form]) -> float:
	var d := FAR
	for f in near:
		var e := _dist(f, p)
		if f.carve:
			var h := maxf(f.blend - absf(d + e), 0.0) / f.blend
			d = maxf(d, -e) + h * h * f.blend * 0.25
		else:
			var h := maxf(f.blend - absf(d - e), 0.0) / f.blend
			d = minf(d, e) - h * h * f.blend * 0.25
	if chip > 0.0:
		d += (absf(noise.get_noise_3dv(p * 7.0)) - 0.15) * chip
	return d


func _near(at: Vector3, reach: float) -> Array[Form]:
	var near: Array[Form] = []
	for f in forms:
		if f.mid.distance_to(at) - f.reach - f.blend < reach:
			near.append(f)
	return near


## Nothing may be thinner than the net can hold, or it tears into crumbs.
func _thicken(least: float) -> void:
	for f in forms:
		if f.kind == LIMB:
			f.ra = maxf(f.ra, least)
			f.rb = maxf(f.rb, least)
			f.thin = clampf(maxf(f.thin, least / maxf(f.ra, f.rb)), 0.0, 1.0)


## The finished surface: vertices, normals, colours (+ openness), joints (UV) and heat and
## roughness (UV2), as arrays for a mesh.
func arrays(cell: float) -> Array:
	_thicken(cell * 0.75)
	var box := AABB(forms[0].mid, Vector3.ZERO)
	for f in forms:
		if not f.carve:
			var r := Vector3.ONE * (f.reach + 0.03)
			box = box.merge(AABB(f.mid - r, r * 2.0))
	var blocks := Vector3i((box.size / cell / BLOCK).ceil())
	var nx := blocks.x * BLOCK + 1
	var ny := blocks.y * BLOCK + 1
	var nz := blocks.z * BLOCK + 1
	var from := box.position
	var dist := PackedFloat32Array()
	dist.resize(nx * ny * nz)
	dist.fill(FAR)
	var half := cell * BLOCK * 0.5
	var active: Array[Vector3i] = []
	var near_of := {}
	for bz in blocks.z:
		for by in blocks.y:
			for bx in blocks.x:
				var c := from + (Vector3(bx, by, bz) * BLOCK + Vector3.ONE * BLOCK * 0.5) * cell
				var near := _near(c, half * 1.75 + 0.03)
				if near.is_empty() or absf(_field(c, near)) > half * 2.6 + 0.04:
					continue
				var b := Vector3i(bx, by, bz)
				active.append(b)
				near_of[b] = near
				for z in range(bz * BLOCK, bz * BLOCK + BLOCK + 1):
					for y in range(by * BLOCK, by * BLOCK + BLOCK + 1):
						var i := (z * ny + y) * nx + bx * BLOCK
						for x in range(bx * BLOCK, bx * BLOCK + BLOCK + 1):
							if dist[i] == FAR:
								dist[i] = _field(from + Vector3(x, y, z) * cell, near)
							i += 1
	# One vertex in every cell the surface runs through, in the middle of where it crosses.
	var corner := [0, 1, nx, nx + 1, nx * ny, nx * ny + 1, nx * ny + nx, nx * ny + nx + 1]
	var spot: Array[Vector3] = []
	for k in 8:
		spot.append(Vector3(k & 1, (k >> 1) & 1, k >> 2))
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	var index := {}
	var verts := PackedVector3Array()
	var nears: Array = []
	for b in active:
		for z in range(b.z * BLOCK, b.z * BLOCK + BLOCK):
			for y in range(b.y * BLOCK, b.y * BLOCK + BLOCK):
				for x in range(b.x * BLOCK, b.x * BLOCK + BLOCK):
					var i := (z * ny + y) * nx + x
					var inside := 0
					for k in 8:
						if dist[i + corner[k]] < 0.0:
							inside += 1
					if inside == 0 or inside == 8:
						continue
					var sum := Vector3.ZERO
					var n := 0
					for e in edges:
						var d0 := dist[i + corner[e[0]]]
						var d1 := dist[i + corner[e[1]]]
						if (d0 < 0.0) != (d1 < 0.0):
							sum += spot[e[0]].lerp(spot[e[1]], d0 / (d0 - d1))
							n += 1
					index[i] = verts.size()
					verts.append(from + (Vector3(x, y, z) + sum / n) * cell)
					nears.append(near_of[b])
	var tris := PackedInt32Array()
	var steps := [[1, nx, nx * ny], [nx, nx * ny, 1], [nx * ny, 1, nx]]
	for i: int in index:
		for s in steps:
			var inside: bool = dist[i] < 0.0
			if inside == (dist[i + s[0]] < 0.0):
				continue
			var q := [i, i - s[1], i - s[1] - s[2], i - s[2]]
			if not (index.has(q[1]) and index.has(q[2]) and index.has(q[3])):
				continue
			for t in ([0, 1, 2, 0, 2, 3] if not inside else [0, 2, 1, 0, 3, 2]):
				tris.append(index[q[t]])
	return _dress(verts, nears, tris, cell)


## Gives every vertex its place on the true surface, its normal, colour, joint and heat.
func _dress(verts: PackedVector3Array, nears: Array, tris: PackedInt32Array, cell: float) -> Array:
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var h := cell * 0.5
	for i in verts.size():
		var p := verts[i]
		var near: Array[Form] = nears[i]
		var n := _slope(p, near, h)
		p -= n * clampf(_field(p, near), -cell, cell)
		verts[i] = p
		n = _slope(p, near, h)
		normals.append(n)
		var best := FAR
		var own: Form = null
		var by_joint := {}
		var far := PackedFloat32Array()
		var hollow: Form = null
		for f in near:
			var e := _dist(f, p)
			far.append(e)
			if f.carve:
				if absf(e) < cell * 0.7:
					hollow = f
				continue
			if e < best:
				best = e
				own = f
			by_joint[f.joint] = minf(by_joint.get(f.joint, FAR), e)
		var col := Color(0, 0, 0)
		var heat := 0.0
		var rough := 0.0
		var sum := 0.0
		for k in near.size():
			var f: Form = near[k]
			if f.carve or far[k] > best + 0.06:
				continue
			var w := exp((best - far[k]) / minf(0.007, f.blend * 0.4))
			var c := f.paint
			if f.kind == LIMB and f.paint != f.paint2:
				c = f.paint.lerp(f.paint2, clampf((p - f.a).dot(f.along), 0.0, 1.0))
			elif f.kind == CLOAK:
				c = f.paint.lerp(f.paint2, clampf((p.y - f.a.y) / f.span.y, 0.0, 1.0))
			elif f.rim.a > 0.0:
				var q := (f.turn * (p - f.a)) * f.inv
				c = c.lerp(Color(f.rim, 1.0), smoothstep(0.62, 0.95, Vector2(q.x, q.z).length()) * f.rim.a)
			col += c * w
			heat += f.heat * w
			rough += f.rough * w
			sum += w
		col /= sum
		heat /= sum
		rough /= sum
		if hollow != null:
			col = hollow.paint
			heat = hollow.heat
		if tone.is_valid():
			col = tone.call(p, n, col)
		if own.kind == CLOAK and hollow == null:
			rough = 2.0 + pow(clampf((p.y - own.a.y) / own.span.y, 0.0, 1.0), 1.5)
		var hidden := 0.0
		for s: float in [0.025, 0.06, 0.11, 0.18]:
			hidden += clampf(1.0 - _field(p + n * s, near) / s, 0.0, 1.0) * 0.34
		var j := own.joint
		var firm := 1.0
		if j > 0:
			var up: float = by_joint.get(joints[j].parent, FAR)
			firm = smoothstep(0.0, joints[j].soft, up - by_joint[j])
		col.a = clampf(1.0 - hidden * 0.72, 0.0, 1.0)
		colors.append(col)
		uv.append(Vector2(j, firm))
		uv2.append(Vector2(heat, rough))
	for s in sheets:
		for side in (2 if s.pair else 1):
			_add_sheet(s, side == 1, verts, normals, colors, uv, uv2, tris)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_INDEX] = tris
	return out


func _slope(p: Vector3, near: Array[Form], h: float) -> Vector3:
	var a := Vector3(1, -1, -1)
	var b := Vector3(-1, -1, 1)
	var c := Vector3(-1, 1, -1)
	return (a * _field(p + a * h, near) + b * _field(p + b * h, near) + c * _field(p + c * h, near) \
		+ Vector3.ONE * _field(p + Vector3.ONE * h, near)).normalized()


func _add_sheet(s: Dictionary, right: bool, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		uv: PackedVector2Array, uv2: PackedVector2Array, tris: PackedInt32Array) -> void:
	var rows: Array = s.rows
	var wide: int = rows[0].size()
	var m := Vector3(-1 if right else 1, 1, 1)
	for face in 2:  # both sides of the skin
		var start := verts.size()
		for r in rows.size():
			for k in wide:
				var p: Vector3 = rows[r][k]
				var along: Vector3 = rows[r][mini(k + 1, wide - 1)] - rows[r][maxi(k - 1, 0)]
				var across: Vector3 = rows[mini(r + 1, rows.size() - 1)][k] - rows[maxi(r - 1, 0)][k]
				var n := along.cross(across).normalized() * m
				if n.y < 0.0:
					n = -n
				if face == 1:
					n = -n
				var wing: Array = s.wing
				var outer: bool = p.x > wing[2]
				verts.append(p * m + n * 0.004)
				normals.append(n)
				var c: Color = (s.paint as Color).lerp(s.paint2, float(r) / (rows.size() - 1))
				c.a = 0.85 if face == 0 else 0.45
				colors.append(c)
				uv.append(Vector2(wing[1 if outer else 0] + (1 if right else 0),
					smoothstep(wing[2], wing[2] + 0.12, p.x) if outer else smoothstep(0.02, 0.2, p.x)))
				uv2.append(Vector2(0.0, 0.8))
		for r in rows.size() - 1:
			for k in wide - 1:
				var q := [start + r * wide + k, start + r * wide + k + 1, start + (r + 1) * wide + k + 1, start + (r + 1) * wide + k]
				var up := (verts[q[1]] - verts[q[0]]).cross(verts[q[2]] - verts[q[0]]).dot(normals[q[0]]) > 0.0
				for t in ([0, 2, 1, 0, 3, 2] if up else [0, 1, 2, 0, 2, 3]):
					tris.append(q[t])
