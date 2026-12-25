extends SceneTree
## What the staged pictures have in common (poster.gd, labyrinth.gd, pictures.gd): the game itself,
## in which walls, works and supply lines are laid out tile by tile. What could not be built is
## reported, and so is every tower that gets no ammunition.
## Trying things out: --try=<file.jpg or .png> keeps the pictures there, --only=<name> takes one of them.

const SITE := "res://site/img/"
const CELL := SimGrid.Cell
const ITEM := SimBuilding.Item
const ORE := SimGrid.Ore

var _main: Node
var _walls := {}        ## tiles with a wall: a supply line goes through it
var _lanes := Rect2i()  ## where the creatures walk between the walls: a supply line is raised there
var _laid: Array = []   ## [the tiles of a line in the order goods pass them, the goods on it]
var _ordered := {}      ## [tile, raised] -> what should stand there


func _initialize() -> void:
	Buildings.with_marks = false
	change_scene_to_file("res://game/main.tscn")
	_run()


func _run() -> void:
	pass  # the pictures


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return ""


func _ticks(n: int) -> void:
	var until: int = _main.world.tick + n
	while _main.world.tick < until:
		await process_frame


## A wall from tile to tile.
func _wall(from: Vector2i, to: Vector2i) -> void:
	_walls[from] = true
	while from != to:
		from += (to - from).sign()
		_walls[from] = true


## No ore, trees or bushes where that says so.
func _clear(there: Callable) -> void:
	for things: Dictionary in [_main._grid_view._decor, _main._grid_view._ore_nodes]:
		for c: Vector2i in things.keys():
			if there.call(c):
				_main.world.grid.set_resource(c, ORE.NONE)
				things[c].queue_free()
				things.erase(c)


## Builds the walls and what the lists say: towers {tile: type}, lines [goods, corners up to what the
## line feeds, its splitters, where it is raised besides over the lanes] and works [kind, tile,
## direction, recipe]. All places are seen from corner.
func _build(towers: Dictionary, lines: Array, works: Array, corner := Vector2i.ZERO) -> void:
	var world: SimWorld = _main.world
	world.monsters.clear()
	world.auto_waves = false
	DevScenes.rules(_main.world, 1)
	world.lives = 1 << 30
	var there := func(c: Vector2i) -> Vector2i: return corner + c
	for line: Array in lines:
		_lay(line[0], line[1].map(there), line[2].map(there), line[3].map(there) if line.size() > 3 else [])
	for w: Array in works:
		if w[0] != CELL.PORTAL:
			_put(w[0], corner + w[1], w[2], {"recipe": w[3]} if w[3] != "" else {})
	for at: Vector2i in towers:
		_put(CELL.TOWER, corner + at, 0, {"tower": towers[at]})
	for c: Vector2i in _walls:
		if not _ordered.has([c, false]):
			world.queue_command({"type": "place_fence", "cell": c})
			_ordered[[c, false]] = CELL.FENCE
	world.step()
	for w: Array in works:
		if w[0] == CELL.PORTAL:  # it lies on the road, and it is the walls that make that
			_put(w[0], corner + w[1], 0)
	world.step()
	for what: Array in _ordered:
		var c: Vector2i = what[0]
		if (not world.bridges.has(c)) if what[1] else world.grid.get_cell(c) != _ordered[what]:
			push_error("could not build %s on %s" % [CELL.find_key(_ordered[what]), c])
	_try_supplies()


func _put(kind: int, c: Vector2i, dir: int, more := {}) -> void:
	_main.world.queue_command({"type": "build", "kind": kind, "cell": c, "dir": dir}.merged(more))
	if more.has("recipe"):
		_main.world.queue_command({"type": "set_recipe", "cell": c, "recipe": more.recipe})
	_ordered[[c, kind == CELL.BRIDGE]] = kind


## A supply line from corner to corner, up to the tile it feeds (the last one, where something
## else stands).
func _lay(goods: int, corners: Array, splitters: Array, raised: Array) -> void:
	var tiles: Array[Vector2i] = [corners[0]]
	for i in corners.size() - 1:
		while tiles[-1] != corners[i + 1]:
			tiles.append(tiles[-1] + ((corners[i + 1] as Vector2i) - corners[i]).sign())
	for i in tiles.size() - 1:
		var c := tiles[i]
		var kind := CELL.BELT
		if c in splitters:
			kind = CELL.SPLITTER
		elif _walls.has(c):
			kind = CELL.WALL_HOLE
		elif c in raised or _lanes.has_point(c):
			kind = CELL.BRIDGE
		_put(kind, c, SimBuilding.DIRS.find(tiles[i + 1] - c))
	tiles.pop_back()
	_laid.append([tiles, goods])


## Goods all along the belts, evenly spread.
func _load_belts() -> void:
	for line: Array in _laid:
		for c: Vector2i in line[0]:
			for belt: SimBuilding in [_main.world.bridges.get(c), _main.world.building_at(c)]:
				if belt is SimBelt:
					belt.item = line[1]
					belt.progress = SimWorld.UNIT / 2
					break  # what runs under a raised belt has a line of its own


## The goods run for a while, and no tower may be without ammunition after that.
func _try_supplies() -> void:
	var world: SimWorld = _main.world
	world.infinite_ammo = false
	_load_belts()
	for i in 45 * SimWorld.TICK_RATE:
		world.step()
	for b: SimBuilding in world.buildings.values():
		if b is SimTower and (not b.has_ammo() if b.ammo_item != ITEM.NONE else b.type == "water" and not b.watered):
			push_error("no ammunition for the %s on %s" % [b.type, b.cell])
		elif b is SimTwinstone and b.sent.is_empty() and (not world.buildings.has(b.twin) or world.buildings[b.twin].sent.is_empty()):
			push_error("nothing goes through the Twinstone on %s" % b.cell)
		elif b is SimPortal and b.energy == 0:
			push_error("no energy for the Portal on %s" % b.cell)
	world.infinite_ammo = true


## The picture as it is on the screen, without the signs on what lacks something.
func _photo() -> Image:
	_load_belts()
	for i in 2:  # the signal comes before the frame's own work: the first one still shows the old belts
		await process_frame
	var view: GridView = _main._grid_view
	view.set_hover(null)  # wherever the mouse pointer happens to be
	for sign: Node3D in view._warn_labels.values() + ([view._selection] if view._selection != null else []):
		sign.hide()
	RenderingServer.force_draw(false)
	return root.get_texture().get_image()


## Keeps a picture for the web page, or a try of it.
func _keep(img: Image, id: String, width: int, moment := 0) -> void:
	if _arg("try") == "":
		save(img, id, width)
		return
	img.convert(Image.FORMAT_RGB8)
	var path := "%s_%s%d.%s" % [_arg("try").get_basename(), id, moment, _arg("try").get_extension()]
	if path.ends_with(".png"):
		img.save_png(path)
	else:
		img.save_jpg(path, 0.9)
	print("LOOK ", id, " ", moment)


## Photographs are squeezed hard; what has edges and holes (width 0, or the logo) is kept exact.
static func save(picture: Image, id: String, width: int) -> void:
	var img := picture.duplicate() as Image
	if width > 0 and width != img.get_width():
		img.resize(width, roundi(float(width) * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	var exact := width == 0 or id == "logo"
	print(id, " ", error_string(img.save_webp(SITE + id + ".webp", not exact, 0.8)))
