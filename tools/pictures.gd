extends "res://tools/staged.gd"
## Photographs the game for the web page (site/img), and cuts the page's plates out of the
## interface's sheet. The base stands on the standard map (seed 1337): walls that make the monsters
## walk back and forth past the pond, works to the south of them, and supply lines that bring every
## tower its ammunition. tools/pictures.sh runs it, after tools/poster.gd has made the posters.

## Every picture: [the middle of it, tiles from top to bottom, second of the day]
const HIGH := {
	"night": [Vector2(13.5, 21.5), 10.0, 250.0],
	"maze": [Vector2(14.5, 26.5), 17.0, 0.0],
	"works": [Vector2(14.5, 36.5), 10.5, 196.0],
	"cards": [Vector2(14.0, 24.0), 11.0, 205.0],
	"water": [Vector2(11.9, 26.1), 5.6, 180.0],
	"portal": [Vector2(20.6, 19.6), 4.8, 180.0],
	"twins": [Vector2(13.6, 28.0), 9.4, 205.0],
	"boss": [Vector2(16.9, 29.5), 6.4, 180.0],
	"rift": [Vector2(9.4, 2.0), 7.0, 206.0],  # the last one: what stood there is gone by then
}
## Who is there in two of them, one tile apart: [the tile of the road where the first one starts,
## the waves they come in, seconds from the moment it is struck or swallowed to the picture]
const ACTORS := {
	"water": [Vector2i(11, 29), [15, 15, 15, 15], 0.22],
	"portal": [Vector2i(19, 19), [16, 5, 5, 5], 0.15],
}
## Arrows go in beside the works, and come out at a tower in the middle of the maze.
const TWINS := [[CELL.SPLITTER, Vector2i(12, 33), 2], [CELL.TWINSTONE, Vector2i(11, 33), 0], [CELL.TWINSTONE, Vector2i(15, 23), 0]]
const FED_BY_THEM := {Vector2i(15, 22): "volley"}
const BOSS := [Vector2i(17, 29), 30, 104, 120]  ## where it is, its wave, the hits its shell still takes and took at first
const FROM_SECOND_RIFT := [26, 7.0]  ## the wave that comes out of it, and how many seconds ago it was called
const PACE := 60  ## how far they get in a tick: 1.8 tiles a second
## Those who have come furthest through the maze: [tile, wave, how much of its health it has left]
const AHEAD := [
	[Vector2i(13, 27), 2, 0.7], [Vector2i(15, 27), 2, 0.45], [Vector2i(17, 28), 2, 0.6], [Vector2i(19, 26), 4, 0.5],
	[Vector2i(18, 24), 2, 0.4], [Vector2i(19, 22), 4, 0.3], [Vector2i(17, 20), 5, 0.4], [Vector2i(22, 22), 5, 0.35],
	[Vector2i(21, 24), 5, 0.5], [Vector2i(22, 26), 2, 0.25], [Vector2i(21, 29), 5, 0.3],
]
const WALLS := [  # [from, to]
	[Vector2i(6, 18), Vector2i(22, 18)], [Vector2i(6, 32), Vector2i(26, 32)], [Vector2i(6, 21), Vector2i(6, 32)],
	[Vector2i(9, 19), Vector2i(9, 29)], [Vector2i(12, 21), Vector2i(12, 31)], [Vector2i(15, 19), Vector2i(15, 23)],
	[Vector2i(20, 21), Vector2i(20, 31)], [Vector2i(23, 20), Vector2i(23, 29)],
]
const ROCKS := [Vector2i(18, 18), Vector2i(23, 25)]  ## they close the walls where they stand
const TOWERS := {
	# In the northern wall and at the end of the walls that hang from the southern one.
	Vector2i(8, 18): "sniper", Vector2i(10, 18): "deadeye", Vector2i(9, 19): "bombard", Vector2i(12, 21): "sniper",
	Vector2i(14, 18): "frost", Vector2i(16, 18): "tremor", Vector2i(15, 19): "slow",
	Vector2i(17, 18): "tempest", Vector2i(20, 21): "thunder", Vector2i(12, 24): "water",
	# In the southern wall, and at the end of those that hang from the northern one.
	Vector2i(6, 32): "trebuchet", Vector2i(8, 32): "splash", Vector2i(9, 29): "rockfall",
	Vector2i(11, 32): "arrow", Vector2i(13, 32): "volley", Vector2i(12, 31): "ranger", Vector2i(17, 32): "arrow",
	Vector2i(19, 32): "volley", Vector2i(21, 32): "arrow", Vector2i(20, 31): "ranger", Vector2i(23, 29): "volley",
	# In the east.
	Vector2i(23, 22): "splash", Vector2i(23, 24): "trebuchet",
}
const LINES := [  # see staged.gd
	# From works beyond the picture, over the northern wall.
	[ITEM.FIRE_ARROW, [Vector2i(12, 6), Vector2i(12, 21)], [Vector2i(12, 16)]],
	[ITEM.FIRE_ARROW, [Vector2i(11, 16), Vector2i(9, 16), Vector2i(9, 19)], [Vector2i(9, 18)]],
	[ITEM.MINERAL, [Vector2i(15, 2), Vector2i(15, 19)], [Vector2i(15, 18)]],
	[ITEM.AETHER_ENERGY, [Vector2i(17, 2), Vector2i(17, 18)], [Vector2i(17, 16)]],
	[ITEM.AETHER_ENERGY, [Vector2i(18, 16), Vector2i(20, 16), Vector2i(20, 21)], [Vector2i(20, 17)]],
	[ITEM.AETHER_ENERGY, [Vector2i(21, 17), Vector2i(21, 19)], []],
	# Stone, boulders and what throws them.
	[ITEM.STONE, [Vector2i(6, 39), Vector2i(7, 39), Vector2i(7, 38)], []],
	[ITEM.BOULDER, [Vector2i(7, 36), Vector2i(7, 31)], [Vector2i(7, 34), Vector2i(7, 32)]],
	[ITEM.BOULDER, [Vector2i(8, 34), Vector2i(9, 34), Vector2i(9, 29)], []],
	[ITEM.STONE, [Vector2i(25, 20), Vector2i(24, 20), Vector2i(24, 21)], []],
	[ITEM.BOULDER, [Vector2i(24, 23), Vector2i(22, 23)], [Vector2i(23, 23)]],
	# Wood, arrows and the bows.
	[ITEM.WOOD, [Vector2i(14, 36), Vector2i(14, 35), Vector2i(15, 35)], []],
	[ITEM.ARROW, [Vector2i(17, 35), Vector2i(17, 32)], [Vector2i(17, 33)]],
	[ITEM.ARROW, [Vector2i(16, 33), Vector2i(12, 33), Vector2i(12, 31)], [Vector2i(12, 32)]],
	[ITEM.ARROW, [Vector2i(18, 33), Vector2i(23, 33), Vector2i(23, 29)], [Vector2i(20, 33)]],
	[ITEM.ARROW, [Vector2i(20, 32), Vector2i(20, 31)], [Vector2i(20, 32)]],
	# What goes to the storehouse.
	[ITEM.IRON, [Vector2i(23, 34), Vector2i(22, 34), Vector2i(22, 35)], []],
	[ITEM.IRON_BAR, [Vector2i(19, 36), Vector2i(19, 39), Vector2i(14, 39), Vector2i(14, 40)], []],
	[ITEM.WOOD, [Vector2i(12, 37), Vector2i(12, 40), Vector2i(14, 40)], []],
	[ITEM.STONE, [Vector2i(8, 41), Vector2i(14, 41), Vector2i(14, 40)], []],
]
const WORKS := [  # [kind, place, direction, recipe]
	[CELL.MINER, Vector2i(7, 40), 3, ""], [CELL.MINER, Vector2i(6, 40), 3, ""], [CELL.FACTORY, Vector2i(7, 38), 3, "boulders"],
	[CELL.MINER, Vector2i(25, 21), 3, ""], [CELL.FACTORY, Vector2i(24, 21), 1, "boulders"],
	[CELL.HARVESTER, Vector2i(13, 35), 0, ""], [CELL.HARVESTER, Vector2i(13, 36), 0, ""], [CELL.FACTORY, Vector2i(15, 35), 0, "arrows"],
	[CELL.MINER, Vector2i(24, 34), 2, ""], [CELL.SMELTER, Vector2i(22, 36), 2, "iron_bars"],
	[CELL.HARVESTER, Vector2i(12, 36), 1, ""], [CELL.MINER, Vector2i(7, 41), 0, ""], [CELL.STOREHOUSE, Vector2i(14, 40), 1, ""],
	[CELL.ACADEMY, Vector2i(10, 37), 0, ""], [CELL.TOWN_HALL, Vector2i(9, 43), 0, ""],
	[CELL.PUMP, Vector2i(14, 24), 3, ""], [CELL.PIPE, Vector2i(13, 24), 0, ""], [CELL.PORTAL, Vector2i(21, 19), 0, ""],
]
## How far the player has come: in the storehouses, in the bag, and on the towers.
const STOCK := {ITEM.WOOD: 184, ITEM.STONE: 236, ITEM.MINERAL: 71, ITEM.IRON: 42, ITEM.AETHER: 18}
const BAG := ["crit", "frostwave", "bounce", "stun"]
const WORN := {
	Vector2i(12, 21): "range", Vector2i(20, 21): "power", Vector2i(9, 19): "meteor", Vector2i(12, 31): "multishot",
	Vector2i(6, 32): "haste", Vector2i(23, 29): "storm",
}
const LIVES := 17
const OFFER := ["storm", "meteor", "power"]  ## the cards in the picture of them
const PLATES := ["panel", "button", "red"]


