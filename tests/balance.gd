extends SceneTree
## Balance bot: plays all ten waves in the simulation without graphics and prints how it goes.
## Run: godot --headless --path . --script res://tests/balance.gd
##
## Simplification: the bot builds no belts. Instead each miner counts as delivering
## its raw material (at the SimMiner rate) to a shared pool: wood becomes arrows, stone
## becomes boulders (by the real recipes) and minerals pay for tower upgrades. Towers are
## free, so the bot only builds a new one when every tower it has is well stocked.
## Combat, paths, waves, costs and rates are the simulation's own.

const STRATEGIES := [
	# name, maze (fence walls), miners at start, new miners per wave, max miners, mineral miners
	{"name": "Strong", "maze": true, "miners0": 4, "miners_per_wave": 3, "max_miners": 24, "mineral_miners": 3},
	{"name": "Medium", "maze": true, "miners0": 3, "miners_per_wave": 2, "max_miners": 12, "mineral_miners": 1},
	{"name": "Weak", "maze": false, "miners0": 2, "miners_per_wave": 1, "max_miners": 6, "mineral_miners": 0},
]


## Ammo that fits on the belt in front of a tower (roughly a short belt).
const BELT_QUEUE := 5


## Put ammo in the magazine first, the rest in the belt queue.
func _deliver(t: SimTower, amount: int, belt_queue: Dictionary) -> void:
	var into_mag := mini(amount, SimTower.AMMO_MAX - t.ammo)
	t.ammo += into_mag
	belt_queue[t.id] = mini(BELT_QUEUE, belt_queue.get(t.id, 0) + amount - into_mag)


func _init() -> void:
	for s in STRATEGIES:
		_run(s)
	quit()


func _run(s: Dictionary) -> void:
	var w := SimWorld.new(40, 60, SimWaves.default_waves(), 1337)  # the real map with terrain
	w.free_towers = true  # upgrades are paid from the bot's own pool
	w.instant_build = true
	if s.maze:
		_build_maze(w)
	w.step()
	var path_len := w.flow.distance(w.spawn_cell) / 10.0
	var candidates := _tower_spots(w)
	var wood := 0.0
	var stone := 0.0
	var minerals := 0.0
	var upgrades := 0
	var leaked_by_wave := {}
	var towers_at_wave := {}
	var belt_queue := {}  # tower id -> ammo queued on the belt in front of the tower
	var starved := {}   # wave -> max number of towers without ammo
	var arrows_per_wood: int = SimRecipes.RECIPES.arrows.out_count
	var boulders_per_stone: int = SimRecipes.RECIPES.boulders.out_count
	var mine_rate := 1.0 / SimMiner.INTERVAL   # raw materials per tick per miner
	while w.result == SimWorld.Result.PLAYING and w.tick < 60 * 60 * SimWorld.TICK_RATE:
		var wave := w.waves_started()
		var miners: int = mini(s.max_miners, s.miners0 + s.miners_per_wave * wave)
		# Roughly 60 % of the mines on wood, 40 % on stone.
		var stone_miners := miners * 2 / 5
		wood += (miners - stone_miners) * mine_rate
		stone += stone_miners * mine_rate
		minerals += s.mineral_miners * mine_rate
		# The belt queue in front of each tower refills the magazine as the tower fires.
		for t in w.towers:
			var q: int = belt_queue.get(t.id, 0)
			var take := mini(q, SimTower.AMMO_MAX - t.ammo)
			t.ammo += take
			belt_queue[t.id] = q - take
		# Top up ammo (magazine + belt queue) from the pool.
		for t in w.towers:
			var need: int = SimTower.AMMO_MAX - t.ammo + BELT_QUEUE - belt_queue.get(t.id, 0)
			if need <= 0:
				continue
			if t.ammo_item == SimBuilding.Item.BOULDER:
				var n := mini(ceili(need / float(boulders_per_stone)), int(stone))
				_deliver(t, n * boulders_per_stone, belt_queue)
				stone -= n
			else:
				var n := mini(ceili(need / float(arrows_per_wood)), int(wood))
				_deliver(t, n * arrows_per_wood, belt_queue)
				wood -= n
		# A sensible player does not build more towers than the mines can keep supplied.
		var low_ammo := 0
		for t in w.towers:
			if t.ammo < 4:
				low_ammo += 1
		# One mine keeps roughly 1.5 towers firing; a player also has belts to lay for each tower.
		var max_towers := miners * 3 / 2
		if not candidates.is_empty() and low_ammo == 0 and w.towers.size() < max_towers and wood >= 3 \
				and w.tick % (5 * SimWorld.TICK_RATE) == 0:
			var type := "splash" if w.towers.size() % 3 == 2 and stone >= 3 else "arrow"
			var c: Vector2i = candidates.pop_front()
			if w.can_build(c, SimGrid.Cell.TOWER):
				w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": type})
		# Spend minerals on upgrades, alternating between the two paths.
		for t in w.towers:
			var ups: Array = SimTowerTypes.TYPES[t.type].upgrades
			if ups.is_empty():
				continue
			var to: String = ups[upgrades % 2]
			var cost: int = SimTowerTypes.TYPES[to].cost.get(SimBuilding.Item.MINERAL, 0)
			if minerals >= cost:
				t.set_type(to)
				minerals -= cost
				upgrades += 1
			break
		var wave_of := {}
		for m in w.monsters:
			wave_of[m.id] = m.wave + 1
		w.step()
		for e in w.events:
			if e.type == "leak":
				var mw: int = wave_of.get(e.id, wave)
				leaked_by_wave[mw] = leaked_by_wave.get(mw, 0) + 1
		towers_at_wave[wave] = w.towers.size()
		if w.tick % (5 * SimWorld.TICK_RATE) == 0 and not w.towers.is_empty():
			var empty := 0
			for t in w.towers:
				if t.ammo == 0:
					empty += 1
			starved[wave] = maxi(starved.get(wave, 0), empty)
	var parts := []
	for i in range(1, w.waves.size() + 1):
		parts.append("w%d:%d(%dt,%dempty)" % [i, leaked_by_wave.get(i, 0), towers_at_wave.get(i, 0), starved.get(i, 0)])
	var res := "WIN" if w.result == SimWorld.Result.WON else ("LOSS in wave %d" % w.waves_started())
	print("%-6s path %.0f  %s  lives left %d  killed %d  upgrades %d  |  leaks per wave (towers): %s" % [
		s.name, path_len, res, w.lives, w.killed, upgrades, " ".join(parts)])


