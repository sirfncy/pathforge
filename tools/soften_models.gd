extends SceneTree
## Makes softer, more organic versions of the 3D models that the scripts in view/ mention. Run
## it again after using a new model:
##   Godot --headless --path . --script tools/soften_models.gd
##
## Buildings and weapons (td, castle): every hard edge gets a narrow rounded bevel and gentle
## angles are smoothed, so stone and timber catch the light like worn material.
## Nature: trees, bushes and rocks are subdivided into round, slightly irregular shapes.
## Only the shapes are stored, in assets/soft; colours and textures stay with the originals
## (see Models.scene). Vertex colours on nature models: r = shade (darker low down and in the
## hollows), g = 1 on leaves, b = how much the wind moves the point.

const PACKS := {"td": "res://assets/kenney_td/", "nature": "res://assets/kenney_nature/",
	"castle": "res://assets/kenney_castle/"}
const OUT := "res://assets/soft/"

const CREASE := 40.0      ## degrees: gentler angles are smoothed, sharper ones bevelled
const BEVEL := 0.03       ## bevel width in tiles

enum { FLAT, SMOOTH, ROUND, HARD }


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + f))
	var code := ""
	for f in DirAccess.get_files_at("res://view"):
		if f.ends_with(".gd"):
			code += FileAccess.get_file_as_string("res://view/" + f)
	var t0 := Time.get_ticks_msec()
	var before := 0
	var after := 0
	for pack in PACKS:
		for f in DirAccess.get_files_at(PACKS[pack]):
			if not f.ends_with(".glb"):
				continue
			var name := "%s/%s" % [pack, f.get_basename()]
			if not code.contains('"%s"' % name):
				continue
			var inst: Node = (load(PACKS[pack] + f) as PackedScene).instantiate()
			var i := 0
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				var src: Mesh = (mi as MeshInstance3D).mesh
				var soft := _nature(src, f.get_basename()) if pack == "nature" else _bevel(src, BEVEL)
				before += _count(src)
				after += _count(soft)
				ResourceSaver.save(soft, "%s%s-%s-%d.res" % [OUT, pack, f.get_basename(), i], ResourceSaver.FLAG_COMPRESS)
				i += 1
			inst.free()
	print("Softened: %d -> %d triangles in %.1f s" % [before, after, (Time.get_ticks_msec() - t0) / 1000.0])
	quit()