func _run() -> void:
	await create_timer(1.0).timeout
	_main = current_scene
	_main._rig.set_process(false)
	for run: Array in WALLS:
		_wall(run[0], run[1])
	for c: Vector2i in ROCKS:
		_walls.erase(c)
	_lanes = Rect2i(7, 19, 17, 13)
	var world: SimWorld = _main.world
	world.quest = SimWorld.QUEST_COUNT  # nothing left to teach, and the Town Hall may be built
	_build(TOWERS, LINES, WORKS)
	for c: Vector2i in WORN:
		(world.buildings[c] as SimTower).item = WORN[c]
	DevScenes.rules(_main.world, 9)  # tough monsters, all the way through the maze
	for i in 55 * SimWorld.TICK_RATE:
		if i % 130 == 0 and world.wave_starts.size() < 9:
			world.wave_starts.append(world.tick)
		world.step()
	for who: Array in AHEAD:
		_enter(who[0], who[1], who[2], PACE / 3)
	world.instant_build = false
	world.reserve = STOCK.duplicate()
	world.inventory.assign(BAG)
	await create_timer(5.0).timeout  # shaders, icons and the first shots
	if _arg("try") == "":
		_save_plates()
	var hud: Control = _main._hud
	hud._clock.hide()
	hud._cheat_box.hide()
	hud._new_ids.clear()
	hud._update_new_badges()
	for id: String in HIGH:
		if _arg("only") in ["", id]:
			await _take(id, hud)
	if _arg("try") == "":
		var logo := Image.load_from_file("res://assets/ui/logo.png")
		save(logo, "logo", 1200)
		_save_card(Image.load_from_file(SITE + "title.webp"), logo)
		var icon := Image.load_from_file("res://icon.png")
		icon.generate_mipmaps()
		icon.resize(180, 180, Image.INTERPOLATE_TRILINEAR)
		icon.save_png(SITE + "icon.png")
	quit()


