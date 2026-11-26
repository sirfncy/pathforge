class_name SimGrid
extends RefCounted
## Spelplanens rutnät. Ren data, inga noder.
## Koordinater är heltal (Vector2i). Cell (0,0) är i hörnet.

enum Cell { EMPTY = 0, FENCE = 1, TOWER = 2, BELT = 3, MINER = 4, FACTORY = 5 }
enum Ore { NONE = 0, MINERAL = 1, METAL = 2 }

var width: int
var height: int
var _cells: PackedByteArray
var _resources: PackedByteArray  ## noder på marken, under byggnaderna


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
	return _cells[c.y * width + c.x]


func set_cell(c: Vector2i, value: int) -> void:
	_cells[c.y * width + c.x] = value


func get_resource(c: Vector2i) -> int:
	return _resources[c.y * width + c.x]


func set_resource(c: Vector2i, value: int) -> void:
	_resources[c.y * width + c.x] = value


func is_walkable(c: Vector2i) -> bool:
	return get_cell(c) == Cell.EMPTY


## Enkel checksumma, användbar för att jämföra tillstånd (tester, senare multiplayer-desync).
func checksum() -> int:
	return hash([_cells, _resources])
