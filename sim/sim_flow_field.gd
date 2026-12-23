class_name SimFlowField
extends RefCounted
## Distance field from the exit across the grid. Monsters walk whole tiles in 4 directions
## only (no diagonal steps). Steps cost 10; the diagonal cost and corner rule are kept for
## completeness but no diagonal direction is used.
## One shared field is enough for all monsters since they have the same goal.

const UNREACHABLE := -1
const COST_STRAIGHT := 10
const COST_DIAGONAL := 14
## A fixed neighbor order makes path choice deterministic on equal cost.
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
]

var width: int
var height: int
var _dist: PackedInt32Array
var _grid: SimGrid


static func step_cost(dir: Vector2i) -> int:
	return COST_DIAGONAL if dir.x != 0 and dir.y != 0 else COST_STRAIGHT


## May one step from c in direction dir? (Checks only the move, not the target cell.)
static func can_step(grid: SimGrid, c: Vector2i, dir: Vector2i) -> bool:
	var n := c + dir
	if not grid.in_bounds(n) or not grid.is_walkable(n):
		return false
	if dir.x != 0 and dir.y != 0:
		return grid.is_walkable(Vector2i(c.x + dir.x, c.y)) and grid.is_walkable(Vector2i(c.x, c.y + dir.y))
	return true


func compute(grid: SimGrid, goal: Vector2i) -> void:
	_grid = grid
	width = grid.width
	height = grid.height
	var dist := PackedInt32Array()
	dist.resize(width * height)
	dist.fill(UNREACHABLE)
	_dist = dist
	if not grid.in_bounds(goal) or not grid.is_walkable(goal):
		return
	# Every step costs the same, so a plain queue meets the tiles in order of distance.
	var open := grid.open_ground()  # 1 = free ground nobody has reached yet
	var size := open.size()
	var queue := PackedInt32Array([goal.y * width + goal.x])
	dist[queue[0]] = 0
	open[queue[0]] = 0
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var d := dist[i] + COST_STRAIGHT
		var x := i % width
		if x + 1 < width and open[i + 1]:
			open[i + 1] = 0
			dist[i + 1] = d
			queue.append(i + 1)
		if i + width < size and open[i + width]:
			open[i + width] = 0
			dist[i + width] = d
			queue.append(i + width)
		if x > 0 and open[i - 1]:
			open[i - 1] = 0
			dist[i - 1] = d
			queue.append(i - 1)
		if i >= width and open[i - width]:
			open[i - width] = 0
			dist[i - width] = d
			queue.append(i - width)
	_dist = dist


func distance(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return UNREACHABLE
	return _dist[c.y * width + c.x]


func reachable(c: Vector2i) -> bool:
	return distance(c) != UNREACHABLE


## Next cell toward the goal. Returns c itself if c is the goal or cannot reach it. Of several that are
## as near to it, the first in `order`.
func next_cell(c: Vector2i, order := DIRS) -> Vector2i:
	var d := distance(c)
	if d <= 0:
		return c
	var best := c
	var best_d := d
	for dir in order:
		if not can_step(_grid, c, dir):
			continue
		var n := c + dir
		var nd := distance(n)
		if nd != UNREACHABLE and nd + step_cost(dir) == d and nd < best_d:
			best = n
			best_d = nd
	return best


## The whole path from c to the goal (including both ends). Empty if no path exists. It goes by
## `order` until it comes to one of the tiles in `joins`: from there it is the usual way.
func path_from(c: Vector2i, order := DIRS, joins := {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not reachable(c):
		return out
	out.append(c)
	while distance(c) > 0:
		if joins.has(c):
			order = DIRS
		c = next_cell(c, order)
		out.append(c)
	return out
