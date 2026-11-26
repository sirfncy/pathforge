class_name SimFlowField
extends RefCounted
## Distance field (Dijkstra) from the exit across the grid, 8 directions.
## Straight steps cost 10, diagonal 14 (integers, ≈ 10·√2).
## Diagonal steps may not cut corners: both adjacent straight cells must be free.
## One shared field is enough for all monsters since they have the same goal.

const UNREACHABLE := -1
const COST_STRAIGHT := 10
const COST_DIAGONAL := 14
## A fixed neighbor order makes path choice deterministic on equal cost.
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
]
const _KEY := 1 << 20  # heap key = distance * _KEY + index

var width: int
var height: int
var _dist: PackedInt32Array
var _grid: SimGrid
var _heap := PackedInt64Array()  # member, not parameter: packed arrays are copied on write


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
	_dist = PackedInt32Array()
	_dist.resize(width * height)
	_dist.fill(UNREACHABLE)
	if not grid.in_bounds(goal) or not grid.is_walkable(goal):
		return
	_heap.clear()
	var gi := goal.y * width + goal.x
	_dist[gi] = 0
	_heap_push(gi)
	while _heap.size() > 0:
		var key := _heap_pop()
		var i := key % _KEY
		var d := key / _KEY
		if d != _dist[i]:
			continue  # stale entry
		var c := Vector2i(i % width, i / width)
		for dir in DIRS:
			# Moves are symmetric, so "can go c -> n" = "can go n -> c".
			if not can_step(grid, c, dir):
				continue
			var n := c + dir
			var ni := n.y * width + n.x
			var nd := d + step_cost(dir)
			if _dist[ni] == UNREACHABLE or nd < _dist[ni]:
				_dist[ni] = nd
				_heap_push(ni, nd)


func distance(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return UNREACHABLE
	return _dist[c.y * width + c.x]


func reachable(c: Vector2i) -> bool:
	return distance(c) != UNREACHABLE


## Next cell toward the goal. Returns c itself if c is the goal or cannot reach it.
func next_cell(c: Vector2i) -> Vector2i:
	var d := distance(c)
	if d <= 0:
		return c
	var best := c
	var best_d := d
	for dir in DIRS:
		if not can_step(_grid, c, dir):
			continue
		var n := c + dir
		var nd := distance(n)
		if nd != UNREACHABLE and nd + step_cost(dir) == d and nd < best_d:
			best = n
			best_d = nd
	return best


## The whole path from c to the goal (including both ends). Empty if no path exists.
func path_from(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not reachable(c):
		return out
	out.append(c)
	while distance(c) > 0:
		c = next_cell(c)
		out.append(c)
	return out


# --- Minimal binary heap of integers (lowest first) ---

func _heap_push(index: int, dist: int = 0) -> void:
	_heap.append(dist * _KEY + index)
	var i := _heap.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if _heap[p] <= _heap[i]:
			break
		var t := _heap[p]; _heap[p] = _heap[i]; _heap[i] = t
		i = p


func _heap_pop() -> int:
	var top := _heap[0]
	var last := _heap[_heap.size() - 1]
	_heap.resize(_heap.size() - 1)
	if _heap.size() > 0:
		_heap[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < _heap.size() and _heap[l] < _heap[m]: m = l
			if r < _heap.size() and _heap[r] < _heap[m]: m = r
			if m == i:
				break
			var t := _heap[m]; _heap[m] = _heap[i]; _heap[i] = t
			i = m
	return top
