class_name SimTerrain
extends RefCounted
## Natural terrain: rock ridges, boulders and lakes. They block monsters like fences do,
## so the player can use them as free walls when building a maze.
##
## Generation is deterministic (seeded RandomNumberGenerator), so every player in a future
## multiplayer game gets the same map. Each feature is only kept if the monsters can
## still walk from the entrance to the exit.

const SPAWN_CLEARANCE := 4   ## no terrain this close to the entrance or exit
const NODE_CLEARANCE := 1    ## keep a ring around resource nodes free for mines and belts


static func generate(world: SimWorld, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var g := world.grid
	# Rock outcrops: mostly short clusters, now and then a longer ridge.
	var ridges := 6 + g.height / 12
	for i in ridges:
		var x := rng.randi_range(4, g.width - 5)
		var length := rng.randi_range(3, 7) if rng.randf() < 0.8 else rng.randi_range(9, 14)
		var y0 := rng.randi_range(0, g.height - length)
		var cells: Array[Vector2i] = []
		var wobble := 0
		for y in range(y0, y0 + length):
			if rng.randf() < 0.35:
				wobble = clampi(wobble + rng.randi_range(-1, 1), -2, 2)
			cells.append(Vector2i(x + wobble, y))
			if rng.randf() < 0.45:
				cells.append(Vector2i(x + wobble + 1, y))
		_try_place(world, cells, SimGrid.Cell.ROCK)
	# Lakes: rough ellipses of water.
	var lake_centres: Array[Vector2i] = []
	for i in 2 + g.height / 30:
		var c := Vector2i(rng.randi_range(6, g.width - 7), rng.randi_range(3, g.height - 4))
		lake_centres.append(c)
		var rx := rng.randf_range(2.0, 3.8)
		var ry := rng.randf_range(1.6, 3.2)
		var cells: Array[Vector2i] = []
		for y in range(c.y - 4, c.y + 5):
			for x in range(c.x - 4, c.x + 5):
				var d := pow((x - c.x) / rx, 2) + pow((y - c.y) / ry, 2)
				if d <= 1.0 + rng.randf_range(-0.25, 0.15):
					cells.append(Vector2i(x, y))
		_try_place(world, cells, SimGrid.Cell.WATER)
	# Streams from the two lakes nearest the long edges out of the map (the view lets them
	# run on into the forest). Each is kept only if the monsters still have a way.
	lake_centres.sort_custom(func(p, q): return mini(p.y, g.height - 1 - p.y) < mini(q.y, g.height - 1 - q.y))
	for li in mini(2, lake_centres.size()):
		var lc: Vector2i = lake_centres[li]
		var step := -1 if lc.y < g.height / 2 else 1
		var x := lc.x
		var stream: Array[Vector2i] = []
		var y := lc.y
		while y >= 0 and y < g.height:
			if rng.randf() < 0.3:
				x = clampi(x + rng.randi_range(-1, 1), 2, g.width - 3)
			stream.append(Vector2i(x, y))
			stream.append(Vector2i(x + 1, y))
			y += step
		_try_place(world, stream, SimGrid.Cell.WATER)
	_balance_halves(world, seed_value)
	# Boulders: small clusters of rock.
	for i in g.width * g.height / 120:
		var c := Vector2i(rng.randi_range(3, g.width - 4), rng.randi_range(0, g.height - 1))
		var cells: Array[Vector2i] = [c]
		if rng.randf() < 0.5:
			cells.append(c + Vector2i(1, 0))
		if rng.randf() < 0.3:
			cells.append(c + Vector2i(0, 1))
		_try_place(world, cells, SimGrid.Cell.ROCK)


## The map's two halves on either side of the entrance–exit line should both have water and
## rock: the emptier half (fewest water cells) gets two lakes, a stream to the map edge and
## a few rock ridges. Uses its own random stream, so the rest of the map stays the same.
static func _balance_halves(world: SimWorld, seed_value: int) -> void:
	var g := world.grid
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 7
	var mid := g.height / 2
	var water_top := 0
	var water_bottom := 0
	for y in g.height:
		for x in g.width:
			if g.get_cell(Vector2i(x, y)) == SimGrid.Cell.WATER:
				if y < mid:
					water_top += 1
				else:
					water_bottom += 1
	var bottom := water_bottom < water_top
	var y_lo := mid + 4 if bottom else 3
	var y_hi := g.height - 4 if bottom else mid - 4
	for i in 2:
		var c := Vector2i(rng.randi_range(6 + i * 12, 16 + i * 12), rng.randi_range(y_lo, y_hi))
		var rx := rng.randf_range(2.4, 3.8)
		var ry := rng.randf_range(1.8, 3.0)
		var cells: Array[Vector2i] = []
		for y in range(c.y - 4, c.y + 5):
			for x in range(c.x - 4, c.x + 5):
				var d := pow((x - c.x) / rx, 2) + pow((y - c.y) / ry, 2)
				if d <= 1.0 + rng.randf_range(-0.25, 0.15):
					cells.append(Vector2i(x, y))
		_try_place(world, cells, SimGrid.Cell.WATER)
		if i == 1:  # a stream from the second lake out over the map edge
			var step := 1 if bottom else -1
			var x := c.x
			var stream: Array[Vector2i] = []
			var y := c.y
			while y >= 0 and y < g.height:
				if rng.randf() < 0.3:
					x = clampi(x + rng.randi_range(-1, 1), 2, g.width - 3)
				stream.append(Vector2i(x, y))
				stream.append(Vector2i(x + 1, y))
				y += step
			_try_place(world, stream, SimGrid.Cell.WATER)
	for i in 4:  # rock ridges
		var x := rng.randi_range(4, g.width - 5)
		var length := rng.randi_range(4, 8)
		var y0 := rng.randi_range(y_lo, maxi(y_lo, y_hi - length))
		var cells: Array[Vector2i] = []
		var wobble := 0
		for y in range(y0, y0 + length):
			if rng.randf() < 0.35:
				wobble = clampi(wobble + rng.randi_range(-1, 1), -2, 2)
			cells.append(Vector2i(x + wobble, y))
			if rng.randf() < 0.5:
				cells.append(Vector2i(x + wobble + 1, y))
		_try_place(world, cells, SimGrid.Cell.ROCK)


const GATE_ROOM := 3  ## so far round the second gate no rock or water is left


## The second gate lies on the northern edge, where there is the most room, on every map somewhere else.
static func place_second_gate(world: SimWorld, seed_value: int) -> void:
	var g := world.grid
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 23 + 11
	var wanted := rng.randi_range(g.width / 5, g.width * 2 / 5)
	var field := SimFlowField.new()
	field.compute(g, world.exit_cell)
	var best := -1
	var most := -(1 << 30)
	for x in range(g.width / 6, g.width * 3 / 5):
		var score := mini(_room_round(g, Vector2i(x, 0)), GATE_ROOM + 1) * 100 - absi(x - wanted)
		if score > most and field.reachable(Vector2i(x, 0)):
			most = score
			best = x
	if best < 0:
		return
	var gate := Vector2i(best, 0)
	world.gates.append(gate)
	for y in GATE_ROOM + 1:
		for x in range(best - GATE_ROOM, best + GATE_ROOM + 1):
			if (Vector2i(x, y) - gate).length_squared() <= GATE_ROOM * GATE_ROOM and g.is_terrain(Vector2i(x, y)):
				g.set_cell(Vector2i(x, y), SimGrid.Cell.EMPTY)


## A node that rock and water shut in could never be used: no belt leads out of it. The narrowest place in
## what shuts it in is opened.
static func open_nodes(world: SimWorld) -> void:
	var g := world.grid
	var open := {}  # all ground that a belt can reach
	_spread(g, world.exit_cell, open)
	for y in g.height:
		for x in g.width:
			var node := Vector2i(x, y)
			if g.get_resource(node) == SimGrid.Ore.NONE or open.has(node):
				continue
			# From the node outwards: first all that costs nothing, then through one more tile of terrain.
			var from := {node: node}
			var near: Array[Vector2i] = [node]
			var far: Array[Vector2i] = []
			var out := node
			while not open.has(out) and not (near.is_empty() and far.is_empty()):
				if near.is_empty():
					near = far
					far = []
				out = near.pop_back()
				for d in SimBuilding.DIRS:
					var next: Vector2i = out + d
					if g.in_bounds(next) and not from.has(next):
						from[next] = out
						(far if g.is_terrain(next) else near).append(next)
			while out != node:
				if g.is_terrain(out):
					g.set_cell(out, SimGrid.Cell.EMPTY)
				out = from[out]
			_spread(g, node, open)


static func _spread(g: SimGrid, start: Vector2i, open: Dictionary) -> void:
	var todo: Array[Vector2i] = [start]
	open[start] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in SimBuilding.DIRS:
			var next: Vector2i = c + d
			if g.in_bounds(next) and not open.has(next) and not g.is_terrain(next):
				open[next] = true
				todo.append(next)


## How far round a tile there is neither rock nor water nor ore, up to GATE_ROOM + 1.
static func _room_round(g: SimGrid, c: Vector2i) -> int:
	for r in GATE_ROOM + 2:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var f := c + Vector2i(x, y)
				if x * x + y * y <= r * r and g.in_bounds(f) and (g.is_terrain(f) or g.get_resource(f) != SimGrid.Ore.NONE):
					return r - 1
	return GATE_ROOM + 1


## Place a feature on the free cells it covers, unless that would cut the path.
static func _try_place(world: SimWorld, cells: Array[Vector2i], kind: int) -> void:
	var g := world.grid
	var placed: Array[Vector2i] = []
	for c in cells:
		if not g.in_bounds(c) or g.get_cell(c) != SimGrid.Cell.EMPTY or not _allowed(world, c):
			continue
		g.set_cell(c, kind)
		placed.append(c)
	if placed.is_empty():
		return
	var test := SimFlowField.new()
	test.compute(g, world.exit_cell)
	if not test.reachable(world.spawn_cell):
		for c in placed:
			g.set_cell(c, SimGrid.Cell.EMPTY)


static func _allowed(world: SimWorld, c: Vector2i) -> bool:
	var g := world.grid
	if (c - world.spawn_cell).length() < SPAWN_CLEARANCE or (c - world.exit_cell).length() < SPAWN_CLEARANCE:
		return false
	for dy in range(-NODE_CLEARANCE, NODE_CLEARANCE + 1):
		for dx in range(-NODE_CLEARANCE, NODE_CLEARANCE + 1):
			if g.get_resource(c + Vector2i(dx, dy)) != SimGrid.Ore.NONE:
				return false
	return true