static func _count(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n


# ---------------------------------------------------------------------------- reading meshes

## A mesh as welded points and triangles {v: 3 point ids, uv: 3 Vector2, s: surface}.
static func _read(mesh: Mesh) -> Dictionary:
	var pts: Array[Vector3] = []
	var ids := {}
	var tris := []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv = a[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, idx.size(), 3):
			var w := [0, 0, 0]
			var u := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			for k in 3:
				var p := v[idx[t + k]]
				var key := Vector3i((p * 5000.0).round())
				if not ids.has(key):
					ids[key] = pts.size()
					pts.append(p)
				w[k] = ids[key]
				if uv != null:
					u[k] = uv[idx[t + k]]
			if w[0] == w[1] or w[1] == w[2] or w[2] == w[0]:
				continue
			if _normal(pts[w[0]], pts[w[1]], pts[w[2]]) == Vector3.ZERO:
				continue
			tris.append({"v": w, "uv": u, "s": s})
	return {"pts": pts, "tris": _single_sided(pts, tris)}


## Kenney's tower kit has every triangle twice, once for each side: twice the work and
## flickering light. Keep the copy that faces out of the shape.
static func _single_sided(pts: Array[Vector3], tris: Array) -> Array:
	var twins := {}
	for t in tris:
		var key: Array = t.v.duplicate()
		key.sort()
		if not twins.has(key):
			twins[key] = []
		twins[key].append(t)
	if twins.size() == tris.size():
		return tris
	var shape := []
	for key in twins:
		shape.append(twins[key][0])
	# Neighbours face the same way; a whole surface is turned at once, by majority.
	var edges := _edges(shape)
	var flip := {}
	for seed_t in shape.size():
		if flip.has(seed_t):
			continue
		flip[seed_t] = false
		var region := [seed_t]
		var at := 0
		while at < region.size():
			var t: int = region[at]
			at += 1
			for k in 3:
				var l: Array = edges[_edge(shape[t].v[k], shape[t].v[(k + 1) % 3])]
				if l.size() != 2:
					continue
				var o: Array = l[1] if l[0][0] == t else l[0]
				if flip.has(o[0]):
					continue
				var same_way: bool = shape[o[0]].v[o[1]] == shape[t].v[k]
				flip[o[0]] = flip[t] != same_way
				region.append(o[0])
		var vote := 0.0
		for t in region:
			vote += _outward(pts, shape, t) * (-1.0 if flip[t] else 1.0)
		if vote < 0.0:
			for t in region:
				flip[t] = not flip[t]
	for t in shape.size():
		if flip[t]:
			var o: Dictionary = shape[t]
			shape[t] = {"v": [o.v[0], o.v[2], o.v[1]], "uv": [o.uv[0], o.uv[2], o.uv[1]], "s": o.s}
	return shape


## The triangle's area, positive if its normal points out of the shape, negative if into it.
static func _outward(pts: Array[Vector3], shape: Array, t: int) -> float:
	var a := pts[shape[t].v[0]] * 100.0
	var b := pts[shape[t].v[1]] * 100.0
	var c := pts[shape[t].v[2]] * 100.0
	var n := _normal(a, b, c)
	var from := (a + b + c) / 3.0 + n * 0.05
	var inside := 0
	for dir in [Vector3(0.31, 0.87, 0.39), Vector3(-0.62, 0.55, 0.56), Vector3(0.71, 0.33, -0.62)]:
		var hits := 0
		for o in shape:
			if Geometry3D.ray_intersects_triangle(from, dir, pts[o.v[0]] * 100.0, pts[o.v[1]] * 100.0, pts[o.v[2]] * 100.0) != null:
				hits += 1
		inside += hits % 2
	return (b - a).cross(c - a).length() * (-1.0 if inside >= 2 else 1.0)


## Outward normal of a triangle (Godot's front faces are clockwise).
static func _normal(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (c - a).cross(b - a)
	return n.normalized() if n.length_squared() > 1e-14 else Vector3.ZERO


static func _edge(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## edge -> [[triangle, corner it starts at], ...]
static func _edges(tris: Array) -> Dictionary:
	var out := {}
	for t in tris.size():
		for k in 3:
			var e := _edge(tris[t].v[k], tris[t].v[(k + 1) % 3])
			if not out.has(e):
				out[e] = []
			out[e].append([t, k])
	return out


class Out:
	## Collects triangles per surface and builds an ArrayMesh.
	var surf := {}

	func tri(s: int, p: Array, n: Array, uv: Array, col = null) -> void:
		if not surf.has(s):
			surf[s] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray(), "ids": {}, "i": PackedInt32Array()}
		var o: Dictionary = surf[s]
		for k in 3:
			var c: Color = col[k] if col != null else Color.WHITE
			var key := [Vector3i((p[k] * 20000.0).round()), Vector3i((n[k] * 100.0).round()), Vector2i((uv[k] * 4000.0).round()), c.to_rgba32()]
			if not o.ids.has(key):
				o.ids[key] = o.v.size()
				o.v.append(p[k])
				o.n.append(n[k])
				o.uv.append(uv[k])
				o.c.append(c)
			o.i.append(o.ids[key])

	func build(count: int, colours: bool) -> ArrayMesh:
		var m := ArrayMesh.new()
		for s in count:
			if not surf.has(s):
				# Keep the surface numbering: an empty surface becomes one invisible triangle.
				surf[s] = {"v": PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]), "n": PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]),
					"uv": PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), "c": PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]), "i": PackedInt32Array([0, 1, 2])}
			var o: Dictionary = surf[s]
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = o.v
			a[Mesh.ARRAY_NORMAL] = o.n
			a[Mesh.ARRAY_TEX_UV] = o.uv
			if colours:
				a[Mesh.ARRAY_COLOR] = o.c
			a[Mesh.ARRAY_INDEX] = o.i
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


# --------------------------------------------------------------- bevelled edges (buildings)

