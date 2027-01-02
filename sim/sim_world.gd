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
## Where the monsters come in. A real map has two gates: the second opens late (SimWaves.GATE_OPENS).
var gates: Array[Vector2i] = [Vector2i.ZERO]
var spawn_cell: Vector2i:  ## the first gate
	get: return gates[0]
	set(c): gates[0] = c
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
## What the academy has researched: node -> level (see SimAcademy), and all that this gives the towers.
var research := {}
var boons := {}
## Extra tiles of buildings that cover several (Town Hall, Armory) -> the building.
var _footprint := {}
var projectiles: Array[SimProjectile] = []
## Spells cast by spell items (SimItems.SPELLS) that are still at work: a rolling frost wave,
## a falling meteor, a lingering poison cloud. Plain dictionaries, see _cast_spell().
var spells: Array[Dictionary] = []
var waves: Array[Dictionary]
var prep_ticks: int = SimWaves.PREP_TICKS
var wave_gap_ticks: int = SimWaves.WAVE_GAP_TICKS
## Ticks at which each wave started, in order (waves_started() is its size).
var wave_starts: Array[int] = []
## Waves start on their own (a gap after the previous one), or only when the player calls them.
var auto_waves := true
## Waves beaten in a row from the first: every monster spawned and none left on the map.
var waves_cleared: int = 0
var beaten_tick := -1  ## when the last of them was beaten (-1: none yet)
var early_paid := {}   ## what the latest wave brought by starting early (see early_offer)
## Tower items lying on the ground, cell -> item id (SimItems).
var ground_items := {}
## Tower items the player holds (picked up, taken from towers or the Item Forger).
var inventory: Array[String] = []
const INVENTORY_SIZE := 10
## Every CARD_EVERY-th wave beaten, three tower items are offered as cards; the player keeps one.
const CARD_EVERY := 5
var card_offer: Array[String] = []  ## the cards on offer now ([] = none)
var cards_given := 0  ## how many offers have been made
## Cells of pipes and pumps that carry water (see _recompute_water).
var water := {}
## Tick when the first wave starts, or -1 while still in the calm build phase.
## Set when 3 minutes are up, or earlier when the player has built enough (see _check_start).
var waves_begin_tick: int = -1
var fences_built: int = 0
var belts_built: int = 0
var lives: int = START_LIVES
## Funds that are not in any storehouse, spent first: what the player starts with, and what early
## waves bring. The Town Hall keeps them (its panel shows them), whatever it needs for its next tier.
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
var undo := SimUndo.new()
## Increases every time the path changes, so the view knows when to redraw.
var path_version: int = 0

var _next_id: int = 1
var _pending: Array[Dictionary] = []
## 0 = Normal, 1 = Hard, 2 = Brutal: every step gives the monsters 20 % more hit points.
var difficulty := 0
var map_seed := 0  ## the seed the map was made from (shown in the corner)
## Endless (real games): waves never run out – new, ever tougher ones are made as needed –
## and the game only ends when the monsters win.
var endless := false
## Fog of war (real games only): unseen tiles can't be built on. Building lights up the
## tiles around it. revealed holds 1 per seen tile; reveal_version changes when it grows.
var fog := false
var revealed := PackedByteArray()
var reveal_version := 0
const REVEAL_RADIUS := 7
const DIFFICULTY_NAMES: Array[String] = ["Normal", "Hard", "Brutal"]


func _init(grid_width: int = 40, grid_height: int = 30, p_waves: Array[Dictionary] = SimWaves.default_waves(),
		terrain_seed: int = 0) -> void:
	waves = p_waves
	grid = SimGrid.new(grid_width, grid_height)
	spawn_cell = Vector2i(0, grid_height / 2)
	exit_cell = Vector2i(grid_width - 1, grid_height / 2)
	map_seed = terrain_seed
	_place_default_nodes()
	add_minerals()
	if terrain_seed != 0:
		SimTerrain.generate(self, terrain_seed)
		SimTerrain.place_second_gate(self, terrain_seed)
	for at in _spare_nodes:
		_fill_node(at, SimGrid.Ore.NONE)
	if terrain_seed != 0:
		SimTerrain.open_nodes(self)
	_recompute_flow()


## Nodes: 2x2 patches spread over the map. They never run dry, but each has room for only four mines.
## With a map seed every node is nudged to a new spot, so each map lays out differently.
func _place_default_nodes() -> void:
	_node_rng = RandomNumberGenerator.new()
	_node_rng.seed = map_seed * 17 + 3
	for frac in [Vector2(0.15, 0.2), Vector2(0.3, 0.6), Vector2(0.45, 0.85), Vector2(0.75, 0.25), Vector2(0.9, 0.8)]:
		_place_node(frac, SimGrid.Ore.WOOD)
	for frac in [Vector2(0.15, 0.75), Vector2(0.45, 0.1), Vector2(0.6, 0.4), Vector2(0.75, 0.7)]:
		_place_node(frac, SimGrid.Ore.STONE)
	_place_node(Vector2(0.55, 0.1), SimGrid.Ore.MINERAL)
	_place_node(Vector2(0.3, 0.92), SimGrid.Ore.IRON)  # mined from Town Hall tier 3
	_place_node(Vector2(0.62, 0.65), SimGrid.Ore.IRON)
	_place_node(Vector2(0.85, 0.12), SimGrid.Ore.AETHER)  # mined from Town Hall tier 4


var _node_rng: RandomNumberGenerator


func _place_node(frac: Vector2, ore: int) -> void:
	if map_seed != 0:
		frac += Vector2(_node_rng.randf_range(-0.09, 0.09), _node_rng.randf_range(-0.07, 0.07))
		frac = frac.clamp(Vector2(0.08, 0.04), Vector2(0.92, 0.94))
	var o := Vector2i(int(frac.x * grid.width), int(frac.y * grid.height))
	for dy in 2:
		for dx in 2:
			var c := o + Vector2i(dx, dy)
			if grid.in_bounds(c) and c != spawn_cell and c != exit_cell:
				grid.set_resource(c, ore)


## Minerals pay for nearly everything, so there is another node of them to dig in: it lies
## out toward the edge, on the free ground nearest to its spot. There were three more, which was too many.
## The land is still laid out round them, so that a seed gives the map it always gave; then they go.
const MORE_MINERALS: Array[Vector2] = [Vector2(0.25, 0.08), Vector2(0.7, 0.92), Vector2(0.1, 0.9), Vector2(0.9, 0.36)]
const KEPT_MINERALS := 1  ## which of them stays
var _spare_nodes: Array[Vector2i] = []


func add_minerals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed * 19 + 5
	flow.compute(grid, exit_cell)
	var road := flow.path_from(spawn_cell)
	for spot_index in MORE_MINERALS.size():
		var spot := MORE_MINERALS[spot_index]
		if map_seed != 0:
			spot += Vector2(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.04, 0.04))
		var at := Vector2i(Vector2(grid.width, grid.height) * spot)
		var best := Vector2i(-1, -1)
		var best_d := 1 << 30
		for y in grid.height:
			for x in grid.width:
				var c := Vector2i(x, y)
				var d := (c - at).length_squared()
				if d < best_d and _is_open_round(c, road):
					best = c
					best_d = d
		if best.x >= 0:
			_fill_node(best, SimGrid.Ore.MINERAL)
			if spot_index != KEPT_MINERALS:
				_spare_nodes.append(best)


func _fill_node(at: Vector2i, ore: int) -> void:
	for i in 4:
		grid.set_resource(at + Vector2i(i % 2, i / 2), ore)


## Is there room for a node on the 2x2 tiles from c, with a free tile all round it for mines and belts?
func _is_open_round(c: Vector2i, road: Array[Vector2i]) -> bool:
	for dy in range(-1, 3):
		for dx in range(-1, 3):
			var f := c + Vector2i(dx, dy)
			if not grid.in_bounds(f) or grid.get_cell(f) != SimGrid.Cell.EMPTY or grid.get_resource(f) != SimGrid.Ore.NONE \
					or road.has(f) or ground_items.has(f) or bridges.has(f):
				return false
	for m in monsters:
		if Rect2i(c - Vector2i(2, 2), Vector2i(6, 6)).has_point(m.cell()):
			return false
	return true


## Which item a mine on this node produces.
static func ore_item(ore: int) -> int:
	match ore:
		SimGrid.Ore.WOOD: return SimBuilding.Item.WOOD
		SimGrid.Ore.STONE: return SimBuilding.Item.STONE
		SimGrid.Ore.AETHER: return SimBuilding.Item.AETHER
		SimGrid.Ore.IRON: return SimBuilding.Item.IRON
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
		SimGrid.Cell.FENCE: return {SimBuilding.Item.STONE: 2}
		SimGrid.Cell.WALL_HOLE: return {SimBuilding.Item.WOOD: 1, SimBuilding.Item.STONE: 1}
		SimGrid.Cell.LIFE_TREE: return {SimBuilding.Item.WOOD: 40, SimBuilding.Item.MINERAL: 20}
		SimGrid.Cell.ACADEMY: return {SimBuilding.Item.STONE: 10, SimBuilding.Item.WOOD: 10}
		SimGrid.Cell.FACTORY: return {SimBuilding.Item.WOOD: 3}
		SimGrid.Cell.SMELTER: return {SimBuilding.Item.STONE: 30, SimBuilding.Item.WOOD: 10}
		SimGrid.Cell.BELT:
			match tower_type:  # the belt tier: "t2" stone and wood, "t3" aether
				"t2": return {SimBuilding.Item.WOOD: 1, SimBuilding.Item.STONE: 1}
				"t3": return {SimBuilding.Item.AETHER: 1}
		SimGrid.Cell.WORKSHOP: return {SimBuilding.Item.WOOD: 10, SimBuilding.Item.STONE: 10}
		SimGrid.Cell.MINER, SimGrid.Cell.HARVESTER: return {SimBuilding.Item.MINERAL: 1}
		SimGrid.Cell.BRIDGE: return {SimBuilding.Item.WOOD: 1, SimBuilding.Item.STONE: 1}
		SimGrid.Cell.TOWN_HALL: return {SimBuilding.Item.STONE: 20, SimBuilding.Item.WOOD: 20}
		SimGrid.Cell.PUMP: return {SimBuilding.Item.STONE: 10, SimBuilding.Item.MINERAL: 5}
		SimGrid.Cell.PIPE: return {SimBuilding.Item.STONE: 1}
		SimGrid.Cell.PORTAL: return {SimBuilding.Item.STONE: 500, SimBuilding.Item.MINERAL: 500, SimBuilding.Item.AETHER: 300}  # more than one storehouse holds
		SimGrid.Cell.TWINSTONE: return {SimBuilding.Item.STONE: 50, SimBuilding.Item.AETHER: 50}  # a pair: a full storehouse of both
		SimGrid.Cell.TOWER:
			match SimTowerTypes.TYPES.get(tower_type, {}).get("base", ""):
				"splash": return {SimBuilding.Item.STONE: 5}
				"slow": return {SimBuilding.Item.STONE: 5, SimBuilding.Item.MINERAL: 5}
				"water": return {SimBuilding.Item.STONE: 20, SimBuilding.Item.MINERAL: 20}
				"storm": return {SimBuilding.Item.STONE: 20, SimBuilding.Item.MINERAL: 20}
				"aura": return {SimBuilding.Item.AETHER: 20, SimBuilding.Item.MINERAL: 40}
			return {SimBuilding.Item.WOOD: 5}
	return {}


## Cost of upgrading to a tower type, as {item: count}.
func upgrade_cost(to_type: String) -> Dictionary:
	if free_towers:
		return {}
	return SimTowerTypes.TYPES.get(to_type, {}).get("cost", {})


## Tiles in the monsters' road (from a gate: 0 = the first, 1 = the second).
func road_length(gate := 0) -> int:
	return flow.distance(gates[gate]) / SimFlowField.COST_STRAIGHT + 1


## The road from a gate to the exit, tile by tile.
func road(gate := 0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_came_from[gate].keys())
	return out


## The gates whose monsters must be reckoned with: the second one counts from when it can be seen.
func gates_known() -> int:
	return 2 if gates.size() > 1 and second_gate() > 0.0 else 1


## How far the second gate has opened: 0 = it sleeps, 1 = monsters come out of it.
func second_gate() -> float:
	if gates.size() < 2:
		return 0.0
	var steps := SimWaves.GATE_OPENS - SimWaves.GATE_SEEN + 2
	return 1.0 if wave_starts.size() >= SimWaves.GATE_OPENS else clampf((waves_cleared - SimWaves.GATE_SEEN + 2) / float(steps), 0.0, 1.0)


## On open ground many ways are equally short. The monsters from the second gate come straight down
## from the northern edge, and take the first road where they meet it.
const SOUTH_FIRST: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]


## The road from every gate, as a field has it.
func _roads_in(field: SimFlowField) -> Array[Array]:
	var out: Array[Array] = []
	var first := {}
	for g in gates.size():
		var way := field.path_from(gates[g], SOUTH_FIRST if g > 0 else SimFlowField.DIRS, first)
		if g == 0:
			for c in way:
				first[c] = true
		out.append(way)
	return out


## Where a monster from that gate goes on to from a tile.
func _step_from(c: Vector2i, gate: int) -> Vector2i:
	return flow.next_cell(c, SimFlowField.DIRS if gate == 0 or _came_from[0].has(c) else SOUTH_FIRST)


## Is there a way in a field for all of them: from every gate, and for those already on the map?
func _all_get_through(field: SimFlowField) -> bool:
	return gates.all(func(g: Vector2i) -> bool: return field.reachable(g)) \
		and monsters.all(func(m: SimMonster) -> bool: return field.reachable(m.target))


