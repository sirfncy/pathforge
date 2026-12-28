extends SceneTree
## How far do the monsters get? Sends each wave through the base a player would have by then and
## prints how much of the road the best monster walks (100 = the whole way), or L and the number
## that got through. No graphics; the waves, the towers and the road are the simulation's own.
##
##   sh tests/balance.sh                    three players through 60 waves (in under a minute)
##   godot --headless --path . --script res://tests/balance.gd -- [options]
##     --player=casual|typical|good         whose base (it grows with the waves), or
##     --army=ranger:6,sniper:2 --spines=3  these towers in a maze with so many spines; --magic;
##                                          --portal=60 with a Portal, and so much energy a minute
##     --waves=9-20
##     --difficulty=1                       on Hard (2: on Brutal)
##     --tougher=1.2                        times the monsters' health, whatever the difficulty
##     --solve=95                           instead: times the health with which they get that far
##     --top-tier=3                         as if the Town Hall stopped there
##     --aim=healers                        what every tower aims at
##     --second-gate=0                      who does nothing about the second gate (1: who leads it in)
##
## What it leaves out: belts, factories and the building of them. Instead a tower only fires part
## of the time ("works"), and not more than a map's one node of aether can feed.

const HEIGHT := 14  ## of the maze, in tiles
const SECOND_GATE := Vector2i(10, 0)

## Each kind of player builds [so many towers, + so many a wave] from what the Town Hall offers by
## then, makes the maze one spine longer at the waves listed, and has a Portal from one wave on. From
## the wave "gate" on it has walled in the way from the second gate, so that this too goes through the maze.
## "research" is how many nodes of the War Academy's net are learned a wave, all lines alike from the middle
## out; what never ends is a matter of steel and iron bars, and "forge" is how many minutes of a Smelter's
## work go into them a wave.
const PLAYERS := {
	"casual": {"towers": [8, 0.8], "maze": [2, 9, 17, 28], "works": 0.55, "magic": 0.6, "research": 0.6, "forge": 0.5, "items": 6.0, "portal": 30, "gate": 26},
	"typical": {"towers": [7, 1.0], "maze": [2, 7, 13, 19, 26, 35], "works": 0.65, "magic": 1.0, "research": 1.0, "forge": 2.0, "items": 3.5, "portal": 24, "gate": 21},
	"good": {"towers": [8, 1.5], "maze": [1, 5, 10, 15, 21, 30], "works": 0.8, "magic": 1.4, "research": 1.5, "forge": 6.0, "items": 2.2, "portal": 20, "gate": 21},
}
const BUILT_IN_TURN := {  ## at each tier
	1: ["arrow", "arrow", "splash"],
	2: ["ranger", "slow", "volley", "rockfall", "ranger", "trebuchet"],
	3: ["sniper", "frost", "ranger", "tremor", "rockfall", "sniper"],
	4: ["bombard", "water", "deadeye", "frost", "ranger", "bombard"],
	5: ["storm", "tempest", "frost", "thunder", "bombard", "storm"],
	6: ["storm", "tempest", "frost", "thunder", "bombard", "storm"],
}
const UPGRADES := {"arrow": ["ranger", "volley"], "splash": ["rockfall", "trebuchet"], "slow": ["frost", "tremor"], "sniper": ["deadeye", "bombard"], "water": ["tide", "steam"]}
const ITEMS := ["power", "haste", "multishot", "crit", "bounce", "wisdom", "storm", "range"]
## There are always more minerals to dig, but only one node of aether, 480 a minute, and the forge
## wants some of it too: so much energy it gives, at two thirds of an aether each.
const ENERGY := 690.0
const PORTAL_ENERGY := 40.0  ## a minute of that goes to the Portal: a charge for every wave

var _world: SimWorld
var _road: Array[Vector2i] = []
var _portal_energy := 0.0  ## a minute


