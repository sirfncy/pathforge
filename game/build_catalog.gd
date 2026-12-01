class_name BuildCatalog
extends RefCounted
## Everything the player can build, in the order shown in the build menu.
## id is used for icons and selection; kind/tower are passed to the simulation.

const ENTRIES: Array[Dictionary] = [
	{"id": "town_hall", "name": "Town Hall", "kind": SimGrid.Cell.TOWN_HALL, "tower": "", "key": KEY_NONE, "category": "Special",
		"desc": "The heart of your settlement – you can only have one. Upgrade its tier to unlock new buildings, mineral mines and tower upgrades."},
	{"id": "belt", "name": "Belt Mk1", "kind": SimGrid.Cell.BELT, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Moves resources and ammo. Drag to build."},
	{"id": "belt2", "name": "Belt Mk2", "kind": SimGrid.Cell.BELT, "tower": "t2", "key": KEY_NONE, "category": "Logistics", "tier": 2,
		"desc": "1.5× faster. Drag over old belts to upgrade them."},
	{"id": "belt3", "name": "Belt Mk3", "kind": SimGrid.Cell.BELT, "tower": "t3", "key": KEY_NONE, "category": "Logistics", "tier": 4,
		"desc": "2× faster. Drag over old belts to upgrade them."},
	{"id": "splitter", "name": "Splitter", "kind": SimGrid.Cell.SPLITTER, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Splits a belt three ways: items from behind go out front, left and right in turn. Build it on a belt or where a belt ends."},
	{"id": "bridge", "name": "Belt Bridge", "kind": SimGrid.Cell.BRIDGE, "tower": "", "key": KEY_NONE, "category": "Logistics", "tier": 2,
		"desc": "A raised belt built on top of a belt, so two lines can cross. Belts that run into it get a ramp. Requires Town Hall Tier 2."},
	{"id": "harvester", "name": "Harvester", "kind": SimGrid.Cell.HARVESTER, "tower": "", "key": KEY_NONE, "category": "Production",
		"desc": "Built on a wood node. Cuts wood and feeds belts and buildings on every side."},
	{"id": "miner", "name": "Miner", "kind": SimGrid.Cell.MINER, "tower": "", "key": KEY_NONE, "category": "Production",
		"desc": "Built on a stone, mineral or iron node. Extracts it and feeds belts and buildings on every side."},
	{"id": "factory", "name": "Ammo Factory", "kind": SimGrid.Cell.FACTORY, "tower": "", "key": KEY_NONE, "category": "Production",
		"desc": "Turns wood into arrows or stone into boulders."},
	{"id": "armory", "name": "Ammo Factory Plus", "kind": SimGrid.Cell.ARMORY, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 2,
		"desc": "Two intakes at the back, one output. Minerals + wood → magic arrows, minerals + stone → magic boulders. From Tier 4: aether → aether bolts for the Storm Towers."},
	{"id": "workshop", "name": "Item Forger", "kind": SimGrid.Cell.WORKSHOP, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 2,
		"desc": "Two tiles wide, two inputs at the back. Slowly forges a powerful tower item from two resources. The finished item goes to your inventory; drag it onto a tower."},
	{"id": "smelter", "name": "Smelter", "kind": SimGrid.Cell.SMELTER, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 3,
		"desc": "Slowly smelts iron into iron bars, iron and stone into steel, or aether into aether glass – for the finest items."},
	{"id": "pump", "name": "Water Pump", "kind": SimGrid.Cell.PUMP, "tower": "", "key": KEY_NONE, "category": "Production", "tier": 4,
		"desc": "Two tiles: the house on the shore, the wheel in the water. Pipes join at the house. Buildings by a pipe with water work 50 % faster; an Item Forger by water can forge the finest items."},
	{"id": "academy", "name": "War Academy", "kind": SimGrid.Cell.ACADEMY, "tower": "", "key": KEY_NONE, "category": "Special", "tier": 3,
		"desc": "A war school over two tiles. Research upgrades for every tower: damage, attack speed and range."},
	{"id": "pipe", "name": "Pipe", "kind": SimGrid.Cell.PIPE, "tower": "", "key": KEY_NONE, "category": "Logistics", "tier": 4,
		"desc": "Carries water from a pump. Buildings next to a pipe with water work 50 % faster. Drag to build; monsters walk over it."},
	{"id": "storehouse", "name": "Storehouse", "kind": SimGrid.Cell.STOREHOUSE, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Stores wood, stone and minerals delivered by belts. Minerals here pay for tower upgrades."},
	{"id": "fence", "name": "Wall", "kind": SimGrid.Cell.FENCE, "tower": "", "key": KEY_NONE, "category": "Defense",
		"desc": "Lengthens the monsters' path. Can never block it completely. Drag to build a line."},
	{"id": "arrow", "name": "Arrow Tower", "kind": SimGrid.Cell.TOWER, "tower": "arrow", "key": KEY_NONE, "category": "Defense",
		"desc": "Fast arrows at the monster closest to the exit. Ammo: arrows (wood) or magic arrows."},
	{"id": "splash", "name": "Splash Tower", "kind": SimGrid.Cell.TOWER, "tower": "splash", "key": KEY_NONE, "category": "Defense",
		"desc": "Hurls boulders that hit everything around the impact. Ammo: boulders (stone) or magic boulders."},
	{"id": "sniper", "name": "Sniper Tower", "kind": SimGrid.Cell.TOWER, "tower": "sniper", "key": KEY_NONE, "category": "Defense", "tier": 3,
		"desc": "Shoots very far at the toughest monster in range. Ammo: magic arrows."},
	{"id": "slow", "name": "Slow Tower", "kind": SimGrid.Cell.TOWER, "tower": "slow", "key": KEY_NONE, "category": "Defense", "tier": 2,
		"desc": "Pulses magic that slows every monster nearby. No damage. Ammo: minerals, straight from a belt."},
	{"id": "aura", "name": "Aura Tower", "kind": SimGrid.Cell.TOWER, "tower": "aura", "key": KEY_NONE, "category": "Defense", "tier": 5,
		"desc": "Boosts nearby towers: damage, attack speed or range."},
	{"id": "storm", "name": "Storm Tower", "kind": SimGrid.Cell.TOWER, "tower": "storm", "key": KEY_NONE, "category": "Defense", "tier": 5,
		"desc": "Chain lightning through five monsters at once. Ammo: aether bolts."},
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

const ITEM_NAMES := {
	SimBuilding.Item.MINERAL: "Minerals", SimBuilding.Item.WOOD: "Wood", SimBuilding.Item.STONE: "Stone",
	SimBuilding.Item.ARROW: "Arrows", SimBuilding.Item.BOULDER: "Boulders",
	SimBuilding.Item.FIRE_ARROW: "Magic Arrows", SimBuilding.Item.HEAVY_BOULDER: "Magic Boulders",
	SimBuilding.Item.AETHER: "Aether", SimBuilding.Item.AETHER_ARROW: "Aether Arrows", SimBuilding.Item.AETHER_BOULDER: "Aether Boulders",
	SimBuilding.Item.IRON: "Iron", SimBuilding.Item.IRON_BAR: "Iron Bars", SimBuilding.Item.STEEL: "Steel",
	SimBuilding.Item.AETHER_BOLT: "Aether Bolts", SimBuilding.Item.AETHER_GLASS: "Aether Glass",
}
## Icon key for an item.
const ITEM_ICON := {
	SimBuilding.Item.MINERAL: "item_mineral", SimBuilding.Item.WOOD: "item_wood", SimBuilding.Item.STONE: "item_stone",
	SimBuilding.Item.ARROW: "item_arrow", SimBuilding.Item.BOULDER: "item_boulder",
	SimBuilding.Item.FIRE_ARROW: "item_fire_arrow", SimBuilding.Item.HEAVY_BOULDER: "item_heavy_boulder",
	SimBuilding.Item.AETHER: "item_aether", SimBuilding.Item.AETHER_ARROW: "item_aether_arrow", SimBuilding.Item.AETHER_BOULDER: "item_aether_boulder",
	SimBuilding.Item.IRON: "item_iron", SimBuilding.Item.IRON_BAR: "item_iron_bar", SimBuilding.Item.STEEL: "item_steel",
	SimBuilding.Item.AETHER_BOLT: "item_aether_bolt", SimBuilding.Item.AETHER_GLASS: "item_aether_glass",
}


static func by_id(id: String) -> Dictionary:
	for e in ENTRIES:
		if e.id == id:
			return e
	return {}


static func by_key(keycode: int) -> Dictionary:
	if keycode == KEY_NONE:
		return {}
	for e in ENTRIES:
		if e.key == keycode:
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
		SimGrid.Cell.BELT: return ["belt", "belt", "belt2", "belt3"][(b as SimBelt).tier] if b is SimBelt else "belt"
		SimGrid.Cell.MINER: return "miner"
		SimGrid.Cell.HARVESTER: return "harvester"
		SimGrid.Cell.FACTORY: return "factory"
	return ""