var _bare_road := 0


## ... and in the road the land itself gives them, with nothing built.
func bare_road_length() -> int:
	if _bare_road == 0:
		var land := SimGrid.new(grid.width, grid.height)
		land._resources = grid._resources
		for i in grid._cells.size():
			if grid._cells[i] == SimGrid.Cell.ROCK or grid._cells[i] == SimGrid.Cell.WATER:
				land._cells[i] = grid._cells[i]
		var bare := SimFlowField.new()
		bare.compute(land, exit_cell)
		_bare_road = bare.distance(spawn_cell) / SimFlowField.COST_STRAIGHT + 1
	return _bare_road


## The road from every gate as it would run with these tiles built on, or with what stands there gone
## (a road that is [] = no way through).
func roads_if(cells: Array[Vector2i], built: bool) -> Array[Array]:
	var was: Array[int] = []
	for c in cells:
		was.append(grid.get_cell(c))
		grid.set_cell(c, SimGrid.Cell.FENCE if built else SimGrid.Cell.EMPTY)
	var test := SimFlowField.new()
	test.compute(grid, exit_cell)
	var roads := _roads_in(test)
	for i in cells.size():
		grid.set_cell(cells[i], was[i])
	return roads


## Large buildings: every tile must be free and off nodes, and the path must stay open.
func _can_build_area(cells: Array[Vector2i]) -> bool:
	for f in cells:
		if not grid.in_bounds(f) or grid.get_cell(f) != SimGrid.Cell.EMPTY or ground_items.has(f) or bridges.has(f) \
				or grid.get_resource(f) != SimGrid.Ore.NONE or _is_end(f):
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
	return _all_get_through(test)


## Does a road begin or end on this tile?
func _is_end(c: Vector2i) -> bool:
	return c == exit_cell or c in gates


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


func life_tree() -> SimLifeTree:
	for b in buildings.values():
		if b is SimLifeTree:
			return b
	return null


func academy() -> SimAcademy:
	for b in buildings.values():
		if b is SimAcademy:
			return b
	return null


## Is the tile on a road that monsters take now, between its two ends?
func on_road(c: Vector2i) -> bool:
	return not _is_end(c) and range(gates_known()).any(func(g: int) -> bool: return _came_from[g].has(c))


func portal() -> SimPortal:
	for b in buildings.values():
		if b is SimPortal:
			return b
	return null


## The Twinstone that waits for a twin, the last built if there are several: the next one is paired with it.
func lone_twinstone() -> SimTwinstone:
	var found: SimTwinstone = null
	for b in buildings.values():
		if b is SimTwinstone and b.twin == SimTwinstone.NOWHERE:
			found = b
	return found


## Makes two Twinstones a pair. Those they had before stand alone again.
func _pair(a: SimTwinstone, b: SimTwinstone) -> void:
	if a == b or a.twin == b.cell:
		return
	_part(a)
	_part(b)
	a.join(b.cell)
	b.join(a.cell)
	events.append({"type": "paired", "pos": cell_center(a.cell), "to": cell_center(b.cell)})


func _part(s: SimTwinstone) -> void:
	var other := buildings.get(s.twin) as SimTwinstone
	if other != null:
		other.join(SimTwinstone.NOWHERE)
	s.join(SimTwinstone.NOWHERE)


## Do goods come out at that Twinstone, does its twin get any? Before the first has gone through,
## what stands beside the twin tells: a mine, or something with its outlet there.
func gives_out(s: SimTwinstone) -> bool:
	var other := buildings.get(s.twin) as SimTwinstone
	return other != null and (other.fed > 0 or SimBuilding.DIRS.any(func(d: Vector2i) -> bool: return _hands_to(other.cell + d, other.cell)))


## Which way the goods go from that Twinstone's side: 1 = to its twin, -1 = from it, 2 = both, 0 = nothing yet.
func flow_from(s: SimTwinstone) -> int:
	var other := buildings.get(s.twin) as SimTwinstone
	if other == null:
		return 0
	var back := gives_out(s)
	var out := gives_out(other)
	return 2 if back and out else int(out) - int(back)


func _hands_to(from: Vector2i, into: Vector2i) -> bool:
	var up: SimBelt = bridges.get(from)
	var b := building_at(from)
	return (up != null and up.front() == into) or b is SimMiner \
		or ((b is SimBelt or b is SimFactory or b is SimStorehouse) and b.front() == into)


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
				b.stored[item] = b.stock(item) - take
				amount -= take


## Demolishing gives back everything the building cost, its upgrades too, and the materials it holds.
func _refund_building(c: Vector2i) -> void:
	var b := building_at(c)
	if not grid.in_bounds(c) or (b == null and grid.is_terrain(c)):  # (a pump's wheel stands in water)
		return
	if b == null:
		if grid.get_cell(c) == SimGrid.Cell.FENCE:
			_deposit(cost_of(SimGrid.Cell.FENCE))
		return
	var refund := _worth(b)
	if b is SimTownHall or b is SimStorehouse:  # what was delivered but not spent
		for item in b.stored:
			if b.stored[item] > 0:
				_add_cost(refund, {item: b.stored[item]})
	elif b is SimAcademy and b.target != "":
		_add_cost(refund, SimAcademy.cost(b.target, research.get(b.target, 0)))
	_deposit(refund)


## What a building has cost, with its upgrades.
func _worth(b: SimBuilding) -> Dictionary:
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
	elif b is SimPump or b is SimPipe:
		_add_cost(refund, cost_of(SimGrid.Cell.PUMP if b is SimPump else SimGrid.Cell.PIPE))
	elif b is SimLifeTree or b is SimPortal:
		_add_cost(refund, cost_of(SimGrid.Cell.LIFE_TREE if b is SimLifeTree else SimGrid.Cell.PORTAL))
	elif b is SimTwinstone:
		_add_cost(refund, cost_of(SimGrid.Cell.TWINSTONE))
	elif b is SimWorkshop:
		_add_cost(refund, cost_of(SimGrid.Cell.WORKSHOP))
	elif b is SimSmelter:
		_add_cost(refund, cost_of(SimGrid.Cell.SMELTER))
	elif b is SimBelt:
		_add_cost(refund, _belt_worth(b))
	elif b is SimFactory and not (b is SimArmory) and not (b is SimStorehouse) and not (b is SimSmelter):
		_add_cost(refund, cost_of(SimGrid.Cell.FACTORY))
	elif b is SimAcademy or b is SimTownHall:
		_add_cost(refund, cost_of(SimGrid.Cell.ACADEMY if b is SimAcademy else SimGrid.Cell.TOWN_HALL))
	return refund


static func _add_cost(into: Dictionary, cost: Dictionary) -> void:
	for item in cost:
		into[item] = into.get(item, 0) + cost[item]


## Gives materials to the player. They are kept apart from the storehouses, which hold only what
## belts bring to them.
func _deposit(items: Dictionary) -> void:
	for item in items:
		reserve[item] = reserve.get(item, 0) + items[item]


static func cell_center(c: Vector2i) -> Vector2i:
	return c * UNIT + Vector2i(UNIT / 2, UNIT / 2)


func queue_command(cmd: Dictionary) -> void:
	_pending.append(cmd)


func has_commands() -> bool:
	return not _pending.is_empty()


## Carries out the commands given so far. A step begins with this; in a pause it is called on
## its own, so that what you build then shows at once. The tick stays the same, and so does the
## outcome: the commands meet the world exactly as the next step would have found it.
func apply_commands() -> void:
	events.clear()
	var cmds := _pending
	_pending = []
	for cmd in cmds:
		_apply(cmd)


func step() -> void:
	apply_commands()
	if endless:
		while waves.size() <= wave_starts.size() + 1:  # the running wave and the next one exist
			waves.append(SimWaves.endless_wave(waves.size()))
	if result == Result.PLAYING:
		_update_quests()
		_check_start()
		_spawn_waves()
		_tick_buildings()
		_move_monsters()
		_move_projectiles()
		_tick_spells()
		_apply_auras()
		_mend()
		_do_tricks()
		_reveal_stealth()
		_fire_towers()
		_remove_dead()
		_update_cleared()
		_check_result()
	tick += 1


## Tick when the next wave starts by itself, or -1: waves are called by hand (auto_waves
## off), the first wave has not been called yet, or every wave has started.
func next_wave_due() -> int:
	var n := wave_starts.size()
	if n >= waves.size() or not auto_waves:
		return -1
	if n > 0:
		var due: int = wave_starts[n - 1] + wave_gap_ticks
		return due if wave_running() else mini(due, beaten_tick + SimWaves.BREATH_TICKS)
	if waves_begin_tick >= 0:
		return waves_begin_tick
	return -1 if quests else prep_ticks


## Ticks left of the "5, 4, 3, 2, 1" countdown before the first wave, or -1 when not counting.
func countdown_ticks() -> int:
	if waves_begin_tick >= 0 and tick < waves_begin_tick:
		return waves_begin_tick - tick
	return -1


## Starts the countdown to the first wave once the build phase is over:
## after prep_ticks at the latest, or when enough fences/belts are built or a tower has ammo.
## A real game is led by quests (off in bare worlds: tests, the balance bot); see QUESTS.
var quests := false
var quest := 0
## The quest line, in order; _quest_done says when each is complete.
const QUESTS: Array[String] = ["miner_harvester", "towers", "wave3", "town_hall",
	"tier2", "mineral_miner", "slow_tower", "upgrade", "magic_ammo",
	"tier3", "sniper", "item_factory", "equip_item", "research",
	"tier4", "aether_miner", "pump", "water_cannon", "tier5", "storm_tower", "tier6", "twinstones", "portal"]
const QUEST_COUNT := 23
## Finished towers of each type that complete the towers quest, all of them with ammo.
const QUEST_TOWERS := {"arrow": 2, "splash": 2}
const QUEST_ROAD := 12  ## ... and the walls: so many tiles longer than on the bare land shall the road be
const QUEST_MORE := {"arrow": 4, "splash": 4}  ## what it takes to beat wave 3
const QUEST_SLOW := {"slow": 2}  ## ... wave 8, with its Stealth
const QUEST_UPGRADES := 3  ## ... and wave 7


func has_mineral_miner() -> bool:
	return has_miner_of(SimBuilding.Item.MINERAL)


func has_miner_of(item: int) -> bool:
	for b in buildings.values():
		if b is SimMiner and not (b is SimHarvester) and b.item == item and b.construction <= 0:
			return true
	return false


func has_plain_miner() -> bool:
	for b in buildings.values():
		if b is SimMiner and not (b is SimHarvester) and b.construction <= 0:
			return true
	return false


## Finished towers of a type, or of what it is upgraded to (fed: only those that have their ammo).
func count_towers(type: String, fed := false) -> int:
	var n := 0
	for t in towers:
		if t.construction <= 0 and (t.type == type or t.type in SimTowerTypes.TYPES[type].upgrades):
			n += int(not fed or infinite_ammo or t.has_ammo())
	return n


## Do all the wanted towers (type: how many) stand there with their ammo?
func has_fed(wanted: Dictionary) -> bool:
	return wanted.keys().all(func(type: String) -> bool: return count_towers(type, true) >= wanted[type])


## Towers that have become something better than what was built.
func count_upgraded() -> int:
	var n := 0
	for t in towers:
		n += int(SimTowerTypes.is_upgrade(t.type))
	return n


## Has a tower got ammo that hits harder than plain arrows and boulders?
func has_magic_ammo() -> bool:
	for t in towers:
		if infinite_ammo or t.special_ammo > 0 or t.special_credit > 0 or (t.ammo > 0 and t.ammo_item in SimRecipes.SPECIAL_OF.values()):
			return true
	return false


func has_researched() -> bool:
	return research.values().any(func(level: int) -> bool: return level > 0)


func has_finished(cls: Variant) -> bool:
	for b in buildings.values():
		if is_instance_of(b, cls) and b.construction <= 0:
			return true
	return false


func _quest_done(q: int) -> bool:
	match QUESTS[q] if q < QUESTS.size() else "":
		"miner_harvester":  # and what they bring in a storehouse: towers and walls are paid from there
			return has_finished(SimHarvester) and has_plain_miner() and stock(SimBuilding.Item.WOOD) > 0 and stock(SimBuilding.Item.STONE) > 0
		"towers":
			return waves_cleared >= 3 or (has_fed(QUEST_TOWERS) and road_length() >= bare_road_length() + QUEST_ROAD)
		"wave3": return waves_cleared >= 3
		"town_hall": return town_hall() != null and town_hall().construction <= 0
		"tier2": return tier >= 2
		"mineral_miner": return has_mineral_miner()
		"slow_tower": return has_fed(QUEST_SLOW)
		"upgrade": return count_upgraded() >= QUEST_UPGRADES
		"magic_ammo": return has_magic_ammo()
		"item_factory": return has_finished(SimWorkshop)
		"equip_item":
			for t in towers:
				if t.item != "":
					return true
			return false
		"tier3": return tier >= 3
		"sniper": return has_fed({"sniper": 1})
		"research": return has_researched()
		"tier4": return tier >= 4
		"aether_miner": return has_miner_of(SimBuilding.Item.AETHER)
		"pump": return has_finished(SimPump)
		"tier5": return tier >= 5
		"tier6": return tier >= 6
		"storm_tower": return has_fed({"storm": 1})
		"water_cannon": return has_fed({"water": 1})
		"twinstones":
			return buildings.values().any(func(b: SimBuilding) -> bool:
				return b is SimTwinstone and b.construction <= 0 and b.twin != SimTwinstone.NOWHERE and buildings[b.twin].construction <= 0)
		"portal": return has_finished(SimPortal)
	return false


