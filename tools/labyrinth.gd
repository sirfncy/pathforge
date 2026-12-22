extends "res://tools/staged.gd"
## The web page's picture of mazing (site/img/mazing.webp): a double spiral, the longest road that
## fits in its square, built on the small map with the game's own pieces. The creatures walk
## through it for real, and five supply lines bring every tower its ammunition: through the walls
## and high over the lanes. tools/pictures.sh runs it.
## Trying things out: … --script tools/labyrinth.gd -- --monster-gallery --try=<file.jpg>
## [--moments=<how many, three ticks apart>]

const CORNER := Vector2i(12, 7)  ## of the square; its walls are one tile wide, its lanes two
const SIDE := 5  ## lanes along each side
## From lane to lane: in round the outside, through the middle, and out again between the walls.
const ROAD := [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2),
	Vector2i(4, 3), Vector2i(3, 3), Vector2i(2, 3), Vector2i(1, 3), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2),
	Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4),
	Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
]
const TOWERS := {  ## where in the square, by what they shoot (see LINES)
	Vector2i(2, 15): "arrow", Vector2i(8, 15): "ranger", Vector2i(13, 15): "volley", Vector2i(4, 12): "volley", Vector2i(6, 12): "arrow",
	Vector2i(9, 9): "ranger", Vector2i(11, 9): "arrow",
	Vector2i(0, 13): "splash", Vector2i(3, 9): "trebuchet", Vector2i(3, 11): "rockfall",
	Vector2i(3, 3): "frost", Vector2i(5, 3): "slow",
	Vector2i(7, 6): "thunder", Vector2i(9, 6): "tempest",
	Vector2i(15, 2): "sniper", Vector2i(12, 3): "bombard", Vector2i(12, 5): "deadeye", Vector2i(12, 7): "sniper", Vector2i(12, 9): "bombard",
	Vector2i(15, 10): "deadeye",
}
## [goods, corners up to what the line feeds, its splitters, where it is raised over another line],
## seen from the square's corner (see staged.gd).
const LINES := [
	[ITEM.ARROW, [Vector2i(1, 18), Vector2i(1, 16), Vector2i(13, 16), Vector2i(13, 15)], [Vector2i(2, 16), Vector2i(5, 16), Vector2i(8, 16), Vector2i(10, 16)]],
	[ITEM.ARROW, [Vector2i(5, 15), Vector2i(5, 11)], [Vector2i(5, 12)]],
	[ITEM.ARROW, [Vector2i(10, 15), Vector2i(10, 8)], [Vector2i(10, 9)]],
	[ITEM.BOULDER, [Vector2i(-1, 15), Vector2i(-1, 10), Vector2i(0, 10)], [Vector2i(-1, 13)]],
	[ITEM.BOULDER, [Vector2i(0, 10), Vector2i(4, 10)], [Vector2i(3, 10)]],
	[ITEM.AETHER_ENERGY, [Vector2i(8, -3), Vector2i(8, 7)], [Vector2i(8, 6)]],
	[ITEM.MINERAL, [Vector2i(10, -2), Vector2i(4, -2), Vector2i(4, 4)], [Vector2i(4, 3)], [Vector2i(8, -2)]],
	[ITEM.FIRE_ARROW, [Vector2i(18, -1), Vector2i(16, -1), Vector2i(16, 10), Vector2i(15, 10)], [Vector2i(16, 2), Vector2i(16, 4), Vector2i(16, 8)]],
	[ITEM.FIRE_ARROW, [Vector2i(15, 4), Vector2i(11, 4)], [Vector2i(12, 4)]],
	[ITEM.FIRE_ARROW, [Vector2i(15, 8), Vector2i(11, 8)], [Vector2i(12, 8)]],
	# What the works are fed with.
	[ITEM.WOOD, [Vector2i(4, 19), Vector2i(4, 18), Vector2i(3, 18)], []],
	[ITEM.STONE, [Vector2i(-4, 16), Vector2i(-4, 15), Vector2i(-3, 15)], []],
	[ITEM.MINERAL, [Vector2i(12, -4), Vector2i(17, -4), Vector2i(17, -3)], []],
	[ITEM.WOOD, [Vector2i(20, 0), Vector2i(20, -5), Vector2i(18, -5), Vector2i(18, -3)], []],
	[ITEM.AETHER_GLASS, [Vector2i(21, -6), Vector2i(8, -6), Vector2i(8, -5)], []],
]
const WORKS := [  # [kind, place, direction, recipe]
	[CELL.HARVESTER, Vector2i(5, 18), 2, ""], [CELL.HARVESTER, Vector2i(5, 19), 2, ""], [CELL.FACTORY, Vector2i(3, 18), 2, "arrows"],
	[CELL.MINER, Vector2i(-5, 15), 0, ""], [CELL.MINER, Vector2i(-5, 16), 0, ""], [CELL.FACTORY, Vector2i(-3, 15), 0, "boulders"],
	[CELL.MINER, Vector2i(10, -3), 1, ""], [CELL.MINER, Vector2i(11, -4), 0, ""], [CELL.HARVESTER, Vector2i(19, 0), 0, ""],
	[CELL.ARMORY, Vector2i(18, -3), 1, "fire_arrows"], [CELL.ARMORY, Vector2i(8, -5), 1, "aether_energy"],
]
## Who walks on the road, from the way out and back to the way in: [the wave they come in, how
## many, tiles between them].
const WALKERS := [
	[1, 9, 1.1], [0, 9, 1.1], [4, 5, 1.7], [5, 10, 0.9], [2, 8, 1.2], [6, 5, 1.6], [3, 10, 0.7], [8, 6, 1.7], [0, 9, 1.1],
	[4, 5, 1.7], [1, 9, 1.0],
]

