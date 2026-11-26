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
## Alla byggnader med eget tillstånd (band, gruvor, fabriker, torn), per ruta.
## Dictionary behåller insättningsordning, så uppdateringsordningen är deterministisk.
var buildings := {}
## Sandlåda/tester: torn skjuter utan ammo.
var infinite_ammo := false
## Sandlåda/tester: torn kostar inget.
var free_towers := false
var projectiles: Array[SimProjectile] = []
var waves: Array[Dictionary]
var prep_ticks: int = SimWaves.PREP_TICKS
var wave_gap_ticks: int = SimWaves.WAVE_GAP_TICKS
## Hur många ticks spelaren har tidigarelagt vågschemat med "Nästa våg nu".
var wave_advance: int = 0
var lives: int = START_LIVES
var result: Result = Result.PLAYING
var spawned: int = 0
var leaked: int = 0
var killed: int = 0
## Händelser från senaste step() (för effekter i visningen). Töms i början av varje tick.
## Varje händelse: {"type": "kill"/"hit"/"splash"/"leak", "pos": Vector2i, ...}; kill/leak har "id".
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
	_place_default_nodes()
	_recompute_flow()


## Noder: 2x2-fält spridda över banan. Sex med mineraler, tre med metall.
func _place_default_nodes() -> void:
	for frac in [Vector2(0.15, 0.2), Vector2(0.15, 0.75), Vector2(0.45, 0.1),
			Vector2(0.45, 0.85), Vector2(0.75, 0.25), Vector2(0.75, 0.7)]:
		_place_node(frac, SimGrid.Ore.MINERAL)
	for frac in [Vector2(0.3, 0.6), Vector2(0.6, 0.35), Vector2(0.9, 0.85)]:
		_place_node(frac, SimGrid.Ore.METAL)


func _place_node(frac: Vector2, ore: int) -> void:
	var o := Vector2i(int(frac.x * grid.width), int(frac.y * grid.height))
	for dy in 2:
		for dx in 2:
			var c := o + Vector2i(dx, dy)
			if grid.in_bounds(c) and c != spawn_cell and c != exit_cell:
				grid.set_resource(c, ore)


## Spelarens kassa av en råvara: allt som ligger i fabrikernas lager.
func stock(item: int) -> int:
	var n := 0
	for b in buildings.values():
		if b is SimFactory:
			n += b.stock(item)
	return n


func minerals() -> int:
	return stock(SimBuilding.Item.MINERAL)


## Kostnad som {föremål: antal}. Bara torn kostar.
func cost_of(kind: int, tower_type: String = "gun") -> Dictionary:
	if kind == SimGrid.Cell.TOWER and not free_towers:
		return SimTowerTypes.TYPES.get(tower_type, SimTowerTypes.TYPES.gun).cost
	return {}


func can_afford(kind: int, tower_type: String = "gun") -> bool:
	var cost := cost_of(kind, tower_type)
	for item in cost:
		if stock(item) < cost[item]:
			return false
	return true


## Dra råvaror från fabrikerna i byggordning.
func _pay(cost: Dictionary) -> void:
	for item in cost:
		var amount: int = cost[item]
		for b in buildings.values():
			if amount <= 0:
				break
			if b is SimFactory:
				var take := mini(b.stock(item), amount)
				b.inputs[item] -= take
				amount -= take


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
		_tick_buildings()
		_move_monsters()
		_move_projectiles()
		_fire_towers()
		_remove_dead()
		_check_result()
	tick += 1


func wave_start_tick(i: int) -> int:
	return prep_ticks + i * wave_gap_ticks - wave_advance


## Antal vågor som har startat (0 under byggtiden före första vågen).
func waves_started() -> int:
	if tick < prep_ticks - wave_advance:
		return 0
	return mini(waves.size(), (tick - prep_ticks + wave_advance) / wave_gap_ticks + 1)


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


