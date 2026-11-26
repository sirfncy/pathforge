class_name SimWorld
extends RefCounted
## Hela spelsimuleringen. Stegas fram en tick i taget med step().
## Spelarens handlingar kommer in som kommandon (Dictionary) via queue_command()
## och verkställs i början av nästa tick. Det gör simuleringen deterministisk
## och förberedd för lockstep-multiplayer senare.

const TICK_RATE := 30  # ticks per sekund
const TICK_SECONDS := 1.0 / TICK_RATE
const UNIT := 1000  # positionsenheter per ruta (fixpunkt, inga flyttal i simuleringen)

# Tillfällig testspawner tills riktiga vågor finns.
const DEBUG_SPAWN_COUNT := 15
const DEBUG_SPAWN_INTERVAL := 30  # ticks
const DEBUG_MONSTER_SPEED := 60   # enheter/tick = 1,8 rutor/s
const LEAK_LIMIT := 10

var tick: int = 0
var grid: SimGrid
var flow := SimFlowField.new()
var spawn_cell: Vector2i
var exit_cell: Vector2i
var monsters: Array[SimMonster] = []
var spawned: int = 0
var leaked: int = 0
var game_over := false
## Ökar varje gång vägen ändras, så visningen vet när den ska rita om.
var path_version: int = 0

var _next_id: int = 1
var _pending: Array[Dictionary] = []


func _init(grid_width: int = 40, grid_height: int = 30) -> void:
	grid = SimGrid.new(grid_width, grid_height)
	spawn_cell = Vector2i(0, grid_height / 2)
	exit_cell = Vector2i(grid_width - 1, grid_height / 2)
	_recompute_flow()


static func cell_center(c: Vector2i) -> Vector2i:
	return c * UNIT + Vector2i(UNIT / 2, UNIT / 2)


func queue_command(cmd: Dictionary) -> void:
	_pending.append(cmd)


func step() -> void:
	var cmds := _pending
	_pending = []
	for cmd in cmds:
		_apply(cmd)
	if not game_over:
		_spawn_debug()
		_move_monsters()
	tick += 1


## Går det att lägga ett staket här? Staket får aldrig stänga vägen helt,
## varken från ingången eller för något monster som redan är på banan.
func can_place_fence(c: Vector2i) -> bool:
	if not grid.in_bounds(c) or grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	if c == spawn_cell or c == exit_cell:
		return false
	for m in monsters:
		if m.cell() == c or m.target == c:
			return false
	grid.set_cell(c, SimGrid.Cell.FENCE)
	var test := SimFlowField.new()
	test.compute(grid, exit_cell)
	grid.set_cell(c, SimGrid.Cell.EMPTY)
	if not test.reachable(spawn_cell):
		return false
	for m in monsters:
		if not test.reachable(m.target):
			return false
	return true


func _apply(cmd: Dictionary) -> void:
	match cmd.get("type", ""):
		"place_fence":
			var c: Vector2i = cmd.cell
			if can_place_fence(c):
				grid.set_cell(c, SimGrid.Cell.FENCE)
				_recompute_flow()
		"remove":
			var c: Vector2i = cmd.cell
			if grid.in_bounds(c) and grid.get_cell(c) != SimGrid.Cell.EMPTY:
				grid.set_cell(c, SimGrid.Cell.EMPTY)
				_recompute_flow()
		_:
			push_warning("Okänt kommando: %s" % cmd)


func _recompute_flow() -> void:
	flow.compute(grid, exit_cell)
	path_version += 1


func _spawn_debug() -> void:
	if spawned < DEBUG_SPAWN_COUNT and tick % DEBUG_SPAWN_INTERVAL == 0:
		monsters.append(SimMonster.new(_next_id, spawn_cell, DEBUG_MONSTER_SPEED))
		_next_id += 1
		spawned += 1


func _move_monsters() -> void:
	var survivors: Array[SimMonster] = []
	for m in monsters:
		m.prev_pos = m.pos
		var budget := m.speed
		var done := false
		while budget > 0:
			var goal := cell_center(m.target)
			var delta := goal - m.pos
			var dist := absi(delta.x) + absi(delta.y)  # rörelsen är alltid längs en axel
			if dist > budget:
				m.pos += delta.sign() * budget
				budget = 0
			else:
				m.pos = goal
				budget -= dist
				if m.target == exit_cell:
					done = true
					break
				var nxt := flow.next_cell(m.target)
				if nxt == m.target:
					break  # ska inte hända: staketregeln garanterar en väg
				m.target = nxt
		if done:
			leaked += 1
			if leaked >= LEAK_LIMIT:
				game_over = true
		else:
			survivors.append(m)
	monsters = survivors


func checksum() -> int:
	var parts: Array = [tick, grid.checksum(), leaked, spawned]
	for m in monsters:
		parts.append([m.id, m.pos, m.target])
	return hash(parts)