const WAIT := 126  ## ticks of battle before the picture


func _run() -> void:
	await create_timer(1.0).timeout
	_main = current_scene
	_main._hud.hide()
	_main._monster_view.show_bars = false
	_main._light.show_time(180.0)
	_lay_out_walls()
	_clear(func(c: Vector2i) -> bool: return _lanes.grow(1).has_point(c) or _walls.has(c) or _walls.has(c - Vector2i(1, 0)))
	_build(TOWERS, LINES, WORKS, CORNER)
	_main._rig.position = Vector3(CORNER.x + 8.2, 0, CORNER.y + 7.6)
	_main._rig.camera.size = 18.5
	_main._rig.fit_depth()
	_main._rig.set_process(false)
	await create_timer(4.0).timeout  # shaders
	_walk()
	await _ticks(WAIT)
	for i in maxi(int(_arg("moments")), 1):
		_keep(await _photo(), "mazing", 1600, i)
		await _ticks(3)
	quit()


func _lay_out_walls() -> void:
	var open := {Vector2i(0, 1): true, Vector2i(0, 2): true, Vector2i(15, 13): true, Vector2i(15, 14): true}
	for i in ROAD.size() - 1:
		var a: Vector2i = ROAD[i]
		var b: Vector2i = ROAD[i + 1]
		var gap := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y)) * 3  # the wall between two lanes
		for k in [1, 2]:
			open[gap + (Vector2i(0, k) if a.y == b.y else Vector2i(k, 0))] = true
	_lanes = Rect2i(CORNER, Vector2i.ONE * (SIDE * 3 + 1))
	for x in _lanes.size.x:
		for y in _lanes.size.y:
			if (x % 3 == 0 or y % 3 == 0) and not open.has(Vector2i(x, y)):
				_walls[CORNER + Vector2i(x, y)] = true
	# The ways round the square are closed.
	_wall(Vector2i(CORNER.x + SIDE * 3, 0), Vector2i(CORNER.x + SIDE * 3, CORNER.y))
	_wall(Vector2i(CORNER.x, CORNER.y + SIDE * 3), Vector2i(CORNER.x, _main.world.grid.height - 1))


## The creatures take their places along the road they will walk, the first of them at the way out.
func _walk() -> void:
	var world: SimWorld = _main.world
	var road := world.flow.path_from(world.spawn_cell)
	var way_out := CORNER + Vector2i.ONE * (SIDE * 3 - 1)
	while road.size() > 1 and not Rect2i(way_out - Vector2i.ONE, Vector2i.ONE * 2).has_point(road[-1]):
		road.pop_back()
	for group: Array in WALKERS:
		for i in group[1]:
			if road.size() < 2:
				return
			var w: Dictionary = world.waves[group[0]]
			var m := SimMonster.new(world._new_id(), road[-1], w.speed, 1 << 20)
			m.wave = group[0]
			world.monsters.append(m)
			var gap: float = group[2]
			while gap > 0.0 and road.size() > 1:
				gap -= Vector2(road[-1] - road[-2]).length()
				road.pop_back()