func _update_quests() -> void:
	if not quests:
		return
	if quest < QUEST_COUNT and _quest_done(quest):
		events.append({"type": "quest_done", "quest": quest})
		if quest == 0 and auto_waves and waves_begin_tick < 0:
			waves_begin_tick = tick + SimWaves.START_COUNTDOWN_TICKS
			events.append({"type": "countdown", "begin": waves_begin_tick, "reason": "quest"})
		quest += 1
	# The Town Hall takes deliveries for its next tier only once the monsters have come.
	var hall := town_hall()
	if hall != null:
		var open := waves_begin_tick >= 0 and tick >= waves_begin_tick
		hall.wants = next_tier_cost() if open else {}


## In a quest game the Town Hall comes with its own quest, after wave 3 is beaten.
func town_hall_unlocked() -> bool:
	return not quests or quest >= QUESTS.find("town_hall")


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
	return wave_starts.size()


## Ticks left until the next wave starts by itself, or -1 (see next_wave_due).
func ticks_to_next_wave() -> int:
	var due := next_wave_due()
	return due - tick if due >= 0 else -1


## What the next wave brings if it starts now, {} = nothing: what (a kind of goods, or SimWaves.ITEM or
## LIFE), count, item (which one) and left (0..1, how much of the time to get it). The Town Hall keeps it,
## so without one there is nothing.
func early_offer() -> Dictionary:
	var n := wave_starts.size() + 1
	var hall := town_hall()
	if n > waves.size() or hall == null or hall.construction > 0:
		return {}
	var prize := SimWaves.early_prize(n)
	var out := {"what": prize[0], "count": prize[1], "left": 1.0}
	if prize[0] == SimWaves.ITEM:
		var rng := RandomNumberGenerator.new()  # seeded: every game with the same map gets the same ones
		rng.seed = map_seed * 37 + n * 6151 + 5
		out["item"] = SimRecipes.WORKSHOP_ORDER[rng.randi_range(0, SimRecipes.WORKSHOP_ORDER.size() - 1)]
	if wave_running():
		return out if prize[1] > 0 else {}  # (Auto) it comes before the last one is beaten
	var span := SimWaves.EARLY_GONE_TICKS - SimWaves.EARLY_FULL_TICKS
	var left := SimWaves.EARLY_GONE_TICKS - (tick - beaten_tick)
	if beaten_tick < 0 or left <= 0:
		return {}
	out.count = clampi((prize[1] * left + span - 1) / span, 0, prize[1])
	out.left = minf(left / float(span), 1.0)
	return out if out.count > 0 else {}


func _pay_early() -> void:
	early_paid = early_offer()
	if early_paid.is_empty():
		return
	match early_paid.what:
		SimWaves.ITEM: _give_item(early_paid.item)
		SimWaves.LIFE: lives += early_paid.count
		_: _deposit({early_paid.what: early_paid.count})
	events.append({"type": "early", "what": early_paid.what, "count": early_paid.count})


## An item for the player: into the inventory, or when that is full down on the ground by the Town Hall.
func _give_item(item: String) -> void:
	var hall := town_hall()
	if inventory.size() < INVENTORY_SIZE or hall == null:
		inventory.append(item)
	else:
		place_ground_item(hall.cell, item)


## For trying things out: as if every wave before number n had come and been beaten.
func skip_to_wave(n: int) -> void:
	while waves.size() < n:
		waves.append(SimWaves.endless_wave(waves.size()))
	while wave_starts.size() < n - 1:
		wave_starts.append(tick - 1000000)
	waves_begin_tick = tick
	waves_cleared = wave_starts.size()
	beaten_tick = tick
	cards_given = waves_cleared / CARD_EVERY
	if second_gate() > 0.0:
		_show_second_gate()


## Starts the next wave now (the player's "Start wave" button).
func _start_next_wave() -> void:
	if wave_starts.size() >= waves.size():
		return
	if waves_begin_tick < 0 or tick < waves_begin_tick:
		waves_begin_tick = tick  # skip the rest of the build phase / countdown
	if not wave_running():
		for t in towers:
			t.hungry = 0
			t.fought = 0
	_pay_early()
	wave_starts.append(tick)


## Is a wave still under way (started, with monsters left to spawn or alive)?
func wave_running() -> bool:
	return waves_cleared < wave_starts.size()


## Has wave i been beaten: all its monsters spawned and none of them left alive?
func _wave_done(i: int) -> bool:
	if i >= wave_starts.size():
		return false
	var w: Dictionary = waves[i]
	if tick - wave_starts[i] <= (w.count - 1) * w.interval:
		return false
	for m in monsters:
		if m.wave == i:
			return false
	return true


func _update_cleared() -> void:
	while _wave_done(waves_cleared):
		waves_cleared += 1
		beaten_tick = tick
		var tree := life_tree()
		if lives > 0 and tree != null and tree.bear():  # (it does not wake the dead)
			lives += 1
			events.append({"type": "life_gained", "pos": Vector2i(tree.cell.x + 1, tree.cell.y + 1) * UNIT})
		if gates.size() > 1 and waves_cleared == SimWaves.GATE_SEEN - 1:
			_show_second_gate()
	if card_offer.is_empty() and waves_cleared / CARD_EVERY > cards_given:
		cards_given += 1
		var rng := RandomNumberGenerator.new()  # seeded: every game with the same map gets the same cards
		rng.seed = map_seed * 31 + cards_given * 7919 + 1
		var pool: Array[String] = SimRecipes.WORKSHOP_ORDER.duplicate()
		for k in 3:
			card_offer.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		events.append({"type": "cards"})


## The second gate begins to open: from now on the land along its road can be seen.
func _show_second_gate() -> void:
	reveal_around(gates[1], 5)
	for c in road(1):
		reveal_around(c, 3)
	events.append({"type": "gate_seen", "pos": cell_center(gates[1])})


## The player picks one of the offered cards: that item goes into the inventory (when it is
## full, down on the ground by the Town Hall).
func pick_card(i: int) -> bool:
	if i < 0 or i >= card_offer.size():
		return false
	var item := card_offer[i]
	_give_item(item)
	card_offer.clear()
	events.append({"type": "pickup", "item": item})
	return true


## Quest games: the wave that must be beaten before the next tier (0 = none).
func tier_wave_needed() -> int:
	return SimTownHall.TIER_WAVES.get(tier + 1, 0) if quests else 0


func total_monsters() -> int:
	var n := 0
	for w in waves:
		n += w.count
	return n


## Can one build here? All buildings block and may never close the path completely,
## neither from the entrance nor for any monster already on the map.
## Miners must stand on a mineral node; nothing else may be built on nodes.
var _testing_hole := false  ## can_build is checking a wall on a belt as if the tile were open


func can_build(c: Vector2i, kind: int = SimGrid.Cell.FENCE, dir: int = 0) -> bool:
	# A Wall hole (or a wall) on a ground belt: the belt stays and the wall goes round it.
	# The tile then blocks the monsters, so it is checked as if a wall stood there.
	if tier < 3 and (kind == SimGrid.Cell.WALL_HOLE or (kind == SimGrid.Cell.FENCE and not _testing_hole and buildings.get(c) is SimBelt)):
		return false  # Wall holes come with Town Hall tier 3
	if not _testing_hole and kind in [SimGrid.Cell.WALL_HOLE, SimGrid.Cell.FENCE] and grid.in_bounds(c) and buildings.get(c) is SimBelt:
		var on: SimBelt = buildings[c]
		if on.walled or grid.get_cell(c) != SimGrid.Cell.BELT:
			return false
		grid.set_cell(c, SimGrid.Cell.EMPTY)
		_testing_hole = true
		var ok := can_build(c, SimGrid.Cell.FENCE)
		_testing_hole = false
		grid.set_cell(c, SimGrid.Cell.BELT)
		return ok
	# A splitter takes a belt's place. Monsters walk over the belt, but not over the splitter.
	if kind == SimGrid.Cell.SPLITTER and grid.in_bounds(c) and buildings.get(c) is SimBelt:
		if buildings[c].walled:
			return true
		grid.set_cell(c, SimGrid.Cell.EMPTY)
		_testing_hole = true
		var fits := can_build(c, SimGrid.Cell.FENCE)
		_testing_hole = false
		grid.set_cell(c, SimGrid.Cell.BELT)
		return fits
	if not near_revealed(c):
		return false  # deep in the fog of war: only near the lit land can you build
	if ground_items.has(c) and kind != SimGrid.Cell.BRIDGE:
		return false  # an item lies there: pick it up first
	if kind == SimGrid.Cell.BRIDGE:  # Town Hall tier 2: a raised belt over a belt, a splitter, a pipe or bare ground
		var under := building_at(c)
		var bare: bool = under == null and grid.in_bounds(c) and not _is_end(c) \
			and grid.get_cell(c) in [SimGrid.Cell.EMPTY, SimGrid.Cell.FENCE, SimGrid.Cell.WATER]
		return tier >= 2 and (under is SimBelt or under is SimPipe or under is SimSplitter or bare) and not bridges.has(c)
	if bridges.has(c) and not kind in [SimGrid.Cell.BELT, SimGrid.Cell.PIPE, SimGrid.Cell.FENCE, SimGrid.Cell.WALL_HOLE, SimGrid.Cell.SPLITTER]:
		return false  # under a bridge only these fit (without a wall the monsters still walk there)
	if kind == SimGrid.Cell.TOWN_HALL:
		return town_hall_unlocked() and not has_town_hall() and _can_build_area(SimTownHall.footprint_at(c))
	if kind == SimGrid.Cell.PORTAL:  # Town Hall tier 6: only one, on the road the monsters take
		return tier >= 6 and portal() == null and grid.get_cell(c) == SimGrid.Cell.EMPTY and on_road(c)
	if kind == SimGrid.Cell.PUMP:  # Town Hall tier 4: the pump house on the shore, its wheel in the water
		var wheel: Vector2i = SimPump.footprint_at(c, dir)[1]
		return tier >= 4 and grid.get_cell(wheel) == SimGrid.Cell.WATER and building_at(wheel) == null and not bridges.has(wheel) and _can_build_area([c] as Array[Vector2i])
	if kind == SimGrid.Cell.LIFE_TREE:  # Town Hall tier 3, 2×2 tiles: only one
		return tier >= 3 and life_tree() == null and _can_build_area(SimArmory.footprint_at(c, dir))
	if kind == SimGrid.Cell.WORKSHOP:  # Town Hall tier 3, 2×2 tiles
		return tier >= 3 and _can_build_area(SimWorkshop.footprint_at(c, dir))
	if kind == SimGrid.Cell.FACTORY:  # 2×2 tiles
		return _can_build_area(SimFactory.footprint_at(c, dir))  # two tiles long
	if kind == SimGrid.Cell.SMELTER:  # Town Hall tier 3, 3×2 tiles
		return tier >= 3 and _can_build_area(SimSmelter.footprint_at(c, dir))
	if kind == SimGrid.Cell.ARMORY:
		return tier >= 2 and _can_build_area(SimArmory.footprint_at(c, dir))  # Town Hall tier 2
	if kind == SimGrid.Cell.ACADEMY and academy() != null:
		return false  # only one War Academy
	if kind == SimGrid.Cell.ACADEMY:  # Town Hall tier 3
		return tier >= 3 and _can_build_area(SimArmory.footprint_at(c, dir))  # also two tiles side by side
	if not grid.in_bounds(c) or grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	var on_node := grid.get_resource(c) != SimGrid.Ore.NONE
	var extractor: bool = kind == SimGrid.Cell.MINER or kind == SimGrid.Cell.HARVESTER
	if extractor != on_node:
		return false
	# Harvesters take wood; mines take stone and minerals.
	if on_node and (kind == SimGrid.Cell.HARVESTER) != (grid.get_resource(c) == SimGrid.Ore.WOOD):
		return false
	if kind == SimGrid.Cell.MINER and tier < SimMiner.TIERS.get(ore_item(grid.get_resource(c)), 1):
		return false  # the Town Hall has to be higher to mine this
	if (kind == SimGrid.Cell.PUMP or kind == SimGrid.Cell.PIPE) and tier < 4:
		return false  # water needs Town Hall tier 4
	if kind == SimGrid.Cell.PUMP and not _next_to_water(c):
		return false
	if kind == SimGrid.Cell.TWINSTONE and tier < 6:
		return false
	if kind == SimGrid.Cell.TOWN_HALL and has_town_hall():
		return false  # only one Town Hall
	if _is_end(c):
		return false
	if kind == SimGrid.Cell.BELT or kind == SimGrid.Cell.PIPE:
		return true  # monsters walk over belts and pipes: they never block the path
	for m in monsters:
		if c in m.blocked_cells():
			return false
	grid.set_cell(c, SimGrid.Cell.FENCE)
	var test := SimFlowField.new()
	test.compute(grid, exit_cell)
	grid.set_cell(c, SimGrid.Cell.EMPTY)
	return _all_get_through(test)


func _apply(cmd: Dictionary) -> void:
	if undo.strokes.is_empty() or not cmd.get("type", "") in SimUndo.KINDS:
		_carry_out(cmd)
		return
	var before := SimUndo.look(self, cmd.cell)
	_carry_out(cmd)
	undo.note(self, before)


