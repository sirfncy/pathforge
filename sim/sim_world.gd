class_name SimWorld
extends RefCounted
## Hela spelsimuleringen. Stegas fram en tick i taget med step().
## Spelarens handlingar kommer in som kommandon (Dictionary) via queue_command()
## och verkställs i början av nästa tick. Det gör simuleringen deterministisk
## och förberedd för lockstep-multiplayer senare.

const TICK_RATE := 30  # ticks per sekund
const TICK_SECONDS := 1.0 / TICK_RATE
const UNIT := 1000  # positionsenheter per ruta (fixpunkt, inga flyttal i simuleringen)

const START_LIVES := 20

enum Result { PLAYING, WON, LOST }

var tick: int = 0
var grid: SimGrid
var flow := SimFlowField.new()
var spawn_cell: Vector2i
var exit_cell: Vector2i
var monsters: Array[SimMonster] = []
var towers: Array[SimTower] = []
var projectiles: Array[SimProjectile] = []
var waves: Array[Dictionary]
var prep_ticks: int = SimWaves.PREP_TICKS
var wave_gap_ticks: int = SimWaves.WAVE_GAP_TICKS
var lives: int = START_LIVES
var result: Result = Result.PLAYING
var spawned: int = 0
var leaked: int = 0
var killed: int = 0
## Händelser från senaste step() (för effekter i visningen). Töms i början av varje tick.
## Varje händelse: {"type": "kill"/"hit"/"leak", "pos": Vector2i}
var events: Array[Dictionary] = []
## Ökar varje gång vägen ändras, så visningen vet när den ska rita om.
var path_version: int = 0

var _next_id: int = 1
var _pending: Array[Dictionary] = []


func _init(grid_width: int = 40, grid_height: int = 30, p_waves: Array[Dictionary] = SimWaves.default_waves()) -> void:
	waves = p_waves
	grid = SimGrid.new(grid_width, grid_height)
	spawn_cell = Vector2i(0, grid_height / 2)
	exit_cell = Vector2i(grid_width - 1, grid_height / 2)
	_recompute_flow()


static func cell_center(c: Vector2i) -> Vector2i:
	return c * UNIT + Vector2i(UNIT / 2, UNIT / 2)


func queue_command(cmd: Dictionary) -> void:
	_pending.append(cmd)


func step() -> void:
	events.clear()
	var cmds := _pending
	_pending = []
	for cmd in cmds:
		_apply(cmd)
	if result == Result.PLAYING:
		_spawn_waves()
		_move_monsters()
		_move_projectiles()
		_fire_towers()
		_remove_dead()
		_check_result()
	tick += 1


func wave_start_tick(i: int) -> int:
	return prep_ticks + i * wave_gap_ticks


## Antal vågor som har startat (0 under byggtiden före första vågen).
func waves_started() -> int:
	if tick < prep_ticks:
		return 0
	return mini(waves.size(), (tick - prep_ticks) / wave_gap_ticks + 1)


## Ticks kvar tills nästa våg startar, eller -1 om alla har startat.
func ticks_to_next_wave() -> int:
	var n := waves_started()
	if n >= waves.size():
		return -1
	return wave_start_tick(n) - tick


func total_monsters() -> int:
	var n := 0
	for w in waves:
		n += w.count
	return n


## Går det att bygga här? Staket och torn får aldrig stänga vägen helt,
## varken från ingången eller för något monster som redan är på banan.
func can_build(c: Vector2i) -> bool:
	if not grid.in_bounds(c) or grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	if c == spawn_cell or c == exit_cell:
		return false
	for m in monsters:
		if c in m.blocked_cells():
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
			_build(cmd.cell, SimGrid.Cell.FENCE)
		"place_tower":
			_build(cmd.cell, SimGrid.Cell.TOWER)
		"remove":
			var c: Vector2i = cmd.cell
			if grid.in_bounds(c) and grid.get_cell(c) != SimGrid.Cell.EMPTY:
				if grid.get_cell(c) == SimGrid.Cell.TOWER:
					towers = towers.filter(func(t: SimTower) -> bool: return t.cell != c)
				grid.set_cell(c, SimGrid.Cell.EMPTY)
				_recompute_flow()
		_:
			push_warning("Okänt kommando: %s" % cmd)