func _init() -> void:
	var span := _option("waves", "1-30").split("-")
	var player := _option("player", "")
	if player == "":
		var army := {}
		for one in _option("army", "arrow:6,splash:3").split(","):
			army[one.get_slice(":", 0)] = int(one.get_slice(":", 1))
		_base(army, int(_option("spines", "3")), {}, float(_option("portal", "0")), _option("second-gate", "0") == "1")
		for t in _world.towers:
			t.special_ammo = int("--magic" in OS.get_cmdline_user_args() and SimRecipes.SPECIAL_OF.has(t.ammo_item))
	var out: Array[String] = []
	for wave in range(int(span[0]), int(span[-1]) + 1):
		if player != "":
			_play(PLAYERS[player], wave)
		if _option("solve", "") != "":
			out.append("%.2f" % _solve(wave, float(_option("solve", ""))))
			continue
		var end := _send(wave, float(_option("tougher", "1")))
		out.append("L%d" % end.lost if end.lost > 0 else str(roundi(end.top)))
		if _option("clock", "0") == "1":  # and how many seconds it took
			out[-1] += ":%d" % end.seconds
	print(" ".join(out))
	quit()


func _option(name: String, otherwise: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name):
			return arg.get_slice("=", 1)
	return otherwise


## Lanes one tile wide round spines of tower | belt | tower, closed in against the left edge of the
## map, where the monsters come in: the maze that players build. Returns the places for towers.
func _maze(spines: int) -> Array[Vector2i]:
	var g := _world.grid
	var top := g.height / 2 - HEIGHT / 2
	var bottom := top + HEIGHT + 1
	var right := spines * 4 + 1
	for x in right + 1:
		g.set_cell(Vector2i(x, top), SimGrid.Cell.FENCE)
		g.set_cell(Vector2i(x, bottom), SimGrid.Cell.FENCE)
	var slots: Array[Vector2i] = []
	for i in spines:
		for y in range(top + 1, bottom):
			if y == (bottom - 1 if i % 2 == 0 else top + 1):
				continue  # the monsters go round the end of it
			for k in 3:
				g.set_cell(Vector2i(i * 4 + 1 + k, y), SimGrid.Cell.FENCE)
			slots.append_array([Vector2i(i * 4 + 1, y), Vector2i(i * 4 + 3, y)])
	for y in range(top + 1, bottom):  # the far side, with the way out at the end of the last lane
		if y != (top + 1 if spines % 2 == 1 else bottom - 1):
			g.set_cell(Vector2i(right, y), SimGrid.Cell.FENCE)
	return slots


func _base(army: Dictionary, spines: int, research: Dictionary, portal_energy := 0.0, leads_in := false) -> void:
	_world = SimWorld.new(38, 56, SimWaves.default_waves())
	_world.gates.append(SECOND_GATE)
	_world.grid._resources.fill(SimGrid.Ore.NONE)
	_world.auto_waves = false
	_world.infinite_ammo = true
	_world.lives = 100000
	_world.tier = SimTownHall.MAX_TIER
	var slots: Array[Vector2i] = []
	if spines > 0:
		slots = _maze(spines)
		if leads_in:  # a wall from the maze to the edge of the map, and a way in at the maze's corner
			for y in _world.grid.height / 2 - HEIGHT / 2:
				_world.grid.set_cell(Vector2i(spines * 4 + 1, y), SimGrid.Cell.FENCE)
			_world.grid.set_cell(Vector2i(0, _world.grid.height / 2 - HEIGHT / 2), SimGrid.Cell.EMPTY)
	else:
		for y in [27, 29, 26, 30]:  # along both sides of the open road
			for x in range(2, 36):
				slots.append(Vector2i(x, y))
	_world._recompute_flow()
	_road = _world.flow.path_from(_world.spawn_cell)
	_world.research = research.duplicate()
	_world.boons = SimAcademy.boons(research)
	# The kinds take turns, and each tower stands where it reaches the most of the road.
	var left := army.duplicate()
	while not left.is_empty():
		for type: String in left.keys():
			var info: Dictionary = SimTowerTypes.TYPES[type]
			var best := Vector2i.ZERO
			var most := -1
			for c in slots:
				var n := 0
				for p in _road:
					var d := Vector2(p - c).length() * SimWorld.UNIT
					n += int(d <= info.range + _world.boons.get("range", 0) and d >= info.get("min_range", 0))
				if n > most:
					most = n
					best = c
			slots.erase(best)
			var t := SimTower.new(_world._new_id(), best, 0, type)
			t.boons = _world.boons
			t.recompute()
			t.aim = _option("aim", "first")
			_world.towers.append(t)
			_world.buildings[best] = t
			_world.grid.set_cell(best, SimGrid.Cell.TOWER)
			left[type] -= 1
			if left[type] == 0:
				left.erase(type)
	_portal_energy = portal_energy
	if portal_energy > 0.0:  # where the road leaves the maze
		var way_out: Vector2i = _road.filter(func(c: Vector2i) -> bool: return c.x <= spines * 4 + 1)[-1]
		_world.buildings[way_out] = SimPortal.new(_world._new_id(), way_out)
		_world.grid.set_cell(way_out, SimGrid.Cell.PORTAL)
	_world._recompute_flow()


