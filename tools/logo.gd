extends SceneTree
## Forges the logo: a hexagonal maze with a road of molten metal to the glowing core, and the name
## in letters hewn like the walls of the maze. Bakes assets/ui/logo.png, the splash.png that shows
## while the game starts, and the app's icon.png:
##   tools/unseen.py --path . --script tools/logo.gd      (then godot --import)

const Forge := preload("res://tools/forge.gd")
const WALL := 15.0        ## how thick the walls of the maze are …
const STROKE := 17.0      ## … and the strokes of the letters, which are CAP high
const CAP := 100.0
const CORE := Vector2(100, 100)
const OUTER := 84.0       ## the two walls of the maze, as far out from the core
const INNER := 52.0
const SHARPNESS := 2.4    ## pixels per unit in assets/ui/logo.png
const ICON := 1024        ## how large the icon is
const SPLASH := Vector2i(2560, 1440)  ## the splash is made to fit in the window; in its middle …
const SPLASH_LOGO := 1000.0           ## … is the logo, so wide

const L := STROKE / 2          ## where the strokes run: at the left,
const T := STROKE / 2          ## at the top
const B := CAP - STROKE / 2    ## and at the bottom

## Every letter: its width, the room after it, and the strokes it is made of. What slants does so
## by 30°, as in the maze; what is pointed reaches a little further up and down.
const LETTERS := {
	"P": [57.0, 10.0, [[Vector2(L, CAP), Vector2(L, T), Vector2(34, T), Vector2(48.5, 16.9), Vector2(48.5, 48.6), Vector2(34, 57), Vector2(L, 57)]]],
	"A": [60.0, 9.0, [[Vector2(L, CAP), Vector2(L, 20.2), Vector2(30, 7.8), Vector2(51.5, 20.2), Vector2(51.5, CAP)], [Vector2(L, 67), Vector2(51.5, 67)]]],
	"T": [55.0, 10.0, [[Vector2(0, T), Vector2(55, T)], [Vector2(27.5, T), Vector2(27.5, CAP)]]],
	"H": [59.0, 14.0, [[Vector2(L, 0), Vector2(L, CAP)], [Vector2(L, 50), Vector2(50.5, 50)], [Vector2(50.5, 0), Vector2(50.5, CAP)]]],
	"F": [50.0, 7.0, [[Vector2(50, T), Vector2(L, T), Vector2(L, CAP)], [Vector2(L, 52), Vector2(43, 52)]]],
	"O": [60.0, 13.0, [[Vector2(30, 7.8), Vector2(51.5, 20.2), Vector2(51.5, 79.8), Vector2(30, 92.2), Vector2(L, 79.8), Vector2(L, 20.2), Vector2(30, 7.8)]]],
	"R": [58.0, 11.0, [[Vector2(L, CAP), Vector2(L, T), Vector2(34, T), Vector2(48.5, 16.9), Vector2(48.5, 46.6), Vector2(34, 55), Vector2(L, 55)], [Vector2(27, 50), Vector2(54, 110)]]],
	"G": [60.0, 13.0, [[Vector2(51.5, 33), Vector2(51.5, 20.2), Vector2(30, 7.8), Vector2(L, 20.2), Vector2(L, 79.8), Vector2(30, 92.2), Vector2(51.5, 79.8), Vector2(51.5, 53), Vector2(31, 53)]]],
	"E": [50.0, 0.0, [[Vector2(50, T), Vector2(L, T), Vector2(L, B), Vector2(50, B)], [Vector2(L, 50), Vector2(44, 50)]]],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var all := _maze()
	var x := 224.0
	for letter in "PATHFORGE":
		for outline in _letter(letter):
			all.append(Transform2D(0.0, Vector2(x, 50.0)) * outline)
		x += LETTERS[letter][0] + LETTERS[letter][1]
	var part := Rect2(11, -4, x + 1, 208)
	_save(await _paint(all, part, SHARPNESS), "res://assets/ui/logo.png")
	var small := await _paint(all, part, SPLASH_LOGO / part.size.x)
	small.convert(Image.FORMAT_RGBA8)
	var splash := Image.create_empty(SPLASH.x, SPLASH.y, false, Image.FORMAT_RGBA8)
	splash.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), (SPLASH - small.get_size()) / 2)
	_save(splash, "res://assets/ui/splash.png")
	# The icon: the maze on a plate of oak in a bronze rim, with the room round it that macOS wants.
	var icon := await _plate()
	icon.blend_rect(await _paint(_maze(), Rect2(CORE - Vector2.ONE * ICON / 7.4, Vector2.ONE * ICON / 3.7), 3.7),
		Rect2i(0, 0, ICON, ICON), Vector2i.ZERO)
	_save(icon, "res://icon.png")
	quit()


