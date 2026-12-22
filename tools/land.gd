extends SceneTree
## Paints nature from close by, as thousands of little shapes, in light and dark only; the shaders
## give them their colours. tools/unseen.py --path . --script tools/land.gd
##
## assets/land.png, what covers the ground: red = grass, green = trodden sand, blue = gravel,
## alpha = fallen leaves and twigs. It repeats without a seam. view/shaders/ground.gdshader lets
## the higher parts of one cover the lower ones of the next where they meet.
## assets/leaves.png, what trees are made of: two tufts of leaves, the bough of a fir with its root
## below, and a plain corner for trunks (see view/foliage.gd).

const TILES := 6.0      ## how much ground it shows (as in ground.gdshaderinc)
const PIXELS := 1024
const FINER := 4        ## painted this many times larger, then made small: soft edges
## On the screen up is away from the camera, where the grass grows; the sun comes from the left.
const UP := Vector2(-0.7071, -0.7071)
const SUN := Vector2(-0.44, 0.9)

var rng := RandomNumberGenerator.new()
var _stage: SubViewport
var _items: Array[RID] = []
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_stage = SubViewport.new()
	_stage.size = Vector2i.ONE * PIXELS * FINER
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	_stage.disable_3d = true
	root.add_child(_stage)
	var layers: Array[PackedByteArray] = []
	for paint: Callable in [_grass, _sand, _gravel, _litter]:
		rng.seed = 20 + layers.size()
		layers.append(await _layer(paint))
	var out := PackedByteArray()
	out.resize(PIXELS * PIXELS * 4)
	for i in PIXELS * PIXELS:
		for k in 4:
			out[i * 4 + k] = layers[k][i]
	var img := Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGBA8, out)
	print("land ", error_string(img.save_png("res://assets/land.png")))
	_stage.transparent_bg = true
	rng.seed = 31
	img = await _painted(_leaves)
	for y in PIXELS:  # what is not there gets the tone of shade, so that no edge turns black
		for x in PIXELS:
			var c := img.get_pixel(x, y)
			var tone := minf(c.r / c.a, 1.0) if c.a > 0.02 else 0.3
			img.set_pixel(x, y, Color(tone, tone, tone, c.a))
	img.convert(Image.FORMAT_LA8)
	print("leaves ", error_string(img.save_png("res://assets/leaves.png")))
	quit()


func _painted(paint: Callable) -> Image:
	paint.call()
	_flush()
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _stage.get_texture().get_image()
	for item in _items:
		RenderingServer.free_rid(item)
	_items.clear()
	img.resize(PIXELS, PIXELS, Image.INTERPOLATE_LANCZOS)
	return img


## One layer of the ground, with its middle tone at one half.
func _layer(paint: Callable) -> PackedByteArray:
	var img := await _painted(paint)
	img.convert(Image.FORMAT_L8)
	var bytes := img.get_data()
	var sum := 0
	for b in bytes:
		sum += b
	var middle := sum / 255.0 / bytes.size()
	var tone := PackedByteArray()  # a curve through the middle
	for b in 256:
		tone.append(roundi(255.0 * pow(b / 255.0, log(0.5) / log(middle))))
	for i in bytes.size():
		bytes[i] = tone[bytes[i]]
	return bytes


# --- Shapes, in tiles --------------------------------------------------------------------------

func _flush() -> void:
	if _indices.is_empty():
		return
	var item := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, _stage.find_world_2d().canvas)
	RenderingServer.canvas_item_set_draw_index(item, _items.size())
	RenderingServer.canvas_item_add_triangle_array(item, _indices, _points, _colors)
	_items.append(item)
	_points = PackedVector2Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()


## A shape with a middle and a rim. shades: the middle's, then one for each point of the rim.
func _fan(middle: Vector2, rim: PackedVector2Array, shades: PackedFloat32Array, cover := 1.0, rim_cover := 1.0) -> void:
	var first := _points.size()
	_points.append(middle * _scale())
	_colors.append(Color(shades[0], shades[0], shades[0], cover))
	var n := rim.size()
	for i in n:
		_points.append(rim[i] * _scale())
		var s := shades[mini(i + 1, shades.size() - 1)]
		_colors.append(Color(s, s, s, rim_cover))
		_indices.append_array([first, first + 1 + i, first + 1 + (i + 1) % n])
	if _points.size() > 30000:
		_flush()


static func _scale() -> float:
	return PIXELS * FINER / TILES


func _ground(shade: float) -> void:
	_fan(Vector2.ONE * TILES / 2, [Vector2.ZERO, Vector2(TILES, 0), Vector2.ONE * TILES, Vector2(0, TILES)], [shade, shade, shade, shade, shade])