func _carry_out(cmd: Dictionary) -> void:
	_lines_known.clear()
	match cmd.get("type", ""):
		"stroke":  # what the player does next is taken back in one (SimUndo)
			undo.begin()
		"undo":
			if result == Result.PLAYING:
				events.append({"type": "undone", "ok": undo.take_back(self)})
				_lines_known.clear()
		"build":
			_build(cmd.cell, cmd.kind, cmd.get("dir", 0), cmd.get("tower", "arrow"))
		"next_wave_now":
			if not wave_running():  # the button waits until the current wave is beaten
				_start_next_wave()
		"auto_waves":
			auto_waves = cmd.get("on", true)
			if auto_waves and waves_begin_tick < 0 and wave_starts.is_empty():
				waves_begin_tick = tick + SimWaves.COUNTDOWN_TICKS  # "5, 4, 3, 2, 1", then the first wave
				events.append({"type": "countdown", "begin": waves_begin_tick, "reason": "auto"})
		"move_item":
			_move_item(cmd.from, cmd.from_cell, cmd.to, cmd.to_cell)
		"upgrade":
			var ut: SimBuilding = buildings.get(cmd.cell)
			if ut is SimTower and cmd.to in SimTowerTypes.TYPES[ut.type].get("upgrades", []) \
					and tier >= SimTowerTypes.TYPES[cmd.to].get("tier", 2):
				var cost := upgrade_cost(cmd.to)
				if can_pay(cost):
					_pay(cost)
					ut.set_type(cmd.to)
					events.append({"type": "upgraded", "pos": cell_center(ut.cell), "to": cmd.to})
		"research":  # paid at once, from anything the player has; then it takes its time
			var ac := academy()
			var node: String = cmd.get("node", "")
			if ac != null and ac.construction <= 0 and ac.target == "" and SimAcademy.is_open(node, research):
				var price := SimAcademy.cost(node, research.get(node, 0))
				if can_pay(price):
					_pay(price)
					ac.target = node
					ac.whole = SimAcademy.NODES[node].seconds * TICK_RATE
					ac.left = ac.whole
		"upgrade_miner":
			var mu: SimBuilding = buildings.get(cmd.cell)
			if mu is SimMiner and mu.level < 2 and tier >= 2 and can_pay(mu.upgrade_cost()):  # needs Town Hall tier 2
				_pay(mu.upgrade_cost())
				mu.level = 2
		"tier_up":
			var tc := next_tier_cost()
			var hall := town_hall()
			if hall != null and hall.construction <= 0 and tier < SimTownHall.MAX_TIER and not tc.is_empty() and hall.can_pay(tc) \
					and waves_cleared >= tier_wave_needed():
				hall.pay(tc)  # paid from what has been delivered to the hall
				tier += 1
				hall.wants = next_tier_cost()  # nothing more to deliver until there is a next tier
				reserve[SimBuilding.Item.MINERAL] = reserve.get(SimBuilding.Item.MINERAL, 0) + 1  # enough for a mineral miner
				if tier == 2:
					_reveal_nearest_ore(hall.cell, SimGrid.Ore.MINERAL)  # show where the first mineral mine can go
				for b in buildings.values():
					if b is SimTownHall:
						events.append({"type": "tier_up", "tier": tier, "pos": cell_center(b.cell)})
		"clear_belt":  # what lies on the whole line is gone
			for belt in belt_line(cmd.cell, cmd.get("bridge", false)):
				belt.item = SimBuilding.Item.NONE
				belt.progress = 0
		"rotate":
			if cmd.get("bridge", false):  # turn the raised belt, not the belt under it
				var br: SimBelt = bridges.get(cmd.cell)
				if br != null:
					br.dir = posmod(cmd.dir, 4)
				return
			var rb: SimBuilding = buildings.get(cmd.cell)
			var new_dir := posmod(cmd.dir, 4)
			if rb != null and not (rb is SimTower) and rb.footprint().size() == 1:  # big buildings never turn
				if rb is SimBelt and belt_faces_belt(rb.cell, new_dir):
					return  # two belts may never point into each other
				rb.dir = new_dir
				_match_line_tiers(rb.cell)
		"set_recipe":
			var f: SimBuilding = buildings.get(cmd.cell)
			if f is SimFactory and SimRecipes.RECIPES.get(cmd.recipe, {}).get("tier", 1) <= tier:
				f.set_recipe(cmd.recipe)
		"set_ammo":  # which ammo a tower takes: 0 plain, 1 magic, 2 aether
			var at2: SimBuilding = buildings.get(cmd.cell)
			if at2 is SimTower:
				at2.ammo_pick = clampi(cmd.get("pick", 0), 0, 2)
		"set_aim":  # the tower's target priority
			var tt: SimBuilding = buildings.get(cmd.cell)
			if tt is SimTower and cmd.get("aim", "") in SimTower.AIMS:
				tt.aim_choice = cmd.aim
				tt.recompute()
		"aura_focus":  # an Aura Tower's boosted stat
			var at: SimBuilding = buildings.get(cmd.cell)
			if at is SimTower and at.is_aura() and cmd.get("focus", "") in SimTower.AURA_PCT:
				at.aura_focus = cmd.focus
		"cheat":  # typed in the chat box
			match String(cmd.get("code", "")):
				"killall":  # every monster of the running waves dies, and the rest never come
					for i in wave_starts.size():
						var w: Dictionary = waves[i]
						var t := tick - wave_starts[i]
						var out := mini(w.count, maxi(t, -1) / w.interval + 1) if t >= 0 else 0
						spawned += w.count - out
						wave_starts[i] = tick - w.interval * w.count - 1
					for m in monsters:
						m.hp = 0
				"givemeeverything":  # top tier, every resource, every item, no ammo needed, the first 15 waves beaten
					for item in [SimBuilding.Item.WOOD, SimBuilding.Item.STONE, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON,
							SimBuilding.Item.AETHER, SimBuilding.Item.AETHER_GLASS]:
						reserve[item] = 1000000
					inventory.clear()
					for it in SimItems.ORDER:
						if inventory.size() < INVENTORY_SIZE:
							inventory.append(it)
					infinite_ammo = true
					if tier < SimTownHall.MAX_TIER:
						tier = SimTownHall.MAX_TIER
						var gh := town_hall()
						if gh != null:
							gh.wants = next_tier_cost()
						events.append({"type": "tier_up", "tier": tier, "pos": cell_center(gh.cell if gh != null else exit_cell)})
					var upto := mini(15, waves.size())
					for m in monsters:
						if m.wave < upto:
							m.hp = 0
					if waves_begin_tick < 0:
						waves_begin_tick = tick
					while wave_starts.size() < upto:
						var w: Dictionary = waves[wave_starts.size()]
						wave_starts.append(tick - w.interval * w.count - 1)
						spawned += w.count
						killed += w.count
				"allitems":  # fill the inventory with tower items
					inventory.clear()
					for it in SimItems.ORDER:
						if inventory.size() < INVENTORY_SIZE:
							inventory.append(it)
				"noammo":  # towers fire without ammo
					infinite_ammo = true
				"greedisgood":
					for item in [SimBuilding.Item.WOOD, SimBuilding.Item.STONE, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON,
							SimBuilding.Item.AETHER, SimBuilding.Item.AETHER_GLASS]:
						reserve[item] = 1000000
				var code:
					if code.begins_with("unlocktier") and code.trim_prefix("unlocktier").is_valid_int():
						var to := clampi(int(code.trim_prefix("unlocktier")), 1, SimTownHall.MAX_TIER)
						if to > tier:
							tier = to
							var th := town_hall()
							if th != null:
								th.wants = next_tier_cost()
							events.append({"type": "tier_up", "tier": tier, "pos": cell_center(th.cell if th != null else exit_cell)})
		"splitter_toggle":  # open or shut one of a splitter's outputs ("front", "left", "right")
			var sp: SimBuilding = buildings.get(cmd.cell)
			if sp is SimSplitter:
				sp.closed ^= 1 << SimSplitter.side_of(sp.dir, cmd.get("side", "front"))
		"pair":  # two Twinstones
			var one := buildings.get(cmd.cell) as SimTwinstone
			var other := buildings.get(cmd.with) as SimTwinstone
			if one != null and other != null:
				_pair(one, other)
		"place_fence":
			_build(cmd.cell, SimGrid.Cell.FENCE)
		"place_tower":
			_build(cmd.cell, SimGrid.Cell.TOWER)
		"remove":
			var c: Vector2i = cmd.cell
			if bridges.has(c):  # the raised belt goes first; the belt below stays
				take_down_bridge(c)
			else:
				take_down(c)
		_:
			push_warning("Unknown command: %s" % cmd)


func take_down_bridge(c: Vector2i) -> void:
	bridges.erase(c)
	_deposit(cost_of(SimGrid.Cell.BRIDGE))


## Demolishes what stands on the ground there.
func take_down(c: Vector2i) -> void:
	_refund_building(c)
	if buildings.get(c) is SimTwinstone:
		_part(buildings[c])
	var big := building_at(c) if grid.in_bounds(c) else null
	# A tower's item, or one waiting in an Item Forger, falls to the ground.
	var dropped: String = big.item if big is SimTower else (big.held if big is SimWorkshop else "")
	if big != null and big.footprint().size() > 1:
		for f in big.footprint():
			if not (big is SimPump and f != big.cell):  # a pump's wheel stands in water: the water stays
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
	if dropped != "":
		place_ground_item(big.cell, dropped)


## Builds a building that was demolished again, as it was: its level, ammo and recipe are kept. It costs
## what was given back for it, and takes its time to build. What it held besides is the player's already.
func put_back(b: SimBuilding, kind: int) -> bool:
	var price := _worth(b)
	var had: String = b.item if b is SimTower else (b.held if b is SimWorkshop else "")
	var lies_here: bool = had != "" and ground_items.get(b.cell, "") == had  # what fell from it
	if lies_here:
		ground_items.erase(b.cell)
	if not can_build(b.cell, kind, b.dir) or not can_pay(price) or (kind == SimGrid.Cell.BELT and belt_faces_belt(b.cell, b.dir)):
		if lies_here:
			ground_items[b.cell] = had
		return false
	_pay(price)
	if b is SimTower:
		b.item = had if lies_here else ""
		b.recompute()
		towers.append(b)
	elif b is SimStorehouse or b is SimTownHall:
		for item in b.stored:
			b.stored[item] = 0
		if b is SimTownHall:
			b.wants = next_tier_cost()
	elif b is SimAcademy:
		b.target = ""
	elif b is SimWorkshop:
		b.held = had if lies_here else ""
	buildings[b.cell] = b
	for f in b.footprint():
		if not (b is SimPump and f != b.cell):
			grid.set_cell(f, kind)
	_register_footprint(b)
	_start_construction(b, kind)
	_recompute_flow()
	_match_line_tiers(b.cell)
	return true


func put_back_bridge(br: SimBelt) -> bool:
	if not can_build(br.cell, SimGrid.Cell.BRIDGE, br.dir) or not can_afford(SimGrid.Cell.BRIDGE):
		return false
	_pay(cost_of(SimGrid.Cell.BRIDGE))
	bridges[br.cell] = br
	_start_construction(br, SimGrid.Cell.BRIDGE)
	_match_line_tiers(br.cell)
	return true


## A Wall hole becomes the belt that it was.
func open_hole(b: SimBelt) -> void:
	b.walled = false
	b.tier = b.paid
	grid.set_cell(b.cell, SimGrid.Cell.BELT)
	_deposit(cost_of(SimGrid.Cell.WALL_HOLE))
	_recompute_flow()


## Another belt in the place of this one: the old one is paid back.
func exchange_belt(b: SimBelt, to: int) -> bool:
	if not can_afford(SimGrid.Cell.BELT, "t%d" % to):
		return false
	_pay(cost_of(SimGrid.Cell.BELT, "t%d" % to))
	_deposit(cost_of(SimGrid.Cell.BELT, "t%d" % b.paid))
	b.tier = to
	b.paid = to
	return true


## What was paid for a belt, and for the gap in the wall that it runs through.
func _belt_worth(b: SimBelt) -> Dictionary:
	var worth := cost_of(SimGrid.Cell.BELT, "t%d" % b.paid).duplicate()
	if b.walled:
		_add_cost(worth, cost_of(SimGrid.Cell.WALL_HOLE))
	return worth


## Does the belt start at src (a mine or a splitter, which hand items to any side)? Only
## then may src put items on it: the belt runs away from src (src is behind it), or it is
## the first piece of a line that curves away from src (nothing else feeds it). A belt that
## only runs past src gets nothing.
func belt_starts_at(belt: SimBelt, src: Vector2i) -> bool:
	if belt.elevated or src == belt.front():
		return false
	if src == belt.back():
		return true
	var side := belt.cell + (belt.cell - src)  # the opposite side
	return not _feeds_belt(belt.back(), belt.cell) and not _feeds_belt(side, belt.cell)


func _feeds_belt(from: Vector2i, into: Vector2i) -> bool:
	var up: SimBelt = bridges.get(from)
	if up != null and up.front() == into and not bridges.has(into):
		return true  # a raised belt comes down there
	var b: SimBuilding = building_at(from)
	if b == null or b is SimTower:
		return false
	if b is SimMiner or b is SimSplitter:
		return true
	return gives_out(b) if b is SimTwinstone else b.front() == into and not climbs(b)


## Does a belt on the ground lead up onto a bridge, and not to what is under that?
func climbs(b: SimBuilding) -> bool:
	return b is SimBelt and not b.elevated and bridges.has(b.front()) and _lead(b) == bridges[b.front()]


