class_name SimWorld
extends RefCounted
## The entire game simulation. Advanced one tick at a time with step().
## Player actions come in as commands (Dictionary) via queue_command()
## and are applied at the start of the next tick. This makes the simulation deterministic
## and ready for lockstep multiplayer later.

const TICK_RATE := 30  # ticks per second
const TICK_SECONDS := 1.0 / TICK_RATE
const UNIT := 1000  # position units per cell (fixed point, no floats in the simulation)

const START_LIVES := 10
const START_MINERALS := 2  ## minerals the player starts with (kept outside the storehouses)

enum Result { PLAYING, WON, LOST }

var tick: int = 0
var grid: SimGrid
var flow := SimFlowField.new()
var spawn_cell: Vector2i
var exit_cell: Vector2i
var monsters: Array[SimMonster] = []
var towers: Array[SimTower] = []
## All buildings with their own state (belts, miners, factories, towers), per cell.
## Dictionary keeps insertion order, so the update order is deterministic.
var buildings := {}
## Sandbox/tests: towers fire without ammo.
var infinite_ammo := false
## Buildings take a few seconds to build. Tests and dev scenes can switch that off.
var instant_build := false
const BUILD_SECONDS := {SimGrid.Cell.BELT: 0.5, SimGrid.Cell.SPLITTER: 1.0, SimGrid.Cell.BRIDGE: 1.0, SimGrid.Cell.TOWN_HALL: 6.0}
const DEFAULT_BUILD_SECONDS := 3.0
## Sandbox/tests: towers cost nothing.
var free_towers := false
## Town Hall tier (see SimTownHall). Starts at 1; tier 2 unlocks mineral mines and tower upgrades.
var tier: int = 1
## Global tower upgrades bought at the Academy: stat -> level (see SimAcademy).
var research := {"damage": 0, "speed": 0, "range": 0}
## Extra tiles of buildings that cover several (Town Hall, Armory) -> the building.
var _footprint := {}
var projectiles: Array[SimProjectile] = []
var waves: Array[Dictionary]
var prep_ticks: int = SimWaves.PREP_TICKS
var wave_gap_ticks: int = SimWaves.WAVE_GAP_TICKS
## How many ticks the player has moved the wave schedule forward with "Next wave now".
var wave_advance: int = 0
## Tick when the first wave starts, or -1 while still in the calm build phase.
## Set when 3 minutes are up, or earlier when the player has built enough (see _check_start).
var waves_begin_tick: int = -1
var fences_built: int = 0
var belts_built: int = 0
var lives: int = START_LIVES
## Starting funds that are not in any storehouse; spent before the storehouses.
var reserve := {SimBuilding.Item.MINERAL: START_MINERALS}
## Raised belts (bridges), cell -> SimBelt with elevated = true. Each stands over a ground belt,
## so two lines of items can cross. Ticked after the buildings, in build order.
var bridges := {}
var result: Result = Result.PLAYING
var spawned: int = 0
var leaked: int = 0
var killed: int = 0
## Events from the latest step() (for effects in the view). Cleared at the start of each tick.
## Each event: {"type": "kill"/"hit"/"splash"/"leak", "pos": Vector2i, ...}; kill/leak have "id".
var events: Array[Dictionary] = []
## Increases every time the path changes, so the view knows when to redraw.
var path_version: int = 0

var _next_id: int = 1
var _pending: Array[Dictionary] = []


func _init(grid_width: int = 40, grid_height: int = 30, p_waves: Array[Dictionary] = SimWaves.default_waves(),
		terrain_seed: int = 0) -> void:
	waves = p_waves
	grid = SimGrid.new(grid_width, grid_height)
	spawn_cell = Vector2i(0, grid_height / 2)
	exit_cell = Vector2i(grid_width - 1, grid_height / 2)
	_place_default_nodes()
	if terrain_seed != 0:
		SimTerrain.generate(self, terrain_seed)
	_recompute_flow()