## Every sharp outer edge is cut back and bridged by a narrow strip whose normals turn from
## one side to the other, so it reads as rounded. Corners are filled the same way.
static func _bevel(mesh: Mesh, radius: float) -> ArrayMesh:
	var d := _read(mesh)
	var pts: Array[Vector3] = d.pts
	var tris: Array = d.tris
	var edges := _edges(tris)
	var fn: Array[Vector3] = []
	for t in tris:
		fn.append(_normal(pts[t.v[0]], pts[t.v[1]], pts[t.v[2]]))
	# What kind of edge each one is.
	var kind := {}
	var shortest := PackedFloat32Array()
	shortest.resize(pts.size())
	shortest.fill(INF)
	var crease := cos(deg_to_rad(CREASE))
	for e in edges:
		var l: Array = edges[e]
		var length := pts[e.x].distance_to(pts[e.y])
		kind[e] = HARD
		if l.size() == 2 and tris[l[0][0]].v[l[0][1]] != tris[l[1][0]].v[l[1][1]]:
			var a: int = l[0][0]
			var b: int = l[1][0]
			var dot := fn[a].dot(fn[b])
			if dot > 0.9996:
				kind[e] = FLAT
			elif dot > crease:
				kind[e] = SMOOTH
			else:
				var far: Vector3 = pts[tris[b].v[(l[1][1] + 2) % 3]]
				kind[e] = ROUND if fn[a].dot(far - pts[e.x]) < 0.0 else HARD  # inner corners stay
				if kind[e] == ROUND and _touched(pts, tris, fn, e):
					kind[e] = HARD  # another piece lies against it: rounding would open a gap
		if kind[e] != FLAT:
			shortest[e.x] = minf(shortest[e.x], length)
			shortest[e.y] = minf(shortest[e.y], length)
	# Walk round every point: move each face's corner back from its rounded edges.
	var corner_p := {}  # Vector2i(triangle, corner) -> position
	var corner_n := {}
	var fills := []     # corner polygons: [positions, normals, uv, surface]
	var done := {}
	for t in tris.size():
		for k in 3:
			if done.has(Vector2i(t, k)):
				continue
			var fan := _fan(tris, edges, kind, t, k)
			for c in fan.list:
				done[c] = true
			_corner(tris, pts, fn, kind, fan, radius, shortest, corner_p, corner_n, fills)
	var out := Out.new()
	for t in tris.size():
		var p := []
		var n := []
		for k in 3:
			p.append(corner_p[Vector2i(t, k)])
			n.append(corner_n[Vector2i(t, k)])
		out.tri(tris[t].s, p, n, tris[t].uv)
	for e in edges:
		if kind[e] != ROUND:
			continue
		var a: Vector2i = Vector2i(edges[e][0][0], edges[e][0][1])
		var b: Vector2i = Vector2i(edges[e][1][0], edges[e][1][1])
		var a1 := Vector2i(a.x, (a.y + 1) % 3)
		var b1 := Vector2i(b.x, (b.y + 1) % 3)
		# a runs start -> end, b runs end -> start. The strip is coloured like the upper face.
		var top := a if fn[a.x].y >= fn[b.x].y else b
		var uv: Vector2 = (tris[top.x].uv[0] + tris[top.x].uv[1] + tris[top.x].uv[2]) / 3.0
		_quad(out, tris[top.x].s, uv, [corner_p[a1], corner_p[a], corner_p[b1], corner_p[b]],
			[corner_n[a1], corner_n[a], corner_n[b1], corner_n[b]])
	for f in fills:
		for i in range(1, f[0].size() - 1):
			_facing(out, f[3], f[2], [f[0][0], f[0][i], f[0][i + 1]], [f[1][0], f[1][i], f[1][i + 1]])
	return out.build(mesh.get_surface_count(), false)