## Two of the pictures show the interface: the game as it is played, and a choice of cards.
func _take(id: String, hud: Control) -> void:
	hud.visible = id in ["maze", "cards"]
	_main._monster_view.show_bars = id == "maze"
	_main._rig.position = Vector3(HIGH[id][0].x, 0, HIGH[id][0].y)
	_main._rig.camera.size = HIGH[id][1]
	_main._rig.fit_depth()
	_main._light.show_time(HIGH[id][2])
	_main.world.lives = LIVES
	if id == "twins":
		_link_twins()
	if id == "boss":
		_wounded_boss(BOSS[0])
	if id == "rift":
		_late_in_the_game()
		await create_timer(5.0).timeout  # until the dust has settled and the grass is back
	if id == "cards":
		for part: CanvasItem in hud.get_children():
			if part != hud._cards_layer:
				part.modulate.a = 0.0
		root.content_scale_factor = 1.6
		_main.world.card_offer.assign(OFFER)
	_open_portal()
	await create_timer(1.0).timeout
	if ACTORS.has(id):
		await _act(ACTORS[id])
	else:
		_open_portal()
	_keep(await _photo(), id, 1600)
	Engine.time_scale = 1.0
	root.content_scale_factor = 1.0
	_main.world.card_offer.clear()  # the game stands still while there are cards to pick from


func _link_twins() -> void:
	var world: SimWorld = _main.world
	var there := world.monsters.duplicate()
	world.monsters.clear()  # nothing may be built round those that were put down in the maze
	for c: Vector2i in TWINS.map(func(what: Array) -> Vector2i: return what[1]) + FED_BY_THEM.keys():
		if world.grid.get_cell(c) == CELL.FENCE:
			world.queue_command({"type": "remove", "cell": c})
	world.instant_build = true
	world.free_towers = true
	for what: Array in TWINS:
		_put(what[0], what[1], what[2])
	for c: Vector2i in FED_BY_THEM:
		_put(CELL.TOWER, c, 0, {"tower": FED_BY_THEM[c]})
	world.step()
	world.monsters.assign(there)
	for i in 10 * SimWorld.TICK_RATE:
		world.step()
	world.instant_build = false
	world.free_towers = false
	world.card_offer.clear()  # the game would stand still
	_main._select(TWINS[1][1])