## Nodes: 2x2 patches spread over the map – wood and stone for ammo, and a single mineral
## node at the edge of the map (minerals pay for tower upgrades).
func _place_default_nodes() -> void:
	for frac in [Vector2(0.15, 0.2), Vector2(0.3, 0.6), Vector2(0.45, 0.85), Vector2(0.75, 0.25), Vector2(0.9, 0.8)]:
		_place_node(frac, SimGrid.Ore.WOOD)
	for frac in [Vector2(0.15, 0.75), Vector2(0.45, 0.1), Vector2(0.6, 0.4), Vector2(0.75, 0.7)]:
		_place_node(frac, SimGrid.Ore.STONE)
	_place_node(Vector2(0.55, 0.1), SimGrid.Ore.MINERAL)


func _place_node(frac: Vector2, ore: int) -> void:
	var o := Vector2i(int(frac.x * grid.width), int(frac.y * grid.height))
	for dy in 2:
		for dx in 2:
			var c := o + Vector2i(dx, dy)
			if grid.in_bounds(c) and c != spawn_cell and c != exit_cell:
				grid.set_resource(c, ore)


## Which item a mine on this node produces.
static func ore_item(ore: int) -> int:
	match ore:
		SimGrid.Ore.WOOD: return SimBuilding.Item.WOOD
		SimGrid.Ore.STONE: return SimBuilding.Item.STONE
	return SimBuilding.Item.MINERAL


## The player's funds of a raw material: everything in the storehouses.
func stock(item: int) -> int:
	var n: int = reserve.get(item, 0)
	for b in buildings.values():
		if b is SimStorehouse:
			n += b.stock(item)
	return n


func minerals() -> int:
	return stock(SimBuilding.Item.MINERAL)


## Cost as {item: count}. Building is free (towers included); upgrades cost minerals.
## Build cost: walls and towers cost stone (and wood); everything else is free.
func cost_of(kind: int, tower_type: String = "arrow") -> Dictionary:
	if free_towers:
		return {}
	match kind:
		SimGrid.Cell.FENCE: return {SimBuilding.Item.STONE: 1}
		SimGrid.Cell.ACADEMY: return {SimBuilding.Item.STONE: 10, SimBuilding.Item.WOOD: 10}
		SimGrid.Cell.FACTORY: return {SimBuilding.Item.WOOD: 3}
		SimGrid.Cell.WORKSHOP: return {SimBuilding.Item.WOOD: 10, SimBuilding.Item.STONE: 10}
		SimGrid.Cell.MINER, SimGrid.Cell.HARVESTER: return {SimBuilding.Item.MINERAL: 1}
		SimGrid.Cell.BRIDGE: return {SimBuilding.Item.WOOD: 1, SimBuilding.Item.STONE: 1}
		SimGrid.Cell.TOWN_HALL: return {SimBuilding.Item.STONE: 20, SimBuilding.Item.WOOD: 20}
		SimGrid.Cell.TOWER:
			return {SimBuilding.Item.STONE: 3} if SimTowerTypes.TYPES.get(tower_type, {}).get("base", "") == "splash" \
				else {SimBuilding.Item.WOOD: 3}
	return {}


## Cost of upgrading to a tower type, as {item: count}.
func upgrade_cost(to_type: String) -> Dictionary:
	if free_towers:
		return {}
	return SimTowerTypes.TYPES.get(to_type, {}).get("cost", {})


## Large buildings: every tile must be free and off nodes, and the path must stay open.
func _can_build_area(cells: Array[Vector2i]) -> bool:
	for f in cells:
		if not grid.in_bounds(f) or grid.get_cell(f) != SimGrid.Cell.EMPTY \
				or grid.get_resource(f) != SimGrid.Ore.NONE or f == spawn_cell or f == exit_cell:
			return false
		for m in monsters:
			if f in m.blocked_cells():
				return false
	for f in cells:
		grid.set_cell(f, SimGrid.Cell.FENCE)
	var test := SimFlowField.new()
	test.compute(grid, exit_cell)
	for f in cells:
		grid.set_cell(f, SimGrid.Cell.EMPTY)
	if not test.reachable(spawn_cell):
		return false
	for m in monsters:
		if not test.reachable(m.target):
			return false
	return true


