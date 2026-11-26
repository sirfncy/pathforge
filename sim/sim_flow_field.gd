class_name SimFlowField
extends RefCounted
## Avståndsfält (BFS) från utgången över rutnätet, 4-grannar.
## Varje monster går till den granne som har avstånd ett mindre.
## Ett gemensamt fält räcker för alla monster eftersom de har samma mål.

const UNREACHABLE := -1
## Fast grannordning gör vägvalet deterministiskt vid lika avstånd.
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var width: int
var height: int
var _dist: PackedInt32Array


func compute(grid: SimGrid, goal: Vector2i) -> void:
	width = grid.width
	height = grid.height
	_dist = PackedInt32Array()
	_dist.resize(width * height)
	_dist.fill(UNREACHABLE)
	if not grid.in_bounds(goal) or not grid.is_walkable(goal):
		return
	var queue: Array[Vector2i] = [goal]
	_dist[goal.y * width + goal.x] = 0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d := _dist[c.y * width + c.x]
		for dir in DIRS:
			var n := c + dir
			if not grid.in_bounds(n) or not grid.is_walkable(n):
				continue
			var i := n.y * width + n.x
			if _dist[i] == UNREACHABLE:
				_dist[i] = d + 1
				queue.append(n)


func distance(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return UNREACHABLE
	return _dist[c.y * width + c.x]


func reachable(c: Vector2i) -> bool:
	return distance(c) != UNREACHABLE


## Nästa ruta mot målet. Returnerar c själv om c är målet eller inte når fram.
func next_cell(c: Vector2i) -> Vector2i:
	var d := distance(c)
	if d <= 0:
		return c
	for dir in DIRS:
		var n := c + dir
		if distance(n) == d - 1:
			return n
	return c


## Hela vägen från c till målet (inklusive båda ändar). Tom om ingen väg finns.
func path_from(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not reachable(c):
		return out
	out.append(c)
	while distance(c) > 0:
		c = next_cell(c)
		out.append(c)
	return out
