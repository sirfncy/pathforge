class_name BuildCatalog
extends RefCounted
## Everything the player can build, in the order shown in the build menu.
## id is used for icons and selection; kind/tower are passed to the simulation.

const ENTRIES: Array[Dictionary] = [
	{"id": "town_hall", "name": "Town Hall", "kind": SimGrid.Cell.TOWN_HALL, "tower": "", "key": KEY_NONE, "category": "Special",
		"desc": "Your base. Upgrade it to unlock more."},
	{"id": "belt", "name": "Belt Mk1", "kind": SimGrid.Cell.BELT, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Moves items. Drag to build."},
	{"id": "belt2", "name": "Belt Mk2", "kind": SimGrid.Cell.BELT, "tower": "t2", "key": KEY_NONE, "category": "Logistics", "tier": 2,
		"desc": "1.5× faster. Drag over old belts."},
	{"id": "belt3", "name": "Belt Mk3", "kind": SimGrid.Cell.BELT, "tower": "t3", "key": KEY_NONE, "category": "Logistics", "tier": 4,
		"desc": "2× faster. Drag over old belts."},
	{"id": "splitter", "name": "Splitter", "kind": SimGrid.Cell.SPLITTER, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Splits a belt three ways."},
	{"id": "bridge", "name": "Belt Bridge", "kind": SimGrid.Cell.BRIDGE, "tower": "", "key": KEY_NONE, "category": "Logistics", "tier": 2,
		"desc": "A raised belt. Monsters walk under it."},
	{"id": "twinstone", "name": "Twinstone", "kind": SimGrid.Cell.TWINSTONE, "tower": "", "key": KEY_NONE, "category": "Logistics", "tier": 6,
		"desc": "What goes in at one comes out at its twin."},
	{"id": "harvester", "name": "Harvester", "kind": SimGrid.Cell.HARVESTER, "tower": "", "key": KEY_NONE, "category": "Production",
		"desc": "Cuts wood on a wood node."},
	{"id": "miner", "name": "Miner", "kind": SimGrid.Cell.MINER, "tower": "", "key": KEY_NONE, "category": "Production",
		"desc": "Mines stone, minerals or iron."},
	{"id": "factory", "name": "Ammo Factory", "kind": SimGrid.Cell.FACTORY, "tower": "", "key": KEY_NONE, "category": "Production",
		"desc": "Arrows from wood, boulders from stone."},
	{"id": "armory", "name": "Arcane Ammo Factory", "kind": SimGrid.Cell.ARMORY, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 2,
		"desc": "Makes magic ammo."},
	{"id": "workshop", "name": "Item Forger", "kind": SimGrid.Cell.WORKSHOP, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 3,
		"desc": "Forges tower items."},
	{"id": "smelter", "name": "Smelter", "kind": SimGrid.Cell.SMELTER, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 3,
		"desc": "Smelts iron, steel and aether powder."},
	{"id": "pump", "name": "Water Pump", "kind": SimGrid.Cell.PUMP, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 4,
		"desc": "Pumps water into pipes."},
	{"id": "academy", "name": "War Academy", "kind": SimGrid.Cell.ACADEMY, "tower": "", "key": KEY_NONE, "category": "Special", "tier": 3,
		"desc": "Researches upgrades for all towers."},
	{"id": "pipe", "name": "Pipe", "kind": SimGrid.Cell.PIPE, "tower": "", "key": KEY_NONE, "category": "Logistics", "tier": 4,
		"desc": "Carries water. Nearby buildings work faster."},
	{"id": "storehouse", "name": "Storehouse", "kind": SimGrid.Cell.STOREHOUSE, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Stores 100 of each resource. A row of them stores more."},
	{"id": "fence", "name": "Wall", "kind": SimGrid.Cell.FENCE, "tower": "", "key": KEY_NONE, "category": "Defense",
		"desc": "Makes the monsters' path longer."},
	{"id": "life_tree", "name": "Tree of Life", "kind": SimGrid.Cell.LIFE_TREE, "tower": "", "key": KEY_NONE, "category": "Special", "tier": 3,
		"desc": "Feeds on any resource. In bloom, it gives a life when the wave is beaten."},
	{"id": "wall_hole", "name": "Wall Hole", "kind": SimGrid.Cell.WALL_HOLE, "tower": "", "key": KEY_NONE, "category": "Defense", "tier": 3,
		"desc": "A belt through a wall. Monsters can't pass."},
	{"id": "arrow", "name": "Arrow Tower", "kind": SimGrid.Cell.TOWER, "tower": "arrow", "key": KEY_NONE, "category": "Defense",
		"desc": "Fast arrows at the monster nearest the exit."},
	{"id": "splash", "name": "Splash Tower", "kind": SimGrid.Cell.TOWER, "tower": "splash", "key": KEY_NONE, "category": "Defense",
		"desc": "Boulders that hit everything nearby."},
	{"id": "sniper", "name": "Sniper Tower", "kind": SimGrid.Cell.TOWER, "tower": "sniper", "key": KEY_NONE, "category": "Defense", "tier": 3,
		"desc": "Long range. Hits the toughest monster."},
	{"id": "slow", "name": "Slow Tower", "kind": SimGrid.Cell.TOWER, "tower": "slow", "key": KEY_NONE, "category": "Defense", "tier": 2,
		"desc": "Slows every monster nearby."},
	{"id": "water", "name": "Water Cannon", "kind": SimGrid.Cell.TOWER, "tower": "water", "key": KEY_NONE, "category": "Defense", "tier": 4,
		"desc": "Washes monsters back along the road. Needs a water pipe."},
	{"id": "aura", "name": "Aura Tower", "kind": SimGrid.Cell.TOWER, "tower": "aura", "key": KEY_NONE, "category": "Defense", "tier": 5,
		"desc": "Boosts nearby towers."},
	{"id": "storm", "name": "Storm Tower", "kind": SimGrid.Cell.TOWER, "tower": "storm", "key": KEY_NONE, "category": "Defense", "tier": 5,
		"desc": "A tornado that hits all in its path."},
	{"id": "portal", "name": "Portal", "kind": SimGrid.Cell.PORTAL, "tower": "", "key": KEY_NONE, "category": "Special", "tier": 6,
		"desc": "Sends one monster a wave back to the start. Runs on aether energy."},
]

## Build menu sections, in order.
const CATEGORIES: Array[String] = ["Production", "Logistics", "Defense", "Special"]
## The hotkey bar at the bottom shows the categories (keys 1–4); picking one opens a row
## with its buildings above the bar.
const CATEGORY_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4]


## The buildings of a category that are unlocked at this Town Hall tier (locked ones are hidden).
static func in_category(cat: String, tier: int = 99) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in ENTRIES:
		if e.category == cat and e.get("tier", 1) <= tier:
			out.append(e)
	return out


## What the Town Hall can offer the player at a tier: [{"icon", "name"}].
static func unlocks(tier: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: int in SimMiner.TIERS:
		if SimMiner.TIERS[item] == tier:
			out.append({"icon": ITEM_ICON[item], "name": ITEM_NAMES[item]})
	for e in ENTRIES:
		if e.get("tier", 1) == tier:
			out.append({"icon": e.id, "name": e.name})
	for type: String in SimTowerTypes.TYPES:
		if by_id(type).is_empty() and SimTowerTypes.TYPES[type].get("tier", 2) == tier:
			out.append({"icon": type, "name": SimTowerTypes.TYPES[type].name})
	if by_id("workshop").tier < tier:  # what the Item Forger can make by now
		for r in SimRecipes.WORKSHOP_ORDER:
			if SimRecipes.RECIPES[r].get("tier", 1) == tier:
				out.append({"icon": "titem_" + r, "name": SimRecipes.RECIPES[r].name})
	return out


const ITEM_NAMES := {
	SimBuilding.Item.MINERAL: "Minerals", SimBuilding.Item.WOOD: "Wood", SimBuilding.Item.STONE: "Stone",
	SimBuilding.Item.ARROW: "Arrows", SimBuilding.Item.BOULDER: "Boulders",
	SimBuilding.Item.FIRE_ARROW: "Magic Arrows", SimBuilding.Item.HEAVY_BOULDER: "Magic Boulders",
	SimBuilding.Item.AETHER: "Aether", SimBuilding.Item.AETHER_ARROW: "Aether Arrows", SimBuilding.Item.AETHER_BOULDER: "Aether Boulders",
	SimBuilding.Item.IRON: "Iron", SimBuilding.Item.IRON_BAR: "Iron Bars", SimBuilding.Item.STEEL: "Steel",
	SimBuilding.Item.AETHER_BOLT: "Aether Bolts", SimBuilding.Item.AETHER_GLASS: "Aether Powder", SimBuilding.Item.AETHER_ENERGY: "Aether Energy",
}
## Icon key for an item.
const ITEM_ICON := {
	SimBuilding.Item.MINERAL: "item_mineral", SimBuilding.Item.WOOD: "item_wood", SimBuilding.Item.STONE: "item_stone",
	SimBuilding.Item.ARROW: "item_arrow", SimBuilding.Item.BOULDER: "item_boulder",
	SimBuilding.Item.FIRE_ARROW: "item_fire_arrow", SimBuilding.Item.HEAVY_BOULDER: "item_heavy_boulder",
	SimBuilding.Item.AETHER: "item_aether", SimBuilding.Item.AETHER_ARROW: "item_aether_arrow", SimBuilding.Item.AETHER_BOULDER: "item_aether_boulder",
	SimBuilding.Item.IRON: "item_iron", SimBuilding.Item.IRON_BAR: "item_iron_bar", SimBuilding.Item.STEEL: "item_steel",
	SimBuilding.Item.AETHER_BOLT: "item_aether_bolt", SimBuilding.Item.AETHER_GLASS: "item_aether_glass", SimBuilding.Item.AETHER_ENERGY: "item_aether_energy",
}


static func by_id(id: String) -> Dictionary:
	for e in ENTRIES:
		if e.id == id:
			return e
	return {}


## Display name and description for a catalog id or an upgraded tower type.
static func info(id: String) -> Dictionary:
	var e := by_id(id)
	if not e.is_empty():
		return e
	if SimTowerTypes.TYPES.has(id):
		return SimTowerTypes.TYPES[id]
	return {"name": "?", "desc": ""}


## Which catalog entry matches a building placed on the map?
static func id_for(world: SimWorld, cell: Vector2i) -> String:
	var b: SimBuilding = world.buildings.get(cell)
	if b is SimTower:
		return b.type
	if b == null and world.bridges.has(cell) and world.grid.get_cell(cell) in [SimGrid.Cell.EMPTY, SimGrid.Cell.WATER]:
		return "bridge"
	match world.grid.get_cell(cell):
		SimGrid.Cell.STOREHOUSE: return "storehouse"
		SimGrid.Cell.SPLITTER: return "splitter"
		SimGrid.Cell.TOWN_HALL: return "town_hall"
		SimGrid.Cell.ARMORY: return "armory"
		SimGrid.Cell.WORKSHOP: return "workshop"
		SimGrid.Cell.SMELTER: return "smelter"
		SimGrid.Cell.PUMP: return "pump"
		SimGrid.Cell.PIPE: return "pipe"
		SimGrid.Cell.ACADEMY: return "academy"
		SimGrid.Cell.FENCE: return "fence"
		SimGrid.Cell.WALL_HOLE: return "wall_hole"
		SimGrid.Cell.LIFE_TREE: return "life_tree"
		SimGrid.Cell.PORTAL: return "portal"
		SimGrid.Cell.TWINSTONE: return "twinstone"
		SimGrid.Cell.BELT: return ["belt", "belt", "belt2", "belt3"][(b as SimBelt).tier] if b is SimBelt else "belt"
		SimGrid.Cell.MINER: return "miner"
		SimGrid.Cell.HARVESTER: return "harvester"
		SimGrid.Cell.FACTORY: return "factory"
	return ""