## The Town Hall covering a tile, or null.
func town_hall_at(c: Vector2i) -> SimTownHall:
	return building_at(c) as SimTownHall


## The building on a tile, including the extra tiles of large buildings.
func building_at(c: Vector2i) -> SimBuilding:
	var b: SimBuilding = buildings.get(c)
	return b if b != null else _footprint.get(c)


func _register_footprint(b: SimBuilding) -> void:
	for f in b.footprint():
		if f != b.cell:
			_footprint[f] = b


## Recreates the extra-tile map (after loading a save).
func rebuild_footprints() -> void:
	_footprint.clear()
	for b in buildings.values():
		_register_footprint(b)


func has_academy() -> bool:
	return academy() != null


func academy() -> SimAcademy:
	for b in buildings.values():
		if b is SimAcademy:
			return b
	return null


func has_town_hall() -> bool:
	return town_hall() != null


func town_hall() -> SimTownHall:
	for b in buildings.values():
		if b is SimTownHall:
			return b
	return null


## Cost of the next Town Hall tier, or {} at the top tier.
func next_tier_cost() -> Dictionary:
	return SimTownHall.TIER_COSTS.get(tier + 1, {})


func can_pay(cost: Dictionary) -> bool:
	for item in cost:
		if stock(item) < cost[item]:
			return false
	return true


func can_afford(kind: int, tower_type: String = "arrow") -> bool:
	return can_pay(cost_of(kind, tower_type))


## Deduct raw materials from the storehouses in build order.
func _pay(cost: Dictionary) -> void:
	for item in cost:
		var amount: int = cost[item]
		var from_reserve := mini(reserve.get(item, 0), amount)
		if from_reserve > 0:
			reserve[item] -= from_reserve
			amount -= from_reserve
		for b in buildings.values():
			if amount <= 0:
				break
			if b is SimStorehouse:
				var take := mini(b.stock(item), amount)
				b.stored[item] -= take
				amount -= take


## Demolishing gives back everything the building cost: its build cost and any upgrades.
## The materials go into the storehouses (as far as they have room).
func _refund_building(c: Vector2i) -> void:
	if not grid.in_bounds(c) or grid.is_terrain(c):
		return
	var b := building_at(c)
	var refund := {}
	if b is SimTower:
		var base: String = SimTowerTypes.TYPES[b.type].get("base", b.type)
		_add_cost(refund, cost_of(SimGrid.Cell.TOWER, base))
		if b.type != base:
			_add_cost(refund, upgrade_cost(b.type))
	elif b is SimMiner:
		_add_cost(refund, cost_of(SimGrid.Cell.HARVESTER if b is SimHarvester else SimGrid.Cell.MINER))
		if b.level >= 2:
			_add_cost(refund, b.upgrade_cost())
	elif b is SimWorkshop:
		_add_cost(refund, cost_of(SimGrid.Cell.WORKSHOP))
	elif b is SimFactory and not (b is SimArmory) and not (b is SimStorehouse):
		_add_cost(refund, cost_of(SimGrid.Cell.FACTORY))
	elif b is SimAcademy or b is SimTownHall:
		_add_cost(refund, cost_of(SimGrid.Cell.ACADEMY if b is SimAcademy else SimGrid.Cell.TOWN_HALL))
		_add_cost(refund, b.stored)  # what was delivered but not spent
	elif b == null and grid.get_cell(c) == SimGrid.Cell.FENCE:
		_add_cost(refund, cost_of(SimGrid.Cell.FENCE))
	_deposit(refund)


static func _add_cost(into: Dictionary, cost: Dictionary) -> void:
	for item in cost:
		into[item] = into.get(item, 0) + cost[item]