## Does a raised belt end in the air, with nothing before it?
func ends_in_air(br: SimBelt) -> bool:
	return br != null and not bridges.has(br.front()) and building_at(br.front()) == null


## What a belt hands its goods to, or null. Lines that cross never mix:
## - a raised belt goes on along the raised belt in front, also round a corner; where that one belongs to a
##   line of its own it comes down. It comes down onto a belt that leads on from there, not onto one that
##   another line already runs along;
## - a ground belt climbs onto a raised belt that leads on from it, straight or round a corner, but
##   not from under a bridge;
## - onto a line that runs across, a raised belt comes down only if both carry the same goods.
func next_of(b: SimBelt) -> SimBuilding:
	var to := _lead(b)
	if to == null and b.elevated:
		var on := buildings.get(b.front()) as SimBelt
		if on != null and on.front() != b.cell and _known(b.id, -1, func() -> bool: return _same_goods(b, on)):
			return on
	return to


## A belt that ends at the side of a line already running there: its goods get on if the line carries the
## same, or leads to something that takes them. Otherwise they would only stop the line, so they wait.
func may_join(b: SimBelt, to: SimBuilding, item: int) -> bool:
	var on := to as SimBelt
	if on == null or on.elevated or on.dir == b.dir or b.elevated or not _feeds_belt(on.back(), on.cell):
		return true
	return _known(b.id, item, func() -> bool: return item in goods_of(on) or _leads_to_taker(on, item))


## What the lines lead to is worked out once, until something is built, turned or taken away.
var _lines_known := {}


func _known(id: int, item: int, find: Callable) -> bool:
	var key := Vector2i(id, item)
	if not _lines_known.has(key):
		_lines_known[key] = find.call()
	return _lines_known[key]


func _same_goods(a: SimBelt, b: SimBelt) -> bool:
	var of_a := goods_of(a)
	var of_b := goods_of(b)
	return not of_a.is_empty() and of_a.size() == of_b.size() and of_a.all(func(item: int) -> bool: return item in of_b)


## The goods that a line brings to this belt, from where it begins: what comes onto it from the side on
## the way does not count.
func goods_of(belt: SimBelt) -> Array[int]:
	var goods: Array[int] = []
	var seen := {}
	var todo: Array[SimBuilding] = [belt]
	while not todo.is_empty():
		var b: SimBuilding = todo.pop_back()
		if b == null or seen.has(b):
			continue
		seen[b] = true
		if b is SimMiner:
			goods.append(b.item)
		elif b is SimFactory:
			if b.get_recipe().has("out"):
				goods.append(b.get_recipe().out)
		elif b is SimBelt:
			todo.append(_before(b))
		elif b is SimSplitter or b is SimStorehouse or b is SimTwinstone:
			var at: SimBuilding = buildings.get(b.twin) if b is SimTwinstone else b
			if at != null:
				for cell in at.footprint():
					for d in SimBuilding.DIRS:
						for from: SimBuilding in [bridges.get(cell + d), building_at(cell + d)]:
							if from is SimMiner or (from != null and from != at and from.front() == cell):
								todo.append(from)
	return goods


## What brings a belt its goods: what is straight behind it before what comes from a side.
func _before(belt: SimBelt) -> SimBuilding:
	for turn in [2, 3, 1]:
		var at: Vector2i = belt.cell + SimBuilding.DIRS[(belt.dir + turn) % 4]
		for b: SimBelt in [bridges.get(at), buildings.get(at) as SimBelt]:
			if b != null and _lead(b) == belt:
				return b
		var other := building_at(at)
		if not belt.elevated and other != null and not other is SimBelt and _feeds_belt(at, belt.cell):
			return other
	return null


func _leads_to_taker(belt: SimBelt, item: int) -> bool:
	var seen := {}
	var todo: Array[SimBuilding] = [belt]
	while not todo.is_empty():
		var b: SimBuilding = todo.pop_back()
		if b == null or seen.has(b):
			continue
		seen[b] = true
		for to in SimTwinstone.takers(self, b):
			if to is SimBelt or to is SimSplitter:
				todo.append(to)
			elif to is SimTwinstone:
				todo.append(buildings.get(to.twin))
			elif _wants(to, item):
				return true
	return false


## Is that something the building uses at all, full or not?
func _wants(b: SimBuilding, item: int) -> bool:
	if b is SimTower:
		return item in [b.ammo_item, b.special_item(), b.aether_item()]
	if b is SimFactory:
		return b.get_recipe().get("inputs", {}).has(item)
	if b is SimStorehouse:
		return item in SimStorehouse.ACCEPTS
	if b is SimTownHall:
		return item in SimTownHall.ACCEPTS
	if b is SimPortal:
		return item == SimBuilding.Item.AETHER_ENERGY
	return b is SimLifeTree


## Where the way itself leads, whatever the goods.
func _lead(b: SimBelt) -> SimBuilding:
	var f := b.front()
	var up: SimBelt = bridges.get(f)
	var below := building_at(f)
	var on := below as SimBelt
	if up != null and up.front() != b.cell and (b.elevated or not bridges.has(b.cell)):
		var climbs := not _stays_below(b, below, up) if up.dir == b.dir else not (on != null and on.dir == b.dir) and not carries_on(up)
		if (up.dir == b.dir or not carries_on(up)) if b.elevated else climbs:
			return up
	if on != null and on.dir != b.dir and b.elevated and not belt_starts_at(on, b.cell):
		return null
	return below


## A line on the ground that runs on under a raised one that turns its way just here: each keeps to its own.
## Where the ground line ends there, at a wall or a splitter, the bridge is for the one that it was built after.
func _stays_below(b: SimBelt, on: SimBuilding, up: SimBelt) -> bool:
	if on is SimBelt and on.dir != b.dir:
		return false
	for turn in [1, 3]:
		var at: Vector2i = up.cell + SimBuilding.DIRS[(up.dir + turn) % 4]
		var raised: SimBelt = bridges.get(at)
		var from: SimBelt = raised if raised != null else buildings.get(at) as SimBelt
		if from != null and from.front() == up.cell and (on is SimBelt or (from.id < up.id and (from == raised or (on is SimSplitter and from.id > b.id)))):
			return true
	return false


## Does a line come into this raised belt from straight behind?
func carries_on(up: SimBelt) -> bool:
	var before: SimBelt = bridges.get(up.back())
	var ground := buildings.get(up.back()) as SimBelt
	return (before != null and before.front() == up.cell) \
		or (ground != null and ground.dir == up.dir and before == null and not _stays_below(ground, buildings.get(up.cell), up))


## The belts of a line, raised ones too, in the order the goods go: from where it begins, or another
## joins it, on to where it ends. at_bridge: beginning with the raised belt on that tile.
func belt_line(c: Vector2i, at_bridge := false) -> Array[SimBelt]:
	var start: SimBelt = bridges.get(c) if at_bridge else buildings.get(c) as SimBelt
	var line: Array[SimBelt] = []
	if start == null:
		return line
	line.append(start)
	var seen := {start: true}
	var cur := start
	while true:  # with the stream
		cur = next_of(cur) as SimBelt
		if cur == null or seen.has(cur):
			break
		seen[cur] = true
		line.append(cur)
	cur = start
	while cur != null:  # against it: the one that comes from straight behind before one from the side
		var before: SimBelt = null
		for turn in [2, 3, 1]:
			var at: Vector2i = cur.cell + SimBuilding.DIRS[(cur.dir + turn) % 4]
			for b: SimBelt in [bridges.get(at), buildings.get(at) as SimBelt]:
				if before == null and b != null and not seen.has(b) and next_of(b) == cur:
					before = b
		if before != null:
			seen[before] = true
			line.push_front(before)
		cur = before
	return line


## Would a belt at c pointing in dir face a belt that points straight back at c?
func belt_faces_belt(c: Vector2i, dir: int) -> bool:
	var ahead := c + SimBuilding.DIRS[posmod(dir, 4)]
	var other: SimBuilding = buildings.get(ahead)
	if bridges.has(ahead) and bridges[ahead].dir == posmod(dir, 4) and not bridges.has(c):
		return false  # it climbs the bridge, over the other one
	return other is SimBelt and other.front() == c


func _build(c: Vector2i, kind: int, dir: int = 0, tower_type: String = "arrow") -> void:
	if kind == SimGrid.Cell.BRIDGE:
		if can_build(c, kind, dir) and can_afford(kind):
			_pay(cost_of(kind))
			var br := SimBelt.new(_new_id(), c, posmod(dir, 4))
			br.elevated = true
			bridges[c] = br
			_start_construction(br, kind)
			_match_line_tiers(c)
		return
	# A splitter can go straight onto a belt: it takes the belt's place, direction and item.
	if kind == SimGrid.Cell.SPLITTER and buildings.get(c) is SimBelt:
		if not can_build(c, kind, dir):
			return
		var old: SimBelt = buildings[c]
		_deposit(_belt_worth(old))
		var sp := SimSplitter.new(_new_id(), c, posmod(dir, 4))  # the player may have turned it
		sp.item = old.item
		sp.from_side = (old.dir + 2) % 4
		for d in 4:  # on a curve the item came in from the side that feeds the belt
			var feeder: SimBuilding = building_at(c + SimBuilding.DIRS[d])
			if feeder is SimBelt and feeder.front() == c:
				sp.from_side = d
				break
		sp.progress = SimWorld.UNIT / 2
		buildings[c] = sp
		grid.set_cell(c, kind)
		_start_construction(sp, kind)
		_recompute_flow()
		return
	# A Wall hole built on a wall: the wall gets an opening with a belt through it. The tile
	# blocks the monsters as before; the wall's stone comes back.
	if kind == SimGrid.Cell.WALL_HOLE and grid.in_bounds(c) and grid.get_cell(c) == SimGrid.Cell.FENCE and buildings.get(c) == null:
		if not can_afford(kind):
			return
		_pay(cost_of(kind))
		_deposit(cost_of(SimGrid.Cell.FENCE))
		grid.set_cell(c, kind)
		var wh := SimBelt.new(_new_id(), c, posmod(dir, 4))
		wh.walled = true
		buildings[c] = wh
		_register_footprint(wh)
		_start_construction(wh, kind)
		_match_line_tiers(c)
		return
	# A wall (or a Wall hole) built on a belt makes that belt a Wall hole.
	if kind in [SimGrid.Cell.WALL_HOLE, SimGrid.Cell.FENCE] and buildings.get(c) is SimBelt:
		if can_build(c, SimGrid.Cell.WALL_HOLE) and can_afford(SimGrid.Cell.WALL_HOLE):
			_pay(cost_of(SimGrid.Cell.WALL_HOLE))
			(buildings[c] as SimBelt).walled = true
			grid.set_cell(c, SimGrid.Cell.WALL_HOLE)
			_match_line_tiers(c)
			fences_built += 1
			_recompute_flow()
		return
	var belt_tier := clampi(int(tower_type.substr(1)), 1, 3) if kind == SimGrid.Cell.BELT and tower_type.begins_with("t") else 1
	if belt_tier > tier or (belt_tier == 3 and tier < 4):  # Mk3 runs on aether: Town Hall tier 4
		return  # tier-2 belts need Town Hall tier 2, tier-3 belts tier 3
	# A faster belt can be laid over a slower one: it takes its place and keeps its item.
	var old_belt: SimBuilding = buildings.get(c)
	if kind == SimGrid.Cell.BELT and old_belt is SimBelt and old_belt.tier < belt_tier:
		if not can_afford(kind, tower_type):
			return
		_pay(cost_of(kind, tower_type))
		_deposit(cost_of(kind, "t%d" % old_belt.paid))  # the slower one is paid back
		old_belt.tier = belt_tier
		old_belt.paid = belt_tier
		old_belt.dir = posmod(dir, 4)
		_match_line_tiers(c)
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
	# Building lights up the land around it: buildings a lot, belts, pipes and walls a little.
	reveal_around(c, 4 if kind in [SimGrid.Cell.BELT, SimGrid.Cell.PIPE, SimGrid.Cell.FENCE] else REVEAL_RADIUS)
	_pay(cost_of(kind, tower_type))
	grid.set_cell(c, kind)
	var b: SimBuilding = null
	match kind:
		SimGrid.Cell.TOWER:
			var t := SimTower.new(_new_id(), c, dir, tower_type)
			t.boons = boons
			t.recompute()
			towers.append(t)
			b = t
		SimGrid.Cell.BELT:
			var bl := SimBelt.new(_new_id(), c, dir)
			bl.tier = belt_tier
			bl.paid = belt_tier
			b = bl
		SimGrid.Cell.WALL_HOLE:  # a wooden belt through a gap in a wall
			var wh := SimBelt.new(_new_id(), c, dir)
			wh.walled = true
			b = wh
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
		SimGrid.Cell.SMELTER:
			b = SimSmelter.new(_new_id(), c, dir)
		SimGrid.Cell.ACADEMY:
			b = SimAcademy.new(_new_id(), c, dir)
		SimGrid.Cell.PUMP:
			b = SimPump.new(_new_id(), c, dir)
		SimGrid.Cell.PIPE:
			b = SimPipe.new(_new_id(), c, dir)
		SimGrid.Cell.LIFE_TREE:
			b = SimLifeTree.new(_new_id(), c, dir)
		SimGrid.Cell.PORTAL:
			b = SimPortal.new(_new_id(), c, 0)  # nor this one: it looks the same from every side
		SimGrid.Cell.TWINSTONE:
			b = SimTwinstone.new(_new_id(), c, 0)
	if b != null:
		var lone := lone_twinstone() if b is SimTwinstone else null
		buildings[c] = b
		for f in b.footprint():
			if not (b is SimPump and f != c):  # the pump's wheel tile stays water
				grid.set_cell(f, kind)

		_register_footprint(b)
		_start_construction(b, kind)
		if lone != null:
			_pair(lone, b)
	_recompute_flow()
	_match_line_tiers(c)