## The same place on every side of the picture where something so large shows.
func _copies(at: Vector2, reach: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for y in [-TILES, 0.0, TILES]:
		for x in [-TILES, 0.0, TILES]:
			var p := at + Vector2(x, y)
			if p.x > -reach and p.y > -reach and p.x < TILES + reach and p.y < TILES + reach:
				out.append(p)
	return out


func _anywhere() -> Vector2:
	return Vector2(rng.randf(), rng.randf()) * TILES


## Soft light and dark places.
func _blotches(count: int, smallest: float, largest: float, strength: float) -> void:
	for i in count:
		var at := _anywhere()
		var r := rng.randf_range(smallest, largest)
		var shade := 1.0 if rng.randf() < 0.5 else 0.0
		var cover := rng.randf() * strength
		for p in _copies(at, r):
			var rim := PackedVector2Array()
			for k in 16:
				rim.append(p + Vector2.from_angle(TAU * k / 16) * r)
			_fan(p, rim, [shade, shade], cover, 0.0)


## A stone, or anything round that lies on the ground: light toward the sun, its shadow behind it.
func _stone(at: Vector2, size: float, tone: float, relief := 0.24) -> void:
	var corners := 16 if size > 0.05 else 11
	var turn := rng.randf() * TAU
	var flat := rng.randf_range(0.62, 1.0)
	var bumps := PackedFloat32Array()  # uneven, but smooth
	var uneven := [rng.randf_range(0.0, 0.09), rng.randf_range(0.0, 0.07), rng.randf() * TAU, rng.randf() * TAU]
	for k in corners:
		bumps.append(0.97 + uneven[0] * sin(TAU * 2.0 * k / corners + uneven[2]) + uneven[1] * sin(TAU * 3.0 * k / corners + uneven[3]))
	for p in _copies(at, size * 1.6):
		var rim := PackedVector2Array()
		var shadow := PackedVector2Array()
		var shades := PackedFloat32Array([tone])
		for k in corners:
			var out := (Vector2.from_angle(TAU * k / corners) * Vector2(1.0, flat)).rotated(turn) * bumps[k]
			rim.append(p + out * size)
			shadow.append(p + out * size * 1.12 - SUN * size * 0.26)
			shades.append(clampf(tone + out.normalized().dot(SUN) * relief - 0.06, 0.0, 1.0))
		_fan(p - SUN * size * 0.26, shadow, [0.0, 0.0], 0.7, 0.35)
		_fan(p + SUN * size * 0.18, rim, shades)


## A strip along some points that gets narrower: a blade, a twig, a crack.
func _strip(points: PackedVector2Array, wide: float, from: float, to: float, cover := 1.0, tip := 0.0) -> void:
	var first := _points.size()
	var n := points.size()
	for i in n:
		var way := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized().orthogonal()
		var x := i / float(n - 1)
		var s := lerpf(from, to, x)
		for side: float in [-0.5, 0.5]:
			_points.append((points[i] + way * wide * lerpf(1.0, tip, x) * side) * _scale())
			_colors.append(Color(s, s, s, cover))
		if i > 0:
			var a := first + i * 2
			_indices.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
	if _points.size() > 30000:
		_flush()


# --- The four layers ---------------------------------------------------------------------------

## Tufts of blades that stand up from the ground, those in front over those behind them.
func _grass() -> void:
	_ground(0.1)
	var tufts := []
	for i in 15500:
		var at := _anywhere()
		for p in _copies(at, 0.4):
			tufts.append([p.x + p.y, p, i])
	tufts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for t: Array in tufts:
		rng.seed = 1000 + t[2]
		var bright := rng.randf_range(0.5, 0.86)
		var tall := rng.randf_range(0.07, 0.15)
		var lean := rng.randfn(0.0, 0.28)
		for k in 9:
			var root_at: Vector2 = t[1] + Vector2(rng.randfn(), rng.randfn()) * 0.024
			var way := UP.rotated(lean + (k - 4) * 0.17 + rng.randf_range(-0.14, 0.14))
			var bend := way.orthogonal() * rng.randf_range(-0.3, 0.3)
			var long := tall * rng.randf_range(0.6, 1.15)
			var tone := clampf(bright * rng.randf_range(0.8, 1.2), 0.0, 1.0)
			_strip([root_at, root_at + (way + bend * 0.3) * long * 0.55, root_at + (way + bend) * long], rng.randf_range(0.013, 0.021), 0.1, tone)
	rng.seed = 5
	for patch in 11:  # clover here and there
		var middle := _anywhere()
		for i in rng.randi_range(25, 60):
			var at := middle + Vector2(rng.randfn(), rng.randfn()) * 0.2
			var turn := rng.randf() * TAU
			var size := rng.randf_range(0.018, 0.028)
			var tone := rng.randf_range(0.5, 0.8)
			for p in _copies(at, 0.1):
				for leaf in 3:
					var way := Vector2.from_angle(turn + leaf * TAU / 3)
					var rim := PackedVector2Array()
					for k in 9:
						rim.append(p + way * size + Vector2.from_angle(TAU * k / 9) * size)
					_fan(p + way * size * 0.4, rim, [tone * 0.45, tone])


## Sand trodden hard: grains, pebbles, cracks, and the prints of clawed feet.
func _sand() -> void:
	_ground(0.55)
	_blotches(420, 0.12, 0.7, 0.13)
	for i in 26000:
		var at := _anywhere()
		var r := rng.randf_range(0.004, 0.011)
		var shade := rng.randf_range(0.3, 0.85)
		_strip([at - Vector2(r, 0), at + Vector2(r, 0)], r * 2.0, shade, shade, 0.4, 1.0)
	for i in 13:
		_print(_anywhere(), rng.randf() * TAU, rng.randf_range(0.8, 1.25))
	for i in 46:
		var at := _anywhere()
		var way := Vector2.from_angle(rng.randf() * TAU)
		var line := PackedVector2Array([at])
		for k in rng.randi_range(4, 9):
			way = way.rotated(rng.randfn(0.0, 0.5))
			line.append(line[-1] + way * rng.randf_range(0.03, 0.09))
		for offset in _copies(at, 0.9):
			var moved := PackedVector2Array()
			for p in line:
				moved.append(p - at + offset)
			_strip(moved, 0.016, 0.22, 0.4, 0.55)
	for i in 330:
		_stone(_anywhere(), rng.randf_range(0.012, 0.03) * (2.0 if rng.randf() < 0.08 else 1.0), rng.randf_range(0.4, 0.85))


## A footprint: pressed in, so its shadow lies on the side of the sun.
func _print(at: Vector2, turn: float, size: float) -> void:
	var pads := [[Vector2.ZERO, 0.085, 1.25]]
	for k in 3:
		pads.append([Vector2(0.13, 0).rotated((k - 1) * 0.55), 0.036, 1.7])
	for p in _copies(at, 0.4):
		for pad: Array in pads:
			var middle: Vector2 = p + (pad[0] as Vector2).rotated(turn) * size
			for ring: Array in [[-0.16, 0.95, 0.4], [0.1, 0.12, 0.42]]:  # its lit rim, then the dent
				var rim := PackedVector2Array()
				for k in 14:
					rim.append(middle + (Vector2.from_angle(TAU * k / 14) * Vector2(pad[2], 1.0)).rotated(turn) * pad[1] * size + SUN * pad[1] * size * ring[0])
				_fan(middle, rim, [ring[1], ring[1]], ring[2], ring[2] * 0.35)


## Stones of all sizes, side by side.
func _gravel() -> void:
	_ground(0.16)
	_blotches(200, 0.1, 0.5, 0.2)
	var taken := {}  # cell of a tenth of a tile -> [place, size]
	for size: float in [0.15, 0.115, 0.085, 0.062, 0.045, 0.032, 0.022]:
		for i in roundi(0.9 * TILES * TILES / (size * size * 9.0)):
			var at := _anywhere()
			var r := size * rng.randf_range(0.82, 1.15)
			var free := true
			var reach := ceili((r + 0.18) * 10.0)
			var cell := Vector2i(at * 10.0)
			for y in range(-reach, reach + 1):
				for x in range(-reach, reach + 1):
					for other: Array in taken.get(_wrapped(cell + Vector2i(x, y)), []):
						var d := ((at - other[0]) as Vector2).posmod(TILES)
						d = d.min(Vector2.ONE * TILES - d)
						if d.length() < (r + other[1]) * 0.86:
							free = false
			if free:
				var key := _wrapped(cell)
				if not taken.has(key):
					taken[key] = []
				taken[key].append([at, r])
				_stone(at, r, rng.randf_range(0.42, 0.74), 0.3)


static func _wrapped(cell: Vector2i) -> Vector2i:
	var n := int(TILES * 10.0)
	return Vector2i(posmod(cell.x, n), posmod(cell.y, n))


## What the trees drop: leaves, needles and twigs on dark soil.
func _litter() -> void:
	_ground(0.26)
	_blotches(300, 0.1, 0.6, 0.2)
	for i in 5000:
		var at := _anywhere()
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.03, 0.07)
		var shade := rng.randf_range(0.15, 0.65)
		_strip([at - way, at + way], 0.008, shade, shade, 0.8, 0.6)
	for i in 5200:
		_leaf(_anywhere(), rng.randf() * TAU, rng.randf_range(0.028, 0.058), rng.randf_range(0.25, 0.8))
	for i in 90:
		var at := _anywhere()
		var way := Vector2.from_angle(rng.randf() * TAU)
		var line := PackedVector2Array([at])
		for k in rng.randi_range(3, 6):
			way = way.rotated(rng.randfn(0.0, 0.2))
			line.append(line[-1] + way * 0.08)
		for p in _copies(at, 0.6):
			for pass_ in 2:
				var moved := PackedVector2Array()
				for q in line:
					moved.append(q - at + p - (SUN * 0.012 if pass_ == 0 else Vector2.ZERO))
				_strip(moved, 0.026, [0.02, 0.62][pass_], [0.02, 0.78][pass_], [0.6, 1.0][pass_], 0.3)