## Puts materials into the storehouses, filling them in build order.
func _deposit(items: Dictionary) -> void:
	for item in items:
		var left: int = items[item]
		for b in buildings.values():
			if left <= 0:
				break
			if b is SimStorehouse and item in SimStorehouse.ACCEPTS:
				var put := mini(SimStorehouse.CAPACITY - b.stock(item), left)
				b.stored[item] = b.stock(item) + put
				left -= put
		if left > 0 and item == SimBuilding.Item.MINERAL:
			reserve[item] = reserve.get(item, 0) + left  # a refunded mineral is never lost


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
		_update_quests()
		_check_start()
		_spawn_waves()
		_tick_buildings()
		_move_monsters()
		_move_projectiles()
		_fire_towers()
		_remove_dead()
		_check_result()
	tick += 1


func wave_start_tick(i: int) -> int:
	if waves_begin_tick < 0 and quests:
		return 1 << 40  # not called yet: waiting for the first quest
	var base := waves_begin_tick if waves_begin_tick >= 0 else prep_ticks
	return base + i * wave_gap_ticks - wave_advance


## Ticks left of the "5, 4, 3, 2, 1" countdown before the first wave, or -1 when not counting.
func countdown_ticks() -> int:
	if waves_begin_tick >= 0 and tick < waves_begin_tick:
		return waves_begin_tick - tick
	return -1


## Starts the countdown to the first wave once the build phase is over:
## after prep_ticks at the latest, or when enough fences/belts are built or a tower has ammo.
## A real game is led by quests (off in bare worlds: tests, the balance bot):
##   0: have TOWERS_FOR_QUEST finished towers – done, the monsters come a minute later;
##   1: build the Town Hall;
##   2: deliver its tier 2 cost and upgrade it – it only takes deliveries once the monsters are here;
##   3: build a miner on the mineral node;
##   4: all done.
var quests := false
var quest := 0
const QUEST_COUNT := 4
const MAX_WALLS := 40  ## walls standing at the same time, until the monsters have been called
const TOWERS_FOR_QUEST := 3  ## finished towers that complete the first quest


func has_mineral_miner() -> bool:
	for b in buildings.values():
		if b is SimMiner and not (b is SimHarvester) and b.item == SimBuilding.Item.MINERAL and b.construction <= 0:
			return true
	return false


## Walls are capped only in the build phase before the first quest calls the monsters.
func wall_cap_reached() -> bool:
	return quests and waves_begin_tick < 0 and wall_count() >= MAX_WALLS


func finished_towers() -> int:
	var n := 0
	for t in towers:
		if t.construction <= 0:
			n += 1
	return n


func _update_quests() -> void:
	if not quests:
		return
	if quest == 0 and finished_towers() >= TOWERS_FOR_QUEST:
		quest = 1
		waves_begin_tick = tick + SimWaves.START_COUNTDOWN_TICKS
		events.append({"type": "quest_done", "quest": 0})
		events.append({"type": "countdown", "begin": waves_begin_tick, "reason": "quest"})
	elif quest == 1 and town_hall() != null and town_hall().construction <= 0:
		quest = 2
		events.append({"type": "quest_done", "quest": 1})
	elif quest == 2 and tier >= 2:
		quest = 3
		events.append({"type": "quest_done", "quest": 2})
	elif quest == 3 and has_mineral_miner():
		quest = 4
		events.append({"type": "quest_done", "quest": 3})
	# The Town Hall takes deliveries for its next tier only once the monsters have come.
	var hall := town_hall()
	if hall != null:
		var open := waves_begin_tick >= 0 and tick >= waves_begin_tick
		hall.wants = next_tier_cost() if open else {}


## In a quest game the Town Hall comes with the second quest, once the monsters are called.
func town_hall_unlocked() -> bool:
	return not quests or quest >= 1


func wall_count() -> int:
	var n := 0
	for y in grid.height:
		for x in grid.width:
			if grid.get_cell(Vector2i(x, y)) == SimGrid.Cell.FENCE:
				n += 1
	return n