## Går det att bygga här? Alla byggnader blockerar och får aldrig stänga vägen helt,
## varken från ingången eller för något monster som redan är på banan.
## Gruvor måste stå på en mineralnod; annat får inte byggas på noder.
func can_build(c: Vector2i, kind: int = SimGrid.Cell.FENCE) -> bool:
	if not grid.in_bounds(c) or grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	var on_node := grid.get_resource(c) != SimGrid.Ore.NONE
	if (kind == SimGrid.Cell.MINER) != on_node:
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
		"build":
			_build(cmd.cell, cmd.kind, cmd.get("dir", 0), cmd.get("tower", "gun"))
		"next_wave_now":
			# Nästa våg startar den här ticken; alla senare vågor flyttas lika mycket.
			var n := waves_started()
			if n < waves.size():
				wave_advance += wave_start_tick(n) - tick
		"rotate":
			var rb: SimBuilding = buildings.get(cmd.cell)
			if rb != null and not (rb is SimTower):
				rb.dir = posmod(cmd.dir, 4)
		"set_recipe":
			var f: SimBuilding = buildings.get(cmd.cell)
			if f is SimFactory:
				f.set_recipe(cmd.recipe)
		"place_fence":
			_build(cmd.cell, SimGrid.Cell.FENCE)
		"place_tower":
			_build(cmd.cell, SimGrid.Cell.TOWER)
		"remove":
			var c: Vector2i = cmd.cell
			if grid.in_bounds(c) and grid.get_cell(c) != SimGrid.Cell.EMPTY:
				if grid.get_cell(c) == SimGrid.Cell.TOWER:
					towers = towers.filter(func(t: SimTower) -> bool: return t.cell != c)
				buildings.erase(c)
				grid.set_cell(c, SimGrid.Cell.EMPTY)
				_recompute_flow()
		_:
			push_warning("Okänt kommando: %s" % cmd)


func _build(c: Vector2i, kind: int, dir: int = 0, tower_type: String = "gun") -> void:
	if not can_build(c, kind) or not can_afford(kind, tower_type):
		return
	_pay(cost_of(kind, tower_type))
	grid.set_cell(c, kind)
	var b: SimBuilding = null
	match kind:
		SimGrid.Cell.TOWER:
			var t := SimTower.new(_new_id(), c, dir, tower_type)
			towers.append(t)
			b = t
		SimGrid.Cell.BELT:
			b = SimBelt.new(_new_id(), c, dir)
		SimGrid.Cell.MINER:
			var m := SimMiner.new(_new_id(), c, dir)
			m.item = SimBuilding.Item.METAL if grid.get_resource(c) == SimGrid.Ore.METAL else SimBuilding.Item.MINERAL
			b = m
		SimGrid.Cell.FACTORY:
			b = SimFactory.new(_new_id(), c, dir)
	if b != null:
		buildings[c] = b
	_recompute_flow()


func _tick_buildings() -> void:
	for b in buildings.values():
		b.tick(self)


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
	elif not waves.is_empty() and spawned == total_monsters() and monsters.is_empty():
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
			events.append({"type": "leak", "pos": m.pos, "id": m.id})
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
			if p.splash > 0:
				var r2 := p.splash * p.splash
				for m in monsters:
					var d := m.pos - p.pos
					if m.hp > 0 and d.x * d.x + d.y * d.y <= r2:
						m.hp -= p.damage
				events.append({"type": "splash", "pos": p.pos, "radius": p.splash})
			else:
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
		if t.ammo <= 0 and not infinite_ammo:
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
			var shot := SimProjectile.new(_new_id(), origin, best.id, t.damage, t.projectile_speed)
			events.append({"type": "shot", "pos": origin, "tower": t.type})
			shot.splash = t.splash
			projectiles.append(shot)
			t.cooldown = t.cooldown_ticks
			if not infinite_ammo:
				t.ammo -= 1


func _remove_dead() -> void:
	var alive: Array[SimMonster] = []
	for m in monsters:
		if m.hp > 0:
			alive.append(m)
		else:
			killed += 1
			events.append({"type": "kill", "pos": m.pos, "id": m.id})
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
	var parts: Array = [tick, grid.checksum(), leaked, spawned, killed, lives, result, wave_advance, stock(SimBuilding.Item.MINERAL), stock(SimBuilding.Item.METAL)]
	for m in monsters:
		parts.append([m.id, m.from_cell, m.target, m.progress, m.hp])
	for b in buildings.values():
		parts.append(b.state())
	for p in projectiles:
		parts.append([p.id, p.pos, p.target_id])
	return hash(parts)