func _tier_at(wave: int) -> int:
	var tier := 1
	for t: int in SimTownHall.TIER_WAVES:
		if wave > SimTownHall.TIER_WAVES[t]:
			tier = maxi(tier, t)
	return mini(tier, int(_option("top-tier", "9")))


## The base that a player has when this wave comes.
func _play(p: Dictionary, wave: int) -> void:
	var tier := _tier_at(wave)
	var built: Array[String] = []
	for i in int(p.towers[0] + p.towers[1] * wave):
		var kinds: Array = BUILT_IN_TURN[_tier_at(maxi(1, int((i - p.towers[0]) / p.towers[1]) + 1))]
		built.append(kinds[i % kinds.size()])
	# Old towers are upgraded two a wave, the oldest first, each kind as soon as its upgrade is there.
	var upgraded := {}
	for i in built.size():
		var ups: Array = UPGRADES.get(built[i], [])
		if ups.is_empty():
			continue
		var turn: int = upgraded.get(ups[0], 0)
		upgraded[ups[0]] = turn + 1
		var needs: int = SimTowerTypes.TYPES[ups[turn % 2]].get("tier", 2)
		if tier >= needs and turn < (wave - SimTownHall.TIER_WAVES[needs]) * 2.0 * p.magic:
			built[i] = ups[turn % 2]
	var army := {}
	for type in built:
		army[type] = army.get(type, 0) + 1
	var spines: int = p.maze.filter(func(w: int) -> bool: return wave >= w).size()
	var portal := PORTAL_ENERGY if tier >= 6 and wave >= p.portal else 0.0
	_base(army, spines, _researched(p, wave) if tier >= 3 else {}, portal,
		wave >= p.gate and _option("second-gate", "1") == "1")
	# Kills, magic ammo and items: the strongest towers first.
	var killed := 0
	for i in wave - 1:
		var w := SimWaves.endless_wave(i)
		killed += w.count * (1 + SimTraits.SPLIT_INTO) if "split" in w.get("traits", []) else w.count
	var magic := clampf((wave - 5) / 12.0 * p.magic, 0.0, 1.0) if tier >= 2 else 0.0
	var items := int((wave - 3) / p.items) if wave > 4 else 0
	var by_power := _world.towers.duplicate()
	by_power.sort_custom(func(a: SimTower, b: SimTower) -> bool: return a.dps() * a.most_struck() > b.dps() * b.most_struck())
	var wanted := 0.0  # aether energy, a minute
	for k in by_power.size():
		var t: SimTower = by_power[k]
		t.kills = killed / by_power.size()
		t.recompute()
		t.special_ammo = int(k < magic * by_power.size() and SimRecipes.SPECIAL_OF.has(t.ammo_item))
		for j in ITEMS.size():
			var item: String = ITEMS[(k + 1 + j) % ITEMS.size()]
			if items > 0 and SimItems.works_on(item, t.type):
				t.item = item
				items -= 1
				t.recompute()
				break
		if t.ammo_item == SimBuilding.Item.AETHER_ENERGY:
			wanted += t.ammo_per_minute()
	for t in _world.towers:  # they wait for ammo now and then
		if t.wash > 0:
			continue  # water never stops
		var works: float = p.works if t.ammo_item != SimBuilding.Item.AETHER_ENERGY else minf(p.works, (ENERGY - portal) / wanted)
		t.cooldown_ticks = int(t.cooldown_ticks / works)


