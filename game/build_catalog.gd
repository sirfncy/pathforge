class_name BuildCatalog
extends RefCounted
## Everything the player can build, in the order shown in the build menu.
## id is used for icons and selection; kind/tower are passed to the simulation.

const ENTRIES: Array[Dictionary] = [
	{"id": "town_hall", "name": "Town Hall", "kind": SimGrid.Cell.TOWN_HALL, "tower": "", "key": KEY_NONE, "category": "Town",
		"desc": "The heart of your settlement – you can only have one. Upgrade its tier to unlock mineral mines and tower upgrades."},
	{"id": "belt", "name": "Belt", "kind": SimGrid.Cell.BELT, "tower": "", "key": KEY_1, "category": "Logistics",
		"desc": "Moves resources and ammo. Drag to build; direction follows the mouse."},
	{"id": "splitter", "name": "Splitter", "kind": SimGrid.Cell.SPLITTER, "tower": "", "key": KEY_6, "category": "Logistics",
		"desc": "Splits a belt three ways: items from behind go out front, left and right in turn. Build it on a belt or where a belt ends."},
	{"id": "miner", "name": "Mine", "kind": SimGrid.Cell.MINER, "tower": "", "key": KEY_2, "category": "Logistics",
		"desc": "Built on a node. Extracts wood, stone or minerals and feeds belts and buildings on every side."},
	{"id": "factory", "name": "Factory", "kind": SimGrid.Cell.FACTORY, "tower": "", "key": KEY_3, "category": "Logistics",
		"desc": "Turns wood into arrows or stone into boulders. Click it to choose the recipe."},
	{"id": "storehouse", "name": "Storehouse", "kind": SimGrid.Cell.STOREHOUSE, "tower": "", "key": KEY_NONE, "category": "Logistics",
		"desc": "Stores wood, stone and minerals delivered by belts. Minerals here pay for tower upgrades."},
	{"id": "arrow", "name": "Arrow Tower", "kind": SimGrid.Cell.TOWER, "tower": "arrow", "key": KEY_4, "category": "Defense",
		"desc": "Shoots arrows at the monster closest to the exit. Takes arrows from a factory (wood → arrows)."},
	{"id": "splash", "name": "Splash Tower", "kind": SimGrid.Cell.TOWER, "tower": "splash", "key": KEY_5, "category": "Defense",
		"desc": "Throws stone boulders that crush every monster around the impact. Takes boulders from a factory."},
	{"id": "fence", "name": "Fence", "kind": SimGrid.Cell.FENCE, "tower": "", "key": KEY_NONE, "category": "Defense",
		"desc": "Lengthens the monsters' path. Can never block it completely. Drag to build a line."},
]

## Build menu sections, in order.
const CATEGORIES: Array[String] = ["Town", "Logistics", "Defense"]
## The hotkey bar at the bottom of the screen (keys 1–6).
const HOTBAR: Array[String] = ["belt", "miner", "factory", "arrow", "splash", "splitter"]

const ITEM_NAMES := {
	SimBuilding.Item.MINERAL: "Minerals", SimBuilding.Item.WOOD: "Wood", SimBuilding.Item.STONE: "Stone",
	SimBuilding.Item.ARROW: "Arrows", SimBuilding.Item.BOULDER: "Boulders",
}
## Icon key for an item.
const ITEM_ICON := {
	SimBuilding.Item.MINERAL: "item_mineral", SimBuilding.Item.WOOD: "item_wood", SimBuilding.Item.STONE: "item_stone",
	SimBuilding.Item.ARROW: "item_arrow", SimBuilding.Item.BOULDER: "item_boulder",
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
		SimGrid.Cell.FENCE: return "fence"
		SimGrid.Cell.BELT: return "belt"
		SimGrid.Cell.MINER: return "miner"
		SimGrid.Cell.FACTORY: return "factory"
	return ""