func _check_start() -> void:
	if waves_begin_tick >= 0:
		return
	if quests:
		return  # the first quest calls the first wave (see _update_quests)
	var reason := ""
	if tick + SimWaves.COUNTDOWN_TICKS >= prep_ticks:
		reason = "time"
	elif fences_built >= SimWaves.FENCES_TO_START:
		reason = "fences"
	elif belts_built >= SimWaves.BELTS_TO_START:
		reason = "belts"
	elif not infinite_ammo:
		for t in towers:
			if t.ammo > 0:
				reason = "ammo"
				break
	if reason == "":
		return
	waves_begin_tick = maxi(prep_ticks, tick) if reason == "time" else tick + SimWaves.COUNTDOWN_TICKS
	events.append({"type": "countdown", "begin": waves_begin_tick, "reason": reason})


## Number of waves that have started (0 during the build time before the first wave).
func waves_started() -> int:
	if waves_begin_tick < 0 or tick < waves_begin_tick - wave_advance:
		return 0
	return mini(waves.size(), (tick - waves_begin_tick + wave_advance) / wave_gap_ticks + 1)


## Ticks left until the next wave starts, or -1 if all have started.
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


## Can one build here? All buildings block and may never close the path completely,
## neither from the entrance nor for any monster already on the map.
## Miners must stand on a mineral node; nothing else may be built on nodes.
func can_build(c: Vector2i, kind: int = SimGrid.Cell.FENCE, dir: int = 0) -> bool:
	if kind == SimGrid.Cell.FENCE and wall_cap_reached():
		return false
	if kind == SimGrid.Cell.BRIDGE:  # Town Hall tier 2: a raised belt on top of a ground belt
		var under: SimBuilding = buildings.get(c)
		return tier >= 2 and under is SimBelt and not bridges.has(c)
	if kind == SimGrid.Cell.TOWN_HALL:
		return town_hall_unlocked() and not has_town_hall() and _can_build_area(SimTownHall.footprint_at(c))
	if kind == SimGrid.Cell.ARMORY or kind == SimGrid.Cell.WORKSHOP:
		return tier >= 2 and _can_build_area(SimArmory.footprint_at(c, dir))  # Town Hall tier 2
	if kind == SimGrid.Cell.ACADEMY:  # Town Hall tier 2
		return tier >= 2 and _can_build_area(SimArmory.footprint_at(c, dir))  # also two tiles side by side
	if not grid.in_bounds(c) or grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	var on_node := grid.get_resource(c) != SimGrid.Ore.NONE
	var extractor: bool = kind == SimGrid.Cell.MINER or kind == SimGrid.Cell.HARVESTER
	if extractor != on_node:
		return false
	# Harvesters take wood; mines take stone and minerals.
	if on_node and (kind == SimGrid.Cell.HARVESTER) != (grid.get_resource(c) == SimGrid.Ore.WOOD):
		return false
	if kind == SimGrid.Cell.MINER and grid.get_resource(c) == SimGrid.Ore.MINERAL and tier < 2:
		return false  # mining minerals needs Town Hall tier 2
	if kind == SimGrid.Cell.TOWN_HALL and has_town_hall():
		return false  # only one Town Hall
	if c == spawn_cell or c == exit_cell:
		return false
	if kind == SimGrid.Cell.BELT:
		return true  # monsters walk over belts: they never block the path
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
			_build(cmd.cell, cmd.kind, cmd.get("dir", 0), cmd.get("tower", "arrow"))
		"next_wave_now":
			# The next wave starts this tick; all later waves move by the same amount.
			if waves_begin_tick < 0 or tick < waves_begin_tick:
				waves_begin_tick = tick  # skip the rest of the build phase / countdown
			else:
				var n := waves_started()
				if n < waves.size():
					wave_advance += wave_start_tick(n) - tick
		"upgrade":
			var ut: SimBuilding = buildings.get(cmd.cell)
			if ut is SimTower and cmd.to in SimTowerTypes.TYPES[ut.type].get("upgrades", []) \
					and tier >= SimTowerTypes.TYPES[cmd.to].get("tier", 2):
				var cost := upgrade_cost(cmd.to)
				if can_pay(cost):
					_pay(cost)
					ut.set_type(cmd.to)
		"research":
			var stat: String = cmd.get("stat", "")
			var lvl: int = research.get(stat, -1)
			var ac := academy()
			if ac != null and ac.construction <= 0 and lvl >= 0 and lvl < SimAcademy.MAX_LEVEL:
				var rc := SimAcademy.cost(lvl + 1)
				if ac.can_pay(rc):  # paid from what has been delivered to the academy
					ac.pay(rc)
					research[stat] = lvl + 1
					for t in towers:
						t.recompute()
		"research_target":  # pick the academy's next research; deliveries then go toward it
			var at := academy()
			var ts: String = cmd.get("stat", "")
			var tl: int = research.get(ts, -1)
			if at != null and tl >= 0 and tl < SimAcademy.MAX_LEVEL:
				at.target = ts
				at.target_cost = SimAcademy.cost(tl + 1)
		"upgrade_miner":
			var mu: SimBuilding = buildings.get(cmd.cell)
			if mu is SimMiner and mu.level < 2 and tier >= 2 and can_pay(mu.upgrade_cost()):  # needs Town Hall tier 2
				_pay(mu.upgrade_cost())
				mu.level = 2
		"tier_up":
			var tc := next_tier_cost()
			var hall := town_hall()
			if hall != null and hall.construction <= 0 and tier < SimTownHall.MAX_TIER and not tc.is_empty() and hall.can_pay(tc):
				hall.pay(tc)  # paid from what has been delivered to the hall
				tier += 1
				hall.wants = next_tier_cost()  # nothing more to deliver until there is a next tier
				reserve[SimBuilding.Item.MINERAL] = reserve.get(SimBuilding.Item.MINERAL, 0) + 1  # enough for a mineral miner
				for b in buildings.values():
					if b is SimTownHall:
						events.append({"type": "tier_up", "tier": tier, "pos": cell_center(b.cell)})
		"rotate":
			if cmd.get("bridge", false):  # turn the raised belt, not the belt under it
				var br: SimBelt = bridges.get(cmd.cell)
				if br != null:
					br.dir = posmod(cmd.dir, 4)
				return
			var rb: SimBuilding = buildings.get(cmd.cell)
			var new_dir := posmod(cmd.dir, 4)
			if rb != null and not (rb is SimTower):
				if rb is SimBelt and belt_faces_belt(rb.cell, new_dir):
					return  # two belts may never point into each other
				rb.dir = new_dir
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
			if bridges.has(c):  # the raised belt goes first; the belt below stays
				bridges.erase(c)
				_deposit(cost_of(SimGrid.Cell.BRIDGE))
				return
			_refund_building(c)
			var big := building_at(c) if grid.in_bounds(c) else null
			if big != null and big.footprint().size() > 1:
				for f in big.footprint():
					grid.set_cell(f, SimGrid.Cell.EMPTY)
					_footprint.erase(f)
				buildings.erase(big.cell)
				_recompute_flow()
			elif grid.in_bounds(c) and grid.get_cell(c) != SimGrid.Cell.EMPTY and not grid.is_terrain(c):
				if grid.get_cell(c) == SimGrid.Cell.TOWER:
					towers = towers.filter(func(t: SimTower) -> bool: return t.cell != c)
				buildings.erase(c)
				grid.set_cell(c, SimGrid.Cell.EMPTY)
				_recompute_flow()
		_:
			push_warning("Unknown command: %s" % cmd)


