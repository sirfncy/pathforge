class_name SimGrid
extends RefCounted
## The game board grid. Pure data, no nodes.
## Coordinates are integers (Vector2i). Cell (0,0) is in the corner.

enum Cell { EMPTY = 0, FENCE = 1, TOWER = 2, BELT = 3, MINER = 4, FACTORY = 5, ROCK = 6, WATER = 7, STOREHOUSE = 8, SPLITTER = 9, TOWN_HALL = 10, HARVESTER = 11, ARMORY = 12, ACADEMY = 13, BRIDGE = 14, WORKSHOP = 15, PUMP = 16, PIPE = 17, SMELTER = 18, WALL_HOLE = 19, LIFE_TREE = 20, PORTAL = 21, TWINSTONE = 22 }  # WALL_HOLE: a wall with a belt running through it  # BRIDGE is never stored in the grid: it sits on a belt
enum Ore { NONE = 0, MINERAL = 1, WOOD = 3, STONE = 4, AETHER = 5, IRON = 6 }

var width: int
var height: int
var _cells: PackedByteArray
var _resources: PackedByteArray  ## nodes on the ground, beneath the buildings


func _init(w: int, h: int) -> void:
	width = w
	height = h
	_cells = PackedByteArray()
	_cells.resize(w * h)
	_cells.fill(Cell.EMPTY)
	_resources = PackedByteArray()
	_resources.resize(w * h)
	_resources.fill(Ore.NONE)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func get_cell(c: Vector2i) -> int:
	if not in_bounds(c):
		return Cell.EMPTY  # outside the map: nothing is there (callers check in_bounds before building)
	return _cells[c.y * width + c.x]


func set_cell(c: Vector2i, value: int) -> void:
	_cells[c.y * width + c.x] = value


func get_resource(c: Vector2i) -> int:
	if not in_bounds(c):
		return Ore.NONE
	return _resources[c.y * width + c.x]


func set_resource(c: Vector2i, value: int) -> void:
	_resources[c.y * width + c.x] = value


## Natural terrain (rock, water): blocks monsters, can't be built on or removed.
func is_terrain(c: Vector2i) -> bool:
	var v := get_cell(c)
	return v == Cell.ROCK or v == Cell.WATER


## Monsters walk on empty ground and over belts, pipes and the Portal (they never block the path).
func is_walkable(c: Vector2i) -> bool:
	var cell := get_cell(c)
	if get_resource(c) != Ore.NONE:
		return false  # resource nodes are rough ground: the monsters go around them
	return cell == Cell.EMPTY or cell == Cell.BELT or cell == Cell.PIPE or cell == Cell.PORTAL


## 1 for every tile the monsters can walk on, row by row (is_walkable for the whole map at once).
func open_ground() -> PackedByteArray:
	var open := PackedByteArray()
	open.resize(_cells.size())
	for i in _cells.size():
		var cell := _cells[i]
		if _resources[i] == Ore.NONE and (cell == Cell.EMPTY or cell == Cell.BELT or cell == Cell.PIPE or cell == Cell.PORTAL):
			open[i] = 1
	return open


## Simple checksum, useful for comparing state (tests, later multiplayer desync).
func checksum() -> int:
	return hash([_cells, _resources])