## Does the middle of the edge lie on a triangle that is not one of its own?
static func _touched(pts: Array[Vector3], tris: Array, fn: Array[Vector3], e: Vector2i) -> bool:
	for f in [0.5, 0.2, 0.8]:
		var m := pts[e.x].lerp(pts[e.y], f)
		for t in tris.size():
			var v: Array = tris[t].v
			var a := pts[v[0]]
			if absf(fn[t].dot(m - a)) > 0.002 or (v.has(e.x) and v.has(e.y)):
				continue
			var b := pts[v[1]] - a
			var c := pts[v[2]] - a
			var d := m - a
			var bb := b.dot(b)
			var bc := b.dot(c)
			var cc := c.dot(c)
			var den := bb * cc - bc * bc
			var u := (cc * d.dot(b) - bc * d.dot(c)) / den
			var w := (bb * d.dot(c) - bc * d.dot(b)) / den
			if u > -0.01 and w > -0.01 and u + w < 1.01:
				return true
	return false


static func _quad(out: Out, s: int, uv: Vector2, p: Array, n: Array) -> void:
	_facing(out, s, uv, [p[0], p[1], p[2]], [n[0], n[1], n[2]])
	_facing(out, s, uv, [p[0], p[2], p[3]], [n[0], n[2], n[3]])


## A triangle turned to face the way its normals point; slivers are dropped.
static func _facing(out: Out, s: int, uv: Vector2, p: Array, n: Array) -> void:
	var g := _normal(p[0], p[1], p[2])
	if g == Vector3.ZERO:
		return
	if g.dot(n[0] + n[1] + n[2]) < 0.0:
		p = [p[0], p[2], p[1]]
		n = [n[0], n[2], n[1]]
	out.tri(s, p, n, [uv, uv, uv])


## The triangles round one point, in order. {list: [Vector2i(triangle, corner)], closed}
static func _fan(tris: Array, edges: Dictionary, kind: Dictionary, t: int, k: int) -> Dictionary:
	var start := Vector2i(t, k)
	var c := start
	# Back up to an open edge, if there is one.
	while true:
		var prev := _across(tris, edges, c, false)
		if prev.x < 0 or prev == start:
			break
		c = prev
	var list := [c]
	var closed := false
	while true:
		var nxt := _across(tris, edges, list[-1], true)
		if nxt.x < 0:
			break
		if nxt == list[0]:
			closed = true
			break
		list.append(nxt)
	return {"list": list, "closed": closed}


## The neighbouring triangle corner across the edge leaving (forward) or entering the point.
static func _across(tris: Array, edges: Dictionary, c: Vector2i, forward: bool) -> Vector2i:
	var v: Array = tris[c.x].v
	var e := _edge(v[c.y], v[(c.y + 1) % 3]) if forward else _edge(v[(c.y + 2) % 3], v[c.y])
	var l: Array = edges[e]
	if l.size() != 2 or tris[l[0][0]].v[l[0][1]] == tris[l[1][0]].v[l[1][1]]:
		return Vector2i(-1, -1)
	var o: Array = l[1] if l[0][0] == c.x else l[0]
	# The neighbour runs along the shared edge the other way.
	return Vector2i(o[0], (o[1] + 1) % 3) if forward else Vector2i(o[0], o[1])