func _leaf(at: Vector2, turn: float, size: float, tone: float) -> void:
	var way := Vector2.from_angle(turn)
	for p in _copies(at, size * 2.0):
		_strip([p - way * size * 1.1 - SUN * 0.01, p - SUN * 0.01, p + way * size * 1.1 - SUN * 0.01], size * 1.1, 0.03, 0.03, 0.4, 0.3)
		_blade(p, way, size, tone, 0.3 * signf(way.orthogonal().dot(SUN)))


## A pointed leaf, folded along its middle: one half is lighter than the other.
func _blade(at: Vector2, way: Vector2, size: float, tone: float, fold: float) -> void:
	for half: float in [-1.0, 1.0]:
		var lit := tone * (1.0 + fold * half)
		var rim := PackedVector2Array()
		var shades := PackedFloat32Array([lit * 0.85])
		for i in 9:
			var x := i / 8.0
			rim.append(at + way * size * lerpf(-1.15, 1.2, x) + way.orthogonal() * half * size * 0.55 * sin(PI * pow(x, 0.8)))
			shades.append(minf(lit * lerpf(0.75, 1.08, x), 1.0))
		_fan(at, rim, shades)


# --- What trees are made of --------------------------------------------------------------------

func _leaves() -> void:
	for k in 2:
		_tuft(Vector2(1.5 + 3.0 * k, 1.5))
	_bough(Vector2(1.5, 5.96), 2.8)
	_fan(Vector2(4.5, 4.5), [Vector2(3.1, 3.1), Vector2(6, 3.1), Vector2(6, 6), Vector2(3.1, 6)], [0.5, 0.5])


