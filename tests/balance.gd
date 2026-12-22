extends SceneTree
## Balance bot: plays the 30 waves in the simulation without graphics and prints how it goes.
## Run: godot --headless --path . --script res://tests/balance.gd
## Options after "--": --only=Medium (one strategy, so several can run at once), --no-traits
## (the same waves without monster traits), --until=20 (stop after that wave), --lives=1000
## (play on after a loss, to see the leaks of every wave).
##
## Simplification: the bot builds no belts. Instead each miner counts as delivering its raw
## material to a shared pool that becomes ammo by the real recipes and pays for upgrades.
## Towers are free, but limited by the number of mines. Tiers open after the same waves as in
## a quest game, "tier_lag" waves later. The bot uses no items, research, magic ammo for basic
## towers or aim choices, so a real player has more to fight with.
## Combat, paths, waves, traits and unlocks are the simulation's own.

const STRATEGIES := [
	# counters: builds what beats the traits of the wave shown as "Next:" in the wave bar
	{"name": "Strong", "maze": true, "miners0": 4, "miners_per_wave": 3, "max_miners": 30, "mineral_miners": 3, "tier_lag": 0, "counters": true},
	{"name": "Medium", "maze": true, "miners0": 3, "miners_per_wave": 2, "max_miners": 20, "mineral_miners": 2, "tier_lag": 1, "counters": true},
	{"name": "Blind", "maze": true, "miners0": 3, "miners_per_wave": 2, "max_miners": 20, "mineral_miners": 2, "tier_lag": 1, "counters": false},
	{"name": "Weak", "maze": false, "miners0": 2, "miners_per_wave": 1, "max_miners": 10, "mineral_miners": 1, "tier_lag": 2, "counters": true},
]

## Ammo that fits on the belt in front of a tower (roughly a short belt).
const BELT_QUEUE := 5
## Towers built in turn at each tier. No Detect tower: those come from the counters.
const ROSTER := {
	1: ["arrow", "arrow", "splash"], 2: ["arrow", "arrow", "splash"],
	3: ["sniper", "arrow", "splash"], 4: ["sniper", "arrow", "splash"],
	5: ["storm", "sniper", "splash"],
}
## The tower built directly (not an upgrade) for each counter.
const COUNTER_BASE := {"pierce": "splash", "detect": "slow", "burn": "sniper"}
const TOWERS_PER_COUNTER := 5  ## one counter tower for every this many towers

var _no_traits := false
var _until := 30
var _lives := 0


func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--until="):
			_until = int(a.trim_prefix("--until="))
		elif a.begins_with("--lives="):
			_lives = int(a.trim_prefix("--lives="))
		elif a == "--no-traits":
			_no_traits = true
	for s in STRATEGIES:
		if only == "" or s.name == only:
			_run(s)
	quit()


## Turns raw material in the pool into ammo for a tower: up to "need" pieces.
func _make_ammo(item: int, need: int, pool: Dictionary) -> int:
	var B := SimBuilding.Item
	var recipe := {}
	match item:
		B.ARROW: recipe = SimRecipes.RECIPES.arrows
		B.BOULDER: recipe = SimRecipes.RECIPES.boulders
		B.FIRE_ARROW: recipe = SimRecipes.RECIPES.fire_arrows
		B.MINERAL: recipe = {"inputs": {B.MINERAL: 1}, "out_count": 1}
		B.AETHER_ENERGY: recipe = {"inputs": {B.AETHER: 1}, "out_count": 1}
		_: return 0
	var batches := ceili(need / float(recipe.out_count))
	for raw in recipe.inputs:
		batches = mini(batches, int(pool.get(raw, 0.0) / recipe.inputs[raw]))
	for raw in recipe.inputs:
		pool[raw] -= batches * recipe.inputs[raw]
	return mini(batches * recipe.out_count, need)


