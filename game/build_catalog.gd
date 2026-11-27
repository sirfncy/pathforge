class_name BuildCatalog
extends RefCounted
## Everything the player can build, in the order shown in the build menu.
## id is used for icons and selection; kind/tower are passed to the simulation.

const ENTRIES: Array[Dictionary] = [
	{"id": "gun", "name": "Arrow Tower", "kind": SimGrid.Cell.TOWER, "tower": "gun", "key": KEY_1,
		"desc": "Shoots arrows at the monster closest to the exit. Takes ammo from belts."},
	{"id": "cannon", "name": "Cannon Tower", "kind": SimGrid.Cell.TOWER, "tower": "cannon", "key": KEY_2,
		"desc": "Slow cannonballs that damage every monster around the impact. Takes shells."},
	{"id": "fence", "name": "Fence", "kind": SimGrid.Cell.FENCE, "tower": "", "key": KEY_3,
		"desc": "Lengthens the monsters' path. Can never block it completely. Drag to build a line."},
	{"id": "belt", "name": "Belt", "kind": SimGrid.Cell.BELT, "tower": "", "key": KEY_4,
		"desc": "Moves resources and ammo. Drag to build; direction follows the mouse."},
	{"id": "miner", "name": "Mine", "kind": SimGrid.Cell.MINER, "tower": "", "key": KEY_5,
		"desc": "Built on a node. Extracts minerals or metal and feeds belts and factories on every side."},
	{"id": "factory", "name": "Factory", "kind": SimGrid.Cell.FACTORY, "tower": "", "key": KEY_6,
		"desc": "Turns resources into ammo. Click the factory and choose a recipe in the panel."},
]

const ITEM_NAMES := {
	SimBuilding.Item.MINERAL: "Minerals", SimBuilding.Item.METAL: "Metal",
	SimBuilding.Item.AMMO: "Ammo", SimBuilding.Item.SHELL: "Shells",
}
## Icon key for an item.
const ITEM_ICON := {
	SimBuilding.Item.MINERAL: "item_mineral", SimBuilding.Item.METAL: "item_metal",
	SimBuilding.Item.AMMO: "item_ammo", SimBuilding.Item.SHELL: "item_shell",
}


static func by_id(id: String) -> Dictionary:
	for e in ENTRIES:
		if e.id == id:
			return e
	return {}


static func by_key(keycode: int) -> Dictionary:
	for e in ENTRIES:
		if e.key == keycode:
			return e
	return {}


## Which catalog entry matches a building placed on the map?
static func id_for(world: SimWorld, cell: Vector2i) -> String:
	var b: SimBuilding = world.buildings.get(cell)
	if b is SimTower:
		return b.type
	match world.grid.get_cell(cell):
		SimGrid.Cell.FENCE: return "fence"
		SimGrid.Cell.BELT: return "belt"
		SimGrid.Cell.MINER: return "miner"
		SimGrid.Cell.FACTORY: return "factory"
	return ""