## Leaves round a twig: those at the rim lie deepest and darkest, those in the middle on top.
func _tuft(middle: Vector2) -> void:
	const COUNT := 170
	for i in COUNT:
		var x := i / float(COUNT - 1)
		var a := i * 2.39996 + rng.randfn(0.0, 0.25)
		var at := middle + Vector2.from_angle(a) * sqrt(1.0 - x) * rng.randf_range(0.96, 1.2)
		var way := Vector2.from_angle(a + rng.randfn(0.0, 0.75))
		var size := rng.randf_range(0.14, 0.21)
		var tone := lerpf(0.3, 0.74, x) * rng.randf_range(0.78, 1.22)
		_blade(at, way, size * 1.13, tone * 0.45, 0.0)
		_blade(at, way, size, tone, 0.13 if rng.randf() < 0.5 else -0.13)


## A fir's bough from above: a stem with twigs to both sides, all of them full of needles.
func _bough(root_at: Vector2, long: float) -> void:
	const TWIGS := 15
	var up := Vector2.UP
	for i in TWIGS:
		var x := i / float(TWIGS - 1)
		for side: float in [-1.0, 1.0]:
			var from := root_at + up * long * lerpf(0.04, 0.9, x)
			var way := up.rotated(side * lerpf(1.05, 0.5, x) + rng.randfn(0.0, 0.06))
			var reach := 1.32 * sin(PI * lerpf(0.3, 0.93, pow(x, 1.15))) * rng.randf_range(0.86, 1.08)
			_twig(from, way, reach, lerpf(0.34, 0.72, x))
	_twig(root_at + up * long * 0.62, up, long * 0.36, 0.74)


func _twig(from: Vector2, way: Vector2, long: float, tone: float) -> void:
	_strip([from, from + way * long * 0.55, from + way * long * 0.95], 0.2, tone * 0.4, tone * 0.75, 1.0, 0.25)
	var count := maxi(roundi(long / 0.05), 3)
	for i in count:
		var x := i / float(count)
		for side: float in [-1.0, 1.0]:
			var at := from + way * long * x
			var out := way.rotated(side * (0.72 + rng.randf_range(-0.12, 0.12))) * 0.17 * lerpf(1.0, 0.6, x)
			_strip([at, at + out * 0.6, at + out], 0.036, tone * 0.6, minf(tone * lerpf(0.95, 1.5, x) * rng.randf_range(0.8, 1.2), 1.0), 1.0, 0.45)