func _run(s: Dictionary) -> void:
	var B := SimBuilding.Item
	var waves := SimWaves.default_waves().slice(0, _until)
	if _no_traits:
		for wv in waves:
			wv.erase("traits")
	var w := SimWorld.new(40, 60, waves, 1337)  # the real map with terrain
	w.free_towers = true  # upgrades are paid from the bot's own pool
	w.instant_build = true
	if _lives > 0:
		w.lives = _lives
	if s.maze:
		_build_maze(w)
	w.step()
	w.waves_begin_tick = SimWaves.START_COUNTDOWN_TICKS  # as in a quest game: 60 s to get going
	var path := w.flow.path_from(w.spawn_cell)
	var candidates := _tower_spots(w)
	var pool := {B.WOOD: 0.0, B.STONE: 0.0, B.MINERAL: 0.0, B.AETHER: 0.0}
	var upgrades := 0
	var built := 0
	var leaked_by_wave := {}
	var towers_at_wave := {}
	var belt_queue := {}  # tower id -> ammo queued on the belt in front of the tower
	var starved := {}   # wave -> max number of towers without ammo
	var mine_rate := 1.0 / SimMiner.INTERVAL   # raw materials per tick per miner
	while w.result == SimWorld.Result.PLAYING and w.tick < 60 * 60 * SimWorld.TICK_RATE:
		var wave := w.waves_started()
		for t in SimTownHall.TIER_WAVES:
			if w.waves_cleared >= SimTownHall.TIER_WAVES[t] + s.tier_lag:
				w.tier = maxi(w.tier, t)
		var miners: int = mini(s.max_miners, s.miners0 + s.miners_per_wave * wave)
		# Roughly 60 % of the mines on wood, 40 % on stone.
		var stone_miners := miners * 2 / 5
		pool[B.WOOD] += (miners - stone_miners) * mine_rate
		pool[B.STONE] += stone_miners * mine_rate
		if w.tier >= 2:
			pool[B.MINERAL] += s.mineral_miners * mine_rate
		if w.tier >= 4:
			pool[B.AETHER] += s.mineral_miners * mine_rate
		# The belt queue in front of each tower refills the magazine as the tower fires, and
		# the pool refills the belt.
		var low_ammo := 0
		for t in w.towers:
			var q: int = belt_queue.get(t.id, 0)
			var take := mini(q, SimTower.AMMO_MAX - t.ammo)
			t.ammo += take
			q -= take
			if q < BELT_QUEUE:
				q += _make_ammo(t.ammo_item, BELT_QUEUE - q, pool)
			belt_queue[t.id] = q
			if q == 0 and not t.has_ammo():
				low_ammo += 1
		# One mine keeps roughly 1.5 towers firing; a player also has belts to lay for each tower.
		var max_towers := miners * 3 / 2
		if w.tick % (5 * SimWorld.TICK_RATE) == 0:
			if low_ammo == 0 and w.towers.size() < max_towers and not candidates.is_empty():
				var type := _missing_counter(w) if s.counters else ""
				var at := 0
				if type == "":
					var turn: Array = ROSTER[w.tier]
					type = turn[built % turn.size()]
				elif type == "slow":
					at = _detect_spot(w, candidates, path)
				var c: Vector2i = candidates.pop_at(at)
				if w.can_build(c, SimGrid.Cell.TOWER):
					built += 1
					w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": type})
			# Upgrades, alternating between the two paths.
			for t in w.towers:
				var ups: Array = SimTowerTypes.TYPES[t.type].upgrades
				if ups.is_empty():
					continue
				var to: String = ups[upgrades % 2]
				var info: Dictionary = SimTowerTypes.TYPES[to]
				if info.get("tier", 2) > w.tier:
					continue
				var raw: int = B.MINERAL if info.cost.has(B.MINERAL) else B.AETHER
				var cost: int = info.cost.values()[0]
				if pool[raw] >= cost:
					t.set_type(to)
					pool[raw] -= cost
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
		if w.tick % (5 * SimWorld.TICK_RATE) == 0:
			var empty := 0
			for t in w.towers:
				if not t.has_ammo() and t.cooldown <= 0:
					empty += 1
			starved[wave] = maxi(starved.get(wave, 0), empty)
	var parts := []
	for i in leaked_by_wave:
		parts.append("w%d:%d" % [i, leaked_by_wave[i]])
	var grow := []
	for i in [1, 5, 8, 10, 15, 20, 25, 30]:
		if towers_at_wave.has(i):
			grow.append("w%d:%d(%d)" % [i, towers_at_wave[i], starved.get(i, 0)])
	var res := "WIN" if w.result == SimWorld.Result.WON else ("LOSS in wave %d" % w.waves_started())
	print("%-6s%s path %d  %s  lives %d  killed %d  upgrades %d\n  leaks: %s\n  towers (without ammo): %s" % [
		s.name, " no traits" if _no_traits else "", path.size(), res, w.lives, w.killed, upgrades,
		" ".join(parts) if not parts.is_empty() else "none", " ".join(grow)])


## The tower to build for the traits of the wave under way or the next one, "" = none missing.
func _missing_counter(w: SimWorld) -> String:
	var n := w.waves_started()
	for i in [n - 1, n]:
		if i < 0 or i >= w.waves.size():
			continue
		for tr in w.waves[i].get("traits", []):
			var ctr := SimTraits.counter(tr)
			var base: String = COUNTER_BASE.get(ctr, "")
			if base == "" or SimTowerTypes.TYPES[base].get("tier", 1) > w.tier:
				continue
			var have := 0
			for t in w.towers:
				if SimTraits.tower_has(t.type, ctr):
					have += 1
			if have < 1 + w.towers.size() / TOWERS_PER_COUNTER:
				return base
	return ""


## Where a Slow Tower reveals the most: road close to it that many armed towers also reach.
func _detect_spot(w: SimWorld, candidates: Array, path: Array) -> int:
	var fire := {}
	for p in path:
		for t in w.towers:
			if t.damage > 0 and not t.pulse and Vector2(p - t.cell).length() * SimWorld.UNIT <= t.range_units:
				fire[p] = fire.get(p, 0) + 1
		for t in w.towers:  # already revealed: worth less
			if SimTraits.tower_has(t.type, "detect") and Vector2(p - t.cell).length() * SimWorld.UNIT <= t.range_units:
				fire[p] = fire.get(p, 0) / 4
	var r: float = SimTowerTypes.TYPES.slow.range / float(SimWorld.UNIT)
	var best := 0
	var best_score := -1
	for i in candidates.size():
		var score := 0
		for p in path:
			if Vector2(p - candidates[i]).length() <= r:
				score += fire.get(p, 0)
		if score > best_score:
			best_score = score
			best = i
	return best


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