## A Wall hole's belt and a bridge take the tier of the belt that runs into them, so a Mk2 or
## Mk3 line stays as fast through a wall and over other lines. Checks the tiles at and around c.
func _match_line_tiers(c: Vector2i) -> void:
	for d in 5:
		var at: Vector2i = c if d == 4 else c + SimBuilding.DIRS[d]
		var hole := buildings.get(at) as SimBelt
		if hole != null and hole.walled:
			_follow_line(hole, buildings.get(hole.back()) as SimBelt)
		var bridge: SimBelt = bridges.get(at)
		if bridge != null:
			for turn in [2, 3, 1]:  # what comes onto it, from straight behind or round a corner
				var from: Vector2i = at + SimBuilding.DIRS[(bridge.dir + turn) % 4]
				var before: SimBelt = bridges.get(from)
				if before == null or next_of(before) != bridge:
					before = buildings.get(from) as SimBelt
				if before != null and next_of(before) == bridge:
					_follow_line(bridge, before)
					break


func _follow_line(belt: SimBelt, feeder: SimBelt) -> void:
	if feeder != null and feeder.front() == belt.cell and feeder.tier != belt.tier:
		belt.tier = feeder.tier
		_match_line_tiers(belt.front())  # a thick wall or a long bridge: the next one follows too


func _tick_buildings() -> void:
	for b in buildings.values():
		if b.construction > 0:
			b.construction -= 1
			if b.construction == 0:
				events.append({"type": "built", "pos": cell_center(b.cell)})
				if b is SimPump or b is SimPipe:
					_recompute_water()
			continue
		b.tick(self)
	for br in bridges.values():
		if br.construction > 0:
			br.construction -= 1
			continue
		br.tick(self)
	_finish_research()


func _finish_research() -> void:
	var ac := academy()
	if ac == null or ac.target == "" or ac.construction > 0:
		return
	ac.left -= 1
	if ac.left > 0:
		return
	var node := ac.target
	ac.target = ""
	learn(node)
	events.append({"type": "research_done", "node": node, "pos": cell_center(ac.cell)})


## From now on a node of the academy's net is known (one level more of it).
func learn(node: String) -> void:
	research[node] = research.get(node, 0) + 1
	boons.clear()  # the towers all hold this same one
	boons.merge(SimAcademy.boons(research))
	lives += SimAcademy.NODES[node].gives.get("life", 0)
	for t in towers:
		t.recompute()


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
	_came_from.clear()
	for way in _roads_in(flow):
		var from := {}
		var before: Vector2i = gates[_came_from.size()]
		for c: Vector2i in way:
			from[c] = before
			before = c
		_came_from.append(from)
	_recompute_water()


func _next_to_water(c: Vector2i) -> bool:
	for d in SimBuilding.DIRS:
		if grid.get_cell(c + d) == SimGrid.Cell.WATER:
			return true
	return false


## Water flows from every finished pump through the finished pipes joined to it. Buildings
## next to a pipe or pump with water work 50 % faster (SimBuilding.watered).
func _recompute_water() -> void:
	water = {}
	var todo: Array[Vector2i] = []
	for b in buildings.values():
		if b is SimPump and b.construction <= 0:
			# Water leaves through the pump's one outlet: the land side, away from the wheel.
			var outlet: Vector2i = (b as SimPump).outlet()
			if buildings.get(outlet) is SimPipe and buildings[outlet].construction <= 0:
				water[outlet] = true
				todo.append(outlet)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in SimBuilding.DIRS:
			var n: Vector2i = c + d
			var nb: SimBuilding = buildings.get(n)
			if not water.has(n) and nb is SimPipe and nb.construction <= 0:
				water[n] = true
				todo.append(n)
	for b in buildings.values():
		var wet := false
		if not (b is SimPipe or b is SimPump):
			for f in b.footprint():
				for d in SimBuilding.DIRS:
					if water.has(f + d):
						wet = true
		b.watered = wet


## Where an item lies, by kind of holder: "tower", "factory" (an Item Forger) or "ground".
func item_at(where: String, c: Vector2i) -> String:
	match where:
		"tower":
			var t := buildings.get(c) as SimTower
			return t.item if t != null else ""
		"factory":
			var f := building_at(c) as SimWorkshop
			return f.held if f != null else ""
		"ground":
			return ground_items.get(c, "")
		"inventory":
			return inventory[c.x] if c.x >= 0 and c.x < inventory.size() else ""
	return ""


func _put_item(where: String, c: Vector2i, item: String) -> void:
	match where:
		"tower":
			var t := buildings.get(c) as SimTower
			t.item = item
			t.recompute()
		"factory":
			(building_at(c) as SimWorkshop).held = item
		"ground":
			if item == "":
				ground_items.erase(c)
			else:
				ground_items[c] = item
		"inventory":
			if item == "":
				inventory.remove_at(c.x)
			elif c.x < inventory.size():
				inventory[c.x] = item
			else:
				inventory.append(item)


## Can an item be put down here? Only on open ground with nothing else lying there.
func can_drop_item_at(c: Vector2i) -> bool:
	return grid.in_bounds(c) and grid.get_cell(c) == SimGrid.Cell.EMPTY and not ground_items.has(c) \
		and grid.get_resource(c) == SimGrid.Ore.NONE


## Moves an item from a tower, Item Forger or the ground onto a tower or the ground.
## A tower can carry one item: one that is already there swaps places with the new one.
func _move_item(from: String, from_cell: Vector2i, to: String, to_cell: Vector2i) -> void:
	var item := item_at(from, from_cell)
	if item == "" or (wave_running() and (from == "tower" or (to == "tower" and item_at(to, to_cell) != ""))):
		return  # what a tower carries stays there while the monsters come
	if to == "tower":
		var t := buildings.get(to_cell) as SimTower
		if t == null or t.construction > 0 or t.ammo_item == SimBuilding.Item.NONE or (from == "tower" and from_cell == to_cell):
			return
		var old := t.item
		_put_item(from, from_cell, old)
		_put_item("tower", to_cell, item)
		events.append({"type": "equip", "item": item, "pos": cell_center(to_cell)})
	elif to == "ground":
		if not can_drop_item_at(to_cell):
			return
		_put_item(from, from_cell, "")
		_put_item("ground", to_cell, item)
	elif to == "inventory":
		if from == "inventory" or inventory.size() >= INVENTORY_SIZE:
			return
		_put_item(from, from_cell, "")
		inventory.append(item)
		events.append({"type": "pickup", "item": item})


## Lays an item on the ground at c, or on the nearest free tile around it.
func place_ground_item(c: Vector2i, item: String) -> void:
	for r in maxi(grid.width, grid.height):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if grid.in_bounds(n) and not ground_items.has(n) and not grid.is_terrain(n) \
						and (grid.get_cell(n) == SimGrid.Cell.EMPTY or grid.is_walkable(n)) and not buildings.has(n):
					ground_items[n] = item
					return


func _spawn_waves() -> void:
	var due := next_wave_due()
	if due >= 0 and tick >= due:
		_start_next_wave()
	for i in wave_starts.size():
		var t := tick - wave_starts[i]
		var w: Dictionary = waves[i]
		if t % w.interval == 0 and t / w.interval < w.count:
			var n: int = t / w.interval
			var healer := SimWaves.is_healer(w, n)
			var hp := SimWaves.health(w.hp, i, difficulty)
			var gate := SimWaves.gate_of(i, n) if gates.size() > 1 else 0
			var m := SimMonster.new(_new_id(), gates[gate], w.speed, hp * SimTraits.HEALER_HP / 100 if healer else hp)
			m.wave = i
			m.gate = gate
			m.healer = healer
			m.boss = w.get("boss", false)
			m.traits = SimWaves.traits_of(w, healer, false)
			monsters.append(m)
			spawned += 1


func _check_result() -> void:
	if lives <= 0:
		result = Result.LOST
	elif not endless and not waves.is_empty() and spawned == total_monsters() and monsters.is_empty():
		result = Result.WON


func _move_monsters() -> void:
	var survivors: Array[SimMonster] = []
	for m in monsters:
		m.prev_pos = m.pos
		if m.burn_ticks > 0:
			m.burn_ticks -= 1
		elif m.traits.has("regen") and m.hp > 0 and m.hp < m.max_hp and (tick + m.id) % SimTraits.REGEN_EVERY == 0:
			var heal := SimTraits.REGEN_PERMILLE_BOSS if m.boss else SimTraits.REGEN_PERMILLE
			m.hp = mini(m.hp + maxi(m.max_hp * heal / 1000, 1), m.max_hp)
		if m.wash > 0:
			_wash_back(m)
			survivors.append(m)
			continue
		if m.stun_ticks > 0:  # stunned: stands still for now
			m.stun_ticks -= 1
			survivors.append(m)
			continue
		if m.soak_ticks > 0:
			m.soak_ticks -= 1
		if m.slow_ticks > 0:
			m.slow_ticks -= 1
			m.progress += m.speed * (100 - m.slow_pct) / 100
		else:
			m.progress += m.speed
		var done := false
		while m.progress >= m.segment_length():
			m.progress -= m.segment_length()
			m.from_cell = m.target
			_trample(m.target)
			if m.target == exit_cell:
				done = true
				break
			if _send_back(m):
				break
			var nxt := _step_from(m.target, m.gate)
			if nxt == m.target:
				m.progress = 0
				break  # should not happen: the fence rule guarantees a path
			m.target = nxt
		m.update_pos()
		if done:
			leaked += 1
			var cost: int = waves[m.wave].get("lives", 1) if m.boss else 1  # a boss costs more
			lives = maxi(lives - cost, 0)
			events.append({"type": "leak", "pos": m.pos, "id": m.id, "lives": cost})
		else:
			survivors.append(m)
	monsters = survivors


## The Portal: a monster that steps into it while it is open is back at the start of the road,
## with the wounds it has. The young run over it: it waits for a whole one.
func _send_back(m: SimMonster) -> bool:
	var p := buildings.get(m.target) as SimPortal
	if p == null or not p.open or m.sent_back or m.young:
		return false
	p.close(wave_starts.size())
	m.sent_back = true
	m.washed_at = 0
	m.from_cell = gates[m.gate]
	m.target = m.from_cell
	m.progress = 0
	m.pos = cell_center(m.from_cell)
	m.prev_pos = m.pos
	events.append({"type": "sent_back", "pos": cell_center(p.cell), "to": m.pos, "id": m.id})
	return true


const WASH_SPEED := 110   ## units a tick at which a jet carries monsters back
const WASH_AGAIN := 3500  ## it carries one back again only when it has got this much further than it was then


## The Water Cannon's jet carries a monster back the way it came.
func _wash_back(m: SimMonster) -> void:
	var far := mini(m.wash, WASH_SPEED)
	m.wash -= far
	m.progress -= far
	while m.progress < 0:
		var from := _step_before(m.from_cell, m.gate)
		if from == m.from_cell:  # the start of the road, or a wall has come in between
			m.progress = 0
			m.wash = 0
			break
		m.target = m.from_cell
		m.from_cell = from
		m.progress += m.segment_length()
	m.update_pos()


## For the road from every gate, in its order: tile -> the tile the monsters come from to it (the
## first one: itself).
var _came_from: Array[Dictionary] = [{}]


func _step_before(c: Vector2i, gate: int) -> Vector2i:
	if _came_from[gate].has(c):
		return _came_from[gate][c]
	for d in SimFlowField.DIRS:  # off the road, since that was moved: any tile that leads here
		if grid.is_walkable(c + d) and _step_from(c + d, gate) == c:
			return c + d
	return c


## Can a jet carry it back? Not one that is Immune, and never twice over the same stretch: any
## number of Water Cannons only delay a monster.
func _can_wash(m: SimMonster) -> bool:
	return m.hp > 0 and m.wash == 0 and not m.traits.has("immune") \
		and (m.washed_at == 0 or remaining_distance(m) <= m.washed_at - WASH_AGAIN)


## Has a jet something to do there? The plain Water Cannon only with those it can carry back.
func _jet_takes(t: SimTower, m: SimMonster) -> bool:
	return m.hp > 0 and (t.type != "water" or _can_wash(m))


## The monster a Water Cannon's jet would strike now: of those it can do something to, the one its
## priority asks for. Null if there is none.
func wash_target(t: SimTower) -> SimMonster:
	var origin := cell_center(t.cell)
	var r2 := t.range_units * t.range_units
	var first: SimMonster = null
	var least := 1 << 60
	for m in monsters:
		var d := m.pos - origin
		if d.x * d.x + d.y * d.y <= r2 and m.visible() and _jet_takes(t, m):
			var left := _turn_of(m, t.aim, d.x * d.x + d.y * d.y)
			if left < least:
				least = left
				first = m
	return first


## Its jet strikes that one, and those close round it.
func _spray(t: SimTower) -> void:
	var first := wash_target(t)
	if first == null:
		return
	t.cooldown = t.cooldown_ticks
	t.attacks += 1
	for m in monsters:
		var d := m.pos - first.pos
		if m.hp <= 0 or d.x * d.x + d.y * d.y > t.splash * t.splash:
			continue
		if t.soak_ticks > 0:
			m.soak_ticks = t.soak_ticks
			m.soak_pct = t.soak_pct
		if t.damage > 0:
			_damage(m, t.shot_damage(), t.id)
		if _can_wash(m):
			m.washed_at = remaining_distance(m)
			m.wash = t.wash / 2 if m.boss or m.traits.has("armored") else t.wash
	events.append({"type": "shot", "pos": cell_center(t.cell), "tower": t.type})
	events.append({"type": "jet", "pos": cell_center(t.cell), "id": first.id, "tower": t.type})