## Would a belt at c pointing in dir face a belt that points straight back at c?
func belt_faces_belt(c: Vector2i, dir: int) -> bool:
	var other: SimBuilding = buildings.get(c + SimBuilding.DIRS[posmod(dir, 4)])
	return other is SimBelt and other.front() == c


func _build(c: Vector2i, kind: int, dir: int = 0, tower_type: String = "arrow") -> void:
	if kind == SimGrid.Cell.BRIDGE:
		if can_build(c, kind, dir) and can_afford(kind):
			_pay(cost_of(kind))
			var br := SimBelt.new(_new_id(), c, posmod(dir, 4))
			br.elevated = true
			bridges[c] = br
			_start_construction(br, kind)
		return
	# A splitter can go straight onto a belt: it takes the belt's place, direction and item.
	if kind == SimGrid.Cell.SPLITTER and buildings.get(c) is SimBelt:
		var old: SimBelt = buildings[c]
		var sp := SimSplitter.new(_new_id(), c, posmod(dir, 4))  # the player may have turned it
		sp.item = old.item
		sp.from_side = (old.dir + 2) % 4
		for d in 4:  # on a curve the item came in from the side that feeds the belt
			var feeder: SimBuilding = buildings.get(c + SimBuilding.DIRS[d])
			if feeder is SimBelt and feeder.front() == c:
				sp.from_side = d
				break
		sp.progress = SimWorld.UNIT / 2
		buildings[c] = sp
		grid.set_cell(c, kind)
		_start_construction(sp, kind)
		return
	if not can_build(c, kind, dir) or not can_afford(kind, tower_type):
		return
	if kind == SimGrid.Cell.TOWER and SimTowerTypes.TYPES.get(tower_type, {}).get("tier", 1) > tier:
		return  # e.g. the Sniper Tower: Town Hall tier 3
	if kind == SimGrid.Cell.BELT and belt_faces_belt(c, dir):
		return
	if kind == SimGrid.Cell.FENCE:
		fences_built += 1
	elif kind == SimGrid.Cell.BELT:
		belts_built += 1
	_pay(cost_of(kind, tower_type))
	grid.set_cell(c, kind)
	var b: SimBuilding = null
	match kind:
		SimGrid.Cell.TOWER:
			var t := SimTower.new(_new_id(), c, dir, tower_type)
			t.research = research
			t.recompute()
			towers.append(t)
			b = t
		SimGrid.Cell.BELT:
			b = SimBelt.new(_new_id(), c, dir)
		SimGrid.Cell.HARVESTER:
			var hv := SimHarvester.new(_new_id(), c, dir)
			hv.item = ore_item(grid.get_resource(c))
			b = hv
		SimGrid.Cell.MINER:
			var m := SimMiner.new(_new_id(), c, dir)
			m.item = ore_item(grid.get_resource(c))
			b = m
		SimGrid.Cell.FACTORY:
			b = SimFactory.new(_new_id(), c, dir)
		SimGrid.Cell.STOREHOUSE:
			b = SimStorehouse.new(_new_id(), c, dir)
		SimGrid.Cell.SPLITTER:
			b = SimSplitter.new(_new_id(), c, dir)
		SimGrid.Cell.TOWN_HALL:
			b = SimTownHall.new(_new_id(), c, 0)  # never rotated: it covers 2×2 tiles
			(b as SimTownHall).wants = next_tier_cost()
		SimGrid.Cell.ARMORY:
			b = SimArmory.new(_new_id(), c, dir)
		SimGrid.Cell.WORKSHOP:
			b = SimWorkshop.new(_new_id(), c, dir)
		SimGrid.Cell.ACADEMY:
			b = SimAcademy.new(_new_id(), c, dir)
	if b != null:
		buildings[c] = b
		for f in b.footprint():
			grid.set_cell(f, kind)
		_register_footprint(b)
		_start_construction(b, kind)
	_recompute_flow()