func _save(img: Image, path: String) -> void:
	if _arg("try") != "":
		path = _arg("try").path_join(path.get_file())
	print(path.get_file(), " ", img.get_size(), " ", error_string(img.save_png(path)))


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return ""


# ------------------------------------------------------------ the drawing

## The corners of a hexagon round the core, clockwise from the one at the top.
func _hexagon(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 6:
		out.append(CORE + Vector2(sin(i * TAU / 6), -cos(i * TAU / 6)) * r)
	return out


## The outer wall is open at the bottom left, the inner one at the top right.
func _maze() -> Array[PackedVector2Array]:
	var o := _hexagon(OUTER)
	var m := _hexagon(INNER)
	var walls := Forge.stroke([o[4].lerp(o[3], 0.56), o[4], o[5], o[0], o[1], o[2], o[3], m[3]], WALL)
	var inner := Forge.stroke([m[0].lerp(m[1], 0.8), m[1], m[2], m[3], m[4], m[5], m[0], m[0].lerp(m[1], 0.2)], WALL)
	return Forge.within(Forge.unite(walls, inner), _hexagon(OUTER + WALL / 2 / cos(PI / 6)))


## In through the gap in the outer wall, all the way round to the gap in the inner one, and to the
## core. z: how far along it each point is (0..1).
func _road() -> PackedVector4Array:
	var o := _hexagon(OUTER)
	var c := _hexagon((OUTER + INNER) / 2)
	var turns: Array[Vector2] = [o[4].lerp(o[3], 0.74), c[4].lerp(c[3], 0.6), c[4], c[5], c[0], c[0].lerp(c[1], 0.52), CORE + Vector2(9, -16)]
	var points: Array[Vector2] = [turns[0]]
	for i in range(1, turns.size() - 1):  # it flows round the corners
		var from := turns[i] + (turns[i - 1] - turns[i]).limit_length(9.0)
		var to := turns[i] + (turns[i + 1] - turns[i]).limit_length(9.0)
		for k in 5:
			points.append(from.lerp(turns[i], k / 4.0).lerp(turns[i].lerp(to, k / 4.0), k / 4.0))
	points.append(turns[-1])
	var out := PackedVector4Array()
	var at := 0.0
	for i in points.size():
		at += points[i].distance_to(points[maxi(i - 1, 0)])
		out.append(Vector4(points[i].x, points[i].y, at, 0))
	for i in out.size():
		out[i].z /= at
	return out


func _letter(letter: String) -> Array[PackedVector2Array]:
	var all: Array[PackedVector2Array] = []
	for line: Array in LETTERS[letter][2]:
		all = Forge.unite(all, Forge.stroke(line, STROKE))
	var low := CAP + (5.0 if letter in "OG" else 0.0)
	return Forge.within(all, PackedVector2Array([Vector2(0, -5), Vector2(80, -5), Vector2(80, low), Vector2(0, low)]))


# ------------------------------------------------------------ the painting

func _paint(outlines: Array[PackedVector2Array], part: Rect2, sharpness: float) -> Image:
	var edges := Forge.edges(outlines)
	var road := _road()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/logo.gdshader")
	mat.set_shader_parameter("edge_count", edges.size())
	mat.set_shader_parameter("road_count", road.size())
	edges.resize(256)
	road.resize(32)
	mat.set_shader_parameter("edges", edges)
	mat.set_shader_parameter("road", road)
	mat.set_shader_parameter("core", CORE)
	mat.set_shader_parameter("maze_size", OUTER)
	mat.set_shader_parameter("origin", part.position)
	mat.set_shader_parameter("extent", part.size)
	if _arg("ridge") != "":
		mat.set_shader_parameter("ridge", float(_arg("ridge")))
	return await Forge.bake(self, mat, Vector2i((part.size * sharpness).round()))


func _plate() -> Image:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/ui_art.gdshader")
	var look := {"size": Vector2(206, 206), "period": Vector2(206, 206), "pad": 25.0, "radius": 46.0, "rim": 6.5, "raised": 0.0,
		"face": UiTheme.OAK, "shade": 0.1, "oak": 1.0, "spot": 0.03, "shadow": 0.5}
	for key in look:
		mat.set_shader_parameter(key, look[key])
	return await Forge.bake(self, mat, Vector2i(ICON, ICON))
