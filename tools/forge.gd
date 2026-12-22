extends RefCounted
## What logo.gd and glyphs.gd forge things with: pieces drawn as outlines, and the holes in them.
## A piece is an Array[PackedVector2Array], in the drawing's own units, y pointing down.

const FINE := 8.0  ## outlines are worked on this many times larger, so that round corners are round


static func shape(points: Array) -> Array[PackedVector2Array]:
	return [PackedVector2Array(points)]


static func box(a: Vector2, b: Vector2) -> Array[PackedVector2Array]:
	return shape([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


## A disc, or an oval if it is given two radii.
static func disc(at: Vector2, r: float, ry := 0.0) -> Array[PackedVector2Array]:
	var out := PackedVector2Array()
	for i in 72:
		out.append(at + Vector2(cos(TAU * i / 72), sin(TAU * i / 72)) * Vector2(r, ry if ry > 0.0 else r))
	return [out]


static func ring(at: Vector2, r: float, wide: float) -> Array[PackedVector2Array]:
	return with_hole(disc(at, r + wide / 2), disc(at, r - wide / 2))


## A line of some width through some points; it closes if it ends where it began.
static func stroke(line: Array, wide: float) -> Array[PackedVector2Array]:
	var points := _scaled(PackedVector2Array(line), FINE)
	var ends := Geometry2D.END_BUTT
	if points[0] == points[-1]:
		points.remove_at(points.size() - 1)
		ends = Geometry2D.END_JOINED
	return _all_scaled(Geometry2D.offset_polyline(points, wide / 2 * FINE, Geometry2D.JOIN_MITER, ends), 1.0 / FINE)


## What is in a or in b.
static func unite(a: Array[PackedVector2Array], b: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	if a.is_empty():
		return b
	var out: Array[PackedVector2Array] = Geometry2D.merge_polygons(_outline(a), _outline(b))
	for pair in [[a, b], [b, a]]:
		for hole in _holes(pair[0]):  # what the other one does not fill stays open
			out.append_array(Geometry2D.clip_polygons(hole, _outline(pair[1])))
			for other in _holes(pair[1]):
				out.append_array(Geometry2D.intersect_polygons(hole, other))
	return out


## a with a hole in it, wholly inside it.
static func with_hole(a: Array[PackedVector2Array], hole: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	return a + hole


static func within(all: Array[PackedVector2Array], frame: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in all:
		out.append_array(Geometry2D.intersect_polygons(p, frame))
	return out


static func moved(all: Array[PackedVector2Array], by: Transform2D) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in all:
		out.append(by * p)
	return out


## The same piece with its corners worn round, those that point in and those that point out.
static func worn(all: Array[PackedVector2Array], r: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in all:
		var work: Array[PackedVector2Array] = [_scaled(p, FINE)]
		for by: float in [-r, 2.0 * r, -r]:
			var next: Array[PackedVector2Array] = []
			for q in work:
				next.append_array(Geometry2D.offset_polygon(q, by * FINE, Geometry2D.JOIN_ROUND))
			work = next
		out.append_array(_all_scaled(work, 1.0 / FINE))
	return out


## The edges of a piece as a shader wants them: each from xy to zw.
static func edges(all: Array[PackedVector2Array]) -> PackedVector4Array:
	var out := PackedVector4Array()
	for outline in all:
		for i in outline.size():
			out.append(Vector4(outline[i - 1].x, outline[i - 1].y, outline[i].x, outline[i].y))
	return out


## The picture a material paints, painted `finer` times larger and then scaled down.
static func bake(tree: SceneTree, mat: ShaderMaterial, size: Vector2i, finer := 3) -> Image:
	var view := SubViewport.new()
	view.size = size * finer
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := ColorRect.new()
	sheet.size = view.size
	sheet.material = mat
	view.add_child(sheet)
	tree.root.add_child(view)
	await tree.process_frame
	await tree.process_frame
	RenderingServer.force_draw(false)
	var img := view.get_texture().get_image()
	view.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return img


static func _scaled(p: PackedVector2Array, by: float) -> PackedVector2Array:
	return Transform2D.IDENTITY.scaled(Vector2(by, by)) * p


static func _all_scaled(all: Array[PackedVector2Array], by: float) -> Array[PackedVector2Array]:
	return moved(all, Transform2D.IDENTITY.scaled(Vector2(by, by)))


static func _outline(all: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := all[0]
	for p in all:
		if _area(p) > _area(best):
			best = p
	return best


static func _holes(all: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var outline := _outline(all)
	return all.filter(func(p: PackedVector2Array) -> bool: return p != outline)


static func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i - 1].cross(p[i])
	return absf(sum) * 0.5