func _tick_buildings() -> void:
	for b in buildings.values():
		if b.construction > 0:
			b.construction -= 1
			if b.construction == 0:
				events.append({"type": "built", "pos": cell_center(b.cell)})
			continue
		b.tick(self)
	for br in bridges.values():
		if br.construction > 0:
			br.construction -= 1
			continue
		br.tick(self)
	_finish_research()


## The academy's chosen research completes once everything it costs has been delivered.
func _finish_research() -> void:
	var ac := academy()
	if ac == null or ac.target == "" or ac.construction > 0 or not ac.can_pay(ac.target_cost):
		return
	ac.pay(ac.target_cost)
	research[ac.target] = research.get(ac.target, 0) + 1
	for t in towers:
		t.recompute()
	events.append({"type": "research_done", "stat": ac.target, "level": research[ac.target], "pos": cell_center(ac.cell)})
	ac.target = ""
	ac.target_cost = {}


func _start_construction(b: SimBuilding, kind: int) -> void:
	if instant_build:
		return
	b.construction = int(BUILD_SECONDS.get(kind, DEFAULT_BUILD_SECONDS) * TICK_RATE)
	b.construction_total = b.construction


func _new_id() -> int:
	_next_id += 1
	return _next_id - 1


func _recompute_flow() -> void:
	flow.compute(grid, exit_cell)
	path_version += 1