func _researched(p: Dictionary, wave: int) -> Dictionary:
	var out := {}
	var began: int = SimTownHall.TIER_WAVES[3] + 1
	var learned := int((wave - began) * p.research)
	var order: Array = SimAcademy.NODES.keys().filter(func(n: String) -> bool: return not n in SimAcademy.ENDLESS)
	order.sort_custom(func(a: String, b: String) -> bool:
		var x: Array = SimAcademy.NODES[a].at
		var y: Array = SimAcademy.NODES[b].at
		return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	for node: String in order.slice(0, learned):
		out[node] = 1
	if out.has("smith5") and _option("endless-research", "1") == "1":
		var minutes: float = p.forge * (wave - began - order.size() * 0.8 / p.research)
		while true:
			var node := "edge" if out.get("edge", 0) <= out.get("pace", 0) else "pace"
			for recipe: Dictionary in [SimRecipes.RECIPES.steel, SimRecipes.RECIPES.iron_bars]:
				minutes -= SimAcademy.cost(node, out.get(node, 0)).get(recipe.out, 0) * recipe.ticks / 1800.0 / recipe.out_count
			if minutes < 0.0:
				break
			out[node] = out.get(node, 0) + 1
	return out


## Sends the wave. "lost" = the lives it costs; those too that are still alive after a quarter of an
## hour, or when the best of them has come further than the goal: then it is over at once.
func _send(wave: int, tougher := 1.0, goal := 101.0) -> Dictionary:
	var w := SimWaves.endless_wave(wave - 1).duplicate()
	w.hp = int(SimWaves.health(w.hp, wave - 1, int(_option("difficulty", "0"))) * tougher)
	_world.monsters.clear()
	_world.projectiles.clear()
	_world.spells.clear()
	_world.waves.assign(range(wave - 1).map(func(i: int) -> Dictionary: return SimWaves.endless_wave(i)))
	_world.waves.append(w)
	_world.wave_starts.assign(range(wave - 1).map(func(_i: int) -> int: return -1000000))
	_world.waves_cleared = wave - 1
	_world.cards_given = wave
	_world.spawned = 0
	_world.lives = 1000000
	_world.leaked = 0
	_world.killed = 0
	_world.result = SimWorld.Result.PLAYING
	for t in _world.towers:
		t.cooldown = 0
		t.silent = 0
	var portal := _world.portal()
	if portal != null:
		portal.energy = SimPortal.ENERGY_MAX
		portal.open = true
		portal.used_in = 0
	_world.waves_begin_tick = _world.tick
	_world._start_next_wave()
	var whole := _world.flow.distance(_world.spawn_cell)  # those from the second gate too are measured by the first road
	var top := 0.0
	var started := _world.tick
	while _world.waves_cleared < wave and top <= goal and _world.tick - started < 15 * 60 * SimWorld.TICK_RATE:
		for m in _world.monsters:
			top = maxf(top, 100.0 * (whole - _world.flow.distance(m.target)) / whole)
		_world.step()
		if portal != null and (_world.tick - started) % int(60 * SimWorld.TICK_RATE / _portal_energy) == 0:
			portal.accept(SimBuilding.Item.AETHER_ENERGY, portal.cell)
	var price: int = w.get("lives", 1)
	var lost: int = 1000000 - _world.lives + (w.count - _world.spawned) * price
	for m in _world.monsters:
		lost += price if m.boss else 1
	return {"lost": lost, "top": top, "seconds": (_world.tick - started) / SimWorld.TICK_RATE}


## Times the wave's health with which its best monster gets so many % of the way.
func _solve(wave: int, goal: float) -> float:
	var low := 0.1
	var high := 25.0
	for i in 8:
		var middle := sqrt(low * high)
		if _send(wave, middle, goal).lost > 0:
			high = middle
		else:
			low = middle
	return sqrt(low * high)