static func _corner(tris: Array, pts: Array[Vector3], fn: Array[Vector3], kind: Dictionary, fan: Dictionary,
		radius: float, shortest: PackedFloat32Array, corner_p: Dictionary, corner_n: Dictionary, fills: Array) -> void:
	var list: Array = fan.list
	var m := list.size()
	var v: int = tris[list[0].x].v[list[0].y]
	var at := pts[v]
	var out_kind := func(i: int) -> int:
		if i == m - 1 and not fan.closed:
			return HARD
		var c: Vector2i = list[i]
		return kind[_edge(tris[c.x].v[c.y], tris[c.x].v[(c.y + 1) % 3])]
	# Start at a real edge, so that flat faces are not split by the start of the walk.
	if fan.closed:
		for i in m:
			if out_kind.call(m - 1) != FLAT:
				break
			list.append(list.pop_front())
	var first := 0
	if fan.closed:
		for i in m:  # and, if possible, at one that breaks the shading
			if out_kind.call(m - 1) in [ROUND, HARD]:
				break
			list.append(list.pop_front())
	var closed_smooth: bool = fan.closed and not out_kind.call(m - 1) in [ROUND, HARD]
	# Smooth runs share a normal.
	var i0 := 0
	while i0 < m:
		var i1 := i0
		while i1 < m - 1 and not out_kind.call(i1) in [ROUND, HARD]:
			i1 += 1
		var sum := Vector3.ZERO
		for i in range(i0, i1 + 1):
			var c: Vector2i = list[i]
			var a: Vector3 = (pts[tris[c.x].v[(c.y + 1) % 3]] - at).normalized()
			var b: Vector3 = (pts[tris[c.x].v[(c.y + 2) % 3]] - at).normalized()
			sum += fn[c.x] * a.angle_to(b)
		for i in range(i0, i1 + 1):
			corner_n[list[i]] = sum.normalized() if sum.length_squared() > 1e-9 else fn[list[i].x]
		i0 = i1 + 1
	# Flat faces move as one.
	var poly_p := []
	var poly_n := []
	var limit := minf(radius, shortest[v] * 0.3)
	i0 = 0
	while i0 < m:
		var i1 := i0
		while i1 < m - 1 and out_kind.call(i1) == FLAT:
			i1 += 1
		var c0: Vector2i = list[i0]
		var c1: Vector2i = list[i1]
		var k_in: int = out_kind.call(i0 - 1) if i0 > 0 else (out_kind.call(m - 1) if fan.closed else HARD)
		var k_out: int = out_kind.call(i1)
		var n := fn[c0.x]
		var dir_in: Vector3 = (pts[tris[c0.x].v[(c0.y + 2) % 3]] - at).normalized()
		var dir_out: Vector3 = (pts[tris[c1.x].v[(c1.y + 1) % 3]] - at).normalized()
		var n_in := n.cross(dir_in).normalized()
		if n_in.dot(pts[tris[c0.x].v[(c0.y + 1) % 3]] - at) < 0.0:
			n_in = -n_in
		var n_out := fn[c1.x].cross(dir_out).normalized()
		if n_out.dot(pts[tris[c1.x].v[(c1.y + 2) % 3]] - at) < 0.0:
			n_out = -n_out
		var off := Vector3.ZERO
		if k_in == ROUND and k_out == ROUND:
			off = (n_in + n_out) / maxf(1.0 + n_in.dot(n_out), 0.5)
		elif k_in == ROUND:
			var s := dir_out.dot(n_in)
			off = dir_out / s if s > 0.35 else Vector3.ZERO
		elif k_out == ROUND:
			var s := dir_in.dot(n_out)
			off = dir_in / s if s > 0.35 else Vector3.ZERO
		off = (off * limit).limit_length(shortest[v] * 0.4)
		for i in range(i0, i1 + 1):
			corner_p[list[i]] = at + off
		if poly_p.is_empty() or poly_p[-1].distance_to(at + off) > 1e-5:
			poly_p.append(at + off)
			poly_n.append(corner_n[c0])
		i0 = i1 + 1
	if poly_p.size() > 1 and poly_p[0].distance_to(poly_p[-1]) < 1e-5:
		poly_p.pop_back()
		poly_n.pop_back()
	if poly_p.size() >= 3:
		var best: Vector2i = list[0]
		for c in list:
			if fn[c.x].y > fn[best.x].y:
				best = c
		var tuv: Array = tris[best.x].uv
		fills.append([poly_p, poly_n, (tuv[0] + tuv[1] + tuv[2]) / 3.0, tris[best.x].s])


# ------------------------------------------------------------------ round shapes (nature)

