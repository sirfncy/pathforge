class_name MeshBake
extends RefCounted
## Merges the still parts of a building into one mesh with one shared material, so that a
## tower of thirty parts costs one draw call and equal buildings are drawn together. Colours,
## roughness and glow are written into the vertices (see view/shaders/soft.gdshader); boxes,
## cylinders and balls get rounded edges on the way. Moving parts keep their own nodes.

const SHADER := preload("res://view/shaders/soft.gdshader")
## Parts that the game looks up by name and moves.
const NAMED := ["arrow", "arrow_l", "arrow_r", "string_l", "string_r", "barrel", "arm", "catapult"]
const MOSS := Color(0.24, 0.34, 0.12)

static var _material: ShaderMaterial
static var _parts := {}    ## [mesh, surface, look] -> [id, ArrayMesh]
static var _merged := {}   ## [part, transform, part, transform, ...] -> ArrayMesh
static var _images := {}   ## texture -> Image


static func clear_cache() -> void:
	_material = null
	_noise = null
	_parts.clear()
	_merged.clear()
	_by_id.clear()
	_images.clear()


## The one material of everything baked.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("noise", soft_noise())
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
## turn, bob, flicker or are looked up later; what hangs under them is merged per node.
static func flatten(root: Node3D, moving := {}) -> void:
	var todo: Array[Node3D] = [root]
	while not todo.is_empty():
		var rigid: Node3D = todo.pop_back()
		var solid := []  # [part id, transform, part id, transform, ...]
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
		if moving.has(n) or n.has_meta("anim") or String(n.name) in NAMED or not n.visible:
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


## Add a mesh's surfaces to the lists. False (and nothing added) if one of them cannot be baked.
static func _take(mi: MeshInstance3D, x: Transform3D, solid: Array, light: Array) -> bool:
	var found := []
	for s in mi.mesh.get_surface_count():
		var p := part(mi.mesh, s, mi.get_active_material(s), x)
		if p.is_empty():
			return false
		found.append_array(p)
	(light if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else solid).append_array(found)
	return true


## One mesh out of a list of [part id, transform, ...]; equal lists share the same mesh.
static func merged(list: Array) -> ArrayMesh:
	if not _merged.has(list):
		_merged[list.duplicate()] = join(list)
	return _merged[list]


static var _by_id: Array[ArrayMesh] = []


static func join(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, list.size(), 2):
		st.append_from(_by_id[list[i]], 0, list[i + 1])
	var out := st.commit()
	out.surface_set_material(0, material())
	return out


## The baked version of one surface: [part id, transform], or [] if its material is special
## (see-through, animated, ...). Scaled boxes and rods are made at their real size.
static func part(mesh: Mesh, surface: int, mat: Material, x: Transform3D) -> Array:
	if mat == _material and _material != null:  # already baked: used as it is
		var done := [mesh, surface]
		if not _parts.has(done):
			_parts[done] = _add(mesh as ArrayMesh)
		return [_parts[done], x]
	var look := _look(mat)
	if look.is_empty():
		return []
	var shape: Variant = mesh
	var at := x
	if mesh is PrimitiveMesh:
		shape = _primitive(mesh, x)
		if shape[0] != "other":
			at = Transform3D(x.basis.orthonormalized(), x.origin)
			if x.basis.determinant() < 0.0:
				at.basis = at.basis * Basis.from_scale(Vector3(-1, 1, 1))
	var key := [shape, surface, look]
	if not _parts.has(key):
		var a: Array = mesh.surface_get_arrays(surface) if not shape is Array or shape[0] == "other" else _shape(shape)
		_parts[key] = _add(_coloured(a, look, mesh))
	return [_parts[key], at]


static func _add(m: ArrayMesh) -> int:
	_by_id.append(m)
	return _by_id.size() - 1


## What a material looks like, by value: [colour, texture, tint, saturation, variation, rough,
## metal, glow, vertex colours]; [] if it cannot be baked.
static func _look(mat: Material) -> Array:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if not Models.is_natural(sm):
			return []
		return [sm.get_shader_parameter("base"), sm.get_shader_parameter("tex"), sm.get_shader_parameter("tint"),
			sm.get_shader_parameter("saturation"), sm.get_shader_parameter("variation"), 0.88, 0.0, 0.0, false]
	var m := mat as StandardMaterial3D
	if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.no_depth_test or m.next_pass != null \
			or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or m.normal_enabled or m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
		return []
	var glow := 0.0
	var col := m.albedo_color
	if m.emission_enabled:
		glow = m.emission_energy_multiplier
		if glow >= 1.0:  # a lamp: the colour it shines in
			col = m.emission
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		var peak := maxf(maxf(col.r, col.g), maxf(col.b, 1.0))
		col = Color(col.r / peak, col.g / peak, col.b / peak)
		glow = maxf(glow, 0.45 * peak)
	return [col, m.albedo_texture, null, 1.0, 0.0, m.roughness, m.metallic, glow, m.vertex_color_use_as_albedo]


# ------------------------------------------------------------------------ colours into vertices