func _build(c: Vector2i, kind: int) -> void:
	if not can_build(c):
		return
	grid.set_cell(c, kind)
	if kind == SimGrid.Cell.TOWER:
		towers.append(SimTower.new(_new_id(), c))
	_recompute_flow()


func _new_id() -> int:
	_next_id += 1
	return _next_id - 1


func _recompute_flow() -> void:
	flow.compute(grid, exit_cell)
	path_version += 1


func _spawn_waves() -> void:
	# Schemat är en ren funktion av tick, så inget extra tillstånd behövs.
	for i in waves.size():
		var t := tick - wave_start_tick(i)
		if t < 0:
			break
		var w: Dictionary = waves[i]
		if t % w.interval == 0 and t / w.interval < w.count:
			var m := SimMonster.new(_new_id(), spawn_cell, w.speed, w.hp)
			m.wave = i
			monsters.append(m)
			spawned += 1


func _check_result() -> void:
	if lives <= 0:
		result = Result.LOST
	elif spawned == total_monsters() and monsters.is_empty():
		result = Result.WON


func _move_monsters() -> void:
	var survivors: Array[SimMonster] = []
	for m in monsters:
		m.prev_pos = m.pos
		m.progress += m.speed
		var done := false
		while m.progress >= m.segment_length():
			m.progress -= m.segment_length()
			m.from_cell = m.target
			if m.target == exit_cell:
				done = true
				break
			var nxt := flow.next_cell(m.target)
			if nxt == m.target:
				m.progress = 0
				break  # ska inte hända: staketregeln garanterar en väg
			m.target = nxt
		m.update_pos()
		if done:
			leaked += 1
			lives = maxi(lives - 1, 0)
			events.append({"type": "leak", "pos": m.pos})
		else:
			survivors.append(m)
	monsters = survivors


## Hur långt monstret har kvar till utgången, i enheter. Används för att sikta.
func remaining_distance(m: SimMonster) -> int:
	return flow.distance(m.target) * (UNIT / SimFlowField.COST_STRAIGHT) + m.segment_length() - m.progress


func _move_projectiles() -> void:
	var by_id := {}
	for m in monsters:
		by_id[m.id] = m
	var flying: Array[SimProjectile] = []
	for p in projectiles:
		p.prev_pos = p.pos
		var target: SimMonster = by_id.get(p.target_id)
		if target == null or target.hp <= 0:
			continue  # målet är borta, skottet försvinner
		var delta := target.pos - p.pos
		var dist := isqrt(delta.x * delta.x + delta.y * delta.y)
		if dist <= p.speed:
			p.pos = target.pos
			target.hp -= p.damage
			events.append({"type": "hit", "pos": target.pos})
			continue
		p.pos += delta * p.speed / dist
		flying.append(p)
	projectiles = flying


func _fire_towers() -> void:
	for t in towers:
		if t.cooldown > 0:
			t.cooldown -= 1
			continue
		var origin := cell_center(t.cell)
		var best: SimMonster = null
		var best_rem := 0
		var r2 := t.range_units * t.range_units
		for m in monsters:
			if m.hp <= 0:
				continue
			var d := m.pos - origin
			if d.x * d.x + d.y * d.y > r2:
				continue
			var rem := remaining_distance(m)
			if best == null or rem < best_rem:
				best = m
				best_rem = rem
		if best != null:
			projectiles.append(SimProjectile.new(_new_id(), origin, best.id, t.damage, t.projectile_speed))
			t.cooldown = t.cooldown_ticks


func _remove_dead() -> void:
	var alive: Array[SimMonster] = []
	for m in monsters:
		if m.hp > 0:
			alive.append(m)
		else:
			killed += 1
			events.append({"type": "kill", "pos": m.pos})
	monsters = alive


## Heltalsroten, exakt (inga avrundningsskillnader mellan maskiner).
static func isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var r := int(sqrt(float(n)))
	while r * r > n:
		r -= 1
	while (r + 1) * (r + 1) <= n:
		r += 1
	return r


func checksum() -> int:
	var parts: Array = [tick, grid.checksum(), leaked, spawned, killed, lives, result]
	for m in monsters:
		parts.append([m.id, m.from_cell, m.target, m.progress, m.hp])
	for t in towers:
		parts.append([t.id, t.cell, t.cooldown])
	for p in projectiles:
		parts.append([p.id, p.pos, p.target_id])
	return hash(parts)