## Subdivides (Loop) into a round shape and gives it a slight irregularity. Leaves become
## billowing crowns, rocks weathered boulders; trunks only get smooth shading.
static func _nature(mesh: Mesh, name: String) -> ArrayMesh:
	var d := _read(mesh)
	var leaf := {}
	for s in mesh.get_surface_count():
		var col := (mesh.surface_get_material(s) as StandardMaterial3D).albedo_color
		leaf[s] = col.g > col.r * 1.15
	var tree := name.begins_with("tree")
	var pine := name.begins_with("tree_pine")
	var rock := name.begins_with("rock") or name.begins_with("stone")
	var plant := name.begins_with("grass") or name.begins_with("plant")
	var size := mesh.get_aabb().size
	var out := Out.new()
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 2
	noise.seed = hash(name)
	noise.frequency = 1.0
	# Every piece (a trunk, a crown, a boulder) on its own.
	for part in _parts(d.tris, leaf if tree else {}):
		var pts: Array[Vector3] = d.pts.duplicate()
		var tris: Array = part
		var leafy: bool = tree and leaf[tris[0].s]
		var box := _bounds(pts, tris)
		if leafy or rock:
			for l in (2 if tris.size() < 60 else 1):
				var r := _loop(pts, tris, 0.75 if pine else (0.0 if leafy else 0.35))
				pts = r.pts
				tris = r.tris
			# Loop shapes shrink: stretch back to the old outline.
			var now := _bounds(pts, tris)
			var used := _used(tris)
			for i in _open_points(tris):
				used.erase(i)  # where it meets another piece it stays put, so no gap opens
			for i in used:
				var q := pts[i] - now.position
				for ax in 3:
					q[ax] = q[ax] / maxf(now.size[ax], 0.0001) * box.size[ax]
				pts[i] = box.position + q
			var nrm := _smooth_normals(pts, tris)
			var amp := maxf(box.size.x, box.size.z) * (0.04 if pine else (0.075 if leafy else 0.06))
			var freq := (2.6 if leafy else 1.9) / maxf(maxf(box.size.x, box.size.z), 0.05)
			for i in used:
				var push := noise.get_noise_3dv(pts[i] * freq + Vector3(3.1, 7.7, 1.3)) * amp
				if rock:
					push *= smoothstep(0.0, 0.25, (pts[i].y - box.position.y) / maxf(box.size.y, 0.001))  # the foot stays put
				pts[i] += nrm[i] * push
		var smooth := _smooth_normals(pts, tris)
		var centre := box.get_center()
		for t in tris:
			var p := []
			var n := []
			var c := []
			for k in 3:
				var q: Vector3 = pts[t.v[k]]
				p.append(q)
				var nn: Vector3 = smooth[t.v[k]]
				if leafy and not pine:  # soft, cloud-like light on the crowns
					nn = nn.lerp((q - centre + Vector3(0, box.size.y * 0.15, 0)).normalized(), 0.35).normalized()
				n.append(nn)
				var h := clampf((q.y - box.position.y) / maxf(box.size.y, 0.001), 0.0, 1.0)
				var shade := 1.0
				if leafy:
					shade = lerpf(0.55, 1.12, pow(h, 0.7))
				elif rock:
					shade = lerpf(0.72, 1.06, pow(h, 0.6))
				elif plant:
					shade = lerpf(0.6, 1.1, h)
				var sway := clampf(q.y / maxf(size.y, 0.001), 0.0, 1.0)
				c.append(Color(clampf(shade * 0.8, 0.0, 1.0), 1.0 if leaf[t.s] else 0.0, sway * sway if tree or plant else 0.0, 1.0))
			out.tri(t.s, p, n, t.uv, c)
	return out.build(mesh.get_surface_count(), true)


static func _used(tris: Array) -> Dictionary:
	var used := {}
	for t in tris:
		for i in t.v:
			used[i] = true
	return used


static func _bounds(pts: Array[Vector3], tris: Array) -> AABB:
	var box := AABB(pts[tris[0].v[0]], Vector3.ZERO)
	for i in _used(tris):
		box = box.expand(pts[i])
	return box


static func _open_points(tris: Array) -> Dictionary:
	var out := {}
	var edges := _edges(tris)
	for e in edges:
		if edges[e].size() == 1:
			out[e.x] = true
			out[e.y] = true
	return out