func _spawn_waves() -> void:
	# The schedule is a pure function of tick, so no extra state is needed.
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
				break  # should not happen: the fence rule guarantees a path
			m.target = nxt
		m.update_pos()
		if done:
			leaked += 1
			lives = maxi(lives - waves[m.wave].get("lives", 1) if m.wave < waves.size() else lives - 1, 0)  # a boss costs more
			events.append({"type": "leak", "pos": m.pos, "id": m.id})
		else:
			survivors.append(m)
	monsters = survivors


## How far the monster has left to the exit, in units. Used for targeting.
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
			continue  # the target is gone, the shot disappears
		var delta := p.aim(target.pos) - p.pos
		var dist := isqrt(delta.x * delta.x + delta.y * delta.y)
		if dist <= p.speed:
			p.pos = p.aim(target.pos)
			if p.splash > 0:
				var r2 := p.splash * p.splash
				for m in monsters:
					var d := m.pos - p.pos
					if m.hp > 0 and d.x * d.x + d.y * d.y <= r2:
						_damage(m, p.damage, p.source_id)
				events.append({"type": "splash", "pos": p.pos, "radius": p.splash})
			else:
				_damage(target, p.damage, p.source_id)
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
		if (not t.has_ammo() and not infinite_ammo) or t.ammo_item == SimBuilding.Item.NONE or t.construction > 0:
			continue  # no ammo, or a plain tower that has not been given a role yet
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
			events.append({"type": "shot", "pos": origin, "tower": t.type})
			t.cooldown = t.cooldown_ticks
			# One attack is paid once; a volley (splash towers: 3 boulders) comes with it.
			var special := t.special_ammo > 0
			if not infinite_ammo:
				special = t.use_ammo()
			for v in t.volley:
				var dmg := t.shot_damage()
				if special:
					dmg = dmg * SimRecipes.SPECIAL_DAMAGE_PCT / 100
				var shot := SimProjectile.new(_new_id(), origin, best.id, dmg, t.projectile_speed)
				shot.splash = t.splash
				shot.source_id = t.id
				shot.magic = special
				shot.spread = v  # the boulders of a volley land a little apart
				projectiles.append(shot)


## Damage a monster; the tower whose shot kills it is credited with the kill.
func _damage(m: SimMonster, amount: int, source_id: int) -> void:
	if m.hp <= 0:
		return
	m.hp -= amount
	if m.hp <= 0:
		for t in towers:
			if t.id == source_id:
				t.kills += 1
				if t.kills == SimTower.kills_for_level(t.level()):
					events.append({"type": "level_up", "id": t.id, "level": t.level(),
						"pos": Vector2i(t.cell.x * UNIT + UNIT / 2, t.cell.y * UNIT + UNIT / 2)})
				break


func _remove_dead() -> void:
	var alive: Array[SimMonster] = []
	for m in monsters:
		if m.hp > 0:
			alive.append(m)
		else:
			killed += 1
			events.append({"type": "kill", "pos": m.pos, "id": m.id, "wave": m.wave})
	monsters = alive


## Integer square root, exact (no rounding differences between machines).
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
	var parts: Array = [tick, tier, research.damage, research.speed, research.range, grid.checksum(), leaked, spawned, killed, lives, result, wave_advance, waves_begin_tick, fences_built, belts_built, stock(SimBuilding.Item.MINERAL), stock(SimBuilding.Item.WOOD), stock(SimBuilding.Item.STONE)]
	for m in monsters:
		parts.append([m.id, m.from_cell, m.target, m.progress, m.hp])
	for b in buildings.values():
		parts.append([b.state(), b.construction])
	for br in bridges.values():
		parts.append([br.state(), br.construction])
	for p in projectiles:
		parts.append([p.id, p.pos, p.target_id])
	return hash(parts)