## Alone on the road, in a shell that has taken some.
func _wounded_boss(at: Vector2i) -> void:
	var world: SimWorld = _main.world
	_main._select(null)
	world.monsters.clear()
	world.wave_starts.clear()
	var m := _enter(at, BOSS[1] - 1, 0.74, PACE / 4)
	m.boss = true
	m.wards = SimTraits.WARD_TIMES
	m.ward = BOSS[2]
	m.ward_full = BOSS[3]


## The second rift has opened, and a wave is on its way out of it.
func _late_in_the_game() -> void:
	var world: SimWorld = _main.world
	for c: Vector2i in world.buildings.keys():
		if c.y < 17:  # the lines from the works beyond the pictures
			world.queue_command({"type": "remove", "cell": c})
	world.monsters.clear()
	world.waves[FROM_SECOND_RIFT[0] - 1].merge({"interval": 9, "count": 90}, true)  # a tight pack: more of them in the picture
	world.skip_to_wave(FROM_SECOND_RIFT[0])
	_main._grid_view.sync()
	_main._grid_view.rifts.back().settle()
	world.queue_command({"type": "next_wave_now"})
	for i in int(FROM_SECOND_RIFT[1] * SimWorld.TICK_RATE):
		world.step()


## It stands open, even if one of the wave has gone through it by now.
func _open_portal() -> void:
	var p: SimPortal = _main.world.portal()
	p.open = true
	_main._grid_view._portal.settle(p)


func _enter(at: Vector2i, wave: int, health: float, speed := 0) -> SimMonster:
	var world: SimWorld = _main.world
	var m := SimMonster.new(world._new_id(), at, speed if speed > 0 else world.waves[wave].speed, 1 << 24)
	m.wave = wave
	m.hp = int(m.max_hp * health)
	world.monsters.append(m)
	return m


## A few creatures, and nobody else, walk along the road until something happens to the first.
func _act(cast: Array) -> void:
	var world: SimWorld = _main.world
	var road := world.flow.path_from(world.spawn_cell)
	var at := road.find(cast[0])
	world.wave_starts.clear()
	world.monsters.clear()
	var first: SimMonster = null
	for i: int in cast[1].size():
		var m := _enter(road[at - i], cast[1][i], 1.0, PACE)
		first = m if first == null else first
	for b: SimBuilding in world.buildings.values():
		if b is SimTower:  # the jet waits until the first is two tiles further; no other fire hides what it does
			b.cooldown = 2 * SimWorld.UNIT / PACE if b.type == "water" else 10 * SimWorld.TICK_RATE
	var limit := world.tick + 12 * SimWorld.TICK_RATE
	while first.wash == 0 and not first.sent_back and world.tick < limit:
		await process_frame
	if world.tick >= limit:
		push_error("nothing happened to the first one from %s" % cast[0])
	Engine.time_scale = 0.15  # a frame is long when they are this large
	await create_timer(cast[2]).timeout


## The picture shown where somebody links to the page: 1200 × 630.
func _save_card(title: Image, logo: Image) -> void:
	var card := title.duplicate() as Image
	card.resize(1200, 675, Image.INTERPOLATE_LANCZOS)
	card = card.get_region(Rect2i(0, 30, 1200, 630))
	card.convert(Image.FORMAT_RGBA8)
	var mark := logo.duplicate() as Image
	mark.resize(620, 620 * logo.get_height() / logo.get_width(), Image.INTERPOLATE_LANCZOS)
	mark.convert(Image.FORMAT_RGBA8)
	card.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), Vector2i(216, 44))
	card.convert(Image.FORMAT_RGB8)
	print("card ", error_string(card.save_jpg(SITE + "card.jpg", 0.86)))


## The plates of the page's panels and buttons, and the boards behind everything.
func _save_plates() -> void:
	var sheet: Image = load("res://assets/ui/plates.png")
	for id: String in PLATES:
		save(sheet.get_region(Rect2i(UiTheme.art_rect(id))), id, 0)
	var spec: Dictionary = UiTheme.PLATES["panel"]
	var edge := int(spec.keep + spec.pad) * UiTheme.DENSITY
	save(sheet.get_region(Rect2i(UiTheme.art_rect("panel")).grow(-edge)), "oak", 0)