static func _coloured(a: Array, look: Array, mesh: Mesh) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv = a[Mesh.ARRAY_TEX_UV]
	var vc = a[Mesh.ARRAY_COLOR]
	var nature: bool = mesh.get_meta("nature", false)
	var rock: bool = mesh.get_meta("rock", false)
	var img: Image = _image(look[1]) if look[1] != null and uv != null else null
	var base: Color = (look[0] as Color).srgb_to_linear()
	var tint = (look[2] as Color).srgb_to_linear() if look[2] != null else null
	var sat: float = look[3]
	# Masonry only on stone: timber (more of its own colour kept) stays plain.
	var bricks: float = look[4] if sat < 0.2 else 0.0
	var leafy: float = mesh.get_meta("leafy", 0.0)
	var size := Vector2(img.get_size()) if img != null else Vector2.ONE
	var cols := PackedColorArray()
	var surf := PackedVector2Array()
	var extra := PackedVector2Array()
	cols.resize(v.size())
	surf.resize(v.size())
	extra.resize(v.size())
	surf.fill(Vector2(look[5], look[6]))
	extra.fill(Vector2(-1.0 if bricks > 0.0 and mesh.get_meta("round", false) else leafy, look[7]))
	var moss := MOSS.srgb_to_linear()
	for i in v.size():
		var c := base
		if img != null:
			c *= img.get_pixelv(Vector2i(uv[i].posmod(1.0) * size)).srgb_to_linear()
		if tint != null:
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			c = Color(lerpf(l, c.r, sat) * tint.r * 1.25, lerpf(l, c.g, sat) * tint.g * 1.25, lerpf(l, c.b, sat) * tint.b * 1.25)
		if vc != null:
			if nature:  # shade, leaf, sway (see tools/soften_models.gd)
				var shade: float = vc[i].r / 0.8
				c = Color(c.r * shade, c.g * shade, c.b * shade)
				extra[i].x = vc[i].b
			elif look[8]:
				c *= vc[i]
		if rock and n[i].y > 0.45:
			c = c.lerp(moss * (0.6 + 0.8 * c.g / 0.4), smoothstep(0.45, 0.95, n[i].y) * 0.5)
		c = c.linear_to_srgb()
		cols[i] = Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), bricks)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_TEX_UV] = surf
	out[Mesh.ARRAY_TEX_UV2] = extra
	out[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


static func _image(tex: Texture2D) -> Image:
	if not _images.has(tex):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		_images[tex] = img
	return _images[tex]


# ---------------------------------------------------------------------------- rounded shapes

## A primitive by its real measures, so that rounding is not stretched by the node's scale.
static func _primitive(mesh: Mesh, x: Transform3D) -> Array:
	var s := x.basis.get_scale().abs()
	var even := absf(s.x - s.z) < 0.01 * maxf(s.x, 0.001)
	if mesh is BoxMesh:
		return ["box", ((mesh as BoxMesh).size * s).snappedf(0.0005), mesh.get_meta("edge", 0.035)]
	if mesh is CylinderMesh and even:
		var c := mesh as CylinderMesh
		return ["rod", snappedf(c.top_radius * s.x, 0.0005), snappedf(c.bottom_radius * s.x, 0.0005), snappedf(c.height * s.y, 0.0005),
			c.radial_segments if c.radial_segments < 24 else 0]
	if mesh is SphereMesh:
		var b := mesh as SphereMesh
		return ["ball", (Vector3(b.radius, b.height * 0.5, b.radius) * s).snappedf(0.0005), b.radial_segments if b.radial_segments < 16 else 0, b.is_hemisphere,
			b.get_meta("leafy", 0.0)]
	if mesh is CapsuleMesh and even:
		var p := mesh as CapsuleMesh
		return ["capsule", snappedf(p.radius * s.x, 0.0005), snappedf(p.height * s.y, 0.0005)]
	if mesh is TorusMesh and even:
		var t := mesh as TorusMesh
		return ["ring", snappedf((t.inner_radius + t.outer_radius) * 0.5 * s.x, 0.0005), snappedf((t.outer_radius - t.inner_radius) * 0.5 * s.x, 0.0005), snappedf(s.y / s.x, 0.01)]
	return ["other", mesh]


static func _shape(p: Array) -> Array:
	match p[0]:
		"box":
			return _rounded_box(p[1], p[2])
		"rod":
			return _rod(p[1], p[2], p[3], p[4])
		"ball":
			return _ball(p[1], p[2], p[3])
		"capsule":
			return _capsule(p[1], p[2])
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
		_tri(idx, v, n, c * 3, c * 3 + 1, c * 3 + 2)
	return _arrays(v, n, idx)


## Adds a triangle facing the way its normals point (Godot's front faces are clockwise).
static func _tri(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int) -> void:
	var g := (v[c] - v[a]).cross(v[b] - v[a])
	if g.dot(n[a] + n[b] + n[c]) >= 0.0:
		idx.append_array([a, b, c])
	else:
		idx.append_array([a, c, b])


static func quad(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int, d: int) -> void:
	_tri(idx, v, n, a, b, c)
	_tri(idx, v, n, a, c, d)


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
				_tri(idx, v, n, a, a + 1, a + w)
			if profile[i + 1][0] > 0.00001:
				_tri(idx, v, n, a + 1, a + w + 1, a + w)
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


static func _ball(half: Vector3, segments: int, dome: bool) -> Array:
	var seg := maxi(segments, 6) if segments > 0 else _segments(maxf(half.x, maxf(half.y, half.z)))
	var rings := maxi(seg / 2, 4)
	var p := []
	for i in rings + 1:
		var a := PI * i / rings - PI * 0.5
		if dome:
			a = PI * 0.5 * i / rings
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


static func _capsule(radius: float, height: float) -> Array:
	var mid := maxf(height * 0.5 - radius, 0.0)
	var p := []
	for i in 9:
		var a := PI * i / 8.0 - PI * 0.5
		if i == 4:
			p.append([radius, -mid, 1.0, 0.0])
			p.append([radius, mid, 1.0, 0.0])
		else:
			p.append([cos(a) * radius if i > 0 and i < 8 else 0.0, sin(a) * radius + (mid if i > 4 else -mid), cos(a), sin(a)])
	return _lathe(p, _segments(radius))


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
			_tri(idx, v, n, a, a + 1, a + w)
			_tri(idx, v, n, a + 1, a + w + 1, a + w)
	return _arrays(v, n, idx)
