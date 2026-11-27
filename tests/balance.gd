extends SceneTree
## Balance bot: plays all ten waves in the simulation without graphics and prints how it goes.
## Run: godot --headless --path . --script res://tests/balance.gd
##
## Simplification: the bot builds no belts. Instead each miner counts as delivering
## its raw materials (at the SimMiner rate) to a shared pool, and the pool pays for towers and ammo
## according to the real recipes. Combat, paths, waves, costs and rates are the simulation's own.

const STRATEGIES := [
	# name, maze (fence walls), miners at start, new miners per wave, max miners, metal miners from wave
	{"name": "Strong", "maze": true, "miners0": 4, "miners_per_wave": 3, "max_miners": 28, "metal_from": 3},
	{"name": "Medium", "maze": true, "miners0": 3, "miners_per_wave": 2, "max_miners": 12, "metal_from": 5},
	{"name": "Weak", "maze": false, "miners0": 2, "miners_per_wave": 1, "max_miners": 6, "metal_from": 99},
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
	w.free_towers = true  # the bot pays out of its own pool
	if s.maze:
		_build_maze(w)
	w.step()
	var path_len := w.flow.distance(w.spawn_cell) / 10.0
	var candidates := _tower_spots(w)
	var minerals := 0.0
	var metal := 0.0
	var spent_towers := 0
	var leaked_by_wave := {}
	var last_leaked := 0
	var towers_at_wave := {}
	var belt_queue := {}  # tower id -> ammo queued on the belt in front of the tower
	var starved := {}   # wave -> max number of towers without ammo
	var starved_c := {} # wave -> max number of cannon towers without shells
	var ammo_per_mineral: int = SimRecipes.RECIPES.ammo.out_count
	var shells_per_set: int = SimRecipes.RECIPES.shell.out_count
	var mine_rate := 1.0 / SimMiner.INTERVAL   # raw materials per tick per miner
	while w.result == SimWorld.Result.PLAYING and w.tick < 60 * 60 * SimWorld.TICK_RATE:
		var wave := w.waves_started()
		var miners: int = mini(s.max_miners, s.miners0 + s.miners_per_wave * wave)
		var metal_miners := 0
		if wave >= s.metal_from:
			metal_miners = mini(6 if s.max_miners > 20 else 4, wave - s.metal_from + 1)
			miners = maxi(miners - metal_miners, 1)
		minerals += miners * mine_rate
		metal += metal_miners * mine_rate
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
			if t.type == "cannon":
				var sets := mini(ceili(need / float(shells_per_set)), mini(int(minerals), int(metal)))
				_deliver(t, sets * shells_per_set, belt_queue)
				minerals -= sets
				metal -= sets
			else:
				var mins := mini(ceili(need / float(ammo_per_mineral)), int(minerals))
				_deliver(t, mins * ammo_per_mineral, belt_queue)
				minerals -= mins
		# Buy towers when the pool allows (keep a buffer for ammo).
		var low_ammo := 0
		for t in w.towers:
			if t.ammo < 4:
				low_ammo += 1
		# A sensible player does not buy more towers than the miners can supply with ammo.
		if not candidates.is_empty() and low_ammo == 0:
			var cannons := 0
			for t in w.towers:
				if t.type == "cannon":
					cannons += 1
			# Each metal miner is enough for roughly two cannon towers.
			var want_cannon: bool = metal >= SimTowerTypes.TYPES.cannon.cost.get(SimBuilding.Item.METAL, 0) \
				and cannons < metal_miners * 2 and w.towers.size() % 3 == 2
			var type := "cannon" if want_cannon else "gun"
			var cost: Dictionary = SimTowerTypes.TYPES[type].cost
			var need_min: int = cost.get(SimBuilding.Item.MINERAL, 0) + 6
			var need_met: int = cost.get(SimBuilding.Item.METAL, 0)
			if minerals >= need_min and metal >= need_met:
				var c: Vector2i = candidates.pop_front()
				if w.can_build(c, SimGrid.Cell.TOWER):
					w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": type})
					minerals -= cost.get(SimBuilding.Item.MINERAL, 0)
					metal -= need_met
					spent_towers += 1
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
			var empty_c := 0
			for t in w.towers:
				if t.ammo == 0:
					empty += 1
					if t.type == "cannon":
						empty_c += 1
			starved[wave] = maxi(starved.get(wave, 0), empty)
			starved_c[wave] = maxi(starved_c.get(wave, 0), empty_c)
	var parts := []
	for i in range(1, w.waves.size() + 1):
		parts.append("w%d:%d(%dt,%d/%dempty)" % [i, leaked_by_wave.get(i, 0), towers_at_wave.get(i, 0), starved.get(i, 0), starved_c.get(i, 0)])
	var res := "WIN" if w.result == SimWorld.Result.WON else ("LOSS in wave %d" % w.waves_started())
	print("%-6s path %.0f  %s  lives left %d  killed %d  |  leaks per wave (towers): %s" % [
		s.name, path_len, res, w.lives, w.killed, " ".join(parts)])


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
	var r: float = SimTowerTypes.TYPES.gun.range / float(SimWorld.UNIT)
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