## Serpentine maze: vertical fence walls every fourth column with the gap alternating top/bottom.
## Nodes and fences that would close the path are skipped, just like for a player.
func _build_maze(w: SimWorld) -> void:
	var gap_top := true
	for x in range(3, w.grid.width - 2, 4):
		for y in w.grid.height:
			var in_gap := (y <= 1) if gap_top else (y >= w.grid.height - 2)
			var c := Vector2i(x, y)
			if not in_gap and w.can_build(c, SimGrid.Cell.FENCE):
				w.grid.set_cell(c, SimGrid.Cell.FENCE)  # directly, so can_build sees the whole wall
		gap_top = not gap_top
	w.grid.set_cell(w.spawn_cell, SimGrid.Cell.EMPTY)
	w.queue_command({"type": "remove", "cell": Vector2i(-1, -1)})
	w._recompute_flow()


## Tower spots: free cells next to the path, sorted by how much path they cover.
func _tower_spots(w: SimWorld) -> Array:
	var path := w.flow.path_from(w.spawn_cell)
	var on_path := {}
	for c in path:
		on_path[c] = true
	var scored := []
	var r: float = SimTowerTypes.TYPES.arrow.range / float(SimWorld.UNIT)
	for y in w.grid.height:
		for x in w.grid.width:
			var c := Vector2i(x, y)
			if on_path.has(c) or w.grid.get_cell(c) != SimGrid.Cell.EMPTY or w.grid.get_resource(c) != SimGrid.Ore.NONE:
				continue
			var cover := 0
			for p in path:
				if Vector2(p - c).length() <= r:
					cover += 1
			if cover > 0:
				scored.append([cover, c])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for s in scored:
		out.append(s[1])
	return out