## Aura Towers boost the towers within their range. Recomputed twice a second; a tower's
## stats are only rebuilt when its boosts change. Boosts from several auras add up.
func _apply_auras() -> void:
	if tick % 15 != 0:
		return
	var auras: Array[SimTower] = []
	for t in towers:
		if t.is_aura() and t.construction <= 0 and t.silent <= 0:
			auras.append(t)
	for t in towers:
		var want := {}
		if not t.is_aura():
			var p := cell_center(t.cell)
			for a in auras:
				var d := cell_center(a.cell) - p
				if d.x * d.x + d.y * d.y <= a.range_units * a.range_units:
					want[a.aura_focus] = want.get(a.aura_focus, 0) + SimTower.AURA_PCT[a.aura_focus]
		if want != t.boost:
			t.boost = want
			t.recompute()


## Turns the fog on: only the land along the monsters' path (and its ends) starts out seen.
func enable_fog() -> void:
	fog = true
	revealed.resize(grid.width * grid.height)
	revealed.fill(0)
	for c in flow.path_from(spawn_cell):
		reveal_around(c, 3)
	reveal_around(spawn_cell, 5)
	reveal_around(exit_cell, 5)
	# The first quests need wood and stone: the nearest node of each starts out seen.
	var path := flow.path_from(spawn_cell)
	for ore in [SimGrid.Ore.WOOD, SimGrid.Ore.STONE]:
		var best := Vector2i(-1, -1)
		var best_d := 1 << 30
		for y in grid.height:
			for x in grid.width:
				var c := Vector2i(x, y)
				if grid.get_resource(c) != ore:
					continue
				for p in path:
					var d := (p - c).length_squared()
					if d < best_d:
						best_d = d
						best = c
		if best.x >= 0:
			reveal_around(best, 3)


## Lifts the fog off the nearest node of an ore (and a little round it).
func _reveal_nearest_ore(from: Vector2i, ore: int) -> void:
	var best := Vector2i(-1, -1)
	var best_d := 1 << 30
	for y in grid.height:
		for x in grid.width:
			var c := Vector2i(x, y)
			if grid.get_resource(c) == ore:
				var d := (c - from).length_squared()
				if d < best_d:
					best_d = d
					best = c
	if best.x >= 0:
		reveal_around(best, 3)


func reveal_around(c: Vector2i, r: int) -> void:
	if not fog:
		return
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var p := c + Vector2i(dx, dy)
			if dx * dx + dy * dy <= r * r + 1 and grid.in_bounds(p) and revealed[p.y * grid.width + p.x] == 0:
				revealed[p.y * grid.width + p.x] = 1
				reveal_version += 1


## Within FOG_REACH tiles of land that has been seen: you may build there, into the fog.
const FOG_REACH := 2


func near_revealed(c: Vector2i) -> bool:
	if not fog:
		return true
	for dy in range(-FOG_REACH, FOG_REACH + 1):
		for dx in range(-FOG_REACH, FOG_REACH + 1):
			if is_revealed(c + Vector2i(dx, dy)):
				return true
	return false


func is_revealed(c: Vector2i) -> bool:
	return not fog or (grid.in_bounds(c) and revealed[c.y * grid.width + c.x] == 1)


## Monsters smash the belts they walk over on the ground (a bridge's raised belt is out of reach).
func _trample(c: Vector2i) -> void:
	var b: SimBuilding = buildings.get(c)
	if b is SimBelt and not (b as SimBelt).elevated:
		buildings.erase(c)
		_lines_known.clear()
		grid.set_cell(c, SimGrid.Cell.EMPTY)
		events.append({"type": "belt_broken", "pos": cell_center(c)})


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
				events.append({"type": "splash", "pos": p.pos, "radius": p.splash, "shot": p.id})
			else:
				_damage(target, p.damage, p.source_id)
				events.append({"type": "hit", "pos": target.pos, "crit": p.crit, "electric": p.electric, "shot": p.id})
				# Stun Hammer: a chance to stun a monster that is walking (never one already stunned).
				if p.stun and target.hp > 0 and target.stun_ticks <= 0 and _can_slow(target, p.source_id) and _roll(p.source_id, p.id) < SimItems.STUN_CHANCE:
					target.stun_ticks = SimItems.STUN_TICKS
					events.append({"type": "stun", "pos": target.pos, "id": target.id})
			if p.bounces > 0:  # Ricochet Stone: on to the nearest other monster
				var nxt := _nearest_monster(p.pos, SimItems.BOUNCE_RANGE, {target.id: true})
				if nxt != null:
					var hop := SimProjectile.new(_new_id(), p.pos, nxt.id, p.damage * SimItems.BOUNCE_PCT / 100, p.speed)
					hop.splash = p.splash
					hop.source_id = p.source_id
					hop.magic = p.magic
					hop.electric = p.electric
					hop.bounces = p.bounces - 1
					flying.append(hop)
			continue
		p.pos += delta * p.speed / dist
		flying.append(p)
	projectiles = flying


func _fire_towers() -> void:
	for t in towers:
		t.count_arrivals(tick)
		if t.silent > 0:
			t.silent -= 1
			continue
		if SimItems.is_spell(t.item):
			_cast_spell(t)
		if t.cooldown > 0:
			t.cooldown -= 1
			continue
		if not t.has_ammo() and not infinite_ammo:
			_go_hungry(t)
			continue
		if t.wash > 0:
			if t.construction <= 0:
				_spray(t)
			continue
		if t.ammo_item == SimBuilding.Item.NONE or t.construction > 0:
			continue  # a plain tower that has not been given a role yet
		var origin := cell_center(t.cell)
		var targets := _targets_in_range(origin, t.range_units, t.targets(), t.aim, t.min_range)
		if targets.is_empty():
			continue
		events.append({"type": "shot", "pos": origin, "tower": t.type})
		# Bursts (Volley): a few quick shots burst_gap ticks apart, then the full cooldown.
		t.burst_left += 1
		if t.burst_left < t.burst:
			t.cooldown = t.burst_gap
		else:
			t.burst_left = 0
			t.cooldown = t.cooldown_ticks
		t.fought += t.cooldown + 1

		t.attacks += 1
		# One attack is paid once; a volley (several boulders) or multishot comes with it.
		var kind := 2 if t.aether_ammo > 0 else (1 if t.special_ammo > 0 else 0)
		if not infinite_ammo:
			kind = t.use_ammo()
		if t.pulse:  # Slow Tower: every monster in range walks slower for a while
			var r2 := t.range_units * t.range_units
			var pulse_dmg := t.hit_with(kind) if t.damage > 0 else 0
			for m in monsters:
				var d := m.pos - origin
				if m.hp > 0 and d.x * d.x + d.y * d.y <= r2:
					if _can_slow(m, t.id):
						m.slow_ticks = t.slow_ticks
						m.slow_pct = t.slow_pct
					if pulse_dmg > 0:  # Tremor Tower: the pulse also hurts
						_damage(m, pulse_dmg, t.id)
			events.append({"type": "pulse", "pos": origin, "radius": t.range_units, "tower": t.type})
			continue
		var dmg := t.hit_with(kind)
		if t.chain > 0 and t.type == "storm":  # Storm Tower: a tornado along the ground
			_tornado(origin, targets[0], t.chain, dmg, t.id)
			continue
		if t.chain > 0:  # Tempest and Thunder Spire: chained beams and lightning
			_zap(origin, targets[0], t.chain, dmg, t.id)
			continue
		var n := 0
		for target in targets:
			for v in t.volley:
				n += 1
				var shot_dmg := dmg
				var crit: bool = t.item == "crit" and _roll(t.id, n) < SimItems.CRIT_CHANCE
				if crit:
					shot_dmg *= SimItems.CRIT_MULT
				var shot := SimProjectile.new(_new_id(), origin, target.id, shot_dmg, t.projectile_speed)
				shot.splash = t.splash
				shot.source_id = t.id
				shot.magic = kind
				shot.crit = crit
				shot.electric = t.item == "storm"
				shot.stun = t.item == "stun"
				shot.bounces = SimItems.BOUNCES if t.item == "bounce" else 0
				shot.spread = v  # the boulders of a volley land a little apart
				projectiles.append(shot)
		if t.item == "storm" and t.attacks % SimItems.STORM_EVERY == 0:
			_zap(origin, targets[0], SimItems.STORM_TARGETS, maxi(t.shot_damage() * 2, 120), t.id, true)


const HUNGER_EVERY := 6  ## ticks between two looks at a tower without ammo


## Ready to fire but without ammo (or water): how long it lets monsters pass (see hungry_towers).
func _go_hungry(t: SimTower) -> void:
	if (tick + t.id) % HUNGER_EVERY != 0 or t.construction > 0 or (t.ammo_item == SimBuilding.Item.NONE and t.wash == 0):
		return
	var origin := cell_center(t.cell)
	var r2 := t.range_units * t.range_units
	var min2 := t.min_range * t.min_range
	var detects := SimTraits.tower_has(t.type, "detect")  # it would see them if it were loaded
	for m in monsters:
		var d := m.pos - origin
		var dd := d.x * d.x + d.y * d.y
		if m.hp > 0 and dd <= r2 and dd >= min2 and (detects or m.visible()) and (t.wash == 0 or _jet_takes(t, m)):
			t.hungry += HUNGER_EVERY
			return


## What is left out of the report: a tower that only missed a beat, or little of all the time it fought.
const HUNGRY_TICKS := 60
const HUNGRY_PART := 10  ## one tenth


## Between two waves: the towers that lacked ammo in the last one while they had something to shoot
## at, the worst first. How long: SimTower.hungry.
func hungry_towers() -> Array[SimTower]:
	var out: Array[SimTower] = []
	if not wave_running():
		out.assign(towers.filter(func(t: SimTower) -> bool:
			return t.hungry >= HUNGRY_TICKS and t.hungry * HUNGRY_PART >= t.hungry + t.fought))
		out.sort_custom(func(a: SimTower, b: SimTower) -> bool: return a.hungry > b.hungry or (a.hungry == b.hungry and a.id < b.id))
	return out


## A spell item's own attack: cast every SimItems.SPELLS[item] ticks when a monster is in range,
## whether or not the tower has ammo.
func _cast_spell(t: SimTower) -> void:
	if t.spell_cd > 0:
		t.spell_cd -= 1
		return
	if t.construction > 0 or (t.ammo_item == SimBuilding.Item.NONE and t.wash == 0):
		return
	var origin := cell_center(t.cell)
	var found := _targets_in_range(origin, t.range_units, 1, t.aim, t.min_range)
	if found.is_empty():
		return
	var target := found[0]
	t.spell_cd = SimItems.SPELLS[t.item]
	match t.item:
		"frostwave":
			var dir := Vector2(target.pos - origin).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2.RIGHT
			var d := Vector2i(roundi(dir.x * 1000), roundi(dir.y * 1000))
			spells.append({"kind": "frostwave", "pos": origin, "dir": d, "dist": 0, "src": t.id,
				"dmg": t.spell_damage(200, SimItems.FROST_DMG_MIN), "hit": {}})
			events.append({"type": "frostwave", "pos": origin, "to": origin + d * SimItems.FROST_LEN / 1000,
				"seconds": float(SimItems.FROST_LEN) / SimItems.FROST_SPEED / TICK_RATE})
		"meteor":
			spells.append({"kind": "meteor", "pos": target.pos, "t": SimItems.METEOR_FALL, "src": t.id,
				"dmg": t.spell_damage(400, SimItems.METEOR_DMG_MIN)})
			events.append({"type": "meteor", "pos": target.pos, "seconds": float(SimItems.METEOR_FALL) / TICK_RATE})
		"plague":
			spells.append({"kind": "plague", "pos": target.pos, "t": SimItems.PLAGUE_TICKS, "src": t.id,
				"dmg": t.spell_damage(30, SimItems.PLAGUE_DMG_MIN)})
			events.append({"type": "plague", "pos": target.pos, "radius": SimItems.PLAGUE_RADIUS,
				"seconds": float(SimItems.PLAGUE_TICKS) / TICK_RATE})


func _tick_spells() -> void:
	var left: Array[Dictionary] = []
	for sp in spells:
		match sp.kind:
			"frostwave":  # the front rolls on; what it passes over is hurt and slowed, once
				var dist: int = sp.dist + SimItems.FROST_SPEED
				var dir: Vector2i = sp.dir
				for m in monsters:
					if m.hp <= 0 or sp.hit.has(m.id):
						continue
					var d: Vector2i = m.pos - sp.pos
					var along := (d.x * dir.x + d.y * dir.y) / 1000
					var perp := absi(d.x * dir.y - d.y * dir.x) / 1000
					if along >= sp.dist - 600 and along <= dist and perp <= SimItems.FROST_WIDTH:
						sp.hit[m.id] = true
						if _can_slow(m, sp.src):
							m.slow_ticks = maxi(m.slow_ticks, SimItems.FROST_SLOW_TICKS)
							m.slow_pct = maxi(m.slow_pct, SimItems.FROST_SLOW_PCT)
						_damage(m, sp.dmg, sp.src)
				sp.dist = dist
				if dist < SimItems.FROST_LEN:
					left.append(sp)
			"meteor":
				sp.t -= 1
				if sp.t > 0:
					left.append(sp)
					continue
				_hurt_around(sp.pos, SimItems.METEOR_RADIUS, sp.dmg, sp.src)
				events.append({"type": "meteor_hit", "pos": sp.pos, "radius": SimItems.METEOR_RADIUS})
			"plague":
				sp.t -= 1
				if sp.t % SimItems.PLAGUE_PERIOD == 0:
					_hurt_around(sp.pos, SimItems.PLAGUE_RADIUS, sp.dmg, sp.src)
				if sp.t > 0:
					left.append(sp)
	spells = left