## Triangles grouped into connected pieces (by shared points). kinds: surface -> kind;
## surfaces of different kinds are never in the same piece.
static func _parts(tris: Array, kinds := {}) -> Array:
	if not kinds.is_empty():
		var by_kind := {}
		for t in tris:
			var k = kinds[t.s]
			if not by_kind.has(k):
				by_kind[k] = []
			by_kind[k].append(t)
		var all := []
		for k in by_kind:
			all.append_array(_parts(by_kind[k]))
		return all
	var parent := {}
	var find := func(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	for t in tris:
		for i in t.v:
			if not parent.has(i):
				parent[i] = i
	for t in tris:
		var a: int = find.call(t.v[0])
		for k in [1, 2]:
			var b: int = find.call(t.v[k])
			parent[b] = a
	var groups := {}
	for t in tris:
		var g: int = find.call(t.v[0])
		if not groups.has(g):
			groups[g] = []
		groups[g].append(t)
	return groups.values()


static func _smooth_normals(pts: Array[Vector3], tris: Array) -> Dictionary:
	var out := {}
	for t in tris:
		var a: Vector3 = pts[t.v[0]]
		var b: Vector3 = pts[t.v[1]]
		var c: Vector3 = pts[t.v[2]]
		var n := (c - a).cross(b - a)  # weighted by area
		for i in t.v:
			out[i] = out.get(i, Vector3.ZERO) + n
	for i in out:
		out[i] = (out[i] as Vector3).normalized() if out[i] != Vector3.ZERO else Vector3.UP
	return out


## One round of Loop subdivision. crease: 0 = fully round, 1 = sharp edges stay sharp.
static func _loop(pts: Array[Vector3], tris: Array, crease: float) -> Dictionary:
	var edges := _edges(tris)
	var out: Array[Vector3] = pts.duplicate()
	var near := {}    # point -> neighbours
	var border := {}  # points on an open edge: they stay where they are
	var sharp := {}   # point -> neighbours along a sharp edge
	var mid := {}
	for e in edges:
		var l: Array = edges[e]
		for pair in [[e.x, e.y], [e.y, e.x]]:
			if not near.has(pair[0]):
				near[pair[0]] = []
			near[pair[0]].append(pair[1])
		var half := (pts[e.x] + pts[e.y]) * 0.5
		var p := half
		if l.size() == 2:
			var c: Vector3 = pts[tris[l[0][0]].v[(l[0][1] + 2) % 3]]
			var o: Vector3 = pts[tris[l[1][0]].v[(l[1][1] + 2) % 3]]
			p = (pts[e.x] + pts[e.y]) * 0.375 + (c + o) * 0.125
			var ta: Array = tris[l[0][0]].v
			var tb: Array = tris[l[1][0]].v
			if crease > 0.0 and _normal(pts[ta[0]], pts[ta[1]], pts[ta[2]]).dot(_normal(pts[tb[0]], pts[tb[1]], pts[tb[2]])) < 0.77:
				p = p.lerp(half, crease)
				for pair in [[e.x, e.y], [e.y, e.x]]:
					if not sharp.has(pair[0]):
						sharp[pair[0]] = []
					sharp[pair[0]].append(pair[1])
		elif l.size() == 1:
			border[e.x] = true
			border[e.y] = true
		mid[e] = out.size()
		out.append(p)
	for i in near:
		if border.has(i):
			continue
		var n: int = near[i].size()
		var beta := 0.1875 if n == 3 else 3.0 / (8.0 * n)
		var sum := Vector3.ZERO
		for j in near[i]:
			sum += pts[j]
		var p := pts[i] * (1.0 - n * beta) + sum * beta
		if sharp.has(i) and sharp[i].size() >= 2:
			var keep := pts[i] * 0.75 + (pts[sharp[i][0]] + pts[sharp[i][1]]) * 0.125 if sharp[i].size() == 2 else pts[i]
			p = p.lerp(keep, crease)
		out[i] = p
	var res := []
	for t in tris:
		var v: Array = t.v
		var u: Array = t.uv
		var m := [mid[_edge(v[0], v[1])], mid[_edge(v[1], v[2])], mid[_edge(v[2], v[0])]]
		var w := [(u[0] + u[1]) * 0.5, (u[1] + u[2]) * 0.5, (u[2] + u[0]) * 0.5]
		res.append({"v": [v[0], m[0], m[2]], "uv": [u[0], w[0], w[2]], "s": t.s})
		res.append({"v": [m[0], v[1], m[1]], "uv": [w[0], u[1], w[1]], "s": t.s})
		res.append({"v": [m[2], m[1], v[2]], "uv": [w[2], w[1], u[2]], "s": t.s})
		res.append({"v": [m[0], m[1], m[2]], "uv": [w[0], w[1], w[2]], "s": t.s})
	return {"pts": out, "tris": res}
