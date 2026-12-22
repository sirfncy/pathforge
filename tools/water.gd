extends SceneTree
## Works out what the lakes look like from close by: wind waves, and the net of light they throw on
## the bottom. Godot --headless --path . --script tools/water.gd
##
## assets/water.png: red and green = which way the water slopes along x and z (0.5 = level), blue =
## its height, alpha = the light on the bottom (0.25 = as much as on still water). It repeats
## without a seam. view/shaders/ground.gdshader lets two of them drift over each other.

const PIXELS := 512
const WIND := Vector2(0.86, 0.5)
const WAVES := 90

var _k: Array[Vector2] = []            ## how many crests of each wave fit in the picture, along x and z
var _swell := PackedVector2Array()     ## its height and phase
var _slope := PackedVector2Array()
var _height := PackedFloat32Array()
var _bend := PackedVector2Array()      ## the slope of the longer waves only: they gather the light


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	while _k.size() < WAVES:
		var k := Vector2(rng.randi_range(-24, 24), rng.randi_range(-24, 24))
		var size := k.length()
		if size < 3.0 or size > 24.0:
			continue
		var along := absf(k.normalized().dot(WIND.normalized()))
		if rng.randf() > 0.25 + 0.75 * along * along:  # most of them run with the wind
			continue
		_k.append(k)
		_swell.append(Vector2(pow(size, -1.55) * rng.randf_range(0.6, 1.4), rng.randf() * TAU))
	_slope.resize(PIXELS * PIXELS)
	_height.resize(PIXELS * PIXELS)
	_bend.resize(PIXELS * PIXELS)
	var rows: Array = range(PIXELS)
	var done: Array = rows.map(_row)
	for y in PIXELS:
		for x in PIXELS:
			_height[y * PIXELS + x] = done[y][0][x]
			_slope[y * PIXELS + x] = done[y][1][x]
			_bend[y * PIXELS + x] = done[y][2][x]
	var light := _caustics()
	var steep := 0.0
	var tall := 0.0
	for i in _slope.size():
		steep += _slope[i].length_squared()
		tall += _height[i] * _height[i]
	steep = sqrt(steep / _slope.size() * 0.5) * 3.2  # so that hardly any slope is cut off
	tall = sqrt(tall / _slope.size()) * 3.2
	var out := PackedByteArray()
	out.resize(PIXELS * PIXELS * 4)
	for i in _slope.size():
		out[i * 4] = clampi(roundi(127.5 + 127.5 * _slope[i].x / steep), 0, 255)
		out[i * 4 + 1] = clampi(roundi(127.5 + 127.5 * _slope[i].y / steep), 0, 255)
		out[i * 4 + 2] = clampi(roundi(127.5 + 127.5 * _height[i] / tall), 0, 255)
		out[i * 4 + 3] = clampi(roundi(light[i] * 0.25 * 255.0), 0, 255)
	var img := Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGBA8, out)
	print("water ", error_string(img.save_png("res://assets/water.png")))
	quit()


## Height, slope and the slope of the longer waves along one row of the picture.
func _row(y: int) -> Array:
	var h := PackedFloat32Array()
	var s := PackedVector2Array()
	var b := PackedVector2Array()
	h.resize(PIXELS)
	s.resize(PIXELS)
	b.resize(PIXELS)
	for i in WAVES:
		var k := _k[i] * TAU / PIXELS
		var a := _swell[i].x
		var phase := k.y * y + _swell[i].y
		var long := _k[i].length() < 11.0
		for x in PIXELS:
			var t := k.x * x + phase
			h[x] += a * sin(t)
			var d := _k[i] * (a * cos(t))
			s[x] += d
			if long:
				b[x] += d
	return [h, s, b]


## Light falls straight down, is bent where the water slopes, and gathers on the bottom.
func _caustics() -> PackedFloat32Array:
	var curve := 0.0  # how strongly the water bends, to find the depth where the net is sharpest
	for y in PIXELS:
		for x in PIXELS:
			var d := _bend[y * PIXELS + (x + 1) % PIXELS] - _bend[y * PIXELS + x]
			curve += d.length_squared()
	var depth := 0.62 / sqrt(curve / _bend.size())
	var light := PackedFloat32Array()
	light.resize(PIXELS * PIXELS)
	const RAYS := 3  # along each side of a pixel
	for y in PIXELS:
		for x in PIXELS:
			var here := _bend[y * PIXELS + x]
			var right := _bend[y * PIXELS + (x + 1) % PIXELS]
			var down := _bend[(y + 1) % PIXELS * PIXELS + x]
			for j in RAYS:
				for i in RAYS:
					var f := Vector2(i, j) / RAYS
					var to := Vector2(x, y) + f - (here + (right - here) * f.x + (down - here) * f.y) * depth
					var c := Vector2i(floori(to.x), floori(to.y))
					var g := to - Vector2(c)
					for corner in 4:
						var o := Vector2i(corner & 1, corner >> 1)
						light[posmod(c.y + o.y, PIXELS) * PIXELS + posmod(c.x + o.x, PIXELS)] += \
							(g.x if o.x == 1 else 1.0 - g.x) * (g.y if o.y == 1 else 1.0 - g.y) / (RAYS * RAYS)
	return light