func _hurt_around(at: Vector2i, radius: int, dmg: int, source_id: int) -> void:
	var r2 := radius * radius
	for m in monsters:
		var d := m.pos - at
		if m.hp > 0 and d.x * d.x + d.y * d.y <= r2:
			_damage(m, dmg, source_id)


const BEFORE_ALL := 1 << 40  ## healers come so far ahead of the rest, with a tower that aims at them


## What a tower with this priority goes by: the monster with the least comes first. d2 = the square
## of how far off it is.
func _turn_of(m: SimMonster, aim: String, d2: int) -> int:
	match aim:
		"strongest": return -m.hp
		"weakest": return m.hp
		"nearest": return d2
		"healers": return remaining_distance(m) - (BEFORE_ALL if m.healer else 0)
	return remaining_distance(m)


## Up to n living monsters within range of origin (and outside min_range), in the order that the
## tower's priority asks for (see _turn_of).
func _targets_in_range(origin: Vector2i, range_units: int, n: int, aim := "first", min_range := 0) -> Array[SimMonster]:
	var found: Array[SimMonster] = []
	var rems: Array[int] = []
	var r2 := range_units * range_units
	var min2 := min_range * min_range
	for m in monsters:
		if m.hp <= 0 or not m.visible():
			continue
		var d := m.pos - origin
		var dd := d.x * d.x + d.y * d.y
		if dd > r2 or dd < min2:
			continue
		var rem := _turn_of(m, aim, dd)
		var at := found.size()
		while at > 0 and rems[at - 1] > rem:
			at -= 1
		if at >= n:
			continue
		found.insert(at, m)
		rems.insert(at, rem)
		if found.size() > n:
			found.pop_back()
			rems.pop_back()
	return found


const TORNADO_WIDTH := 750  ## how close to its track a monster must be to be caught (units)


## The Storm Tower's tornado: it runs in a straight line over the ground from the tower to
## the target and hits every monster along its track (up to n, nearest the tower first).
func _tornado(origin: Vector2i, target: SimMonster, n: int, dmg: int, source_id: int) -> void:
	var a := Vector2(origin)
	var b := Vector2(target.pos)
	var caught: Array = []
	for m in monsters:
		if m.hp <= 0:
			continue
		var q := Geometry2D.get_closest_point_to_segment(Vector2(m.pos), a, b)
		if m != target and q.distance_to(Vector2(m.pos)) <= TORNADO_WIDTH:
			caught.append([a.distance_to(Vector2(m.pos)), m])
	caught.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(n - 1, caught.size()):
		_damage(caught[i][1], dmg, source_id)
	_damage(target, dmg, source_id)  # the target is always hit
	events.append({"type": "tornado", "pos": origin, "to": target.pos, "id": source_id})


func _nearest_monster(at: Vector2i, within: int, skip: Dictionary) -> SimMonster:
	var best: SimMonster = null
	var best_d := within * within + 1
	for m in monsters:
		if m.hp <= 0 or skip.has(m.id):
			continue
		var d := m.pos - at
		var dd := d.x * d.x + d.y * d.y
		if dd < best_d:
			best = m
			best_d = dd
	return best


## Chain lightning: hits the first monster, then jumps to the nearest one not yet hit, n in all.
func _zap(origin: Vector2i, first: SimMonster, n: int, dmg: int, source_id: int, by_item := false) -> void:
	var points: Array[Vector2i] = [origin]
	var hit := {}
	var m := first
	while m != null and hit.size() < n:
		hit[m.id] = true
		points.append(m.pos)
		_damage(m, dmg, source_id)
		m = _nearest_monster(m.pos, SimItems.CHAIN_RANGE, hit)
	events.append({"type": "zap", "pos": origin, "points": points, "id": source_id, "item": by_item})


## A deterministic dice roll 0..99 for a tower's shot (the same on every machine).
func _roll(tower_id: int, salt: int) -> int:
	return posmod((tick * 1103515245 + tower_id * 12345 + salt * 2654435761) >> 7, 100)


## Damage a monster; the tower whose shot kills it is credited with the kill.
func _damage(m: SimMonster, amount: int, source_id: int) -> void:
	if m.hp <= 0:
		return
	var src := _tower_by_id(source_id)
	var type := src.type if src != null else ""
	if SimTraits.tower_has(type, "burn"):  # all of them: what burns can not be healed by others either
		m.burn_ticks = SimTraits.BURN_TICKS
	if not m.traits.is_empty():
		if m.traits.has("armored") and not SimTraits.tower_has(type, "pierce"):
			amount = maxi(amount * (100 - SimTraits.ARMOR_PCT) / 100, 1)
	if m.ward > 0:
		m.ward -= 1
		if m.ward == 0:
			events.append({"type": "ward_broken", "pos": m.pos, "id": m.id})
		return
	if m.soak_ticks > 0:
		amount = amount * (100 + m.soak_pct) / 100
	m.hp -= amount
	if m.hp <= 0:
		for t in towers:
			if t.id == source_id:
				t.kills += 1
				if t.kills == SimTower.kills_for_level(t.base_level()):
					t.recompute()
					events.append({"type": "level_up", "id": t.id, "level": t.level(),
						"pos": Vector2i(t.cell.x * UNIT + UNIT / 2, t.cell.y * UNIT + UNIT / 2)})
				break


func _tower_by_id(id: int) -> SimTower:
	for t in towers:
		if t.id == id:
			return t
	return null


## Slows and stuns: an Immune monster only from an Arcane tower.
func _can_slow(m: SimMonster, source_id: int) -> bool:
	if not m.traits.has("immune"):
		return true
	var src := _tower_by_id(source_id)
	return src != null and SimTraits.tower_has(src.type, "arcane")


## The towers that can see Stealth right now.
func watchers() -> Array[SimTower]:
	var out: Array[SimTower] = []
	for t in towers:
		if t.construction <= 0 and (infinite_ammo or t.has_ammo() or t.cooldown > 0) and SimTraits.tower_has(t.type, "detect"):
			out.append(t)
	return out


## The wave with Stealth to get ready for (from 0): the next one or the one after it, else -1.
func stealth_ahead() -> int:
	var n := wave_starts.size()
	for i in range(n, mini(n + 2, waves.size())):
		if "stealth" in waves[i].get("traits", []):
			return i
	return -1


## Stealth: a monster can be aimed at only while inside the range of a Detect tower that is
## supplied: loaded, or still in the cooldown of an attack it has paid for (so it does not
## flicker between two rounds).
func _reveal_stealth() -> void:
	var detectors := watchers().filter(func(t: SimTower) -> bool: return t.silent <= 0)
	for m in monsters:
		if not m.traits.has("stealth"):
			continue
		m.revealed = false
		for t in detectors:
			var d := m.pos - cell_center(t.cell)
			if d.x * d.x + d.y * d.y <= t.range_units * t.range_units:
				m.revealed = true
				break


## Healers: each in its own time heals the others round it (see SimTraits.MEND_PCT). What burns does
## not heal.
func _mend() -> void:
	for h in monsters:
		if not h.healer or h.hp <= 0 or h.stun_ticks > 0 or (tick + h.id * 7) % SimTraits.MEND_EVERY != 0:
			continue
		var healed: Array[int] = []
		for m in monsters:
			var d := m.pos - h.pos
			if m.healer or m.hp <= 0 or m.hp >= m.max_hp or m.burn_ticks > 0 or tick - m.mended < SimTraits.MEND_EVERY \
					or d.x * d.x + d.y * d.y > SimTraits.MEND_RANGE * SimTraits.MEND_RANGE:
				continue
			m.hp = mini(m.hp + maxi(m.max_hp * SimTraits.MEND_PCT / 100, 1), m.max_hp)
			m.mended = tick
			healed.append(m.id)
		if not healed.is_empty():
			events.append({"type": "mend", "pos": h.pos, "id": h.id, "healed": healed})


## What the bosses can do (see SimTraits.TRICKS).
func _do_tricks() -> void:
	var called: Array[SimMonster] = []
	for m in monsters:
		if not m.boss or m.hp <= 0:
			continue
		if m.ward == 0 and m.wards < SimTraits.WARD_TIMES and m.traits.has("ward") and _has_lost(m, m.wards + 1, SimTraits.WARD_TIMES + 1):
			m.wards += 1
			m.ward_full = SimTraits.WARD_HITS * (m.wave + 1)
			m.ward = m.ward_full
			events.append({"type": "ward", "pos": m.pos, "id": m.id})
		if m.broods < SimTraits.BROOD_TIMES and m.traits.has("brood") and _has_lost(m, m.broods + 1, SimTraits.BROOD_TIMES + 1):
			m.broods += 1
			called.append_array(_call_young(m))
		if m.traits.has("roar") and m.stun_ticks <= 0 and m.wash <= 0:
			m.roar_in -= 1
			if m.roar_in == SimTraits.ROAR_BREATH:
				events.append({"type": "breath", "pos": m.pos, "id": m.id})
			elif m.roar_in <= 0:
				m.roar_in = SimTraits.ROAR_EVERY
				_roar(m)
	monsters.append_array(called)


## Is so much of its health gone?
static func _has_lost(m: SimMonster, parts: int, of: int) -> bool:
	return m.hp * of <= m.max_hp * (of - parts)


func _roar(m: SimMonster) -> void:
	var struck: Array[Vector2i] = []
	for t in towers:
		var d := cell_center(t.cell) - m.pos
		if t.construction <= 0 and d.x * d.x + d.y * d.y <= SimTraits.ROAR_RANGE * SimTraits.ROAR_RANGE:
			t.silent = SimTraits.ROAR_TICKS
			struck.append(t.cell)
	events.append({"type": "roar", "pos": m.pos, "id": m.id, "towers": struck})


## They come out of the ground round it, one after the other along the road.
func _call_young(m: SimMonster) -> Array[SimMonster]:
	var out: Array[SimMonster] = []
	var ids: Array[int] = []
	for i in SimTraits.BROOD_SIZE:
		var pace: int = SimTraits.BROOD_SPEED[0] + (SimTraits.BROOD_SPEED[1] - SimTraits.BROOD_SPEED[0]) * i / (SimTraits.BROOD_SIZE - 1)
		var y := _young_of(m, m.speed * pace / 100, m.max_hp * SimTraits.BROOD_HP / 100, (i * 2 - SimTraits.BROOD_SIZE + 1) * 90)
		out.append(y)
		ids.append(y.id)
	events.append({"type": "brood", "pos": m.pos, "id": m.id, "into": ids, "wave": m.wave})
	return out


## A small one that goes on from where that one is, so much further along.
func _young_of(m: SimMonster, speed: int, hp: int, ahead: int) -> SimMonster:
	var y := SimMonster.new(_new_id(), m.from_cell, speed, hp)
	y.target = m.target
	y.progress = clampi(m.progress + ahead, 0, maxi(m.segment_length() - 1, 0))
	y.update_pos()
	y.prev_pos = m.pos
	y.wave = m.wave
	y.gate = m.gate
	y.young = true
	y.traits = SimWaves.traits_of(waves[m.wave], false, true) if m.wave < waves.size() else []
	return y


func _remove_dead() -> void:
	var alive: Array[SimMonster] = []
	for m in monsters:
		if m.hp > 0:
			alive.append(m)
			continue
		killed += 1
		events.append({"type": "kill", "pos": m.pos, "id": m.id, "wave": m.wave, "healer": m.healer, "young": m.young})
		if m.traits.has("split"):
			alive.append_array(_split(m))
	monsters = alive


## Two smaller ones go on from where it died, one a little ahead of the other.
func _split(m: SimMonster) -> Array[SimMonster]:
	var out: Array[SimMonster] = []
	var ids: Array[int] = []
	for i in SimTraits.SPLIT_INTO:
		var y := _young_of(m, m.speed * SimTraits.SPLIT_SPEED / 100, m.max_hp * SimTraits.SPLIT_HP / 100, 500 * i - 250)
		out.append(y)
		ids.append(y.id)
	events.append({"type": "split", "pos": m.pos, "id": m.id, "into": ids, "wave": m.wave})
	return out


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
	var parts: Array = [tick, tier, hash(research), grid.checksum(), leaked, spawned, killed, lives, result, wave_starts.size(), waves_cleared, ground_items.size(), auto_waves, waves_begin_tick, fences_built, belts_built, stock(SimBuilding.Item.MINERAL), stock(SimBuilding.Item.WOOD), stock(SimBuilding.Item.STONE)]
	for m in monsters:
		parts.append([m.id, m.from_cell, m.target, m.progress, m.hp, m.wash, m.soak_ticks, m.roar_in, m.ward])
	for b in buildings.values():
		parts.append([b.state(), b.construction])
	for br in bridges.values():
		parts.append([br.state(), br.construction])
	for p in projectiles:
		parts.append([p.id, p.pos, p.target_id])
	for sp in spells:
		parts.append([sp.kind, sp.pos, sp.get("dist", 0), sp.get("t", 0)])
	return hash(parts)
